import 'dart:ui';

import 'package:copper_launcher/ui/dialog/resource_importer.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';

class DragFileField extends StatefulWidget {
  const DragFileField({
    super.key,
    required this.child,
    this.onDragEntered,
    this.onDragExited,
    this.onDragUpdated,
    this.onDragDone,
    this.enable = true,
    this.duration,
  });

  final Widget child;
  final OnDragCallback<DropEventDetails>? onDragEntered;
  final OnDragCallback<DropEventDetails>? onDragExited;
  final OnDragCallback<DropEventDetails>? onDragUpdated;
  final OnDragDoneCallback? onDragDone;
  final Duration? duration;
  final bool enable;

  @override
  State<StatefulWidget> createState() => _DragFileFieldState();
}

class _DragFileFieldState extends State<DragFileField> {
  OverlayEntry? _overlayEntry;
  final _filterKey = GlobalKey<_DragFileFilterState>();

  void _showDragFileFilter() {
    if (isImporting) return;
    _filterKey.currentState?.controller.forward();
    if (_overlayEntry != null) return;
    _overlayEntry = OverlayEntry(
      builder: (context) {
        return _DragFileFilter(key: _filterKey, duration: widget.duration);
      },
    );
    Overlay.of(context).insert(_overlayEntry!);
  }

  void _removeDragFileFilter() {
    _filterKey.currentState?.controller.reverse().then((_) {
      _overlayEntry?.remove();
      _overlayEntry = null;
    });
  }

  @override
  void dispose() {
    // 拖拽中切页时 overlay 挂在全局 Overlay 上，不主动摘掉会留一层全屏模糊
    _overlayEntry?.remove();
    _overlayEntry = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DropTarget(
      onDragEntered: (details) {
        _showDragFileFilter();
        widget.onDragEntered?.call(details);
      },
      onDragExited: (details) {
        _removeDragFileFilter();
        widget.onDragExited?.call(details);
      },
      onDragDone: widget.onDragDone,
      onDragUpdated: widget.onDragUpdated,
      child: widget.child,
    );
  }
}

class _DragFileFilter extends StatefulWidget {
  const _DragFileFilter({super.key, this.duration});

  final Duration? duration;

  @override
  State<StatefulWidget> createState() => _DragFileFilterState();
}

class _DragFileFilterState extends State<_DragFileFilter>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller;
  late final CurvedAnimation _opacityCurve;

  @override
  void initState() {
    super.initState();
    controller = AnimationController(
      vsync: this,
      duration: widget.duration ?? const Duration(milliseconds: 300),
    );
    _opacityCurve = CurvedAnimation(parent: controller, curve: Curves.ease);
    controller.forward();
  }

  @override
  void dispose() {
    _opacityCurve.dispose();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.primaryContainer;

    return FadeTransition(
      opacity: _opacityCurve,
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: 3,
          sigmaY: 3,
          tileMode: TileMode.mirror,
        ),
        child: Container(
          alignment: Alignment.center,
          color: color.withAlpha(85),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                CuIcons.download,
                size: 64,
                color: theme.colorScheme.onSurface,
              ),
              Text(
                (context.maybeL10n ?? AppL10n.current).dragImportTitle,
                style: theme.textTheme.displayLarge,
              ),
              Text(
                (context.maybeL10n ?? AppL10n.current).dragImportSubtitle,
                style: theme.textTheme.bodyLarge,
              ),
              Text(
                (context.maybeL10n ?? AppL10n.current).dragImportHint,
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
