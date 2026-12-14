import 'dart:async';
import 'dart:math' as math;

import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:flutter/material.dart';

import '../../../domain/task.dart';
import '../../../domain/task_manager.dart';

enum _OpenerVisualState { idle, process, error, success }

class TaskDrawerOpener extends StatefulWidget {
  const TaskDrawerOpener({super.key});

  @override
  State<StatefulWidget> createState() => _TaskDrawerOpenerState();
}

class _TaskDrawerOpenerState extends State<TaskDrawerOpener>
    with TickerProviderStateMixin {
  static const Duration _switchDuration = Duration(milliseconds: 220);
  static const Duration _glowPeriod = Duration(milliseconds: 2200);
  static const Duration _hopDuration = Duration(milliseconds: 240);
  static const Duration _successDuration = Duration(seconds: 2);
  static const Duration _errorDuration = Duration(seconds: 3);

  int _taskNum = 0;
  int _displayTaskNum = 1;
  Set<String> _activeTaskIds = <String>{};
  bool _batchHadFailure = false;
  _OpenerVisualState? _transientState;

  StreamSubscription<List<Task>>? _taskSubscription;
  Timer? _transientTimer;
  late final AnimationController _glowController;
  late final AnimationController _countHopController;
  late final Animation<double> _hopOffsetY;
  late final Animation<double> _hopScale;

  _OpenerVisualState get _visualState {
    if (_taskNum > 0) return _OpenerVisualState.process;
    return _transientState ?? _OpenerVisualState.idle;
  }

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(vsync: this, duration: _glowPeriod);
    _countHopController = AnimationController(
      vsync: this,
      duration: _hopDuration,
    );
    _hopOffsetY = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 0.0,
          end: -3.5,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: -3.5,
          end: 0.0,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 65,
      ),
    ]).animate(_countHopController);
    _hopScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 1.0,
          end: 1.16,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.16,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 65,
      ),
    ]).animate(_countHopController);

    _syncFromTasks(taskManager.currentTasks, allowEffects: false);
    _subscribeTaskStream();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncGlowAnimation();
  }

  @override
  void dispose() {
    _taskSubscription?.cancel();
    _transientTimer?.cancel();
    _glowController.dispose();
    _countHopController.dispose();
    super.dispose();
  }

  void _subscribeTaskStream() {
    _taskSubscription?.cancel();
    _taskSubscription = taskManager.stream.listen((tasks) {
      if (!mounted) return;
      _syncFromTasks(tasks, allowEffects: true);
    });
  }

  void _syncGlowAnimation() {
    if (!mounted) return;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final shouldRun =
        _visualState == _OpenerVisualState.process && !disableAnimations;
    if (shouldRun) {
      if (!_glowController.isAnimating) {
        _glowController.repeat();
      }
    } else if (_glowController.isAnimating) {
      _glowController.stop();
    }
  }

  void _startTransientState(_OpenerVisualState state, Duration duration) {
    _transientTimer?.cancel();
    _transientTimer = Timer(duration, () {
      if (!mounted) return;
      setState(() {
        _transientState = null;
      });
      _syncGlowAnimation();
    });
  }

  void _syncFromTasks(List<Task> tasks, {required bool allowEffects}) {
    final activeTasks = _findActiveTasks(tasks);
    final nextActiveIds = activeTasks.map((t) => t.id).toSet();
    final hasNewActive = nextActiveIds.difference(_activeTaskIds).isNotEmpty;

    final byId = <String, Task>{for (final t in tasks) t.id: t};
    if (_activeTaskIds.any((id) => byId[id]?.status == TaskStatus.failed)) {
      _batchHadFailure = true;
    }

    var nextTransient = _transientState;
    if (nextActiveIds.isNotEmpty) {
      if (hasNewActive && nextTransient != null) {
        _transientTimer?.cancel();
        _transientTimer = null;
        nextTransient = null;
      }
    } else if (_activeTaskIds.isNotEmpty) {
      final anyFailed =
          _batchHadFailure ||
          _activeTaskIds.any((id) => byId[id]?.status == TaskStatus.failed);
      final anyCompleted = _activeTaskIds.any(
        (id) => byId[id]?.status == TaskStatus.completed,
      );
      _batchHadFailure = false;
      if (allowEffects) {
        if (anyFailed) {
          nextTransient = _OpenerVisualState.error;
          _startTransientState(_OpenerVisualState.error, _errorDuration);
        } else if (anyCompleted) {
          nextTransient = _OpenerVisualState.success;
          _startTransientState(_OpenerVisualState.success, _successDuration);
        } else {
          _transientTimer?.cancel();
          _transientTimer = null;
          nextTransient = null;
        }
      }
    } else {
      _batchHadFailure = false;
    }

    final prevNum = _taskNum;
    final nextNum = activeTasks.length;
    final shouldHop =
        allowEffects && prevNum > 0 && nextNum > 0 && nextNum != prevNum;
    final changed =
        nextNum != _taskNum ||
        nextTransient != _transientState ||
        nextActiveIds.length != _activeTaskIds.length;
    _activeTaskIds = nextActiveIds;

    if (changed) {
      if (allowEffects) {
        setState(() {
          _taskNum = nextNum;
          if (nextNum > 0) _displayTaskNum = nextNum;
          _transientState = nextTransient;
        });
      } else {
        _taskNum = nextNum;
        if (nextNum > 0) _displayTaskNum = nextNum;
        _transientState = nextTransient;
      }
      if (mounted) {
        _syncGlowAnimation();
      }
    }

    if (shouldHop) {
      _triggerCountHop();
    }
  }

  void _triggerCountHop() {
    if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
    _countHopController
      ..stop()
      ..forward(from: 0);
  }

  List<Task> _findActiveTasks(List<Task> tasks) {
    return tasks.where((task) => task.status == TaskStatus.process).toList();
  }

  void _openTaskDrawer() {
    final navContext = PageKeyProvider.navigatorKey.currentContext;
    if (navContext == null) return;
    Scaffold.maybeOf(navContext)?.openEndDrawer();
  }

  Widget _buildProcessContent(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    final labelStyle = theme.labelMedium?.copyWith(color: colors.itemPrimary);

    return Padding(
      key: const ValueKey('task_drawer_opener_process'),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.related),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 14,
            height: 14,
            child: ValueListenableBuilder<double?>(
              valueListenable: taskManager.totalProcessProgress,
              builder: (context, progress, _) => CircularProgressIndicator(
                value: progress,
                strokeWidth: 2,
                color: colors.interactive,
                backgroundColor: colors.interactive.withValues(alpha: 0.18),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '后台任务 ',
            style: labelStyle,
            softWrap: false,
            maxLines: 1,
            overflow: TextOverflow.visible,
          ),
          AnimatedBuilder(
            animation: _countHopController,
            builder: (context, child) => Transform.translate(
              offset: Offset(0, _hopOffsetY.value),
              child: Transform.scale(scale: _hopScale.value, child: child),
            ),
            child: Text(
              '$_displayTaskNum',
              style: labelStyle?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              softWrap: false,
              maxLines: 1,
              overflow: TextOverflow.visible,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorContent(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final colors = AppColors.of(context);

    return Padding(
      key: const ValueKey('task_drawer_opener_error'),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.related),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(CuIcons.error, size: AppIconSize.inline, color: colors.error),
          const SizedBox(width: AppSpacing.tight),
          Text(
            '出现问题',
            style: theme.labelMedium?.copyWith(color: colors.error),
            softWrap: false,
            maxLines: 1,
            overflow: TextOverflow.visible,
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessContent(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final colors = AppColors.of(context);

    return Padding(
      key: const ValueKey('task_drawer_opener_success'),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.related),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            CuIcons.checkCircle,
            size: AppIconSize.inline,
            color: colors.success,
          ),
          const SizedBox(width: AppSpacing.tight),
          Text(
            '已完成',
            style: theme.labelMedium?.copyWith(color: colors.success),
            softWrap: false,
            maxLines: 1,
            overflow: TextOverflow.visible,
          ),
        ],
      ),
    );
  }

  Widget _buildIdleContent(BuildContext context) {
    return SizedBox(
      key: const ValueKey('task_drawer_opener_idle'),
      width: AppControlHeight.compact,
      height: AppControlHeight.compact,
      child: Center(
        child: Icon(
          Icons.checklist,
          size: 18,
          color: AppColors.of(context).itemSecondary,
        ),
      ),
    );
  }

  Widget _wrapAdaptiveWidth({
    required bool disableAnimations,
    required Duration duration,
    required Widget child,
  }) {
    if (disableAnimations) return child;
    return AnimatedSize(
      duration: duration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.centerRight,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final colors = AppColors.of(context);
    final visualState = _visualState;
    final switchDuration = disableAnimations ? Duration.zero : _switchDuration;

    final Widget innerContent = switch (visualState) {
      _OpenerVisualState.process => _buildProcessContent(context),
      _OpenerVisualState.error => _buildErrorContent(context),
      _OpenerVisualState.success => _buildSuccessContent(context),
      _OpenerVisualState.idle => _buildIdleContent(context),
    };

    final Color shellBackground = visualState == _OpenerVisualState.idle
        ? Colors.transparent
        : colors.cardBackground;

    return HintLayer(
      hint: '打开任务列表',
      child: CustomPaint(
        foregroundPainter: _TaskOpenerBorderGlowPainter(
          state: visualState,
          progress: _glowController,
          radius: AppRadius.control,
          accentColor: colors.interactive,
          errorColor: colors.error,
          successColor: colors.success,
          disableAnimations: disableAnimations,
        ),
        child: SizedBox(
          height: AppControlHeight.compact,
          child: CuPressable(
            borderRadius: AppRadius.controlShape,
            padding: EdgeInsets.zero,
            backgroundColor: shellBackground,
            onTap: _openTaskDrawer,
            child: ClipRRect(
              borderRadius: AppRadius.controlShape,
              child: _wrapAdaptiveWidth(
                disableAnimations: disableAnimations,
                duration: switchDuration,
                child: SizedBox(
                  height: AppControlHeight.compact,
                  child: AnimatedSwitcher(
                    duration: switchDuration,
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) =>
                        FadeTransition(opacity: animation, child: child),
                    layoutBuilder: (currentChild, previousChildren) => Stack(
                      alignment: Alignment.center,
                      children: [
                        for (final prev in previousChildren)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: Center(
                                child: OverflowBox(
                                  maxWidth: double.infinity,
                                  child: prev,
                                ),
                              ),
                            ),
                          ),
                        ?currentChild,
                      ],
                    ),
                    child: innerContent,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TaskOpenerBorderGlowPainter extends CustomPainter {
  final _OpenerVisualState state;
  final Animation<double> progress;
  final double radius;
  final Color accentColor;
  final Color errorColor;
  final Color successColor;
  final bool disableAnimations;

  const _TaskOpenerBorderGlowPainter({
    required this.state,
    required this.progress,
    required this.radius,
    required this.accentColor,
    required this.errorColor,
    required this.successColor,
    required this.disableAnimations,
  }) : super(repaint: progress);

  @override
  void paint(Canvas canvas, Size size) {
    if (state == _OpenerVisualState.idle || size.isEmpty) return;

    final rect = Offset.zero & size;
    final inset = 0.75;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(inset),
      Radius.circular(math.max(0, radius - inset)),
    );

    if (state == _OpenerVisualState.error) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..color = errorColor.withValues(alpha: 0.7);
      canvas.drawRRect(rrect, paint);
      return;
    }

    if (state == _OpenerVisualState.success) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..color = successColor.withValues(alpha: 0.7);
      canvas.drawRRect(rrect, paint);
      return;
    }

    // process 状态：主题色底轨 + 循环眩光描边
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = accentColor.withValues(alpha: 0.22);
    canvas.drawRRect(rrect, trackPaint);

    if (disableAnimations) {
      final staticPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = accentColor.withValues(alpha: 0.85);
      canvas.drawRRect(rrect, staticPaint);
      return;
    }

    final angle = progress.value * math.pi * 2;
    final highlight = Color.lerp(accentColor, Colors.white, 0.35)!;

    final glowShader = SweepGradient(
      colors: [
        accentColor.withValues(alpha: 0.0),
        accentColor.withValues(alpha: 0.0),
        accentColor.withValues(alpha: 0.28),
        accentColor.withValues(alpha: 0.55),
        accentColor.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.58, 0.78, 0.90, 1.0],
      transform: GradientRotation(angle),
    ).createShader(rect);

    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..shader = glowShader
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    canvas.drawRRect(rrect, glowPaint);

    final rimShader = SweepGradient(
      colors: [
        accentColor.withValues(alpha: 0.0),
        accentColor.withValues(alpha: 0.0),
        accentColor.withValues(alpha: 0.32),
        accentColor.withValues(alpha: 0.95),
        highlight,
        accentColor.withValues(alpha: 0.2),
        accentColor.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.56, 0.74, 0.86, 0.92, 0.97, 1.0],
      transform: GradientRotation(angle),
    ).createShader(rect);

    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..shader = rimShader;
    canvas.drawRRect(rrect, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _TaskOpenerBorderGlowPainter oldDelegate) {
    return oldDelegate.state != state ||
        oldDelegate.radius != radius ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.errorColor != errorColor ||
        oldDelegate.successColor != successColor ||
        oldDelegate.disableAnimations != disableAnimations;
  }
}
