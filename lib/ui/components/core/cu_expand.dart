import 'package:flutter/material.dart';

/// 可复用的展开 / 收起容器：高度 + 透明度过渡，内容不重建
///
/// - 展开 240ms `easeOutCubic`，收起 160ms（收起更快，收起来不拖沓）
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
    this.collapseCurve = Curves.easeInCubic,
    this.alignment = Alignment.topCenter,
  });

  static const Duration defaultExpandDuration = Duration(milliseconds: 240);
  static const Duration defaultCollapseDuration = Duration(milliseconds: 160);

  final bool expanded;
  final Widget child;
  final Duration expandDuration;
  final Duration collapseDuration;
  final Curve curve;
  final Curve collapseCurve;
  final AlignmentGeometry alignment;

  @override
  State<StatefulWidget> createState() => _CuExpandState();
}

class _CuExpandState extends State<CuExpand>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curve;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.expandDuration,
      reverseDuration: widget.collapseDuration,
      value: widget.expanded ? 1 : 0,
    )..addStatusListener(_onStatus);
    _curve = CurvedAnimation(
      parent: _controller,
      curve: widget.curve,
      reverseCurve: widget.collapseCurve,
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
    _curve.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 完全收起：不参与布局，也不被 offstage 之外的 finder 找到
    if (!widget.expanded && _controller.value == 0) {
      return Offstage(offstage: true, child: widget.child);
    }
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, child) => ClipRect(
        child: Align(
          alignment: widget.alignment,
          heightFactor: _curve.value,
          child: FadeTransition(opacity: _curve, child: child),
        ),
      ),
      child: widget.child,
    );
  }
}
