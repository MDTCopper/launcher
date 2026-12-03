import 'dart:async';

import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'log_list.dart';
import 'task_list.dart';

class InfoList extends StatefulWidget {
  const InfoList({super.key});

  /// 仅供测试：重置跨抽屉开关记忆的页签索引
  @visibleForTesting
  static void debugResetTab() => _InfoListState.index = 0;

  @override
  State<StatefulWidget> createState() => _InfoListState();
}

class _InfoListState extends State<InfoList> {
  static int index = 0;

  StreamSubscription<List<Task>>? _taskSubscription;
  int _runningCount = 0;

  @override
  void initState() {
    super.initState();
    _runningCount = _countRunning(taskManager.currentTasks);
    _taskSubscription = taskManager.stream.listen((tasks) {
      final count = _countRunning(tasks);
      if (count != _runningCount && mounted) {
        setState(() => _runningCount = count);
      }
    });
  }

  @override
  void dispose() {
    _taskSubscription?.cancel();
    super.dispose();
  }

  int _countRunning(List<Task> tasks) =>
      tasks.where((t) => !t.isSubTask && t.status == TaskStatus.process).length;

  void _closeDrawer() {
    Scaffold.maybeOf(context)?.closeEndDrawer();
  }

  void _selectTab(int nextIndex) {
    if (index == nextIndex) return;
    setState(() => index = nextIndex);
  }

  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);

    final taskLabel = _runningCount > 0 ? '任务 ($_runningCount)' : '任务';

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.section,
        AppSpacing.group,
        AppSpacing.group,
        AppSpacing.group,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.group,
        children: [
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(
                child: Row(
                  spacing: AppSpacing.related,
                  children: [
                    Flexible(
                      child: Text(
                        '任务与日志',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.itemPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (_runningCount > 0)
                      CuCountBadge(
                        count: _runningCount,
                        tone: CuBadgeTone.accent,
                      ),
                  ],
                ),
              ),
              CuIconButton(
                icon: Icons.close_rounded,
                hint: '关闭抽屉 / 返回',
                onTap: _closeDrawer,
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: CuSegment(
                options: [taskLabel, '日志'],
                icons: const [
                  Icons.task_alt_rounded,
                  Icons.article_outlined,
                ],
                value: index,
                onChanged: _selectTab,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final pages = <Widget>[
      TaskList(
        key: const ValueKey('drawer_tasks'),
        onViewLogs: () => _selectTab(1),
      ),
      const TaskLogList(key: ValueKey('drawer_logs')),
    ];

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): _closeDrawer,
      },
      child: Focus(
        autofocus: true,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(context),
              Divider(
                height: AppBorderWidth.hairline,
                thickness: AppBorderWidth.hairline,
                color: colors.border,
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, animation) =>
                      FadeTransition(opacity: animation, child: child),
                  child: pages[index],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
