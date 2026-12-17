import 'package:flutter/material.dart';

/// 可复用的展开 / 收起容器：高度 + 轻位移 + 交错透明度过渡，内容不重建
///
/// - 展开 280ms `easeOutCubic`，收起 200ms `easeInOutCubic`（平滑落定、不生硬）
/// - 展开时内容带 8px 轻度纵向滑入与交错淡入，收起时先柔和淡出再收合高度
/// - 收起动画结束后内容 [Offstage]：完全不参与布局 / 绘制，但 State 保留；
///   再次展开时输入框焦点、滚动位置等内部状态还在（child 始终是同一个实例）
/// - 过渡期间用 [ClipRect] + 高度因子裁剪，不改变 child 的布局宽度
class CuExpand extends StatefulWidget {
  const CuExpand({
    super.key,
    required this.expanded,
    required this.child,
    this.expandDuration = defaultExpandDuration,
    this.collapseDuration = defaultCollapseDuration,
    this.curve = Curves.easeOutCubic,
    this.collapseCurve = Curves.easeInOutCubic,
    this.alignment = Alignment.topCenter,
    this.slideOffset = 8.0,
  });

  static const Duration defaultExpandDuration = Duration(milliseconds: 280);
  static const Duration defaultCollapseDuration = Duration(milliseconds: 200);

  final bool expanded;
  final Widget child;
  final Duration expandDuration;
  final Duration collapseDuration;
  final Curve curve;
  final Curve collapseCurve;
  final AlignmentGeometry alignment;

  /// 展开时的轻度纵向位移距离（逻辑像素）；设为 0 可关闭位移
  final double slideOffset;

  @override
  State<StatefulWidget> createState() => _CuExpandState();
}

class _CuExpandState extends State<CuExpand>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _sizeCurve;
  late final CurvedAnimation _opacityCurve;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.expandDuration,
      reverseDuration: widget.collapseDuration,
      value: widget.expanded ? 1 : 0,
    )..addStatusListener(_onStatus);
    _sizeCurve = CurvedAnimation(
      parent: _controller,
      curve: widget.curve,
      reverseCurve: widget.collapseCurve,
    );
    _opacityCurve = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.15, 1.0, curve: Curves.easeOut),
      reverseCurve: const Interval(0.0, 0.75, curve: Curves.easeIn),
    );
  }

  @override
  void didUpdateWidget(covariant CuExpand oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expanded == oldWidget.expanded) return;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _controller.value = widget.expanded ? 1 : 0;
      return;
    }
    if (widget.expanded) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed &&
        status != AnimationStatus.dismissed) {
      return;
    }
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    _controller
      ..removeStatusListener(_onStatus)
      ..dispose();
    _sizeCurve.dispose();
    _opacityCurve.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 完全收起：不参与布局，也不被 offstage 之外的 finder 找到
    if (!widget.expanded && _controller.value == 0) {
      return Offstage(offstage: true, child: widget.child);
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final progress = _sizeCurve.value;
        final dy = -widget.slideOffset * (1.0 - progress);
        return ClipRect(
          child: Align(
            alignment: widget.alignment,
            heightFactor: progress,
            child: Opacity(
              opacity: _opacityCurve.value.clamp(0.0, 1.0),
              child: dy == 0
                  ? child
                  : Transform.translate(offset: Offset(0, dy), child: child),
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}
