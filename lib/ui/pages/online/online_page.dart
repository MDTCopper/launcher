import 'dart:async';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/net/lanlink/lanlink_api.dart';
import 'package:copper_launcher/data/net/lanlink/lanlink_models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_friends_api.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_friends_models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_multiplayer_models.dart';
import 'package:copper_launcher/domain/account/account_manager.dart';
import 'package:copper_launcher/domain/game_instance.dart';
import 'package:copper_launcher/domain/lanlink/lanlink_service.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_friends_service.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_multiplayer_service.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_multiplayer_state.dart';
import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/avatar/user_avatar.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/collection/cu_collection_view.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/components/panel/expandable_section.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/pages/account/account_page.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/format/time_since.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';

part 'online_actions.dart';
part 'online_cards.dart';
part 'online_dialogs.dart';

const onlinePageRouteKey = '/online';

/// 页面主状态：按登录态与房间状态分流渲染，每个状态只有 1 个清晰主行动
enum _OnlineStage { signedOut, idle, creating, joining, hosting, guesting }

/// 空闲态下的三种入口：建房 / 凭房间码加入 / LanLink 加入
enum _OnlineMode { create, join, lanlink }

/// 列表卡里的子列表
enum _OnlineListTab { members, requests, invites }

const _maxPlayerChoices = [2, 4, 8, 16, 32];

const _roomPresets = [
  (label: '仅邀请', visibility: 'private', joinPolicy: 'invite_only'),
  (label: '仅好友', visibility: 'friends', joinPolicy: 'friends'),
  (label: '公开', visibility: 'public', joinPolicy: 'public'),
];

class OnlinePage extends StatefulWidget {
  const OnlinePage({super.key});

  @override
  State<OnlinePage> createState() => _OnlinePageState();
}

class _OnlinePageState extends State<OnlinePage> {
  _OnlineMode _mode = _OnlineMode.create;
  _OnlineListTab _listTab = _OnlineListTab.members;
  bool _advancedExpanded = false;
  bool _moreExpanded = false;

  /// 子列表切段的方向指令（左右推进）与重播纪元：只有用户主动切段才自增，
  /// 窗口 resize / 状态变化只换内容不重播
  StageDirection _listDirection = StageDirection.step(
    forward: true,
    horizontal: true,
  );
  int _listEpoch = 0;

  /// 建房入口（创建 / 加入 / LanLink）切段同样走左右推进
  StageDirection _modeDirection = StageDirection.step(
    forward: true,
    horizontal: true,
  );

  final _roomNameController = TextEditingController();
  final _joinCodeController = TextEditingController();
  final _joinCodeFocusNode = FocusNode();
  String? _joinCodeError;

  int _maxPlayers = 8;
  String _visibility = 'private';
  String _joinPolicy = 'invite_only';
  bool _requireApproval = false;
  Timer? _retryTicker;
  Timer? _peerTicker;

  /// 邀请轮询是否已开启：房主不轮询，登录后（房客 / 空闲）都开着
  bool _invitePolling = false;

  /// 房间里非好友成员的公开资料（按 userId 缓存，取到一次就够）
  final Map<String, MdtbbsFriendUser> _peerProfiles = {};
  final Set<String> _peerProfileLoading = {};
  final Set<String> _friendRequestSent = {};

  MdtbbsMultiplayerService get _mp => MdtbbsMultiplayerService.instance;
  MdtbbsFriendsService get _friends => MdtbbsFriendsService.instance;
  AccountManager get _accounts => AccountManager.instance;

  @override
  void initState() {
    super.initState();
    _joinCodeController.addListener(_clearJoinCodeError);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
    _mp.state.addListener(_onMultiplayerStateChanged);
    _retryTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_mp.state.value.proxyRetryAt == null) return;
      setState(() {});
    });
    // 房主会切到游戏再切回来：不主动拉，玩家列表会一直停在离开前的样子
    _peerTicker = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!mounted) return;
      final state = _mp.state.value;
      if (!state.inSession) return;
      if (!state.refreshingPeers) {
        unawaited(_mp.refreshPeers());
        unawaited(_mp.refreshSessionStatus());
      }
      if (state.self?.role == 'owner' && !state.loadingJoinRequests) {
        unawaited(_mp.refreshJoinRequests());
      }
    });
  }

  @override
  void dispose() {
    _mp.state.removeListener(_onMultiplayerStateChanged);
    _retryTicker?.cancel();
    _peerTicker?.cancel();
    _mp.stopInvitePolling();
    _roomNameController.dispose();
    _joinCodeController.removeListener(_clearJoinCodeError);
    _joinCodeController.dispose();
    _joinCodeFocusNode.dispose();
    super.dispose();
  }

  void _clearJoinCodeError() {
    if (_joinCodeError != null && mounted) {
      setState(() => _joinCodeError = null);
    }
  }

  void _onMultiplayerStateChanged() {
    _syncInvitePolling();
  }

  /// 房主不需要收邀请；登录后空闲态与房客态都要收，轮询开关保持幂等
  void _syncInvitePolling() {
    final shouldPoll =
        _accounts.snapshot.value.loggedIn &&
        _mp.state.value.self?.role != 'owner';
    if (shouldPoll == _invitePolling) return;
    _invitePolling = shouldPoll;
    if (shouldPoll) {
      _mp.startInvitePolling();
      unawaited(_mp.refreshInvites());
    } else {
      _mp.stopInvitePolling();
    }
  }


  void _setState(VoidCallback fn) => setState(fn);

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _mp.state,
        _accounts.snapshot,
        _friends.state,
      ]),
      builder: (context, _) {
        final state = _mp.state.value;
        final loggedIn = _accounts.snapshot.value.loggedIn;
        final stage = _resolveStage(state, loggedIn);
        final notices = _buildTopNotices(state, loggedIn);
        return CuSingleChildScrollView(
          key: const PageStorageKey<String>('online-page-scroll'),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.section,
            AppSpacing.section,
            AppSpacing.section,
            AppSpacing.block,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ① 顶部提示区：页面四段的第 0 槽
              if (notices.isNotEmpty)
                StageItem(
                  key: const ValueKey('online-section-notices'),
                  slot: 0,
                  transitionBuilder: StageTransitions.depthSlide(
                    enterBegin: 0.98,
                    exitEnd: 0.985,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.section),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.related,
                      children: notices,
                    ),
                  ),
                ),
              _buildMasterCard(state, stage),
              _buildListCard(state, loggedIn),
              _buildMoreCard(),
              const ShellBottomNavSpacer(),
            ],
          ),
        );
      },
    );
  }

}
