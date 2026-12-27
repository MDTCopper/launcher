import 'dart:async';

import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_friends_models.dart';
import 'package:copper_launcher/domain/account/account_manager.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_friends_service.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_friends_state.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_multiplayer_service.dart';
import 'package:copper_launcher/ui/components/avatar/user_avatar.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_friends_api.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/pages/account/account_page.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/pages/online/online_page.dart';
import 'package:copper_launcher/ui/shell/app_navigation.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';

const friendsPageRouteKey = '/friends';

/// 好友页（账户抽屉里的一项）
///
/// 顶栏是搜索 + 加号：搜索在本地过滤（第三方接口没有按用户名搜人），
/// 加号弹框填数字用户 ID；好友列表里在房间里时可以直接邀请
class FriendsPage extends StatefulWidget {
  const FriendsPage({
    super.key,
    this.onGoToAccount,
    this.embeddedInDrawer = false,
  });

  /// 抽屉内嵌时切回「账户」页签；整页模式留空走路由
  final VoidCallback? onGoToAccount;

  /// 是否内嵌在左抽屉中：内嵌时不自带滚动容器与大外边距，由抽屉统一滚动
  final bool embeddedInDrawer;

  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage> {
  final _searchController = TextEditingController();
  String _query = '';

  MdtbbsFriendsService get _friends => MdtbbsFriendsService.instance;
  MdtbbsMultiplayerService get _mp => MdtbbsMultiplayerService.instance;
  AccountManager get _accounts => AccountManager.instance;

  /// 邀请冷却的倒计时：有冷却时才每秒重建（没冷却就白跑）
  Timer? _coolTick;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // 先恢复账号再判登录态：冷启动直接进这页时账号还没读盘
      try {
        await _accounts.ensureRestored();
      } on Object {
        return;
      }
      if (!mounted || !_accounts.isLoggedIn) return;
      unawaited(_friends.load());
      unawaited(_mp.refreshLobby());
    });
    _coolTick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (!_mp.state.value.inSession) return;
      for (final entry in _friends.state.value.friends) {
        if (_mp.inviteCooldownLeft(entry.user.userId) > 0) {
          setState(() {});
          return;
        }
      }
    });
  }

  @override
  void dispose() {
    _coolTick?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final query = _searchController.text.trim();
    if (query == _query) return;
    setState(() => _query = query);
  }

  Future<void> _showAddFriend() async {
    final userId = await showAddFriendDialogForTest(context);
    if (userId == null || !mounted) return;
    await _friends.addFriend(userId);
  }

  Future<void> _removeFriend(MdtbbsFriendEntry entry) async {
    final name = entry.user.username.isEmpty
        ? AppL10n.current.friendsUserFallback('${entry.user.userId}')
        : entry.user.username;
    final confirmed = await CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: AppLocalizations.of(context).friendsDeleteTitle,
      message: AppLocalizations.of(context).friendsDeleteMsg(name),
      actions: [
        CuDialogAction(label: AppLocalizations.of(context).commonCancel),
        CuDialogAction(label: AppLocalizations.of(context).commonDelete, style: CuDialogActionStyle.danger),
      ],
    );
    if (!confirmed) return;
    unawaited(_friends.removeFriend(entry.user.userId));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _friends.state,
        _accounts.snapshot,
        _mp.state,
        _mp.lobby,
      ]),
      builder: (context, _) {
        final friends = _friends.state.value;
        final loggedIn = _accounts.isLoggedIn;
        final body = loggedIn ? _buildFriendsPanel(friends) : _buildLoginHint();
        if (widget.embeddedInDrawer) {
          return CuSingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.group,
              AppSpacing.group,
              AppSpacing.group,
              AppSpacing.section,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.group,
              children: [
                StageItem(
                  slot: 0,
                  transitionBuilder: StageTransitions.depthSlide(distance: 14),
                  child: _buildTopBar(loggedIn),
                ),
                body,
              ],
            ),
          );
        }
        return Column(
          children: [
            _buildTopBar(loggedIn),
            Expanded(
              child: CuSingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.block,
                    0,
                    AppSpacing.block,
                    AppSpacing.block,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      body,
                      // 独立页在竖屏滚到底时给底部浮岛让位
                      const ShellBottomNavSpacer(),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// 顶栏：搜索 + 加号
  Widget _buildTopBar(bool loggedIn) {
    return Padding(
      padding: widget.embeddedInDrawer
          ? EdgeInsets.zero
          : const EdgeInsets.all(AppSpacing.block),
      child: Row(
        spacing: AppSpacing.related,
        children: [
          Expanded(
            child: CuTextField(
              key: const ValueKey('friends-search-field'),
              controller: _searchController,
              hint: AppLocalizations.of(context).friendsSearchHint,
              prefix: const Icon(CuIcons.search, size: 16),
              enabled: loggedIn,
            ),
          ),
          CuIconButton(
            key: const ValueKey('friends-add-button'),
            icon: CuIcons.personAdd,
            plain: true,
            size: 36,
            iconSize: 18,
            hint: AppLocalizations.of(context).friendsAddHint,
            enabled: loggedIn,
            onTap: _showAddFriend,
          ),
        ],
      ),
    );
  }

  Widget _buildLoginHint() {
    return StageItem(
      slot: 1,
      transitionBuilder: StageTransitions.depthSlide(distance: 20),
      child: CuContentPanel(
      title: AppLocalizations.of(context).friendsTitle,
      margin: EdgeInsets.zero,
      child: CuEmptyState(
        icon: CuIcons.community,
        title: AppLocalizations.of(context).friendsSignInTitle,
        message: AppLocalizations.of(context).friendsSignInMsg,
        action: CuButton(
          key: const ValueKey('friends-go-login'),
          label: AppLocalizations.of(context).friendsGoSignIn,
          icon: CuIcons.login,
          onTap:
              widget.onGoToAccount ??
              () => AppNavigation.push(accountPageRouteKey),
        ),
      ),
      ),
    );
  }

  Widget _buildFriendsPanel(FriendsState friends) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final visible = _query.isEmpty
        ? friends.sortedFriends
        : friends.sortedFriends
              .where(
                (entry) =>
                    entry.user.username.toLowerCase().contains(
                      _query.toLowerCase(),
                    ) ||
                    '${entry.user.userId}' == _query,
              )
              .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.group,
      children: [
        if (friends.requests.isNotEmpty)
          StageItem(
            slot: 1,
            transitionBuilder: StageTransitions.depthSlide(distance: 20),
            child: CuContentPanel(
              title: AppLocalizations.of(context).friendsRequestsTitle,
            subtitle: AppLocalizations.of(context).friendsRequestsPending(friends.requests.length),
            divider: false,
            flush: true,
            margin: EdgeInsets.zero,
            children: [
              for (final request in friends.requests)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.group,
                    vertical: AppSpacing.related,
                  ),
                  child: _buildRequestRow(request),
                ),
            ],
            ),
          ),
        StageItem(
          slot: friends.requests.isNotEmpty ? 2 : 1,
          transitionBuilder: StageTransitions.depthSlide(distance: 20),
          child: CuContentPanel(
            title: AppLocalizations.of(context).friendsTitle,
          subtitle: AppLocalizations.of(context).friendsOnlineSummary(friends.onlineCount, friends.friends.length),
          trailing: CuButton(
            key: const ValueKey('friends-refresh-button'),
            label: friends.loading ? AppLocalizations.of(context).friendsRefreshing : AppLocalizations.of(context).commonRefresh,
            icon: CuIcons.refresh,
            kind: CuButtonKind.quiet,
            enabled: !friends.loading,
            onTap: () {
              unawaited(_friends.load(force: true));
              // 顺手刷新大厅：好友是不是刚开了房间要看它
              unawaited(_mp.refreshLobby());
            },
          ),
          divider: false,
          flush: true,
          margin: EdgeInsets.zero,
          children: [
            SectionStage.section(
              stageId: (friends.loading && visible.isEmpty)
                  ? 'friends_loading'
                  : visible.isEmpty
                  ? 'friends_empty'
                  : 'friends_ready',
              animateHeight: true,
              clipContent: false,
              child: StageItem(
                slot: 0,
                transitionBuilder: StageTransitions.depthSlide(
                  enterBegin: 0.98,
                  exitEnd: 0.985,
                ),
                child: (friends.loading && visible.isEmpty)
                    ? Padding(
                        padding: const EdgeInsets.all(AppSpacing.group),
                        child: CuLoadingState(
                          message: AppLocalizations.of(context).friendsLoading,
                        ),
                      )
                    : visible.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(AppSpacing.group),
                        child: CuEmptyState(
                          icon: CuIcons.community,
                          title: _query.isEmpty
                              ? AppLocalizations.of(context).friendsEmptyTitle
                              : AppLocalizations.of(context).friendsEmptyNoMatch,
                          message: _query.isEmpty
                              ? AppLocalizations.of(context).friendsEmptyMsg
                              : AppLocalizations.of(context).friendsEmptyNoMatchMsg,
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final entry in visible)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.group,
                                vertical: AppSpacing.related,
                              ),
                              child: _buildFriendRow(entry),
                            ),
                        ],
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.group,
                vertical: AppSpacing.tight,
              ),
              child: Text(
                AppLocalizations.of(context).friendsAddTip,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.itemHint,
                ),
              ),
            ),
          ],
        ),
        ),
      ],
    );
  }

  Widget _buildRequestRow(MdtbbsFriendRequest request) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final busy = _friends.state.value.busyRequestIds.contains(
      request.requestId,
    );
    final name = request.user?.username ?? AppLocalizations.of(context).friendsSomeone;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.related,
      children: [
        UserAvatar(url: request.user?.avatarUrl, size: 28),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.tight,
            children: [
              Text(
                AppLocalizations.of(context).friendsWantsToAdd(name),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.itemPrimary,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              Wrap(
                spacing: AppSpacing.tight,
                runSpacing: AppSpacing.tight,
                children: [
                  CuButton(
                    label: AppLocalizations.of(context).commonAccept,
                    icon: CuIcons.check,
                    kind: CuButtonKind.plain,
                    size: CuButtonSize.compact,
                    enabled: !busy,
                    onTap: () => _friends.acceptRequest(request.requestId),
                  ),
                  CuButton(
                    label: AppLocalizations.of(context).commonDecline,
                    icon: CuIcons.close,
                    kind: CuButtonKind.quiet,
                    size: CuButtonSize.compact,
                    danger: true,
                    enabled: !busy,
                    onTap: () => _friends.rejectRequest(request.requestId),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFriendRow(MdtbbsFriendEntry entry) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final userId = entry.user.userId;
    final busy = _friends.state.value.busyUserIds.contains(userId);
    final activity = entry.activity?.name;
    final status = entry.isOnline
        ? (activity == null || activity.isEmpty ? AppLocalizations.of(context).friendsOnline : AppLocalizations.of(context).friendsPlaying(activity))
        : AppLocalizations.of(context).friendsOffline;
    final multiplayer = _mp.state.value;
    final inRoom = multiplayer.peers.any((peer) => peer.userId == '$userId');
    final invited = multiplayer.sentInvites.any(
      (invite) => invite.targetUserId == '$userId',
    );
    // 冷却剩余秒数：界面上直接写出来，不然用户以为点了没反应
    final cooldown = _mp.inviteCooldownLeft(userId);
    final coolingDown = cooldown > 0;
    final friendRoom = _mp.lobbySessionOf('$userId');
    // 服务端在列表里就给了「我能不能进」，别等点下去才报错
    final canJoin = friendRoom != null && (friendRoom.joinable ?? true);
    // 需要房主同意的房间：改成「申请加入」
    final needsApproval =
        friendRoom != null &&
        !canJoin &&
        (friendRoom.requireApproval == true ||
            friendRoom.canRequestJoin == true);
    final inviteLabel = inRoom
        ? AppLocalizations.of(context).friendsInRoom
        : invited
        ? AppLocalizations.of(context).friendsInvited
        : coolingDown
        ? AppLocalizations.of(context).friendsCooldown(cooldown)
        : AppLocalizations.of(context).friendsInvite;
    return Row(
      spacing: AppSpacing.related,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            UserAvatar(url: entry.user.avatarUrl, size: 32),
            Positioned(
              right: -2,
              bottom: -2,
              child: CuStatusDot(
                tone: entry.isOnline
                    ? CuStatusTone.online
                    : CuStatusTone.offline,
                size: 9,
              ),
            ),
          ],
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                entry.user.username.isEmpty
                    ? AppLocalizations.of(context).friendsUserFallback('$userId')
                    : entry.user.username,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.itemPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                status,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.itemHint,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        if (multiplayer.inSession)
          CuButton(
            label: inviteLabel,
            icon: CuIcons.send,
            kind: CuButtonKind.plain,
            size: CuButtonSize.compact,
            enabled: !(busy || invited || inRoom || coolingDown),
            onTap: () => _mp.inviteFriend(userId),
          ),
        // 好友正在开的房间：不在房里时给一个直接加入的入口
        if (!multiplayer.inSession && friendRoom != null)
          CuButton(
            label: canJoin
                ? AppLocalizations.of(context).friendsJoin
                : needsApproval
                ? AppLocalizations.of(context).friendsRequestJoin
                : AppLocalizations.of(context).friendsCannotJoin,
            icon: CuIcons.doorOpen,
            kind: CuButtonKind.plain,
            size: CuButtonSize.compact,
            enabled: !(busy || (!canJoin && !needsApproval)),
            onTap: () => unawaited(
              needsApproval
                  ? _mp.requestJoin(friendRoom.id)
                  : _mp.joinSession(friendRoom.id).then((joined) {
                      if (joined) {
                        AppNavigation.goTo(onlinePageRouteKey);
                      }
                    }),
            ),
          ),
        CuIconButton(
          icon: CuIcons.trash,
          hint: AppLocalizations.of(context).friendsDeleteTitle,
          enabled: !busy,
          onTap: () => _removeFriend(entry),
        ),
      ],
    );
  }
}

/// 弹「添加好友」弹窗（测试可直接调用，不依赖登录态）
@visibleForTesting
Future<int?> showAddFriendDialogForTest(BuildContext context) =>
    CuDialog.showPanel<int>(
      context,
      title: AppLocalizations.of(context).friendsAddHint,
      icon: CuIcons.personAdd,
      message: AppLocalizations.of(context).friendsAddDialogMsg,
      maxWidth: 420,
      builder: (_) => const _AddFriendBody(),
      actions: [CuDialogAction<int>(label: AppLocalizations.of(context).commonCancel)],
    );

/// 加好友：按用户名搜索（`GET /users/search`），结果里点一下就发请求
///
/// 全数字的输入额外给一条「按 ID 添加」——老习惯和搜不到名字时都能用
class _AddFriendBody extends StatefulWidget {
  const _AddFriendBody();

  @override
  State<_AddFriendBody> createState() => _AddFriendBodyState();
}

class _AddFriendBodyState extends State<_AddFriendBody> {
  final _controller = TextEditingController();
  List<MdtbbsFriendUser> _results = const [];
  bool _searching = false;
  String? _error;
  String? _hint;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? get _asUserId {
    final value = int.tryParse(_controller.text.trim());
    return (value != null && value > 0) ? value : null;
  }

  Future<void> _search() async {
    final query = _controller.text.trim();
    if (query.isEmpty) {
      setState(() => _error = AppLocalizations.of(context).friendsEnterUsernameErr);
      return;
    }
    setState(() {
      _searching = true;
      _error = null;
      _hint = null;
    });
    try {
      final token = await AccountManager.instance.ensureAccessToken();
      if (token == null) throw _SearchError(AppL10n.current.friendsNotLoggedInErr);
      final found = await MdtbbsFriendsApi.searchUsers(
        accessToken: token,
        query: query,
      );
      if (!mounted) return;
      setState(() {
        _results = found;
        _hint = found.isEmpty ? AppL10n.current.friendsNoSearchResult : null;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = removeNewlines('$error'));
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _pick(int userId) => Navigator.of(context).pop(userId);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    return Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.related,
        children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.related,
          children: [
            Expanded(
              child: CuTextField(
                controller: _controller,
                hint: AppLocalizations.of(context).friendsUsernameOrIdHint,
                error: _error,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: (_) => unawaited(_search()),
              ),
            ),
            CuButton(
              label: _searching ? AppLocalizations.of(context).friendsSearching : AppLocalizations.of(context).commonSearch,
              icon: CuIcons.search,
              kind: CuButtonKind.plain,
              enabled: !_searching,
              onTap: () => unawaited(_search()),
            ),
          ],
        ),
        if (_hint != null) CuNotice(text: _hint!, tone: CuNoticeTone.info),
        for (final user in _results)
          Row(
            spacing: AppSpacing.related,
            children: [
              UserAvatar(url: user.avatarUrl, size: 24),
              Expanded(
                child: Text(
                  user.username.isEmpty ? AppLocalizations.of(context).friendsUserFallback('${user.userId}') : user.username,
                  style: theme.textTheme.bodyMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              CuButton(
                label: AppLocalizations.of(context).commonAdd,
                icon: CuIcons.personAdd,
                kind: CuButtonKind.plain,
                onTap: () => _pick(user.userId),
              ),
            ],
          ),
        if (_asUserId != null)
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(
                child: Text(
                  AppLocalizations.of(context).friendsAddById(_asUserId!),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.itemSecondary,
                  ),
                ),
              ),
              CuButton(
                label: AppLocalizations.of(context).commonAdd,
                icon: CuIcons.personAdd,
                kind: CuButtonKind.plain,
                onTap: () => _pick(_asUserId!),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SearchError implements Exception {
  const _SearchError(this.message);

  final String message;

  @override
  String toString() => message;
}
