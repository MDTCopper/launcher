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

/// 将日志文件同步复制到临时目录，避免写入锁或 FileProvider 目录限制
File copyLogForShare(File source, {String? fileName}) {
  final rawName = p.basename((fileName ?? p.basename(source.path)).trim());
  final targetName = (rawName.isEmpty || rawName == '.' || rawName == '..')
      ? 'log.txt'
      : rawName;
  try {
    final tempDir = Directory.systemTemp.createTempSync('copper_log_');
    final copy = File(p.join(tempDir.path, targetName));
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
