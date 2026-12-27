import 'dart:io';

import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/domain/apk_signature_verifier.dart';
import 'package:copper_launcher/domain/bridge_runtime_options.dart';
import 'package:copper_launcher/domain/payload_import.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/archive_extract.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:path/path.dart' as p;

/// 本地已导入的一份 ANGLE 图形库条目
class AngleEntry {
  const AngleEntry({
    required this.name,
    required this.rootPath,
    required this.bytes,
    required this.soCount,
  });

  final String name;
  final String rootPath;
  final int bytes;
  final int soCount;
}

/// Android JVM 后端的 **ANGLE 图形库管理**（`<桥载荷根>/angle/<自定义名称>/`）
///
/// 对齐 `android-bridge` (`BridgeGraphics.java`)：
/// `--angle-path <目录>` 下需要包含 `libEGL_angle.so`（或 `libEGL.so`）与
/// `libGLESv2_angle.so`（或 `libGLESv2.so`），可平铺或按 `<abi>/`、`lib/<abi>/` 存放。
/// 存放在应用内部 `<bridgeRoot>/angle/` 中，确保桥进程可正常 `chmod` / `dlopen`。
class AngleLibrary {
  AngleLibrary._();

  /// 在配置（`bridgeAnglePath` / `launch-params.json`）里标识受管库的前缀
  static const String managedPrefix = 'angle:';

  static String managedKey(String name) => '$managedPrefix$name';

  static String? nameFromKey(String? raw) {
    if (raw == null || !raw.startsWith(managedPrefix)) return null;
    final name = raw.substring(managedPrefix.length).trim();
    return name.isEmpty ? null : name;
  }

  static const _archiveSuffixes = [
    '.zip',
    '.apk',
    '.tar.xz',
    '.txz',
    '.tar.gz',
    '.tgz',
  ];

  static const _eglNames = {'libEGL_angle.so', 'libEGL.so'};
  static const _glesNames = {'libGLESv2_angle.so', 'libGLESv2.so'};

  /// ANGLE 库根目录 `<bridgeRoot>/angle`
  static String angleDirPath({String? bridgeDirPath}) =>
      p.join(bridgeDirPath ?? AppPaths.bridge, 'angle');

  /// 指定名称的 ANGLE 库目录
  static String entryPathOf(String name, {String? bridgeDirPath}) =>
      p.join(angleDirPath(bridgeDirPath: bridgeDirPath), name);

  /// 校验并清理库名称：允许中英文、数字、点、下划线、短横线与空格；禁止路径穿越与斜杠
  static String sanitizeName(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) {
      throw const PayloadImportException('名称不能为空');
    }
    if (cleaned.startsWith('.') ||
        cleaned.contains('/') ||
        cleaned.contains('\\') ||
        cleaned.contains('..') ||
        cleaned.contains(':')) {
      throw const PayloadImportException('名称不能包含 /、\\、:、.. 或以点开头');
    }
    return cleaned;
  }

  /// 列出本地所有有效的 ANGLE 库条目（按名称排序）
  static List<AngleEntry> listEntries({String? bridgeDirPath}) {
    final dir = Directory(angleDirPath(bridgeDirPath: bridgeDirPath));
    if (!dir.existsSync()) return const [];
    final entries = <AngleEntry>[];
    for (final entity in dir.listSync()) {
      if (entity is! Directory) continue;
      final name = p.basename(entity.path);
      if (name.startsWith('.')) continue;
      final scan = _scanAngleDir(entity.path);
      if (!scan.valid) continue;
      entries.add(
        AngleEntry(
          name: name,
          rootPath: entity.path,
          bytes: scan.bytes,
          soCount: scan.soCount,
        ),
      );
    }
    entries.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return entries;
  }

  static List<String> localNames({String? bridgeDirPath}) => [
    for (final e in listEntries(bridgeDirPath: bridgeDirPath)) e.name,
  ];

  static bool hasEntry(String name, {String? bridgeDirPath}) {
    final dir = Directory(entryPathOf(name, bridgeDirPath: bridgeDirPath));
    return dir.existsSync() && _scanAngleDir(dir.path).valid;
  }

  /// 把配置值解析为传给 `--angle-path` 的实际目录路径：
  /// - `angle:<name>` → `<bridgeRoot>/angle/<name>`（不存在时返回 null）
  /// - 普通绝对/相对路径 → 原样返回（兼容用户手填路径）
  static String? resolvePath(String? stored, {String? bridgeDirPath}) {
    if (stored == null) return null;
    final trimmed = stored.trim();
    if (trimmed.isEmpty) return null;
    final managed = nameFromKey(trimmed);
    if (managed != null) {
      final path = entryPathOf(managed, bridgeDirPath: bridgeDirPath);
      return Directory(path).existsSync() ? path : null;
    }
    return trimmed;
  }

  /// 根据导入文件名或目录名推荐一个不与现有条目冲突的默认名称
  static String suggestImportName(String sourcePath, {String? bridgeDirPath}) {
    var base = p.basename(p.normalize(sourcePath));
    final lower = base.toLowerCase();
    for (final suffix in _archiveSuffixes) {
      if (lower.endsWith(suffix)) {
        base = base.substring(0, base.length - suffix.length);
        break;
      }
    }
    base = base.replaceAll(RegExp(r'[/\\:]+'), '-').trim();
    if (base.isEmpty || base.startsWith('.')) {
      base = 'angle';
    }
    final existing = localNames(bridgeDirPath: bridgeDirPath).toSet();
    if (!existing.contains(base)) return base;
    for (var i = 2; i < 100; i++) {
      final candidate = '$base-$i';
      if (!existing.contains(candidate)) return candidate;
    }
    return '$base-${DateTime.now().millisecondsSinceEpoch}';
  }

  /// 导入 ANGLE 压缩包（zip / tar.xz / tar.gz / apk）或已解压目录到受管库
  static Future<String> importAngle(
    String sourcePath, {
    String? name,
    void Function(String status)? onStatus,
    String? bridgeDirPath,
  }) async {
    final sourceType = FileSystemEntity.typeSync(sourcePath);
    if (sourceType == FileSystemEntityType.notFound) {
      throw const PayloadImportException('选的路径不存在，请重新选择');
    }
    if (sourceType == FileSystemEntityType.file &&
        !_archiveSuffixes.any(
          (suffix) => sourcePath.toLowerCase().endsWith(suffix),
        )) {
      throw const PayloadImportException(
        '仅支持 zip / tar.xz / tar.gz / apk 压缩包或已解压的 ANGLE 目录',
      );
    }

    final targetName = sanitizeName(
      name ?? suggestImportName(sourcePath, bridgeDirPath: bridgeDirPath),
    );
    final rootPath = bridgeDirPath ?? AppPaths.bridge;
    Directory(rootPath).createSync(recursive: true);
    final stagingDir = Directory(p.join(rootPath, 'tmp', 'angle-importing'));
    _deleteQuietly(stagingDir);
    stagingDir.createSync(recursive: true);

    try {
      if (sourceType == FileSystemEntityType.directory) {
        onStatus?.call('正在复制 ANGLE 库…');
        await _copyDirectoryContents(Directory(sourcePath), stagingDir);
      } else {
        if (sourcePath.toLowerCase().endsWith('.apk')) {
          await ApkSignatureVerifier.verifyAndWarn(
            sourcePath,
            label: p.basename(sourcePath),
          );
        }
        onStatus?.call('正在解压 ANGLE 库…');
        await extractArchive(sourcePath, stagingDir.path);
      }

      // 压缩包常套一层根目录：若根目录只有单个子目录且内容在里面，则提升一层
      final contentRoot = _unwrapSingleChildDir(stagingDir.path);
      final scan = _scanAngleDir(contentRoot);
      if (!scan.valid) {
        throw const PayloadImportException(
          '未在所选内容中找到完整的 ANGLE 库（需要同时包含 libEGL_angle.so/libEGL.so 与 libGLESv2_angle.so/libGLESv2.so）',
        );
      }

      final targetDir = Directory(
        entryPathOf(targetName, bridgeDirPath: bridgeDirPath),
      );
      await targetDir.parent.create(recursive: true);
      final backupDir = Directory(p.join(rootPath, 'tmp', 'angle-old'));
      _deleteQuietly(backupDir);
      final hadOld = targetDir.existsSync();
      if (hadOld) await targetDir.rename(backupDir.path);
      try {
        await Directory(contentRoot).rename(targetDir.path);
      } catch (e) {
        if (hadOld && backupDir.existsSync()) {
          await backupDir.rename(targetDir.path);
        }
        rethrow;
      }
      if (hadOld) _deleteQuietly(backupDir);
    } on PayloadImportException {
      rethrow;
    } catch (error) {
      addLogAndPrint(
        .warning,
        '导入 ANGLE 库失败：${removeNewlines('$error')}',
        tag: 'Bridge',
      );
      throw const PayloadImportException('导入 ANGLE 库失败：解压或复制出错');
    } finally {
      _deleteQuietly(stagingDir);
    }

    addLogAndPrint(.info, 'ANGLE 库已导入：$targetName', tag: 'Bridge');
    return targetName;
  }

  /// 重命名本地 ANGLE 库；若全局配置指向它，同步更新 `bridgeAnglePath`
  static Future<bool> renameEntry(
    String oldName,
    String newName, {
    String? bridgeDirPath,
  }) async {
    final targetName = sanitizeName(newName);
    if (oldName == targetName) return true;
    final oldDir = Directory(entryPathOf(oldName, bridgeDirPath: bridgeDirPath));
    if (!oldDir.existsSync()) return false;
    final newDir = Directory(
      entryPathOf(targetName, bridgeDirPath: bridgeDirPath),
    );
    if (newDir.existsSync()) {
      throw PayloadImportException('已存在同名 ANGLE 库：$targetName');
    }
    await oldDir.rename(newDir.path);

    final options = BridgeRuntimeOptions.load(bridgeDirPath: bridgeDirPath);
    if (options.bridgeAnglePath == managedKey(oldName)) {
      options.bridgeAnglePath = managedKey(targetName);
      await options.save(bridgeDirPath: bridgeDirPath);
    }
    return true;
  }

  /// 删除本地 ANGLE 库；若全局配置指向它，同步清空
  static Future<bool> deleteEntry(
    String name, {
    String? bridgeDirPath,
  }) async {
    final dir = Directory(entryPathOf(name, bridgeDirPath: bridgeDirPath));
    if (!dir.existsSync()) return false;
    _deleteQuietly(dir);

    final options = BridgeRuntimeOptions.load(bridgeDirPath: bridgeDirPath);
    if (options.bridgeAnglePath == managedKey(name)) {
      options.bridgeAnglePath = '';
      await options.save(bridgeDirPath: bridgeDirPath);
    }
    return !dir.existsSync();
  }

  static String _unwrapSingleChildDir(String dirPath) {
    final dir = Directory(dirPath);
    if (!dir.existsSync()) return dirPath;
    final children = dir.listSync();
    if (children.length == 1 && children.first is Directory) {
      final sub = children.first as Directory;
      final subName = p.basename(sub.path).toLowerCase();
      // 保留 lib/ 或 ABI 子目录（如 arm64-v8a）不被剥掉，供 BridgeGraphics 按 ABI 查
      const keepNames = {
        'lib',
        'arm64-v8a',
        'armeabi-v7a',
        'x86_64',
        'x86',
      };
      if (!keepNames.contains(subName)) {
        return sub.path;
      }
    }
    return dirPath;
  }

  static ({bool valid, int bytes, int soCount}) _scanAngleDir(String dirPath) {
    final dir = Directory(dirPath);
    if (!dir.existsSync()) return (valid: false, bytes: 0, soCount: 0);
    var hasEgl = false;
    var hasGles = false;
    var bytes = 0;
    var soCount = 0;
    try {
      for (final entity in dir.listSync(recursive: true, followLinks: false)) {
        if (entity is! File) continue;
        final base = p.basename(entity.path);
        bytes += entity.lengthSync();
        if (base.endsWith('.so')) {
          soCount++;
          if (_eglNames.contains(base)) hasEgl = true;
          if (_glesNames.contains(base)) hasGles = true;
        }
      }
    } catch (_) {
      return (valid: false, bytes: 0, soCount: 0);
    }
    return (valid: hasEgl && hasGles, bytes: bytes, soCount: soCount);
  }

  static Future<void> _copyDirectoryContents(
    Directory sourceDir,
    Directory targetDir,
  ) async {
    await targetDir.create(recursive: true);
    await for (final entity in sourceDir.list(
      recursive: true,
      followLinks: false,
    )) {
      final relativePath = p.relative(entity.path, from: sourceDir.path);
      final targetPath = p.join(targetDir.path, relativePath);
      if (entity is Directory) {
        await Directory(targetPath).create(recursive: true);
      } else if (entity is File) {
        await Directory(p.dirname(targetPath)).create(recursive: true);
        await entity.copy(targetPath);
      }
    }
  }

  static void _deleteQuietly(FileSystemEntity entity) {
    try {
      if (entity.existsSync()) entity.deleteSync(recursive: true);
    } catch (error) {
      addLogAndPrint(
        .warning,
        '清理 ANGLE 库失败 ${entity.path}：${removeNewlines('$error')}',
        tag: 'Bridge',
      );
    }
  }
}
