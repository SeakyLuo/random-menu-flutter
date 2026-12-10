import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:archive/archive_io.dart';
import '../../core/menu_store.dart';
import '../../core/models.dart';
import '../../core/tag_patterns.dart';
import '../../core/photo_storage.dart';
import 'legacy_import.dart';

Iterable<List<String>> _imageLists(MenuData data) sync* {
  yield data.legacyImagePaths;
  if (data.recipeDraft != null) yield data.recipeDraft!.imagePaths;
  for (final recipe in data.recipes) {
    yield recipe.imagePaths;
  }
  for (final restaurant in data.restaurants) {
    for (final visit in restaurant.records) {
      yield visit.imagePaths;
      for (final item in visit.items) {
        yield item.imagePaths;
      }
    }
  }
}

class PreparedBackup {
  PreparedBackup._(this.data, this.photos, this.summary, this._directory);
  final String summary;
  final MenuData data;
  final Map<String, String> photos;
  final Directory _directory;
  bool _restored = false;

  Future<void> dispose() async {
    if (!_restored) await _directory.delete(recursive: true);
  }
}

class BackupService {
  static Future<Uint8List> export(MenuData source) async {
    final data = MenuData.fromJson(
      jsonDecode(jsonEncode(source.toJson())) as Map<String, dynamic>,
    );
    final photos = <String, Uint8List>{};
    final sources = <String, Uint8List>{};
    final paths = <String, String>{};
    for (final list in _imageLists(data)) {
      for (var i = 0; i < list.length; i++) {
        final original = list[i];
        if (!paths.containsKey(original)) {
          final name = 'photos/${newId()}.${original.split('.').last}';
          photos[name] = await File(original).readAsBytes();
          final source = PhotoStorage.sourceFile(original);
          if (await source.exists()) sources[name] = await source.readAsBytes();
          paths[original] = name;
        }
        list[i] = paths[original]!;
      }
    }
    final json = jsonEncode(data.toJson());
    return Isolate.run(() {
      final archive = Archive()..addFile(ArchiveFile.string('menu.json', json));
      for (final entry in photos.entries) {
        archive.addFile(ArchiveFile.bytes(entry.key, entry.value));
      }
      for (final entry in sources.entries) {
        archive.addFile(
          ArchiveFile.bytes('${entry.key}.source.json', entry.value),
        );
      }
      return ZipEncoder().encodeBytes(archive);
    });
  }

  static Future<PreparedBackup> read(File file, Directory parent) async {
    final directory = await parent.createTemp('restore_');
    var ready = false;
    try {
      final backup = await Isolate.run(() => _readFile(file, directory));
      try {
        await validateLegacyPatterns(backup.data.patternTagRules.keys.toList());
      } on FormatException catch (error) {
        throw FormatException('备份中的标签规则无法在当前设备使用：${error.message}');
      }
      ready = true;
      return backup;
    } finally {
      if (!ready) await directory.delete(recursive: true);
    }
  }

  static PreparedBackup _readFile(File file, Directory directory) {
    final input = InputFileStream(file.path);
    try {
      final archive = ZipDecoder().decodeStream(
        input,
        verify: true,
        throwOnError: true,
      );
      final manifest = archive.findFile('menu.json');
      if (manifest == null) {
        final legacy = parseLegacyArchive(archive);
        return PreparedBackup._(
          legacy.data,
          _extractPhotos(legacy.photos, directory),
          legacy.summary,
          directory,
        );
      }
      final data = MenuData.fromJson(
        jsonDecode(utf8.decode(manifest.content)) as Map<String, dynamic>,
      );
      if (archive.findFile('RandomMenuSettings.json') != null) {
        throw const FormatException('备份混有不同版本的内容，无法明确恢复范围。');
      }
      final recipeIds = data.recipes.map((r) => r.id).toSet();
      final restaurantIds = data.restaurants.map((r) => r.id).toSet();
      if (recipeIds.length != data.recipes.length ||
          restaurantIds.length != data.restaurants.length ||
          data.selectedMenu.any((id) => !recipeIds.contains(id)) ||
          data.selectedMenu.toSet().length != data.selectedMenu.length ||
          !const ['system', 'light', 'dark'].contains(data.themeMode)) {
        throw const FormatException('备份内容不完整，无法恢复。');
      }
      final photos = <String, ArchiveFile>{};
      for (final name in _imageLists(data).expand((paths) => paths).toSet()) {
        final photo = archive.findFile(name);
        if (!name.startsWith('photos/') ||
            photo == null ||
            !photo.isFile ||
            photo.isSymbolicLink) {
          throw const FormatException('备份缺少照片，无法完整恢复。');
        }
        photos[name] = photo;
      }
      return PreparedBackup._(
        data,
        _extractPhotos(photos, directory, archive: archive),
        '本应用备份：${data.recipes.length} 道菜谱、${data.restaurants.length} 家餐厅、${photos.length} 张照片。',
        directory,
      );
    } finally {
      input.closeSync();
    }
  }

  static Map<String, String> _extractPhotos(
    Map<String, ArchiveFile> photos,
    Directory directory, {
    Archive? archive,
  }) {
    final paths = <String, String>{};
    for (final photo in photos.entries) {
      final extension = photo.key.split('/').last.split('.').last;
      if (extension.contains('\\')) {
        throw const FormatException('备份的照片路径格式不正确，无法完整恢复。');
      }
      final destination = '${directory.path}/${newId()}.$extension';
      _extractFile(photo.value, destination);
      final source = archive?.findFile('${photo.key}.source.json');
      if (source != null) {
        if (!source.isFile || source.isSymbolicLink) {
          throw const FormatException('备份的照片来源信息无法读取。');
        }
        _extractFile(source, PhotoStorage.sourceFile(destination).path);
      }
      paths[photo.key] = destination;
    }
    return paths;
  }

  static void _extractFile(ArchiveFile entry, String destination) {
    final output = OutputFileStream(destination);
    try {
      entry.writeContent(output);
    } finally {
      output.closeSync();
    }
  }

  static Future<void> restore(
    MenuStore store,
    PreparedBackup backup, {
    void Function()? checkCurrent,
  }) async {
    for (final list in _imageLists(backup.data)) {
      for (var i = 0; i < list.length; i++) {
        list[i] = backup.photos[list[i]]!;
      }
    }
    await store.replace(backup.data, checkCurrent: checkCurrent);
    backup._restored = true;
  }
}
