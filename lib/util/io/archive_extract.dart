import 'dart:io';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

import 'log.dart';

/// 压缩包解压（zip / tar.gz / tar.xz），桌面 JDK 与 Android 桥的载荷共用
///
/// 解出来的条目权限位一律不带（桥会自己把 `.so` 改成可执行 + 只读；
/// 桥 0.1.3 及更早的构建要宿主管，见《android-bridge 使用文档》§3.7）
///
/// 每个条目先过一遍路径校验：绝对路径 / 盘符 / UNC / 含 `..` 越界的条目跳过并记警告，
/// 不让一个坏条目把整包解压拖失败
Future<void> extractArchive(String archivePath, String extractDirPath) async {
  final bytes = await File(archivePath).readAsBytes();
  final lower = archivePath.toLowerCase();

  final Archive archive;
  if (lower.endsWith('.zip')) {
    archive = ZipDecoder().decodeBytes(bytes);
  } else if (lower.endsWith('.tar.gz') || lower.endsWith('.tgz')) {
    archive = TarDecoder().decodeBytes(GZipDecoder().decodeBytes(bytes));
  } else if (lower.endsWith('.tar.xz') || lower.endsWith('.txz')) {
    archive = TarDecoder().decodeBytes(XZDecoder().decodeBytes(bytes));
  } else {
    throw ArgumentError('不认识的压缩包：$archivePath');
  }

  await _extractToDisk(archive, extractDirPath);
}

const int _maxArchiveEntries = 10000;
const int _maxArchiveEntryBytes = 512 * 1024 * 1024;
const int _maxArchiveTotalBytes = 2 * 1024 * 1024 * 1024;

Future<void> _extractToDisk(Archive archive, String extractDirPath) async {
  if (archive.files.length > _maxArchiveEntries) {
    throw const FormatException('压缩包条目数量超过安全上限');
  }
  final rootPath = p.normalize(p.absolute(extractDirPath));
  var totalBytes = 0;

  for (final file in archive.files) {
    if (!file.isFile) continue;
    if (file.size > _maxArchiveEntryBytes) {
      throw const FormatException('压缩包单文件体积超过安全上限');
    }

    final targetPath = _safeTargetPath(rootPath, file.name);
    if (targetPath == null) {
      addLog(.warning, '压缩包条目路径不合法，已跳过：${file.name}', tag: 'Archive');
      continue;
    }

    final content = file.content as List<int>;
    if (content.length > _maxArchiveEntryBytes) {
      throw const FormatException('压缩包单文件解压体积超过安全上限');
    }
    totalBytes += content.length;
    if (totalBytes > _maxArchiveTotalBytes) {
      throw const FormatException('压缩包总解压体积超过安全上限');
    }

    final outputFile = File(targetPath);
    if (!await outputFile.parent.exists()) {
      await outputFile.parent.create(recursive: true);
    }
    await outputFile.writeAsBytes(content);
  }
}

/// 把条目名落到目标目录内的绝对路径；绝对路径 / 盘符 / UNC / `..` 越界一律给 null
String? _safeTargetPath(String rootPath, String entryName) {
  final unified = entryName.trim().replaceAll('\\', '/');
  if (unified.isEmpty || unified.contains('\x00')) return null;
  // `p.posix` 认不出盘符与 UNC，单独拦一次（`C:/x`、`C:x`、`//server/share`）
  if (_driveLetterPath.hasMatch(unified) ||
      unified.startsWith('//') ||
      unified.contains(':')) {
    return null;
  }
  if (p.posix.isAbsolute(unified)) return null;

  final normalized = p.posix.normalize(unified);
  if (normalized == '.' || normalized == '..' || normalized.startsWith('../')) {
    return null;
  }

  final targetPath = p.normalize(
    p.joinAll([rootPath, ...normalized.split('/')]),
  );
  // 兜底再核一次：解出来的文件必须还在目标目录里
  if (!p.isWithin(rootPath, targetPath)) return null;
  return targetPath;
}

final RegExp _driveLetterPath = RegExp(r'^[A-Za-z]:');
