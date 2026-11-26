import 'dart:async';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/mindustry/player_colors.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_friends_models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_models.dart';
import 'package:copper_launcher/domain/account/account_manager.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_friends_service.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_friends_state.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_notification_service.dart';
import 'package:copper_launcher/ui/components/account/account_preview_rows.dart';
import 'package:copper_launcher/ui/components/animation/appear_item.dart';
import 'package:copper_launcher/ui/components/avatar/user_avatar.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/input/color_picker.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/components/tile/navigation_tile.dart';
import 'package:copper_launcher/ui/components/version/version_action_tile.dart';
import 'package:copper_launcher/ui/components/version/version_section_header.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/dialog/custom_animated_dialog.dart';
import 'package:copper_launcher/ui/page_framwork/list_view_page.dart';
import 'package:copper_launcher/ui/page_framwork/page_navigation_rail.dart';
import 'package:copper_launcher/ui/pages/account/cloud_overview_page.dart';
import 'package:copper_launcher/ui/pages/account/friends_page.dart';
import 'package:copper_launcher/ui/pages/account/notifications_page.dart';
import 'package:copper_launcher/ui/pages/cloud/version_cloud_save_page.dart';
import 'package:copper_launcher/ui/shell/app_navigation.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/format/date_time_format.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/launcher_tray.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const accountPageRouteKey = '/account';

/// 账户页的分区：顶栏胶囊 / 宽屏侧栏 / 分段内容共用同一份顺序
enum _AccountSection {
  profile('资料', Icons.badge_outlined, '游戏内名称、颜色与启动覆写'),
  friends('好友', Icons.people_outline, '在线状态与好友预览'),
  notices('通知', Icons.notifications_none, '好友请求与联机邀请'),
  cloud('云存档', Icons.cloud_outlined, '总开关、容量与版本云存档'),
  security('安全', Icons.shield_outlined, '登录状态与退出登录');

  const _AccountSection(this.label, this.icon, this.hint);

  /// 顶栏胶囊与内容卡标题用的短名
  final String label;

  final IconData icon;

  /// 宽屏侧栏条目的说明行
  final String hint;

  /// 侧栏 / 内容卡的完整名
  String get fullLabel => this == _AccountSection.security ? '安全与登录' : label;
}

/// 账户页：游戏内身份与社区账号都在这里，按分区切换内容
///
/// - 宽屏：卡片包裹的页内侧栏承载分区导航；标准 / 窄屏：顶栏胶囊切换
/// - 顶部身份卡汇总账号态与关键统计（好友 / 未读通知 / 云存档），
///   右侧主行动按登录态给登录或刷新
/// - 好友与通知只做预览（异步读取 / 服务推送），完整管理仍在各自页面
class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  /// 探针钩子：首轮分区入场是否已走完；走完之后新建的分区（如宽屏侧栏）直接硬切
  @visibleForTesting
  static bool firstEnterFinished = false;

  /// 探针钩子：分区切换次数
  @visibleForTesting
  static int sectionSwitches = 0;

  @visibleForTesting
  static void resetTestingHooks() {
    firstEnterFinished = false;
    sectionSwitches = 0;
  }

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage>
    with SingleTickerProviderStateMixin {
  /// 页面分区错峰入场：基准 24ms、逐块 +42ms（与版本选择页同一套）
  static const int _enterBaseDelayMs = 24;
  static const int _enterStepDelayMs = 42;
  static const Duration _sectionEnterDuration = Duration(milliseconds: 300);
  static const Duration _cardEnterDuration = Duration(milliseconds: 260);
  static const Offset _sectionEnterOffset = Offset(0, 0.06);

  /// 旧分区退场 120ms：只做淡出 + 轻上移，新分区自己按卡错峰入场
  static const Duration _contentExitDuration = Duration(milliseconds: 120);

  /// 宽屏页内侧栏宽（与版本选择页侧栏同宽）
  static const double _wideRailWidth = 204;

  /// 内容再窄就按「堆叠」排身份卡与设置行（账户抽屉里挂载时也会走到）
  static const double _stackedWidthBreakpoint = 640;

  static const double _railHeaderActionSize = 28;
  static const double _navActionSize = 36;

  final _nameController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  int _color = defaultPlayerColor;
  bool _override = true;
  bool _busy = false;

  /// 本次登录生成的授权链接：**不自动写剪贴板**，只在用户点「复制登录链接」时复制
  String? _authorizeUrl;

  _AccountSection _section = _AccountSection.profile;

  /// 分区内容代号：换区时自增，卡片错峰入场随之重播；窗口换档不自增（硬切不重播）
  int _sectionEpoch = 0;

  /// 首轮分区入场是否走完（620ms 后置位）
  bool _firstEnterDone = false;
  Timer? _firstEnterTimer;

  late final AnimationController _exitFade;
  late final CurvedAnimation _exitCurve;
  late final Animation<double> _exitOpacity;
  late final Animation<Offset> _exitSlide;

  /// 旧分区的退场层：换区前把旧内容拍一张静态快照，播完即清空
  Widget? _exitingContent;

  /// 云存档季度额度：登录后异步读，读不到就显示提示
  CloudSaveQuota? _quota;
  bool _loadingQuota = false;

  /// 云存档总开关缓存的当前值：文件读取不在 build 里做
  bool _cloudEnabled = false;

  bool _refreshing = false;
  bool _lastLoggedIn = false;

  /// 最近一次构建时的堆叠态：换区时用它给退场层拍同版式的静态快照
  bool _lastStacked = false;

  late final Listenable _repaint;

  AccountManager get _accounts => AccountManager.instance;
  MdtbbsFriendsService get _friends => MdtbbsFriendsService.instance;
  MdtbbsNotificationService get _notices => MdtbbsNotificationService.instance;

  AccountSnapshot get _account => _accounts.snapshot.value;
  FriendsState get _friendState => _friends.state.value;
  bool get _loggedIn => _account.loggedIn;

  @override
  void initState() {
    super.initState();
    _exitFade = AnimationController(vsync: this, duration: _contentExitDuration)
      ..addStatusListener(_onExitStatus);
    // 旧区用 easeOutCubic 淡出：前 40% 就掉到两成多，避免和新内容叠成一团
    _exitCurve = CurvedAnimation(parent: _exitFade, curve: Curves.easeOutCubic);
    _exitOpacity = ReverseAnimation(_exitCurve);
    // 同时往上让 3%（自身高度比例）：旧内容「往上退」，与从下方进来的新内容分开
    _exitSlide = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0, -0.03),
    ).animate(_exitCurve);
    _repaint = Listenable.merge([
      _accounts.snapshot,
      _friends.state,
      _notices.items,
    ]);
    _lastLoggedIn = _accounts.snapshot.value.loggedIn;
    _loadIdentity();
    _accounts.snapshot.addListener(_onAccountChanged);
    // 首轮入场总时长：末卡延迟（24 + 4×42）+ 260 ≈ 452ms，留余量后置位
    _firstEnterTimer = Timer(const Duration(milliseconds: 620), () {
      _firstEnterTimer = null;
      _firstEnterDone = true;
      AccountPage.firstEnterFinished = true;
    });
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(_bootstrap()),
    );
  }

  @override
  void dispose() {
    _accounts.snapshot.removeListener(_onAccountChanged);
    _exitingContent = null;
    _firstEnterTimer?.cancel();
    _firstEnterTimer = null;
    _scrollController.dispose();
    _exitFade
      ..removeStatusListener(_onExitStatus)
      ..dispose();
    _exitCurve.dispose();
    _nameController.dispose();
    super.dispose();
  }

  // ── 游戏内身份 ──

  void _loadIdentity() {
    final user = config.setting.currentGameUser;
    _nameController.text = user?.name ?? '';
    _color = resolvePlayerColor(user?.color ?? 0);
    _override =
        config.setting.getCustomSetting('game_user_override', true) == true;
  }

  void _saveIdentity() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      addNotice(icon: Icons.close, title: '保存失败', content: '游戏内名称不能为空');
      return;
    }

    // 全局一份身份：没有就建一条并选中
    var user = config.setting.currentGameUser;
    if (user == null) {
      user = GameUser(
        id: 'account_${DateTime.now().microsecondsSinceEpoch}',
        name: name,
        uuid: '',
        color: _color,
      );
      config.setting.gameUsers.add(user);
    }
    user.name = name;
    user.color = _color;
    config.setting.selectGameUser(user);
    config.save();

    addLog(
      .info,
      '游戏内身份：$name（颜色 ${_color.toRadixString(16)}）',
      tag: 'Account',
    );
    addNotice(icon: Icons.check, title: '已保存游戏内身份', content: name);
    if (mounted) setState(() {});
  }

  void _setOverride(bool value) {
    config.setting.customSetting['game_user_override'] = value;
    config.save();
    setState(() => _override = value);
  }

  /// 名字颜色：预设 16 色 + 自定义取色，都在一个弹窗里
  Future<void> _pickColor() async {
    final picked = await showAnimatedDialog<int>(
      context: context,
      pageBuilder: (_, _, _) => _ColorPaletteDialog(color: _color),
    );
    if (picked == null || !mounted) return;
    setState(() => _color = picked);
  }

  // ── 社区账号 ──

  void _onAccountChanged() {
    if (!mounted) return;
    final loggedIn = _account.loggedIn;
    final changed = loggedIn != _lastLoggedIn;
    _lastLoggedIn = loggedIn;
    setState(() {
      if (!loggedIn) {
        _quota = null;
        _cloudEnabled = false;
      }
    });
    if (changed && loggedIn) unawaited(_refreshData());
  }

  Future<void> _bootstrap() async {
    try {
      await _accounts.ensureRestored();
    } on Object catch (error) {
      addLog(
        .warning,
        '账户页恢复账号态失败：${removeNewlines('$error')}',
        tag: 'Account',
      );
    }
    if (!mounted) return;
    _lastLoggedIn = _account.loggedIn;
    _syncCloudEnabled();
    if (_loggedIn) unawaited(_refreshData());
    if (mounted) setState(() {});
  }

  /// 拉一次账号资料 + 好友 + 云端容量；登录态变化与刷新按钮都走这里
  Future<void> _refreshData() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      if (!_loggedIn) return;
      unawaited(_friends.load(force: true));
      await _loadProfile();
      await _loadQuota();
      _syncCloudEnabled();
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _loadProfile() async {
    try {
      await _accounts.loadAccount(force: true);
    } on Object catch (error) {
      addLog(.debug, '账户页读资料失败：${removeNewlines('$error')}', tag: 'Account');
    }
  }

  Future<void> _loadQuota() async {
    if (!_loggedIn) {
      if (mounted) setState(() => _quota = null);
      return;
    }
    if (mounted) setState(() => _loadingQuota = true);
    try {
      final token = await _accounts.ensureAccessToken();
      if (token == null) return;
      final quota = await CloudSaveService.quota(accessToken: token);
      if (!mounted) return;
      setState(() => _quota = quota);
    } on Object {
      // 容量读不到不影响总开关，静默；界面上会显示「读不到」
    } finally {
      if (mounted) setState(() => _loadingQuota = false);
    }
  }

  /// 云存档开关键按账号记，读文件不在 build 里做
  void _syncCloudEnabled() {
    final enabled = _loggedIn && CloudSaveService.globallyEnabled;
    if (!mounted || enabled == _cloudEnabled) return;
    setState(() => _cloudEnabled = enabled);
  }

  Future<void> _login() async {
    setState(() {
      _busy = true;
      // 新的一次登录换新的 PKCE 值，上一条链接已经作废
      _authorizeUrl = null;
    });
    try {
      await _accounts.login(
        onAuthorizeUrl: (url) {
          if (!mounted) return;
          setState(() => _authorizeUrl = url);
        },
      );
      if (!mounted) return;
      setState(() => _authorizeUrl = null);
      // 登录在系统浏览器里完成，回来时把启动器拉回前台
      await LauncherTray.instance.showMainWindow();
      addNotice(icon: Icons.check, title: '已登录 BBS');
      await _refreshData();
    } catch (error) {
      if (!mounted) return;
      addLog(.warning, 'BBS 登录失败：${removeNewlines('$error')}', tag: 'Account');
      addNotice(
        icon: Icons.close,
        title: '登录没成功',
        content: removeNewlines('$error'),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 浏览器没弹出来时的退路：登录地址不自动写剪贴板，用户点了才复制
  Future<void> _copyAuthorizeUrl() async {
    final url = _authorizeUrl;
    if (url == null) return;
    addLog(.info, '复制授权链接', tag: 'Account');
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    addNotice(
      icon: Icons.link,
      title: '登录链接已复制',
      content: '粘贴到浏览器地址栏即可继续登录；链接只在本次登录期间有效',
    );
  }

  /// 退出登录：二次确认后清掉账号态
  void _confirmLogout() {
    if (!_loggedIn) return;
    showConfirmationPopup(
      context: context,
      type: ConfirmationType.warning,
      title: '退出 BBS 账号？',
      content: '会撤销这个启动器的登录凭证并清掉本地账号信息；云端存档不受影响',
      action: () => unawaited(_logout()),
    );
  }

  Future<void> _logout() async {
    setState(() => _busy = true);
    try {
      await _accounts.logout();
    } on Object catch (error) {
      addLog(.warning, '退出登录失败：${removeNewlines('$error')}', tag: 'Account');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _quota = null;
          _cloudEnabled = false;
        });
        _lastLoggedIn = _account.loggedIn;
      }
    }
  }

  Future<void> _setCloudEnabled(bool enabled) async {
    await CloudSaveService.setGlobalEnabled(enabled);
    if (!mounted) return;
    setState(() => _cloudEnabled = CloudSaveService.globallyEnabled);
  }

  void _openFriendsPage() => AppNavigation.push(friendsPageRouteKey);

  void _openNoticesPage() => AppNavigation.push(notificationsPageRouteKey);

  void _openCloudOverview() => AppNavigation.push(cloudOverviewPageRouteKey);

  void _openCloudManagement() =>
      AppNavigation.push(versionCloudSavePageRouteKey);

  // ── 换区 ──

  void _selectSection(_AccountSection section) {
    if (section == _section) return;
    AccountPage.sectionSwitches++;
    setState(() {
      _beginExit();
      _section = section;
      _sectionEpoch++;
    });
    // 换区后回到新内容顶部：两段结构不同，沿用旧滚动位置会停在半截
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.jumpTo(0);
    });
  }

  /// 换区前先拍下旧内容：退场层淡出它，新内容自己按卡错峰入场
  void _beginExit() {
    _exitingContent = _buildSection(_lastStacked, animate: false);
    // 不在 build 期间启动控制器：等这一帧画完再播
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _exitFade.forward(from: 0);
    });
  }

  /// 退场播完就把快照摘掉，旧内容不再留在树上
  void _onExitStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || _exitingContent == null) return;
    if (!mounted) return;
    setState(() => _exitingContent = null);
  }

  // ── 构建 ──

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _repaint,
      builder: (context, _) {
        return MainPageLayout(
          usePageSwitcher: false,
          railSide: MainRailSide.left,
          narrowTopBar: _buildSectionTopBar(compact: true),
          standardTopBar: _buildSectionTopBar(compact: false),
          pageBuilder: (context, tier) => _buildPageBody(tier),
        );
      },
    );
  }

  /// 页面正文：宽屏把分区侧栏和主滚动区拼成一行，窄屏 / 标准只有主滚动区
  Widget _buildPageBody(MainLayoutTier tier) {
    final mainPane = _buildMainScrollPane(tier);
    if (tier != MainLayoutTier.wide) return mainPane;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildWideSectionRail(),
        Expanded(child: mainPane),
      ],
    );
  }

  /// 页内整块组件的错峰入场：fade + 轻微上移，延迟沿 24 / 42 递增
  ///
  /// [onceKey] 记在路由的 PageStorage 里：档位切换重建子树时直接硬切显示
  /// （opacity 恒 1），不会重播入场；首轮入场走完之后才出现的宽屏侧栏也硬切
  Widget _sectionEnter(String id, int order, Widget child) {
    return AppearItem(
      key: ValueKey('account-enter-$id'),
      onceKey: 'account-enter-$id',
      animate: !_firstEnterDone,
      duration: _sectionEnterDuration,
      delayMs: _enterBaseDelayMs + order * _enterStepDelayMs,
      offset: _sectionEnterOffset,
      curve: Curves.easeOutCubic,
      child: child,
    );
  }

  /// 顶栏：标准 / 窄屏没有页内侧栏，五个分区胶囊横排切换，右侧是刷新
  Widget _buildSectionTopBar({required bool compact}) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final horizontalPadding = compact ? AppSpacing.group : AppSpacing.section;

    final row = Row(
      spacing: AppSpacing.related,
      children: [
        if (!compact) ...[
          Icon(
            Icons.account_tree_outlined,
            size: AppIconSize.inline,
            color: colors.itemHint,
          ),
          Text(
            '分区',
            style: textTheme.labelMedium?.copyWith(color: colors.itemHint),
          ),
        ],
        Expanded(
          child: CuSingleChildScrollView(
            scrollDirection: Axis.horizontal,
            // 顶栏矮，滚动条会压在胶囊上；放不下时由两端渐隐提示可横向滚动
            showScrollbar: false,
            child: Row(
              spacing: AppSpacing.tight,
              children: [
                for (final section in _AccountSection.values)
                  CuChip(
                    key: ValueKey('account-section-chip-${section.name}'),
                    label: section.label,
                    icon: section.icon,
                    selected: section == _section,
                    onTap: () => _selectSection(section),
                  ),
              ],
            ),
          ),
        ),
        _buildIconAction(
          key: const ValueKey('account-topbar-refresh'),
          icon: Icons.refresh_rounded,
          hint: '刷新账户数据',
          onTap: () => unawaited(_refreshData()),
        ),
      ],
    );

    final bar = Container(
      key: const ValueKey('account-topbar'),
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        AppSpacing.tight,
        horizontalPadding,
        AppSpacing.tight,
      ),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: colors.border,
            width: AppBorderWidth.hairline,
          ),
        ),
      ),
      child: row,
    );
    return _sectionEnter('topbar', 0, bar);
  }

  /// 宽屏页内侧栏：标题行 + 右对齐刷新、分区列表、沉底操作与分割线
  Widget _buildWideSectionRail() {
    final colors = AppColors.of(context);
    final rail = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.related,
        AppSpacing.related,
        0,
        AppSpacing.related,
      ),
      child: Container(
        key: const ValueKey('account-rail-card'),
        // Row 给非 flex 子项的是松约束：卡片必须显式定宽，条目宽度才确定
        width: _wideRailWidth - AppSpacing.related,
        decoration: BoxDecoration(
          color: colors.cardBackground,
          borderRadius: AppRadius.panelShape,
          border: Border(
            left: BorderSide(
              color: colors.border,
              width: AppBorderWidth.hairline,
            ),
            top: BorderSide(
              color: colors.border,
              width: AppBorderWidth.hairline,
            ),
            bottom: BorderSide(
              color: colors.border,
              width: AppBorderWidth.hairline,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: colors.shadow,
              blurRadius: 12,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            VersionSectionHeader(
              key: const ValueKey('account-rail-header'),
              title: '账户分区',
              trailing: [
                _buildIconAction(
                  key: const ValueKey('account-rail-refresh'),
                  icon: Icons.refresh_rounded,
                  hint: '刷新账户数据',
                  size: _railHeaderActionSize,
                  onTap: () => unawaited(_refreshData()),
                ),
              ],
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.related,
                AppSpacing.related,
                AppSpacing.related,
                AppSpacing.tight,
              ),
            ),
            Expanded(
              child: PageNavigationRail(
                collapse: false,
                width: _wideRailWidth - AppSpacing.related,
                items: _buildRailTiles(),
                itemsAtBottom: _buildRailActions(),
              ),
            ),
          ],
        ),
      ),
    );
    return _sectionEnter('rail', 0, rail);
  }

  List<Widget> _buildRailTiles() {
    return [
      for (final section in _AccountSection.values)
        NavigationTile(
          key: ValueKey('account-rail-${section.name}'),
          icon: Icon(section.icon, size: AppIconSize.item),
          content: section.fullLabel,
          lable: section.hint,
          hint: section.fullLabel,
          selected: section == _section,
          onTap: () => _selectSection(section),
        ),
    ];
  }

  /// 宽屏侧栏底部操作：刷新 / 登录或退出，操作组上方补一条同口径分割线
  List<Widget> _buildRailActions() {
    final colors = AppColors.of(context);
    return [
      SizedBox(
        key: const ValueKey('account-rail-actions-divider'),
        height: AppBorderWidth.hairline,
        width: double.infinity,
        child: ColoredBox(color: colors.border),
      ),
      VersionActionTile(
        key: const ValueKey('account-rail-refresh-all'),
        icon: Icons.refresh_rounded,
        label: '刷新账户数据',
        onTap: () => unawaited(_refreshData()),
      ),
      if (_loggedIn)
        VersionActionTile(
          key: const ValueKey('account-rail-logout'),
          icon: Icons.logout,
          label: '退出登录',
          danger: true,
          onTap: _busy ? () {} : _confirmLogout,
        )
      else
        VersionActionTile(
          key: const ValueKey('account-rail-login'),
          icon: Icons.login,
          label: '登录 BBS',
          onTap: _busy ? () {} : _login,
        ),
    ];
  }

  /// 主滚动区：滚动条由 [CuListView] 内建绘制，传估计式偏移让 thumb 首帧就稳定
  Widget _buildMainScrollPane(MainLayoutTier tier) {
    final isPortrait = tier == MainLayoutTier.narrow;
    final pagePadding = isPortrait ? AppSpacing.group : AppSpacing.section;
    final leftPadding = tier == MainLayoutTier.wide
        ? AppSpacing.group
        : pagePadding;

    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth = (constraints.maxWidth - leftPadding - pagePadding)
            .clamp(200.0, double.infinity);
        final stacked = isPortrait || contentWidth < _stackedWidthBreakpoint;
        _lastStacked = stacked;
        final estimatedMax = _estimateMaxScrollExtent(
          tier: tier,
          stacked: stacked,
          viewportHeight: constraints.maxHeight,
        );

        return CuListView(
          // 档位切换会重建 / 重挂滚动区，用 PageStorage 找回原滚动位置
          key: const PageStorageKey<String>('account-main-scroll'),
          controller: _scrollController,
          showScrollbar: true,
          estimatedMaxScrollExtent: estimatedMax,
          padding: EdgeInsets.fromLTRB(
            leftPadding,
            pagePadding,
            pagePadding,
            AppSpacing.section,
          ),
          children: [
            _sectionEnter('identity', 0, _buildIdentityCard(stacked)),
            const SizedBox(height: AppSpacing.group),
            _buildSectionArea(stacked),
            const ShellBottomNavSpacer(),
          ],
        );
      },
    );
  }

  /// 身份卡高度预算（横屏一行、堆叠两行）
  static const double _identityCardHeightInline = 84;
  static const double _identityCardHeightStacked = 128;

  /// 卡尾操作行高度预算（说明 + 按钮）
  static const double _footerRowHeight = 56;

  /// 估计整页内容总高 → 估计最大滚动偏移，仅用于滚动条 thumb 长度
  ///
  /// 全部用页面已知的固定高度预算，不读真实布局，首帧就能给出稳定值；
  /// 误差只影响 thumb 长度、不影响滚动能力
  double _estimateMaxScrollExtent({
    required MainLayoutTier tier,
    required bool stacked,
    required double viewportHeight,
  }) {
    final pagePadding = tier == MainLayoutTier.narrow
        ? AppSpacing.group
        : AppSpacing.section;
    final rowHeight = stacked
        ? (VersionSettingRow.stackedHeight + VersionSettingRow.height) / 2
        : VersionSettingRow.height;
    // 一张分组卡：卡外标题行 + 卡内行高 × 行数 + 卡下外边距
    double cardOf(double bodyHeight) =>
        20 + AppSpacing.related + bodyHeight + AppSpacing.group;

    final friendState = _friendState;
    final double sectionHeight;
    switch (_section) {
      case _AccountSection.profile:
        sectionHeight = cardOf(rowHeight * 3 + VersionSettingRow.height);
      case _AccountSection.friends:
        final rows = !_loggedIn
            ? 1
            : (!friendState.loaded
                  ? 3
                  : friendState.friends.isEmpty
                  ? 1
                  : friendState.friends.length.clamp(1, 4) +
                        (friendState.friends.length > 4 ? 1 : 0));
        sectionHeight = cardOf(
          34 + rows * kAccountPreviewRowHeight + _footerRowHeight,
        );
      case _AccountSection.notices:
        final items = _notices.items.value.length;
        final rows = items == 0 ? 1 : items.clamp(1, 5);
        sectionHeight = cardOf(
          34 + rows * kAccountPreviewRowHeight + _footerRowHeight,
        );
      case _AccountSection.cloud:
        sectionHeight = cardOf(rowHeight * 4 + _footerRowHeight);
      case _AccountSection.security:
        sectionHeight = cardOf(rowHeight * 5);
    }

    final identityHeight = stacked
        ? _identityCardHeightStacked
        : _identityCardHeightInline;
    // 竖屏底部浮岛占位（ShellBottomNavSpacer 展开态）
    final bottomReserve = tier == MainLayoutTier.narrow ? 96.0 : 0.0;
    final contentHeight =
        pagePadding +
        identityHeight +
        AppSpacing.group +
        sectionHeight +
        AppSpacing.section;
    return (contentHeight + bottomReserve - viewportHeight).clamp(
      0.0,
      double.infinity,
    );
  }

  // ── 身份卡 ──

  Widget _buildIdentityCard(bool stacked) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final account = _account;
    final loggedIn = account.loggedIn;
    final gameUser = config.setting.currentGameUser;
    final name = loggedIn
        ? (account.username?.trim().isNotEmpty == true
              ? account.username!
              : '社区账号')
        : (gameUser?.name.trim().isNotEmpty == true ? gameUser!.name : '未登录');
    final subtitle = loggedIn
        ? (account.phoneVerified
              ? '社区账号已登录 · 手机号已验证'
              : '社区账号已登录 · 手机号未验证，云端写操作会被拒')
        : '游戏内身份与社区账号互不依赖；没登录也能改名字与颜色';

    final stats = Row(
      spacing: AppSpacing.related,
      children: [
        AccountStat(
          value: _friendState.loaded ? '${_friendState.friends.length}' : '—',
          label: '好友',
        ),
        AccountStat(
          value: '${_notices.unreadCount}',
          label: '未读通知',
          danger: _notices.unreadCount > 0,
        ),
        AccountStat(value: _cloudEnabled ? '已开启' : '未开启', label: '云存档'),
      ],
    );

    return CuFrostedPanel(
      key: const ValueKey('account-identity-card'),
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.panelShape,
      padding: EdgeInsets.all(stacked ? AppSpacing.group : AppSpacing.section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.related,
        children: [
          Row(
            spacing: AppSpacing.group,
            children: [
              UserAvatar(
                url: account.avatarUrl,
                size: stacked ? AppIconSize.large : AppIconSize.hero,
                fallbackIcon: Icons.account_circle,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.inline,
                  children: [
                    Row(
                      spacing: AppSpacing.related,
                      children: [
                        Flexible(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleLarge?.copyWith(
                              color: colors.itemPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        CuBadge(
                          label: loggedIn ? '已登录' : '未登录',
                          tone: loggedIn
                              ? (account.phoneVerified
                                    ? CuBadgeTone.success
                                    : CuBadgeTone.accent)
                              : CuBadgeTone.neutral,
                        ),
                      ],
                    ),
                    Text(
                      subtitle,
                      maxLines: stacked ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.itemHint,
                      ),
                    ),
                  ],
                ),
              ),
              if (!stacked) ...[stats, _buildPrimaryAction()],
            ],
          ),
          if (stacked)
            Row(
              spacing: AppSpacing.related,
              children: [
                Expanded(child: stats),
                _buildPrimaryAction(),
              ],
            ),
        ],
      ),
    );
  }

  /// 身份卡右侧主行动：没登录给登录，登录了给刷新（退出在安全分区 / 侧栏沉底）
  Widget _buildPrimaryAction() {
    if (!_loggedIn) {
      return CuButton(
        key: const ValueKey('account-identity-login'),
        label: _busy ? '登录中…' : '登录 BBS',
        icon: Icons.login,
        enabled: !_busy,
        onTap: () => unawaited(_login()),
      );
    }
    return CuButton(
      key: const ValueKey('account-identity-refresh'),
      label: '刷新',
      icon: Icons.refresh_rounded,
      kind: CuButtonKind.plain,
      onTap: () => unawaited(_refreshData()),
    );
  }

  // ── 分区外壳 ──

  /// 分区内容外壳：新内容在上、旧内容的静态快照压在下面淡出
  Widget _buildSectionArea(bool stacked) {
    final exiting = _exitingContent;
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          _buildSection(stacked, animate: true),
          if (exiting != null)
            IgnorePointer(
              child: SlideTransition(
                position: _exitSlide,
                child: FadeTransition(opacity: _exitOpacity, child: exiting),
              ),
            ),
        ],
      ),
    );
  }

  /// [animate] 为 false 时是给退场层拍的静态快照：卡片不播入场动画
  Widget _buildSection(bool stacked, {required bool animate}) {
    final content = switch (_section) {
      _AccountSection.profile => _buildProfileSection(
        stacked,
        animate: animate,
      ),
      _AccountSection.friends => _buildFriendsSection(
        stacked,
        animate: animate,
      ),
      _AccountSection.notices => _buildNoticesSection(
        stacked,
        animate: animate,
      ),
      _AccountSection.cloud => _buildCloudSection(stacked, animate: animate),
      _AccountSection.security => _buildSecuritySection(
        stacked,
        animate: animate,
      ),
    };
    return KeyedSubtree(
      key: ValueKey('account-section-${_section.name}'),
      child: content,
    );
  }

  /// 分组卡：卡外标题 + 卡面行；[animate] 时按 [order] 错峰入场
  Widget _buildCard({
    required String enterKey,
    required int order,
    required bool animate,
    required String title,
    String? subtitle,
    required List<Widget> children,
  }) {
    final card = CuContentPanel(
      title: title,
      subtitle: subtitle,
      divider: true,
      flush: true,
      margin: const EdgeInsets.only(bottom: AppSpacing.group),
      children: children,
    );
    if (!animate) return card;
    // 首次进入按 24 + 42 错峰；换区时新卡立即起步，与旧内容的 120ms 淡出交叠
    final delayMs = _sectionEpoch == 0
        ? _enterBaseDelayMs + order * _enterStepDelayMs
        : _enterBaseDelayMs;
    return AppearItem(
      key: ValueKey('account-card-$enterKey-$_sectionEpoch'),
      onceKey: 'account-card-$enterKey-$_sectionEpoch',
      duration: _cardEnterDuration,
      delayMs: delayMs,
      offset: _sectionEnterOffset,
      curve: Curves.easeOutCubic,
      child: card,
    );
  }

  /// 卡内说明行：不支持任何操作的提示，行高与预览行同档，骨架切真实行不跳
  Widget _buildHintRow(String text) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return SizedBox(
      height: kAccountPreviewRowHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.group),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
          ),
        ),
      ),
    );
  }

  /// 卡尾操作行：左侧一句说明，右侧一到两个动作；堆叠时动作换行靠右
  Widget _buildFooterRow({
    required String hint,
    required List<Widget> actions,
    required bool stacked,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final text = Text(
      hint,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
    );
    final buttons = Wrap(
      spacing: AppSpacing.related,
      runSpacing: AppSpacing.tight,
      alignment: WrapAlignment.end,
      children: actions,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.group,
        vertical: AppSpacing.related,
      ),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.tight,
              children: [text, buttons],
            )
          : Row(
              spacing: AppSpacing.related,
              children: [
                Expanded(child: text),
                buttons,
              ],
            ),
    );
  }

  // ── 资料分区 ──

  Widget _buildProfileSection(bool stacked, {required bool animate}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCard(
          enterKey: 'profile',
          order: 1,
          animate: animate,
          title: '游戏内身份',
          subtitle: '全局一份，没登录也能改；启动前覆写只写名字与颜色',
          children: [
            VersionSettingRow(
              title: '游戏内名称',
              description: '启动前覆写时写进 settings.bin 的名称',
              control: CuTextField(controller: _nameController, hint: '游戏内名称'),
              controlWidth: 240,
            ),
            VersionSettingRow(
              title: '名字颜色',
              description: '16 个预设色 + 自定义取色，游戏里角色名字的颜色',
              control: _buildColorControl(),
              controlWidth: 300,
            ),
            VersionSettingRow(
              title: '启动前覆写',
              description: _override
                  ? '启动游戏前把名称与颜色写进 settings.bin；uuid 是联机身份，不动'
                  : '不覆写：游戏里的名称与颜色自己说了算',
              control: CuSwitch(value: _override, onChanged: _setOverride),
            ),
            VersionSettingRow(
              title: '保存身份',
              description: '把上面的名称与颜色写进配置，并选为当前游戏内身份',
              control: CuButton(
                label: '保存',
                icon: Icons.save_outlined,
                kind: CuButtonKind.plain,
                onTap: _saveIdentity,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// 名字颜色行右侧控件：色点 + 十六进制值 + 选择入口
  Widget _buildColorControl() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final color = arcToColor(_color);
    final hex = color
        .toARGB32()
        .toRadixString(16)
        .padLeft(8, '0')
        .substring(2)
        .toUpperCase();
    return Row(
      spacing: AppSpacing.related,
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: colors.border,
              width: AppBorderWidth.hairline,
            ),
          ),
        ),
        Text(
          '#$hex',
          style: textTheme.labelMedium?.copyWith(color: colors.itemSecondary),
        ),
        const Spacer(),
        CuButton(
          label: '选择颜色',
          icon: Icons.palette_outlined,
          kind: CuButtonKind.quiet,
          onTap: _pickColor,
        ),
      ],
    );
  }

  // ── 好友分区 ──

  Widget _buildFriendsSection(bool stacked, {required bool animate}) {
    final friends = _friendState;
    final pending = friends.requests.length;
    final loaded = friends.loaded;
    final subtitle = !_loggedIn
        ? '登录社区账号后显示好友'
        : loaded
        ? '在线 ${friends.onlineCount} / 共 ${friends.friends.length} 位好友'
              '${pending > 0 ? ' · $pending 条请求待处理' : ''}'
        : '正在读取好友…';

    final rows = <Widget>[];
    if (!_loggedIn) {
      rows.add(_buildHintRow('登录后可以加好友、看谁在线，还能邀请好友进你的房间'));
    } else if (!loaded) {
      rows.add(const AccountPreviewSkeletonList(count: 3));
    } else if (friends.friends.isEmpty) {
      rows.add(
        _buildHintRow(
          pending > 0
              ? '还没有好友；有 $pending 条好友请求可以在通知里同意'
              : '还没有好友；打开好友页可以搜索用户名或按数字 ID 添加',
        ),
      );
    } else {
      final visible = friends.sortedFriends.take(4).toList();
      for (final entry in visible) {
        final username = entry.user.username;
        rows.add(
          AccountFriendRow(
            name: username.isEmpty ? '用户 ${entry.user.userId}' : username,
            status: _friendStatusOf(entry),
            avatarUrl: entry.user.avatarUrl,
            online: entry.isOnline,
            onTap: _openFriendsPage,
          ),
        );
      }
      if (friends.friends.length > visible.length) {
        rows.add(
          _buildHintRow(
            '还有 ${friends.friends.length - visible.length} 位好友，打开好友页查看',
          ),
        );
      }
    }
    rows.add(
      _buildFooterRow(
        stacked: stacked,
        hint: pending > 0
            ? '有 $pending 条好友请求待处理，去好友页或通知页处理'
            : '搜索、添加、邀请与删除在好友页',
        actions: [
          CuButton(
            label: '打开好友页',
            icon: Icons.people_outline,
            kind: CuButtonKind.plain,
            onTap: _openFriendsPage,
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCard(
          enterKey: 'friends',
          order: 1,
          animate: animate,
          title: '好友',
          subtitle: subtitle,
          children: rows,
        ),
      ],
    );
  }

  String _friendStatusOf(MdtbbsFriendEntry entry) {
    if (!entry.isOnline) return '离线';
    final activity = entry.activity?.name;
    return activity == null || activity.isEmpty ? '在线' : '正在玩 $activity';
  }

  // ── 通知分区 ──

  Widget _buildNoticesSection(bool stacked, {required bool animate}) {
    final items = _notices.items.value;
    final unread = _notices.unreadCount;
    final rows = <Widget>[];
    if (!_loggedIn) {
      rows.add(_buildHintRow('登录后在这里看到好友请求与联机邀请'));
    } else if (items.isEmpty) {
      rows.add(_buildHintRow('还没有通知；好友请求、联机邀请会出现在这里'));
    } else {
      for (final item in items.take(5)) {
        rows.add(
          AccountNoticeRow(
            icon: item.icon,
            title: item.title,
            body: item.body,
            time: item.time.toTimeString(),
            read: item.read,
            onTap: _openNoticesPage,
          ),
        );
      }
      if (items.length > 5) {
        rows.add(_buildHintRow('还有 ${items.length - 5} 条通知，打开通知页查看'));
      }
    }
    rows.add(
      _buildFooterRow(
        stacked: stacked,
        hint: unread > 0 ? '未读 $unread 条；同意 / 拒绝在通知页就地处理' : '全部已读',
        actions: [
          CuButton(
            label: '全部已读',
            icon: Icons.mark_email_read_outlined,
            kind: CuButtonKind.quiet,
            enabled: unread > 0,
            onTap: _notices.markAllRead,
          ),
          CuButton(
            label: '打开通知页',
            icon: Icons.notifications_none,
            kind: CuButtonKind.plain,
            onTap: _openNoticesPage,
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCard(
          enterKey: 'notices',
          order: 1,
          animate: animate,
          title: '通知',
          subtitle: unread > 0 ? '未读 $unread 条' : '没有未读通知',
          children: rows,
        ),
      ],
    );
  }

  // ── 云存档分区 ──

  Widget _buildCloudSection(bool stacked, {required bool animate}) {
    final quota = _quota;
    final capacityText = !_loggedIn
        ? '登录后显示云端容量'
        : _loadingQuota
        ? '正在读取云端容量…'
        : quota == null
        ? '读不到云端容量，多半是网络'
        : '${formatBytes(quota.usedBytes ?? 0)} / '
              '${formatBytes(quota.limitBytes ?? 0)}'
              ' · 槽位 ${quota.slotsUsed ?? 0}/${quota.slotsLimit ?? 0}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCard(
          enterKey: 'cloud',
          order: 1,
          animate: animate,
          title: '云存档',
          subtitle: '开关按账号记；总览看容量与云端槽位，管理页按版本操作',
          children: [
            VersionSettingRow(
              title: '启用云存档',
              description: _cloudEnabled
                  ? '所有版本统一参与：启动前拉云端、退出后自动上传'
                  : '关着：所有版本都不参与云存档',
              control: CuSwitch(
                value: _cloudEnabled,
                enabled: _loggedIn,
                onChanged: _loggedIn ? _setCloudEnabled : null,
              ),
            ),
            VersionSettingRow(
              title: '云端容量',
              description: '账号当前用量；快照合计与单包上限在云存档管理页',
              controlWidth: 300,
              control: SizedBox(
                width: double.infinity,
                child: Text(
                  capacityText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: stacked ? TextAlign.start : TextAlign.right,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.of(context).itemSecondary,
                  ),
                ),
              ),
            ),
            VersionSettingRow(
              title: '云端存档总览',
              description: '账号级容量、默认存档与槽位的拉取 / 绑定 / 删除',
              control: CuButton(
                label: '查看',
                icon: Icons.cloud_outlined,
                kind: CuButtonKind.plain,
                onTap: _openCloudOverview,
              ),
            ),
            VersionSettingRow(
              title: '版本云存档管理',
              description: '上传 / 恢复 / 查看某个版本的云端快照历史',
              control: CuButton(
                label: '打开',
                icon: Icons.settings_outlined,
                kind: CuButtonKind.plain,
                onTap: _openCloudManagement,
              ),
            ),
          ],
        ),
        _buildFooterRow(
          stacked: stacked,
          hint: '云端操作都在「云端存档总览」与「版本云存档管理」里',
          actions: [
            CuButton(
              label: '刷新容量',
              icon: Icons.refresh_rounded,
              kind: CuButtonKind.quiet,
              enabled: _loggedIn && !_loadingQuota,
              onTap: () => unawaited(_loadQuota()),
            ),
          ],
        ),
      ],
    );
  }

  // ── 安全与登录分区 ──

  Widget _buildSecuritySection(bool stacked, {required bool animate}) {
    final account = _account;
    final loggedIn = account.loggedIn;
    final configured = _accounts.isConfigured;
    final rows = <Widget>[];
    if (!configured) {
      rows.add(_buildHintRow('这个构建没配 BBS client_id，社区功能不可用'));
    } else {
      rows.add(
        VersionSettingRow(
          title: '登录状态',
          description: loggedIn
              ? '已登录：${account.username ?? account.subject ?? '社区账号'}；'
                    '云存档、联机与好友都用这个账号'
              : '未登录：云存档、联机与好友都需要先登录',
          control: loggedIn
              ? CuButton(
                  label: '退出登录',
                  icon: Icons.logout,
                  danger: true,
                  kind: CuButtonKind.quiet,
                  enabled: !_busy,
                  onTap: _confirmLogout,
                )
              : CuButton(
                  label: _busy ? '登录中…' : '登录 BBS',
                  icon: Icons.login,
                  enabled: !_busy,
                  onTap: () => unawaited(_login()),
                ),
        ),
      );
      rows.add(
        VersionSettingRow(
          title: '手机号验证',
          description: loggedIn
              ? (account.phoneVerified
                    ? '已验证，云端写操作不受限'
                    : '未验证：云端写操作会被拒绝，去 BBS 完成验证')
              : '登录后显示验证状态',
          control: CuBadge(
            label: !loggedIn
                ? '未知'
                : account.phoneVerified
                ? '已验证'
                : '未验证',
            tone: !loggedIn
                ? CuBadgeTone.neutral
                : account.phoneVerified
                ? CuBadgeTone.success
                : CuBadgeTone.danger,
          ),
        ),
      );
      rows.add(
        VersionSettingRow(
          title: '登录方式',
          description: '在系统浏览器里完成授权，启动器不接触你的密码与验证码',
          control: Text(
            'PKCE 授权',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: AppColors.of(context).itemHint,
            ),
          ),
        ),
      );
      if (!loggedIn) {
        rows.add(
          VersionSettingRow(
            title: '登录链接',
            description: '浏览器没弹出来时复制本次授权链接，自己粘到浏览器打开；链接只本次有效',
            control: CuButton(
              label: '复制登录链接',
              icon: Icons.copy,
              kind: CuButtonKind.quiet,
              enabled: _authorizeUrl != null,
              onTap: _copyAuthorizeUrl,
            ),
          ),
        );
      } else {
        rows.add(
          VersionSettingRow(
            title: '刷新资料',
            description: '重新读一次账号资料：头像、用户名与手机号验证状态',
            control: CuButton(
              label: '刷新',
              icon: Icons.refresh_rounded,
              kind: CuButtonKind.quiet,
              enabled: !_busy,
              onTap: () => unawaited(_refreshData()),
            ),
          ),
        );
      }
      if (_busy) rows.add(_buildHintRow('正在处理登录 / 退出，请稍候…'));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCard(
          enterKey: 'security',
          order: 1,
          animate: animate,
          title: '安全与登录',
          subtitle: '登录在系统浏览器完成；退出只清本地凭证，云端存档不受影响',
          children: rows,
        ),
      ],
    );
  }

  /// 通用图标动作：热区定宽、图标走语义色；横屏带悬停提示
  Widget _buildIconAction({
    Key? key,
    required IconData icon,
    required String hint,
    required VoidCallback onTap,
    double size = _navActionSize,
  }) {
    final colors = AppColors.of(context);
    return HintLayer(
      hint: hint,
      child: CuPressable(
        key: key,
        onTap: onTap,
        borderRadius: AppRadius.controlShape,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(
            icon,
            size: AppIconSize.inline,
            color: colors.itemSecondary,
          ),
        ),
      ),
    );
  }
}

/// 名字颜色弹窗：预设色 + 自定义取色
class _ColorPaletteDialog extends StatelessWidget {
  const _ColorPaletteDialog({required this.color});

  final int color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final current = resolvePlayerColor(color);

    return Center(
      child: Material(
        elevation: 8,
        type: MaterialType.transparency,
        borderRadius: AppRadius.panelShape,
        child: Container(
          width: 320,
          padding: const EdgeInsets.all(AppSpacing.section),
          decoration: BoxDecoration(
            color: colors.cardBackground,
            borderRadius: AppRadius.panelShape,
            boxShadow: [
              BoxShadow(
                color: colors.shadow,
                blurRadius: 12,
                offset: const Offset(0, 2),
              ),
            ],
            border: Border(
              top: BorderSide(
                color: colors.border,
                width: AppBorderWidth.emphasis,
              ),
              left: BorderSide(
                color: colors.border,
                width: AppBorderWidth.hairline,
              ),
              right: BorderSide(
                color: colors.border,
                width: AppBorderWidth.hairline,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.group,
            children: [
              Text('名字颜色', style: theme.textTheme.titleMedium),
              Wrap(
                spacing: AppSpacing.related,
                runSpacing: AppSpacing.related,
                children: [
                  for (final preset in playerColors)
                    _ColorDot(
                      color: arcToColor(preset),
                      selected: preset == current,
                      onTap: () => Navigator.pop(context, preset),
                    ),
                ],
              ),
              Wrap(
                spacing: AppSpacing.related,
                runSpacing: AppSpacing.tight,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  CuButton(
                    label: '自定义',
                    icon: Icons.colorize,
                    kind: CuButtonKind.quiet,
                    onTap: () async {
                      final picked = await showColorPickerDialog(
                        context: context,
                        initialColor: arcToColor(current),
                      );
                      if (picked == null || !context.mounted) return;
                      Navigator.pop(context, colorToArc(picked));
                    },
                  ),
                  CuButton(
                    label: '游戏默认',
                    icon: Icons.restart_alt,
                    kind: CuButtonKind.quiet,
                    onTap: () => Navigator.pop(context, defaultPlayerColor),
                  ),
                  CuButton(
                    label: '取消',
                    icon: Icons.close,
                    kind: CuButtonKind.quiet,
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 色点：选中态靠外环标出，不写死黑白对比色
class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.color, this.selected = false, this.onTap});

  final Color color;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return CuPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      padding: const EdgeInsets.all(AppSpacing.inline),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? colors.itemPrimary : colors.border,
            width: selected ? AppBorderWidth.emphasis : AppBorderWidth.hairline,
          ),
        ),
      ),
    );
  }
}
