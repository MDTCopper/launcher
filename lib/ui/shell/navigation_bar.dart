import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/overlay_layer/rise_menu_layer.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/shell/navigation_rail.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/animation/switcher_builder.dart';
import 'package:flutter/gestures.dart'
    show DragStartBehavior, PointerCancelEvent;
import 'package:flutter/material.dart' hide NavigationRail;
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';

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
    this.insetsController,
  });

  final List<RailSection> sections;
  final List<RailItem> itemsAtBottom;
  final String currentRootRoute;
  final ValueChanged<String> onNavigate;

  /// 全局占位控制器：非空时由本组件实时同步展开 / 收纳与停靠侧别
  final ShellBottomNavController? insetsController;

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
    curve: Curves.easeOutBack,
  );

  /// 贴边吸附 / 拖拽归位
  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: ShellBottomNav._settleDuration,
  );

  /// 切后台时兜底收掉长按中的球
  late final AppLifecycleListener _lifecycle;

  _NavPhase _phase = _NavPhase.expanded;

  /// 圆球中心的水平位置；展开态与收纳静止时为 null，只在跟手拖动 / 长按时有值
  double? _ballCenterX;

  /// 收纳态贴在哪一侧；贴边位置每帧按当前窗口宽度现算，窗口变宽变窄都仍贴边
  bool? _dockedLeft;

  /// 最近一次布局宽度，手势里用它算判定区与夹取范围
  double _stageWidth = 0;

  /// 吸附动画的起点与是否播放中
  double _settleFrom = 0;
  bool _settleActive = false;

  /// 长按开始时的圆球中心；长按中用总位移算位置，不累加偏差
  double _holdStartCenterX = 0;

  /// 收纳态拖动圆球：起手时的圆球位置与指针位置
  double _dragStartCenterX = 0;
  double _dragStartPointerX = 0;
  bool _draggingBall = false;

  /// 圆球态按压 / 悬停视觉反馈（不参与手势竞技，只做观感）
  bool _ballPressed = false;
  bool _ballHovered = false;

  /// 舞台坐标转换键：把长按全局坐标换成舞台内局部横坐标
  final GlobalKey _stageKey = GlobalKey();

  /// 上展菜单控制器：由球点击打开，菜单自己负责收起
  final RiseMenuController _riseMenu = RiseMenuController();

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onInactive: _handleAppInactive);
    _morph.addStatusListener(_onMorphStatus);
    _settle.addStatusListener(_onSettleStatus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scheduleSyncInsets();
  }

  @override
  void didUpdateWidget(covariant ShellBottomNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.insetsController != widget.insetsController) {
      _scheduleSyncInsets();
    }
  }

  @override
  void dispose() {
    _morph.removeStatusListener(_onMorphStatus);
    _settle.removeStatusListener(_onSettleStatus);
    _lifecycle.dispose();
    _morphCurve.dispose();
    _ballPopCurve.dispose();
    _ballPop.dispose();
    _settle.dispose();
    _morph.dispose();
    super.dispose();
  }

  /// 同步全局占位状态：
  /// - 展开、长按中、恢复中均保留浮岛底高（C 方案：拖动时不让固定底栏掉下来）
  /// - 松手进入收纳态后底高回落到安全区，并在贴靠侧报告水平避让宽度（B 方案）
  void _syncInsets() {
    final controller = widget.insetsController;
    if (!mounted || controller == null) return;
    final safe = MediaQuery.viewPaddingOf(context);
    final isDocked = _phase == _NavPhase.docked;
    final side = isDocked
        ? (_dockedLeft == true
              ? ShellBottomNavDockSide.left
              : ShellBottomNavDockSide.right)
        : null;
    // 圆球在内容区内的侵入宽 = 球径 + 与相邻控件的最小间隙
    const ballObstacle = ShellBottomNav._ballSize + AppSpacing.related;
    controller.update(
      ShellBottomNavState(
        active: true,
        docked: isDocked,
        dockSide: side,
        bottomReserve: isDocked
            ? safe.bottom
            : ShellBottomNav.reservedHeight(context),
        leftObstacle: side == ShellBottomNavDockSide.left ? ballObstacle : 0,
        rightObstacle: side == ShellBottomNavDockSide.right ? ballObstacle : 0,
      ),
    );
  }

  void _scheduleSyncInsets() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncInsets());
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
    return items.isEmpty ? CuIcons.home : items.first.icon;
  }

  /// 圆球当前页的名字，供无障碍朗读
  String get _currentLabel {
    final items = _bottomItems;
    for (final item in items) {
      if (item.route == widget.currentRootRoute) return item.label;
    }
    return items.isEmpty ? (context.maybeL10n ?? AppL10n.current).navHome : items.first.label;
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

  /// 收纳态贴边位置：贴左取最小、贴右取最大
  double get _dockedCenterX =>
      _dockedLeft == true ? _minBallCenter : _maxBallCenter;

  /// 当前应显示的圆球中心
  ///
  /// 吸附动画中取插值，跟手拖动 / 长按取拖动值，收纳静止时按侧别与当前宽度现算
  double get _displayBallCenterX {
    if (_settleActive) {
      final progress = Curves.easeOutCubic.transform(_settle.value);
      return lerpDouble(_settleFrom, _dockedCenterX, progress)!;
    }
    return _ballCenterX ?? _dockedCenterX;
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
      _dockedLeft = null;
    });
  }

  void _onSettleStatus(AnimationStatus status) {
    if (!_settleActive || status != AnimationStatus.completed || !mounted) {
      return;
    }
    // 落位结束交给侧别与当前宽度算，窗口在吸附途中变宽变窄也不会停在旧位置
    setState(() => _settleActive = false);
  }

  /// 长按满 500ms：浮岛向手指按下的位置缩成圆球，并直接从该处跟手移动
  ///
  /// 收纳态按满 500ms 也算拖拽起手，接着移动就复用同一套跟手逻辑
  void _handleLongPressStart(LongPressStartDetails details) {
    if (_phase == _NavPhase.docked) {
      _startBallDrag(details.globalPosition.dx);
      return;
    }
    if (_phase != _NavPhase.expanded) return;
    _stopSettle();
    final pressX = _stageLocalX(details.globalPosition);
    _holdStartCenterX = pressX.clamp(_minBallCenter, _maxBallCenter).toDouble();
    setState(() {
      _phase = _NavPhase.holding;
      _ballCenterX = _holdStartCenterX;
    });
    _syncInsets();
    _morph.duration = ShellBottomNav._shrinkDuration;
    _morph.reverse();
    _ballPop.forward(from: 0);
  }

  /// 将全局指针位置转换为舞台内的局部横坐标，取不到渲染盒时回退到舞台中线
  double _stageLocalX(Offset globalPosition) {
    final renderBox =
        _stageKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return _stageWidth / 2;
    return renderBox.globalToLocal(globalPosition).dx;
  }

  void _handleLongPressMove(LongPressMoveUpdateDetails details) {
    if (_phase == _NavPhase.docked) {
      if (!_draggingBall) return;
      _moveBallTo(_dragStartCenterX + details.offsetFromOrigin.dx);
      return;
    }
    if (_phase != _NavPhase.holding) return;
    _moveBallTo(_holdStartCenterX + details.offsetFromOrigin.dx);
  }

  void _handleLongPressEnd(LongPressEndDetails details) {
    if (_phase == _NavPhase.docked) {
      if (!_draggingBall) return;
      _draggingBall = false;
      _releaseBall();
      return;
    }
    if (_phase != _NavPhase.holding) return;
    _releaseBall();
  }

  /// 长按还没被接受就取消：拖拽尚未开始，清掉标记即可
  void _handleLongPressCancel() {
    _draggingBall = false;
  }

  /// 长按接受后的 PointerCancel 不会再回调 onLongPressEnd，只能在这里恢复
  ///
  /// 切后台、通知栏、来电与系统手势都会发这个事件，不接住会让 holding 悬着不动
  void _handlePointerCancel(PointerCancelEvent event) {
    if (_phase == _NavPhase.holding) {
      _restoreIsland();
      return;
    }
    if (_phase == _NavPhase.docked && _draggingBall) {
      _draggingBall = false;
      _releaseBall();
    }
  }

  /// 应用退到后台时兜底：手势事件可能来不及送达，长按中的球直接长回浮岛
  void _handleAppInactive() {
    if (_phase == _NavPhase.holding) _restoreIsland();
  }

  /// 松手：中间区域原地展开回浮岛，两侧吸附贴边进收纳态
  void _releaseBall() {
    final centerX = _displayBallCenterX;
    if (_isInCenterZone(centerX)) {
      _restoreIsland();
      return;
    }
    setState(() {
      _phase = _NavPhase.docked;
      _dockedLeft = centerX < _stageWidth / 2;
    });
    _syncInsets();
    _settleToPosition();
  }

  /// 圆球长回浮岛，落位后回到展开态并清掉圆球位置
  void _restoreIsland() {
    _stopSettle();
    setState(() {
      _phase = _NavPhase.restoring;
      _ballPressed = false;
    });
    _syncInsets();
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

  /// 从当前位置吸附到所在侧；目标由侧别现算，宽度变化时自动跟着走
  void _settleToPosition() {
    _settleFrom = _displayBallCenterX;
    _ballCenterX = null;
    _settleActive = true;
    _settle.forward(from: 0);
  }

  /// 吸附还没落位就被点：先落位，菜单锚点才不会自己还在动
  void _finishSettle() {
    _settle.stop();
    setState(() => _settleActive = false);
  }

  void _moveBallTo(double centerX) {
    final next = centerX.clamp(_minBallCenter, _maxBallCenter).toDouble();
    if (next == _ballCenterX) return;
    setState(() => _ballCenterX = next);
  }

  // ── 手势：收纳态点球出菜单、拖球回中间 ──

  void _handleTap() {
    if (_phase != _NavPhase.docked) return;
    if (_settleActive) {
      // 先让球落到边上再开，锚点在同一帧里跳位置会被浮层判成脱节而收起
      _finishSettle();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _riseMenu.open();
      });
      return;
    }
    // 退场中再次点球也交给 PopupOverlay 的 restart 重新展开
    _riseMenu.open();
  }

  void _startBallDrag(double pointerX) {
    _stopSettle();
    _draggingBall = true;
    _dragStartCenterX = _displayBallCenterX;
    _dragStartPointerX = pointerX;
  }

  void _handleBallPanStart(DragStartDetails details) {
    if (_phase != _NavPhase.docked) return;
    _startBallDrag(details.globalPosition.dx);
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

  @override
  Widget build(BuildContext context) {
    // 浮岛格子与形变无关，提到 AnimatedBuilder.child 复用到形变之外
    final islandCells = _buildIslandCells(context);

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
          key: _stageKey,
          width: constraints.maxWidth,
          height: stageHeight,
          child: AnimatedBuilder(
            animation: Listenable.merge([_morph, _settle, _ballPop]),
            child: islandCells,
            builder: (context, cells) {
              final morph = _morphCurve.value;
              // 位置与透明度收到 0~1；尺寸与圆角保留 easeOutBack 的过冲
              final progress = morph.clamp(0.0, 1.0);
              // 弹出曲线会过冲一点，圆球跟着轻微胀一下再落位
              final ballScale =
                  1 - ShellBottomNav._ballPopAmount * (1 - _ballPopCurve.value);
              final scale = lerpDouble(ballScale, 1, progress)!;
              final centerX = lerpDouble(
                _displayBallCenterX.clamp(_minBallCenter, _maxBallCenter),
                constraints.maxWidth / 2,
                progress,
              )!;
              final panelWidth = math.min(
                lerpDouble(ShellBottomNav._ballSize, islandWidth, morph)!,
                constraints.maxWidth,
              );
              final panelHeight = lerpDouble(
                ShellBottomNav._ballSize,
                ShellBottomNav._islandHeight,
                morph,
              )!.clamp(0.0, ShellBottomNav._islandHeight);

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
                          _buildMorphPanel(context, islandCells: cells!),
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

  /// 圆球里的当前页图标，换页时交叉淡入；收纳态自带按压反馈与微缩放
  ///
  /// 球是整块面板的入口，给读屏留一个带页名的按钮节点
  Widget _buildBallIcon(BuildContext context) {
    final colors = AppColors.of(context);
    final isDocked = _phase == _NavPhase.docked;
    final pressed = isDocked && _ballPressed;
    final hovered = isDocked && _ballHovered;
    final overlayColor = pressed
        ? colors.pressedOn(Colors.transparent)
        : hovered
        ? colors.hoverOn(Colors.transparent)
        : Colors.transparent;

    return AnimatedContainer(
      key: ShellBottomNav.ballKey,
      duration: const Duration(milliseconds: 90),
      curve: Curves.easeOut,
      decoration: BoxDecoration(color: overlayColor, shape: BoxShape.circle),
      child: Center(
        child: Semantics(
          button: true,
          label: (context.maybeL10n ?? AppL10n.current).shellNavMenuA11y(_currentLabel),
          onTap: _handleTap,
          child: AnimatedScale(
            scale: pressed ? 0.90 : 1.0,
            duration: const Duration(milliseconds: 90),
            curve: Curves.easeOutCubic,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: SwitcherBuilders.fadeSlide(
                const Offset(0, 0.25),
              ),
              child: Icon(
                _currentIcon,
                key: ValueKey(_currentIcon),
                size: AppIconSize.normal,
                color: colors.accentText,
              ),
            ),
          ),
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
  ///
  /// 格子由外层 [AnimatedBuilder] 的 child 传进来，形变时只换尺寸与透明度
  Widget _buildMorphPanel(BuildContext context, {required Widget islandCells}) {
    final morph = _morphCurve.value;
    final progress = morph.clamp(0.0, 1.0);
    final islandOpacity =
        ((progress - ShellBottomNav._islandFadeStart) /
                (1 - ShellBottomNav._islandFadeStart))
            .clamp(0.0, 1.0);
    final ballOpacity = (1 - progress / ShellBottomNav._ballFadeEnd).clamp(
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
            Opacity(opacity: islandOpacity, child: islandCells),
          if (ballOpacity > 0.02)
            Opacity(opacity: ballOpacity, child: _buildBallIcon(context)),
        ],
      ),
    );
  }

  /// 手势层：一套识别器常驻，按状态决定响应哪个，避免长按中途换树
  ///
  /// 拖动从识别点起算（[DragStartBehavior.start]），越过触摸阈值的那段位移
  /// 不作为第一帧位移计入，圆球起手不会跳一下
  ///
  /// 外层 [Listener] 接住长按接受后的 PointerCancel：这种取消不会回调
  /// onLongPressEnd，不接住会让圆球悬在半空
  Widget _buildGestureLayer(BuildContext context, Widget child) {
    return MouseRegion(
      cursor: _phase == _NavPhase.docked
          ? SystemMouseCursors.click
          : MouseCursor.defer,
      onEnter: (_) {
        if (_ballHovered) return;
        setState(() => _ballHovered = true);
      },
      onExit: (_) {
        if (!_ballHovered && !_ballPressed) return;
        setState(() {
          _ballHovered = false;
          _ballPressed = false;
        });
      },
      child: Listener(
        onPointerDown: (_) {
          if (_phase != _NavPhase.docked || _ballPressed) return;
          setState(() => _ballPressed = true);
        },
        onPointerUp: (_) {
          if (!_ballPressed) return;
          setState(() => _ballPressed = false);
        },
        onPointerCancel: (event) {
          if (_ballPressed) setState(() => _ballPressed = false);
          _handlePointerCancel(event);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.start,
          onTap: _handleTap,
          onLongPressStart: _handleLongPressStart,
          onLongPressMoveUpdate: _handleLongPressMove,
          onLongPressEnd: _handleLongPressEnd,
          onLongPressCancel: _handleLongPressCancel,
          onPanStart: _handleBallPanStart,
          onPanUpdate: _handleBallPanUpdate,
          onPanEnd: _handleBallPanEnd,
          child: child,
        ),
      ),
    );
  }
}
