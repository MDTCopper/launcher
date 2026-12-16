import 'package:flutter/foundation.dart';

void addTaskLog(LogEntry entry) => TaskLogManager.addLog(entry);

/// 日志管理：全局共享，[logNotifier] 供列表监听
///
/// 上限 [_kMaxLogs]：99
class TaskLogManager {
  static final _instance = TaskLogManager._();
  const TaskLogManager._();
  factory TaskLogManager() => _instance;

  /// 日志条数上限
  static const int _kMaxLogs = 99;

  static final ValueNotifier<List<LogEntry>> logNotifier = ValueNotifier([]);

  static List<LogEntry> get logList => logNotifier.value;

  static void addLog(LogEntry entry) {
    final current = logNotifier.value;
    if (current.length >= _kMaxLogs) {
      logNotifier.value = List.of(current.skip(1))..add(entry);
      return;
    }
    logNotifier.value = List.of(current)..add(entry);
  }

  static void removeAll() {
    logNotifier.value = [];
  }
}

enum LogType { info, success, error, warning }

class LogEntry {
  final LogType type;
  final String describe;
  final DateTime time;

  /// 等宽详情（堆栈 / 命令输出），给了就能在日志条目里展开查看
  final String? detail;

  /// 0~1 的过程进度（下载 / 解压），给了就显示进度条
  final double? progress;

  /// 正文用等宽字体
  final bool mono;

  LogEntry(
    this.type,
    this.describe, {
    this.detail,
    this.progress,
    this.mono = false,
  }) : time = DateTime.now();
}
