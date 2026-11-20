import 'dart:async';
import 'dart:math' as math;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 全局常驻的「若隐若现」漂移网格背景层
///
/// 挂在 [AppShell] 的流光背景之上、路由栈之下，切页时网格保持连续不动；
/// 沿对角线缓慢平推并在稀疏交叉点附加微光，重绘按窗口面积低频节流，缩放窗口期间暂停重绘
class HomeDriftingGrid extends StatefulWidget {
  const HomeDriftingGrid({
    super.key,
    this.animate = true,
    this.cycleDuration = const Duration(seconds: 78),
    this.staticPhase = 0.25,
  });

  static const String settingKey = 'home_grid_enabled';

  /// 全局开关状态：AppShell 监听它决定是否挂载漂移网格，主页「背景」菜单负责切换
  static final ValueNotifier<bool> enabledNotifier = ValueNotifier<bool>(true);

  /// 转场脉冲触发器：每次页面切换累加计数，驱动网格短暂加速推进一次
  static final ValueNotifier<int> _boostTrigger = ValueNotifier<int>(0);

  /// 通知漂移网格随路由切换短暂加速一次（网格关闭时不产生开销）
  static void triggerRouteBoost() {
    if (!enabledNotifier.value) return;
    _boostTrigger.value++;
  }

  static void syncFromConfig() {
    enabledNotifier.value =
        config.setting.getCustomSetting(settingKey, true) == true;
  }

  static void setEnabled(bool value) {
    if (enabledNotifier.value == value) return;
    enabledNotifier.value = value;
    config.setting.customSetting[settingKey] = value;
    config.save();
  }

  /// 是否播放缓慢漂移；关闭或单帧渲染时定格在 [staticPhase]
  final bool animate;

  /// 网格走完一个完整循环的周期：水平推进 3 格、垂直推进 2 格
  ///
  /// 周期按 3 倍放大，水平速度与原观感一致（40px / 26s），垂直仅快约 2.6%
  final Duration cycleDuration;

  /// 静态定格时的相位（0~1）
  final double staticPhase;

  @override
  State<HomeDriftingGrid> createState() => _HomeDriftingGridState();
}

class _HomeDriftingGridState extends State<HomeDriftingGrid>
    with WidgetsBindingObserver {
  late final ValueNotifier<double> _phase = ValueNotifier<double>(
    widget.staticPhase,
  );
  final Stopwatch _clock = Stopwatch();

  Timer? _ticker;
  Timer? _resizeResumeTimer;
  Duration _interval = const Duration(milliseconds: 33);
  bool _isResizing = false;

  /// 路由切换瞬时加速脉冲：额外推进的网格相位 + 平滑衰减进度（走同一套节流重绘周期）
  final Stopwatch _boostClock = Stopwatch();
  double _accumulatedBoost = 0.0;
  double _lastAppliedBoost = 0.0;

  static const _resizeResumeDelay = Duration(milliseconds: 500);
  static const _boostDurationMs = 460;

  /// 与 [_DriftingGridPainter] 共用的网格几何，只为反算脉冲位移而就近重新声明；
  /// 改 painter 的格距或单周期格数时这两处必须同步（painter 仍保持自己的私有常量）
  static const double _cellSize = 40.0;
  static const int _horizontalCellsPerCycle = 3;

  /// 一次切页脉冲推进的水平像素位移，沿用原「0.65 格 × 40px」的观感
  static const double _boostTravelPx = 26.0;

  /// 由像素位移反算相位增量：一个完整周期水平推进
  /// [_cellSize] × [_horizontalCellsPerCycle] 像素，脉冲只吃掉其中 26px
  static const double _boostPhaseDelta =
      _boostTravelPx / (_cellSize * _horizontalCellsPerCycle);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HomeDriftingGrid._boostTrigger.addListener(_onBoostTriggered);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTickerState();
  }

  @override
  void didChangeMetrics() {
    // 窗口拖拽缩放时暂停重绘，避免每帧整页重画
    _isResizing = true;
    _stopTicking();
    _resizeResumeTimer?.cancel();
    if (!widget.animate) return;
    _resizeResumeTimer = Timer(_resizeResumeDelay, () {
      _isResizing = false;
      if (!mounted || !widget.animate) return;
      _syncTickerState();
    });
  }

  @override
  void didUpdateWidget(covariant HomeDriftingGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.animate) {
      _resizeResumeTimer?.cancel();
      _isResizing = false;
      _stopTicking();
      _phase.value = widget.staticPhase;
      return;
    }
    if (!oldWidget.animate || oldWidget.cycleDuration != widget.cycleDuration) {
      _syncTickerState();
    }
  }

  void _onBoostTriggered() {
    if (!mounted ||
        _isResizing ||
        !widget.animate ||
        !TickerMode.valuesOf(context).enabled) {
      return;
    }
    _accumulatedBoost = (_accumulatedBoost + _lastAppliedBoost) % 1.0;
    _lastAppliedBoost = 0.0;
    _boostClock
      ..reset()
      ..start();
    _advance();
  }

  void _syncTickerState() {
    final enabled = widget.animate && TickerMode.valuesOf(context).enabled;
    if (!enabled) {
      _stopTicking();
      return;
    }
    final next = _repaintIntervalFor(
      MediaQuery.sizeOf(context),
      widget.cycleDuration,
    );
    if (next != _interval || _ticker == null) {
      _interval = next;
      _startTicking();
    }
  }

  /// 按窗口面积节流重绘间隔，大窗自动降频以控制后台重绘开销
  Duration _repaintIntervalFor(Size size, Duration duration) {
    final intervalMs = switch (size.width * size.height) {
      < 500000 => 33,
      < 1200000 => 50,
      < 2200000 => 83,
      _ => 125,
    };
    final longest = math.max(1, duration.inMilliseconds);
    return Duration(milliseconds: math.min(intervalMs, longest));
  }

  @override
  void dispose() {
    _resizeResumeTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    HomeDriftingGrid._boostTrigger.removeListener(_onBoostTriggered);
    _stopTicking();
    _phase.dispose();
    super.dispose();
  }

  void _startTicking() {
    _ticker?.cancel();
    _clock.start();
    _ticker = Timer.periodic(_interval, (_) => _advance());
  }

  void _stopTicking() {
    _ticker?.cancel();
    _ticker = null;
    _clock.stop();
    if (_boostClock.isRunning) {
      _accumulatedBoost = (_accumulatedBoost + _lastAppliedBoost) % 1.0;
      _lastAppliedBoost = 0.0;
      _boostClock
        ..stop()
        ..reset();
    }
  }

  void _advance() {
    if (!mounted) return;
    if (_boostClock.isRunning) {
      final t = (_boostClock.elapsedMilliseconds / _boostDurationMs).clamp(
        0.0,
        1.0,
      );
      final eased = Curves.easeOutCubic.transform(t);
      _lastAppliedBoost = eased * _boostPhaseDelta;
      if (t >= 1.0) {
        _accumulatedBoost = (_accumulatedBoost + _lastAppliedBoost) % 1.0;
        _lastAppliedBoost = 0.0;
        _boostClock
          ..stop()
          ..reset();
      }
    }
    _updatePhase();
  }

  void _updatePhase() {
    final cycle = widget.cycleDuration.inMicroseconds;
    if (cycle <= 0) return;
    final baseOffset = (_clock.elapsedMicroseconds % cycle) / cycle;
    _phase.value =
        (widget.staticPhase +
            baseOffset +
            _accumulatedBoost +
            _lastAppliedBoost) %
        1.0;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _DriftingGridPainter(
            phase: _phase,
            dark: colors.isDark,
            lineColor: colors.gridLine,
            accentColor: colors.interactive,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _DriftingGridPainter extends CustomPainter {
  _DriftingGridPainter({
    required this.phase,
    required this.dark,
    required this.lineColor,
    required this.accentColor,
  }) : super(repaint: phase);

  final ValueNotifier<double> phase;
  final bool dark;
  final Color lineColor;
  final Color accentColor;

  static const double _cellSize = 40.0;

  /// 一个循环内水平 / 垂直推进的格数；两者都取整格，相位 1→0 时位移正好绕回整格，
  /// 网格线不会在接缝处跳位
  static const int _horizontalCellsPerCycle = 3;
  static const int _verticalCellsPerCycle = 2;

  static const double _lineWidth = 1.0;
  static const double _dotRadius = 1.6;
  static const int _dotAlphaDark = 58;
  static const int _dotAlphaLight = 42;

  /// 微光最暗时占峰值 alpha 的比例；与 [_dotWaveAlphaSpan] 相加为 1
  static const double _dotMinAlphaRatio = 0.35;
  static const double _dotWaveAlphaSpan = 0.65;

  /// 相邻交叉点的呼吸相位差，让微光彼此错开、不同时闪
  ///
  /// 位移周期是 (3, 2) 格，接缝处 (col, row) 与 (col+3, row+2) 落在同一个屏幕位置，
  /// 所以相位必须满足 3·列相位 + 2·行相位 ≡ 0 (mod 2π)，否则接缝处微光亮度会整批跳变；
  /// 列相位取 2π/9 ≈ 40°，与原版 0.7 rad 同一量级（相邻微光缓变明暗的手感来源），
  /// 行相位 2π/3 由该约束反解，3×(2π/9) + 2×(2π/3) = 2π
  static const double _dotWaveColumnPhase = 2 * math.pi / 9;
  static const double _dotWaveRowPhase = 2 * math.pi / 3;

  /// 微光选点哈希：取模后只留两个余数，约每 11 个交叉点亮 2 个
  ///
  /// 同样要沿位移周期不变，需 3·列系数 + 2·行系数 ≡ 0 (mod [_dotSparsity])，
  /// 否则接缝处点阵会整批换位；(7, 6) 满足 3×7 + 2×6 = 33 ≡ 0，
  /// 且最近邻间距中位 40px 与原版 (37, 17) 点阵一致
  static const int _dotColumnStride = 7;
  static const int _dotRowStride = 6;
  static const int _dotSparsity = 11;

  /// 径向遮罩：中心接近不透明，边缘几乎透明，让网格自然消隐
  static const List<Color> _maskColors = [
    Color(0xF0FFFFFF),
    Color(0x98FFFFFF),
    Color(0x18FFFFFF),
  ];
  static const List<double> _maskStops = [0.0, 0.58, 1.0];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final progress = phase.value % 1.0;
    final dx = progress * _cellSize * _horizontalCellsPerCycle;
    final dy = progress * _cellSize * _verticalCellsPerCycle;
    final rect = Offset.zero & size;

    // 经由离屏层叠径向 dstIn 遮罩，使边缘自然消隐而非生硬裁切
    canvas.saveLayer(rect, Paint());

    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = _lineWidth;

    // 起点按本周期最大推进格数预留，保证推进到周期末尾时左侧仍有线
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

    // 在稀疏交叉点绘制缓慢呼吸的微光点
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

    final maskPaint = Paint()
      ..blendMode = BlendMode.dstIn
      ..shader = const RadialGradient(
        center: Alignment(0.15, -0.05),
        radius: 0.92,
        colors: _maskColors,
        stops: _maskStops,
      ).createShader(rect);
    canvas.drawRect(rect, maskPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DriftingGridPainter oldDelegate) =>
      oldDelegate.dark != dark ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.phase != phase;
}
