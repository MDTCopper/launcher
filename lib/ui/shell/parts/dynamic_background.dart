import 'dart:async';
import 'dart:math' as math;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 解析动态背景切页脉冲时长：优先沿用路由转场时长，未传或非正数时回退舞台默认 610ms
@visibleForTesting
Duration resolveDynamicBackgroundBoostDuration(Duration? requested) {
  if (requested != null && requested > Duration.zero) {
    return requested;
  }
  return StageTimeline.routeDuration;
}

/// 依据窗口逻辑面积计算常驻重绘间隔（多久推一次相位）
///
/// 窗口越大，每帧重绘的像素越多 ⇒ 间隔越长；缓慢漂移时低帧率观感几乎无差别。
/// 切页脉冲期间会自动提频至上限 33ms，脉冲结束立即恢复常驻节流或彻底停表
@visibleForTesting
Duration repaintIntervalFor(Size size, Duration duration) {
  final interval = switch (size.width * size.height) {
    < 500000 => 33, // 小窗 ~30fps
    < 1200000 => 50, // ~20fps
    < 2200000 => 83, // ~12fps
    _ => 125, // 大窗 / 4K ~8fps
  };
  final longest = math.max(1, duration.inMilliseconds);
  return Duration(milliseconds: math.min(interval, longest));
}

/// 全局常驻动态背景容器
///
/// 挂在 [AppShell] 内容区最底层，在 [child] 之下渲染纯底色与所选的几何动态纹理：
/// - 支持多种风格：[DynamicBackgroundStyle.driftingGrid] / [DynamicBackgroundStyle.hexLattice] /
///   [DynamicBackgroundStyle.contourField] / [DynamicBackgroundStyle.starfieldDrift] / [DynamicBackgroundStyle.none]
/// - 支持选择性动态：[DynamicBackgroundMotion.continuous]（持续动态）/
///   [DynamicBackgroundMotion.transitionOnly]（仅切页时动，平时零后台重绘）/
///   [DynamicBackgroundMotion.still]（静止）
/// - 页面切换时通过 [triggerRouteBoost] 触发平滑推进，动画时长与页面舞台 [StageTimeline.routeDuration]（610ms）对齐
class DynamicBackground extends StatefulWidget {
  const DynamicBackground({
    super.key,
    required this.child,
    this.style = DynamicBackgroundStyle.driftingGrid,
    this.motion = DynamicBackgroundMotion.continuous,
    this.animate = true,
    this.cycleDuration = const Duration(seconds: 78),
    this.staticPhase = 0.25,
  });

  /// 全局样式状态：AppShell 监听它实时切换背景纹理
  static final ValueNotifier<DynamicBackgroundStyle> styleNotifier =
      ValueNotifier<DynamicBackgroundStyle>(
        DynamicBackgroundStyle.driftingGrid,
      );

  /// 全局动态方式状态：AppShell 监听它实时切换「持续动态 / 仅切页动 / 静止」
  static final ValueNotifier<DynamicBackgroundMotion> motionNotifier =
      ValueNotifier<DynamicBackgroundMotion>(
        DynamicBackgroundMotion.continuous,
      );

  /// 转场脉冲触发器：每次页面切换累加序号并携带当次路由转场时长
  static final ValueNotifier<({int seq, Duration duration})> _boostTrigger =
      ValueNotifier<({int seq, Duration duration})>((
        seq: 0,
        duration: StageTimeline.routeDuration,
      ));

  /// 通知动态背景随路由切换平滑推进一次，时长默认匹配页面舞台 [StageTimeline.routeDuration]
  static void triggerRouteBoost({Duration? duration}) {
    final resolved = resolveDynamicBackgroundBoostDuration(duration);
    _boostTrigger.value = (
      seq: _boostTrigger.value.seq + 1,
      duration: resolved,
    );
  }

  /// 游戏启动中（尚未进入主界面）的全局背景加速开关
  static final ValueNotifier<bool> launchAcceleratingNotifier =
      ValueNotifier<bool>(false);

  static final Object _defaultLaunchOwner = Object();
  static final Set<Object> _launchAccelerationOwners = <Object>{};

  /// 按调用方持有者设置「游戏启动中」背景加速状态，避免多实例叠加或销毁时互相覆盖
  static void setLaunchAcceleratingFor(Object owner, bool active) {
    final changed = active
        ? _launchAccelerationOwners.add(owner)
        : _launchAccelerationOwners.remove(owner);
    if (!changed) return;
    final next = _launchAccelerationOwners.isNotEmpty;
    if (launchAcceleratingNotifier.value != next) {
      launchAcceleratingNotifier.value = next;
    }
  }

  /// 设置「游戏启动中」背景加速状态：开启后平滑提速，结束后平滑回落
  static void setLaunchAccelerating(bool active) {
    setLaunchAcceleratingFor(_defaultLaunchOwner, active);
  }

  static void syncFromConfig() {
    final options = config.setting.personalizationOptions;
    styleNotifier.value = options.dynamicBackgroundStyle;
    motionNotifier.value = options.dynamicBackgroundMotion;
  }

  static void setStyle(DynamicBackgroundStyle value) {
    final options = config.setting.personalizationOptions;
    if (styleNotifier.value == value &&
        options.dynamicBackgroundStyle == value) {
      return;
    }
    styleNotifier.value = value;
    options.dynamicBackgroundStyle = value;
    config.save();
  }

  static void setMotion(DynamicBackgroundMotion value) {
    final options = config.setting.personalizationOptions;
    if (motionNotifier.value == value &&
        options.dynamicBackgroundMotion == value) {
      return;
    }
    motionNotifier.value = value;
    options.dynamicBackgroundMotion = value;
    config.save();
  }

  /// 前景内容，渲染在背景纹理之上
  final Widget child;

  /// 动态背景纹理样式
  final DynamicBackgroundStyle style;

  /// 动态方式：持续动态 / 仅切页动 / 静止
  final DynamicBackgroundMotion motion;

  /// 是否允许播放动态效果；false 时定格当前相位
  final bool animate;

  /// 完整无缝循环周期
  final Duration cycleDuration;

  /// 初始静态相位（0~1）
  final double staticPhase;

  @override
  State<DynamicBackground> createState() => _DynamicBackgroundState();
}

class _DynamicBackgroundState extends State<DynamicBackground>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final ValueNotifier<double> _phase = ValueNotifier<double>(
    widget.staticPhase,
  );
  final Stopwatch _clock = Stopwatch();

  /// 路由切换 / 样式切换平滑推进脉冲：额外推进相位 + 平滑衰减进度
  final Stopwatch _boostClock = Stopwatch();
  double _accumulatedBoost = 0.0;
  double _lastAppliedBoost = 0.0;
  int _activeBoostDurationMs = StageTimeline.routeDuration.inMilliseconds;
  double _activeBoostDelta = _boostPhaseDelta;

  /// 游戏启动前背景加速：按速度倍率积分推进相位，启停平滑过渡、无相位跳变
  static const double _launchMaxExtraSpeed = 5.0;
  static const double _launchRampUpSeconds = 0.6;
  static const double _launchRampDownSeconds = 0.9;
  final Stopwatch _launchClock = Stopwatch();
  int _lastLaunchClockUs = 0;
  double _launchExtraSpeed = 0.0;
  double _accumulatedLaunchPhase = 0.0;

  /// 不同动态背景样式切换过渡：快速位移脉冲 + 淡出/淡入交叠过渡
  static const Duration _styleTransitionDuration = Duration(milliseconds: 560);
  static const double _styleSwitchPhaseDelta = 52.0 / 120.0;

  late final AnimationController _styleTransition = AnimationController(
    vsync: this,
    duration: _styleTransitionDuration,
  )..addStatusListener(_onStyleTransitionStatus);
  DynamicBackgroundStyle? _outgoingStyle;

  Timer? _ticker;
  Duration? _runningInterval;
  Timer? _resizeResumeTimer;
  Duration _interval = const Duration(milliseconds: 33);
  bool _isResizing = false;

  static const _resizeResumeDelay = Duration(milliseconds: 500);

  /// 切页脉冲期间的帧率上限间隔（约 30fps），避免大窗低频节流导致 610ms 转场跳帧
  static const _boostMaxInterval = Duration(milliseconds: 33);

  /// 与 [_DriftingGridPainter] 共用的网格几何：单周期水平 3 格 × 40px = 120px，
  /// 切页脉冲推进约 30px（匹配 610ms 舞台舒展距离，4 种纹理共用同一相位增量）
  static const double _boostPhaseDelta = 30.0 / 120.0;

  bool get _hasVisualLayer => widget.style != DynamicBackgroundStyle.none;

  bool get _allowsContinuousDrift =>
      _hasVisualLayer &&
      widget.animate &&
      widget.motion == DynamicBackgroundMotion.continuous;

  bool get _allowsRouteBoost =>
      _hasVisualLayer &&
      widget.animate &&
      widget.motion != DynamicBackgroundMotion.still;

  bool get _allowsLaunchAcceleration => _allowsRouteBoost;

  bool get _wantsLaunchAcceleration =>
      _allowsLaunchAcceleration &&
      DynamicBackground.launchAcceleratingNotifier.value;

  bool get _isLaunchSpeedActive =>
      _launchClock.isRunning || _launchExtraSpeed > 0.0001;

  @visibleForTesting
  bool get debugIsTicking => _ticker != null;

  @visibleForTesting
  double get debugLaunchExtraSpeed => _launchExtraSpeed;

  @visibleForTesting
  bool get debugIsLaunchAccelerating => _launchClock.isRunning;

  @visibleForTesting
  void debugStepLaunch(Duration dt) {
    final finished = _stepLaunchAcceleration(dt.inMicroseconds);
    _updatePhase();
    if (finished) {
      _syncTickerState();
    }
  }

  @visibleForTesting
  double get debugPhase => _phase.value;

  bool get _isStyleTransitioning =>
      _outgoingStyle != null && _styleTransition.isAnimating;

  @visibleForTesting
  int get debugActiveBoostDurationMs => _activeBoostDurationMs;

  @visibleForTesting
  bool get debugIsStyleTransitioning => _isStyleTransitioning;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    DynamicBackground._boostTrigger.addListener(_onBoostTriggered);
    DynamicBackground.launchAcceleratingNotifier.addListener(
      _onLaunchAcceleratingChanged,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_wantsLaunchAcceleration && !_launchClock.isRunning && !_isResizing) {
      _launchClock
        ..reset()
        ..start();
      _lastLaunchClockUs = 0;
    }
    _syncTickerState();
  }

  @override
  void didChangeMetrics() {
    // 窗口拖拽缩放时暂停重绘，避免每帧整页重画
    _isResizing = true;
    _stopTicking(stopBoost: true);
    _resizeResumeTimer?.cancel();
    _resizeResumeTimer = Timer(_resizeResumeDelay, () {
      _isResizing = false;
      if (!mounted) return;
      if (_wantsLaunchAcceleration &&
          TickerMode.valuesOf(context).enabled &&
          !_launchClock.isRunning) {
        _launchClock
          ..reset()
          ..start();
        _lastLaunchClockUs = 0;
      }
      _syncTickerState();
    });
  }

  void _onStyleTransitionStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed ||
        status == AnimationStatus.dismissed) {
      if (_outgoingStyle != null && mounted) {
        setState(() => _outgoingStyle = null);
      } else {
        _outgoingStyle = null;
      }
      _syncTickerState();
    }
  }

  void _startStyleTransition(DynamicBackgroundStyle previousStyle) {
    if (!widget.animate) {
      _outgoingStyle = null;
      _styleTransition.stop();
      return;
    }
    _outgoingStyle = previousStyle;
    _styleTransition.forward(from: 0);
    // 切换不同背景类型时触发一段更快的位移脉冲，随后平滑减速并淡化过渡到目标态
    _accumulatedBoost = (_accumulatedBoost + _lastAppliedBoost) % 1.0;
    _lastAppliedBoost = 0.0;
    _activeBoostDurationMs = _styleTransitionDuration.inMilliseconds;
    _activeBoostDelta = _styleSwitchPhaseDelta;
    _boostClock
      ..reset()
      ..start();
    _syncTickerState();
    _advance();
  }

  @override
  void didUpdateWidget(covariant DynamicBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    final styleChanged = oldWidget.style != widget.style;
    if (styleChanged) {
      _startStyleTransition(oldWidget.style);
    }

    if (!_allowsRouteBoost && !_isStyleTransitioning) {
      _resizeResumeTimer?.cancel();
      _isResizing = false;
      _stopTicking(stopBoost: true);
      if (!widget.animate) {
        _phase.value = widget.staticPhase;
      }
      return;
    }

    if (!_allowsContinuousDrift) {
      // 切到「仅切页动」或过渡期：停掉常驻时钟，若当前无进行中的脉冲/样式过渡则停表
      _resizeResumeTimer?.cancel();
      _isResizing = false;
      _clock.stop();
      if (!_boostClock.isRunning &&
          !_isStyleTransitioning &&
          !_isLaunchSpeedActive) {
        _ticker?.cancel();
        _ticker = null;
        _runningInterval = null;
      } else {
        _syncTickerState();
      }
      return;
    }

    final wasContinuous =
        oldWidget.style != DynamicBackgroundStyle.none &&
        oldWidget.animate &&
        oldWidget.motion == DynamicBackgroundMotion.continuous;
    if (!wasContinuous ||
        oldWidget.cycleDuration != widget.cycleDuration ||
        styleChanged) {
      _syncTickerState();
    }
  }

  void _onBoostTriggered() {
    if (!mounted ||
        _isResizing ||
        !_allowsRouteBoost ||
        !TickerMode.valuesOf(context).enabled) {
      return;
    }
    _accumulatedBoost = (_accumulatedBoost + _lastAppliedBoost) % 1.0;
    _lastAppliedBoost = 0.0;
    _activeBoostDurationMs =
        DynamicBackground._boostTrigger.value.duration.inMilliseconds;
    _activeBoostDelta = _boostPhaseDelta;
    _boostClock
      ..reset()
      ..start();
    _syncTickerState();
    _advance();
  }

  void _onLaunchAcceleratingChanged() {
    if (!mounted) return;
    if (_wantsLaunchAcceleration) {
      if (_isResizing || !TickerMode.valuesOf(context).enabled) return;
      if (!_launchClock.isRunning) {
        _launchClock
          ..reset()
          ..start();
        _lastLaunchClockUs = 0;
      }
      _syncTickerState();
      _advance();
      return;
    }

    if (!_allowsLaunchAcceleration ||
        _isResizing ||
        !TickerMode.valuesOf(context).enabled ||
        _launchExtraSpeed <= 0.0001) {
      _launchExtraSpeed = 0.0;
      _launchClock
        ..stop()
        ..reset();
      _lastLaunchClockUs = 0;
      _syncTickerState();
      return;
    }

    // 仍在高速态：保持时钟运转，交由 _advance 平滑减速到 0 后自动停表
    if (!_launchClock.isRunning) {
      _launchClock
        ..reset()
        ..start();
      _lastLaunchClockUs = 0;
    }
    _syncTickerState();
  }

  Duration _desiredTickInterval() {
    if ((_boostClock.isRunning || _isLaunchSpeedActive) &&
        _interval > _boostMaxInterval) {
      return _boostMaxInterval;
    }
    return _interval;
  }

  void _syncTickerState() {
    if (!mounted) return;
    final tickerEnabled = TickerMode.valuesOf(context).enabled;
    final shouldTick =
        tickerEnabled &&
        !_isResizing &&
        (_allowsContinuousDrift ||
            (_allowsRouteBoost && _boostClock.isRunning) ||
            (_allowsLaunchAcceleration && _isLaunchSpeedActive) ||
            (_isStyleTransitioning && _boostClock.isRunning));
    if (!shouldTick) {
      _stopTicking(
        stopBoost:
            !tickerEnabled || (!_allowsRouteBoost && !_isStyleTransitioning),
      );
      return;
    }
    _interval = repaintIntervalFor(
      MediaQuery.sizeOf(context),
      widget.cycleDuration,
    );
    final desired = _desiredTickInterval();
    if (_allowsContinuousDrift) {
      _clock.start();
    } else {
      _clock.stop();
    }
    if (_ticker == null || _runningInterval != desired) {
      _startTicking(desired);
    }
  }

  @override
  void dispose() {
    _resizeResumeTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    DynamicBackground._boostTrigger.removeListener(_onBoostTriggered);
    DynamicBackground.launchAcceleratingNotifier.removeListener(
      _onLaunchAcceleratingChanged,
    );
    _stopTicking(stopBoost: true);
    _styleTransition.removeStatusListener(_onStyleTransitionStatus);
    _styleTransition.dispose();
    _phase.dispose();
    super.dispose();
  }

  void _startTicking(Duration interval) {
    _ticker?.cancel();
    _runningInterval = interval;
    _ticker = Timer.periodic(interval, (_) => _advance());
  }

  void _stopTicking({required bool stopBoost}) {
    _ticker?.cancel();
    _ticker = null;
    _runningInterval = null;
    _clock.stop();
    if (stopBoost && _boostClock.isRunning) {
      _accumulatedBoost = (_accumulatedBoost + _lastAppliedBoost) % 1.0;
      _lastAppliedBoost = 0.0;
      _boostClock
        ..stop()
        ..reset();
    }
    if (stopBoost && _isLaunchSpeedActive) {
      _launchExtraSpeed = 0.0;
      _launchClock
        ..stop()
        ..reset();
      _lastLaunchClockUs = 0;
    } else if (_launchClock.isRunning) {
      _launchClock.stop();
    }
  }

  bool _stepLaunchAcceleration(int dtUs) {
    final cycle = widget.cycleDuration.inMicroseconds;
    if (cycle <= 0 || dtUs <= 0) {
      if (!_wantsLaunchAcceleration && _launchExtraSpeed <= 0.0001) {
        _launchExtraSpeed = 0.0;
        _launchClock
          ..stop()
          ..reset();
        _lastLaunchClockUs = 0;
        return true;
      }
      return false;
    }

    final clampedDtUs = dtUs.clamp(0, 250000);
    final dtSec = clampedDtUs / 1000000.0;
    final target = _wantsLaunchAcceleration ? _launchMaxExtraSpeed : 0.0;
    final prevSpeed = _launchExtraSpeed;
    if (prevSpeed < target) {
      final step = dtSec * (_launchMaxExtraSpeed / _launchRampUpSeconds);
      _launchExtraSpeed = math.min(target, prevSpeed + step);
    } else if (prevSpeed > target) {
      final step = dtSec * (_launchMaxExtraSpeed / _launchRampDownSeconds);
      _launchExtraSpeed = math.max(target, prevSpeed - step);
    }

    final avgSpeed = (prevSpeed + _launchExtraSpeed) * 0.5;
    if (avgSpeed > 0) {
      _accumulatedLaunchPhase =
          (_accumulatedLaunchPhase + avgSpeed * (clampedDtUs / cycle)) % 1.0;
    }

    if (!_wantsLaunchAcceleration && _launchExtraSpeed <= 0.0001) {
      _launchExtraSpeed = 0.0;
      _launchClock
        ..stop()
        ..reset();
      _lastLaunchClockUs = 0;
      return true;
    }
    return false;
  }

  void _advance() {
    if (!mounted) return;
    var boostJustFinished = false;
    if (_boostClock.isRunning) {
      final span = math.max(1, _activeBoostDurationMs);
      final t = (_boostClock.elapsedMilliseconds / span).clamp(0.0, 1.0);
      final eased = Curves.easeOutCubic.transform(t);
      _lastAppliedBoost = eased * _activeBoostDelta;
      if (t >= 1.0) {
        _accumulatedBoost = (_accumulatedBoost + _lastAppliedBoost) % 1.0;
        _lastAppliedBoost = 0.0;
        _boostClock
          ..stop()
          ..reset();
        boostJustFinished = true;
      }
    }
    var launchJustFinished = false;
    if (_launchClock.isRunning) {
      final nowUs = _launchClock.elapsedMicroseconds;
      final dtUs = math.max(0, nowUs - _lastLaunchClockUs);
      _lastLaunchClockUs = nowUs;
      launchJustFinished = _stepLaunchAcceleration(dtUs);
    }
    _updatePhase();
    if (boostJustFinished || launchJustFinished) {
      _syncTickerState();
    }
  }

  void _updatePhase() {
    final cycle = widget.cycleDuration.inMicroseconds;
    if (cycle <= 0) return;
    final baseOffset = (_clock.elapsedMicroseconds % cycle) / cycle;
    _phase.value =
        (widget.staticPhase +
            baseOffset +
            _accumulatedBoost +
            _lastAppliedBoost +
            _accumulatedLaunchPhase) %
        1.0;
  }

  CustomPainter? _buildPainterFor(
    DynamicBackgroundStyle style,
    AppColors colors,
  ) {
    return switch (style) {
      DynamicBackgroundStyle.none => null,
      DynamicBackgroundStyle.driftingGrid => _DriftingGridPainter(
        phase: _phase,
        dark: colors.isDark,
        backgroundColor: colors.pageBackground,
        lineColor: colors.gridLine,
        accentColor: colors.interactive,
      ),
      DynamicBackgroundStyle.hexLattice => _HexLatticePainter(
        phase: _phase,
        dark: colors.isDark,
        backgroundColor: colors.pageBackground,
        lineColor: colors.gridLine,
        accentColor: colors.interactive,
      ),
      DynamicBackgroundStyle.contourField => _ContourFieldPainter(
        phase: _phase,
        dark: colors.isDark,
        backgroundColor: colors.pageBackground,
        lineColor: colors.gridLine,
        accentColor: colors.interactive,
      ),
      DynamicBackgroundStyle.starfieldDrift => _StarfieldDriftPainter(
        phase: _phase,
        dark: colors.isDark,
        backgroundColor: colors.pageBackground,
        lineColor: colors.gridLine,
        accentColor: colors.interactive,
      ),
    };
  }

  Widget _buildTextureLayer(AppColors colors) {
    final incomingPainter = _buildPainterFor(widget.style, colors);
    final outgoingStyle = _outgoingStyle;
    if (outgoingStyle == null || !_styleTransition.isAnimating) {
      if (incomingPainter == null) return const SizedBox.shrink();
      return Positioned.fill(
        child: IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(painter: incomingPainter, size: Size.infinite),
          ),
        ),
      );
    }

    final outgoingPainter = _buildPainterFor(outgoingStyle, colors);
    return Positioned.fill(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _styleTransition,
            builder: (context, _) {
              final t = Curves.easeInOutCubic.transform(_styleTransition.value);
              return Stack(
                fit: StackFit.expand,
                children: [
                  if (outgoingPainter != null)
                    Opacity(
                      opacity: (1.0 - t).clamp(0.0, 1.0),
                      child: CustomPaint(
                        painter: outgoingPainter,
                        size: Size.infinite,
                      ),
                    ),
                  if (incomingPainter != null)
                    Opacity(
                      opacity: t.clamp(0.0, 1.0),
                      child: CustomPaint(
                        painter: incomingPainter,
                        size: Size.infinite,
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final hasLayer = _hasVisualLayer || _isStyleTransitioning;
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(child: ColoredBox(color: colors.pageBackground)),
        if (hasLayer) _buildTextureLayer(colors),
        widget.child,
      ],
    );
  }
}

/// 共享的径向边缘消隐叠加层：零 saveLayer 直接用页面底色反相不透明度盖在纹理上，
/// 与原 saveLayer + BlendMode.dstIn 在纯底色上数学等价，避免窗口缩放与常驻帧循环反复分配全屏离屏缓冲
const List<int> _kEdgeOverlayAlphas = [
  0xFF - 0xF0, // 中心约 5.9% 底色覆盖 → 保留 94.1% 纹理
  0xFF - 0x98, // 中段约 40.4% 底色覆盖 → 保留 59.6% 纹理
  0xFF - 0x18, // 边缘约 90.6% 底色覆盖 → 保留 9.4% 纹理
];
const List<double> _kEdgeMaskStops = [0.0, 0.58, 1.0];

void _applyEdgeFadeOverlay(Canvas canvas, Rect rect, Color backgroundColor) {
  final overlayPaint = Paint()
    ..shader = RadialGradient(
      center: const Alignment(0.15, -0.05),
      radius: 0.92,
      colors: [
        backgroundColor.withAlpha(_kEdgeOverlayAlphas[0]),
        backgroundColor.withAlpha(_kEdgeOverlayAlphas[1]),
        backgroundColor.withAlpha(_kEdgeOverlayAlphas[2]),
      ],
      stops: _kEdgeMaskStops,
    ).createShader(rect);
  canvas.drawRect(rect, overlayPaint);
}

// ════════════════════════════════════════════
// 样式 1：漂移网格（Drifting Grid）
// ════════════════════════════════════════════

class _DriftingGridPainter extends CustomPainter {
  _DriftingGridPainter({
    required this.phase,
    required this.dark,
    required this.backgroundColor,
    required this.lineColor,
    required this.accentColor,
  }) : super(repaint: phase);

  final ValueNotifier<double> phase;
  final bool dark;
  final Color backgroundColor;
  final Color lineColor;
  final Color accentColor;

  static const double _cellSize = 40.0;
  static const int _horizontalCellsPerCycle = 3;
  static const int _verticalCellsPerCycle = 2;
  static const double _lineWidth = 1.0;
  static const double _dotRadius = 1.6;
  static const int _dotAlphaDark = 58;
  static const int _dotAlphaLight = 42;
  static const double _dotMinAlphaRatio = 0.35;
  static const double _dotWaveAlphaSpan = 0.65;
  static const double _dotWaveColumnPhase = 2 * math.pi / 9;
  static const double _dotWaveRowPhase = 2 * math.pi / 3;
  static const int _dotColumnStride = 7;
  static const int _dotRowStride = 6;
  static const int _dotSparsity = 11;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final progress = phase.value % 1.0;
    final dx = progress * _cellSize * _horizontalCellsPerCycle;
    final dy = progress * _cellSize * _verticalCellsPerCycle;
    final rect = Offset.zero & size;

    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = _lineWidth;

    for (
      double x = dx - _cellSize * (_horizontalCellsPerCycle + 1);
      x <= size.width + _cellSize;
      x += _cellSize
    ) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    for (
      double y = dy - _cellSize * (_verticalCellsPerCycle + 1);
      y <= size.height + _cellSize;
      y += _cellSize
    ) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }

    final dotPaint = Paint();
    final columns = (size.width / _cellSize).ceil() + 2;
    final rows = (size.height / _cellSize).ceil() + 2;
    final maxAlpha = dark ? _dotAlphaDark : _dotAlphaLight;
    for (var col = -(_horizontalCellsPerCycle + 1); col <= columns; col++) {
      for (var row = -(_verticalCellsPerCycle + 1); row <= rows; row++) {
        final hash =
            (col * _dotColumnStride + row * _dotRowStride) % _dotSparsity;
        if (hash != 0 && hash != 4) continue;
        final x = col * _cellSize + dx;
        final y = row * _cellSize + dy;
        final wave =
            0.5 +
            0.5 *
                math.sin(
                  (progress * 2 * math.pi) +
                      col * _dotWaveColumnPhase +
                      row * _dotWaveRowPhase,
                );
        final alpha =
            (maxAlpha * (_dotMinAlphaRatio + _dotWaveAlphaSpan * wave)).round();
        dotPaint.color = accentColor.withAlpha(alpha);
        canvas.drawCircle(Offset(x, y), _dotRadius, dotPaint);
      }
    }

    _applyEdgeFadeOverlay(canvas, rect, backgroundColor);
  }

  @override
  bool shouldRepaint(covariant _DriftingGridPainter oldDelegate) =>
      oldDelegate.dark != dark ||
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.phase != phase;
}

// ════════════════════════════════════════════
// 样式 2：蜂窝六边（Hex Lattice）
// ════════════════════════════════════════════

class _HexLatticePainter extends CustomPainter {
  _HexLatticePainter({
    required this.phase,
    required this.dark,
    required this.backgroundColor,
    required this.lineColor,
    required this.accentColor,
  }) : super(repaint: phase);

  final ValueNotifier<double> phase;
  final bool dark;
  final Color backgroundColor;
  final Color lineColor;
  final Color accentColor;

  static const double _radius = 30.0;
  static const double _colStep = _radius * 1.5; // 45px
  static final double _rowStep = _radius * math.sqrt(3); // ~51.96px

  /// 平顶六边形每隔 2 列奇偶对齐一次，因此单周期推进 2 列 + 2 行，相位 1→0 严丝合缝
  static const int _colsPerCycle = 2;
  static const int _rowsPerCycle = 2;

  /// 稀疏脉冲节点哈希：2×7 + 2×4 = 22 ≡ 0 (mod 11)，接缝处点阵不跳位
  static const int _colStride = 7;
  static const int _rowStride = 4;
  static const int _sparsity = 11;

  /// 相位波：2×(π/3) + 2×(2π/3) = 2π，接缝处亮度连续
  static const double _colWavePhase = math.pi / 3;
  static const double _rowWavePhase = 2 * math.pi / 3;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final progress = phase.value % 1.0;
    final dx = progress * _colStep * _colsPerCycle;
    final dy = progress * _rowStep * _rowsPerCycle;
    final rect = Offset.zero & size;

    final linePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final accentRingPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    final dotPaint = Paint()..style = PaintingStyle.fill;

    final maxCol = (size.width / _colStep).ceil() + 3;
    final maxRow = (size.height / _rowStep).ceil() + 3;
    final maxDotAlpha = dark ? 64 : 46;
    final maxRingAlpha = dark ? 44 : 32;

    final hexPath = Path();
    for (var col = -(_colsPerCycle + 2); col <= maxCol; col++) {
      final yOffset = col.isOdd ? _rowStep * 0.5 : 0.0;
      final cx = col * _colStep + dx;
      for (var row = -(_rowsPerCycle + 2); row <= maxRow; row++) {
        final cy = row * _rowStep + yOffset + dy;
        if (cx < -_radius * 2 ||
            cx > size.width + _radius * 2 ||
            cy < -_radius * 2 ||
            cy > size.height + _radius * 2) {
          continue;
        }
        _addHexagon(hexPath, cx, cy, _radius);

        final hash = (col * _colStride + row * _rowStride) % _sparsity;
        if (hash == 0 || hash == 5) {
          final wave =
              0.5 +
              0.5 *
                  math.sin(
                    progress * 2 * math.pi +
                        col * _colWavePhase +
                        row * _rowWavePhase,
                  );
          final intensity = 0.3 + 0.7 * wave;
          accentRingPaint.color = accentColor.withAlpha(
            (maxRingAlpha * intensity).round(),
          );
          final innerPath = Path();
          _addHexagon(innerPath, cx, cy, _radius * 0.52);
          canvas.drawPath(innerPath, accentRingPaint);

          dotPaint.color = accentColor.withAlpha(
            (maxDotAlpha * intensity).round(),
          );
          canvas.drawCircle(Offset(cx, cy), 1.8, dotPaint);
        }
      }
    }

    canvas.drawPath(hexPath, linePaint);
    _applyEdgeFadeOverlay(canvas, rect, backgroundColor);
  }

  void _addHexagon(Path path, double cx, double cy, double r) {
    for (var i = 0; i < 6; i++) {
      final angle = i * math.pi / 3;
      final px = cx + r * math.cos(angle);
      final py = cy + r * math.sin(angle);
      if (i == 0) {
        path.moveTo(px, py);
      } else {
        path.lineTo(px, py);
      }
    }
    path.close();
  }

  @override
  bool shouldRepaint(covariant _HexLatticePainter oldDelegate) =>
      oldDelegate.dark != dark ||
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.phase != phase;
}

// ════════════════════════════════════════════
// 样式 3：等高地形（Topo Contours）
// ════════════════════════════════════════════

class _ContourFieldPainter extends CustomPainter {
  _ContourFieldPainter({
    required this.phase,
    required this.dark,
    required this.backgroundColor,
    required this.lineColor,
    required this.accentColor,
  }) : super(repaint: phase);

  final ValueNotifier<double> phase;
  final bool dark;
  final Color backgroundColor;
  final Color lineColor;
  final Color accentColor;

  static const double _bandSpacing = 44.0;
  static const int _bandsPerCycle = 3;
  static const double _crossSpacing = 120.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final progress = phase.value % 1.0;
    final theta = progress * 2 * math.pi;
    final dy = progress * _bandSpacing * _bandsPerCycle;
    final rect = Offset.zero & size;

    final basePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final accentPaint = Paint()
      ..color = accentColor.withAlpha(dark ? 48 : 36)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final stepX = math.max(18.0, size.width / 42);
    final bandCount = (size.height / _bandSpacing).ceil() + _bandsPerCycle + 4;

    for (var band = -(_bandsPerCycle + 2); band <= bandCount; band++) {
      final baseY = band * _bandSpacing + dy;
      if (baseY < -80 || baseY > size.height + 80) continue;

      final isMajor = band % 3 == 0;
      final bandPhase = band * (2 * math.pi / 3);
      final path = Path();
      var started = false;
      for (double x = -stepX; x <= size.width + stepX; x += stepX) {
        final nx = x / 220.0;
        final wave1 = math.sin(nx * math.pi + theta + bandPhase) * 14.0;
        final wave2 = math.cos(nx * 2.0 * math.pi - theta + bandPhase * 0.5) * 6.5;
        final y = baseY + wave1 + wave2;
        if (!started) {
          path.moveTo(x, y);
          started = true;
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, isMajor ? accentPaint : basePaint);
    }

    // 稀疏战术十字刻度，随垂直周期缓慢同步漂移
    final crossPaint = Paint()
      ..color = accentColor.withAlpha(dark ? 44 : 34)
      ..strokeWidth = 1.0;
    final dxCross = progress * _crossSpacing;
    final dyCross = progress * _crossSpacing;
    for (
      double x = dxCross - _crossSpacing;
      x <= size.width + _crossSpacing;
      x += _crossSpacing
    ) {
      for (
        double y = dyCross - _crossSpacing;
        y <= size.height + _crossSpacing;
        y += _crossSpacing
      ) {
        canvas.drawLine(Offset(x - 3.5, y), Offset(x + 3.5, y), crossPaint);
        canvas.drawLine(Offset(x, y - 3.5), Offset(x, y + 3.5), crossPaint);
      }
    }

    _applyEdgeFadeOverlay(canvas, rect, backgroundColor);
  }

  @override
  bool shouldRepaint(covariant _ContourFieldPainter oldDelegate) =>
      oldDelegate.dark != dark ||
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.phase != phase;
}

// ════════════════════════════════════════════
// 样式 4：轨道星尘（Orbit Dust）
// ════════════════════════════════════════════

class _StarfieldDriftPainter extends CustomPainter {
  _StarfieldDriftPainter({
    required this.phase,
    required this.dark,
    required this.backgroundColor,
    required this.lineColor,
    required this.accentColor,
  }) : super(repaint: phase);

  final ValueNotifier<double> phase;
  final bool dark;
  final Color backgroundColor;
  final Color lineColor;
  final Color accentColor;

  /// 平铺单元尺寸：所有粒子都在单个周期平铺块内无缝绕回，窗口任意大小都密度均匀
  static const double _tileWidth = 260.0;
  static const double _tileHeight = 200.0;

  /// 确定性稀疏粒子表：(u, v, radius, layerSpeed, phaseOffset, hasStreak)
  /// layerSpeed 取整数 1 或 2，保证 phase 1→0 严丝合缝
  static const List<(double, double, double, int, double, bool)> _particles = [
    (0.08, 0.14, 1.2, 1, 0.2, false),
    (0.24, 0.68, 1.5, 1, 1.4, false),
    (0.41, 0.29, 1.8, 2, 2.6, true),
    (0.57, 0.82, 1.3, 1, 3.8, false),
    (0.73, 0.44, 2.0, 2, 0.9, true),
    (0.89, 0.18, 1.4, 1, 4.7, false),
    (0.15, 0.88, 1.7, 2, 5.1, false),
    (0.64, 0.11, 1.2, 1, 2.1, false),
    (0.82, 0.74, 1.6, 2, 3.3, true),
    (0.35, 0.52, 1.3, 1, 1.9, false),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final progress = phase.value % 1.0;
    final theta = progress * 2 * math.pi;
    final rect = Offset.zero & size;

    final dotPaint = Paint()..style = PaintingStyle.fill;
    final streakPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.0;

    final cols = (size.width / _tileWidth).ceil() + 1;
    final rows = (size.height / _tileHeight).ceil() + 1;
    final nearMaxAlpha = dark ? 86 : 62;
    final farMaxAlpha = dark ? 52 : 40;

    for (var tx = 0; tx < cols; tx++) {
      final originX = tx * _tileWidth;
      for (var ty = 0; ty < rows; ty++) {
        final originY = ty * _tileHeight;
        for (final (u, v, r, speed, offset, hasStreak) in _particles) {
          final px = originX + ((u + progress * speed) % 1.0) * _tileWidth;
          final wrappedY =
              originY + ((v + progress * speed) % 1.0) * _tileHeight;
          if (px > size.width + 24 || wrappedY > size.height + 24) continue;

          final twinkle = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(theta + offset));
          final isNear = speed > 1;
          final alpha = ((isNear ? nearMaxAlpha : farMaxAlpha) * twinkle).round();
          dotPaint.color = (isNear ? accentColor : lineColor).withAlpha(alpha);
          canvas.drawCircle(Offset(px, wrappedY), r, dotPaint);

          if (hasStreak) {
            streakPaint.color = accentColor.withAlpha((alpha * 0.45).round());
            canvas.drawLine(
              Offset(px - 14.0, wrappedY - 10.8),
              Offset(px - 2.0, wrappedY - 1.5),
              streakPaint,
            );
          }
        }
      }
    }

    _applyEdgeFadeOverlay(canvas, rect, backgroundColor);
  }

  @override
  bool shouldRepaint(covariant _StarfieldDriftPainter oldDelegate) =>
      oldDelegate.dark != dark ||
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.phase != phase;
}
