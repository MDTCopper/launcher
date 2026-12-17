import 'dart:async';

import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'log_list.dart';
import 'task_list.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

class InfoList extends StatefulWidget {
  const InfoList({super.key});

  /// 仅供测试：重置跨抽屉开关记忆的页签索引
  @visibleForTesting
  static void debugResetTab() => _InfoListState.index = 0;

  @override
  State<StatefulWidget> createState() => _InfoListState();
}

class _InfoListState extends State<InfoList> with SingleTickerProviderStateMixin {
  static const double _narrowBreakpoint = 420.0;
  static int index = 0;

  late final AnimationController _enterController;
  bool _enterStarted = false;
  StageDirection _tabDirection = StageDirection.fromRight.scaled(0.75);

  StreamSubscription<List<Task>>? _taskSubscription;
  int _runningCount = 0;

  @override
  void initState() {
    super.initState();
    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _runningCount = _countRunning(taskManager.currentTasks);
    _taskSubscription = taskManager.stream.listen((tasks) {
      final count = _countRunning(tasks);
      if (count != _runningCount && mounted) {
        setState(() => _runningCount = count);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motionEnabled = cuStageMotionEnabled(context);
    if (!_enterStarted) {
      _enterStarted = true;
      if (motionEnabled) {
        _enterController.forward(from: 0);
      } else {
        _enterController.value = 1.0;
      }
    } else if (!motionEnabled && _enterController.isAnimating) {
      _enterController.value = 1.0;
    }
  }

  @override
  void dispose() {
    _enterController.dispose();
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
    final forward = nextIndex > index;
    setState(() {
      _tabDirection = StageDirection.horizontal(forward: forward).scaled(0.75);
      index = nextIndex;
    });
  }

  Widget _buildHeader(BuildContext context, {required bool isNarrow}) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);

    final l10n = context.maybeL10n ?? AppL10n.current;
    final taskLabel = _runningCount > 0 ? l10n.drawerTabTasksWithCount(_runningCount) : l10n.drawerTabTasks;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        isNarrow ? AppSpacing.group : AppSpacing.section,
        AppSpacing.group,
        AppSpacing.group,
        AppSpacing.group,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (isNarrow) ...[
            CuIconButton(
              icon: CuIcons.close,
              hint: l10n.drawerCloseHint,
              size: 32,
              iconSize: 18,
              onTap: _closeDrawer,
            ),
            const SizedBox(width: AppSpacing.related),
          ],
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.related,
            children: [
              Text(
                (context.maybeL10n ?? AppL10n.current).shellTasksAndLogs,
                maxLines: 1,
                softWrap: false,
                style: (isNarrow
                        ? theme.textTheme.titleSmall
                        : theme.textTheme.titleMedium)
                    ?.copyWith(
                  color: colors.itemPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (_runningCount > 0 && !isNarrow)
                CuCountBadge(
                  count: _runningCount,
                  tone: CuBadgeTone.accent,
                ),
            ],
          ),
          SizedBox(width: isNarrow ? AppSpacing.related : AppSpacing.group),
          Expanded(
            child: CuSegment(
              options: [taskLabel, l10n.drawerTabLogs],
              icons: const [
                Icons.task_alt_rounded,
                CuIcons.article,
              ],
              value: index,
              onChanged: _selectTab,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isNarrow = MediaQuery.sizeOf(context).width < _narrowBreakpoint;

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
          child: StageScope(
            timeline: _enterController,
            intervals: const StageTimeline.asymptotic(
              slotStart: 0.0,
              staggerBudget: 0.25,
              slotSpan: 0.60,
              halfPoint: 2.0,
            ),
            direction: StageDirection.fromRight.scaled(0.55),
            inheritParent: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StageItem(
                  slot: 0,
                  mode: StageItemMode.staged,
                  transitionBuilder: StageTransitions.depthSlide(
                    distance: 16,
                    enterBegin: 0.985,
                  ),
                  child: _buildHeader(context, isNarrow: isNarrow),
                ),
                Divider(
                  height: AppBorderWidth.hairline,
                  thickness: AppBorderWidth.hairline,
                  color: colors.border,
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) => SectionStage.section(
                      stageId: index,
                      direction: _tabDirection,
                      parentSlotOffset: 1,
                      child: SizedBox(
                        width: constraints.maxWidth,
                        height: constraints.maxHeight,
                        child: pages[index],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
