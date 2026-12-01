import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:flutter/material.dart';

/// 单层舞台的原始线性槽位信号（不做曲线烘焙，保留给各动效属性自由选曲线与叠加代数）
@immutable
class StageLayerSignal {
  const StageLayerSignal({
    required this.enter,
    required this.exit,
    this.slideDirection = Offset.zero,
    this.exitDirection = Offset.zero,
    this.slidePixels = Offset.zero,
    this.exitPixels = Offset.zero,
  });

  /// 本层槽位线性入场 / 弹出进度（0 → 1，常态为 1）
  final Animation<double> enter;

  /// 本层槽位线性退场 / 被覆盖进度（0 → 1，常态为 0）
  final Animation<double> exit;

  /// 本层作用域语义比例入场方向（如路由横向、分项纵向）
  final Offset slideDirection;

  /// 本层作用域语义比例退场 / 覆盖方向
  final Offset exitDirection;

  /// 本层作用域语义逻辑像素入场位移（跨宽窄元素保持一致动量）
  final Offset slidePixels;

  /// 本层作用域语义逻辑像素退场 / 覆盖位移
  final Offset exitPixels;

  /// 当前是否正处于「自身弹出（1 → 0）」态
  bool get isPopping => enter.status == AnimationStatus.reverse;

  /// 当前是否正处于「上层路由弹出、本层回露（1 → 0）」态
  bool get isRevealing => exit.status == AnimationStatus.reverse;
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

/// 交给 [StageTransitionBuilder] 的动效信号与合成器
///
/// 底层只持未烤曲线的 [layers] 原始线性信号，通过「单位元原则」提供多种属性合成方式，
/// 并自动按正反向状态区分路由四态（压入 / 自身弹出 / 被覆盖 / 返回回露）：
/// - [opacity]：按 `min` 合并（常态=1，防二次压暗、任意退场无缝接管）
/// - [scale]：按相乘合并（常态=1，支持 `easeOutBack` 超调回弹且弹出 / 覆盖自动走无回弹曲线）
/// - [slide]：跟随各层方向时矢量相加，显式传偏移时按 `min` 单次计算不过冲
/// - [combine]：自定义任意标量 / 矢量（如模糊取 `max`、旋转取相加）
class StageMotion {
  StageMotion({
    required this.layers,
    required List<Listenable> sources,
    required Animation<double> statusDriver,
  }) : _sources = sources,
       _statusDriver = statusDriver;

  /// 从最近层到最外层的舞台原始线性信号链（独立模式下为单元素链）
  final List<StageLayerSignal> layers;

  final List<Listenable> _sources;
  final Animation<double> _statusDriver;

  /// 透明度合成（`[0, 1]`，多层取 `min`）：按四态分别套用入场 / 退场 / 回露曲线
  Animation<double> opacity({
    Curve enterCurve = Curves.easeOutCubic,
    Curve exitCurve = Curves.easeInCubic,
    Curve? revealCurve,
  }) {
    final effectiveReveal = revealCurve ?? enterCurve;
    return combine<double>(
      identity: 1.0,
      eval: (layer) {
        final enterValue = layer.isPopping
            ? (1.0 - exitCurve.transform(1.0 - layer.enter.value)).clamp(
                0.0,
                1.0,
              )
            : enterCurve.transform(layer.enter.value).clamp(0.0, 1.0);
        final exitValue = layer.isRevealing
            ? effectiveReveal
                  .transform(1.0 - layer.exit.value)
                  .clamp(0.0, 1.0)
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
    Curve enterCurve = Curves.easeOutCubic,
    Curve exitCurve = Curves.easeInCubic,
    Curve? revealCurve,
  }) {
    final effectiveReveal = revealCurve ?? enterCurve;
    return combine<double>(
      identity: 1.0,
      eval: (layer) {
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
    Curve enterCurve = Curves.easeOutCubic,
    Curve exitCurve = Curves.easeInCubic,
    Curve? revealCurve,
  }) {
    final effectiveReveal = revealCurve ?? enterCurve;
    if (enterOffset != null) {
      final resolvedExit =
          exitOffset ?? Offset(enterOffset.dx, -enterOffset.dy * 0.7);
      return _StageCompositeAnimation<Offset>(
        sources: _sources,
        statusDriver: _statusDriver,
        evaluate: () {
          var minEnter = 1.0;
          var maxExit = 0.0;
          for (final layer in layers) {
            final enterVal = layer.isPopping
                ? (1.0 - exitCurve.transform(1.0 - layer.enter.value))
                : enterCurve.transform(layer.enter.value);
            if (enterVal < minEnter) minEnter = enterVal;
            final exitVal = layer.isRevealing
                ? (1.0 - effectiveReveal.transform(1.0 - layer.exit.value))
                : exitCurve.transform(layer.exit.value);
            if (exitVal > maxExit) maxExit = exitVal;
          }
          return enterOffset * (1.0 - minEnter) + resolvedExit * maxExit;
        },
      );
    }

    return combine<Offset>(
      identity: Offset.zero,
      eval: (layer) {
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

  /// 逻辑像素位移合成（配合 [StageTranslateTransition] 使用）：
  /// - 跨越宽页头、窄按钮、网格卡片与列表行时保持统一物理位移，不再因自身宽窄产生割裂感
  /// - 默认跟随各层舞台的 `slidePixels / exitPixels` 矢量相加；也可显式传 [enterPixels]
  Animation<Offset> pixelSlide({
    Offset? enterPixels,
    Offset? exitPixels,
    bool followScopeDirection = true,
    double directionScale = 1.0,
    Curve enterCurve = Curves.easeOutCubic,
    Curve exitCurve = Curves.easeInCubic,
    Curve? revealCurve,
  }) {
    final effectiveReveal = revealCurve ?? enterCurve;
    if (enterPixels != null) {
      final resolvedExit =
          exitPixels ?? Offset(enterPixels.dx, -enterPixels.dy * 0.7);
      return _StageCompositeAnimation<Offset>(
        sources: _sources,
        statusDriver: _statusDriver,
        evaluate: () {
          var minEnter = 1.0;
          var maxExit = 0.0;
          for (final layer in layers) {
            final enterVal = layer.isPopping
                ? (1.0 - exitCurve.transform(1.0 - layer.enter.value))
                : enterCurve.transform(layer.enter.value);
            if (enterVal < minEnter) minEnter = enterVal;
            final exitVal = layer.isRevealing
                ? (1.0 - effectiveReveal.transform(1.0 - layer.exit.value))
                : exitCurve.transform(layer.exit.value);
            if (exitVal > maxExit) maxExit = exitVal;
          }
          return enterPixels * (1.0 - minEnter) + resolvedExit * maxExit;
        },
      );
    }

    return combine<Offset>(
      identity: Offset.zero,
      eval: (layer) {
        var dx = 0.0;
        var dy = 0.0;
        if (followScopeDirection && layer.slidePixels != Offset.zero) {
          final remaining = layer.isPopping
              ? exitCurve.transform(1.0 - layer.enter.value)
              : 1.0 - enterCurve.transform(layer.enter.value);
          dx += layer.slidePixels.dx * directionScale * remaining;
          dy += layer.slidePixels.dy * directionScale * remaining;
        }
        final exitDir =
            exitPixels ??
            (followScopeDirection ? layer.exitPixels : Offset.zero);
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

  /// 通用属性合成器：任意属性（模糊 / 旋转 / 裁剪等）指定单层求值与多层合并运算
  ///
  /// 只要单层静止态（`enter = 1, exit = 0`）返回值等于 [identity]，即可保证多域并发处处连续
  Animation<T> combine<T>({
    required T identity,
    required T Function(StageLayerSignal layer) eval,
    required T Function(T acc, T next) fold,
  }) {
    return _StageCompositeAnimation<T>(
      sources: _sources,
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
  /// 最常用（默认）：淡入 + 跟随作用域方向轻滑（工具栏 / 页签 / 列表行）
  ///
  /// 作用域提供像素位移时优先走 [StageTranslateTransition]（跨宽窄控件动量统一），否则回落比例平移
  static StageTransitionBuilder fadeSlide({
    double directionScale = 1.0,
    Curve enterCurve = Curves.easeOutCubic,
    Curve exitCurve = Curves.easeInCubic,
  }) {
    return (context, motion, child) {
      final usePixels = motion.layers.any(
        (layer) =>
            layer.slidePixels != Offset.zero || layer.exitPixels != Offset.zero,
      );
      final moved = usePixels
          ? StageTranslateTransition(
              offset: motion.pixelSlide(
                followScopeDirection: true,
                directionScale: directionScale,
                enterCurve: enterCurve,
                exitCurve: exitCurve,
              ),
              child: child,
            )
          : SlideTransition(
              position: motion.slide(
                followScopeDirection: true,
                directionScale: directionScale,
                enterCurve: enterCurve,
                exitCurve: exitCurve,
              ),
              child: child,
            );
      return FadeTransition(
        opacity: motion.opacity(enterCurve: enterCurve, exitCurve: exitCurve),
        child: moved,
      );
    };
  }

  /// 景深浮现：淡入 + 跟随作用域方向像素级轻滑 + 克制景深缩放（路由保左右方向感，页内切段呈轻浮层次）
  ///
  /// 适合目录身份卡、版本卡片网格、看板卡片、设置分组卡等带实体表面的卡片元素
  static StageTransitionBuilder depthSlide({
    double enterBegin = 0.955,
    double exitEnd = 0.965,
    double directionScale = 1.0,
    Curve enterCurve = Curves.easeOutCubic,
    Curve exitCurve = Curves.easeInCubic,
  }) {
    return (context, motion, child) {
      final scaled = ScaleTransition(
        scale: motion.scale(
          enterBegin: enterBegin,
          exitEnd: exitEnd,
          enterCurve: enterCurve,
          exitCurve: exitCurve,
        ),
        child: child,
      );
      final usePixels = motion.layers.any(
        (layer) =>
            layer.slidePixels != Offset.zero || layer.exitPixels != Offset.zero,
      );
      final moved = usePixels
          ? StageTranslateTransition(
              offset: motion.pixelSlide(
                followScopeDirection: true,
                directionScale: directionScale,
                enterCurve: enterCurve,
                exitCurve: exitCurve,
              ),
              child: scaled,
            )
          : SlideTransition(
              position: motion.slide(
                followScopeDirection: true,
                directionScale: directionScale,
                enterCurve: enterCurve,
                exitCurve: exitCurve,
              ),
              child: scaled,
            );
      return FadeTransition(
        opacity: motion.opacity(enterCurve: enterCurve, exitCurve: exitCurve),
        child: moved,
      );
    };
  }

  /// 纯淡入淡出：无位移，适合提示条、分割区块、骨架屏与静态信息栏
  static StageTransitionBuilder fade({
    Curve enterCurve = Curves.easeOutCubic,
    Curve exitCurve = Curves.easeInCubic,
  }) {
    return (context, motion, child) => FadeTransition(
      opacity: motion.opacity(enterCurve: enterCurve, exitCurve: exitCurve),
      child: child,
    );
  }

  /// 淡入 + 克制轻缩放（无回弹）：适合网格卡片与弹窗内容
  static StageTransitionBuilder fadeScale({
    double begin = 0.94,
    double exitEnd = 0.96,
    Curve enterCurve = Curves.easeOutCubic,
    Curve exitCurve = Curves.easeInCubic,
  }) {
    return (context, motion, child) => FadeTransition(
      opacity: motion.opacity(enterCurve: enterCurve, exitCurve: exitCurve),
      child: ScaleTransition(
        scale: motion.scale(
          enterBegin: begin,
          exitEnd: exitEnd,
          enterCurve: enterCurve,
          exitCurve: exitCurve,
        ),
        child: child,
      ),
    );
  }

  /// 弹性弹出：压入带轻回弹（`easeOutBack`）、弹出与覆盖干脆收缩（`easeInCubic`）、回露柔和浮回（`easeOutCubic`）
  static StageTransitionBuilder popScale({
    double begin = 0.90,
    double exitEnd = 0.96,
  }) {
    return (context, motion, child) => FadeTransition(
      opacity: motion.opacity(
        enterCurve: Curves.easeOutCubic,
        exitCurve: Curves.easeInCubic,
      ),
      child: ScaleTransition(
        scale: motion.scale(
          enterBegin: begin,
          exitEnd: exitEnd,
          enterCurve: Curves.easeOutBack,
          exitCurve: Curves.easeInCubic,
          revealCurve: Curves.easeOutCubic,
        ),
        child: child,
      ),
    );
  }

  /// 向上轻浮：固定纵向淡入（不受路由横向影响、多域不过冲），适合分组设置卡与底部面板
  static StageTransitionBuilder slideUp({
    double dy = 0.04,
    Curve enterCurve = Curves.easeOutCubic,
    Curve exitCurve = Curves.easeInCubic,
  }) {
    return (context, motion, child) => FadeTransition(
      opacity: motion.opacity(enterCurve: enterCurve, exitCurve: exitCurve),
      child: SlideTransition(
        position: motion.slide(
          enterOffset: Offset(0, dy),
          enterCurve: enterCurve,
          exitCurve: exitCurve,
        ),
        child: child,
      ),
    );
  }

  /// 横向轻滑：固定横向淡入，适合侧栏与步骤页内容
  static StageTransitionBuilder slideHorizontal({
    double dx = 0.04,
    Curve enterCurve = Curves.easeOutCubic,
    Curve exitCurve = Curves.easeInCubic,
  }) {
    return (context, motion, child) => FadeTransition(
      opacity: motion.opacity(enterCurve: enterCurve, exitCurve: exitCurve),
      child: SlideTransition(
        position: motion.slide(
          enterOffset: Offset(dx, 0),
          enterCurve: enterCurve,
          exitCurve: exitCurve,
        ),
        child: child,
      ),
    );
  }
}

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

  const StageItem({
    super.key,
    required this.child,
    this.delayMs = 0,
    this.duration = const Duration(milliseconds: 200),
    this.offset = Offset.zero,
    this.exitOffset,
    this.scale = 1,
    this.curve = Curves.easeOutCubic,
    this.exitCurve = Curves.easeInCubic,
    this.animate = true,
    this.slot,
    this.followRouteDirection = false,
    this.onceKey,
    this.transitionBuilder,
  });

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

/// 将多条上层线性轴实时合成为单一 [Animation]，在 RenderObject 层直出、零 widget 重建
class _StageCompositeAnimation<T> extends Animation<T>
    with
        AnimationLazyListenerMixin,
        AnimationLocalListenersMixin,
        AnimationLocalStatusListenersMixin {
  _StageCompositeAnimation({
    required List<Listenable> sources,
    required Animation<double> statusDriver,
    required T Function() evaluate,
  }) : _merged = Listenable.merge(sources),
       _statusDriver = statusDriver,
       _evaluate = evaluate;

  final Listenable _merged;
  final Animation<double> _statusDriver;
  final T Function() _evaluate;

  @override
  void didStartListening() {
    _merged.addListener(notifyListeners);
    _statusDriver.addStatusListener(notifyStatusListeners);
  }

  @override
  void didStopListening() {
    _merged.removeListener(notifyListeners);
    _statusDriver.removeStatusListener(notifyStatusListeners);
  }

  @override
  AnimationStatus get status => _statusDriver.status;

  @override
  T get value => _evaluate();
}

class _StageItemState extends State<StageItem>
    with SingleTickerProviderStateMixin {
  // 独立模式状态
  AnimationController? _standaloneController;
  Timer? _standaloneTimer;

  // 舞台作用域模式状态
  bool _hasResolvedMode = false;
  bool _boundToScope = false;
  StageData? _boundData;
  List<_BoundStageLayer> _layers = const [];

  // 两种模式统一产出的 StageMotion，驱动默认与自定义过渡
  StageMotion? _motion;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncBinding();
  }

  @override
  void didUpdateWidget(covariant StageItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bindingChanged =
        oldWidget.slot != widget.slot || oldWidget.animate != widget.animate;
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

  /// 按当前最近 [StageScope] 与 [widget.slot] 决定走舞台链还是回落独立控制器
  void _syncBinding({bool forceRebind = false}) {
    final nextScope = widget.slot != null && widget.animate
        ? StageScope.maybeOf(context)
        : null;

    if (nextScope != null) {
      if (_hasResolvedMode &&
          _boundToScope &&
          _boundData == nextScope &&
          !forceRebind) {
        return;
      }
      _disposeStandalone();
      _disposeScopeBinding();
      _bindToScope(nextScope);
      _hasResolvedMode = true;
      return;
    }

    if (_hasResolvedMode && !_boundToScope && !forceRebind) {
      return;
    }
    _disposeScopeBinding();
    _disposeStandalone();
    _initStandalone();
    _hasResolvedMode = true;
  }

  void _bindToScope(StageData scopeData) {
    _boundToScope = true;
    _boundData = scopeData;
    final slot = widget.slot!;
    final chain = scopeData.toChain();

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
        slideDirection: node.slideOffset,
        exitDirection: node.coverExitOffset,
        slidePixels: node.slidePixels,
        exitPixels: node.coverExitPixels,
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
    for (final layer in _layers) {
      layer.dispose();
    }
    _layers = const [];
    _boundData = null;
    _boundToScope = false;
    _motion = null;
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
    bucket?.writeState(context, true, identifier: onceKey);

    if (widget.delayMs > 0) {
      _standaloneTimer = Timer(Duration(milliseconds: widget.delayMs), () {
        if (mounted) controller.forward();
      });
    } else {
      // 延迟到首帧布局完成后才播放：避免 shrinkWrap 列表中未布局的 item 触发 hasSize 断言
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) controller.forward();
      });
    }
  }

  void _disposeStandalone() {
    _standaloneTimer?.cancel();
    _standaloneTimer = null;
    _standaloneController?.dispose();
    _standaloneController = null;
    if (!_boundToScope) _motion = null;
  }

  Widget _buildDefaultTransition(StageMotion motion) {
    final enterCurve = widget.curve;
    final exitCurve = widget.exitCurve;

    Widget result = FadeTransition(
      opacity: motion.opacity(enterCurve: enterCurve, exitCurve: exitCurve),
      child: widget.child,
    );

    final hasExplicitOffset = widget.offset != Offset.zero;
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

    if (hasExplicitOffset || hasScopeOffset || hasExplicitExitOffset) {
      result = SlideTransition(
        position: motion.slide(
          enterOffset: hasExplicitOffset ? widget.offset : null,
          exitOffset: widget.exitOffset,
          followScopeDirection: widget.followRouteDirection,
          enterCurve: enterCurve,
          exitCurve: exitCurve,
        ),
        child: result,
      );
    }

    if (widget.scale != 1) {
      result = ScaleTransition(
        scale: motion.scale(
          enterBegin: widget.scale,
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
    return _buildDefaultTransition(motion);
  }
}
