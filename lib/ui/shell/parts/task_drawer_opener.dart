import 'dart:async';

import 'package:copper_launcher/ui/components/button/rebound_button.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/animation/switcher_builder.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:copper_launcher/ui/vars.dart';
import 'package:flutter/material.dart';

import '../../../domain/task.dart';
import '../../../domain/task_manager.dart';

enum _OpenerVisualState { idle, process, success }

class TaskDrawerOpener extends StatefulWidget {
  const TaskDrawerOpener({super.key});

  @override
  State<StatefulWidget> createState() => _TaskDrawerOpenerState();
}

class _TaskDrawerOpenerState extends State<TaskDrawerOpener>
    with SingleTickerProviderStateMixin {
  static const Duration _pulseDuration = Duration(milliseconds: 200);
  static const Duration _successDuration = Duration(seconds: 2);

  int _taskNum = 0;
  Set<String> _activeTaskIds = <String>{};
  bool _batchHadFailure = false;
  bool _showSuccess = false;

  StreamSubscription<List<Task>>? _taskSubscription;
  Timer? _successTimer;
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: _pulseDuration,
    );
    _syncFromTasks(taskManager.currentTasks, allowEffects: false);
    _subscribeTaskStream();
  }

  @override
  void dispose() {
    _taskSubscription?.cancel();
    _successTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  void _subscribeTaskStream() {
    _taskSubscription?.cancel();
    _taskSubscription = taskManager.stream.listen((tasks) {
      if (!mounted) return;
      _syncFromTasks(tasks, allowEffects: true);
    });
  }

  void _syncFromTasks(List<Task> tasks, {required bool allowEffects}) {
    final activeTasks = _findTasksFormList(tasks);
    final nextActiveIds = activeTasks.map((t) => t.id).toSet();
    final hasNewActive = nextActiveIds.difference(_activeTaskIds).isNotEmpty;

    final byId = <String, Task>{for (final t in tasks) t.id: t};
    if (_activeTaskIds.any((id) => byId[id]?.status == TaskStatus.failed)) {
      _batchHadFailure = true;
    }

    var nextShowSuccess = _showSuccess;
    if (nextActiveIds.isNotEmpty) {
      if (hasNewActive && nextShowSuccess) {
        _successTimer?.cancel();
        _successTimer = null;
        nextShowSuccess = false;
      }
      if (allowEffects && hasNewActive) {
        _triggerEnqueuePulse();
      }
    } else if (_activeTaskIds.isNotEmpty) {
      final anyCompleted = _activeTaskIds.any(
        (id) => byId[id]?.status == TaskStatus.completed,
      );
      final anyFailed = _activeTaskIds.any(
        (id) => byId[id]?.status == TaskStatus.failed,
      );
      final canCelebrate = !_batchHadFailure && !anyFailed && anyCompleted;
      _batchHadFailure = false;
      if (allowEffects && canCelebrate) {
        nextShowSuccess = true;
        _successTimer?.cancel();
        _successTimer = Timer(_successDuration, () {
          if (!mounted) return;
          setState(() {
            _showSuccess = false;
          });
        });
      }
    } else {
      _batchHadFailure = false;
    }

    final nextNum = activeTasks.length;
    final changed =
        nextNum != _taskNum ||
        nextShowSuccess != _showSuccess ||
        nextActiveIds.length != _activeTaskIds.length;
    _activeTaskIds = nextActiveIds;

    if (changed) {
      if (allowEffects) {
        setState(() {
          _taskNum = nextNum;
          _showSuccess = nextShowSuccess;
        });
      } else {
        _taskNum = nextNum;
        _showSuccess = nextShowSuccess;
      }
    }
  }

  void _triggerEnqueuePulse() {
    if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
    _pulseController
      ..stop()
      ..forward(from: 0);
  }

  List<Task> _findTasksFormList(List<Task> tasks) {
    return tasks.where((task) {
      return [TaskStatus.process].contains(task.status);
    }).toList();
  }

  void _openTaskDrawer() {
    final navContext = PageKeyProvider.navigatorKey.currentContext;
    if (navContext == null) return;
    Scaffold.maybeOf(navContext)?.openEndDrawer();
  }

  Widget _buildProcessBar() {
    final theme = Theme.of(context).textTheme;
    final colors = AppColors.of(context);

    return GestureDetector(
      key: const ValueKey('task_drawer_opener_process'),
      onTap: _openTaskDrawer,
      child: AnimatedBuilder(
        animation: _pulseController,
        builder: (context, child) {
          final t = _pulseController.value;
          final pulse = t == 0 || t == 1 ? 0.0 : (1.0 - (t - 0.5).abs() * 2.0);
          final borderColor = Color.lerp(
            colors.border,
            colors.interactive,
            pulse,
          )!;
          return Container(
            height: 28,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: colors.cardBackground,
              borderRadius: const BorderRadius.all(Radius.circular(4)),
              border: Border.all(
                color: borderColor,
                width: AppBorderWidth.hairline + pulse,
              ),
            ),
            child: child,
          );
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${_taskNum == 0 ? 1 : _taskNum} 项任务',
              style: theme.labelMedium,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 20,
              height: 20,
              child: ValueListenableBuilder<double?>(
                valueListenable: taskManager.totalProcessProgress,
                builder: (context, progress, _) => CircularProgressIndicator(
                  value: progress,
                  padding: const EdgeInsets.all(4),
                  strokeWidth: 2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSuccessBar() {
    final theme = Theme.of(context).textTheme;
    final colors = AppColors.of(context);

    return GestureDetector(
      key: const ValueKey('task_drawer_opener_success'),
      onTap: _openTaskDrawer,
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: colors.cardBackground,
          borderRadius: const BorderRadius.all(Radius.circular(4)),
          border: Border.all(
            color: colors.success,
            width: AppBorderWidth.hairline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle_outline,
              size: AppIconSize.inline,
              color: colors.success,
            ),
            const SizedBox(width: AppSpacing.tight),
            Text(
              '已完成',
              style: theme.labelMedium?.copyWith(color: colors.success),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final visualState = _taskNum != 0
        ? _OpenerVisualState.process
        : _showSuccess
        ? _OpenerVisualState.success
        : _OpenerVisualState.idle;

    final Widget child = switch (visualState) {
      _OpenerVisualState.process => _buildProcessBar(),
      _OpenerVisualState.success => _buildSuccessBar(),
      _OpenerVisualState.idle => ReboundButton(
        key: const ValueKey('task_drawer_opener_idle'),
        backgroundColor: Colors.transparent,
        padding: const EdgeInsets.all(AppSpacing.inline),
        onTap: _openTaskDrawer,
        child: Icon(
          Icons.checklist,
          size: 20,
          color: AppColors.of(context).itemSecondary,
        ),
      ),
    };

    return HintLayer(
      hint: '打开任务列表',
      child: AnimatedSwitcher(
        duration: disableAnimations ? Duration.zero : animationDuration,
        transitionBuilder: SwitcherBuilders.fadeSlide(),
        layoutBuilder: (currentChild, previousChildren) => Stack(
          alignment: .centerRight,
          children: [...previousChildren, ?currentChild],
        ),
        child: child,
      ),
    );
  }
}
