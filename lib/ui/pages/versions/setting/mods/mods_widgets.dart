part of '../version_setting_page.dart';

/// 40×40 模组图标：内层圆角裁剪 + 前景描边，桌面悬停时高亮边框提示可点击直入多选
class _ModIconAvatar extends StatefulWidget {
  const _ModIconAvatar({
    required this.iconBytes,
    required this.enabled,
    required this.selectable,
    required this.selectionMode,
    this.onTap,
  });

  final Uint8List? iconBytes;
  final bool enabled;
  final bool selectable;
  final bool selectionMode;
  final VoidCallback? onTap;

  @override
  State<_ModIconAvatar> createState() => _ModIconAvatarState();
}

class _ModIconAvatarState extends State<_ModIconAvatar> {
  static const ColorFilter _grayscaleFilter = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0,
  ]);

  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final canInteract = widget.selectable && widget.onTap != null;
    final showHoverAccent = _hovered && canInteract && !widget.selectionMode;
    final iconBytes = widget.iconBytes;

    Widget graphic;
    if (iconBytes != null) {
      final image = Image.memory(
        iconBytes,
        width: _modIconSize,
        height: _modIconSize,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Icon(
          CuIcons.mod,
          size: 22,
          color: widget.enabled ? colors.itemSecondary : colors.itemHint,
        ),
      );
      graphic = widget.enabled
          ? image
          : ColorFiltered(colorFilter: _grayscaleFilter, child: image);
    } else {
      graphic = Icon(
        CuIcons.mod,
        size: 22,
        color: widget.enabled ? colors.itemSecondary : colors.itemHint,
      );
    }

    final borderWidth = showHoverAccent
        ? AppBorderWidth.emphasis
        : AppBorderWidth.hairline;
    final innerRadius = BorderRadius.circular(AppRadius.item - borderWidth);

    Widget box = Container(
      width: _modIconSize,
      height: _modIconSize,
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: showHoverAccent ? colors.interactive : colors.border,
          width: borderWidth,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: ClipRRect(borderRadius: innerRadius, child: graphic),
    );

    if (!canInteract) return box;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: box,
      ),
    );
  }
}

/// 桌面鼠标左键拖拽检测：移动超过阈值即触发 Windows 原生文件拖出，不干扰点击与触控滚动
class _ModDragOutDetector extends StatefulWidget {
  const _ModDragOutDetector({required this.onDragStart, required this.child});

  final ValueChanged<Offset> onDragStart;
  final Widget child;

  @override
  State<_ModDragOutDetector> createState() => _ModDragOutDetectorState();
}

class _ModDragOutDetectorState extends State<_ModDragOutDetector> {
  static const double _dragThreshold = 10;

  Offset? _downPosition;
  bool _triggered = false;

  void _onPointerDown(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.mouse) return;
    if ((event.buttons & kPrimaryButton) == 0) return;
    _downPosition = event.position;
    _triggered = false;
  }

  void _onPointerMove(PointerMoveEvent event) {
    final start = _downPosition;
    if (start == null || _triggered) return;
    if ((event.buttons & kPrimaryButton) == 0) {
      _reset();
      return;
    }
    if ((event.position - start).distance >= _dragThreshold) {
      _triggered = true;
      widget.onDragStart(event.position);
    }
  }

  void _reset() {
    _downPosition = null;
    _triggered = false;
  }

  @override
  Widget build(BuildContext context) {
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

/// 模组行图标尺寸：40×40
const double _modIconSize = 40;
