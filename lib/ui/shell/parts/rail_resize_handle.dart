import 'dart:async';
import 'dart:math' as math;

import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/util/io/os.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// 侧栏宽度的三档与吸附阈值
///
/// 折叠档 = 只剩图标（与侧栏的 `collapseWidth` 默认值一致），
/// 展开档 = 常规 140 / 宽展开 280；松手时 < [foldThreshold] 吸附折叠、
/// < [expandThreshold] 吸附 [normal]、否则吸附 [wide]
abstract final class RailWidths {
  static const double folded = 56;
  static const double normal = 140;
  static const double wide = 280;

  static const double foldThreshold = 90;
  static const double expandThreshold = 180;
}

/// 交互状态机
enum _RailResizePhase {
  /// 鼠标不在热区
  idle,

  /// 鼠标进了热区，光标还是普通箭头，正在等 [RailResizeHandle.armDelay]
  hover,

  /// 悬停够久：光标变 resizeColumn、薄条浮出
  armed,

  /// 按住 / 长按后正在拖宽
  dragging,
}

/// 薄条常态：1px 厚、40px 长；拖动时 3px 厚、120px 长
const double _barThin = AppBorderWidth.hairline;
const double _barThick = 3;
const double _barShort = 40;
const double _barLong = 120;

/// 薄条由细变粗、由短变长的过渡
const Duration _barMorphDuration = Duration(milliseconds: 180);

/// 薄条淡入淡出
const Duration _barFadeDuration = Duration(milliseconds: 120);

/// 折叠提示遮罩渐显
const Duration _maskFadeDuration = Duration(milliseconds: 140);

/// 按住多久进入拖拽（鼠标；触摸走系统的 [kLongPressTimeout]）
const Duration _mouseHoldDelay = Duration(milliseconds: 300);

/// 悬停 / 按住期间允许的抖动：超过就不认（鼠标精确、触摸宽一点）
const double _mouseSlop = 8;
const double _touchSlop = 18;

/// 桌面命中区骑在边界上（左右各 4px）；手机没有 hover，往侧栏内侧放宽到 32px
const double _desktopHotZoneWidth = 8;
const double _touchHotZoneWidth = 32;

const String _dragHint = '拖动调整侧边栏';
const String _foldHint = '松开后将折叠侧边栏';

/// 侧栏右边界的拖拽调宽把手（替代原来的折叠按钮）
///
/// 交互：
/// - 鼠标进热区（`hover`）光标不变，等 [armDelay] 后进 `armed`：光标变
///   [SystemMouseCursors.resizeColumn]，侧栏右边界垂直居中浮出 1×40 的薄条
/// - 在 `armed` 下按住即拖；或按住 [armDelay] 不动也进 `dragging`：
///   薄条 180ms 长到 3×120、颜色转 [AppColors.interactive]，宽度跟随鼠标
/// - 拖到 [RailWidths.foldThreshold] 以下盖一层提示遮罩，松手吸附 56 / 140 / 280
///
/// 薄条、提示、遮罩都画在**浮层**（[OverlayPortal]）里而不是侧栏自己的盒子：
/// 薄条要骑在侧栏与内容区的接缝上、提示要落在侧栏右侧的内容区，
/// 这两处都在侧栏布局盒之外，画在侧栏里会被后绘制的内容区整个盖住。
/// 命中区同理，放在浮层里才真正骑在边界左右两侧。
class RailResizeHandle extends StatefulWidget {
  /// 当前侧栏宽度（拖动中每帧跟着变，作为下一次拖拽的起点）
  final double width;

  /// 折叠档宽度
  final double foldedWidth;

  /// 展开档宽度
  final double normalWidth;

  /// 宽展开档宽度
  final double wideWidth;

  /// 悬停多久进 `armed`（光标变化 + 薄条浮出）
  final Duration armDelay;

  /// 拖动中实时宽度
  final ValueChanged<double> onWidthPreview;

  /// 松手吸附后的宽度（[RailWidths.folded] 即折叠）
  final ValueChanged<double> onSettled;

  const RailResizeHandle({
    super.key,
    required this.width,
    this.foldedWidth = RailWidths.folded,
    this.normalWidth = RailWidths.normal,
    this.wideWidth = RailWidths.wide,
    this.armDelay = const Duration(milliseconds: 300),
    required this.onWidthPreview,
    required this.onSettled,
  });

  @override
  State<RailResizeHandle> createState() => _RailResizeHandleState();
}

class _RailResizeHandleState extends State<RailResizeHandle> {
  /// 常驻浮层：显示 / 隐藏只切内容，免得拖动中反复插拔 OverlayEntry
  final OverlayPortalController _overlay = OverlayPortalController();

  _RailResizePhase _phase = _RailResizePhase.idle;

  /// 悬停计时
  Timer? _armTimer;

  /// 按住计时（鼠标 300ms / 触摸系统长按时长）
  Timer? _holdTimer;

  Offset _downPosition = Offset.zero;
  double _holdSlop = _mouseSlop;
  double _dragStartX = 0;
  double _dragStartWidth = 0;
  double _previewWidth = 0;

  /// 松手是否会吸附回折叠档（拖拽起点本来就在折叠档时不提示，没什么可折叠的）
  bool _willFold = false;

  bool get _dragging => _phase == _RailResizePhase.dragging;

  @override
  void initState() {
    super.initState();
    _overlay.show();
  }

  @override
  void dispose() {
    _armTimer?.cancel();
    _holdTimer?.cancel();
    super.dispose();
  }

  // ── 状态机 ──

  void _onHoverEnter(PointerEnterEvent event) {
    if (_dragging || _phase == _RailResizePhase.armed) return;
    setState(() => _phase = _RailResizePhase.hover);
    _armTimer?.cancel();
    _armTimer = Timer(widget.armDelay, () {
      if (!mounted || _dragging || _phase == _RailResizePhase.idle) return;
      setState(() => _phase = _RailResizePhase.armed);
    });
  }

  void _onHoverExit(PointerExitEvent event) {
    // 拖拽中移到别处（尤其拖到宽度上下限）不打断
    if (_dragging) return;
    _armTimer?.cancel();
    // 按住期间滑出热区：按住不算数了，否则 300ms 后会在热区外凭空起拖
    _holdTimer?.cancel();
    _holdTimer = null;
    if (_phase == _RailResizePhase.idle) return;
    setState(() => _phase = _RailResizePhase.idle);
  }

  void _onPointerDown(PointerDownEvent event) {
    _downPosition = event.position;
    // 悬停够久（armed）后按住：立即进拖拽，不用再等
    if (_phase == _RailResizePhase.armed) {
      _startDrag(event.position);
      return;
    }
    _holdTimer?.cancel();
    _holdSlop = event.kind == PointerDeviceKind.touch ? _touchSlop : _mouseSlop;
    final delay = event.kind == PointerDeviceKind.touch
        ? kLongPressTimeout
        : _mouseHoldDelay;
    _holdTimer = Timer(delay, () {
      if (!mounted || _dragging) return;
      _startDrag(_downPosition);
    });
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_dragging) {
      // 按住不动才进拖拽；先滑走说明是想拖窗 / 点别处
      if (_holdTimer != null &&
          (event.position - _downPosition).distance > _holdSlop) {
        _holdTimer?.cancel();
        _holdTimer = null;
      }
      return;
    }
    _updateDrag(event.position);
  }

  void _onPointerUp(PointerUpEvent event) {
    _holdTimer?.cancel();
    _holdTimer = null;
    if (_dragging) _endDrag();
  }

  void _onPointerCancel(PointerCancelEvent event) {
    _holdTimer?.cancel();
    _holdTimer = null;
    if (_dragging) _endDrag();
  }

  void _startDrag(Offset position) {
    _armTimer?.cancel();
    _holdTimer?.cancel();
    _holdTimer = null;
    if (!mounted) return;
    setState(() {
      _phase = _RailResizePhase.dragging;
      _dragStartX = position.dx;
      _dragStartWidth = widget.width;
      _previewWidth = widget.width;
      _willFold = false;
    });
  }

  void _updateDrag(Offset position) {
    final width = (_dragStartWidth + (position.dx - _dragStartX)).clamp(
      widget.foldedWidth,
      widget.wideWidth,
    );
    if (width == _previewWidth) return;
    _previewWidth = width;
    // 从折叠档起手拖不是「要折叠」，只有本来展开、又拖进折叠区才提示
    final willFold =
        _dragStartWidth >= RailWidths.foldThreshold &&
        width < RailWidths.foldThreshold;
    if (willFold != _willFold) setState(() => _willFold = willFold);
    widget.onWidthPreview(width);
  }

  void _endDrag() {
    final settled = _settleWidth(_previewWidth);
    setState(() {
      _phase = _RailResizePhase.idle;
      _willFold = false;
    });
    widget.onSettled(settled);
  }

  double _settleWidth(double width) {
    if (width < RailWidths.foldThreshold) return widget.foldedWidth;
    if (width < RailWidths.expandThreshold) return widget.normalWidth;
    return widget.wideWidth;
  }

  // ── 构建 ──

  @override
  Widget build(BuildContext context) {
    return OverlayPortal.overlayChildLayoutBuilder(
      controller: _overlay,
      overlayChildBuilder: _buildOverlayChild,
      child: const SizedBox.expand(),
    );
  }

  Widget _buildOverlayChild(BuildContext context, OverlayChildLayoutInfo info) {
    // 侧栏在浮层坐标系里的矩形：跟着宽度动画每帧更新
    final railRect = MatrixUtils.transformRect(
      info.childPaintTransform,
      Offset.zero & info.childSize,
    );
    final hotLeft = isDesktop
        ? railRect.right - _desktopHotZoneWidth / 2
        : railRect.right - _touchHotZoneWidth;
    final hotWidth = isDesktop ? _desktopHotZoneWidth : _touchHotZoneWidth;

    return Stack(
      children: [
        // 拖到宽度上下限时指针已经离开窄热区，这里兜底保持 resizeColumn
        if (_dragging)
          const Positioned.fill(
            child: MouseRegion(
              cursor: SystemMouseCursors.resizeColumn,
              opaque: false,
              child: SizedBox.expand(),
            ),
          ),
        // 折叠提示遮罩：盖住侧栏本体
        Positioned.fromRect(rect: railRect, child: _buildFoldMask()),
        // 薄条：中心压在接缝上，长短 / 粗细 / 颜色都走隐式动画
        Positioned(
          left: railRect.right - 24,
          top: railRect.top,
          width: 48,
          height: railRect.height,
          child: IgnorePointer(child: Center(child: _buildBar())),
        ),
        Positioned(
          left: hotLeft,
          top: railRect.top,
          width: hotWidth,
          height: railRect.height,
          child: _buildHotZone(),
        ),
        // 拖动提示：侧栏右侧、垂直居中（放不下时退回侧栏内侧）
        if (_dragging)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomSingleChildLayout(
                delegate: _RailHintLayout(railRect),
                child: _buildDragHint(),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildHotZone() {
    return MouseRegion(
      key: const ValueKey('railResizeHotZone'),
      cursor: _phase == _RailResizePhase.armed || _dragging
          ? SystemMouseCursors.resizeColumn
          : SystemMouseCursors.basic,
      // 不吞事件：边界外侧 4px 压在内容区上，点击要透传下去
      opaque: false,
      onEnter: _onHoverEnter,
      onExit: _onHoverExit,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _onPointerDown,
        onPointerMove: _onPointerMove,
        onPointerUp: _onPointerUp,
        onPointerCancel: _onPointerCancel,
        child: const SizedBox.expand(),
      ),
    );
  }

  Widget _buildBar() {
    final colors = AppColors.of(context);
    final visible =
        _phase == _RailResizePhase.armed || _phase == _RailResizePhase.dragging;

    return AnimatedOpacity(
      key: const ValueKey('railResizeBarFade'),
      opacity: visible ? 1 : 0,
      duration: _barFadeDuration,
      child: AnimatedContainer(
        key: const ValueKey('railResizeBar'),
        duration: _barMorphDuration,
        curve: Curves.easeOutCubic,
        width: _dragging ? _barThick : _barThin,
        height: _dragging ? _barLong : _barShort,
        decoration: BoxDecoration(
          // 常态取 itemHint：它是项目里「这里有可交互提示」的灰（分组标题、tooltip 同源），
          // 用 border 会跟侧栏自己的分隔线 / 描边混成一条、看不出多出来的把手；
          // 拖动后转主题强调色，明确「已经抓住了」
          color: _dragging ? colors.interactive : colors.itemHint,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
      ),
    );
  }

  Widget _buildFoldMask() {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);

    return IgnorePointer(
      child: AnimatedOpacity(
        key: const ValueKey('railResizeMask'),
        opacity: _willFold ? 1 : 0,
        duration: _maskFadeDuration,
        child: Container(
          color: colors.barrier,
          alignment: Alignment.center,
          // 折叠区里侧栏最窄只剩 56：左右只留 4，字号退到 labelSmall，
          // 让「松开后将折叠侧边栏」稳定折成两行而不是三行
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.tight),
          child: Text(
            _foldHint,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.itemOnInteractive,
              height: 1.3,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDragHint() {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.related,
        vertical: AppSpacing.tight,
      ),
      decoration: BoxDecoration(
        color: colors.cardBackground.withAlpha(185),
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: colors.border),
      ),
      child: Text(
        _dragHint,
        style: theme.textTheme.labelMedium?.copyWith(color: colors.itemPrimary),
      ),
    );
  }
}

/// 拖动提示的落点：侧栏右侧、垂直居中
///
/// 右侧放不下（窄窗 + 宽侧栏）时退回侧栏内侧右对齐，
/// 两种情况都用约束把宽度压进可用空间，文字换行而不是溢出屏幕
class _RailHintLayout extends SingleChildLayoutDelegate {
  const _RailHintLayout(this.railRect);

  final Rect railRect;

  static const double _gap = AppSpacing.related;

  /// 右侧至少留这么宽才放外面，否则「拖动调整侧边栏」会折成两三行
  static const double _minOutsideWidth = 100;

  double _outsideWidth(Size size) =>
      size.width - (railRect.right + _gap) - _gap;

  double _insideWidth(Size size) => railRect.width - _gap * 2;

  bool _placeInside(Size size) {
    final outside = _outsideWidth(size);
    return outside < _minOutsideWidth && _insideWidth(size) > outside;
  }

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final size = constraints.biggest;
    final maxWidth = _placeInside(size)
        ? _insideWidth(size)
        : _outsideWidth(size);
    return BoxConstraints(
      maxWidth: math.max(maxWidth, 0),
      maxHeight: constraints.maxHeight,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final left = _placeInside(size)
        ? railRect.right - _gap - childSize.width
        : railRect.right + _gap;
    return Offset(
      left,
      railRect.top + (railRect.height - childSize.height) / 2,
    );
  }

  @override
  bool shouldRelayout(_RailHintLayout oldDelegate) =>
      oldDelegate.railRect != railRect;
}
