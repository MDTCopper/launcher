import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// 桌面鼠标左键拖拽检测：移动超过阈值即触发原生文件拖出，不干扰点击与触控滚动
class FileDragOutDetector extends StatefulWidget {
  const FileDragOutDetector({
    super.key,
    required this.onDragStart,
    required this.child,
    this.enabled = true,
  });

  /// 达到拖拽阈值时回调，参数为 Flutter 逻辑像素坐标
  final FutureOr<void> Function(Offset globalPosition) onDragStart;

  /// 是否启用拖拽检测（非桌面支持平台可传 `false`）
  final bool enabled;

  final Widget child;

  @override
  State<FileDragOutDetector> createState() => _FileDragOutDetectorState();
}

class _FileDragOutDetectorState extends State<FileDragOutDetector> {
  static const double _dragThreshold = 10;

  Offset? _downPosition;
  bool _triggered = false;
  bool _dragging = false;

  void _onPointerDown(PointerDownEvent event) {
    if (!widget.enabled || _dragging) return;
    if (event.kind != PointerDeviceKind.mouse) return;
    if ((event.buttons & kPrimaryButton) == 0) return;
    _downPosition = event.position;
    _triggered = false;
  }

  void _onPointerMove(PointerMoveEvent event) {
    final start = _downPosition;
    if (!widget.enabled || start == null || _triggered || _dragging) return;
    if ((event.buttons & kPrimaryButton) == 0) {
      _reset();
      return;
    }
    if ((event.position - start).distance >= _dragThreshold) {
      _triggered = true;
      _dragging = true;
      Future.sync(() => widget.onDragStart(event.position)).whenComplete(() {
        if (mounted) {
          _dragging = false;
        }
      });
    }
  }

  void _reset() {
    _downPosition = null;
    _triggered = false;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: (_) => _reset(),
      onPointerCancel: (_) => _reset(),
      child: widget.child,
    );
  }
}
