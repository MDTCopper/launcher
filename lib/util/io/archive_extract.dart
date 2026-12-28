import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

import 'log.dart';

/// 压缩包解压（zip / tar.gz / tar.xz），桌面 JDK 与 Android 桥的载荷共用
///
/// 解压与解码运行在后台 Isolate 中，避免大包（130–220MB JDK/JRE）阻塞主 UI 线程；
/// zip 使用流式解码避免整包读入内存；Linux / macOS 保留原归档中的可执行权限位；
/// 每个条目均校验目标路径，越界条目跳过并记警告
Future<void> extractArchive(String archivePath, String extractDirPath) async {
  final result = await Isolate.run(
    () => _extractInBackground(archivePath, extractDirPath),
  );
  for (final skipped in result.skippedEntries) {
    addLog(.warning, '压缩包条目路径不合法，已跳过：$skipped', tag: 'Archive');
  }
  if (!Platform.isWindows && result.executablePaths.isNotEmpty) {
    await _markFilesExecutable(result.executablePaths);
  }
}

({List<String> skippedEntries, List<String> executablePaths})
_extractInBackground(String archivePath, String extractDirPath) {
  final lower = archivePath.toLowerCase();
  final rootPath = p.normalize(p.absolute(extractDirPath));
  final skipped = <String>[];
  final executables = <String>[];

  if (lower.endsWith('.zip')) {
    final input = InputFileStream(archivePath);
    Archive? archive;
    try {
      archive = ZipDecoder().decodeStream(input);
      _writeArchiveEntries(archive, rootPath, skipped, executables);
    } finally {
      archive?.clearSync();
      input.closeSync();
    }
    return (skippedEntries: skipped, executablePaths: executables);
  }

  final bytes = File(archivePath).readAsBytesSync();
  final Archive archive;
  if (lower.endsWith('.tar.gz') || lower.endsWith('.tgz')) {
    archive = TarDecoder().decodeBytes(GZipDecoder().decodeBytes(bytes));
  } else if (lower.endsWith('.tar.xz') || lower.endsWith('.txz')) {
    archive = TarDecoder().decodeBytes(XZDecoder().decodeBytes(bytes));
  } else {
    throw ArgumentError('不认识的压缩包：$archivePath');
  }

  try {
    _writeArchiveEntries(archive, rootPath, skipped, executables);
  } finally {
    archive.clearSync();
  }
  return (skippedEntries: skipped, executablePaths: executables);
}

const int _maxArchiveEntries = 10000;
const int _maxArchiveEntryBytes = 512 * 1024 * 1024;
const int _maxArchiveTotalBytes = 2 * 1024 * 1024 * 1024;

void _writeArchiveEntries(
  Archive archive,
  String rootPath,
  List<String> skipped,
  List<String> executables,
) {
  if (archive.files.length > _maxArchiveEntries) {
    throw const FormatException('压缩包条目数量超过安全上限');
  }
  var totalBytes = 0;

  for (final file in archive.files) {
    if (!file.isFile) continue;
    if (file.size > _maxArchiveEntryBytes) {
      throw const FormatException('压缩包单文件体积超过安全上限');
    }

    final targetPath = _safeTargetPath(rootPath, file.name);
    if (targetPath == null) {
      skipped.add(file.name);
      continue;
    }

    final outputFile = File(targetPath);
    if (!outputFile.parent.existsSync()) {
      outputFile.parent.createSync(recursive: true);
    }
    final output = OutputFileStream(targetPath);
    try {
      file.writeContent(output);
    } finally {
      output.closeSync();
    }

    final writtenBytes = outputFile.lengthSync();
    if (writtenBytes > _maxArchiveEntryBytes) {
      try {
        outputFile.deleteSync();
      } catch (_) {}
      throw const FormatException('压缩包单文件解压体积超过安全上限');
    }
    totalBytes += writtenBytes;
    if (totalBytes > _maxArchiveTotalBytes) {
      try {
        outputFile.deleteSync();
      } catch (_) {}
      throw const FormatException('压缩包总解压体积超过安全上限');
    }

    if (!Platform.isWindows && (file.mode & 0x111) != 0) {
      executables.add(targetPath);
    }
  }
}

Future<void> _markFilesExecutable(List<String> paths) async {
  // 分批 chmod 避免超长命令行限制
  const batchSize = 100;
  for (var i = 0; i < paths.length; i += batchSize) {
    final end = (i + batchSize < paths.length) ? i + batchSize : paths.length;
    try {
      await Process.run('chmod', ['+x', ...paths.sublist(i, end)]);
    } catch (_) {}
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
