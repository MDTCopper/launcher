import 'dart:io' show Platform;
import 'dart:async';

import 'package:copper_launcher/domain/app_feedback.dart';
import 'package:copper_launcher/domain/task_log.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:flutter/foundation.dart';

///任务抽象类，需要长时间或异步运行的程序在task类中进行
///
///- 复杂任务继承 [Task]，实现 [runTask]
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

  /// 同步写入全局任务日志列表与本任务的诊断流程日志（推荐在任务子类中替代直接调 [addTaskLog]）
  void recordTaskLog(LogEntry entry) {
    addTaskLog(entry);
    addFlowLog(
      entry.describe,
      level: switch (entry.type) {
        LogType.info => TaskFlowLogLevel.info,
        LogType.success => TaskFlowLogLevel.success,
        LogType.warning => TaskFlowLogLevel.warning,
        LogType.error => TaskFlowLogLevel.error,
      },
      detail: entry.detail,
      progress: entry.progress,
    );
  }

  /// 将 [CopperIO.download] 回调的下载明细事件记入本任务流程日志
  void logDownloadEvent(
    String step, {
    DownloadLogLevel level = DownloadLogLevel.info,
    String? detail,
  }) {
    addFlowLog(
      step,
      level: switch (level) {
        DownloadLogLevel.info => TaskFlowLogLevel.info,
        DownloadLogLevel.success => TaskFlowLogLevel.success,
        DownloadLogLevel.warning => TaskFlowLogLevel.warning,
        DownloadLogLevel.error => TaskFlowLogLevel.error,
      },
      detail: detail,
    );
  }

  DateTime? _startedAt;

  String _formatElapsed(Duration duration) {
    final totalSeconds = duration.inSeconds;
    if (totalSeconds < 60) {
      return '${(duration.inMilliseconds / 1000).toStringAsFixed(1)}s';
    }
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes}m ${seconds}s';
  }

  /// 当前传输进度（下载 / 上传字节与速率），由任务卡片统一格式化呈现
  TaskTransferProgress? _transferProgress;
  TaskTransferProgress? get transferProgress => _transferProgress;

  /// 更新传输遥测并保留阶段说明（传 null 清除）
  void setTransferProgress(TaskTransferProgress? value) {
    _transferProgress = value;
  }

  /// 在总体进度里的权重（主任务自己解释）
  double weight = 1;

  bool get isSubTask => parent != null;

  static int _nextTaskSeq = 0;

  Task({DateTime? createTime, String? id}) {
    this.createTime = createTime ?? DateTime.now();
    this.id = id ?? '${this.createTime.microsecondsSinceEpoch}_${++_nextTaskSeq}';
  }

  /// 把一个任务挂到自己下面：它之后就是子任务（取消会级联）
  void attachSubTask(Task child) {
    child.parent = this;
    subTasks.add(child);
  }

  /// L5 壳层系统通知：子任务仍只写运行日志，主任务走 [AppFeedback.notify]
  void feedbackNotice({
    required String title,
    String? content,
    FeedbackTone tone = FeedbackTone.info,
    FeedbackIcon? icon,
    FeedbackAction? action,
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
          tone == FeedbackTone.danger ? .error : .info,
          removeNewlines(text),
          tag: 'Task',
        );
      }
      return;
    }
    addFlowLog(
      title,
      level: switch (tone) {
        FeedbackTone.danger => TaskFlowLogLevel.error,
        FeedbackTone.warning => TaskFlowLogLevel.warning,
        FeedbackTone.success => TaskFlowLogLevel.success,
        FeedbackTone.info => TaskFlowLogLevel.info,
      },
      detail: content,
    );
    AppFeedback.notify(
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


  /// 导出可直接发给开发者的完整任务诊断文本（含摘要头 + 全部流程步骤）
  String exportDiagnosticReport() {
    String two(int v) => v.toString().padLeft(2, '0');
    String fmtTime(DateTime t) =>
        '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
    final buf = StringBuffer()
      ..writeln('=== Copper Launcher 任务诊断日志 ===')
      ..writeln('任务：$displayTitle ($runtimeType)')
      ..writeln('状态：${statusLabel ?? '运行中'} | 进度：${formatProgress()}')
      ..writeln('时间：${createTime.toIso8601String()} | 平台：${Platform.operatingSystem}');
    if (displaySubtitle != null && displaySubtitle!.isNotEmpty) {
      buf.writeln('摘要：$displaySubtitle');
    }
    if (subTasks.isNotEmpty) {
      buf.writeln('子任务：${subTasks.length} 项');
    }
    buf.writeln('--- 流程记录（${_flowLogs.length} 条）---');
    for (final entry in _flowLogs) {
      final lvl = switch (entry.level) {
        TaskFlowLogLevel.info => 'INFO',
        TaskFlowLogLevel.success => 'OK',
        TaskFlowLogLevel.warning => 'WARN',
        TaskFlowLogLevel.error => 'ERROR',
      };
      final pct = entry.progress != null
          ? ' (${(entry.progress!.clamp(0.0, 1.0) * 100).round()}%)'
          : '';
      buf.writeln('[${fmtTime(entry.time)}] [$lvl]$pct ${entry.step}');
      if (entry.detail != null && entry.detail!.isNotEmpty) {
        for (final line in entry.detail!.split('\n')) {
          buf.writeln('    $line');
        }
      }
    }
    return buf.toString().trimRight();
  }

  /// 卡片头部的图标与标题：默认按下发处理，特殊任务（校验 / 启动 / 联机）自己覆写
  TaskIcon get displayIcon => TaskIcon.task;

  String get displayTitle => '任务';

  /// 卡片副标题（阶段说明 / 速率 / 失败原因）；默认失败时自动回退到最后一条错误日志
  String? get displaySubtitle {
    if (status == TaskStatus.failed) {
      for (final entry in _flowLogs.reversed) {
        if (entry.level == TaskFlowLogLevel.error) {
          return entry.detail ?? entry.step;
        }
      }
    }
    return null;
  }

  /// 任务专属快捷动作（由 UI 侧统一渲染为卡片底部/行内按钮，不反向依赖 UI）
  List<TaskAction> get displayActions => const <TaskAction>[];

  /// 是否支持在原任务对象上直接重试（一次性会话/启动类任务默认 false）
  bool get canRetry => false;

  /// 是否在后台（如 Android）保活并挂起系统通知（下载 / 同步等长时传输任务设为 true）
  bool get keepsAliveInBackground => false;

  String formatProgress() {
    if (progress == null) return '0.0%';
    return '${(progress! * 100).toStringAsFixed(1)} %';
  }

  ///是否还能取消：进行中或已暂停时都可以取消
  bool get canCancel =>
      status == TaskStatus.process || status == TaskStatus.paused;

  ///是否支持暂停（由各下载任务覆写）
  bool get canPause => false;

  ///是否支持从暂停状态继续（由支持真暂停的任务覆写）
  bool get canResume => status == TaskStatus.paused && canPause;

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

  void resume() {
    if (status != TaskStatus.paused) return;
    addFlowLog('继续任务', level: TaskFlowLogLevel.info, progress: progress);
    start();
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
    _startedAt = DateTime.now();
    addFlowLog('开始执行', level: TaskFlowLogLevel.info, detail: '任务类型：$runtimeType');
    updateDisplay();
    try {
      await runTask();
      final elapsed = _startedAt == null
          ? null
          : '耗时 ${_formatElapsed(DateTime.now().difference(_startedAt!))}';
      if (status == TaskStatus.completed) {
        addFlowLog(
          '任务完成',
          level: TaskFlowLogLevel.success,
          detail: elapsed,
          progress: progress,
        );
      } else if (status == TaskStatus.failed) {
        addFlowLog(
          '任务失败',
          level: TaskFlowLogLevel.error,
          detail: elapsed,
          progress: progress,
        );
      }
    } catch (error) {
      if (status != TaskStatus.cancel) {
        status = TaskStatus.failed;
      }
      final elapsed = _startedAt == null
          ? ''
          : '（耗时 ${_formatElapsed(DateTime.now().difference(_startedAt!))}）';
      addFlowLog(
        '执行异常$elapsed',
        level: TaskFlowLogLevel.error,
        detail: CopperIO.describeError(error),
        progress: progress,
      );
      rethrow;
    } finally {
      updateDisplay();
    }
  }

  ///自定义任务内容
  Future<void> runTask();
}

/// 任务语义图标（由任务抽屉 UI 映射到具体图标，避免 domain 依赖 UI 图标库）

/// 任务传输进度快照（纯数据，由 UI 侧统一按 `14.0 MB / 22.0 MB · 6.8 MB/s` 渲染）
class TaskTransferProgress {
  const TaskTransferProgress({
    required this.doneBytes,
    this.totalBytes = 0,
    this.bytesPerSecond,
    this.phase,
  });

  final int doneBytes;
  final int totalBytes;
  final int? bytesPerSecond;
  final String? phase;
}

/// 任务卡片上的纯数据快捷动作（由 UI 侧映射为按钮）
/// 任务快捷动作语义类型（UI 侧优先按语义做多语言映射，custom 回退到 label）
enum TaskActionKind { custom, openOnlinePage }

class TaskAction {
  const TaskAction({
    required this.label,
    required this.onTap,
    this.kind = TaskActionKind.custom,
    this.icon,
    this.danger = false,
  });

  final String label;
  final VoidCallback onTap;
  final TaskActionKind kind;
  final FeedbackIcon? icon;
  final bool danger;
}

enum TaskIcon {
  task,
  mod,
  lanLink,
  image,
  cloudDownload,
  cloudUpload,
  rocket,
  arrowUp,
  gameOutlined,
  game,
  search,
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
