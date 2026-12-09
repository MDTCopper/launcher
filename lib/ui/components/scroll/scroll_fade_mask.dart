import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// 滚动渐隐所在面底色作用域；为子树内的 [ScrollFadeMask] 自动提供边缘渐变色
///
/// 未注入时默认取 [AppColors.pageBackground]；卡片、侧栏或弹层等非页面底容器
/// 注入自身底色即可复用零离屏的边缘渐变条，传 [Colors.transparent] 则退回透明遮罩
class ScrollFadeSurface extends InheritedWidget {
  const ScrollFadeSurface({
    super.key,
    required this.color,
    required super.child,
  });

  final Color color;

  static Color? maybeColorOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<ScrollFadeSurface>()
        ?.color;
  }

  @override
  bool updateShouldNotify(covariant ScrollFadeSurface oldWidget) =>
      oldWidget.color != color;
}

/// 滚动渐变遮罩：内容滚动时在起始 / 结束端沿线淡化
///
/// 所在面为纯色时仅在两端绘制 [fadeSize] 厚的边缘渐变条，避免整视口离屏合成；
/// 若显式传 [Colors.transparent] 或无主题底色时，自动回退到 [ShaderMaskLayer]
class ScrollFadeMask extends StatefulWidget {
  final Widget child;
  final ScrollController controller;
  final Axis scrollDirection;

  /// 遮罩厚度：垂直方向是高度，水平方向是宽度
  final double fadeSize;

  /// 可选底色覆盖；不传时按 [ScrollFadeSurface] → [AppColors.pageBackground] 推导
  final Color? fadeColor;

  /// 遮罩厚度默认值
  static const double kDefaultFadeSize = 20;

  const ScrollFadeMask({
    super.key,
    required this.child,
    required this.controller,
    this.scrollDirection = Axis.vertical,
    this.fadeSize = kDefaultFadeSize,
    this.fadeColor,
  });

  @override
  State<StatefulWidget> createState() => _ScrollFadeMaskState();
}

class _ScrollFadeMaskState extends State<ScrollFadeMask>
    with WidgetsBindingObserver {
  bool showStartFade = false; // 起始端（顶部 / 左侧）
  bool showEndFade = false; // 结束端（底部 / 右侧）

  bool get _isVertical => widget.scrollDirection == Axis.vertical;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_updateFade);
    WidgetsBinding.instance.addObserver(this);
    _updateFade();
    // initState 时位置还没接上，帧后再算一次，否则首帧到边界那一端不淡化
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _updateFade();
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_updateFade);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    _updateFade();
  }

  @override
  void didUpdateWidget(covariant ScrollFadeMask oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_updateFade);
      widget.controller.addListener(_updateFade);
      _updateFade();
    }
  }

  void _updateFade() {
    if (!widget.controller.hasClients) return;
    final position = widget.controller.position;
    final showStart = position.pixels > 0;
    final showEnd = position.pixels < position.maxScrollExtent;
    if (showStart == showStartFade && showEnd == showEndFade) return;
    setState(() {
      showStartFade = showStart;
      showEndFade = showEnd;
    });
  }

  /// 两端淡化：起始端从全透明渐入，结束端渐出到全透明；只淡一端时另一段
  /// 全程不透明（渐变两端之外按端点色延伸），两端都淡化时中间是不透明段
  ///
  /// [stop] 是遮罩长度占主轴长度的比例，由渲染阶段按实际尺寸算出来
  LinearGradient _buildFadeGradient(double stop) {
    const opaque = Color(0xFF000000);
    const transparent = Color(0x00000000);

    // 两端都不淡化或遮罩厚度非正：给一段全不透明渐变，
    // 颜色数不少于 2 是 shader 的硬要求
    if ((!showStartFade && !showEndFade) || stop <= 0) {
      return const LinearGradient(colors: [opaque, opaque]);
    }

    // 每端只占 stop 这一段，剩下那段全不透明
    final stops = <double>[];
    final colors = <Color>[];

    if (showStartFade) {
      stops.addAll([0.0, stop]);
      colors.addAll([transparent, opaque]);
    }
    if (showEndFade) {
      stops.addAll([1 - stop, 1.0]);
      colors.addAll([opaque, transparent]);
    }
    return LinearGradient(
      begin: Alignment.topLeft,
      end: _isVertical ? Alignment.bottomLeft : Alignment.topRight,
      colors: colors,
      stops: stops,
    );
  }

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        widget.fadeColor ??
        ScrollFadeSurface.maybeColorOf(context) ??
        Theme.of(context).extension<AppColors>()?.pageBackground;

    if (effectiveColor != null && effectiveColor.a > 0) {
      return _buildEdgeOverlay(effectiveColor);
    }

    return _FadeMask(
      isVertical: _isVertical,
      fadeSize: widget.fadeSize,
      showStartFade: showStartFade,
      showEndFade: showEndFade,
      gradientBuilder: _buildFadeGradient,
      child: widget.child,
    );
  }

  /// 纯色面零离屏边缘渐变条：只覆盖起止端 [fadeSize] 像素，不触发整视口 saveLayer
  Widget _buildEdgeOverlay(Color surfaceColor) {
    if ((!showStartFade && !showEndFade) || widget.fadeSize <= 0) {
      return widget.child;
    }
    final transparent = surfaceColor.withAlpha(0);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        if (showStartFade)
          Positioned(
            top: 0,
            left: 0,
            right: _isVertical ? 0 : null,
            bottom: _isVertical ? null : 0,
            width: _isVertical ? null : widget.fadeSize,
            height: _isVertical ? widget.fadeSize : null,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: _isVertical
                        ? Alignment.bottomLeft
                        : Alignment.topRight,
                    colors: [surfaceColor, transparent],
                  ),
                ),
              ),
            ),
          ),
        if (showEndFade)
          Positioned(
            top: _isVertical ? null : 0,
            left: _isVertical ? 0 : null,
            right: 0,
            bottom: 0,
            width: _isVertical ? null : widget.fadeSize,
            height: _isVertical ? widget.fadeSize : null,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: _isVertical
                        ? Alignment.bottomLeft
                        : Alignment.topRight,
                    colors: [transparent, surfaceColor],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 遮罩外扩像素量：非整数 DPR 或亚像素排版下，ShaderMaskLayer 默认的非抗锯齿
/// drawRect(offset & size) 会把小数边界向内取整，导致子节点抗锯齿边缘 1px 漏出
/// 未被 dstIn 遮罩覆盖；外扩后配合 TileMode.clamp 即可把边缘像素一并归零
const double _kMaskBleed = 2.0;

class _FadeMask extends SingleChildRenderObjectWidget {
  final bool isVertical;
  final double fadeSize;
  final bool showStartFade;
  final bool showEndFade;
  final LinearGradient Function(double stop) gradientBuilder;

  const _FadeMask({
    required this.isVertical,
    required this.fadeSize,
    required this.showStartFade,
    required this.showEndFade,
    required this.gradientBuilder,
    required super.child,
  });

  @override
  _RenderFadeMask createRenderObject(BuildContext context) {
    return _RenderFadeMask(
      isVertical: isVertical,
      fadeSize: fadeSize,
      showStartFade: showStartFade,
      showEndFade: showEndFade,
      gradientBuilder: gradientBuilder,
    );
  }

  @override
  void updateRenderObject(BuildContext context, _RenderFadeMask renderObject) {
    renderObject
      ..isVertical = isVertical
      ..fadeSize = fadeSize
      ..showStartFade = showStartFade
      ..showEndFade = showEndFade
      ..gradientBuilder = gradientBuilder;
  }
}

class _RenderFadeMask extends RenderProxyBox {
  _RenderFadeMask({
    required bool isVertical,
    required double fadeSize,
    required bool showStartFade,
    required bool showEndFade,
    required LinearGradient Function(double stop) gradientBuilder,
  }) : _isVertical = isVertical,
       _fadeSize = fadeSize,
       _showStartFade = showStartFade,
       _showEndFade = showEndFade,
       _gradientBuilder = gradientBuilder;

  bool _isVertical;
  set isVertical(bool value) {
    if (_isVertical == value) return;
    _isVertical = value;
    markNeedsPaint();
  }

  double _fadeSize;
  set fadeSize(double value) {
    if (_fadeSize == value) return;
    _fadeSize = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  bool _showStartFade;
  set showStartFade(bool value) {
    if (_showStartFade == value) return;
    _showStartFade = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  bool _showEndFade;
  set showEndFade(bool value) {
    if (_showEndFade == value) return;
    _showEndFade = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  LinearGradient Function(double stop) _gradientBuilder;
  set gradientBuilder(LinearGradient Function(double stop) value) {
    if (_gradientBuilder == value) return;
    _gradientBuilder = value;
    markNeedsPaint();
  }

  @override
  ShaderMaskLayer? get layer => super.layer as ShaderMaskLayer?;

  @override
  bool get alwaysNeedsCompositing =>
      child != null && (_showStartFade || _showEndFade) && _fadeSize > 0;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) {
      layer = null;
      return;
    }
    if (size.isEmpty || (!_showStartFade && !_showEndFade) || _fadeSize <= 0) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    assert(needsCompositing);

    final mainAxisLength = _isVertical ? size.height : size.width;
    // 遮罩不能超过主轴一半，否则两端淡化会啃到中间
    final stop = (mainAxisLength > 0 && mainAxisLength.isFinite)
        ? (_fadeSize / mainAxisLength).clamp(0.0, 0.5)
        : 0.0;

    // maskRect 外扩 _kMaskBleed 后原点左上移了 _kMaskBleed，shaderRect 需对应右移
    final maskRect = (offset & size).inflate(_kMaskBleed);
    final shaderRect = Rect.fromLTWH(
      _kMaskBleed,
      _kMaskBleed,
      size.width,
      size.height,
    );

    layer ??= ShaderMaskLayer();
    layer!
      ..shader = _gradientBuilder(stop).createShader(shaderRect)
      ..maskRect = maskRect
      ..blendMode = BlendMode.dstIn;
    context.pushLayer(layer!, super.paint, offset);
    assert(() {
      layer!.debugCreator = debugCreator;
      return true;
    }());
  }
}
