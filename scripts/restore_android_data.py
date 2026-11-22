#!/usr/bin/env python3
"""Restore a desktop Android backup created by backup_android_data.py."""
import argparse
from dataclasses import dataclass
import json
import os
from pathlib import Path, PurePosixPath
import re
import shlex
import shutil
import sqlite3
import subprocess
import sys
import tarfile
import tempfile
import time
from uuid import uuid4

from backup_android_data import DB, MIB, PACKAGE, duration, sha256

BACKUP_NAME = re.compile(r'RandomMenu备份-[0-9]{8}-[0-9]{6}')
PRIVATE_ARCHIVE = '应用数据.tar'
EXTERNAL_ARCHIVE = '外部照片.tar'
PRIVATE_ROOTS = ('files', 'shared_prefs', 'app_flutter')
PRIVATE_DATA = str(PurePosixPath(DB).parent)
EXTERNAL_ROOT = '/sdcard/Android/data/' + PACKAGE
RESTORE_LOCK = '.random-menu-restore-lock'
LIVE_EXCHANGE = '.random-menu-live-restore'
MISSING_OPTIONAL_DIRECTORY = {
    f'tar: {root}: No such file or directory\n'.encode()
    for root in ('shared_prefs', 'app_flutter')
}
TAR_ERROR_FOOTER = b'tar: had errors\n'


def latest_backup():
    folders = [folder for folder in (Path.home() / 'Desktop').iterdir()
               if folder.is_dir() and BACKUP_NAME.fullmatch(folder.name)]
    if not folders:
        raise RuntimeError('桌面上没有 RandomMenu备份-YYYYMMDD-HHMMSS 文件夹。')
    return max(folders, key=lambda folder: folder.name)


def archive_layout(path, allowed_roots):
    roots = set()
    omissions = []
    with path.open('rb') as stream:
        while True:
            with tarfile.open(fileobj=stream, mode='r:') as archive:
                for member in archive:
                    name = PurePosixPath(member.name)
                    if (not name.parts or name.is_absolute() or '..' in name.parts
                            or name.parts[0] not in allowed_roots
                            or not (member.isdir() or member.isfile())
                            or (len(name.parts) == 1 and not member.isdir())):
                        raise RuntimeError(f'{path.name} 包含无效归档条目：{member.name}')
                    roots.add(name.parts[0])
                stream.seek(archive.offset)

            offset = stream.tell()
            block = stream.read(tarfile.BLOCKSIZE)
            if block == bytes(tarfile.BLOCKSIZE):
                # Both Toybox and Python tar writers pad a complete archive with zeros.
                if stream.read(tarfile.BLOCKSIZE) != bytes(tarfile.BLOCKSIZE):
                    raise RuntimeError(f'{path.name} 的结束块不完整。')
                while block := stream.read(tarfile.BLOCKSIZE):
                    if block == bytes(tarfile.BLOCKSIZE):
                        continue
                    if (omissions and block == TAR_ERROR_FOOTER
                            and not stream.read(1)):
                        omissions.append((stream.tell() - len(block), len(block)))
                        break
                    raise RuntimeError(f'{path.name} 的结束块后存在异常数据。')
                break

            # Older adb exec-out backups mixed stderr into stdout at tar header boundaries.
            stream.seek(offset)
            message = stream.readline(tarfile.BLOCKSIZE)
            if path.name != PRIVATE_ARCHIVE or message not in MISSING_OPTIONAL_DIRECTORY:
                raise RuntimeError(f'{path.name} 的归档头损坏（偏移 {offset}）。')
            omissions.append((offset, len(message)))
    return tuple(root for root in allowed_roots if root in roots), omissions


def validate_backup(folder):
    manifest = json.loads((folder / '校验信息.json').read_text(encoding='utf-8'))
    if (manifest['package'] != PACKAGE or manifest['databaseIntegrity'] != 'ok'
            or not manifest['databaseStableDuringBackup']
            or manifest['missingPhotoReferences']):
        raise RuntimeError('备份未通过数据库或应用照片校验。')
    for name in (PRIVATE_ARCHIVE, EXTERNAL_ARCHIVE, 'menu.db'):
        print(f'正在校验 {name}…', flush=True)
        path = folder / name
        expected = manifest['files'][name]
        if path.stat().st_size != expected['bytes'] or sha256(path) != expected['sha256']:
            raise RuntimeError(f'{name} 与校验信息不一致。')
    with sqlite3.connect((folder / 'menu.db').as_uri() + '?mode=ro&immutable=1',
                         uri=True) as database:
        if database.execute('PRAGMA integrity_check').fetchall() != [('ok',)]:
            raise RuntimeError('menu.db 完整性检查失败。')

    private = archive_layout(folder / PRIVATE_ARCHIVE, PRIVATE_ROOTS)
    external = archive_layout(folder / EXTERNAL_ARCHIVE, ('files',))
    if 'files' not in private[0] or (external[0] and not manifest['externalAppDirectoryPresent']):
        raise RuntimeError('应用目录归档与校验信息不一致。')
    outside = len(manifest['outsideAppPhotoReferences'])
    if outside:
        print(f'备份中有 {outside} 个应用目录外的照片引用，原文件需保留。', flush=True)
    return private, external, manifest['files']['menu.db']['sha256']


def adb_device(serial):
    sdk = Path(os.environ.get('ANDROID_SDK_ROOT') or os.environ.get('ANDROID_HOME')
               or Path.home() / 'Library/Android/sdk')
    adb = shutil.which('adb') or str(sdk / 'platform-tools/adb')
    devices = subprocess.check_output([adb, 'devices'], text=True).splitlines()[1:]
    authorized = [fields[0] for line in devices
                  if len(fields := line.split()) == 2 and fields[1] == 'device']
    if serial is None and len(authorized) == 1:
        serial = authorized[0]
    if serial not in authorized:
        raise RuntimeError('请连接一台已授权手机，或通过 --serial 指定已连接的设备。')
    return [adb, '-s', serial, 'shell', '-T'], serial


def remote(adb, command, *, source=None, capture=False):
    if source is None:
        result = subprocess.run([*adb, command], check=True, text=True,
                                stdin=subprocess.DEVNULL, capture_output=capture)
        return result.stdout.strip() if capture else None
    upload([*adb, command], source)


def upload(command, source):
    total = source.stat().st_size
    started = last_report = time.monotonic()
    transferred = 0
    terminal = sys.stderr.isatty()
    interval = 1 if terminal else 3

    def report(details, *, done=False):
        print(('\r\x1b[2K' if terminal else '') + f'{source.stem}  {details}',
              file=sys.stderr, end='\n' if done or not terminal else '', flush=True)

    with source.open('rb') as stream, subprocess.Popen(command, stdin=subprocess.PIPE) as process:
        try:
            with process.stdin:
                while chunk := stream.read(MIB):
                    process.stdin.write(chunk)
                    transferred += len(chunk)
                    now = time.monotonic()
                    if now - last_report >= interval:
                        speed = transferred / (now - started)
                        percent = min(99, 100 * transferred // total)
                        remaining = duration((total - transferred) / speed)
                        report(f'{percent}%  {speed / MIB:.1f} MiB/s  剩约 {remaining}')
                        last_report = now
        except BrokenPipeError:
            # Report the Android command's exit code if it closed the upload early.
            code = process.wait()
            if code:
                raise subprocess.CalledProcessError(code, command) from None
            raise
        if last_report != started:
            report('99%  已发送，等待手机处理…')
        code = process.wait()
        if code:
            raise subprocess.CalledProcessError(code, command)
    report(f'100%  用时 {duration(time.monotonic() - started)}', done=True)


def copy_without_diagnostics(source, target, omissions):
    with source.open('rb') as stream, target.open('wb') as output:
        for offset, length in omissions:
            remaining = offset - stream.tell()
            while remaining:
                chunk = stream.read(min(remaining, 4 * 1024 * 1024))
                if not chunk:
                    raise RuntimeError(f'{source.name} 在读取过程中发生变化。')
                output.write(chunk)
                remaining -= len(chunk)
            stream.seek(length, os.SEEK_CUR)
        shutil.copyfileobj(stream, output, 4 * 1024 * 1024)


@dataclass(frozen=True)
class RestoreTarget:
    directory: str
    stage: str
    roots: tuple
    private: bool = False

    def command(self, script):
        script = f'cd {shlex.quote(self.directory)} || exit\n{script}'
        if self.private:
            return shlex.join(('run-as', PACKAGE, 'sh', '-c', script))
        return shlex.join(('sh', '-c', script))

    def prepare(self, adb, archive, omissions):
        print(f'正在传输 {archive.name} 到手机暂存目录…', flush=True)
        if not self.private:
            remote(adb, shlex.join(('mkdir', '-p', self.directory)))
        remote(adb, self.command(
            f'umask 077; mkdir {self.stage} && mkdir {self.stage}/new {self.stage}/old'
        ))
        if self.private:
            remote(adb, self.command(f'mkdir -p files {self.stage}/old/files'))
        extract = self.command(shlex.join(
            ('tar', '-xf', '-', '-C', f'{self.stage}/new', *self.roots)
        ))
        if omissions:
            print(f'正在从 {archive.name} 的传输副本移除旧版备份日志…', flush=True)
            with tempfile.TemporaryDirectory(prefix='random-menu-restore-') as temporary:
                clean_archive = Path(temporary) / archive.name
                copy_without_diagnostics(archive, clean_archive, omissions)
                remote(adb, extract, source=clean_archive)
        else:
            remote(adb, extract, source=archive)
        checks = ' && '.join(f'test -d {self.stage}/new/{root}' for root in self.roots)
        remote(adb, self.command(checks))

    def install(self, root):
        old = f'{self.stage}/old/{root}'
        new = f'{self.stage}/new/{root}'
        return self.command(f'''
set -e
if [ -e {root} ]; then mv {root} {old}; fi
mv {new} {root}
''')

    def rollback(self, root):
        old = f'{self.stage}/old/{root}'
        new = f'{self.stage}/new/{root}'
        return self.command(f'''
set -e
if [ ! -e {new} ] && [ -e {root} ]; then mv {root} {new}; fi
if [ -e {old} ]; then mv {old} {root}; fi
''')


def apply_restore(adb, targets, private):
    install_commands = '\n'.join(target.install(root) for target in targets
                                 for root in target.roots)
    rollbacks = [target.rollback(root) for target in reversed(targets)
                 for root in reversed(target.roots)]
    unlock = private.command(f'rmdir {RESTORE_LOCK}')
    rollback_commands = '\n'.join(
        f'  {command} || rollback_failed=1' for command in rollbacks
    )
    remote(adb, f'''
set -e
{private.command(f'mkdir {RESTORE_LOCK}')}
rollback() {{
  status=$?
  trap - EXIT HUP INT TERM
  rollback_failed=0
{rollback_commands}
  if [ "$rollback_failed" -eq 0 ]; then
    {unlock}
  else
    echo '自动回滚未完成，原目录保存在暂存目录的 old 子目录中。' >&2
  fi
  exit "$status"
}}
trap rollback EXIT
trap 'exit 1' HUP INT TERM
if pidof {PACKAGE} >/dev/null; then
  echo 'RandomMenu 在传输期间已打开，请重新运行以使用运行中恢复。' >&2
  exit 1
fi
{install_commands}
trap - EXIT HUP INT TERM
{unlock}
''')


def running_app(adb, private):
    process = remote(adb, f'pidof {PACKAGE} || true', capture=True)
    if process:
        ready = remote(adb, private.command(f'cat {LIVE_EXCHANGE}/ready 2>/dev/null || true'),
                       capture=True)
        if ready != process:
            raise RuntimeError('手机上的 RandomMenu 尚未启用运行中恢复，请更新调试版并打开 App。')
    return bool(process)


def apply_live_restore(adb, private, token, has_external):
    request = f'{LIVE_EXCHANGE}/request.json'
    response = f'{LIVE_EXCHANGE}/{token}.json'
    pending = f'{private.stage}/request.json'
    publish_lock = f'{LIVE_EXCHANGE}/publishing'
    data = shlex.quote(json.dumps({'token': token, 'external': has_external}))
    remote(adb, private.command(f'''
set -e
printf '%s' {data} > {pending}
mkdir {publish_lock}
trap 'rmdir {publish_lock}' EXIT
if [ -e {request} ]; then
  echo 'App 还有一个恢复请求正在处理。' >&2
  exit 1
fi
mv {pending} {request}
'''))
    deadline = time.monotonic() + 120
    while time.monotonic() < deadline:
        result = remote(adb, private.command(
            f'if [ -f {response} ]; then cat {response}; fi'
        ), capture=True)
        if result:
            status = json.loads(result)
            if not status['success']:
                raise RuntimeError('App 恢复失败：' + status['error'])
            # Wait until the app removes the request before deleting its acknowledgement.
            if remote(adb, private.command(
                f'if [ "$(cat {request} 2>/dev/null)" != {data} ]; then echo done; fi'
            ), capture=True) == 'done':
                remote(adb, private.command(f'rm {response}'))
                return
        time.sleep(1)
    raise RuntimeError('等待 App 完成恢复超时，手机暂存目录已保留。')


def restore(folder, serial):
    started = time.monotonic()
    print(f'选中的备份：{folder}', flush=True)
    (_, private_omissions), (external_roots, external_omissions), database_hash = (
        validate_backup(folder)
    )
    adb, serial = adb_device(serial)
    directory = remote(adb, f'run-as {PACKAGE} pwd', capture=True)
    if directory not in (f'/data/user/0/{PACKAGE}', f'/data/data/{PACKAGE}'):
        raise RuntimeError('恢复目标必须是 Android 主用户下的 RandomMenu 调试版。')

    token = uuid4().hex
    stage = '.random-menu-restore-' + token
    private = RestoreTarget(directory, stage, (PRIVATE_DATA,), private=True)
    targets = [private]
    if external_roots:
        targets.append(RestoreTarget(EXTERNAL_ROOT, stage, external_roots))
    running_app(adb, private)
    print(f'目标手机：{serial}。归档校验通过，开始准备恢复。', flush=True)
    print(f'手机暂存目录名：{stage}', flush=True)
    private.prepare(adb, folder / PRIVATE_ARCHIVE, private_omissions)
    if external_roots:
        targets[1].prepare(adb, folder / EXTERNAL_ARCHIVE, external_omissions)

    staged_db = f'{stage}/new/{DB}'
    print('正在写入手机暂存数据库…', flush=True)
    remote(adb, private.command(f'''
set -e
cat > {staged_db}
rm -f {staged_db}-wal {staged_db}-shm {staged_db}-journal
'''), source=folder / 'menu.db')
    print('正在校验手机暂存数据库…', flush=True)
    stored_hash = remote(adb, private.command(f'sha256sum {staged_db}'), capture=True)
    if stored_hash.split()[0] != database_hash:
        raise RuntimeError('写入手机暂存目录的数据库校验失败。')

    live = running_app(adb, private)
    if live:
        print('正在等待 RandomMenu 切换数据并刷新界面…', flush=True)
        apply_live_restore(adb, private, token, bool(external_roots))
    else:
        print('正在替换数据…', flush=True)
        apply_restore(adb, targets, private)
    print('数据已恢复，正在清理手机暂存目录…', flush=True)
    for target in targets:
        remote(adb, target.command(f'rm -rf {stage}'))
    message = 'App 已刷新。' if live else '打开 RandomMenu 即可查看。'
    print(f'恢复完成 · 总用时 {duration(time.monotonic() - started)}。{message}', flush=True)


def main():
    parser = argparse.ArgumentParser(description='将桌面上最新的 RandomMenu 备份恢复至手机。')
    parser.add_argument('--backup', type=Path, help='指定备份文件夹')
    parser.add_argument('--serial', help='指定已授权的 adb 设备序列号')
    parser.add_argument('--check', action='store_true', help='只检查所选备份，不写入手机')
    args = parser.parse_args()
    try:
        folder = (args.backup.expanduser() if args.backup else latest_backup()).resolve()
        if args.check:
            print(f'选中的备份：{folder}', flush=True)
            validate_backup(folder)
            print('备份校验通过。')
        else:
            restore(folder, args.serial)
    except subprocess.CalledProcessError as error:
        if error.stderr:
            print(error.stderr.strip(), file=sys.stderr)
        sys.exit(f'手机操作失败（退出码 {error.returncode}）。请查看上方最后执行的步骤。')
    except (OSError, ValueError, KeyError, RuntimeError, sqlite3.Error, tarfile.TarError) as error:
        sys.exit(f'操作失败：{error}')


if __name__ == '__main__':
    main()
