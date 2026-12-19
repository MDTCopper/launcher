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
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';

enum _OpenerVisualState { idle, process, error, success }

class TaskDrawerOpener extends StatefulWidget {
  const TaskDrawerOpener({super.key});

  @override
  State<StatefulWidget> createState() => _TaskDrawerOpenerState();
}

class _TaskDrawerOpenerState extends State<TaskDrawerOpener>
    with TickerProviderStateMixin {
  static const Duration _switchDuration = Duration(milliseconds: 280);
  static const Duration _glowPeriod = Duration(milliseconds: 2200);
  static const Duration _hopDuration = Duration(milliseconds: 240);
  static const Duration _successDuration = Duration(seconds: 2);
  static const Duration _errorDuration = Duration(seconds: 3);

  int _taskNum = 0;
  int _displayTaskNum = 1;
  Set<String> _activeTaskIds = <String>{};
  bool _batchHadFailure = false;
  _OpenerVisualState? _transientState;

  /// 外壳样式（描边、眩光强度、胶囊底色）连续过渡的起止状态
  _OpenerVisualState _fromVisualState = _OpenerVisualState.idle;
  _OpenerVisualState _toVisualState = _OpenerVisualState.idle;

  StreamSubscription<List<Task>>? _taskSubscription;
  Timer? _transientTimer;
  late final AnimationController _glowController;
  late final AnimationController _styleController;
  late final Animation<double> _styleCurve;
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
    _styleController = AnimationController(
      vsync: this,
      duration: _switchDuration,
      value: 1.0,
    )..addStatusListener(_handleStyleStatus);
    _styleCurve = CurvedAnimation(
      parent: _styleController,
      curve: Curves.easeInOutCubic,
    );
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
    _fromVisualState = _visualState;
    _toVisualState = _visualState;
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
    _styleController
      ..removeStatusListener(_handleStyleStatus)
      ..dispose();
    _glowController.dispose();
    _countHopController.dispose();
    super.dispose();
  }

  void _handleStyleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _fromVisualState = _toVisualState;
      _syncGlowAnimation();
    }
  }

  void _subscribeTaskStream() {
    _taskSubscription?.cancel();
    _taskSubscription = taskManager.stream.listen((tasks) {
      if (!mounted) return;
      _syncFromTasks(tasks, allowEffects: true);
    });
  }

  /// 只要当前处于 process，或正从 process 淡出眩光，就保持眩光流动，避免收尾瞬间定格
  bool get _needsGlowTicker =>
      _toVisualState == _OpenerVisualState.process ||
      (_fromVisualState == _OpenerVisualState.process &&
          _styleController.isAnimating);

  void _syncGlowAnimation() {
    if (!mounted) return;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final shouldRun = _needsGlowTicker && !disableAnimations;
    if (shouldRun) {
      if (!_glowController.isAnimating) {
        _glowController.repeat();
      }
    } else if (_glowController.isAnimating) {
      _glowController.stop();
    }
  }

  void _transitionVisualState(_OpenerVisualState nextState) {
    if (nextState == _toVisualState) return;
    _fromVisualState = _toVisualState;
    _toVisualState = nextState;
    if (!mounted || MediaQuery.disableAnimationsOf(context)) {
      _fromVisualState = nextState;
      _styleController.value = 1.0;
    } else {
      _styleController.forward(from: 0.0);
    }
    _syncGlowAnimation();
  }

  void _startTransientState(_OpenerVisualState state, Duration duration) {
    _transientTimer?.cancel();
    _transientTimer = Timer(duration, () {
      if (!mounted) return;
      setState(() {
        _transientState = null;
        _transitionVisualState(_visualState);
      });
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
          _transitionVisualState(_visualState);
        });
      } else {
        _taskNum = nextNum;
        if (nextNum > 0) _displayTaskNum = nextNum;
        _transientState = nextTransient;
        _fromVisualState = _visualState;
        _toVisualState = _visualState;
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

  Color _borderColorFor(
    _OpenerVisualState state,
    AppColors colors, {
    _OpenerVisualState? peer,
  }) {
    return switch (state) {
      _OpenerVisualState.process => colors.interactive.withValues(alpha: 0.22),
      _OpenerVisualState.success => colors.success.withValues(alpha: 0.72),
      _OpenerVisualState.error => colors.error.withValues(alpha: 0.72),
      _OpenerVisualState.idle =>
        (peer != null && peer != _OpenerVisualState.idle)
            ? _borderColorFor(peer, colors).withValues(alpha: 0.0)
            : Colors.transparent,
    };
  }

  double _glowOpacityFor(_OpenerVisualState state) =>
      state == _OpenerVisualState.process ? 1.0 : 0.0;

  double _bgOpacityFor(_OpenerVisualState state) =>
      state == _OpenerVisualState.idle ? 0.0 : 1.0;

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
              builder: (context, progress, _) {
                if (progress == null) {
                  return DotMatrixLoading(size: 14);
                }
                return CustomPaint(
                  painter: _MiniProgressRingPainter(
                    progress: progress.clamp(0.0, 1.0),
                    color: colors.interactive,
                    trackColor: colors.interactive.withValues(alpha: 0.18),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 6),
          Text(
            (context.maybeL10n ?? AppL10n.current).taskOpenerBackground,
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
            (context.maybeL10n ?? AppL10n.current).taskOpenerError,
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
            (context.maybeL10n ?? AppL10n.current).taskStatusCompleted,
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
          CuIcons.checklist,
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
      curve: Curves.easeInOutCubic,
      alignment: Alignment.centerRight,
      child: child,
    );
  }

  /// 两段式错峰切换：
  /// - 退场内容在前 42% 内快速淡出并微缩，在胶囊完全收窄前清空文字，杜绝窄框硬裁切
  /// - 入场内容在后 58% 轻盈浮现并落位，和外框变形节奏契合
  Widget _buildContentTransition(
    Widget child,
    Animation<double> animation,
    Key currentKey,
  ) {
    final isIncoming = child.key == currentKey;
    if (isIncoming) {
      final fade = CurvedAnimation(
        parent: animation,
        curve: const Interval(0.42, 1.0, curve: Curves.easeOutCubic),
      );
      final scale = Tween<double>(begin: 0.92, end: 1.0).animate(fade);
      return FadeTransition(
        opacity: fade,
        child: ScaleTransition(scale: scale, child: child),
      );
    }

    // AnimatedSwitcher 退场动画由 1.0 倒走到 0.0：
    // [0.58, 1.0] 对应实际时间轴的前 42%（1.0 -> 0.58 时透明归零）
    final fadeOut = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.58, 1.0, curve: Curves.easeInCubic),
    );
    final scaleOut = Tween<double>(begin: 0.94, end: 1.0).animate(fadeOut);
    return FadeTransition(
      opacity: fadeOut,
      child: ScaleTransition(scale: scaleOut, child: child),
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
    final currentKey = innerContent.key!;

    final fromBorder = _borderColorFor(
      _fromVisualState,
      colors,
      peer: _toVisualState,
    );
    final toBorder = _borderColorFor(
      _toVisualState,
      colors,
      peer: _fromVisualState,
    );
    final fromGlow = _glowOpacityFor(_fromVisualState);
    final toGlow = _glowOpacityFor(_toVisualState);
    final fromBg = _bgOpacityFor(_fromVisualState);
    final toBg = _bgOpacityFor(_toVisualState);

    return HintLayer(
      hint: (context.maybeL10n ?? AppL10n.current).taskOpenerOpenHint,
      child: AnimatedBuilder(
        animation: _styleCurve,
        builder: (context, child) {
          final t = disableAnimations ? 1.0 : _styleCurve.value;
          final borderColor = Color.lerp(fromBorder, toBorder, t)!;
          final glowOpacity = fromGlow + (toGlow - fromGlow) * t;
          final bgOpacity = fromBg + (toBg - fromBg) * t;
          final shellBackground = bgOpacity <= 0.001
              ? Colors.transparent
              : colors.cardBackground.withValues(alpha: bgOpacity);

          return CustomPaint(
            foregroundPainter: _TaskOpenerBorderGlowPainter(
              borderColor: borderColor,
              glowOpacity: glowOpacity,
              progress: _glowController,
              radius: AppRadius.control,
              accentColor: colors.interactive,
              disableAnimations: disableAnimations,
            ),
            child: SizedBox(
              height: AppControlHeight.compact,
              child: CuPressable(
                borderRadius: AppRadius.controlShape,
                padding: EdgeInsets.zero,
                backgroundColor: shellBackground,
                onTap: _openTaskDrawer,
                child: child!,
              ),
            ),
          );
        },
        child: ClipRRect(
          borderRadius: AppRadius.controlShape,
          child: _wrapAdaptiveWidth(
            disableAnimations: disableAnimations,
            duration: switchDuration,
            child: SizedBox(
              height: AppControlHeight.compact,
              child: AnimatedSwitcher(
                duration: switchDuration,
                transitionBuilder: (child, animation) =>
                    _buildContentTransition(child, animation, currentKey),
                layoutBuilder: (currentChild, previousChildren) => Stack(
                  alignment: Alignment.centerRight,
                  children: [
                    for (final prev in previousChildren)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: OverflowBox(
                              maxWidth: double.infinity,
                              alignment: Alignment.centerRight,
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
    );
  }
}

class _TaskOpenerBorderGlowPainter extends CustomPainter {
  final Color borderColor;
  final double glowOpacity;
  final Animation<double> progress;
  final double radius;
  final Color accentColor;
  final bool disableAnimations;

  const _TaskOpenerBorderGlowPainter({
    required this.borderColor,
    required this.glowOpacity,
    required this.progress,
    required this.radius,
    required this.accentColor,
    required this.disableAnimations,
  }) : super(repaint: progress);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final hasBorder = borderColor.a > 0.003;
    final hasGlow = glowOpacity > 0.003;
    if (!hasBorder && !hasGlow) return;

    final rect = Offset.zero & size;
    const inset = 0.75;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(inset),
      Radius.circular(math.max(0, radius - inset)),
    );

    // 基础边框 / 底轨：颜色与透明度均由外部平滑插值，无瞬切
    if (hasBorder) {
      final strokeWidth = hasGlow ? 1.0 : 1.25;
      final basePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = borderColor;
      canvas.drawRRect(rrect, basePaint);
    }

    if (!hasGlow) return;

    if (disableAnimations) {
      final staticPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = accentColor.withValues(alpha: 0.85 * glowOpacity);
      canvas.drawRRect(rrect, staticPaint);
      return;
    }

    final angle = progress.value * math.pi * 2;
    final highlight = Color.lerp(accentColor, Colors.white, 0.35)!;

    final glowShader = SweepGradient(
      colors: [
        accentColor.withValues(alpha: 0.0),
        accentColor.withValues(alpha: 0.0),
        accentColor.withValues(alpha: 0.28 * glowOpacity),
        accentColor.withValues(alpha: 0.55 * glowOpacity),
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
        accentColor.withValues(alpha: 0.32 * glowOpacity),
        accentColor.withValues(alpha: 0.95 * glowOpacity),
        highlight.withValues(alpha: glowOpacity),
        accentColor.withValues(alpha: 0.2 * glowOpacity),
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
    return oldDelegate.borderColor != borderColor ||
        oldDelegate.glowOpacity != glowOpacity ||
        oldDelegate.radius != radius ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.disableAnimations != disableAnimations;
  }
}


class _MiniProgressRingPainter extends CustomPainter {
  const _MiniProgressRingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  final double progress;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 2.0;
    final rect = Offset.zero & size;
    final inset = rect.deflate(strokeWidth / 2);
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final fgPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(inset, 0, 6.283185307179586, false, trackPaint);
    canvas.drawArc(inset, -1.5707963267948966, progress * 6.283185307179586, false, fgPaint);
  }

  @override
  bool shouldRepaint(covariant _MiniProgressRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor;
}
