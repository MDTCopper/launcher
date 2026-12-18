import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 单层舞台当前所处的生命周期相位（方便自定义 [StageTransitionBuilder] 直接感知四态）
enum StageLayerPhase { idle, entering, popping, exiting, revealing }

/// 单层舞台的原始线性槽位信号与方向指挥（不做曲线烘焙，保留给各动效属性自由选曲线与叠加代数）
@immutable
class StageLayerSignal {
  const StageLayerSignal({
    required this.enter,
    required this.exit,
    this.direction = StageDirection.none,
    this.slideDirection = Offset.zero,
    this.exitDirection = Offset.zero,
  });

  /// 本层槽位线性入场 / 弹出进度（0 → 1，常态为 1）
  final Animation<double> enter;

  /// 本层槽位线性退场 / 被覆盖进度（0 → 1，常态为 0）
  final Animation<double> exit;

  /// 本层舞台下达的空间大方向指挥（由各 Item 预设自行解读位移幅度与形态）
  final StageDirection direction;

  /// 兼容旧比例偏移调用方的入场方向
  final Offset slideDirection;

  /// 兼容旧比例偏移调用方的退场方向
  final Offset exitDirection;

  /// 当前是否正处于「自身弹出（1 → 0）」态
  bool get isPopping => enter.status == AnimationStatus.reverse;

  /// 当前是否正处于「上层路由弹出、本层回露（1 → 0）」态
  bool get isRevealing => exit.status == AnimationStatus.reverse;

  /// 当前层的精确语义相位（静止 / 压入 / 弹出 / 被覆盖或分项退场 / 回露）
  StageLayerPhase get phase {
    if (isPopping) return StageLayerPhase.popping;
    if (isRevealing) return StageLayerPhase.revealing;
    if (exit.value > 0.0) return StageLayerPhase.exiting;
    if (enter.value < 1.0) return StageLayerPhase.entering;
    return StageLayerPhase.idle;
  }
}

/// 逻辑像素平移动画组件：与 [SlideTransition] 同级，但按固定像素平移，不受控件宽窄影响
class StageTranslateTransition extends AnimatedWidget {
  const StageTranslateTransition({
    super.key,
    required Animation<Offset> offset,
    this.child,
  }) : super(listenable: offset);

  Animation<Offset> get offset => listenable as Animation<Offset>;

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Transform.translate(offset: offset.value, child: child);
  }
}

/// 单路汇聚监听器：把多条上层舞台信号源只订阅一次，供同一 [StageItem] 内的
/// opacity / scale / slide 等多个合成动画共享，避免每个属性各挂一遍源监听
class _StageSignalMux extends ChangeNotifier {
  _StageSignalMux(this._sources);

  final List<Listenable> _sources;
  bool _listening = false;

  void _attach() {
    if (_listening || _sources.isEmpty) return;
    _listening = true;
    for (final source in _sources) {
      source.addListener(notifyListeners);
    }
  }

  void _detach() {
    if (!_listening) return;
    _listening = false;
    for (final source in _sources) {
      source.removeListener(notifyListeners);
    }
  }

  @override
  void addListener(VoidCallback listener) {
    final wasEmpty = !hasListeners;
    super.addListener(listener);
    if (wasEmpty && hasListeners) _attach();
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners) _detach();
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }
}

/// 交给 [StageTransitionBuilder] 的动效信号与合成器
///
/// 底层只持未烤曲线的 [layers] 原始线性信号，通过「单位元原则」提供多种属性合成方式，
/// 并自动按正反向状态区分路由四态（压入 / 自身弹出 / 被覆盖 / 返回回露）：
/// - [opacity]：按 `min` 合并（常态=1，防二次压暗、任意退场无缝接管）
/// - [scale]：按相乘合并（常态=1，支持 `easeOutBack` 超调回弹且弹出 / 覆盖自动走无回弹曲线）
/// - [slide] / [pixelSlide]：跟随各层方向时矢量相加，显式传偏移时按 `min` 单次计算不过冲
/// - [combine]：自定义任意标量 / 矢量（如模糊取 `max`、旋转取相加）
///
/// 同一 [StageMotion] 内的所有属性共享单一 [_StageSignalMux] 订阅，静止层直接短路跳过曲线计算
class StageMotion {
  StageMotion({
    required this.layers,
    required List<Listenable> sources,
    required Animation<double> statusDriver,
  }) : _mux = _StageSignalMux(sources),
       _statusDriver = statusDriver;

  /// 从最近层到最外层的舞台原始线性信号链（独立模式下为单元素链）
  final List<StageLayerSignal> layers;

  final _StageSignalMux _mux;
  final Animation<double> _statusDriver;

  /// 释放单路汇聚监听（由 [StageItem] 在重绑或销毁时调用）
  void dispose() => _mux.dispose();

  static bool _isStationary(StageLayerSignal layer) =>
      layer.enter.value >= 1.0 && layer.exit.value <= 0.0;

  /// 透明度合成（`[0, 1]`，多层取 `min`）：四态均按时间正向 `0 → 1` 采样各自曲线，绝不因控制器倒播而反转曲线语义
  Animation<double> opacity({
    Curve enterCurve = StageCurves.enterOpacity,
    Curve exitCurve = StageCurves.exitMotion,
    Curve? revealCurve,
  }) {
    final effectiveReveal = revealCurve ?? enterCurve;
    return combine<double>(
      identity: 1.0,
      eval: (layer) {
        if (_isStationary(layer)) return 1.0;
        final enterValue = layer.isPopping
            ? (1.0 - exitCurve.transform(1.0 - layer.enter.value)).clamp(
                0.0,
                1.0,
              )
            : enterCurve.transform(layer.enter.value).clamp(0.0, 1.0);
        final exitValue = layer.isRevealing
            ? effectiveReveal.transform(1.0 - layer.exit.value).clamp(0.0, 1.0)
            : (1.0 - exitCurve.transform(layer.exit.value)).clamp(0.0, 1.0);
        return math.min(enterValue, exitValue);
      },
      fold: math.min,
    );
  }

  /// 缩放合成（多层相乘）：压入支持 `easeOutBack` 超调回弹，弹出 / 被覆盖自动走无回弹 [exitCurve]
  Animation<double> scale({
    double enterBegin = 0.94,
    double exitEnd = 0.96,
    Curve enterCurve = StageCurves.enterMotion,
    Curve exitCurve = StageCurves.exitMotion,
    Curve? revealCurve,
  }) {
    final effectiveReveal = revealCurve ?? enterCurve;
    return combine<double>(
      identity: 1.0,
      eval: (layer) {
        if (_isStationary(layer)) return 1.0;
        final enterScale = layer.isPopping
            ? lerpDouble(
                    1.0,
                    exitEnd,
                    exitCurve.transform(1.0 - layer.enter.value),
                  ) ??
                  1.0
            : lerpDouble(
                    enterBegin,
                    1.0,
                    enterCurve.transform(layer.enter.value),
                  ) ??
                  1.0;
        final exitScale = layer.isRevealing
            ? lerpDouble(
                    exitEnd,
                    1.0,
                    effectiveReveal.transform(1.0 - layer.exit.value),
                  ) ??
                  1.0
            : lerpDouble(1.0, exitEnd, exitCurve.transform(layer.exit.value)) ??
                  1.0;
        return enterScale * exitScale;
      },
      fold: (acc, next) => acc * next,
    );
  }

  /// 位移合成：
  /// - [enterOffset] 非空：显式指定位移，按 `1 - minEnter` 单次计算，多层并发绝不过冲
  /// - [enterOffset] 为空且 [followScopeDirection] 为 true：各层按自身语义方向矢量相加
  Animation<Offset> slide({
    Offset? enterOffset,
    Offset? exitOffset,
    bool followScopeDirection = true,
    double directionScale = 1.0,
    Curve enterCurve = StageCurves.enterMotion,
    Curve exitCurve = StageCurves.exitMotion,
    Curve? revealCurve,
  }) {
    final effectiveReveal = revealCurve ?? enterCurve;
    if (enterOffset != null) {
      final resolvedExit =
          exitOffset ?? Offset(enterOffset.dx, -enterOffset.dy * 0.7);
      return _StageCompositeAnimation<Offset>(
        signal: _mux,
        statusDriver: _statusDriver,
        evaluate: () {
          var minEnter = 1.0;
          var maxExit = 0.0;
          for (final layer in layers) {
            if (_isStationary(layer)) continue;
            final enterVal = layer.isPopping
                ? (1.0 - exitCurve.transform(1.0 - layer.enter.value))
                : enterCurve.transform(layer.enter.value);
            if (enterVal < minEnter) minEnter = enterVal;
            final exitVal = layer.isRevealing
                ? (1.0 - effectiveReveal.transform(1.0 - layer.exit.value))
                : exitCurve.transform(layer.exit.value);
            if (exitVal > maxExit) maxExit = exitVal;
          }
          if (minEnter >= 1.0 && maxExit <= 0.0) return Offset.zero;
          return enterOffset * (1.0 - minEnter) + resolvedExit * maxExit;
        },
      );
    }

    return combine<Offset>(
      identity: Offset.zero,
      eval: (layer) {
        if (_isStationary(layer)) return Offset.zero;
        var dx = 0.0;
        var dy = 0.0;
        if (followScopeDirection && layer.slideDirection != Offset.zero) {
          final remaining = layer.isPopping
              ? exitCurve.transform(1.0 - layer.enter.value)
              : 1.0 - enterCurve.transform(layer.enter.value);
          dx += layer.slideDirection.dx * directionScale * remaining;
          dy += layer.slideDirection.dy * directionScale * remaining;
        }
        final exitDir =
            exitOffset ??
            (followScopeDirection ? layer.exitDirection : Offset.zero);
        if (exitDir != Offset.zero) {
          final exitRatio = layer.isRevealing
              ? 1.0 - effectiveReveal.transform(1.0 - layer.exit.value)
              : exitCurve.transform(layer.exit.value);
          dx += exitDir.dx * directionScale * exitRatio;
          dy += exitDir.dy * directionScale * exitRatio;
        }
        return Offset(dx, dy);
      },
      fold: (acc, next) => acc + next,
    );
  }

  /// 默认纵向位移倍率（相对横向 128px 收敛至 ~54px，避免矮窗口垂直飞跃过强）
  static const double defaultVerticalDistanceScale = 0.42;

  /// 逻辑像素位移合成（配合 [StageTranslateTransition] 使用）：
  /// - 默认解读各层舞台下达的 [StageDirection] 指令，并乘以 Item 自身选择的基准距离 [distance]
  /// - 纵向分量按 [verticalDistanceScale] 收敛（默认 `0.42x`），纯水平仍保持 `1.0x`
  /// - 跨越宽页头、窄按钮、网格卡片与列表行时保持统一物理动量，不再因控件宽窄割裂
  /// - 也可通过 [enterPixels] / [exitPixels] 显式覆盖固定像素方向（忽略上层指挥）
  Animation<Offset> pixelSlide({
    double distance = 44.0,
    double verticalDistanceScale = defaultVerticalDistanceScale,
    Offset? enterPixels,
    Offset? exitPixels,
    bool followScopeDirection = true,
    Curve enterCurve = StageCurves.enterMotion,
    Curve exitCurve = StageCurves.exitMotion,
    Curve? revealCurve,
  }) {
    final effectiveReveal = revealCurve ?? enterCurve;
    if (enterPixels != null) {
      final resolvedExit =
          exitPixels ?? Offset(enterPixels.dx, -enterPixels.dy * 0.7);
      return _StageCompositeAnimation<Offset>(
        signal: _mux,
        statusDriver: _statusDriver,
        evaluate: () {
          var minEnter = 1.0;
          var maxExit = 0.0;
          for (final layer in layers) {
            if (_isStationary(layer)) continue;
            final enterVal = layer.isPopping
                ? (1.0 - exitCurve.transform(1.0 - layer.enter.value))
                : enterCurve.transform(layer.enter.value);
            if (enterVal < minEnter) minEnter = enterVal;
            final exitVal = layer.isRevealing
                ? (1.0 - effectiveReveal.transform(1.0 - layer.exit.value))
                : exitCurve.transform(layer.exit.value);
            if (exitVal > maxExit) maxExit = exitVal;
          }
          if (minEnter >= 1.0 && maxExit <= 0.0) return Offset.zero;
          return enterPixels * (1.0 - minEnter) + resolvedExit * maxExit;
        },
      );
    }

    return combine<Offset>(
      identity: Offset.zero,
      eval: (layer) {
        if (_isStationary(layer)) return Offset.zero;
        var dx = 0.0;
        var dy = 0.0;
        final enterDir = layer.direction.enter;
        if (followScopeDirection && enterDir != Offset.zero) {
          final remaining = layer.isPopping
              ? exitCurve.transform(1.0 - layer.enter.value)
              : 1.0 - enterCurve.transform(layer.enter.value);
          dx += enterDir.dx * distance * remaining;
          dy += enterDir.dy * distance * verticalDistanceScale * remaining;
        }
        final exitDir =
            exitPixels ??
            (followScopeDirection
                ? Offset(
                    layer.direction.exit.dx * distance,
                    layer.direction.exit.dy * distance * verticalDistanceScale,
                  )
                : Offset.zero);
        if (exitDir != Offset.zero) {
          final exitRatio = layer.isRevealing
              ? 1.0 - effectiveReveal.transform(1.0 - layer.exit.value)
              : exitCurve.transform(layer.exit.value);
          dx += exitDir.dx * exitRatio;
          dy += exitDir.dy * exitRatio;
        }
        return Offset(dx, dy);
      },
      fold: (acc, next) => acc + next,
    );
  }

  /// 通用属性合成器：任意属性（模糊 / 旋转 / 裁剪等）指定单层求值与多层合并运算
  ///
  /// 只要单层静止态（`enter = 1, exit = 0`）返回值等于 [identity]，即可保证多域并发处处连续
  Animation<T> combine<T>({
    required T identity,
    required T Function(StageLayerSignal layer) eval,
    required T Function(T acc, T next) fold,
  }) {
    return _StageCompositeAnimation<T>(
      signal: _mux,
      statusDriver: _statusDriver,
      evaluate: () {
        var result = identity;
        for (final layer in layers) {
          result = fold(result, eval(layer));
        }
        return result;
      },
    );
  }
}

/// 自定义舞台过渡构建器
typedef StageTransitionBuilder =
    Widget Function(BuildContext context, StageMotion motion, Widget child);

/// 页面元素常用舞台动画预设（开箱即用，默认即最常用的 [fadeSlide]）
abstract final class StageTransitions {
  static const double _narrowDistanceBoost = 1.0;
  static const double _narrowSlideBoost = 1.15;

  static bool _isNarrowViewport(BuildContext context) {
    final size = MediaQuery.maybeSizeOf(context);
    return size != null && AppBreakpoints.isPortraitLayout(size);
  }

  static double _effectiveDistance(BuildContext context, double baseDistance) =>
      _isNarrowViewport(context)
      ? baseDistance * _narrowDistanceBoost
      : baseDistance;

  static double _effectiveSlideRatio(BuildContext context, double baseRatio) =>
      _isNarrowViewport(context) ? baseRatio * _narrowSlideBoost : baseRatio;

  static double _effectiveEnterScale(
    BuildContext context,
    double baseBegin,
  ) => baseBegin;

  static Curve _resolveEnterOpacity(Curve enterCurve, Curve? enterOpacityCurve) {
    if (enterOpacityCurve != null) return enterOpacityCurve;
    return enterCurve == StageCurves.enterMotion
        ? StageCurves.enterOpacity
        : enterCurve;
  }

  static Curve _resolveExitOpacity(Curve exitCurve, Curve? exitOpacityCurve) {
    if (exitOpacityCurve != null) return exitOpacityCurve;
    return exitCurve == StageCurves.exitMotion
        ? StageCurves.exitOpacity
        : exitCurve;
  }

  /// 默认「柔和推入 / 中心缩放」：
  /// - 舞台下达方向时（`StageDirection.drill` / `fromRight` / `vertical` 等）：
  ///   128px 入场推入 + 72px 退场让位 + 缩放 `0.86→1.00 / 1.00→0.90` + 早显影 60% / 退淡 85%
  /// - 舞台无方向时（`StageDirection.none`，如排序 / 视图切换）：
  ///   自动切换为纯「中心缩放」（零位移 + 同节奏 `0.86→1.00 / 1.00→0.90` 缩放）
  static StageTransitionBuilder fadeSlide({
    double distance = 128.0,
    double verticalDistanceScale = StageMotion.defaultVerticalDistanceScale,
    double enterBegin = 0.86,
    double exitEnd = 0.90,
    Curve enterCurve = StageCurves.enterMotion,
    Curve exitCurve = StageCurves.exitMotion,
    Curve? enterOpacityCurve,
    Curve? exitOpacityCurve,
  }) {
    final resolvedEnterOpacity = _resolveEnterOpacity(
      enterCurve,
      enterOpacityCurve,
    );
    final resolvedExitOpacity = _resolveExitOpacity(
      exitCurve,
      exitOpacityCurve,
    );
    return (context, motion, child) {
      final resolvedDistance = _effectiveDistance(context, distance);
      final isNarrow = _isNarrowViewport(context);
      final hasDirection = motion.layers.any(
        (layer) => !layer.direction.isZero,
      );
      final hasLegacySlide = motion.layers.any(
        (layer) =>
            layer.slideDirection != Offset.zero ||
            layer.exitDirection != Offset.zero,
      );
      final scaled = ScaleTransition(
        scale: motion.scale(
          enterBegin: _effectiveEnterScale(context, enterBegin),
          exitEnd: exitEnd,
          enterCurve: enterCurve,
          exitCurve: exitCurve,
        ),
        child: child,
      );
      final Widget moved;
      if (hasDirection) {
        moved = StageTranslateTransition(
          offset: motion.pixelSlide(
            distance: resolvedDistance,
            verticalDistanceScale: verticalDistanceScale,
            followScopeDirection: true,
            enterCurve: enterCurve,
            exitCurve: exitCurve,
          ),
          child: scaled,
        );
      } else if (hasLegacySlide) {
        moved = SlideTransition(
          position: motion.slide(
            followScopeDirection: true,
            directionScale: isNarrow ? _narrowSlideBoost : 1.0,
            enterCurve: enterCurve,
            exitCurve: exitCurve,
          ),
          child: scaled,
        );
      } else {
        // 无方向替换：纯中心缩放（零位移）
        moved = scaled;
      }
      return FadeTransition(
        opacity: motion.opacity(
          enterCurve: resolvedEnterOpacity,
          exitCurve: resolvedExitOpacity,
        ),
        child: moved,
      );
    };
  }

  /// 纯色卡面外饰过渡：将透明度直接乘进 [BoxDecoration] 的底色 / 边框 / 阴影，
  /// 不使用 [FadeTransition]（[OpacityLayer]），避免超长列表背景卡在动画期间分配巨型离屏纹理
  static StageTransitionBuilder decoratedDepthSlide({
    required BoxDecoration decoration,
    double distance = 128.0,
    double verticalDistanceScale = StageMotion.defaultVerticalDistanceScale,
    double enterBegin = 0.98,
    double exitEnd = 0.985,
    Alignment scaleAlignment = Alignment.topCenter,
    Curve enterCurve = StageCurves.enterMotion,
    Curve exitCurve = StageCurves.exitMotion,
  }) {
    final resolvedEnterOpacity = _resolveEnterOpacity(enterCurve, null);
    final resolvedExitOpacity = _resolveExitOpacity(exitCurve, null);
    return (context, motion, child) {
      final hasPixelSlide = motion.layers.any((layer) => !layer.direction.isZero);
      final opacity = motion.opacity(
        enterCurve: resolvedEnterOpacity,
        exitCurve: resolvedExitOpacity,
      );

      Widget surface = AnimatedBuilder(
        animation: opacity,
        builder: (_, inner) => DecoratedBox(
          decoration: _scaleDecorationAlpha(decoration, opacity.value),
          child: inner,
        ),
        child: child,
      );

      final effectiveScaleBegin = _effectiveEnterScale(context, enterBegin);
      if (effectiveScaleBegin != 1.0 || exitEnd != 1.0) {
        surface = ScaleTransition(
          alignment: scaleAlignment,
          scale: motion.scale(
            enterBegin: effectiveScaleBegin,
            exitEnd: exitEnd,
            enterCurve: enterCurve,
            exitCurve: exitCurve,
          ),
          child: surface,
        );
      }

      if (hasPixelSlide) {
        surface = StageTranslateTransition(
          offset: motion.pixelSlide(
            distance: _effectiveDistance(context, distance),
            verticalDistanceScale: verticalDistanceScale,
            followScopeDirection: true,
            enterCurve: enterCurve,
            exitCurve: exitCurve,
          ),
          child: surface,
        );
      }
      return surface;
    };
  }

  static BoxDecoration _scaleDecorationAlpha(
    BoxDecoration decoration,
    double factor,
  ) {
    final clamped = factor.clamp(0.0, 1.0);
    if (clamped >= 0.999) return decoration;
    final border = decoration.border;
    BoxBorder? scaledBorder;
    if (border is Border) {
      scaledBorder = Border(
        top: _scaleBorderSide(border.top, clamped),
        right: _scaleBorderSide(border.right, clamped),
        bottom: _scaleBorderSide(border.bottom, clamped),
        left: _scaleBorderSide(border.left, clamped),
      );
    } else {
      scaledBorder = border;
    }
    return decoration.copyWith(
      color: decoration.color?.withValues(
        alpha: (decoration.color!.a * clamped).clamp(0.0, 1.0),
      ),
      border: scaledBorder,
      boxShadow: decoration.boxShadow
          ?.map(
            (shadow) => BoxShadow(
              color: shadow.color.withValues(
                alpha: (shadow.color.a * clamped).clamp(0.0, 1.0),
              ),
              offset: shadow.offset,
              blurRadius: shadow.blurRadius,
              spreadRadius: shadow.spreadRadius,
              blurStyle: shadow.blurStyle,
            ),
          )
          .toList(growable: false),
    );
  }

  static BorderSide _scaleBorderSide(BorderSide side, double factor) {
    if (side == BorderSide.none) return side;
    return side.copyWith(
      color: side.color.withValues(alpha: (side.color.a * factor).clamp(0.0, 1.0)),
    );
  }

  /// 景深柔和推入 / 中心缩放（目录卡、版本卡、看板卡、设置卡）：
  /// 与 [fadeSlide] 统一为「柔和推入」参数（128px/72px + 0.86→1.0 / 1.0→0.90），
  /// 在 `StageDirection.none` 下自动退化为纯「中心缩放」
  static StageTransitionBuilder depthSlide({
    double distance = 128.0,
    double verticalDistanceScale = StageMotion.defaultVerticalDistanceScale,
    double enterBegin = 0.86,
    double exitEnd = 0.90,
    Curve enterCurve = StageCurves.enterMotion,
    Curve exitCurve = StageCurves.exitMotion,
    Curve? enterOpacityCurve,
    Curve? exitOpacityCurve,
  }) => fadeSlide(
    distance: distance,
    verticalDistanceScale: verticalDistanceScale,
    enterBegin: enterBegin,
    exitEnd: exitEnd,
    enterCurve: enterCurve,
    exitCurve: exitCurve,
    enterOpacityCurve: enterOpacityCurve,
    exitOpacityCurve: exitOpacityCurve,
  );

  /// 纯淡入淡出：无位移，适合提示条、分割区块、骨架屏与静态信息栏
  static StageTransitionBuilder fade({
    Curve enterCurve = StageCurves.enterOpacity,
    Curve exitCurve = StageCurves.exitOpacity,
  }) {
    return (context, motion, child) => FadeTransition(
      opacity: motion.opacity(enterCurve: enterCurve, exitCurve: exitCurve),
      child: child,
    );
  }

  /// 纯中心缩放（无位移、无回弹）：适合无方向原地内容替换、网格卡片与弹窗内容
  static StageTransitionBuilder fadeScale({
    double begin = 0.86,
    double exitEnd = 0.90,
    Curve enterCurve = StageCurves.enterMotion,
    Curve exitCurve = StageCurves.exitMotion,
  }) {
    final resolvedEnterOpacity = _resolveEnterOpacity(enterCurve, null);
    final resolvedExitOpacity = _resolveExitOpacity(exitCurve, null);
    return (context, motion, child) => FadeTransition(
      opacity: motion.opacity(
        enterCurve: resolvedEnterOpacity,
        exitCurve: resolvedExitOpacity,
      ),
      child: ScaleTransition(
        scale: motion.scale(
          enterBegin: _effectiveEnterScale(context, begin),
          exitEnd: exitEnd,
          enterCurve: enterCurve,
          exitCurve: exitCurve,
        ),
        child: child,
      ),
    );
  }

  /// 弹性弹出：压入带轻回弹（`easeOutBack`）、弹出与覆盖干脆收缩（`easeInCubic`）、回露利落浮回
  static StageTransitionBuilder popScale({
    double begin = 0.90,
    double exitEnd = 0.96,
  }) {
    return (context, motion, child) => FadeTransition(
      opacity: motion.opacity(
        enterCurve: StageCurves.enterOpacity,
        exitCurve: StageCurves.exitMotion,
      ),
      child: ScaleTransition(
        scale: motion.scale(
          enterBegin: begin,
          exitEnd: exitEnd,
          enterCurve: Curves.easeOutBack,
          exitCurve: StageCurves.exitMotion,
          revealCurve: StageCurves.revealMotion,
        ),
        child: child,
      ),
    );
  }

  /// 向上轻浮：固定纵向淡入（不受路由横向影响、多域不过冲），适合分组设置卡与底部面板
  static StageTransitionBuilder slideUp({
    double dy = 0.085,
    Curve enterCurve = StageCurves.enterMotion,
    Curve exitCurve = StageCurves.exitMotion,
  }) {
    final resolvedEnterOpacity = _resolveEnterOpacity(enterCurve, null);
    return (context, motion, child) => FadeTransition(
      opacity: motion.opacity(
        enterCurve: resolvedEnterOpacity,
        exitCurve: exitCurve,
      ),
      child: SlideTransition(
        position: motion.slide(
          enterOffset: Offset(0, _effectiveSlideRatio(context, dy)),
          enterCurve: enterCurve,
          exitCurve: exitCurve,
        ),
        child: child,
      ),
    );
  }

  /// 横向轻滑：固定横向淡入，适合侧栏与步骤页内容
  static StageTransitionBuilder slideHorizontal({
    double dx = 0.085,
    Curve enterCurve = StageCurves.enterMotion,
    Curve exitCurve = StageCurves.exitMotion,
  }) {
    final resolvedEnterOpacity = _resolveEnterOpacity(enterCurve, null);
    return (context, motion, child) => FadeTransition(
      opacity: motion.opacity(
        enterCurve: resolvedEnterOpacity,
        exitCurve: exitCurve,
      ),
      child: SlideTransition(
        position: motion.slide(
          enterOffset: Offset(_effectiveSlideRatio(context, dx), 0),
          enterCurve: enterCurve,
          exitCurve: exitCurve,
        ),
        child: child,
      ),
    );
  }
}

/// [StageItem] 的驱动模式：
/// - [auto]：默认，有 [StageItem.slot] 且处于 [StageScope] 内时挂舞台链，否则回落自持控制器
/// - [staged]：强制舞台模式（调试期断言必须存在上层 [StageScope]，且不误传独立参数）
/// - [standalone]：强制独立自持控制器（即使位于 [StageScope] 内也不受上层舞台驱动）
enum StageItemMode { auto, staged, standalone }

/// 舞台条目：按槽位响应上层所有活跃的 [StageScope]（路由 / 分项 / 嵌套子舞台）
///
/// 两种驱动模式：
/// - 传入 [slot] 且当前位于 [StageScope] 内（且 [animate] 为 true）：
///   沿作用域父链收集纯线性槽位信号构成 [StageMotion]，由 [transitionBuilder]（或默认淡入轻滑）
///   自由指定各属性曲线与叠加代数，每帧在 RenderObject 层直出、零 `build` 重建
/// - 其他情况（滚动浮现、对话框、无 [slot] 或脱离舞台）：
///   回落为自持 [AnimationController]，同样产出 [StageMotion]，预设与自定义动画器通用
class StageItem extends StatefulWidget {
  final Widget child;
  final int delayMs;
  final Duration duration;

  /// 显式入场起始位移；为 [Offset.zero] 且 [followRouteDirection] 为 true 时跟随作用域方向
  final Offset offset;

  /// 被新页覆盖退场时的目标位移（为空时按作用域方向或 [offset] 自动推导）
  final Offset? exitOffset;

  /// 起始缩放（默认 1 即不缩放）
  final double scale;

  /// 默认入场曲线（不传 [transitionBuilder] 时使用）
  final Curve curve;

  /// 默认退场 / 覆盖曲线（不传 [transitionBuilder] 时使用）
  final Curve exitCurve;

  final bool animate;

  /// 舞台时间轴槽位号（0+）；非空时优先挂接上层 [StageScope]
  final int? slot;

  /// 当走舞台槽位模式且未显式给 [offset] 时，是否跟随作用域语义方向给轻微位移
  final bool followRouteDirection;

  /// 页面存储去重键：仅独立模式使用，同一路由内只播放一次，切档重建直接硬切
  final Object? onceKey;

  /// 可选自定义过渡动画器（也可直接选用 [StageTransitions] 预设）；为空时走默认淡入+轻滑/缩放
  final StageTransitionBuilder? transitionBuilder;

  /// 驱动模式（默认 [StageItemMode.auto]；新接入建议显式声明 [StageItemMode.staged] 防误用）
  final StageItemMode mode;

  const StageItem({
    super.key,
    required this.child,
    this.delayMs = 0,
    this.duration = const Duration(milliseconds: 280),
    this.offset = Offset.zero,
    this.exitOffset,
    this.scale = 1,
    this.curve = StageCurves.enterMotion,
    this.exitCurve = StageCurves.exitMotion,
    this.animate = true,
    this.slot,
    this.followRouteDirection = false,
    this.onceKey,
    this.transitionBuilder,
    this.mode = StageItemMode.auto,
  }) : assert(
         transitionBuilder == null ||
             (offset == Offset.zero &&
                 exitOffset == null &&
                 scale == 1 &&
                 !followRouteDirection),
         '传入 transitionBuilder 时请在动画器 / StageTransitions 预设内配置位移、缩放与方向，旧快捷属性不会生效',
       ),
       assert(
         mode != StageItemMode.staged || slot != null,
         'StageItem(mode: staged) 必须传入 slot',
       ),
       assert(
         mode != StageItemMode.staged || (delayMs == 0 && onceKey == null),
         '舞台模式不支持 delayMs / onceKey（仅在 standalone 生效）；需要延迟或单次播放请改用 mode: standalone',
       );

  @override
  State<StageItem> createState() => _StageItemState();
}

/// 单层舞台上绑定好的纯线性槽位区间（无曲线烘焙）
class _BoundStageLayer {
  const _BoundStageLayer({
    required this.signal,
    required this.enterLinear,
    this.exitLinear,
  });

  final StageLayerSignal signal;
  final CurvedAnimation enterLinear;
  final CurvedAnimation? exitLinear;

  void dispose() {
    enterLinear.dispose();
    exitLinear?.dispose();
  }
}

/// 将单路汇聚信号实时合成为单一 [Animation]，在 RenderObject 层直出、零 widget 重建
class _StageCompositeAnimation<T> extends Animation<T>
    with
        AnimationLazyListenerMixin,
        AnimationLocalListenersMixin,
        AnimationLocalStatusListenersMixin {
  _StageCompositeAnimation({
    required Listenable signal,
    required Animation<double> statusDriver,
    required T Function() evaluate,
  }) : _signal = signal,
       _statusDriver = statusDriver,
       _evaluate = evaluate;

  final Listenable _signal;
  final Animation<double> _statusDriver;
  final T Function() _evaluate;

  @override
  void didStartListening() {
    _signal.addListener(notifyListeners);
    _statusDriver.addStatusListener(notifyStatusListeners);
  }

  @override
  void didStopListening() {
    _signal.removeListener(notifyListeners);
    _statusDriver.removeStatusListener(notifyStatusListeners);
  }

  @override
  AnimationStatus get status => _statusDriver.status;

  @override
  T get value => _evaluate();
}

class _StageItemState extends State<StageItem> with TickerProviderStateMixin {
  // 独立模式状态
  AnimationController? _standaloneController;
  Timer? _standaloneTimer;

  // 舞台作用域模式状态
  bool _hasResolvedMode = false;
  bool _boundToScope = false;
  bool _motionEnabled = true;
  bool _boundMotionEnabled = true;
  StageData? _boundData;
  List<_BoundStageLayer> _layers = const [];

  // 两种模式统一产出的 StageMotion，驱动默认与自定义过渡
  StageMotion? _motion;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motionEnabled = cuStageMotionEnabled(context);
    _syncBinding();
  }

  @override
  void didUpdateWidget(covariant StageItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bindingChanged =
        oldWidget.slot != widget.slot ||
        oldWidget.animate != widget.animate ||
        oldWidget.mode != widget.mode;
    if (bindingChanged) {
      _syncBinding(forceRebind: true);
    }
  }

  @override
  void dispose() {
    _disposeScopeBinding();
    _disposeStandalone();
    super.dispose();
  }

  void _markOncePlayed() {
    final onceKey = widget.onceKey;
    if (onceKey == null || !mounted) return;
    PageStorage.maybeOf(context)?.writeState(context, true, identifier: onceKey);
  }

  /// 按 reduce-motion、当前最近 [StageScope] 与 [widget.mode] / [widget.slot] 决定绑定模式
  void _syncBinding({bool forceRebind = false}) {
    final motionChanged = _hasResolvedMode && _boundMotionEnabled != _motionEnabled;
    if (!_motionEnabled) {
      if (_hasResolvedMode && !_boundMotionEnabled && !forceRebind) {
        return;
      }
      _disposeScopeBinding();
      _disposeStandalone();
      _boundMotionEnabled = false;
      _hasResolvedMode = true;
      // 降级直出已完成态：零监听、零 ticker，首帧即满不透明且写 onceKey 避免恢复动画后补播
      _motion = StageMotion(
        layers: const [
          StageLayerSignal(
            enter: kAlwaysCompleteAnimation,
            exit: kAlwaysDismissedAnimation,
          ),
        ],
        sources: const [],
        statusDriver: kAlwaysCompleteAnimation,
      );
      _markOncePlayed();
      return;
    }

    final wantsStaged =
        widget.slot != null &&
        widget.animate &&
        widget.mode != StageItemMode.standalone;
    final nextScope = wantsStaged ? StageScope.maybeOf(context) : null;
    assert(
      widget.mode != StageItemMode.staged || nextScope != null,
      'StageItem(mode: staged) 必须处于 StageScope 内；'
      '当前未找到作用域（检查是否在 CuPageRoute 下、或外层是否包了 SectionStage）。',
    );

    if (nextScope != null) {
      if (_hasResolvedMode &&
          !motionChanged &&
          _boundToScope &&
          _boundData == nextScope &&
          !forceRebind) {
        return;
      }
      _disposeStandalone();
      _disposeScopeBinding();
      _boundMotionEnabled = true;
      _bindToScope(nextScope);
      _hasResolvedMode = true;
      return;
    }

    if (_hasResolvedMode && !motionChanged && !_boundToScope && !forceRebind) {
      return;
    }
    _disposeScopeBinding();
    _disposeStandalone();
    _boundMotionEnabled = true;
    _initStandalone();
    _hasResolvedMode = true;
  }

  void _bindToScope(StageData scopeData) {
    _boundToScope = true;
    _boundData = scopeData;
    final slot = widget.slot!;
    final chain = scopeData.toChain();
    assert(
      chain.length <= StageData.maxChainDepth,
      'StageItem 绑定了 ${chain.length} 层舞台链，超过推荐上限 ${StageData.maxChainDepth} 层；'
      '请检查是否存在多余的嵌套 SectionStage。',
    );

    final layers = <_BoundStageLayer>[];
    final signals = <StageLayerSignal>[];
    final sources = <Listenable>[];

    var effectiveSlot = slot;
    for (final node in chain) {
      final enterLinear = CurvedAnimation(
        parent: node.timeline,
        curve: node.intervals.enter(effectiveSlot, curve: Curves.linear),
        reverseCurve: node.reverseOnTimelineDismiss
            ? node.intervals.popExit(effectiveSlot, curve: Curves.linear)
            : null,
      );
      sources.add(enterLinear);

      CurvedAnimation? exitLinear;
      final overlay = node.overlayTimeline;
      if (overlay != null) {
        exitLinear = CurvedAnimation(
          parent: overlay,
          curve: node.intervals.coverExit(effectiveSlot, curve: Curves.linear),
          reverseCurve: node.intervals.reveal(
            effectiveSlot,
            curve: Curves.linear,
          ),
        );
        sources.add(exitLinear);
      }

      final signal = StageLayerSignal(
        enter: enterLinear,
        exit: exitLinear ?? kAlwaysDismissedAnimation,
        direction: node.direction,
        slideDirection: node.slideOffset,
        exitDirection: node.coverExitOffset,
      );
      signals.add(signal);
      layers.add(
        _BoundStageLayer(
          signal: signal,
          enterLinear: enterLinear,
          exitLinear: exitLinear,
        ),
      );
      effectiveSlot += node.parentSlotOffset;
    }

    _layers = layers;
    _motion = StageMotion(
      layers: List<StageLayerSignal>.unmodifiable(signals),
      sources: sources,
      statusDriver: layers.first.enterLinear,
    );
  }

  void _disposeScopeBinding() {
    _motion?.dispose();
    _motion = null;
    for (final layer in _layers) {
      layer.dispose();
    }
    _layers = const [];
    _boundData = null;
    _boundToScope = false;
  }

  void _initStandalone() {
    final controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    _standaloneController = controller;
    _motion = StageMotion(
      layers: [
        StageLayerSignal(enter: controller, exit: kAlwaysDismissedAnimation),
      ],
      sources: [controller],
      statusDriver: controller,
    );

    final onceKey = widget.onceKey;
    final bucket = onceKey != null ? PageStorage.maybeOf(context) : null;
    final alreadyPlayed =
        bucket?.readState(context, identifier: onceKey) == true;

    if (!widget.animate || alreadyPlayed) {
      controller.value = 1.0;
      return;
    }

    if (widget.delayMs > 0) {
      _standaloneTimer = Timer(Duration(milliseconds: widget.delayMs), () {
        if (!mounted) return;
        _markOncePlayed();
        controller.forward();
      });
    } else {
      // 延迟到首帧布局完成后才播放：避免 shrinkWrap 列表中未布局的 item 触发 hasSize 断言
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _markOncePlayed();
        controller.forward();
      });
    }
  }

  void _disposeStandalone() {
    _standaloneTimer?.cancel();
    _standaloneTimer = null;
    if (!_boundToScope) {
      _motion?.dispose();
      _motion = null;
    }
    _standaloneController?.dispose();
    _standaloneController = null;
  }

  Widget _buildDefaultTransition(BuildContext context, StageMotion motion) {
    final enterCurve = widget.curve;
    final exitCurve = widget.exitCurve;
    final enterOpacityCurve = StageTransitions._resolveEnterOpacity(
      enterCurve,
      null,
    );
    final isNarrow = StageTransitions._isNarrowViewport(context);

    Widget result = FadeTransition(
      opacity: motion.opacity(
        enterCurve: enterOpacityCurve,
        exitCurve: exitCurve,
      ),
      child: widget.child,
    );

    final hasExplicitOffset = widget.offset != Offset.zero;
    final hasScopeDirection =
        widget.followRouteDirection &&
        motion.layers.any((layer) => !layer.direction.isZero);
    final hasScopeOffset =
        widget.followRouteDirection &&
        motion.layers.any(
          (layer) =>
              layer.slideDirection != Offset.zero ||
              layer.exitDirection != Offset.zero,
        );
    final hasExplicitExitOffset =
        widget.exitOffset != null &&
        motion.layers.any((layer) => layer.exit != kAlwaysDismissedAnimation);

    if (!hasExplicitOffset && !hasExplicitExitOffset && hasScopeDirection) {
      result = StageTranslateTransition(
        offset: motion.pixelSlide(
          distance: StageTransitions._effectiveDistance(context, 44.0),
          enterCurve: enterCurve,
          exitCurve: exitCurve,
        ),
        child: result,
      );
    } else if (hasExplicitOffset || hasScopeOffset || hasExplicitExitOffset) {
      result = SlideTransition(
        position: motion.slide(
          enterOffset: hasExplicitOffset ? widget.offset : null,
          exitOffset: widget.exitOffset,
          followScopeDirection: widget.followRouteDirection,
          directionScale: isNarrow ? StageTransitions._narrowSlideBoost : 1.0,
          enterCurve: enterCurve,
          exitCurve: exitCurve,
        ),
        child: result,
      );
    }

    if (widget.scale != 1) {
      result = ScaleTransition(
        scale: motion.scale(
          enterBegin: StageTransitions._effectiveEnterScale(
            context,
            widget.scale,
          ),
          exitEnd: widget.scale.clamp(0.95, 0.995),
          enterCurve: enterCurve,
          exitCurve: exitCurve,
        ),
        child: result,
      );
    }

    return result;
  }

  @override
  Widget build(BuildContext context) {
    final motion = _motion!;
    final builder = widget.transitionBuilder;
    if (builder != null) {
      return builder(context, motion, widget.child);
    }
    return _buildDefaultTransition(context, motion);
  }
}
