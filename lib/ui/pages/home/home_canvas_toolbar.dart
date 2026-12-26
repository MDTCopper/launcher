import 'dart:async';

import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// 画布看板右侧工具栏的单个操作项
class HomeCanvasToolbarItem {
  const HomeCanvasToolbarItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;

  /// 点击回调；返回 Future（如弹出菜单）期间会暂停自动折叠，待关闭后恢复计时
  final FutureOr<void> Function(BuildContext buttonContext) onTap;
}

/// 画布看板右侧的可折叠编辑工具栏
///
/// - 默认折叠为单个铅笔编辑图标按钮（带悬停反馈）
/// - 点击后向左平滑展开既有编辑项（看板 / 布局 / 背景）
/// - 桌面端：鼠标移出展开区域后延迟自动折叠；期间重新移入会取消折叠
/// - 移动端：未按住展开区域时延迟自动折叠，且延迟比桌面端更长；按住期间不折叠
class HomeCanvasToolbar extends StatefulWidget {
  const HomeCanvasToolbar({
    super.key,
    required this.items,
    required this.expandHint,
    this.isMobile,
    this.desktopAutoCollapseDelay = defaultDesktopAutoCollapseDelay,
    this.mobileAutoCollapseDelay = defaultMobileAutoCollapseDelay,
  });

  static const Duration defaultDesktopAutoCollapseDelay = Duration(
    milliseconds: 1600,
  );
  static const Duration defaultMobileAutoCollapseDelay = Duration(
    milliseconds: 3500,
  );

  final List<HomeCanvasToolbarItem> items;
  final String expandHint;

  /// 可选平台覆盖；未传时按 [defaultTargetPlatform] 判定
  final bool? isMobile;

  /// 桌面端鼠标移出展开区域后的自动折叠延迟
  final Duration desktopAutoCollapseDelay;

  /// 移动端未按住展开区域时的自动折叠延迟
  final Duration mobileAutoCollapseDelay;

  @override
  State<HomeCanvasToolbar> createState() => _HomeCanvasToolbarState();
}

class _HomeCanvasToolbarState extends State<HomeCanvasToolbar> {
  bool _expanded = false;
  bool _isHovered = false;
  bool _triggerHovered = false;
  int _activePointers = 0;
  int _openMenuCount = 0;
  Timer? _collapseTimer;

  bool get _isMobile =>
      widget.isMobile ??
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Duration get _collapseDelay => _isMobile
      ? widget.mobileAutoCollapseDelay
      : widget.desktopAutoCollapseDelay;

  @override
  void dispose() {
    _cancelCollapseTimer();
    super.dispose();
  }

  void _cancelCollapseTimer() {
    _collapseTimer?.cancel();
    _collapseTimer = null;
  }

  void _scheduleCollapseIfNeeded() {
    _cancelCollapseTimer();
    if (!_expanded || _openMenuCount > 0 || _activePointers > 0) return;
    if (!_isMobile && _isHovered) return;
    _collapseTimer = Timer(_collapseDelay, _collapse);
  }

  void _expand() {
    if (_expanded) {
      _scheduleCollapseIfNeeded();
      return;
    }
    setState(() {
      _expanded = true;
      _triggerHovered = false;
    });
    _scheduleCollapseIfNeeded();
  }

  void _collapse() {
    _cancelCollapseTimer();
    if (!_expanded || !mounted) return;
    setState(() {
      _expanded = false;
      _triggerHovered = false;
    });
  }

  Future<void> _handleItemTap(
    HomeCanvasToolbarItem item,
    BuildContext buttonContext,
  ) async {
    _cancelCollapseTimer();
    _openMenuCount++;
    try {
      await item.onTap(buttonContext);
    } finally {
      if (_openMenuCount > 0) _openMenuCount--;
      if (mounted) {
        _scheduleCollapseIfNeeded();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        _activePointers++;
        _cancelCollapseTimer();
      },
      onPointerUp: (_) {
        if (_activePointers > 0) _activePointers--;
        if (_activePointers == 0) _scheduleCollapseIfNeeded();
      },
      onPointerCancel: (_) {
        if (_activePointers > 0) _activePointers--;
        if (_activePointers == 0) _scheduleCollapseIfNeeded();
      },
      child: MouseRegion(
        onEnter: (_) {
          _isHovered = true;
          if (!_isMobile) _cancelCollapseTimer();
        },
        onExit: (_) {
          _isHovered = false;
          if (!_isMobile) _scheduleCollapseIfNeeded();
        },
        child: CuFrostedPanel(
          style: CuFrostedStyle.subtle,
          borderRadius: AppRadius.itemShape,
          blur: AppBlur.subtle,
          padding: const EdgeInsets.all(AppSpacing.tight),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.centerRight,
            clipBehavior: Clip.hardEdge,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              layoutBuilder: (currentChild, previousChildren) => Stack(
                alignment: Alignment.centerRight,
                children: [
                  ...previousChildren,
                  if (currentChild != null) currentChild,
                ],
              ),
              child: _expanded
                  ? _buildExpandedRow(context)
                  : _buildCollapsedTrigger(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCollapsedTrigger(BuildContext context) {
    final colors = AppColors.of(context);
    final button = MouseRegion(
      onEnter: (_) {
        if (!_triggerHovered) setState(() => _triggerHovered = true);
      },
      onExit: (_) {
        if (_triggerHovered) setState(() => _triggerHovered = false);
      },
      child: CuPressable(
        key: const ValueKey('home-canvas-toolbar-trigger'),
        onTap: _expand,
        borderRadius: AppRadius.controlShape,
        hoverBase: colors.frostedSubtleBackground,
        padding: const EdgeInsets.all(AppSpacing.tight),
        child: SizedBox.square(
          dimension: AppControlHeight.compact - AppSpacing.tight * 2,
          child: Center(
            child: Icon(
              CuIcons.edit,
              size: AppIconSize.inline,
              color: _triggerHovered
                  ? colors.itemPrimary
                  : colors.itemSecondary,
            ),
          ),
        ),
      ),
    );
    if (widget.expandHint.isEmpty) {
      return KeyedSubtree(
        key: const ValueKey('home-canvas-toolbar-collapsed'),
        child: button,
      );
    }
    return HintLayer(
      key: const ValueKey('home-canvas-toolbar-collapsed'),
      hint: widget.expandHint,
      child: button,
    );
  }

  Widget _buildExpandedRow(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final children = <Widget>[];
    for (var i = 0; i < widget.items.length; i++) {
      if (i > 0) {
        children.add(
          Container(
            width: AppBorderWidth.hairline,
            height: AppSpacing.group,
            margin: const EdgeInsets.symmetric(horizontal: AppSpacing.inline),
            color: colors.border,
          ),
        );
      }
      final item = widget.items[i];
      children.add(
        Builder(
          builder: (buttonContext) => CuPressable(
            onTap: () => unawaited(_handleItemTap(item, buttonContext)),
            borderRadius: AppRadius.controlShape,
            hoverBase: colors.frostedSubtleBackground,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.related,
              vertical: AppSpacing.tight,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.tight,
              children: [
                Icon(
                  item.icon,
                  size: AppIconSize.inline,
                  color: colors.itemSecondary,
                ),
                Text(
                  item.label,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.itemSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Row(
      key: const ValueKey('home-canvas-toolbar-expanded'),
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }
}
