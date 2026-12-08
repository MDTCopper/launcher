import 'dart:math' as math;

import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 圆点矩阵闪烁：几颗光点在限定范围内按节奏亮灭（呼吸 / 依次亮 + 留白）
///
/// 设计来源：设计层 `template_loading.dart` 的 `randomBlink`（2026-11-08 定稿）
/// - 一张统一网格，网格不动，只让点的亮度变
/// - 节奏：一波 **3~5 颗**光点相隔 [stagger] 依次亮起，每颗亮 [light]，然后留白 [pause]
/// - 每次换一组光点（固定种子 → 固定序列，整圈 [duration] 循环，18s）
/// - 光斑是高斯分布（σ≈1.25 格），跟「轨道光点」观感一致
class DotMatrixLoading extends StatefulWidget {
  const DotMatrixLoading({
    super.key,
    this.size = 40,
    this.seed,
    this.sparkles = 7,
    this.spread = 0.58,
    this.duration = const Duration(milliseconds: 18000),
    this.accentColor,
    this.trackColor,
    this.steadyAll = false,
  });

  /// 边长；网格密度会随尺寸自动取（5 / 10 / 16 / 20 格）
  final double size;

  /// 随机种子：传入时保持确定性分布；留空时每次实例化及切入 `steadyAll` 随机采样
  final int? seed;

  /// 候选光点数量
  final int sparkles;

  /// 光点分布半径（0~1）
  final double spread;

  /// 整圈时长
  final Duration duration;

  /// 光点 / 常亮高亮颜色（默认回退 `AppColors.of(context).interactive`）
  final Color? accentColor;

  /// 底点轨道颜色（默认透明，不绘制背景矩阵底点；显式传入非透明色时才绘制）
  final Color? trackColor;

  /// 是否将随机挑出的几颗光点静止常亮（用于错误态红灯矩阵，开启时暂停动画）
  final bool steadyAll;

  static int _dotsForSize(double size) => size >= 100
      ? 20
      : size >= 32
      ? 16
      : size >= 28
      ? 10
      : 5;

  /// 仅供测试读取 `steadyAll: true` 实际点亮的随机格点坐标
  @visibleForTesting
  static List<({int col, int row})> debugSteadyDotsFor({
    required double size,
    int seed = 11,
    int sparkles = 7,
    double spread = 0.58,
  }) => _DotMatrixLoadingPainter._buildSchedule(
    dots: _dotsForSize(size),
    count: sparkles,
    spread: spread,
    seed: seed,
    loopMs: 1000,
    steadyAll: true,
  ).pool;

  @override
  State<DotMatrixLoading> createState() => _DotMatrixLoadingState();
}

class _DotMatrixLoadingState extends State<DotMatrixLoading>
    with SingleTickerProviderStateMixin {
  static final math.Random _instanceRandom = math.Random();
  late final AnimationController _controller;
  late int _effectiveSeed;

  @override
  void initState() {
    super.initState();
    _effectiveSeed = widget.seed ?? _instanceRandom.nextInt(1 << 30);
    _controller = AnimationController(vsync: this, duration: widget.duration);
    if (!widget.steadyAll) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant DotMatrixLoading oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.seed != null) {
      _effectiveSeed = widget.seed!;
    } else if (oldWidget.seed != null ||
        (widget.steadyAll && !oldWidget.steadyAll)) {
      _effectiveSeed = _instanceRandom.nextInt(1 << 30);
    }
    if (widget.duration != oldWidget.duration) {
      _controller.duration = widget.duration;
    }
    if (widget.steadyAll) {
      if (_controller.isAnimating) _controller.stop();
    } else if (widget.steadyAll != oldWidget.steadyAll ||
        (widget.duration != oldWidget.duration && !_controller.isAnimating)) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    // 18~24px 按钮尺寸用 5×5 稀疏利落矩阵，避免 10×10 缩成一团；大尺寸保持原比例
    final dots = DotMatrixLoading._dotsForSize(widget.size);
    final resolvedAccent = widget.accentColor ?? colors.interactive;
    final rawTrack = widget.trackColor;
    final resolvedTrack = rawTrack == null
        ? Colors.transparent
        : (rawTrack.a < 1.0 ? rawTrack : rawTrack.withAlpha(24));

    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _DotMatrixLoadingPainter(
            phase: _controller.value,
            dots: dots,
            seed: _effectiveSeed,
            sparkles: widget.sparkles,
            spread: widget.spread,
            loopMs: widget.duration.inMilliseconds.toDouble(),
            accent: resolvedAccent,
            track: resolvedTrack,
            steadyAll: widget.steadyAll,
          ),
        ),
      ),
    );
  }
}

/// 一颗按节奏亮起的光点
class _Light {
  const _Light(this.col, this.row, this.startMs, this.durMs);

  final int col;
  final int row;
  final double startMs;
  final double durMs;
}

/// 整条节奏表（含候选随机点池，供 steadyAll 常亮复用）
class _Schedule {
  const _Schedule(this.pool, this.lights, this.loopMs);

  final List<({int col, int row})> pool;
  final List<_Light> lights;
  final double loopMs;
}

class _DotMatrixLoadingPainter extends CustomPainter {
  _DotMatrixLoadingPainter({
    required this.phase,
    required this.dots,
    required this.seed,
    required this.sparkles,
    required this.spread,
    required this.loopMs,
    required this.accent,
    required this.track,
    required this.steadyAll,
  }) : _schedule = _buildSchedule(
         dots: dots,
         count: sparkles,
         spread: spread,
         seed: seed,
         loopMs: loopMs,
         steadyAll: steadyAll,
       );

  final double phase;
  final int dots;
  final int seed;
  final int sparkles;
  final double spread;
  final double loopMs;
  final Color accent;
  final Color track;
  final bool steadyAll;

  final _Schedule _schedule;

  static _Schedule _buildSchedule({
    required int dots,
    required int count,
    required double spread,
    required int seed,
    required double loopMs,
    bool steadyAll = false,
  }) {
    final random = math.Random(seed);
    final isCompactGrid = dots <= 6;
    if (steadyAll) {
      // 常亮态从与绘制一致的圆形边界内随机挑 3~4 颗离散散点（覆盖外圈圆内格点，避免固定内圈）
      final candidates = <({int col, int row})>[];
      for (var row = 0; row < dots; row++) {
        for (var col = 0; col < dots; col++) {
          final gx = (col + 0.5) / dots * 2 - 1;
          final gy = (row + 0.5) / dots * 2 - 1;
          if (gx * gx + gy * gy <= 0.98 * 0.98) {
            candidates.add((col: col, row: row));
          }
        }
      }
      candidates.shuffle(random);
      final targetCount = isCompactGrid
          ? math.min(count, 3 + random.nextInt(2))
          : math.min(count, math.max(4, count ~/ 2));
      final minSteadyDistSq = isCompactGrid ? 1.1 : 4.0;
      final picked = <({int col, int row})>[];
      for (final cell in candidates) {
        if (picked.length >= targetCount) break;
        final tooClose = picked.any((other) {
          final ddx = (other.col - cell.col).toDouble();
          final ddy = (other.row - cell.row).toDouble();
          return ddx * ddx + ddy * ddy < minSteadyDistSq;
        });
        if (!tooClose) picked.add(cell);
      }
      for (final cell in candidates) {
        if (picked.length >= targetCount) break;
        if (!picked.contains(cell)) picked.add(cell);
      }
      return _Schedule(picked, const [], loopMs);
    }

    final effectiveSpread = isCompactGrid ? math.max(spread, 0.78) : spread;
    final minDistSq = isCompactGrid ? 1.5 : 4.0;
    // 候选格子：限定范围 + 相互保持最小间隔
    final pool = <({int col, int row})>[];
    var guard = 0;
    while (pool.length < count && guard < count * 60) {
      guard++;
      final col = random.nextInt(dots);
      final row = random.nextInt(dots);
      final gx = (col + 0.5) / dots * 2 - 1;
      final gy = (row + 0.5) / dots * 2 - 1;
      if (math.sqrt(gx * gx + gy * gy) > effectiveSpread) continue;
      var tooClose = false;
      for (final other in pool) {
        final ddx = (other.col - col).toDouble();
        final ddy = (other.row - row).toDouble();
        if (ddx * ddx + ddy * ddy < minDistSq) {
          tooClose = true;
          break;
        }
      }
      if (tooClose) continue;
      pool.add((col: col, row: row));
    }
    if (pool.isEmpty) return const _Schedule([], [], 0);

    const minPerWave = 3;
    const maxPerWave = 5;
    const staggerMs = 220.0;
    const lightMs = 760.0;
    const pauseMs = 350.0;

    final lights = <_Light>[];
    Set<int> lastPick = {};
    var timeMs = 0.0;
    while (true) {
      final want = math.min(
        minPerWave + random.nextInt(maxPerWave - minPerWave + 1),
        pool.length,
      );
      final waveEnd = timeMs + (want - 1) * staggerMs + lightMs;
      if (waveEnd > loopMs) break;

      Set<int> pick;
      do {
        pick = <int>{};
        var tries = 0;
        while (pick.length < want && tries < 400) {
          tries++;
          pick.add(random.nextInt(pool.length));
        }
      } while (pool.length > want &&
          pick.length == lastPick.length &&
          pick.difference(lastPick).isEmpty);
      lastPick = pick;

      final ordered = pick.toList()..sort();
      for (var i = 0; i < ordered.length; i++) {
        final cell = pool[ordered[i]];
        lights.add(_Light(cell.col, cell.row, timeMs + i * staggerMs, lightMs));
      }
      timeMs = waveEnd + pauseMs;
      if (timeMs >= loopMs) break;
    }
    return _Schedule(pool, lights, loopMs);
  }

  void _stampGlow(
    Map<int, double> table,
    int col,
    int row,
    double pulse,
    double sigma,
    int reach,
  ) {
    for (var dy = -reach; dy <= reach; dy++) {
      for (var dx = -reach; dx <= reach; dx++) {
        final c = col + dx;
        final r = row + dy;
        if (c < 0 || r < 0 || c >= dots || r >= dots) continue;
        final d2 = (dx * dx + dy * dy) / (sigma * sigma);
        final falloff = math.exp(-d2 / 2);
        if (falloff <= 0.02) continue;
        final key = r * dots + c;
        table[key] = math.max(table[key] ?? 0, pulse * falloff);
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 1;
    final spacing = radius * 2 / dots;
    final baseDot = dots <= 6 ? spacing * 0.34 : spacing * 0.30;

    // 底层：仅当显式传入非透明 trackColor 时绘制统一网格淡点
    if (track.a > 0) {
      final trackPaint = Paint()..color = track;
      final trackRadius = dots <= 6 ? baseDot * 0.50 : baseDot * 0.40;
      for (var row = 0; row < dots; row++) {
        for (var col = 0; col < dots; col++) {
          final dx = -radius + spacing * (col + 0.5);
          final dy = -radius + spacing * (row + 0.5);
          if (dx * dx + dy * dy > radius * radius) continue;
          canvas.drawCircle(
            Offset(center.dx + dx, center.dy + dy),
            trackRadius,
            trackPaint,
          );
        }
      }
    }

    final sigma = dots <= 6 ? 0.95 : 1.25;
    final reach = (sigma * 2.6).ceil();
    final table = <int, double>{};

    if (steadyAll) {
      // 双层柔泛光（外层大范围散开 + 内层承托辉光）+ 柔和 1 格余晖，压柔中心避免突兀
      final steadySigma = dots <= 6 ? 0.72 : 0.78;
      final outerGlowPaint = Paint()
        ..color = accent.withAlpha(115)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, baseDot * 2.0);
      final innerGlowPaint = Paint()
        ..color = accent.withAlpha(175)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, baseDot * 0.95);
      for (final cell in _schedule.pool) {
        _stampGlow(table, cell.col, cell.row, 0.78, steadySigma, 1);
        final dx = -radius + spacing * (cell.col + 0.5);
        final dy = -radius + spacing * (cell.row + 0.5);
        if (dx * dx + dy * dy > radius * radius) continue;
        final pos = Offset(center.dx + dx, center.dy + dy);
        canvas.drawCircle(pos, baseDot * 4.0, outerGlowPaint);
        canvas.drawCircle(pos, baseDot * 2.3, innerGlowPaint);
      }
    } else {
      if (_schedule.loopMs <= 0) return;
      final nowMs = phase * _schedule.loopMs;
      for (final light in _schedule.lights) {
        final local = (nowMs - light.startMs) / light.durMs;
        if (local <= 0 || local >= 1) continue;
        final pulse = math.pow(math.sin(math.pi * local), 1.1).toDouble();
        if (pulse <= 0.02) continue;
        _stampGlow(table, light.col, light.row, pulse, sigma, reach);
      }
    }

    final steadyDotBlur = steadyAll
        ? MaskFilter.blur(BlurStyle.normal, baseDot * 0.28)
        : null;
    for (var row = 0; row < dots; row++) {
      for (var col = 0; col < dots; col++) {
        final v = table[row * dots + col] ?? 0;
        if (v <= 0.05) continue;
        final dx = -radius + spacing * (col + 0.5);
        final dy = -radius + spacing * (row + 0.5);
        if (dx * dx + dy * dy > radius * radius) continue;
        final dotRadius = steadyAll
            ? baseDot * (0.45 + 0.65 * v)
            : baseDot * (0.55 + 0.85 * v);
        final dotPaint = Paint()
          ..color = accent.withAlpha((v * (steadyAll ? 235 : 250)).round());
        if (steadyDotBlur != null) {
          dotPaint.maskFilter = steadyDotBlur;
        }
        canvas.drawCircle(
          Offset(center.dx + dx, center.dy + dy),
          dotRadius,
          dotPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotMatrixLoadingPainter old) =>
      old.phase != phase ||
      old.accent != accent ||
      old.track != track ||
      old.steadyAll != steadyAll ||
      old.dots != dots ||
      old.seed != seed ||
      old.sparkles != sparkles ||
      old.spread != spread ||
      old.loopMs != loopMs;
}
