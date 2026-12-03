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
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/dialog/custom_animated_dialog.dart';
import 'package:copper_launcher/ui/pages/account/account_page.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/pages/online/online_page.dart';
import 'package:copper_launcher/ui/shell/app_navigation.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

const friendsPageRouteKey = '/friends';

/// 好友页（账户抽屉里的一项）
///
/// 顶栏是搜索 + 加号：搜索在本地过滤（第三方接口没有按用户名搜人），
/// 加号弹框填数字用户 ID；好友列表里在房间里时可以直接邀请
class FriendsPage extends StatefulWidget {
  const FriendsPage({super.key, this.onGoToAccount});

  /// 抽屉内嵌时切回「账户」页签；整页模式留空走路由
  final VoidCallback? onGoToAccount;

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
      await _accounts.ensureRestored();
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
    final userId = await showAnimatedDialog<int>(
      context: context,
      pageBuilder: (context, _, _) => const _AddFriendDialog(),
    );
    if (userId == null || !mounted) return;
    await _friends.addFriend(userId);
  }

  Future<void> _removeFriend(MdtbbsFriendEntry entry) async {
    final name = entry.user.username.isEmpty
        ? '用户 ${entry.user.userId}'
        : entry.user.username;
    await showConfirmationPopup(
      context: context,
      type: ConfirmationType.warning,
      title: '删除好友',
      content: '确定把 $name 从好友列表删掉？',
      action: () => unawaited(_friends.removeFriend(entry.user.userId)),
    );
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
                  child: loggedIn
                      ? _buildFriendsPanel(friends)
                      : _buildLoginHint(),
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
      padding: const EdgeInsets.all(AppSpacing.block),
      child: Row(
        spacing: AppSpacing.related,
        children: [
          Expanded(
            child: CuTextField(
              key: const ValueKey('friends-search-field'),
              controller: _searchController,
              hint: '搜索好友',
              prefix: const Icon(Icons.search, size: 16),
              enabled: loggedIn,
            ),
          ),
          CuIconButton(
            key: const ValueKey('friends-add-button'),
            icon: Icons.person_add_outlined,
            plain: true,
            size: 36,
            iconSize: 18,
            hint: '添加好友',
            enabled: loggedIn,
            onTap: _showAddFriend,
          ),
        ],
      ),
    );
  }

  Widget _buildLoginHint() {
    return CuContentPanel(
      title: '好友',
      margin: EdgeInsets.zero,
      child: CuEmptyState(
        icon: Icons.people_outline,
        title: '登录后查看好友',
        message: '登录社区账号后才能加好友、看到谁在线',
        action: CuButton(
          key: const ValueKey('friends-go-login'),
          label: '去登录',
          icon: Icons.login,
          onTap:
              widget.onGoToAccount ??
              () => AppNavigation.push(accountPageRouteKey),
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
          CuContentPanel(
            title: '好友请求',
            subtitle: '${friends.requests.length} 条待处理',
            divider: true,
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
        CuContentPanel(
          title: '好友',
          subtitle: '在线 ${friends.onlineCount} / 共 ${friends.friends.length}',
          trailing: CuButton(
            key: const ValueKey('friends-refresh-button'),
            label: friends.loading ? '刷新中…' : '刷新',
            icon: Icons.refresh_rounded,
            kind: CuButtonKind.quiet,
            enabled: !friends.loading,
            onTap: () {
              unawaited(_friends.load(force: true));
              // 顺手刷新大厅：好友是不是刚开了房间要看它
              unawaited(_mp.refreshLobby());
            },
          ),
          divider: true,
          flush: true,
          margin: EdgeInsets.zero,
          children: [
            if (friends.loading && visible.isEmpty)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.group),
                child: CuLoadingState(message: '正在读取好友…'),
              )
            else if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.group),
                child: CuEmptyState(
                  icon: Icons.people_outline,
                  title: _query.isEmpty ? '还没有好友' : '没有匹配的好友',
                  message: _query.isEmpty
                      ? '点右上角按用户名或数字 ID 添加好友'
                      : '换个关键词试试',
                ),
              )
            else
              for (final entry in visible)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.group,
                    vertical: AppSpacing.related,
                  ),
                  child: _buildFriendRow(entry),
                ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.group,
                vertical: AppSpacing.tight,
              ),
              child: Text(
                '加好友可以按用户名搜，搜不到再填数字用户 ID',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.itemHint,
                ),
              ),
            ),
          ],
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
    final name = request.user?.username ?? '有玩家';
    return Row(
      spacing: AppSpacing.tight,
      children: [
        UserAvatar(url: request.user?.avatarUrl, size: 28),
        Expanded(
          child: Text(
            '$name 想加你为好友',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.itemPrimary,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        CuButton(
          label: '接受',
          icon: Icons.check,
          kind: CuButtonKind.plain,
          enabled: !busy,
          onTap: () => _friends.acceptRequest(request.requestId),
        ),
        CuButton(
          label: '拒绝',
          icon: Icons.close,
          kind: CuButtonKind.quiet,
          danger: true,
          enabled: !busy,
          onTap: () => _friends.rejectRequest(request.requestId),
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
        ? (activity == null || activity.isEmpty ? '在线' : '正在玩 $activity')
        : '离线';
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
        ? '已在房间'
        : invited
        ? '已邀请'
        : coolingDown
        ? '冷却 ${cooldown}s'
        : '邀请';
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
                    ? '用户 $userId'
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
            icon: Icons.send,
            kind: CuButtonKind.plain,
            enabled: !(busy || invited || inRoom || coolingDown),
            onTap: () => _mp.inviteFriend(userId),
          ),
        // 好友正在开的房间：不在房里时给一个直接加入的入口
        if (!multiplayer.inSession && friendRoom != null)
          CuButton(
            label: canJoin
                ? '加入'
                : needsApproval
                ? '申请加入'
                : '不可进',
            icon: Icons.meeting_room_outlined,
            kind: CuButtonKind.plain,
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
          icon: Icons.person_remove_outlined,
          hint: '删除好友',
          enabled: !busy,
          onTap: () => _removeFriend(entry),
        ),
      ],
    );
  }
}

/// 加好友：按用户名搜索（`GET /users/search`），结果里点一下就发请求
///
/// 全数字的输入额外给一条「按 ID 添加」——老习惯和搜不到名字时都能用
class _AddFriendDialog extends StatefulWidget {
  const _AddFriendDialog();

  @override
  State<_AddFriendDialog> createState() => _AddFriendDialogState();
}

class _AddFriendDialogState extends State<_AddFriendDialog> {
  final _controller = TextEditingController();
  List<MdtbbsFriendUser> _results = const [];
  bool _searching = false;
  String? _error;
  String? _hint;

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
      setState(() => _error = '输入用户名再搜');
      return;
    }
    setState(() {
      _searching = true;
      _error = null;
      _hint = null;
    });
    try {
      final token = await AccountManager.instance.ensureAccessToken();
      if (token == null) throw const _SearchError('还没登录或连不上服务器');
      final found = await MdtbbsFriendsApi.searchUsers(
        accessToken: token,
        query: query,
      );
      if (!mounted) return;
      setState(() {
        _results = found;
        _hint = found.isEmpty ? '没搜到人（服务端已排除自己和已有好友）' : null;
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
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Material(
          color: Colors.transparent,
          elevation: 6,
          child: Container(
            width: (MediaQuery.sizeOf(context).width - 32).clamp(0.0, 380.0),
            padding: const EdgeInsets.all(AppSpacing.section),
            decoration: BoxDecoration(
              color: colors.cardBackground,
              borderRadius: AppRadius.panelShape,
              border: Border.all(
                color: colors.border,
                width: AppBorderWidth.hairline,
              ),
              boxShadow: [
                BoxShadow(
                  color: colors.shadow,
                  blurRadius: 12,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.related,
              children: [
                Text('添加好友', style: theme.textTheme.titleMedium),
                Text(
                  '按用户名搜人；搜不到也可以直接填对方的数字用户 ID',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.itemSecondary,
                  ),
                ),
                Row(
                  spacing: AppSpacing.related,
                  children: [
                    Expanded(
                      child: CuTextField(
                        controller: _controller,
                        autofocus: true,
                        hint: '用户名 / 数字 ID',
                        onSubmitted: (_) => unawaited(_search()),
                      ),
                    ),
                    CuButton(
                      label: _searching ? '搜索中…' : '搜索',
                      icon: Icons.search,
                      kind: CuButtonKind.plain,
                      enabled: !_searching,
                      onTap: () => unawaited(_search()),
                    ),
                  ],
                ),
                if (_error != null)
                  CuNotice(text: _error!, tone: CuNoticeTone.danger),
                if (_hint != null)
                  CuNotice(text: _hint!, tone: CuNoticeTone.info),
                for (final user in _results)
                  Row(
                    spacing: AppSpacing.related,
                    children: [
                      UserAvatar(url: user.avatarUrl, size: 24),
                      Expanded(
                        child: Text(
                          user.username.isEmpty
                              ? '用户 ${user.userId}'
                              : user.username,
                          style: theme.textTheme.bodyMedium,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      CuButton(
                        label: '添加',
                        icon: Icons.person_add_alt,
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
                          '按 ID 添加用户 ${_asUserId!}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.itemSecondary,
                          ),
                        ),
                      ),
                      CuButton(
                        label: '添加',
                        icon: Icons.person_add_alt,
                        kind: CuButtonKind.plain,
                        onTap: () => _pick(_asUserId!),
                      ),
                    ],
                  ),
                Align(
                  alignment: Alignment.centerRight,
                  child: CuButton(
                    label: '取消',
                    icon: Icons.close,
                    kind: CuButtonKind.quiet,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          ),
        ),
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
