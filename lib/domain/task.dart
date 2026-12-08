import 'dart:async';

import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:flutter/material.dart';

///任务抽象类，需要长时间或异步运行的程序在task类中进行
///
///- 复杂任务继承 [Task]，实现 [runTask] 与 [buildDisplayWidget]
///- 需要并进一个主任务的步骤用 [attachSubTask] 挂成子任务
abstract class Task implements Listenable {
  late final String id;
  TaskStatus status = TaskStatus.pending; //创建时为待定，需要外部启动
  double? progress;

  ///若不自己设定，则默认为任务当前创建时间
  late final DateTime createTime;

  final Set<VoidCallback> listeners = {};

  /// 所属主任务：非空说明这是**子任务** —— 不进 `TaskManager`、不单独占卡片、不发用户通知
  Task? parent;

  /// 挂在主任务下面的子任务（按 [weight] 折算总体进度由主任务自己算）
  final List<Task> subTasks = [];

  /// 任务级流程日志（仅保存在任务实例内，不写入启动器全局 Log 文件）
  final List<TaskFlowLogEntry> _flowLogs = <TaskFlowLogEntry>[];

  /// 供 UI 响应式监听该任务的流程日志
  final ValueNotifier<List<TaskFlowLogEntry>> flowLogsNotifier =
      ValueNotifier<List<TaskFlowLogEntry>>(const <TaskFlowLogEntry>[]);

  List<TaskFlowLogEntry> get flowLogs => List.unmodifiable(_flowLogs);

  /// 记录一条任务级流程日志（绝不写入启动器全局 Log）
  ///
  /// 子任务记录的步骤会同步汇入所属主任务的流程日志，方便在主卡「查看日志」
  /// 看到完整执行过程。
  void addFlowLog(
    String step, {
    TaskFlowLogLevel level = TaskFlowLogLevel.info,
    String? detail,
    double? progress,
  }) {
    final normalizedStep = removeNewlines(step).trim();
    if (normalizedStep.isEmpty) return;
    final entry = TaskFlowLogEntry(
      time: DateTime.now(),
      level: level,
      step: normalizedStep,
      detail: detail?.trim().isEmpty == true ? null : detail,
      progress: progress ?? this.progress,
    );
    _flowLogs.add(entry);
    flowLogsNotifier.value = List.unmodifiable(_flowLogs);
    if (isSubTask && parent != null) {
      parent!.addFlowLog(
        '[$displayTitle] $normalizedStep',
        level: level,
        detail: entry.detail,
        progress: entry.progress,
      );
    }
  }

  /// 在总体进度里的权重（主任务自己解释）
  double weight = 1;

  bool get isSubTask => parent != null;

  Task({DateTime? createTime, String? id}) {
    this.createTime = createTime ?? DateTime.now();
    this.id = id ?? this.createTime.hashCode.toString();
  }

  /// 把一个任务挂到自己下面：它之后就是子任务（取消会级联）
  void attachSubTask(Task child) {
    child.parent = this;
    subTasks.add(child);
  }

  /// 子任务不发通知，只留一行日志；主任务照常弹
  void notice({
    IconData? icon,
    String? title,
    String? content,
    Duration duration = const Duration(seconds: 5),
  }) {
    if (isSubTask) {
      final text = [
        title,
        content,
      ].whereType<String>().where((value) => value.isNotEmpty).join('：');
      if (text.isNotEmpty) {
        addLog(.info, removeNewlines(text), tag: 'Task');
      }
      return;
    }
    // ignore: deprecated_member_use_from_same_package
    addNotice(icon: icon, title: title, content: content, duration: duration);
  }

  /// L5 壳层系统通知：子任务仍只写运行日志，主任务走 [showFeedbackNotice]
  void feedbackNotice({
    required String title,
    String? content,
    CuNoticeTone tone = CuNoticeTone.info,
    IconData? icon,
    CuNoticeAction? action,
    String? groupKey,
    bool sticky = false,
    Duration? duration,
    bool? writeLog,
  }) {
    if (isSubTask) {
      final text = [
        title,
        content,
      ].whereType<String>().where((value) => value.isNotEmpty).join('：');
      if (text.isNotEmpty) {
        addLog(
          tone == CuNoticeTone.danger ? .error : .info,
          removeNewlines(text),
          tag: 'Task',
        );
      }
      return;
    }
    showFeedbackNotice(
      title: title,
      content: content,
      tone: tone,
      icon: icon,
      action: action,
      groupKey: groupKey,
      sticky: sticky,
      duration: duration,
      writeLog: writeLog,
    );
  }

  @override
  void addListener(VoidCallback listener) => listeners.add(listener);

  @override
  void removeListener(VoidCallback listener) => listeners.remove(listener);

  /// 卡片头部的图标与标题：默认按下发处理，特殊任务（校验 / 启动 / 联机）自己覆写
  IconData get displayIcon => Icons.task;

  String get displayTitle => '任务';

  String formatProgress() {
    if (progress == null) return '0.0%';
    return '${(progress! * 100).toStringAsFixed(1)} %';
  }

  ///是否还能取消：只有进行中才有意义，任务结束后请求 / 进程都不在了
  bool get canCancel => status == TaskStatus.process;

  ///状态简称，标在卡片标题右侧
  String? get statusLabel => switch (status) {
    TaskStatus.pending => '待启动',
    TaskStatus.process => null,
    TaskStatus.completed => '已完成',
    TaskStatus.failed => '失败',
    TaskStatus.paused => '已暂停',
    TaskStatus.cancel => '已取消',
  };

  ///需更新任务呈现信息时调用
  void updateDisplay() {
    for (final it in List<VoidCallback>.of(listeners)) {
      if (listeners.contains(it)) it.call();
    }
  }

  void cancel() {
    if (status == TaskStatus.cancel) {
      debugPrint('重复取消');
      return;
    }
    status = TaskStatus.cancel;
    addFlowLog('任务已取消', level: TaskFlowLogLevel.warning, progress: progress);
    // 子任务跟着一起停：主卡上的 ✕ 要能让正在下的那一份也停
    for (final child in subTasks) {
      child.cancel();
    }
    updateDisplay();
  }

  void pause() {
    if (status == TaskStatus.paused) {
      debugPrint('重复暂停');
      return;
    }
    status = TaskStatus.paused;
    addFlowLog('任务已暂停', level: TaskFlowLogLevel.warning, progress: progress);
    updateDisplay();
  }

  void start() {
    unawaited(startAsync());
  }

  /// 可等待的启动：`await` 它就知道这一轮真的跑完了（子任务 / 需要串联的流程用）
  Future<void> startAsync() async {
    if (status == TaskStatus.process) {
      debugPrint('重复开始');
      return;
    }
    status = TaskStatus.process;
    addFlowLog('开始执行', level: TaskFlowLogLevel.info);
    updateDisplay();
    try {
      await runTask();
      if (status == TaskStatus.completed) {
        addFlowLog(
          '任务完成',
          level: TaskFlowLogLevel.success,
          progress: progress,
        );
      } else if (status == TaskStatus.failed) {
        addFlowLog(
          '任务失败',
          level: TaskFlowLogLevel.error,
          progress: progress,
        );
      }
    } catch (error) {
      addFlowLog(
        '执行异常',
        level: TaskFlowLogLevel.error,
        detail: removeNewlines('$error'),
        progress: progress,
      );
      rethrow;
    } finally {
      updateDisplay();
    }
  }

  ///呈现在信息栏位的组件
  Widget buildDisplayWidget(BuildContext context);

  ///自定义任务内容
  Future<void> runTask();
}

enum TaskStatus { pending, process, completed, failed, paused, cancel }

enum TaskFlowLogLevel { info, success, warning, error }

/// 单条任务流程日志：记录某个任务内部各阶段步骤，不写入全局日志文件
class TaskFlowLogEntry {
  const TaskFlowLogEntry({
    required this.time,
    required this.level,
    required this.step,
    this.detail,
    this.progress,
  });

  final DateTime time;
  final TaskFlowLogLevel level;
  final String step;
  final String? detail;
  final double? progress;
}
