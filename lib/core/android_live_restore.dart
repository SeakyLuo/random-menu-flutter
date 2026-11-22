import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'menu_store.dart';

class AndroidLiveRestore {
  AndroidLiveRestore._(this.supportDirectory, this._exchange);

  final Directory supportDirectory;
  final Directory _exchange;
  bool _handling = false;

  Directory get _appDirectory => supportDirectory.parent;
  File get _request => File('${_exchange.path}/request.json');

  static Future<AndroidLiveRestore?> prepare() async {
    if (!kDebugMode || !Platform.isAndroid) return null;
    final support = await getApplicationSupportDirectory();
    final lock = Directory('${support.parent.path}/.random-menu-restore-lock');
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (await lock.exists()) {
      if (DateTime.now().isAfter(deadline)) {
        throw StateError('上一次备份切换尚未结束。');
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    final exchange = await Directory(
      '${support.parent.path}/.random-menu-live-restore',
    ).create();
    final restore = AndroidLiveRestore._(support, exchange);
    await restore._recoverInterruptedSwitch();
    return restore;
  }

  Future<void> listen(MenuStore store) async {
    _exchange
        .watch(events: FileSystemEvent.create | FileSystemEvent.move)
        .listen((event) {
          final path = event is FileSystemMoveEvent
              ? event.destination
              : event.path;
          if (path == _request.path) unawaited(_handle(store));
        });
    await File('${_exchange.path}/ready').writeAsString('$pid', flush: true);
    unawaited(_handle(store));
  }

  Future<_RestoreRequest> _readRequest() async {
    final body =
        jsonDecode(await _request.readAsString()) as Map<String, dynamic>;
    final token = body['token'] as String;
    if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(token)) {
      throw const FormatException('恢复请求格式错误。');
    }
    final stage = '.random-menu-restore-$token';
    final privateStage = Directory('${_appDirectory.path}/$stage');
    final targets = [
      _RestoreTarget(
        privateStage,
        supportDirectory,
        'random_menu',
        archivePath: 'files/random_menu',
      ),
      if (body['external'] as bool)
        _RestoreTarget(
          Directory('$_externalDirectory/$stage'),
          Directory(_externalDirectory),
          'files',
        ),
    ];
    return _RestoreRequest(token, privateStage, targets);
  }

  File _response(String token) => File('${_exchange.path}/$token.json');

  Future<void> _respond(String token, {String? error}) async {
    final response = _response(token);
    final temporary = File('${response.path}.tmp');
    await temporary.writeAsString(
      jsonEncode({'success': error == null, 'error': error}),
      flush: true,
    );
    await temporary.rename(response.path);
  }

  Future<void> _recoverInterruptedSwitch() async {
    if (!await _request.exists()) return;
    final request = await _readRequest();
    final response = _response(request.token);
    final hasResponse = await response.exists();
    final committed =
        hasResponse &&
        (jsonDecode(await response.readAsString()) as Map)['success'] == true;
    if (!committed && await request.applying.exists()) {
      await request.rollback();
      await _respond(request.token, error: '恢复期间 App 已退出，已还原原数据。');
      await _request.delete();
    } else if (hasResponse) {
      await _request.delete();
    }
  }

  Future<void> _handle(MenuStore store) async {
    if (_handling) return;
    _handling = true;
    try {
      while (await _request.exists()) {
        final request = await _readRequest();
        if (await _response(request.token).exists()) return;
        try {
          await store.restoreFromDisk(
            install: request.install,
            rollback: request.rollback,
            commit: () => _respond(request.token),
          );
        } catch (error, stack) {
          debugPrint('Android restore failed: $error\n$stack');
          await _respond(request.token, error: '$error');
          if (await request.applying.exists()) return;
        }
        await _request.delete();
      }
    } finally {
      _handling = false;
    }
  }
}

const _externalDirectory =
    '/storage/emulated/0/Android/data/com.seakyluo.random_menu';

class _RestoreRequest {
  const _RestoreRequest(this.token, this.stage, this.targets);

  final String token;
  final Directory stage;
  final List<_RestoreTarget> targets;
  File get applying => File('${stage.path}/applying');

  Future<void> install() async {
    for (final target in targets) {
      if (!await target.next.exists()) {
        throw const FileSystemException('手机暂存数据不完整。');
      }
    }
    await applying.writeAsString('', flush: true);
    for (final target in targets) {
      await target.install();
    }
  }

  Future<void> rollback() async {
    if (!await applying.exists()) return;
    for (final target in targets.reversed) {
      await target.rollback();
    }
    await applying.delete();
  }
}

class _RestoreTarget {
  const _RestoreTarget(
    this.stage,
    this.parent,
    this.name, {
    String? archivePath,
  }) : archivePath = archivePath ?? name;

  final Directory stage;
  final Directory parent;
  final String name;
  final String archivePath;

  String get live => '${parent.path}/$name';
  Directory get next => Directory('${stage.path}/new/$archivePath');
  Directory get previous => Directory('${stage.path}/old/$archivePath');

  Future<void> install() async {
    final current = Directory(live);
    if (await current.exists()) await current.rename(previous.path);
    await next.rename(live);
  }

  Future<void> rollback() async {
    final current = Directory(live);
    if (!await next.exists() && await current.exists()) {
      await current.rename(next.path);
    }
    if (await previous.exists()) await previous.rename(live);
  }
}
