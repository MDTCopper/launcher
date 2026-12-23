import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/core/cu_stable_text.dart';
import 'package:flutter/material.dart';

class CuTabBar extends StatefulWidget {
  const CuTabBar({
    super.key,
    required this.tabs,
    required this.value,
    required this.onTap,
    this.trailing,
    this.disabledTabs = const <int>{},
  });

  final List<String> tabs;
  final int value;
  final ValueChanged<int> onTap;

  /// 右侧附加内容（比如计数、刷新按钮）
  final Widget? trailing;

  /// 禁用的标签下标：禁用项不响应点击，也没有悬停 / 按下 / 水波
  final Set<int> disabledTabs;

  @override
  State<CuTabBar> createState() => _CuTabBarState();
}

class _CuTabBarState extends State<CuTabBar> {
  /// 每个标签文字块的 key：横线按它的实际矩形定位
  final List<GlobalKey> _labelKeys = [];
  final GlobalKey _rowKey = GlobalKey();

  /// 横线目标矩形（相对标签行）
  Rect? _indicator;
  bool _measureScheduled = false;

  @override
  void initState() {
    super.initState();
    _syncKeys();
    _scheduleMeasure();
  }

  @override
  void didUpdateWidget(covariant CuTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tabs != oldWidget.tabs || widget.value != oldWidget.value) {
      _syncKeys();
      _scheduleMeasure();
    }
  }

  void _syncKeys() {
    while (_labelKeys.length < widget.tabs.length) {
      _labelKeys.add(GlobalKey());
    }
    if (_labelKeys.length > widget.tabs.length) {
      _labelKeys.removeRange(widget.tabs.length, _labelKeys.length);
    }
  }

  /// 布局完成后量一次；文字宽度稳定，只在切页或标签变化时重量
  void _scheduleMeasure() {
    if (_measureScheduled) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      if (mounted) _measure();
    });
  }

  void _measure() {
    if (widget.tabs.isEmpty) return;
    final rowBox = _rowKey.currentContext?.findRenderObject();
    if (rowBox is! RenderBox) return;
    final index = widget.value.clamp(0, widget.tabs.length - 1);
    final labelBox = _labelKeys[index].currentContext?.findRenderObject();
    if (labelBox is! RenderBox) return;
    final rect =
        labelBox.localToGlobal(Offset.zero, ancestor: rowBox) & labelBox.size;
    if (_indicator == rect) return;
    setState(() => _indicator = rect);
  }

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    _scheduleMeasure();
    return Stack(
      children: [
        // 整条底边线：选中项下方再压一道强调色
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(height: 1, color: skin.border),
        ),
        Row(
          key: _rowKey,
          children: [
            for (var i = 0; i < widget.tabs.length; i++)
              _TabItem(
                labelKey: _labelKeys[i],
                label: widget.tabs[i],
                selected: i == widget.value,
                onTap: widget.disabledTabs.contains(i)
                    ? null
                    : () => widget.onTap(i),
              ),
            const Spacer(),
            if (widget.trailing != null)
              Padding(
                padding: const EdgeInsets.only(bottom: CuSpace.xs),
                child: widget.trailing!,
              ),
            const SizedBox(width: CuSpace.md),
          ],
        ),
        if (_indicator != null)
          AnimatedPositioned(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            left: _indicator!.left,
            width: _indicator!.width,
            bottom: 0,
            height: 2,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: skin.accent,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ),
      ],
    );
  }
}

class _TabItem extends StatefulWidget {
  const _TabItem({
    required this.labelKey,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final GlobalKey labelKey;
  final String label;
  final bool selected;

  /// 为空 = 禁用：不响应点击，也没有悬停 / 按下 / 水波
  final VoidCallback? onTap;

  @override
  State<_TabItem> createState() => _TabItemState();
}

class _TabItemState extends State<_TabItem> with TickerProviderStateMixin {
  /// 悬停 / 按下叠层的插值进度：与 CuPressable 同口径（120 / 90ms，只变色不缩放）
  late final AnimationController _hover = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 120),
  );
  late final AnimationController _press = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 90),
  );

  bool _hovered = false;
  bool _pressed = false;

  bool get _enabled => widget.onTap != null;

  @override
  void didUpdateWidget(covariant _TabItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_enabled) return;
    _hovered = false;
    _pressed = false;
    _hover.stop();
    _press.stop();
    _hover.value = 0;
    _press.value = 0;
  }

  @override
  void dispose() {
    _hover.dispose();
    _press.dispose();
    super.dispose();
  }

  void _setHovered(bool value) {
    if (!_enabled || _hovered == value) return;
    setState(() => _hovered = value);
    if (value) {
      _hover.forward();
    } else {
      _hover.reverse();
    }
  }

  void _setPressed(bool value) {
    if (!_enabled || _pressed == value) return;
    setState(() => _pressed = value);
    if (value) {
      _press.forward();
    } else {
      _press.reverse();
    }
  }

  /// 叠层画在内容之下、底色之上；alpha 只动画自己这一层，底色不会跟着忽明忽暗
  Widget _overlay(Color color, double t) {
    final alpha = (color.a * t).clamp(0.0, 1.0);
    if (alpha <= 0) return const SizedBox.shrink();
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color.withAlpha((alpha * 255).round()),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final enabled = _enabled;
    // 可用标签（含选中态）均保留柔和悬停/按压叠层与水波；禁用态一律不响应
    final hoverColor = skin.hoverOn(skin.page);
    final pressColor = skin.pressedOn(skin.page);

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: enabled ? (_) => _setHovered(true) : null,
      onExit: enabled ? (_) => _setHovered(false) : null,
      // 裁到标签自身矩形：水波不会溢到相邻标签，也不会盖住整条栏上的下划线
      child: ClipRect(
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: widget.onTap,
            onTapDown: enabled ? (_) => _setPressed(true) : null,
            onTapUp: enabled ? (_) => _setPressed(false) : null,
            onTapCancel: enabled ? () => _setPressed(false) : null,
            hoverColor: Colors.transparent,
            highlightColor: Colors.transparent,
            focusColor: Colors.transparent,
            splashColor: enabled ? skin.splash : Colors.transparent,
            child: AnimatedBuilder(
              animation: Listenable.merge([_hover, _press]),
              builder: (context, child) {
                return Stack(
                  fit: StackFit.passthrough,
                  children: [
                    if (enabled)
                      Positioned.fill(
                        child: _overlay(hoverColor, _hover.value),
                      ),
                    if (enabled)
                      Positioned.fill(
                        child: _overlay(pressColor, _press.value),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: CuSpace.sm,
                        vertical: CuSpace.sm,
                      ),
                      // IntrinsicWidth：按文字宽度定宽，横线才能贴着文字
                      child: IntrinsicWidth(
                        key: widget.labelKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: CuSpace.sm,
                          children: [
                            CuStableText(
                              widget.label,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              style: CuType.item.copyWith(
                                color: widget.selected
                                    ? skin.textPrimary
                                    : skin.textSecondary,
                                fontWeight: widget.selected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                            // 给滑动横线留出位置；横线本体在整条标签栏上画
                            const SizedBox(height: 2),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

