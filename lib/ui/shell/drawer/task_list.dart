import 'dart:async';

import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_log_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_progress.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:copper_launcher/ui/theme/cu_icons.dart';

class TaskList extends StatefulWidget {
  const TaskList({super.key, this.onViewLogs});

  /// 点击任务卡片「查看日志」时切换到日志页签
  final VoidCallback? onViewLogs;

  @override
  State<StatefulWidget> createState() => _TaskListState();
}

class _TaskListState extends State<TaskList> {
  /// 已在界面上清除的已完成任务 ID（跨页签切换保持）
  static final Set<String> _dismissedTaskIds = <String>{};
  static final DateFormat _timeFormat = DateFormat('HH:mm:ss');

  List<Task> _tasks = <Task>[];
  StreamSubscription<List<Task>>? _taskSubscription;

  @override
  void initState() {
    super.initState();
    _syncTasks(taskManager.currentTasks, notify: false);
    _taskSubscription = taskManager.stream.listen((tasks) {
      if (!mounted) return;
      _syncTasks(tasks);
    });
  }

  @override
  void dispose() {
    _taskSubscription?.cancel();
    super.dispose();
  }

  static bool _isFinished(Task task) =>
      task.status == TaskStatus.completed ||
      task.status == TaskStatus.failed ||
      task.status == TaskStatus.cancel;

  static int _statusPriority(TaskStatus status) => switch (status) {
    TaskStatus.process => 0,
    TaskStatus.pending => 1,
    TaskStatus.paused => 2,
    TaskStatus.failed => 3,
    TaskStatus.cancel => 4,
    TaskStatus.completed => 5,
  };

  void _syncTasks(List<Task> source, {bool notify = true}) {
    final existingIds = source.map((t) => t.id).toSet();
    _dismissedTaskIds.removeWhere((id) => !existingIds.contains(id));

    final visible = source
        .where(
          (t) =>
              !t.isSubTask &&
              (!_dismissedTaskIds.contains(t.id) || !_isFinished(t)),
        )
        .toList()
      ..sort((a, b) {
        final byPriority = _statusPriority(a.status).compareTo(
          _statusPriority(b.status),
        );
        if (byPriority != 0) return byPriority;
        return b.createTime.compareTo(a.createTime);
      });

    if (!notify) {
      _tasks = visible;
      return;
    }
    setState(() => _tasks = visible);
  }

  void _dismissTask(Task task) {
    _dismissedTaskIds.add(task.id);
    _syncTasks(taskManager.currentTasks);
  }

  void _clearFinished() {
    for (final task in _tasks) {
      if (_isFinished(task)) {
        _dismissedTaskIds.add(task.id);
      }
    }
    _syncTasks(taskManager.currentTasks);
  }

  void _retryTask(Task task) {
    _dismissedTaskIds.remove(task.id);
    task.start();
    _syncTasks(taskManager.currentTasks);
  }

  CuLogLevel _flowLevel(TaskFlowLogLevel level) => switch (level) {
    TaskFlowLogLevel.info => CuLogLevel.info,
    TaskFlowLogLevel.success => CuLogLevel.success,
    TaskFlowLogLevel.warning => CuLogLevel.warning,
    TaskFlowLogLevel.error => CuLogLevel.error,
  };

  String _formatFlowEntry(TaskFlowLogEntry entry) {
    final time = _timeFormat.format(entry.time);
    final tag = switch (entry.level) {
      TaskFlowLogLevel.info => 'INFO',
      TaskFlowLogLevel.success => 'SUCCESS',
      TaskFlowLogLevel.warning => 'WARN',
      TaskFlowLogLevel.error => 'ERROR',
    };
    final base = '[$time] [$tag] ${entry.step}';
    if (entry.detail == null || entry.detail!.isEmpty) return base;
    return '$base\n${entry.detail}';
  }

  Future<void> _openTaskFlowLogs(Task task) async {
    await CuDialog.showPanel<void>(
      context,
      title: '${task.displayTitle} · 流程日志',
      icon: CuIcons.article,
      maxWidth: 460,
      contentMaxHeight: 360,
      builder: (dialogContext) => ValueListenableBuilder<List<TaskFlowLogEntry>>(
        valueListenable: task.flowLogsNotifier,
        builder: (context, entries, _) {
          if (entries.isEmpty) {
            return const CuEmptyState(
              icon: CuIcons.article,
              title: '暂无流程步骤',
              message: '该任务尚未记录细粒度流程日志',
            );
          }
          final colors = AppColors.of(context);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.tight,
            children: [
              for (final entry in entries)
                Container(
                  decoration: BoxDecoration(
                    color: colors.lowBackgroundOnCard,
                    borderRadius: AppRadius.itemShape,
                    border: Border.all(
                      color: colors.border,
                      width: AppBorderWidth.hairline,
                    ),
                  ),
                  child: CuLogTile(
                    text: entry.step,
                    level: _flowLevel(entry.level),
                    time: _timeFormat.format(entry.time),
                    detail: entry.detail,
                    progress: entry.progress,
                  ),
                ),
            ],
          );
        },
      ),
      footerBuilder: (dialogContext) => Row(
        mainAxisAlignment: MainAxisAlignment.end,
        spacing: AppSpacing.tight,
        children: [
          CuButton(
            label: '复制全部',
            icon: CuIcons.copy,
            kind: CuButtonKind.quiet,
            enabled: task.flowLogs.isNotEmpty,
            onTap: () async {
              final text = task.flowLogs.map(_formatFlowEntry).join('\n');
              await Clipboard.setData(ClipboardData(text: text));
              if (!mounted) return;
              showToast(
                text: '已复制任务流程日志',
                tone: CuNoticeTone.success,
                context: context,
              );
            },
          ),
          if (widget.onViewLogs != null)
            CuButton(
              label: '全局日志',
              icon: Icons.list_alt_outlined,
              kind: CuButtonKind.plain,
              onTap: () {
                Navigator.pop(dialogContext);
                widget.onViewLogs!.call();
              },
            ),
          CuButton(
            label: '关闭',
            kind: CuButtonKind.solid,
            onTap: () => Navigator.pop(dialogContext),
          ),
        ],
      ),
    );
  }

  (String, CuBadgeTone) _badgeInfo(TaskStatus status) => switch (status) {
    TaskStatus.process => ('运行中', CuBadgeTone.accent),
    TaskStatus.completed => ('已完成', CuBadgeTone.success),
    TaskStatus.failed => ('失败', CuBadgeTone.danger),
    TaskStatus.cancel => ('已取消', CuBadgeTone.neutral),
    TaskStatus.paused => ('已暂停', CuBadgeTone.warning),
    TaskStatus.pending => ('待启动', CuBadgeTone.neutral),
  };

  IconData _resolveTaskIcon(TaskIcon icon) => switch (icon) {
    TaskIcon.task => Icons.task,
    TaskIcon.mod => CuIcons.mod,
    TaskIcon.lanLink => CuIcons.lanLink,
    TaskIcon.image => CuIcons.image,
    TaskIcon.cloudDownload => CuIcons.cloudDownload,
    TaskIcon.cloudUpload => CuIcons.cloudUpload,
    TaskIcon.rocket => CuIcons.rocket,
    TaskIcon.arrowUp => CuIcons.arrowUp,
    TaskIcon.gameOutlined => Icons.videogame_asset_outlined,
    TaskIcon.game => Icons.videogame_asset,
    TaskIcon.search => CuIcons.search,
  };

  Color _iconTone(TaskStatus status, AppColors colors) => switch (status) {
    TaskStatus.process => colors.interactive,
    TaskStatus.completed => colors.success,
    TaskStatus.failed => colors.error,
    TaskStatus.paused => colors.warning,
    TaskStatus.pending || TaskStatus.cancel => colors.itemSecondary,
  };

  Widget _buildTaskCard(BuildContext context, Task task) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final motionDuration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final (badgeLabel, badgeTone) = _badgeInfo(task.status);
    final finished = _isFinished(task);
    final canRetry =
        task.status == TaskStatus.failed || task.status == TaskStatus.cancel;
    final showProgress =
        task.status == TaskStatus.process || task.progress != null;
    final progressValue = (task.progress ?? 0.0).clamp(0.0, 1.0);
    final indeterminate =
        task.status == TaskStatus.process && task.progress == null;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.related),
      padding: const EdgeInsets.all(AppSpacing.group),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: AppRadius.panelShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: AnimatedSize(
        duration: motionDuration,
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.related,
          children: [
            Row(
              spacing: AppSpacing.related,
              children: [
                Icon(
                  _resolveTaskIcon(task.displayIcon),
                  size: AppIconSize.item,
                  color: _iconTone(task.status, colors),
                ),
                Expanded(
                  child: Text(
                    task.displayTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colors.itemPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                AnimatedSwitcher(
                  duration: motionDuration,
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeIn,
                  child: CuBadge(
                    key: ValueKey(task.status),
                    label: badgeLabel,
                    tone: badgeTone,
                  ),
                ),
                if (task.canCancel)
                  CuIconButton(
                    icon: CuIcons.close,
                    hint: '取消任务',
                    size: 28,
                    iconSize: 16,
                    onTap: task.cancel,
                  ),
                if (canRetry)
                  CuIconButton(
                    icon: CuIcons.refresh,
                    hint: '重试任务',
                    size: 28,
                    iconSize: 16,
                    onTap: () => _retryTask(task),
                  ),
                CuIconButton(
                  icon: CuIcons.article,
                  hint: '查看日志',
                  size: 28,
                  iconSize: 16,
                  onTap: () => _openTaskFlowLogs(task),
                ),
                if (finished)
                  CuIconButton(
                    icon: CuIcons.trash,
                    hint: '清除任务',
                    size: 28,
                    iconSize: 16,
                    onTap: () => _dismissTask(task),
                  ),
              ],
            ),
            if (showProgress)
              indeterminate
                  ? const CuProgress(value: 0, indeterminate: true)
                  : TweenAnimationBuilder<double>(
                      tween: Tween<double>(end: progressValue),
                      duration: disableAnimations
                          ? Duration.zero
                          : const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      builder: (context, animatedValue, _) {
                        final clamped = animatedValue.clamp(0.0, 1.0);
                        return CuProgress(
                          value: clamped,
                          label: task.progress != null
                              ? '${(clamped * 100).round()}%'
                              : null,
                        );
                      },
                    ),
            if (task.subTasks.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.tight,
                children: [
                  for (final sub in task.subTasks.take(3))
                    Row(
                      spacing: AppSpacing.tight + 2,
                      children: [
                        Icon(
                          Icons.subdirectory_arrow_right_rounded,
                          size: 14,
                          color: colors.itemHint,
                        ),
                        Expanded(
                          child: Text(
                            sub.displayTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.itemSecondary,
                            ),
                          ),
                        ),
                        if (sub.progress != null)
                          Text(
                            '${(sub.progress!.clamp(0.0, 1.0) * 100).round()}%',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.itemHint,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            Row(
              spacing: AppSpacing.related,
              children: [
                Expanded(
                  child: Text(
                    task.subTasks.isNotEmpty
                        ? '${task.subTasks.length} 个子步骤'
                        : '创建于 ${_timeFormat.format(task.createTime)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.itemHint,
                    ),
                  ),
                ),
                if (task.subTasks.isNotEmpty)
                  Text(
                    _timeFormat.format(task.createTime),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.itemHint,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToolbar(BuildContext context, bool hasFinished) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.section,
        AppSpacing.related,
        AppSpacing.group,
        AppSpacing.tight,
      ),
      child: Row(
        spacing: AppSpacing.related,
        children: [
          Expanded(
            child: Text(
              '共 ${_tasks.length} 项任务',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.itemSecondary,
              ),
            ),
          ),
          if (hasFinished)
            CuButton(
              label: '清理已完成',
              icon: Icons.cleaning_services_outlined,
              kind: CuButtonKind.quiet,
              onTap: _clearFinished,
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(AppSpacing.block),
        child: CuEmptyState(
          icon: Icons.fact_check_outlined,
          title: '暂无任务',
          message: '下载资源、更新模组或启动游戏时的进度会显示在这里',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_tasks.isEmpty) {
      return StageItem(
        slot: 0,
        transitionBuilder: StageTransitions.depthSlide(distance: 18),
        child: _buildEmptyState(),
      );
    }

    final hasFinished = _tasks.any(_isFinished);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StageItem(
          slot: 0,
          transitionBuilder: StageTransitions.depthSlide(distance: 14),
          child: _buildToolbar(context, hasFinished),
        ),
        Expanded(
          child: CuListView.builder(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.group,
              AppSpacing.tight,
              AppSpacing.group,
              AppSpacing.section,
            ),
            itemCount: _tasks.length,
            itemBuilder: (context, index) {
              final task = _tasks[index];
              final animateSlot = index < 8;
              return StageItem(
                key: ValueKey('task_stage_${task.id}'),
                slot: animateSlot ? index + 1 : null,
                animate: animateSlot,
                transitionBuilder: StageTransitions.depthSlide(distance: 20),
                child: _buildTaskCard(context, task),
              );
            },
          ),
        ),
      ],
    );
  }
}
