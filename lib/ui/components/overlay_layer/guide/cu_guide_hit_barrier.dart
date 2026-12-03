import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// 引导遮罩命中屏障：按需放行镂空区域点击，拦截其余区域以防误触与系统提示音
class CuGuideHitBarrier extends SingleChildRenderObjectWidget {
  const CuGuideHitBarrier({
    super.key,
    required this.holeRect,
    required this.allowTargetInteraction,
    required this.passThroughAll,
    required super.child,
  });

  /// 镂空矩形，浮层局部坐标
  final Rect? holeRect;

  /// 实操步下镂空内放行真实交互
  final bool allowTargetInteraction;

  /// 无暗罩模式下全屏放行，不阻塞页面操作
  final bool passThroughAll;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderGuideHitBarrier(
      holeRect: holeRect,
      allowTargetInteraction: allowTargetInteraction,
      passThroughAll: passThroughAll,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) {
    final barrier = renderObject as _RenderGuideHitBarrier;
    barrier
      ..holeRect = holeRect
      ..allowTargetInteraction = allowTargetInteraction
      ..passThroughAll = passThroughAll;
  }
}

class _RenderGuideHitBarrier extends RenderProxyBox {
  _RenderGuideHitBarrier({
    required this.holeRect,
    required this.allowTargetInteraction,
    required this.passThroughAll,
  });

  Rect? holeRect;
  bool allowTargetInteraction;
  bool passThroughAll;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (passThroughAll) return false;
    final hole = holeRect;
    if (allowTargetInteraction && hole != null && hole.contains(position)) {
      return false;
    }
    return super.hitTest(result, position: position);
  }
}
