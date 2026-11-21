import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/overlay_layer/rise_menu_layer.dart';
import 'package:copper_launcher/ui/feature/feature_curve.dart';
import 'package:copper_launcher/ui/shell/navigation_rail.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/animation/switcher_builder.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart' hide NavigationRail;

/// 竖屏底部导航的四种停靠形态
enum _NavPhase {
  /// 展开态：底部居中的磨砂浮岛
  expanded,

  /// 长按中：已经缩成圆球，跟手指左右移动
  holding,

  /// 收纳态：圆球贴在某一侧，点它出上展菜单，拖回中间恢复浮岛
  docked,

  /// 恢复中：圆球正在长回浮岛，这期间不接手势
  restoring,
}

/// 竖屏底部导航：磨砂浮岛 + 可收纳圆球 + 上展菜单
///
/// 与 [NavigationRail] 同源，入口不多不少；开发专用页（[RailItem.debugOnly]）
/// 留在桌面左栏，免得几格塞进一排小图标。Release 构建恰好是主页 / 联机 /
/// Mindustry / 社区资源 / 设置
///
/// 交互：
/// - 常态是底部居中的浮岛，长按 500ms 带弹性地缩成一颗显示当前页图标的圆球；
///   原地松手弹回浮岛，拖到左右两侧松手就吸附贴边、进入收纳态
/// - 收纳态点圆球从球的位置向上展开 [RiseMenuLayer]，选页或点外面都自动收回圆球
/// - 收纳态把圆球拖回中间区域松手，动画展开回浮岛
///
/// 浮层压在页面内容之上，页面底部的避让高度由 [reservedHeight] 给出
class ShellBottomNav extends StatefulWidget {
  const ShellBottomNav({
    super.key,
    required this.sections,
    required this.itemsAtBottom,
    required this.currentRootRoute,
    required this.onNavigate,
  });

  final List<RailSection> sections;
  final List<RailItem> itemsAtBottom;
  final String currentRootRoute;
  final ValueChanged<String> onNavigate;

  /// 形变面板：展开时是浮岛，收纳时是圆球
  static const Key panelKey = ValueKey('bottomNavPanel');

  /// 浮岛格子本体：只在形变进度足够高时挂载
  static const Key islandKey = ValueKey('bottomNavIsland');

  /// 圆球图标本体：只在形变进度足够低时挂载
  static const Key ballKey = ValueKey('bottomNavBall');

  /// 浮岛高度：与旧底栏格子同高，图标 + 标签正好是拇指热区
  static const double _islandHeight = 58;

  /// 圆球直径：取列表项与触控目标的下限
  static const double _ballSize = AppControlHeight.item;

  /// 浮岛 / 圆球距窗口左右边的距离
  static const double _sideMargin = AppSpacing.group;

  /// 浮岛 / 圆球距底部安全区的距离
  static const double _bottomGap = AppSpacing.related;

  /// 超宽竖屏下的浮岛最大宽度，免得拉成一条长条
  static const double _islandMaxWidth = 420;

  /// 中间判定区占窗口宽度的比例：拖离它就算去了某一侧
  static const double _centerZoneRatio = 0.18;

  /// 浮岛内容开始淡入的形变进度：低于它只剩圆球，避免格子被压在过窄的面板里
  static const double _islandFadeStart = 0.35;

  /// 圆球图标淡出的形变进度：与浮岛淡入重叠一段，交叉过渡不出现空面板
  static const double _ballFadeEnd = 0.6;

  /// 收缩 / 展开时长：展开略长，回来时更有从容感
  static const _shrinkDuration = Duration(milliseconds: 300);
  static const _expandDuration = Duration(milliseconds: 340);

  /// 吸附与拖拽释放的归位时长
  static const _settleDuration = Duration(milliseconds: 320);

  /// 圆球弹出：380ms 内从 0.84 弹到 1，末段过冲一点
  static const _ballPopDuration = Duration(milliseconds: 380);
  static const double _ballPopAmount = 0.16;

  /// 竖屏时页面内容底部要预留的高度
  ///
  /// 浮岛悬浮在内容之上，上下都要留白：上方 [AppSpacing.related] 8，下方同样
  /// 8 + 底部安全区，所以总让底 = 58（岛高）+ 8（上）+ 8（下）+ 底部安全区。
  /// 旧贯穿底栏贴着窗口底，只需岛高 + 安全区；改成浮岛后上下各多让 8，共多让 16
  static double reservedHeight(BuildContext context) {
    final safe = MediaQuery.viewPaddingOf(context);
    return _islandHeight + _bottomGap + safe.bottom + AppSpacing.related;
  }

  @override
  State<ShellBottomNav> createState() => _ShellBottomNavState();
}

class _ShellBottomNavState extends State<ShellBottomNav>
    with TickerProviderStateMixin {
  /// 形变进度：1 = 浮岛，0 = 圆球
  late final AnimationController _morph = AnimationController(
    vsync: this,
    value: 1,
    duration: ShellBottomNav._shrinkDuration,
  );

  /// 形变曲线：展开末段过冲一点再落位，收缩走平滑的进出缓动
  ///
  /// 收缩用 [AnimationController.reverse]、展开用 forward；
  /// 反向时 [CurvedAnimation] 取 reverseCurve，两条曲线各管一个方向
  late final CurvedAnimation _morphCurve = CurvedAnimation(
    parent: _morph,
    curve: Curves.easeOutBack,
    reverseCurve: Curves.easeInOutCubic,
  );

  /// 圆球弹出：0 起步，过冲后回落到 1
  late final AnimationController _ballPop = AnimationController(
    vsync: this,
    duration: ShellBottomNav._ballPopDuration,
  );

  late final CurvedAnimation _ballPopCurve = CurvedAnimation(
    parent: _ballPop,
    curve: FeatureCurves.reboundIn,
  );

  /// 贴边吸附 / 拖拽归位
  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: ShellBottomNav._settleDuration,
  );

  _NavPhase _phase = _NavPhase.expanded;

  /// 圆球中心的水平位置；展开态为 null，由面板宽度居中
  double? _ballCenterX;

  /// 最近一次布局宽度，手势里用它算判定区与夹取范围
  double _stageWidth = 0;

  /// 吸附动画的起止位置与是否播放中
  double _settleFrom = 0;
  double _settleTo = 0;
  bool _settleActive = false;

  /// 长按开始时的圆球中心与拖拽起始点，长按中用总位移算位置，不累加偏差
  double _holdStartCenterX = 0;

  /// 收纳态拖动圆球：按下时的圆球位置与指针位置
  double _dragStartCenterX = 0;
  double _dragStartPointerX = 0;
  bool _draggingBall = false;

  /// 上展菜单控制器：由球点击打开，菜单自己负责收起
  final RiseMenuController _riseMenu = RiseMenuController();

  @override
  void initState() {
    super.initState();
    _morph.addStatusListener(_onMorphStatus);
    _settle.addStatusListener(_onSettleStatus);
  }

  @override
  void dispose() {
    _morph.removeStatusListener(_onMorphStatus);
    _settle.removeStatusListener(_onSettleStatus);
    _morphCurve.dispose();
    _ballPopCurve.dispose();
    _ballPop.dispose();
    _settle.dispose();
    _morph.dispose();
    super.dispose();
  }

  // ── 数据 ──

  List<RailItem> get _bottomItems => [
    for (final section in widget.sections)
      for (final item in section.items)
        if (!item.debugOnly) item,
    for (final item in widget.itemsAtBottom)
      if (!item.debugOnly) item,
  ];

  /// 圆球里显示的当前页图标，当前页不在底部入口时退回第一个入口
  IconData get _currentIcon {
    final items = _bottomItems;
    for (final item in items) {
      if (item.route == widget.currentRootRoute) return item.icon;
    }
    return items.isEmpty ? Icons.home_filled : items.first.icon;
  }

  List<RiseMenuItem> get _menuItems => [
    for (final item in _bottomItems)
      RiseMenuItem(
        label: item.label,
        icon: item.icon,
        selected: item.route == widget.currentRootRoute,
      ),
  ];

  // ── 位置计算 ──

  /// 圆球中心允许的最小 / 最大水平位置
  ///
  /// 用窗口中线兜底，窗口宽度还没量出来时两个边界也不会交叉
  double get _minBallCenter => math.min(
    _stageWidth / 2,
    ShellBottomNav._sideMargin + ShellBottomNav._ballSize / 2,
  );

  double get _maxBallCenter => math.max(
    _stageWidth / 2,
    _stageWidth - ShellBottomNav._sideMargin - ShellBottomNav._ballSize / 2,
  );

  /// 当前应显示的圆球中心：吸附动画中取插值，否则取拖动值
  double get _displayBallCenterX {
    if (!_settleActive) return _ballCenterX ?? _stageWidth / 2;
    final progress = Curves.easeOutCubic.transform(_settle.value);
    return lerpDouble(_settleFrom, _settleTo, progress)!;
  }

  bool _isInCenterZone(double centerX) =>
      (centerX - _stageWidth / 2).abs() <=
      _stageWidth * ShellBottomNav._centerZoneRatio;

  // ── 状态机 ──

  void _onMorphStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    if (_phase != _NavPhase.restoring) return;
    setState(() {
      _phase = _NavPhase.expanded;
      _ballCenterX = null;
    });
  }

  void _onSettleStatus(AnimationStatus status) {
    if (!_settleActive || status != AnimationStatus.completed || !mounted) {
      return;
    }
    setState(() {
      _ballCenterX = _settleTo;
      _settleActive = false;
    });
  }

  /// 长按满 500ms：浮岛原地缩成圆球，从窗口中间开始跟手
  void _handleLongPressStart(LongPressStartDetails details) {
    if (_phase != _NavPhase.expanded) return;
    _stopSettle();
    _holdStartCenterX = _stageWidth / 2;
    setState(() {
      _phase = _NavPhase.holding;
      _ballCenterX = _holdStartCenterX;
    });
    _morph.duration = ShellBottomNav._shrinkDuration;
    _morph.reverse();
    _ballPop.forward(from: 0);
  }

  void _handleLongPressMove(LongPressMoveUpdateDetails details) {
    if (_phase != _NavPhase.holding) return;
    _moveBallTo(_holdStartCenterX + details.offsetFromOrigin.dx);
  }

  void _handleLongPressEnd(LongPressEndDetails details) {
    if (_phase != _NavPhase.holding) return;
    _releaseBall();
  }

  /// 松手：中间区域原地展开回浮岛，两侧吸附贴边进收纳态
  void _releaseBall() {
    final centerX = _ballCenterX ?? _stageWidth / 2;
    if (_isInCenterZone(centerX)) {
      _restoreIsland();
      return;
    }
    setState(() => _phase = _NavPhase.docked);
    _settleToPosition(
      centerX < _stageWidth / 2 ? _minBallCenter : _maxBallCenter,
    );
  }

  /// 圆球长回浮岛，落位后回到展开态并清掉圆球位置
  void _restoreIsland() {
    _stopSettle();
    setState(() => _phase = _NavPhase.restoring);
    _morph.duration = ShellBottomNav._expandDuration;
    _morph.forward();
  }

  /// 停下吸附动画并把当前位置固化到字段
  ///
  /// 直接 stop 会让显示位置从插值跳回旧值；下一次拖动要从眼睛看到的位置起算
  void _stopSettle() {
    if (_settleActive) _ballCenterX = _displayBallCenterX;
    _settle.stop();
    _settleActive = false;
  }

  void _settleToPosition(double target) {
    _settleFrom = _ballCenterX ?? _stageWidth / 2;
    _settleTo = target.clamp(_minBallCenter, _maxBallCenter).toDouble();
    _settleActive = true;
    _settle.forward(from: 0);
  }

  void _moveBallTo(double centerX) {
    final next = centerX.clamp(_minBallCenter, _maxBallCenter).toDouble();
    if (next == _ballCenterX) return;
    setState(() => _ballCenterX = next);
  }

  // ── 手势：收纳态点球出菜单、拖球回中间 ──

  void _handleTap() {
    if (_phase != _NavPhase.docked || _settleActive) return;
    if (_riseMenu.isShowing) return;
    _riseMenu.open();
  }

  void _handleBallPanStart(DragStartDetails details) {
    if (_phase != _NavPhase.docked) return;
    _stopSettle();
    _draggingBall = true;
    _dragStartCenterX = _ballCenterX ?? _stageWidth / 2;
    _dragStartPointerX = details.globalPosition.dx;
  }

  void _handleBallPanUpdate(DragUpdateDetails details) {
    if (!_draggingBall) return;
    _moveBallTo(
      _dragStartCenterX + details.globalPosition.dx - _dragStartPointerX,
    );
  }

  void _handleBallPanEnd(DragEndDetails details) {
    if (!_draggingBall) return;
    _draggingBall = false;
    _releaseBall();
  }

  void _handleMenuSelected(int index) {
    final items = _bottomItems;
    if (index < 0 || index >= items.length) return;
    final item = items[index];
    item.onTap?.call();
    widget.onNavigate(item.route);
  }

  // ── 构建 ──

  /// 圆球里的当前页图标，换页时交叉淡入
  Widget _buildBallIcon(BuildContext context) {
    final colors = AppColors.of(context);
    return Center(
      key: ShellBottomNav.ballKey,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: SwitcherBuilders.fadeSlide(const Offset(0, 0.25)),
        child: Icon(
          _currentIcon,
          key: ValueKey(_currentIcon),
          size: AppIconSize.normal,
          color: colors.accentText,
        ),
      ),
    );
  }

  /// 浮岛里的入口格子，选中反馈沿用 CuPressable 的选中底，图标再轻放大一档
  Widget _buildIslandCells(BuildContext context) {
    return Row(
      key: ShellBottomNav.islandKey,
      children: [
        for (final item in _bottomItems)
          Expanded(
            child: _buildCell(
              context,
              item: item,
              selected: item.route == widget.currentRootRoute,
            ),
          ),
      ],
    );
  }

  Widget _buildCell(
    BuildContext context, {
    required RailItem item,
    required bool selected,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return CuPressable(
      onTap: () {
        item.onTap?.call();
        widget.onNavigate(item.route);
      },
      borderRadius: AppRadius.itemShape,
      selected: selected,
      selectedColor: colors.selectedBackground,
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.inline,
        vertical: AppSpacing.tight,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: AppSpacing.inline,
        children: [
          AnimatedScale(
            scale: selected ? 1.06 : 1,
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            child: Icon(
              item.icon,
              size: AppIconSize.item,
              color: selected ? colors.accentText : colors.itemSecondary,
            ),
          ),
          Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelSmall?.copyWith(
              color: selected ? colors.accentText : colors.itemSecondary,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  /// 浮岛与圆球共用的磨砂形变面板
  Widget _buildMorphPanel(BuildContext context) {
    final morph = _morphCurve.value.clamp(0.0, 1.0);
    final islandOpacity =
        ((morph - ShellBottomNav._islandFadeStart) /
                (1 - ShellBottomNav._islandFadeStart))
            .clamp(0.0, 1.0);
    final ballOpacity = (1 - morph / ShellBottomNav._ballFadeEnd).clamp(
      0.0,
      1.0,
    );
    final radius = lerpDouble(
      ShellBottomNav._ballSize / 2,
      AppRadius.panel,
      morph,
    )!;

    return CuFrostedPanel(
      key: ShellBottomNav.panelKey,
      style: CuFrostedStyle.standard,
      borderRadius: BorderRadius.circular(radius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (islandOpacity > 0.02)
            Opacity(opacity: islandOpacity, child: _buildIslandCells(context)),
          if (ballOpacity > 0.02)
            Opacity(opacity: ballOpacity, child: _buildBallIcon(context)),
        ],
      ),
    );
  }

  /// 手势层：一套识别器常驻，按状态决定响应哪个，避免长按中途换树
  ///
  /// 拖动从按下点起算（[DragStartBehavior.down]），越过触摸阈值的那段位移
  /// 也算进圆球位置，球不会在拖动开始时跳一下
  Widget _buildGestureLayer(BuildContext context, Widget child) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onTap: _handleTap,
      onLongPressStart: _handleLongPressStart,
      onLongPressMoveUpdate: _handleLongPressMove,
      onLongPressEnd: _handleLongPressEnd,
      onPanStart: _handleBallPanStart,
      onPanUpdate: _handleBallPanUpdate,
      onPanEnd: _handleBallPanEnd,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _stageWidth = constraints.maxWidth;
        final safe = MediaQuery.viewPaddingOf(context);
        final stageHeight =
            ShellBottomNav._islandHeight +
            ShellBottomNav._bottomGap +
            safe.bottom;
        final islandWidth = math.max(
          ShellBottomNav._ballSize,
          math.min(
            constraints.maxWidth - ShellBottomNav._sideMargin * 2,
            ShellBottomNav._islandMaxWidth,
          ),
        );

        return SizedBox(
          width: constraints.maxWidth,
          height: stageHeight,
          child: AnimatedBuilder(
            animation: Listenable.merge([_morph, _settle, _ballPop]),
            builder: (context, _) {
              final morph = _morphCurve.value.clamp(0.0, 1.0);
              // 弹出曲线会过冲一点，圆球跟着轻微胀一下再落位
              final ballScale =
                  1 - ShellBottomNav._ballPopAmount * (1 - _ballPopCurve.value);
              final scale = lerpDouble(ballScale, 1, morph)!;
              final centerX = lerpDouble(
                _displayBallCenterX.clamp(_minBallCenter, _maxBallCenter),
                constraints.maxWidth / 2,
                morph,
              )!;
              final panelWidth = lerpDouble(
                ShellBottomNav._ballSize,
                islandWidth,
                morph,
              )!;
              final panelHeight = lerpDouble(
                ShellBottomNav._ballSize,
                ShellBottomNav._islandHeight,
                morph,
              )!;

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: centerX - panelWidth / 2,
                    bottom: ShellBottomNav._bottomGap + safe.bottom,
                    width: panelWidth,
                    height: panelHeight,
                    child: Transform.scale(
                      scale: scale,
                      alignment: Alignment.bottomCenter,
                      child: RiseMenuLayer(
                        controller: _riseMenu,
                        items: _menuItems,
                        onSelected: _handleMenuSelected,
                        child: _buildGestureLayer(
                          context,
                          _buildMorphPanel(context),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}
