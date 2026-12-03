import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/widgets.dart';

import 'cu_guide_controller.dart';

/// 引导控制器作用域，让子树内的 [CuGuideTarget] 自动关联到外层 [CuGuideOverlay]
class CuGuideScope extends InheritedWidget {
  const CuGuideScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final CuGuideController controller;

  static CuGuideController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<CuGuideScope>()
        ?.controller;
  }

  @override
  bool updateShouldNotify(covariant CuGuideScope oldWidget) =>
      oldWidget.controller != controller;
}

/// 引导锚点包装：把子组件的实时布局位置注册给 [CuGuideController]，平时零渲染开销
class CuGuideTarget extends StatefulWidget {
  const CuGuideTarget({
    super.key,
    required this.id,
    required this.child,
    this.borderRadius = AppRadius.item,
    this.spotlightPadding = const EdgeInsets.all(6),
    this.controller,
  });

  /// 锚点标识，与 [CuGuideStep.targetIds] 对应
  final String id;

  final Widget child;

  /// 目标控件自身圆角，聚光灯会自动外扩形成同心圆角
  final double borderRadius;

  /// 聚光灯相对目标矩形的外扩留白
  final EdgeInsets spotlightPadding;

  /// 显式指定控制器；省略时自动取最近的 [CuGuideScope] 或全局单例
  final CuGuideController? controller;

  @override
  State<CuGuideTarget> createState() => _CuGuideTargetState();
}

class _CuGuideTargetState extends State<CuGuideTarget>
    implements CuGuideTargetHandle {
  CuGuideController? _boundController;
  String? _boundId;

  void _syncRegistration() {
    final nextController =
        widget.controller ??
        CuGuideScope.maybeOf(context) ??
        CuGuideController.instance;
    final nextId = widget.id;
    if (_boundController == nextController && _boundId == nextId) return;

    if (_boundController != null && _boundId != null) {
      _boundController!.unregisterTarget(_boundId!, this);
    }
    _boundController = nextController;
    _boundId = nextId;
    nextController.registerTarget(nextId, this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncRegistration();
  }

  @override
  void didUpdateWidget(covariant CuGuideTarget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id ||
        oldWidget.controller != widget.controller) {
      _syncRegistration();
    }
  }

  @override
  void dispose() {
    if (_boundController != null && _boundId != null) {
      _boundController!.unregisterTarget(_boundId!, this);
    }
    _boundController = null;
    _boundId = null;
    super.dispose();
  }

  @override
  bool get isMounted => mounted;

  @override
  CuGuideTargetMetrics? measureRelativeTo(RenderObject ancestor) {
    if (!mounted) return null;
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize) {
      return null;
    }
    final size = renderObject.size;
    if (size.isEmpty) return null;
    final topLeft = renderObject.localToGlobal(Offset.zero, ancestor: ancestor);
    return CuGuideTargetMetrics(
      rect: topLeft & size,
      borderRadius: widget.borderRadius,
      spotlightPadding: widget.spotlightPadding,
      context: context,
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
