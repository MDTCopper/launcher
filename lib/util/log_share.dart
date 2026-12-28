import 'dart:io';
import 'dart:ui';

import 'package:copper_launcher/util/file_drag_out.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:path/path.dart' as p;

/// 从候选文件里挑出最近修改的一个存在文件
File? latestExistingFile(Iterable<File> candidates) {
  File? latest;
  DateTime? latestTime;
  for (final file in candidates) {
    try {
      if (!file.existsSync()) continue;
      final modified = file.lastModifiedSync();
      if (latestTime == null || modified.isAfter(latestTime)) {
        latest = file;
        latestTime = modified;
      }
    } catch (_) {
      continue;
    }
  }
  return latest;
}

const String _shareTempDirName = 'copper_log_share';
const Duration _shareTempMaxAge = Duration(hours: 24);

/// 清理超过时效的日志分享临时副本
void _pruneStaleLogShareCopies(Directory dir) {
  try {
    final cutoff = DateTime.now().subtract(_shareTempMaxAge);
    for (final entity in dir.listSync()) {
      if (entity is! File) continue;
      try {
        if (entity.lastModifiedSync().isBefore(cutoff)) {
          entity.deleteSync();
        }
      } catch (_) {}
    }
  } catch (_) {}
}

/// 将日志文件同步复制到临时目录，避免写入锁或 FileProvider 目录限制
File copyLogForShare(File source, {String? fileName}) {
  final rawName = p.basename((fileName ?? p.basename(source.path)).trim());
  final targetName = (rawName.isEmpty || rawName == '.' || rawName == '..')
      ? 'log.txt'
      : rawName;
  try {
    final shareDir = Directory(
      p.join(Directory.systemTemp.path, _shareTempDirName),
    );
    if (!shareDir.existsSync()) {
      shareDir.createSync(recursive: true);
    } else {
      _pruneStaleLogShareCopies(shareDir);
    }
    final copy = File(p.join(shareDir.path, targetName));
    source.copySync(copy.path);
    return copy;
  } catch (error) {
    addLog(.warning, '复制日志文件用于分享/拖出失败：$error', tag: 'Share');
    return source;
  }
}

/// 桌面端原生拖出单个日志文件（从临时副本拖出，避免占用正在写入的日志）
Future<bool> dragOutLogFile(
  File? source, {
  required Offset globalPosition,
  String? fileName,
}) async {
  if (!FileDragOut.isSupported || source == null || !source.existsSync()) {
    return false;
  }
  final shareFile = copyLogForShare(source, fileName: fileName);
  return FileDragOut.start([shareFile.path], globalPosition: globalPosition);
}
