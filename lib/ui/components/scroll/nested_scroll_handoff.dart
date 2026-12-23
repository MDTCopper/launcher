import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// 非桌面端（触屏）嵌套同轴滚动边界接力：
///
/// 当内层可滚动组件（如 `CuSingleChildScrollView` / `CuListView`）拖到顶/底边界、
/// 或甩动惯性撞到边界时，把未消费的越界位移与残余速度无缝转交给最近的同轴外层
/// [Scrollable]，解决「内嵌滚动滑到尽头后拖不动外层列表」的问题。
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
      if (parent == null) return false;

      final dragDetails = notification.dragDetails;
      if (dragDetails != null && notification.overscroll != 0) {
        final drag = _parentDrag ??= parent.position.drag(
          DragStartDetails(
            globalPosition: dragDetails.globalPosition,
            localPosition: dragDetails.localPosition,
            sourceTimeStamp: dragDetails.sourceTimeStamp,
          ),
          () => _parentDrag = null,
        );

        // 只把内层未消费的那一段 overscroll 交给外层，避免边界帧双倍位移
        final primaryDelta = -notification.overscroll;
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
        return true;
      }

      // 惯性甩动撞到内层边界：把残余速度接力给外层
      if (dragDetails == null &&
          notification.velocity != 0 &&
          _parentDrag == null) {
        final primaryVelocity = -notification.velocity;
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
      // 用户反向拖动，内层重新开始滚动 → 结束外层接力
      if (_parentDrag != null && notification.dragDetails != null) {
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
