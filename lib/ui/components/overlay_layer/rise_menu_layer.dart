import 'dart:async';
import 'dart:math' as math;

import 'package:copper_launcher/ui/components/animation/appear_item.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/feature/feature_curve.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

import 'popup_overlay.dart';

/// 上展菜单的一个条目
class RiseMenuItem {
  const RiseMenuItem({
    required this.label,
    required this.icon,
    this.selected = false,
  });

  final String label;
  final IconData icon;

  /// 是否为当前所在页，是就把整行高亮
  final bool selected;
}

/// 上展菜单控制器
///
/// 关联到 [RiseMenuLayer]，只负责打开；收起由菜单自己接管，
/// 点条目、点菜单外或按 Esc 都会收起
class RiseMenuController {
  _RiseMenuLayerState? _state;

  /// 菜单当前是否展开
  bool get isShowing => _state?._isShowing ?? false;

  void _attach(_RiseMenuLayerState state) => _state = state;
  void _detach() => _state = null;

  /// 从锚点上方展开菜单
  void open() => _state?._open();
}

/// 上展菜单：锚定在触发控件上方、向上生长展开的浮层菜单
///
/// 底部浮球专用，与右键菜单 ContextMenu 是两套形态，但定位、点外面关闭、
/// 锚点移动自动关闭这些能力直接复用 [PopupOverlay]：
/// - 定位：面板底边贴在锚点上方 [AppSpacing.related] 处，水平以锚点为中心并夹在安全区内
/// - 展开：从底边中点向上放大，位移只有几像素，淡入与缩放同步
/// - 收起：跟展开同一时间线反向播放，回到锚点
/// - 条目：磨砂面板 + 圆角，图标与文字，当前页高亮，逐行错开淡入
///
/// 窄屏时面板宽度按窗口收，条目数在竖屏最小窗口内不会溢出
class RiseMenuLayer extends StatefulWidget {
  const RiseMenuLayer({
    super.key,
    required this.controller,
    required this.child,
    required this.items,
    required this.onSelected,
    this.maxWidth = 220,
  });

  /// 打开与状态查询入口
  final RiseMenuController controller;

  /// 锚点组件，菜单在它上方展开
  final Widget child;

  final List<RiseMenuItem> items;

  /// 选中条目回调，收参为 [items] 下标
  final ValueChanged<int> onSelected;

  /// 面板最大宽度，窄屏按窗口宽度收
  final double maxWidth;

  /// 菜单面板：只在展开时存在于浮层里，定位与尺寸断言可以找它
  static const Key panelKey = ValueKey('riseMenuPanel');

  @override
  State<RiseMenuLayer> createState() => _RiseMenuLayerState();
}

class _RiseMenuLayerState extends State<RiseMenuLayer> {
  /// 展开时长与 [PopupOverlay] 共用，收起走同一条时间线反向
  static const _openDuration = Duration(milliseconds: 220);

  /// 条目错开量：逐行 22ms，整串在 100ms 内出齐
  static const _entryStagger = 22;
  static const _entryDuration = Duration(milliseconds: 180);

  static const _screenPadding = EdgeInsets.all(AppSpacing.related);

  /// 面板底部与锚点顶部的间隙
  static const _anchorGap = AppSpacing.related;

  late final PopupOverlayController _overlay = PopupOverlayController();

  /// 是否正在播放退场动画
  ///
  /// 退场这 220ms 里球还要能被再次点开，浮层就不能再吞掉锚点上的点击
  bool _closing = false;

  bool get _isShowing => _overlay.isShowing;

  @override
  void initState() {
    super.initState();
    widget.controller._attach(this);
  }

  @override
  void didUpdateWidget(covariant RiseMenuLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller._detach();
      widget.controller._attach(this);
    }
  }

  @override
  void dispose() {
    widget.controller._detach();
    super.dispose();
  }

  void _open() {
    if (_closing) setState(() => _closing = false);
    _overlay.open();
  }

  Future<void> _dismiss() => _overlay.dismiss();

  void _handleDismissStart() {
    if (_closing) return;
    setState(() => _closing = true);
  }

  void _handleClosed() {
    if (!_closing) return;
    setState(() => _closing = false);
  }

  /// 选中后先收回菜单，再切页；收回不等动画结束，页切换与收起同时发生
  void _select(int index) {
    unawaited(_dismiss());
    widget.onSelected(index);
  }

  /// 面板宽度：不超过 [RiseMenuLayer.maxWidth]，窄屏留出两侧安全边距
  double _panelWidth(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    return math.min(widget.maxWidth, screenWidth - _screenPadding.horizontal);
  }

  @override
  Widget build(BuildContext context) {
    return PopupOverlay(
      controller: _overlay,
      positionDelegate: const _AboveAnchorPositionDelegate(gap: _anchorGap),
      animation: _buildRiseAnimation,
      animationDuration: _openDuration,
      // 菜单外按下即关闭并吞掉这次点击，避免顺手触发下面的页面；
      // 退场中不吞点击，球才能立刻被重新点开
      consumeTapOutside: !_closing,
      dismissOnAnchorTap: !_closing,
      onDismissStart: _handleDismissStart,
      onClose: _handleClosed,
      screenPadding: _screenPadding,
      overlayChildBuilder: (context, anchorRect) => _buildPanel(context),
      child: widget.child,
    );
  }

  /// 上展动画：底边中点固定，向上放大 + 少量上移 + 淡入
  ///
  /// 缩放必须挂在 [AnimatedBuilder] 上逐帧算；浮层只会在定位变化时重建外层，
  /// 直接把 animation.value 算进 build 结果会停在首帧的 0.88 不动。
  /// 这里不新建 [CurvedAnimation]，避免每帧往浮层控制器上挂监听
  static Widget _buildRiseAnimation(
    BuildContext context,
    Animation<double> animation,
    Widget child,
    PopupOverlayPlacement? placement,
  ) {
    return FadeTransition(
      opacity: animation,
      child: AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, child) {
          final progress = Curves.easeOutBack
              .transform(animation.value)
              .clamp(0.0, 1.04);
          return Transform.translate(
            offset: Offset(0, (1 - animation.value) * AppSpacing.related),
            child: Transform.scale(
              scale: 0.88 + 0.12 * progress,
              alignment: Alignment.bottomCenter,
              child: child,
            ),
          );
        },
      ),
    );
  }

  Widget _buildPanel(BuildContext context) {
    return SizedBox(
      width: _panelWidth(context),
      child: CuFrostedPanel(
        key: RiseMenuLayer.panelKey,
        style: CuFrostedStyle.standard,
        borderRadius: AppRadius.panelShape,
        padding: const EdgeInsets.all(AppSpacing.tight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var index = 0; index < widget.items.length; index++)
              _buildEntry(context, widget.items[index], index),
          ],
        ),
      ),
    );
  }

  Widget _buildEntry(BuildContext context, RiseMenuItem item, int index) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final foreground = item.selected ? colors.accentText : colors.itemSecondary;

    final Widget entry = CuPressable(
      onTap: () => _select(index),
      selected: item.selected,
      selectedColor: colors.selectedBackground,
      borderRadius: AppRadius.itemShape,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.related),
      child: SizedBox(
        height: AppControlHeight.standard,
        child: Row(
          spacing: AppSpacing.related,
          children: [
            Icon(item.icon, size: AppIconSize.item, color: foreground),
            Expanded(
              child: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium?.copyWith(
                  color: item.selected ? colors.accentText : colors.itemPrimary,
                  fontWeight: item.selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return AppearItem(
      delayMs: index * _entryStagger,
      duration: _entryDuration,
      offset: const Offset(0, 0.22),
      curve: FeatureCurves.reboundIn,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.inline),
        child: Semantics(selected: item.selected, child: entry),
      ),
    );
  }
}

/// 位置策略：面板底边贴在锚点上方，水平居中于锚点
///
/// 锚点贴边时只做水平夹取，不左右翻转；上方放不下时压到安全区顶部，
/// 保证在竖屏最小窗口里仍能完整看到菜单
class _AboveAnchorPositionDelegate extends PopupOverlayPositionDelegate {
  const _AboveAnchorPositionDelegate({required this.gap});

  final double gap;

  @override
  Offset getPosition({
    required Rect anchorRect,
    required Offset? position,
    required Size overlaySize,
    required Size childSize,
    required EdgeInsets padding,
  }) {
    final maxLeft = math.max(
      padding.left,
      overlaySize.width - padding.right - childSize.width,
    );
    final maxTop = math.max(
      padding.top,
      overlaySize.height - padding.bottom - childSize.height,
    );
    final left = (anchorRect.center.dx - childSize.width / 2)
        .clamp(padding.left, maxLeft)
        .toDouble();
    final top = (anchorRect.top - childSize.height - gap)
        .clamp(padding.top, maxTop)
        .toDouble();
    return Offset(left, top);
  }

  @override
  bool shouldReposition(PopupOverlayPositionDelegate oldDelegate) =>
      oldDelegate is! _AboveAnchorPositionDelegate || oldDelegate.gap != gap;
}
