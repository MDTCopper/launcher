import 'package:copper_launcher/domain/mdtbbs/mdtbbs_session_task.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/tasks/cloud_sync_task.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/tile/cu_log_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_progress.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// 任务卡片通用交互回调（由 [TaskList] 注入，模板本身不持有列表状态）
class TaskCardCallbacks {
  const TaskCardCallbacks({
    required this.onRetry,
    required this.onOpenLogs,
    required this.onDismiss,
  });

  final void Function(Task task) onRetry;
  final void Function(Task task) onOpenLogs;
  final void Function(Task task) onDismiss;
}

/// UI 侧任务卡片分发入口：按任务类型 / 结构匹配对应模板，domain 层保持 0 UI 依赖
Widget buildTaskCard(
  BuildContext context,
  Task task, {
  required TaskCardCallbacks callbacks,
}) {
  return switch (task) {
    CloudSyncTask t => CloudSyncTaskCard(task: t, callbacks: callbacks),
    MultiplayerSessionTask t => MultiplayerTaskCard(
      task: t,
      callbacks: callbacks,
    ),
    _ when task.subTasks.isNotEmpty => BatchTaskCard(
      task: task,
      callbacks: callbacks,
    ),
    _ => StandardTaskCard(task: task, callbacks: callbacks),
  };
}

IconData resolveTaskIcon(TaskIcon icon) => switch (icon) {
  TaskIcon.task => CuIcons.checklist,
  TaskIcon.mod => CuIcons.mod,
  TaskIcon.lanLink => CuIcons.lanLink,
  TaskIcon.image => CuIcons.image,
  TaskIcon.cloudDownload => CuIcons.cloudDownload,
  TaskIcon.cloudUpload => CuIcons.cloudUpload,
  TaskIcon.rocket => CuIcons.rocket,
  TaskIcon.arrowUp => CuIcons.arrowUp,
  TaskIcon.gameOutlined => CuIcons.gamepad,
  TaskIcon.game => CuIcons.gamepad,
  TaskIcon.search => CuIcons.search,
};

bool isTaskFinished(Task task) =>
    task.status == TaskStatus.completed ||
    task.status == TaskStatus.failed ||
    task.status == TaskStatus.cancel;

(String, CuBadgeTone) taskBadgeInfo(
  TaskStatus status, [
  AppLocalizations? l10n,
]) {
  final t = l10n ?? AppL10n.current;
  return switch (status) {
    TaskStatus.process => (t.taskStatusRunning, CuBadgeTone.accent),
    TaskStatus.completed => (t.taskStatusCompleted, CuBadgeTone.success),
    TaskStatus.failed => (t.taskStatusFailed, CuBadgeTone.danger),
    TaskStatus.cancel => (t.taskStatusCancelled, CuBadgeTone.neutral),
    TaskStatus.paused => (t.taskStatusPaused, CuBadgeTone.warning),
    TaskStatus.pending => (t.taskStatusPending, CuBadgeTone.neutral),
  };
}

String _resolveActionLabel(TaskAction act, AppLocalizations l10n) =>
    switch (act.kind) {
      TaskActionKind.openOnlinePage => l10n.taskActionOpenOnline,
      TaskActionKind.custom => act.label,
    };

String resolveTaskTitle(Task task, AppLocalizations l10n) {
  if (task is CloudSyncTask) {
    if (task.id.startsWith('cloud_pull_')) return l10n.taskCloudPullTitle;
    return task.direction == CloudSyncDirection.upload
        ? l10n.taskCloudUploadTitle
        : l10n.taskCloudRestoreTitle;
  }
  if (task is MultiplayerSessionTask) return l10n.taskMpTitle;
  return task.displayTitle;
}

String _resolveMultiplayerSummary(
  MultiplayerSessionTask task,
  AppLocalizations l10n,
) {
  return switch (task.sessionPhase) {
    MultiplayerSessionPhase.active
        when task.currentPlayers != null && task.maxPlayers != null =>
      l10n.taskMpActiveSummary(
        task.currentPlayers!,
        task.maxPlayers!,
        task.heartbeatFailures == 0
            ? l10n.taskMpHeartbeatOk
            : l10n.taskMpHeartbeatWarn(task.heartbeatFailures),
        task.proxyRunning
            ? l10n.taskMpProxyRunning(task.localAddress ?? '')
            : l10n.taskMpProxyStopped,
      ),
    MultiplayerSessionPhase.resuming => l10n.taskMpResuming,
    MultiplayerSessionPhase.exited => l10n.taskMpExited,
    MultiplayerSessionPhase.connecting || MultiplayerSessionPhase.active =>
      task.summary == '正在建立会话…' ? l10n.taskMpConnecting : task.summary,
  };
}

Color taskStatusColor(TaskStatus status, AppColors colors) => switch (status) {
  TaskStatus.process => colors.interactive,
  TaskStatus.completed => colors.success,
  TaskStatus.failed => colors.error,
  TaskStatus.paused => colors.warning,
  TaskStatus.pending || TaskStatus.cancel => colors.itemSecondary,
};

final DateFormat _cardTimeFormat = DateFormat('HH:mm:ss');

const List<FontFeature> _tabularFigures = <FontFeature>[
  FontFeature.tabularFigures(),
];

/// 统一格式化任务传输指标（与所有卡片及子任务行共享同一口径）
String? formatTaskTransfer(TaskTransferProgress? transfer) {
  if (transfer == null) return null;
  if (transfer.doneBytes <= 0 && transfer.totalBytes <= 0) return null;
  return formatTransferProgress(
    doneBytes: transfer.doneBytes,
    totalBytes: transfer.totalBytes,
    bytesPerSecond: transfer.bytesPerSecond,
  );
}

/// 统一的「阶段说明 + 传输字节/速率」槽位，固定排在进度条正上方
Widget? _buildSubtitleAndTransferSlot(
  BuildContext context, {
  required Task task,
  String? overrideSubtitle,
}) {
  final theme = Theme.of(context);
  final colors = AppColors.of(context);
  final isFailed = task.status == TaskStatus.failed;
  final transfer = task.transferProgress;
  final transferText = formatTaskTransfer(transfer);
  final subtitle = overrideSubtitle ?? task.displaySubtitle ?? transfer?.phase;
  final hasSubtitle = subtitle != null && subtitle.isNotEmpty;

  if (!hasSubtitle && transferText == null) return null;

  if (hasSubtitle && transferText != null) {
    return Row(
      spacing: AppSpacing.related,
      children: [
        Expanded(
          child: Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: isFailed ? colors.error : colors.itemSecondary,
            ),
          ),
        ),
        Text(
          transferText,
          maxLines: 1,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colors.itemSecondary,
            fontFeatures: _tabularFigures,
          ),
        ),
      ],
    );
  }

  if (transferText != null) {
    return Text(
      transferText,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.labelSmall?.copyWith(
        color: colors.itemSecondary,
        fontFeatures: _tabularFigures,
      ),
    );
  }

  return Text(
    subtitle!,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: theme.textTheme.bodySmall?.copyWith(
      color: isFailed ? colors.error : colors.itemSecondary,
    ),
  );
}

/// 所有任务卡片共用的容器壳
///
/// 布局规范：
/// - 头部纯信息区：`[图标] [标题 (+ 紧凑徽章)] [状态徽章]`，不塞操作图标
/// - 中部内容区：统一的副标题/传输行 + 进度条 + 模板专属扩展体
/// - 底部操作栏：细分割线下左侧「时间 · 简明元信息」，右侧统一收纳全部动作（专属动作 / 日志 / 取消·重试·清除）
class _TaskCardShell extends StatelessWidget {
  const _TaskCardShell({
    required this.task,
    required this.callbacks,
    required this.body,
    this.titleTrailing,
    this.footerMeta,
    this.accentBorder = false,
  });

  final Task task;
  final TaskCardCallbacks callbacks;
  final List<Widget> body;
  final Widget? titleTrailing;
  final String? footerMeta;
  final bool accentBorder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final motionDuration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final l10n = context.maybeL10n ?? AppL10n.current;
    final (badgeLabel, badgeTone) = taskBadgeInfo(task.status, l10n);
    final finished = isTaskFinished(task);
    final canRetry =
        task.canRetry &&
        (task.status == TaskStatus.failed || task.status == TaskStatus.cancel);
    final actions = task.displayActions;
    final logCount = task.flowLogs.length;
    final timeText = _cardTimeFormat.format(task.createTime);
    final leftMeta = footerMeta != null && footerMeta!.isNotEmpty
        ? '$timeText · $footerMeta'
        : timeText;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.related),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.group,
        AppSpacing.group,
        AppSpacing.group,
        AppSpacing.related,
      ),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: AppRadius.panelShape,
        border: Border.all(
          color: accentBorder
              ? colors.interactive.withValues(alpha: 0.45)
              : colors.border,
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
            // 1. 头部：纯身份 + 状态徽章
            Row(
              spacing: AppSpacing.related,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: taskStatusColor(
                      task.status,
                      colors,
                    ).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.control),
                  ),
                  child: Icon(
                    resolveTaskIcon(task.displayIcon),
                    size: 16,
                    color: taskStatusColor(task.status, colors),
                  ),
                ),
                Expanded(
                  child: Row(
                    spacing: AppSpacing.tight,
                    children: [
                      Flexible(
                        child: Text(
                          resolveTaskTitle(task, l10n),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: colors.itemPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      ?titleTrailing,
                    ],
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
              ],
            ),
            // 2. 主体内容
            ...body,
            // 3. 底部统一信息与操作栏
            Container(
              padding: const EdgeInsets.only(top: AppSpacing.tight + 2),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: colors.border.withValues(alpha: 0.55),
                    width: AppBorderWidth.hairline,
                  ),
                ),
              ),
              child: Row(
                spacing: AppSpacing.tight,
                children: [
                  Expanded(
                    child: Text(
                      leftMeta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.itemHint,
                        fontFeatures: _tabularFigures,
                      ),
                    ),
                  ),
                  Wrap(
                    spacing: AppSpacing.tight,
                    runSpacing: AppSpacing.tight,
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final act in actions)
                        CuButton(
                          label: _resolveActionLabel(act, l10n),
                          icon: act.icon != null
                              ? resolveFeedbackIcon(act.icon!)
                              : null,
                          kind: CuButtonKind.plain,
                          size: CuButtonSize.compact,
                          danger: act.danger,
                          onTap: act.onTap,
                        ),
                      CuButton(
                        label: logCount > 0 ? l10n.taskActionLogsCount(logCount) : l10n.taskActionLogs,
                        icon: CuIcons.article,
                        kind: CuButtonKind.quiet,
                        size: CuButtonSize.compact,
                        onTap: () => callbacks.onOpenLogs(task),
                      ),
                      if (canRetry)
                        CuButton(
                          label: l10n.commonRetry,
                          icon: CuIcons.refresh,
                          kind: CuButtonKind.plain,
                          size: CuButtonSize.compact,
                          onTap: () => callbacks.onRetry(task),
                        ),
                      if (task.canPause)
                        CuButton(
                          label: l10n.taskActionPause,
                          icon: CuIcons.pauseCircle,
                          kind: CuButtonKind.quiet,
                          size: CuButtonSize.compact,
                          onTap: task.pause,
                        ),
                      if (task.canResume)
                        CuButton(
                          label: l10n.taskActionResume,
                          icon: CuIcons.playCircle,
                          kind: CuButtonKind.plain,
                          size: CuButtonSize.compact,
                          onTap: task.resume,
                        ),
                      if (task.canCancel)
                        CuButton(
                          label: l10n.commonCancel,
                          kind: CuButtonKind.quiet,
                          size: CuButtonSize.compact,
                          danger: true,
                          onTap: task.cancel,
                        ),
                      if (finished)
                        CuButton(
                          label: l10n.commonClear,
                          kind: CuButtonKind.quiet,
                          size: CuButtonSize.compact,
                          onTap: () => callbacks.onDismiss(task),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _buildAnimatedProgress(BuildContext context, Task task) {
  final disableAnimations = MediaQuery.disableAnimationsOf(context);
  final progressValue = (task.progress ?? 0.0).clamp(0.0, 1.0);
  final indeterminate =
      task.status == TaskStatus.process && task.progress == null;
  if (indeterminate) {
    return const CuProgress(value: 0, indeterminate: true);
  }
  return TweenAnimationBuilder<double>(
    tween: Tween<double>(end: progressValue),
    duration: disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 260),
    curve: Curves.easeOutCubic,
    builder: (context, animatedValue, _) {
      final clamped = animatedValue.clamp(0.0, 1.0);
      return CuProgress(
        value: clamped,
        label: task.progress != null ? '${(clamped * 100).round()}%' : null,
      );
    },
  );
}

/// 模板 1：标准单任务卡片（下载 / 安装 / 启动 / 常规任务）
class StandardTaskCard extends StatelessWidget {
  const StandardTaskCard({
    super.key,
    required this.task,
    required this.callbacks,
  });

  final Task task;
  final TaskCardCallbacks callbacks;

  @override
  Widget build(BuildContext context) {
    final slot = _buildSubtitleAndTransferSlot(context, task: task);
    final showProgress =
        task.status == TaskStatus.process || task.progress != null;

    return _TaskCardShell(
      task: task,
      callbacks: callbacks,
      body: [
        ?slot,
        if (showProgress) _buildAnimatedProgress(context, task),
      ],
    );
  }
}

/// 模板 2：多任务并发批次卡片（用于带 [Task.subTasks] 的批量下载 / 批量更新）
class BatchTaskCard extends StatefulWidget {
  const BatchTaskCard({
    super.key,
    required this.task,
    required this.callbacks,
  });

  final Task task;
  final TaskCardCallbacks callbacks;

  @override
  State<BatchTaskCard> createState() => _BatchTaskCardState();
}

class _BatchTaskCardState extends State<BatchTaskCard> {
  static const int _collapsedLimit = 3;
  bool _expanded = false;

  int _subOrder(TaskStatus status) => switch (status) {
    TaskStatus.process => 0,
    TaskStatus.failed => 1,
    TaskStatus.pending => 2,
    TaskStatus.paused => 3,
    TaskStatus.cancel => 4,
    TaskStatus.completed => 5,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final l10n = context.maybeL10n ?? AppL10n.current;
    final task = widget.task;
    final subs = List<Task>.of(task.subTasks)
      ..sort((a, b) => _subOrder(a.status).compareTo(_subOrder(b.status)));

    final runningCount = subs
        .where((s) => s.status == TaskStatus.process)
        .length;
    final doneCount = subs
        .where((s) => s.status == TaskStatus.completed)
        .length;
    final visibleSubs = _expanded ? subs : subs.take(_collapsedLimit).toList();
    final hiddenCount = subs.length - visibleSubs.length;
    final slot = _buildSubtitleAndTransferSlot(context, task: task);
    final showProgress =
        task.status == TaskStatus.process || task.progress != null;

    return _TaskCardShell(
      task: task,
      callbacks: widget.callbacks,
      titleTrailing: CuBadge(
        label: '$doneCount/${subs.length}',
        tone: runningCount > 0 ? CuBadgeTone.accent : CuBadgeTone.neutral,
      ),
      footerMeta: runningCount > 0
          ? l10n.taskBatchRunningMeta(runningCount)
          : l10n.taskBatchTotalMeta(subs.length),
      body: [
        ?slot,
        if (showProgress) _buildAnimatedProgress(context, task),
        Container(
          padding: const EdgeInsets.all(AppSpacing.related),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest.withValues(
              alpha: 0.55,
            ),
            borderRadius: BorderRadius.circular(AppRadius.control),
            border: Border.all(
              color: colors.border.withValues(alpha: 0.65),
              width: AppBorderWidth.hairline,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              for (final sub in visibleSubs) _buildSubTaskRow(context, sub),
              if (subs.length > _collapsedLimit)
                Align(
                  alignment: Alignment.centerLeft,
                  child: GestureDetector(
                    onTap: () => setState(() => _expanded = !_expanded),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        _expanded ? l10n.taskBatchCollapse : l10n.taskBatchExpandMore(hiddenCount),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.interactive,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSubTaskRow(BuildContext context, Task sub) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final toneColor = taskStatusColor(sub.status, colors);
    final pct = sub.progress?.clamp(0.0, 1.0);
    final transferText = formatTaskTransfer(sub.transferProgress);
    final subHint = transferText ?? sub.displaySubtitle;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Row(
          spacing: AppSpacing.tight,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: toneColor,
                shape: BoxShape.circle,
              ),
            ),
            Expanded(
              child: Text(
                sub.displayTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: sub.status == TaskStatus.completed
                      ? colors.itemHint
                      : colors.itemPrimary,
                  fontWeight: sub.status == TaskStatus.process
                      ? FontWeight.w500
                      : FontWeight.normal,
                ),
              ),
            ),
            if (subHint != null && subHint.isNotEmpty)
              Text(
                subHint,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: sub.status == TaskStatus.failed
                      ? colors.error
                      : colors.itemHint,
                  fontFeatures: _tabularFigures,
                ),
              ),
            if (pct != null)
              Text(
                '${(pct * 100).round()}%',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: toneColor,
                  fontWeight: FontWeight.w600,
                  fontFeatures: _tabularFigures,
                ),
              ),
            if (sub.canCancel)
              CuIconButton(
                icon: CuIcons.close,
                hint: (context.maybeL10n ?? AppL10n.current).taskSubCancelHint,
                size: 20,
                iconSize: 12,
                onTap: sub.cancel,
              ),
          ],
        ),
        if (sub.status == TaskStatus.process)
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 3,
              backgroundColor: colors.border.withValues(alpha: 0.45),
              valueColor: AlwaysStoppedAnimation<Color>(toneColor),
            ),
          ),
      ],
    );
  }
}

/// 模板 3：云同步队列卡片（专用于 [CloudSyncTask]）
class CloudSyncTaskCard extends StatelessWidget {
  const CloudSyncTaskCard({
    super.key,
    required this.task,
    required this.callbacks,
  });

  final CloudSyncTask task;
  final TaskCardCallbacks callbacks;

  @override
  Widget build(BuildContext context) {
    final l10n = context.maybeL10n ?? AppL10n.current;
    final queue = task.visibleQueueItems();
    final slot = _buildSubtitleAndTransferSlot(
      context,
      task: task,
      overrideSubtitle: task.result ?? task.phase,
    );
    final showProgress =
        task.status == TaskStatus.process || task.progress != null;

    return _TaskCardShell(
      task: task,
      callbacks: callbacks,
      titleTrailing: CuBadge(label: task.versionTag, tone: CuBadgeTone.neutral),
      footerMeta: queue.isNotEmpty ? l10n.taskCloudQueueMeta(task.items.length) : null,
      body: [
        ?slot,
        if (showProgress) _buildAnimatedProgress(context, task),
        if (queue.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              for (final item in queue.take(4)) _buildQueueRow(context, item),
            ],
          ),
      ],
    );
  }

  Widget _buildQueueRow(BuildContext context, CloudTaskItem item) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final icon = item.failed
        ? CuIcons.error
        : item.done
        ? CuIcons.checkCircle
        : CuIcons.download;
    final color = item.failed
        ? colors.error
        : item.done
        ? colors.success
        : colors.interactive;

    return Row(
      spacing: AppSpacing.tight,
      children: [
        Icon(icon, size: 14, color: color),
        Expanded(
          child: Text(
            item.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: item.done ? colors.itemHint : colors.itemSecondary,
            ),
          ),
        ),
        if (!item.done && !item.failed && item.progress > 0)
          Text(
            '${(item.progress.clamp(0.0, 1.0) * 100).round()}%',
            style: theme.textTheme.labelSmall?.copyWith(
              color: color,
              fontFeatures: _tabularFigures,
            ),
          ),
      ],
    );
  }
}

/// 模板 4：长寿命联机会话卡片（专用于 [MultiplayerSessionTask]）
class MultiplayerTaskCard extends StatelessWidget {
  const MultiplayerTaskCard({
    super.key,
    required this.task,
    required this.callbacks,
  });

  final MultiplayerSessionTask task;
  final TaskCardCallbacks callbacks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final l10n = context.maybeL10n ?? AppL10n.current;
    final live = task.status == TaskStatus.process;

    return _TaskCardShell(
      task: task,
      callbacks: callbacks,
      accentBorder: live,
      footerMeta: live ? l10n.taskMpLiveMeta : l10n.taskMpEndedMeta,
      body: [
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.related,
            vertical: AppSpacing.tight + 2,
          ),
          decoration: BoxDecoration(
            color:
                (live
                        ? colors.interactive
                        : theme.colorScheme.surfaceContainerHighest)
                    .withValues(alpha: live ? 0.10 : 0.6),
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
          child: Row(
            spacing: AppSpacing.tight,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: live ? colors.success : colors.itemHint,
                  shape: BoxShape.circle,
                ),
              ),
              Expanded(
                child: Text(
                  _resolveMultiplayerSummary(task, l10n),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.itemPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 任务诊断日志内容面板（可直接用于弹窗与截图反馈，包含顶部状态摘要头与逐条时间线）
class TaskDiagnosticLogView extends StatelessWidget {
  const TaskDiagnosticLogView({super.key, required this.task});

  final Task task;

  CuLogLevel _flowLevel(TaskFlowLogLevel level) => switch (level) {
    TaskFlowLogLevel.info => CuLogLevel.info,
    TaskFlowLogLevel.success => CuLogLevel.success,
    TaskFlowLogLevel.warning => CuLogLevel.warning,
    TaskFlowLogLevel.error => CuLogLevel.error,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final l10n = context.maybeL10n ?? AppL10n.current;
    final (badgeLabel, badgeTone) = taskBadgeInfo(task.status, l10n);

    return ValueListenableBuilder<List<TaskFlowLogEntry>>(
      valueListenable: task.flowLogsNotifier,
      builder: (context, entries, _) {
        final summaryMeta = [
          l10n.taskDiagCreatedAt(_cardTimeFormat.format(task.createTime)),
          if (task.progress != null)
            l10n.taskDiagProgress((task.progress!.clamp(0.0, 1.0) * 100).round()),
          l10n.taskDiagRecordCount(entries.length),
        ].join(' · ');

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.related,
          children: [
            // 顶部诊断摘要条：玩家直接截图也能一眼看到任务名、状态、时间与最新报错
            Container(
              padding: const EdgeInsets.all(AppSpacing.related),
              decoration: BoxDecoration(
                color: colors.lowBackgroundOnCard,
                borderRadius: AppRadius.itemShape,
                border: Border.all(
                  color: colors.border,
                  width: AppBorderWidth.hairline,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 4,
                children: [
                  Row(
                    spacing: AppSpacing.tight,
                    children: [
                      Icon(
                        resolveTaskIcon(task.displayIcon),
                        size: 16,
                        color: taskStatusColor(task.status, colors),
                      ),
                      Expanded(
                        child: Text(
                          resolveTaskTitle(task, l10n),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: colors.itemPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      CuBadge(label: badgeLabel, tone: badgeTone),
                    ],
                  ),
                  Text(
                    summaryMeta,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.itemHint,
                      fontFeatures: _tabularFigures,
                    ),
                  ),
                  if (task.displaySubtitle != null &&
                      task.displaySubtitle!.isNotEmpty)
                    Text(
                      task.displaySubtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: task.status == TaskStatus.failed
                            ? colors.error
                            : colors.itemSecondary,
                      ),
                    ),
                ],
              ),
            ),
            if (entries.isEmpty)
              CuEmptyState(
                icon: CuIcons.article,
                title: l10n.taskDiagEmptyTitle,
                message: l10n.taskDiagEmptyMessage,
              )
            else
              Column(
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
                        time: _cardTimeFormat.format(entry.time),
                        detail: entry.detail,
                        progress: entry.progress,
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}
