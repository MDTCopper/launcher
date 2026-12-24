import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// 非桌面端（触屏）嵌套同轴滚动边界接力：
///
/// 当内层可滚动组件（如 `CuSingleChildScrollView` / `CuListView`）拖到顶/底边界、
/// 或甩动惯性撞到边界时，把未消费的越界位移与残余速度无缝转交给最近的同轴外层
/// [Scrollable]，解决「内嵌滚动滑到尽头后拖不动外层列表」的问题。
///
/// 兼容 `ClampingScrollPhysics`（`OverscrollNotification`）与
/// `BouncingScrollPhysics`（越界 `ScrollUpdateNotification`），并在外层也已到顶/底
/// 时不吞掉通知，保留外层 `RefreshIndicator` 或更外层接力的能力。
class NestedScrollHandoff extends StatefulWidget {
  const NestedScrollHandoff({
    super.key,
    required this.scrollDirection,
    required this.child,
  });

  final Axis scrollDirection;
  final Widget child;

  @override
  State<NestedScrollHandoff> createState() => _NestedScrollHandoffState();
}

class _NestedScrollHandoffState extends State<NestedScrollHandoff> {
  Drag? _parentDrag;

  ScrollableState? _findParentScrollable() {
    final parent = Scrollable.maybeOf(context, axis: widget.scrollDirection);
    if (parent == null) return null;
    final pos = parent.position;
    if (pos.maxScrollExtent <= pos.minScrollExtent) return null;
    return parent;
  }

  /// 外层在给定滚动增量方向（正值 = 增大 pixels，负值 = 减小 pixels）上是否还能继续滚
  bool _canParentScroll(ScrollPosition parentPos, double scrollDelta) {
    const eps = 0.5;
    if (scrollDelta > 0) {
      return parentPos.pixels < parentPos.maxScrollExtent - eps;
    }
    if (scrollDelta < 0) {
      return parentPos.pixels > parentPos.minScrollExtent + eps;
    }
    return false;
  }

  /// 内外层同轴但 `reverse` 不同（如 `AxisDirection.down` vs `AxisDirection.up`）时翻转符号
  double _directionSign(
    AxisDirection innerDirection,
    AxisDirection outerDirection,
  ) => innerDirection == outerDirection ? 1.0 : -1.0;

  void _forwardDragToParent(
    ScrollableState parent,
    DragUpdateDetails dragDetails,
    double outerScrollDelta,
  ) {
    final drag = _parentDrag ??= parent.position.drag(
      DragStartDetails(
        globalPosition: dragDetails.globalPosition,
        localPosition: dragDetails.localPosition,
        sourceTimeStamp: dragDetails.sourceTimeStamp,
      ),
      () => _parentDrag = null,
    );

    final primaryDelta = -outerScrollDelta;
    final delta = widget.scrollDirection == Axis.vertical
        ? Offset(0, primaryDelta)
        : Offset(primaryDelta, 0);
    drag.update(
      DragUpdateDetails(
        sourceTimeStamp: dragDetails.sourceTimeStamp,
        delta: delta,
        primaryDelta: primaryDelta,
        globalPosition: dragDetails.globalPosition,
        localPosition: dragDetails.localPosition,
      ),
    );
  }

  void _endParentDrag([DragEndDetails? details]) {
    final drag = _parentDrag;
    if (drag == null) return;
    _parentDrag = null;
    drag.end(details ?? DragEndDetails(primaryVelocity: 0.0));
  }

  void _cancelParentDrag() {
    final drag = _parentDrag;
    if (drag == null) return;
    _parentDrag = null;
    drag.cancel();
  }

  bool _onNotification(ScrollNotification notification) {
    // 仅处理直属内层滚动视图，避免拦截更深层或无关轴向的通知
    if (notification.depth != 0) return false;
    if (notification.metrics.axis != widget.scrollDirection) return false;

    if (notification is OverscrollNotification) {
      final parent = _findParentScrollable();
      if (parent == null) {
        _cancelParentDrag();
        return false;
      }

      final sign = _directionSign(
        notification.metrics.axisDirection,
        parent.position.axisDirection,
      );
      final dragDetails = notification.dragDetails;
      if (dragDetails != null && notification.overscroll != 0) {
        final outerDelta = notification.overscroll * sign;
        if (_parentDrag == null &&
            !_canParentScroll(parent.position, outerDelta)) {
          return false;
        }
        // 只把内层未消费的那一段 overscroll 交给外层，避免边界帧双倍位移
        _forwardDragToParent(parent, dragDetails, outerDelta);
        return true;
      }

      // 惯性甩动撞到内层边界：把残余速度接力给外层
      if (dragDetails == null &&
          notification.velocity != 0 &&
          _parentDrag == null) {
        final outerVelocity = notification.velocity * sign;
        if (!_canParentScroll(parent.position, outerVelocity)) {
          return false;
        }
        final primaryVelocity = -outerVelocity;
        final velocity = widget.scrollDirection == Axis.vertical
            ? Velocity(pixelsPerSecond: Offset(0, primaryVelocity))
            : Velocity(pixelsPerSecond: Offset(primaryVelocity, 0));
        final drag = parent.position.drag(DragStartDetails(), () {});
        drag.end(
          DragEndDetails(
            velocity: velocity,
            primaryVelocity: primaryVelocity,
          ),
        );
        return true;
      }
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      final dragDetails = notification.dragDetails;
      final scrollDelta = notification.scrollDelta;
      if (dragDetails != null && scrollDelta != null && scrollDelta != 0) {
        final metrics = notification.metrics;
        final isBouncingOverscroll =
            (metrics.pixels < metrics.minScrollExtent && scrollDelta < 0) ||
            (metrics.pixels > metrics.maxScrollExtent && scrollDelta > 0);
        if (isBouncingOverscroll) {
          final parent = _findParentScrollable();
          if (parent == null) {
            _cancelParentDrag();
            return false;
          }
          final sign = _directionSign(
            metrics.axisDirection,
            parent.position.axisDirection,
          );
          final outerDelta = scrollDelta * sign;
          if (_parentDrag != null ||
              _canParentScroll(parent.position, outerDelta)) {
            _forwardDragToParent(parent, dragDetails, outerDelta);
            return false;
          }
        }
      }

      // 用户反向拖动，内层重新开始正常滚动 → 结束外层接力
      if (_parentDrag != null && dragDetails != null) {
        _endParentDrag();
      }
      return false;
    }

    if (notification is ScrollEndNotification) {
      if (_parentDrag != null) {
        _endParentDrag(notification.dragDetails);
      }
      return false;
    }

    return false;
  }

  @override
  void dispose() {
    _cancelParentDrag();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _onNotification,
      child: widget.child,
    );
  }
}
