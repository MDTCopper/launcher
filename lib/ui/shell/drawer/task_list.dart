import 'dart:async';

import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/scroll/lazy_column.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/shell/drawer/task_card_renderer.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
              (!_dismissedTaskIds.contains(t.id) || !isTaskFinished(t)),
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
      if (isTaskFinished(task)) {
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

  Future<void> _openTaskFlowLogs(Task task) async {
    final l10n = context.maybeL10n ?? AppL10n.current;
    await CuDialog.showPanel<void>(
      context,
      title: l10n.taskDiagDialogTitle(task.displayTitle),
      icon: CuIcons.article,
      maxWidth: 480,
      contentMaxHeight: 420,
      builder: (dialogContext) => TaskDiagnosticLogView(task: task),
      footerBuilder: (dialogContext) => Row(
        mainAxisAlignment: MainAxisAlignment.end,
        spacing: AppSpacing.tight,
        children: [
          CuButton(
            label: l10n.taskDiagCopyButton,
            icon: CuIcons.copy,
            kind: CuButtonKind.plain,
            onTap: () async {
              final text = task.exportDiagnosticReport();
              await Clipboard.setData(ClipboardData(text: text));
              if (!mounted) return;
              showToast(
                text: l10n.taskDiagCopiedToast,
                tone: CuNoticeTone.success,
                context: context,
              );
            },
          ),
          if (widget.onViewLogs != null)
            CuButton(
              label: l10n.taskDiagGlobalLogs,
              icon: Icons.list_alt_outlined,
              kind: CuButtonKind.quiet,
              onTap: () {
                Navigator.pop(dialogContext);
                widget.onViewLogs!.call();
              },
            ),
          CuButton(
            label: l10n.commonClose,
            kind: CuButtonKind.solid,
            onTap: () => Navigator.pop(dialogContext),
          ),
        ],
      ),
    );
  }

  Widget _buildTaskCard(BuildContext context, Task task) {
    return buildTaskCard(
      context,
      task,
      callbacks: TaskCardCallbacks(
        onRetry: _retryTask,
        onOpenLogs: _openTaskFlowLogs,
        onDismiss: _dismissTask,
      ),
    );
  }

  Widget _buildToolbar(BuildContext context, bool hasFinished) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final l10n = context.maybeL10n ?? AppL10n.current;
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
              l10n.taskToolbarCount(_tasks.length),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.itemSecondary,
              ),
            ),
          ),
          if (hasFinished)
            CuButton(
              label: l10n.taskClearFinished,
              icon: Icons.cleaning_services_outlined,
              kind: CuButtonKind.quiet,
              onTap: _clearFinished,
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final l10n = context.maybeL10n ?? AppL10n.current;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.block),
        child: CuEmptyState(
          icon: Icons.fact_check_outlined,
          title: l10n.taskEmptyTitle,
          message: l10n.taskEmptyMessage,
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
        child: _buildEmptyState(context),
      );
    }

    final hasFinished = _tasks.any(isTaskFinished);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StageItem(
          slot: 0,
          transitionBuilder: StageTransitions.depthSlide(distance: 14),
          child: _buildToolbar(context, hasFinished),
        ),
        Expanded(
          child: CuSingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.group,
              AppSpacing.tight,
              AppSpacing.group,
              AppSpacing.section,
            ),
            child: CuLazyColumn(
              itemCount: _tasks.length,
              estimatedItemExtent: 112,
              cacheKey: _tasks.length,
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
        ),
      ],
    );
  }
}
