import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/domain/account/account_manager.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/launch_mindustry_task.dart';
import 'package:copper_launcher/domain/tasks/takeover_session_task.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_notification_service.dart';
import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/pages/account/friends_page.dart';
import 'package:copper_launcher/ui/shell/app_navigation.dart';
import 'package:copper_launcher/ui/pages/account/account_page.dart';
import 'package:copper_launcher/ui/pages/account/cloud_overview_page.dart';
import 'package:copper_launcher/ui/pages/account/notifications_page.dart';
import 'package:copper_launcher/ui/pages/online/online_page.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/shell/parts/shell_breadcrumb.dart';
import 'package:copper_launcher/ui/shell/parts/shell_content_edge.dart';
import 'package:copper_launcher/ui/shell/parts/shell_top_bar.dart';
import 'package:copper_launcher/ui/shell/window_size_controller.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/generated/android_call.g.dart';
import 'package:copper_launcher/util/launcher_tray.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/io/os.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:window_manager/window_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide NavigationRail;
import 'package:flutter/services.dart';
import 'parts/dynamic_background.dart';
import '../theme/app_colors.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import '../theme/design_system.dart';
import '../components/overlay_layer/drag_file_field.dart';
import 'drawer/info_drawer.dart';
import '../dialog/resource_importer.dart';
import '../vars.dart';
import 'navigation_rail.dart';
import 'navigation_bar.dart';
import 'bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// 账户抽屉里的四个页签
enum _AccountTab { profile, friends, cloud, notices }

/// 顶栏右键菜单要执行的窗口动作；测试注入 spy，避免真的关窗口
class ShellWindowActions {
  const ShellWindowActions({
    this.switchForm,
    this.minimize,
    this.hideToTray,
    this.close,
  });

  /// 切标准窗口形态：窄屏 360×720 / 标准 880×495 / 宽屏 1280×720
  final Future<void> Function(WindowForm form)? switchForm;
  final Future<void> Function()? minimize;
  final Future<void> Function()? hideToTray;
  final Future<void> Function()? close;
}

class AppShell extends StatefulWidget {
  const AppShell({super.key, this.windowActions});

  /// 可注入的窗口动作，默认走真实 windowManager / LauncherTray
  final ShellWindowActions? windowActions;

  @override
  State<AppShell> createState() => AppShellState();
}

class AppShellState extends State<AppShell> {
  final _navigatorKey = PageKeyProvider.navigatorKey;

  /// 账户抽屉要从顶栏打开，拿 Scaffold 的 state
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  /// 跨横竖屏布局切换时复用动态背景与导航器外壳，避免拖动过断点反复销毁重建 RepaintBoundary
  final GlobalKey _pageAreaKey = GlobalKey();

  /// 抽屉里当前选中的页签
  _AccountTab _accountTab = _AccountTab.profile;
  StageDirection _accountTabDirection = StageDirection.fromRight.scaled(0.75);

  bool _leftDrawerOpen = false;
  bool _rightDrawerOpen = false;
  bool get _anyDrawerOpen => _leftDrawerOpen || _rightDrawerOpen;

  /// 顶栏右键菜单的标准形态切换；移动端没有可拖的窗口
  WindowSizeController? _windowSize;

  /// 窄屏底部导航的全局占位控制器：各页面按需订阅避让高度与圆球停靠侧
  final ShellBottomNavController _bottomNavController =
      ShellBottomNavController();
  double _lastPortraitToastReserve = 0;
  bool? _lastSystemBarPortrait;
  bool? _lastSystemBarFullscreen;

  /// 顶栏面包屑的横向滚动：长了可以滚动查看整条路由栈

  // ── 导航配置 ──

  VoidCallback? get _topBackHandler {
    if (routeWatcher.stack.isEmpty) return null;
    final top = routeWatcher.stack.last;
    return top is CuPageRoute ? top.trailController.value.onBack : null;
  }

  List<PageTopBarSectionOption> get _topSectionOptions {
    if (routeWatcher.stack.isEmpty) return const [];
    final top = routeWatcher.stack.last;
    return top is CuPageRoute
        ? top.trailController.value.sectionOptions
        : const [];
  }

  bool get canPop =>
      _topBackHandler != null || _navigatorKey.currentState?.canPop() == true;

  /// 栈顶路由，导航栏高亮用；首帧栈还没建立时按主页算
  String get _currentRoute => routeWatcher.stack.isEmpty
      ? '/'
      : routeWatcher.stack.last.settings.name ?? '/';

  /// 栈底路由 = 这个栈的正式入口
  String get _currentRootRoute => routeWatcher.stack.isEmpty
      ? '/'
      : routeWatcher.stack.first.settings.name ?? '/';

  /// 返回键连按的判定窗口：两下之间超过它就算新的一轮（重新提醒）
  static const _backTwiceWindow = Duration(seconds: 2);

  /// 上一次按返回键的时刻；null = 还没按过
  DateTime? _lastBackPressedAt;

  static const Set<String> _rootRoutes = {
    '/',
    onlinePageRouteKey,
    '/mindustry_download',
    '/community_resources',
    '/setting',
    '/test',
  };

  List<RailSection> get _sections {
    final l10n = context.maybeL10n ?? AppL10n.current;
    return [
      RailSection(
        label: l10n.navSectionOverview,
        items: [
          RailItem(
            label: l10n.navHome,
            icon: CuIcons.home,
            selectedIcon: CuIcons.homeFilled,
            route: '/',
          ),
          RailItem(
            label: l10n.navOnline,
            icon: CuIcons.globe,
            selectedIcon: CuIcons.globeFilled,
            route: onlinePageRouteKey,
          ),
        ],
      ),
      RailSection(
        label: l10n.navSectionDiscover,
        items: [
          RailItem(
            label: l10n.navMindustry,
            icon: CuIcons.deployedCode,
            selectedIcon: CuIcons.deployedCodeFilled,
            route: '/mindustry_download',
          ),
          RailItem(
            label: l10n.navResources,
            icon: CuIcons.flame,
            selectedIcon: CuIcons.flameFilled,
            route: '/community_resources',
          ),
        ],
      ),
    ];
  }

  List<RailItem> get _items {
    final l10n = context.maybeL10n ?? AppL10n.current;
    return [
      RailItem(
        label: l10n.navSettings,
        icon: CuIcons.settings,
        selectedIcon: CuIcons.settingsFilled,
        route: '/setting',
      ),
      if (kDebugMode)
        RailItem(
          label: l10n.navTestPage,
          icon: CuIcons.terminal,
          route: '/test',
          debugOnly: true,
        ),
    ];
  }

  /// 面包屑里的段名：按当前语言映射；未登记回退路由 key
  String _labelOfRoute(String route) {
    final l10n = context.maybeL10n ?? AppL10n.current;
    final localized = localizedRouteLabel(route, l10n);
    if (localized == null) {
      debugPrint('顶栏没登记路由段名：$route');
    }
    return localized ?? route;
  }

  //导航栏根路由切换
  void _onRootNavigate(String route) {
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;

    // 同一入口下只是压了子页：回根页，保留根页状态
    final stack = routeWatcher.stack;
    if (stack.isNotEmpty && stack.first.settings.name == route) {
      navigator.popUntil((page) => page.isFirst);
      return;
    }

    // 换入口：清空子路由栈，从新入口重新开始
    navigator.pushNamedAndRemoveUntil(route, (_) => false);
  }

  /// 点面包屑里的中间段：直接退回那一层
  void _jumpToRoute(PageRoute<dynamic> route) {
    final navigator = _navigatorKey.currentState;
    if (navigator == null || !routeWatcher.stack.contains(route)) return;
    navigator.popUntil((page) => page == route);
  }

  late final routeWatcher = _RouteWatcher(_scheduleTrailRebuild);

  // ── 系统返回键 ──

  /// 安卓返回键与全面屏手势都走这里
  ///
  /// 子路由先返回一层；到了底层路由要**连按两下**：第一下只提醒，免得误触把启动器关掉。
  /// 第二下也不结束进程，只是退到后台（宿主通道的 `moveTaskToBack`）
  void _handleSystemBack(bool didPop, Object? result) {
    if (didPop) return;

    final scaffold = _scaffoldKey.currentState;
    if (scaffold != null) {
      if (scaffold.isEndDrawerOpen) {
        scaffold.closeEndDrawer();
        return;
      }
      if (scaffold.isDrawerOpen) {
        scaffold.closeDrawer();
        return;
      }
    }

    final backHandler = _topBackHandler;
    if (backHandler != null) {
      backHandler();
      return;
    }

    final navigator = _navigatorKey.currentState;
    if (navigator != null && navigator.canPop()) {
      unawaited(navigator.maybePop());
      return;
    }

    final now = DateTime.now();
    final last = _lastBackPressedAt;
    if (last == null || now.difference(last) > _backTwiceWindow) {
      _lastBackPressedAt = now;
      final l10n = context.maybeL10n ?? AppL10n.current;
      showToast(
        context: context,
        text: l10n.shellBackAgainToBackground,
        icon: CuIcons.logout,
        tone: CuNoticeTone.info,
      );
      return;
    }

    _lastBackPressedAt = null;
    unawaited(_moveTaskToBack());
  }

  static Future<void> _moveTaskToBack() async {
    try {
      await AndroidCall.moveTaskToBack();
    } on Object catch (error) {
      addLog(.warning, '退到后台失败：$error', tag: 'Host');
    }
  }

  // ── 路由监听 更新导航栏高亮与顶栏面包屑 ──

  /// 栈或页面回写变化后重建：统一延迟到帧后，避免在 build 里 setState
  void _scheduleTrailRebuild() {
    if (_trailRebuildScheduled) return;
    _trailRebuildScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _trailRebuildScheduled = false;
      if (mounted) setState(() {});
    });
  }

  bool _trailRebuildScheduled = false;

  /// 把当前路由栈展开成顶栏段：每条路由一段，页面回写的页内分项跟在它后面
  List<BreadcrumbSegment> _buildTrailSegments() {
    final entries = <RouteTrailEntry>[];
    for (final route in routeWatcher.stack) {
      final trail = route is CuPageRoute
          ? route.trailController.value
          : const PageTopBarTrail();
      final args = route.settings.arguments;
      final title = args is Map && args['title'] is String
          ? args['title'] as String
          : null;
      entries.add(
        RouteTrailEntry(
          route: route,
          label: _labelOfRoute(route.settings.name ?? ''),
          suffix: trail.suffix ?? title,
          sections: trail.sections,
        ),
      );
    }
    return buildBreadcrumb(entries);
  }

  void _handleDragFile(DropDoneDetails d) async {
    //拖入是全局入口，拿不到"正在看的版本"，目标跟随启动页当前选中的版本——
    //隔离版本会落到它自己的数据目录，未选版本才落默认数据目录
    await showResourceImporter(
      d.files.map((it) => it.path).toList(),
      mindustry: config.versionOptions.selectedVersion,
      allowTargetSelection: true,
    );
  }

  // ── 构建 ──

  /// 竖屏顶栏的页名：取标记为当前的那段，没有标记就用最后一段
  String _pageTitleOf(List<ShellBreadcrumb> crumbs) {
    if (_topBackHandler != null && crumbs.isNotEmpty && crumbs.last.boxed) {
      return crumbs.last.label;
    }
    for (final crumb in crumbs.reversed) {
      if (crumb.current) return crumb.label;
    }
    return crumbs.isEmpty ? '' : crumbs.last.label;
  }

  /// 竖屏顶栏的返回键：没有左栏，返回入口挪到顶栏左侧
  void _popRoute() {
    final backHandler = _topBackHandler;
    if (backHandler != null) {
      backHandler();
      return;
    }
    final navigator = _navigatorKey.currentState;
    if (navigator != null) unawaited(navigator.maybePop());
  }

  /// 顶栏右键菜单：形态切换 + 最小化 / 收纳托盘 / 关闭
  void _showTopBarMenu(Offset globalPosition) {
    if (!isDesktop) return;
    final l10n = context.maybeL10n ?? AppL10n.current;
    final form = WindowSizeController.formFor(
      MediaQuery.sizeOf(context),
    );
    ContextMenu.show(
      context: context,
      position: globalPosition,
      entries: [
        ContextMenuAction(
          label: l10n.shellWinFormNarrow,
          icon: Icons.crop_portrait_rounded,
          checked: form == WindowForm.narrow,
          onSelected: () => _switchWindowForm(WindowForm.narrow),
        ),
        ContextMenuAction(
          label: l10n.shellWinFormStandard,
          icon: Icons.crop_landscape_rounded,
          checked: form == WindowForm.standard,
          onSelected: () => _switchWindowForm(WindowForm.standard),
        ),
        ContextMenuAction(
          label: l10n.shellWinFormWide,
          icon: Icons.aspect_ratio_rounded,
          checked: form == WindowForm.wide,
          onSelected: () => _switchWindowForm(WindowForm.wide),
        ),
        const ContextMenuDivider(),
        ContextMenuAction(
          label: l10n.shellWinMinimize,
          icon: CuIcons.remove,
          onSelected: _minimizeWindow,
        ),
        ContextMenuAction(
          label: l10n.shellWinHideToTray,
          icon: CuIcons.chevronDown,
          onSelected: _hideWindowToTray,
        ),
        ContextMenuAction(
          label: l10n.shellWinCloseCopper,
          icon: CuIcons.close,
          danger: true,
          onSelected: _closeWindow,
        ),
      ],
    );
  }

  void _switchWindowForm(WindowForm form) {
    final injected = widget.windowActions?.switchForm;
    if (injected != null) {
      unawaited(injected(form));
      return;
    }
    final controller = _windowSize;
    if (controller != null) unawaited(controller.switchTo(form: form));
  }

  void _minimizeWindow() {
    final injected = widget.windowActions?.minimize;
    if (injected != null) {
      unawaited(injected());
      return;
    }
    unawaited(windowManager.minimize());
  }

  void _hideWindowToTray() {
    final injected = widget.windowActions?.hideToTray;
    if (injected != null) {
      unawaited(injected());
      return;
    }
    unawaited(LauncherTray.instance.hideToTray());
  }

  void _closeWindow() {
    final injected = widget.windowActions?.close;
    if (injected != null) {
      unawaited(injected());
      return;
    }
    unawaited(windowManager.close());
  }

  Widget _buildTopbar() {
    final segments = _buildTrailSegments();
    final topSectionOptions = _topSectionOptions;
    final currentRouteIndex = segments.lastIndexWhere(
      (s) => s is RouteBreadcrumb && s.isCurrent,
    );
    final lastBoxedIndex = segments.lastIndexWhere((s) => s is InPageBreadcrumb);
    final attachMenuIndex =
        currentRouteIndex >= 0 && lastBoxedIndex > currentRouteIndex
            ? lastBoxedIndex
            : -1;
    final crumbs = <ShellBreadcrumb>[
      for (var i = 0; i < segments.length; i++)
        switch (segments[i]) {
          RouteBreadcrumb(:final label, :final route, :final isCurrent) =>
            ShellBreadcrumb(
              label,
              onTap: isCurrent ? null : () => _jumpToRoute(route),
              current: isCurrent,
            ),
          InPageBreadcrumb(:final label) => ShellBreadcrumb(
            label,
            boxed: true,
            menuOptions: i == attachMenuIndex ? topSectionOptions : const [],
          ),
        },
    ];
    final isPortrait = AppBreakpoints.isPortraitLayout(
      MediaQuery.sizeOf(context),
    );

    return AnimatedBuilder(
      animation: Listenable.merge([
        AccountManager.instance.snapshot,
        MdtbbsNotificationService.instance.items,
      ]),
      builder: (context, _) {
        final l10n = context.maybeL10n ?? AppL10n.current;
        final account = AccountManager.instance.snapshot.value;
        return ShellTopBar(
          crumbs: crumbs,
          accountName: account.loggedIn
              ? (account.username ?? l10n.shellAccountSignedIn)
              : l10n.shellAccountSignedOut,
          avatarUrl: account.avatarUrl,
          unread: MdtbbsNotificationService.instance.unreadCount,
          onWindowMenu: _showTopBarMenu,
          isPortrait: isPortrait,
          canPop: canPop,
          onBack: _popRoute,
          pageTitle: _pageTitleOf(crumbs),
          titleMenuOptions: _topSectionOptions,
          onAccountTap: () {
            _scaffoldKey.currentState?.openDrawer();
            // 头像在 /me 里，还没读过资料就先补一次
            final accounts = AccountManager.instance;
            if (accounts.isLoggedIn && accounts.account == null) {
              unawaited(accounts.loadAccount());
            }
          },
        );
      },
    );
  }

  /// Android 竖屏强制常显系统状态栏，横屏才跟随设置里的全屏开关
  void _syncSystemBarsIfNeeded({required bool isPortrait}) {
    if (!Platform.isAndroid) return;
    final wantFullscreen = config.setting.personalizationOptions.fullscreen;
    if (_lastSystemBarPortrait == isPortrait &&
        _lastSystemBarFullscreen == wantFullscreen) {
      return;
    }
    _lastSystemBarPortrait = isPortrait;
    _lastSystemBarFullscreen = wantFullscreen;
    final mode = (!isPortrait && wantFullscreen)
        ? SystemUiMode.immersiveSticky
        : SystemUiMode.edgeToEdge;
    unawaited(SystemChrome.setEnabledSystemUIMode(mode));
  }

  void _closeAccountDrawer() {
    _scaffoldKey.currentState?.closeDrawer();
  }

  void _selectAccountTab(_AccountTab next) {
    if (_accountTab == next) return;
    final forward = next.index > _accountTab.index;
    setState(() {
      _accountTabDirection = StageDirection.horizontal(
        forward: forward,
      ).scaled(0.75);
      _accountTab = next;
    });
  }

  static double _drawerWidth(double viewportWidth) {
    final isNarrow = viewportWidth < 420;
    return isNarrow
        ? viewportWidth
        : (viewportWidth * 0.42).clamp(360.0, 620.0).toDouble();
  }

  /// 左侧账户抽屉：与右侧信息抽屉对齐（固定顶栏 + 分割线 + 独立滚动内容区 + 舞台错峰）
  Widget _buildAccountDrawer() {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    final l10n = context.maybeL10n ?? AppL10n.current;
    final width = MediaQuery.sizeOf(context).width;
    final isNarrow = width < 420;
    final drawerWidth = _drawerWidth(width);
    return Drawer(
      backgroundColor: colors.pageBackground,
      width: drawerWidth,
      elevation: 2,
      shadowColor: Colors.black,
      shape: const RoundedRectangleBorder(),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: isNarrow
              ? null
              : Border(
                  right: BorderSide(
                    color: colors.border,
                    width: AppBorderWidth.hairline,
                  ),
                ),
        ),
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape):
                _closeAccountDrawer,
          },
          child: Focus(
            autofocus: true,
            child: SafeArea(
              child: _DrawerEntranceScope(
                direction: StageDirection.fromLeft.scaled(0.55),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        isNarrow ? AppSpacing.group : AppSpacing.section,
                        AppSpacing.group,
                        AppSpacing.group,
                        AppSpacing.group,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: AppSpacing.related,
                        children: [
                          StageItem(
                            slot: 0,
                            mode: StageItemMode.staged,
                            transitionBuilder: StageTransitions.depthSlide(
                              distance: 16,
                              enterBegin: 0.985,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                if (isNarrow) ...[
                                  CuIconButton(
                                    key: const ValueKey('account-drawer-close'),
                                    icon: CuIcons.close,
                                    hint: l10n.shellAccountDrawerCloseHint,
                                    size: 32,
                                    iconSize: 18,
                                    onTap: _closeAccountDrawer,
                                  ),
                                  const SizedBox(width: AppSpacing.related),
                                ],
                                Expanded(
                                  child: Text(
                                    l10n.shellAccountDrawerTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        (isNarrow
                                                ? theme.textTheme.titleSmall
                                                : theme.textTheme.titleMedium)
                                            ?.copyWith(
                                              color: colors.itemPrimary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          StageItem(
                            slot: 1,
                            mode: StageItemMode.staged,
                            transitionBuilder: StageTransitions.depthSlide(
                              distance: 16,
                              enterBegin: 0.985,
                            ),
                            child: _buildAccountNav(drawerWidth),
                          ),
                        ],
                      ),
                    ),
                    Divider(
                      height: AppBorderWidth.hairline,
                      thickness: AppBorderWidth.hairline,
                      color: colors.border,
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) => SectionStage.section(
                          stageId: _accountTab.index,
                          direction: _accountTabDirection,
                          parentSlotOffset: 2,
                          child: SizedBox(
                            width: constraints.maxWidth,
                            height: constraints.maxHeight,
                            child: _buildAccountTabContent(),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 抽屉顶部四个页签：账户 / 好友 / 云存档 / 通知
  Widget _buildAccountNav(double drawerWidth) {
    final showIcons = drawerWidth >= 460;
    return ValueListenableBuilder<List<MdtbbsNoticeItem>>(
      valueListenable: MdtbbsNotificationService.instance.items,
      builder: (context, _, _) {
        final l10n = context.maybeL10n ?? AppL10n.current;
        final unread = MdtbbsNotificationService.instance.unreadCount;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            CuSegment(
              key: const ValueKey('account-drawer-nav'),
              options: [
                l10n.shellAccountTabAccount,
                l10n.shellAccountTabFriends,
                l10n.shellAccountTabCloud,
                l10n.shellAccountTabNotices,
              ],
              icons: showIcons
                  ? const [
                      CuIcons.person,
                      CuIcons.community,
                      CuIcons.cloud,
                      CuIcons.bell,
                    ]
                  : null,
              value: _accountTab.index,
              onChanged: (index) => _selectAccountTab(_AccountTab.values[index]),
            ),
            if (unread > 0)
              Positioned(
                top: -4,
                right: 4,
                child: IgnorePointer(
                  child: CuCountBadge(
                    count: unread,
                    tone: CuBadgeTone.danger,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// 抽屉里那一块内容：四个页签各自就是一个现成的页面（内嵌模式不自带滚动）
  Widget _buildAccountTabContent() => switch (_accountTab) {
    _AccountTab.profile => const AccountPage(embeddedInDrawer: true),
    _AccountTab.friends => FriendsPage(
      embeddedInDrawer: true,
      onGoToAccount: () => _selectAccountTab(_AccountTab.profile),
    ),
    _AccountTab.cloud => const CloudOverviewPage(embeddedInDrawer: true),
    _AccountTab.notices => const NotificationsPage(embeddedInDrawer: true),
  };

  Widget _buildNavigator() {
    Widget child = Navigator(
      key: PageKeyProvider.navigatorKey,
      initialRoute: '/',
      observers: [routeWatcher],
      onGenerateRoute: _buildRoute,
    );
    return child;
  }

  /// 内容区本体：全局动态背景 + 页面导航器
  ///
  /// 背景铺满整块内容区，只有导航器让开 [bottomInset]；
  /// 竖屏时这一段就是底部浮岛的避让高度
  Widget _buildPage({
    required bool isPortrait,
    required EdgeInsets safe,
    required double bottomInset,
  }) {
    return ListenableBuilder(
      key: _pageAreaKey,
      listenable: Listenable.merge([
        DynamicBackground.styleNotifier,
        DynamicBackground.motionNotifier,
      ]),
      builder: (_, _) => DynamicBackground(
        style: DynamicBackground.styleNotifier.value,
        motion: DynamicBackground.motionNotifier.value,
        child: Padding(
          // 竖屏左右安全区已由外层整块内容让开，这里只让底部浮岛；横屏照旧
          padding: isPortrait
              ? EdgeInsets.only(bottom: bottomInset)
              : EdgeInsets.only(
                  top: safe.top,
                  right: safe.right,
                  bottom: safe.bottom,
                ),
          child: _buildNavigator(),
        ),
      ),
    );
  }

  void _syncBottomNavToToast() {
    final nav = _bottomNavController.value;
    if (nav.active) {
      _lastPortraitToastReserve = nav.bottomReserve;
      if (ToastManager.extraBottomReserve.value != nav.bottomReserve) {
        ToastManager.extraBottomReserve.value = nav.bottomReserve;
      }
      return;
    }
    if (_lastPortraitToastReserve > 0) {
      _lastPortraitToastReserve = 0;
      if (ToastManager.extraBottomReserve.value != 0) {
        ToastManager.extraBottomReserve.value = 0;
      }
    }
  }

  /// 抽屉里的内容想「跳到某页并收起抽屉」时走 [AppNavigation]（避免和页面互相 import）
  StreamSubscription<List<Task>>? _taskSub;

  void _syncLaunchBackgroundAcceleration(List<Task> tasks) {
    final launching = tasks.any(
      (t) =>
          t is LaunchMindustryTask &&
          t is! TakeoverSessionTask &&
          (t.status == TaskStatus.process || t.status == TaskStatus.pending) &&
          !t.reachedMainMenu,
    );
    DynamicBackground.setLaunchAcceleratingFor(this, launching);
  }

  @override
  void initState() {
    super.initState();
    _bottomNavController.addListener(_syncBottomNavToToast);
    DynamicBackground.syncFromConfig();
    _syncLaunchBackgroundAcceleration(taskManager.currentTasks);
    _taskSub = taskManager.stream.listen(_syncLaunchBackgroundAcceleration);
    if (isDesktop) _windowSize = WindowSizeController();
    AppNavigation.handler = (route) {
      _scaffoldKey.currentState?.closeDrawer();
      _onRootNavigate(route);
    };
    AppNavigation.pushHandler = (route, arguments) {
      _scaffoldKey.currentState?.closeDrawer();
      _navigatorKey.currentState?.pushNamed(route, arguments: arguments);
    };
  }

  @override
  void dispose() {
    _taskSub?.cancel();
    _taskSub = null;
    DynamicBackground.setLaunchAcceleratingFor(this, false);
    _bottomNavController.removeListener(_syncBottomNavToToast);
    if (_lastPortraitToastReserve > 0) {
      _lastPortraitToastReserve = 0;
      ToastManager.extraBottomReserve.value = 0;
    }
    _windowSize?.dispose();
    _windowSize = null;
    _bottomNavController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    Widget shell = Scaffold(
      key: _scaffoldKey,
      // 键盘不改启动器尺寸：输入法内边距由辅助输入条承接，页面自己不跟着缩
      resizeToAvoidBottomInset: false,
      backgroundColor: colors.pageBackground,
      onDrawerChanged: (isOpened) {
        if (_leftDrawerOpen != isOpened) {
          setState(() => _leftDrawerOpen = isOpened);
        }
      },
      onEndDrawerChanged: (isOpened) {
        if (_rightDrawerOpen != isOpened) {
          setState(() => _rightDrawerOpen = isOpened);
        }
      },
      drawer: _buildAccountDrawer(),
      endDrawer: Builder(
        builder: (context) {
          final width = MediaQuery.sizeOf(context).width;
          final isNarrow = width < 420;
          final endDrawerWidth = _drawerWidth(width);
          return Drawer(
            backgroundColor: colors.pageBackground,
            width: endDrawerWidth,
            elevation: 2,
            shadowColor: Colors.black,
            shape: const RoundedRectangleBorder(),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: isNarrow
                    ? null
                    : Border(
                        left: BorderSide(
                          color: colors.border,
                          width: AppBorderWidth.hairline,
                        ),
                      ),
              ),
              child: const InfoList(),
            ),
          );
        },
      ),
      // 用局部 Overlay 承载主壳体：使侧栏拖拽调宽的 OverlayPortal 位于 Scaffold
      // 左右抽屉之下，抽屉打开时遮罩层与抽屉天然拦截指针，杜绝事件透传。
      body: Overlay.wrap(
        child: ValueListenableBuilder<bool>(
          valueListenable: LauncherTray.instance.isWindowHidden,
          builder: (context, isHidden, _) =>
              TickerMode(enabled: !isHidden, child: _buildShellBody()),
        ),
      ),
    );

    if (isDesktop) {
      return DragFileField(onDragDone: _handleDragFile, child: shell);
    }
    // 桌面端没有系统返回键；移动端把它接管过来
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: _handleSystemBack,
      child: shell,
    );
  }

  Widget _buildShellBody() {
    // 刘海 / 挖孔与系统栏：取 viewPadding（不随输入法变）让开安全区；
    // 让开的那几条由各自那块的底色继续铺满，别在外围围出一圈生硬的边
    final safe = MediaQuery.viewPaddingOf(context);
    final colors = AppColors.of(context);
    // 内容区圆角：竖屏四角都裁，横屏只圆左上角；竖屏描边只留上边（带两个圆角弧）
    const contentRadius = AppRadius.panel;
    const contentShape = AppRadius.panelShape;
    final isPortrait = AppBreakpoints.isPortraitLayout(
      MediaQuery.sizeOf(context),
    );
    _syncSystemBarsIfNeeded(isPortrait: isPortrait);

    final rail = IgnorePointer(
      ignoring: _anyDrawerOpen,
      child: NavigationRail(
        navigatorKey: _navigatorKey,
        currentRoute: _currentRoute,
        currentRootRoute: _currentRootRoute,
        sections: _sections,
        itemsAtBottom: _items,

        onNavigate: _onRootNavigate,
      ),
    );

    // 竖屏内容铺到窗口底部，导航浮岛压在内容之上；
    // 导航器不再全局硬垫底，具体页面按需通过 ShellBottomNavSpacer / ShellBottomNavAvoidance 避让
    if (!isPortrait && _bottomNavController.value.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _bottomNavController.clear();
      });
    }
    final page = ShellBottomNavScope(
      controller: _bottomNavController,
      child: _buildPage(isPortrait: isPortrait, safe: safe, bottomInset: 0),
    );

    if (isPortrait) {
      return ColoredBox(
        color: colors.cardBackground,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.only(
                left: safe.left,
                right: safe.right,
                top: safe.top,
              ),
              child: _buildTopbar(),
            ),
            Expanded(
              // 内容卡片与浮岛一起让开侧向安全区，四角与描边不会压进挖孔 / 折痕；
              // 整块一起让，浮岛仍与内容同宽居中，不另外单独挪
              child: Padding(
                padding: EdgeInsets.only(left: safe.left, right: safe.right),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: contentShape,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          page,
                          // 竖屏四角真实裁剪；描边只沿上边与两个圆角弧走，左右与下边不画
                          const IgnorePointer(
                            child: ShellContentEdge.shape(
                              borderRadius: contentShape,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // 竖屏底部系统手势防误触区：吸收贴边上滑，避免拉出任务列表时误滚页面
                    if (safe.bottom > 0)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: safe.bottom.clamp(16.0, 48.0),
                        child: GestureDetector(
                          key: const ValueKey('portrait_bottom_gesture_guard'),
                          behavior: HitTestBehavior.opaque,
                          onVerticalDragStart: (_) {},
                          onVerticalDragUpdate: (_) {},
                          child: const SizedBox.expand(),
                        ),
                      ),
                    // 浮岛不参与布局，压在内容之上，随收纳状态自己变形
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: ShellBottomNav(
                        sections: _sections,
                        itemsAtBottom: _items,
                        currentRootRoute: _currentRootRoute,
                        onNavigate: _onRootNavigate,
                        insetsController: _bottomNavController,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final body = Row(
      children: [
        Padding(
          padding: EdgeInsets.only(
            left: safe.left,
            top: safe.top,
            bottom: safe.bottom,
          ),
          child: rail,
        ),
        Expanded(
          child: Column(
            children: [
              _buildTopbar(),
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(contentRadius),
                      ),
                      child: page,
                    ),
                    // 内容容器描边：只压左边 + 上边，跟着左上圆角
                    const IgnorePointer(
                      child: ShellContentEdge(cornerRadius: contentRadius),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
    return ColoredBox(color: colors.cardBackground, child: body);
  }

  // ── 页面过渡 ──

  /// 统一路由转场：前进 440ms / 返回 380ms
  /// - 前进：旧页 0.00~0.36 按层退清，退场期间屏蔽点击；新页 0.28~0.62 舞台浮现并接力页内槽位
  /// - 返回：顶层 1.00~0.60 按层退清，底层旧页 0.66~0.00 优雅落回
  Route<dynamic> _buildRoute(RouteSettings setting) {
    final page = routeMap[setting.name] ?? _NotFoundPage();
    final trailController = PageTopBarController();
    final transitionKind = _rootRoutes.contains(setting.name)
        ? CuTransitionKind.rootSwitch
        : CuTransitionKind.pushDrill;
    final coverTransitionKind = ValueNotifier<CuTransitionKind>(transitionKind);

    return CuPageRoute(
      settings: setting,
      trailController: trailController,
      transitionKind: transitionKind,
      coverTransitionKind: coverTransitionKind,
      pageBuilder: (_, animation, secondaryAnimation) =>
          ValueListenableBuilder<CuTransitionKind>(
            valueListenable: coverTransitionKind,
            builder: (_, coverKind, scopedPage) => PageEntranceScope(
              animation: animation,
              secondaryAnimation: secondaryAnimation,
              transitionKind: transitionKind,
              coverTransitionKind: coverKind,
              child: scopedPage!,
            ),
            // 空白点击由 CuPageRoute 统一吞掉（含转场期间），这里只挂顶栏回写通道
            child: PageTopBarScope(controller: trailController, child: page),
          ),
      transitionsBuilder: (_, animation, secondaryAnimation, child) =>
          ValueListenableBuilder<CuTransitionKind>(
            valueListenable: coverTransitionKind,
            builder: (_, coverKind, layerChild) => _CuRouteTransitionLayer(
              animation: animation,
              secondaryAnimation: secondaryAnimation,
              isDrill: transitionKind == CuTransitionKind.pushDrill,
              coverIsDrill: coverKind == CuTransitionKind.pushDrill,
              child: layerChild!,
            ),
            child: child,
          ),
    );
  }
}

/// 持有路由 CurvedAnimation 并在销毁时释放，防止 rebuild 在路由动画对象上泄漏 listener
class _CuRouteTransitionLayer extends StatefulWidget {
  const _CuRouteTransitionLayer({
    required this.animation,
    required this.secondaryAnimation,
    required this.isDrill,
    required this.coverIsDrill,
    required this.child,
  });

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final bool isDrill;
  final bool coverIsDrill;
  final Widget child;

  @override
  State<_CuRouteTransitionLayer> createState() =>
      _CuRouteTransitionLayerState();
}

class _CuRouteTransitionLayerState extends State<_CuRouteTransitionLayer> {
  late CurvedAnimation _enterOpacityCurve;
  late CurvedAnimation _enterMotionCurve;
  late CurvedAnimation _coverOpacityCurve;
  late CurvedAnimation _coverMotionCurve;

  late Animation<double> _exitOpacity;
  late Animation<double> _exitScale;
  late Animation<Offset> _enterSlide;
  late Animation<double> _enterScale;
  late Animation<Offset> _exitSlide;

  @override
  void initState() {
    super.initState();
    _initCurves();
  }

  @override
  void didUpdateWidget(covariant _CuRouteTransitionLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation ||
        oldWidget.secondaryAnimation != widget.secondaryAnimation ||
        oldWidget.isDrill != widget.isDrill ||
        oldWidget.coverIsDrill != widget.coverIsDrill) {
      _disposeCurves();
      _initCurves();
    }
  }

  void _initCurves() {
    // 对齐「柔和推入」总时长 610ms：旧页 0~45% 加速离场、新页 25~100% 标准减速入场（60% 早显影）
    _enterOpacityCurve = CurvedAnimation(
      parent: widget.animation,
      curve: const Interval(0.25, 0.55, curve: Curves.easeOutCubic),
      reverseCurve: const Interval(0.55, 0.94, curve: Curves.easeOutCubic),
    );
    _enterMotionCurve = CurvedAnimation(
      parent: widget.animation,
      curve: const Interval(0.25, 1.0, curve: Curves.easeOutCubic),
      reverseCurve: const Interval(0.55, 1.0, curve: Curves.easeOutCubic),
    );
    _coverOpacityCurve = CurvedAnimation(
      parent: widget.secondaryAnimation,
      curve: const Interval(0.0, 0.45, curve: Curves.easeInCubic),
      reverseCurve: const Interval(0.0, 0.75, curve: Curves.easeInCubic),
    );
    _coverMotionCurve = CurvedAnimation(
      parent: widget.secondaryAnimation,
      curve: const Interval(0.0, 0.45, curve: Curves.easeInCubic),
      reverseCurve: const Interval(0.0, 0.75, curve: Curves.easeInCubic),
    );

    _enterSlide = Tween<Offset>(
      begin: widget.isDrill
          ? const Offset(0.014, 0.0)
          : const Offset(0.0, 0.012),
      end: Offset.zero,
    ).animate(_enterMotionCurve);
    _enterScale = Tween<double>(
      begin: 0.992,
      end: 1.0,
    ).animate(_enterMotionCurve);

    _exitOpacity = Tween<double>(
      begin: 1.0,
      end: 0.0,
    ).animate(_coverOpacityCurve);
    _exitScale = Tween<double>(
      begin: 1.0,
      end: 0.986,
    ).animate(_coverMotionCurve);
    _exitSlide = Tween<Offset>(
      begin: Offset.zero,
      end: widget.coverIsDrill
          ? const Offset(-0.012, 0.0)
          : const Offset(0.0, -0.010),
    ).animate(_coverMotionCurve);
  }

  void _disposeCurves() {
    _enterOpacityCurve.dispose();
    _enterMotionCurve.dispose();
    _coverOpacityCurve.dispose();
    _coverMotionCurve.dispose();
  }

  @override
  void dispose() {
    _disposeCurves();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.secondaryAnimation,
      builder: (_, inner) => IgnorePointer(
        ignoring: widget.secondaryAnimation.value > 0.01,
        child: inner,
      ),
      child: FadeTransition(
        opacity: _exitOpacity,
        child: SlideTransition(
          position: _exitSlide,
          child: ScaleTransition(
            scale: _exitScale,
            child: FadeTransition(
              opacity: _enterOpacityCurve,
              child: SlideTransition(
                position: _enterSlide,
                child: ScaleTransition(scale: _enterScale, child: widget.child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════
// 路由监听器
// ════════════════════════════════════════════

/// 维护内层导航的实际路由栈，并把页面回写的顶栏变化转成重建
///
/// Navigator 没有公开的栈读取接口，这里按 push / pop / replace / remove 自己记账；
/// [pushNamedAndRemoveUntil] 是「先 push 新的，再 remove 旧的」，同一条记账规则就能处理
class _RouteWatcher extends RouteObserver {
  _RouteWatcher(this.onChanged);

  final VoidCallback onChanged;

  /// 当前内层导航栈，顺序就是路由层级
  final List<PageRoute<dynamic>> stack = [];

  @override
  void didPush(Route route, Route? previousRoute) {
    if (route is PageRoute<dynamic>) {
      stack.add(route);
      _listenTrail(route);
      _logStack();
      if (previousRoute != null) {
        DynamicBackground.triggerRouteBoost(duration: route.transitionDuration);
      }
    }
    onChanged();
  }

  @override
  void didPop(Route route, Route? previousRoute) {
    if (route is PageRoute<dynamic>) {
      _drop(route);
      _logStack();
      DynamicBackground.triggerRouteBoost(
        duration: route.reverseTransitionDuration,
      );
    }
    onChanged();
  }

  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    if (oldRoute is PageRoute<dynamic>) _drop(oldRoute);
    if (newRoute is PageRoute<dynamic>) {
      stack.add(newRoute);
      _listenTrail(newRoute);
      _logStack();
      DynamicBackground.triggerRouteBoost(
        duration: newRoute.transitionDuration,
      );
    }
    onChanged();
  }

  @override
  void didRemove(Route route, Route? previousRoute) {
    if (route is PageRoute<dynamic>) {
      _drop(route);
      _logStack();
    }
    onChanged();
  }

  void _listenTrail(PageRoute<dynamic> route) {
    if (route is CuPageRoute) {
      route.trailController.addListener(_onTrailChanged);
    }
  }

  void _drop(PageRoute<dynamic> route) {
    stack.remove(route);
    if (route is CuPageRoute) {
      route.trailController.removeListener(_onTrailChanged);
    }
  }

  /// 页面改后缀 / 页内分项：不重记日志，只通知重建
  void _onTrailChanged() => onChanged();

  void _logStack() {
    final path = stack.map((route) => route.settings.name ?? '?').join(' > ');
    addLog(.debug, '路由栈：$path', tag: 'Route');
  }
}

/// 路由未匹配时的缺省页
class _NotFoundPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final l10n = context.maybeL10n ?? AppL10n.current;
    return Center(
      child: Text(
        l10n.shellPageNotFound,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
    );
  }
}

/// 抽屉开启时的渐进入场舞台：让左抽屉与右抽屉保持对称的入场节拍
class _DrawerEntranceScope extends StatefulWidget {
  const _DrawerEntranceScope({
    required this.direction,
    required this.child,
  });

  final StageDirection direction;
  final Widget child;

  @override
  State<_DrawerEntranceScope> createState() => _DrawerEntranceScopeState();
}

class _DrawerEntranceScopeState extends State<_DrawerEntranceScope>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motionEnabled = cuStageMotionEnabled(context);
    if (!_started) {
      _started = true;
      if (motionEnabled) {
        _controller.forward(from: 0);
      } else {
        _controller.value = 1.0;
      }
    } else if (!motionEnabled && _controller.isAnimating) {
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StageScope(
      timeline: _controller,
      intervals: const StageTimeline.asymptotic(
        slotStart: 0.0,
        staggerBudget: 0.25,
        slotSpan: 0.60,
        halfPoint: 2.0,
      ),
      direction: widget.direction,
      inheritParent: false,
      child: widget.child,
    );
  }
}
