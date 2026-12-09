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
import 'package:copper_launcher/ui/components/core/cu_collection_view.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_expand.dart';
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
import 'package:flutter/services.dart';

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

  Future<void> _initialize() async {
    await _mp.restore();
    unawaited(_mp.refreshPeers());
    unawaited(_mp.refreshSessionStatus());
    if (_accounts.isLoggedIn && _accounts.account == null) {
      try {
        await _accounts.loadAccount();
      } on Object {
        // 读不到就按未知处理，页面照常
      }
    }
    await _mp.loadCapabilities();
    if (_accounts.isLoggedIn) unawaited(_friends.load());
    if (!mounted) return;
    if (_roomNameController.text.trim().isEmpty) {
      final name = _accounts.account?.username;
      _roomNameController.text = name == null || name.isEmpty
          ? '我的房间'
          : '$name 的房间';
    }
    final state = _mp.state.value;
    if (state.inSession && state.self?.role == 'owner') {
      unawaited(_mp.refreshJoinRequests());
    }
    _syncInvitePolling();
    setState(() {});
  }

  /// 项目级窄布局判据：窄屏（竖屏）一定用窄布局，可用宽度不足时也自动切窄布局
  bool _isCompactWidth(
    BuildContext context,
    double availableWidth, {
    double threshold = 540,
  }) => VersionSettingRow.isNarrowLayout(context) || availableWidth < threshold;

  /// 页面主状态：进行中 / 房间内优先，其次才是登录态与空闲
  _OnlineStage _resolveStage(MultiplayerState state, bool loggedIn) {
    if (state.creating || state.resuming || state.waitingForSession) {
      return _OnlineStage.creating;
    }
    if (state.joining) return _OnlineStage.joining;
    if (state.inSession) {
      return state.self?.role == 'owner'
          ? _OnlineStage.hosting
          : _OnlineStage.guesting;
    }
    if (!loggedIn) return _OnlineStage.signedOut;
    return _OnlineStage.idle;
  }

  bool _ensureLoggedIn() {
    if (_accounts.snapshot.value.loggedIn) return true;
    showFeedbackNotice(
      context: context,
      title: '需要社区账号',
      content: '创建或加入房间需要先登录社区账号',
      tone: CuNoticeTone.warning,
    );
    return false;
  }

  Future<void> _copy(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    showToast(
      context: context,
      text: '已复制$label',
      icon: Icons.check,
      tone: CuNoticeTone.success,
    );
  }

  Future<void> _createRoom() async {
    final caps = _mp.state.value.capabilities;
    if (caps != null && (!caps.usable || !caps.relayEnabled)) {
      showFeedbackNotice(
        context: context,
        title: '服务端暂未开放',
        content: caps.usable ? '联机中继当前不可用' : '联机功能当前未开放',
        tone: CuNoticeTone.warning,
      );
      return;
    }
    if (!_ensureLoggedIn()) return;
    final visibility = (caps == null || caps.visibility.contains(_visibility))
        ? _visibility
        : (caps.visibility.isNotEmpty ? caps.visibility.first : 'private');
    final joinPolicy = (caps == null || caps.joinPolicies.contains(_joinPolicy))
        ? _joinPolicy
        : (caps.joinPolicies.isNotEmpty ? caps.joinPolicies.first : 'public');
    await _stopLanLinkIfJoined();
    await _mp.create(
      activityName: _roomNameController.text.trim().isEmpty
          ? '我的房间'
          : _roomNameController.text.trim(),
      visibility: visibility,
      joinPolicy: joinPolicy,
      requireApproval:
          (caps?.requireApprovalSupported ?? true) && _requireApproval,
      maxPlayers: _maxPlayers,
    );
  }

  Future<void> _joinByCode() async {
    if (!_ensureLoggedIn()) return;
    final raw = _joinCodeController.text.trim();
    final code = _normalizeJoinCode(raw);
    if (code.isEmpty) {
      setState(() {
        _joinCodeError = raw.isEmpty
            ? '还没有房间码，先向房主要 6 位房间码'
            : '房间码格式不对，请输入 6~12 位十六进制';
      });
      _joinCodeFocusNode.requestFocus();
      return;
    }
    if (_joinCodeError != null) {
      setState(() => _joinCodeError = null);
    }
    _joinCodeController.text = code;
    await _stopLanLinkIfJoined();
    await _mp.joinByCode(code);
  }

  /// 两种联机都占本机 6567 与组播 20151，同时开必冲突
  Future<void> _stopLanLinkIfJoined() async {
    if (!LanLinkService.instance.isJoined) return;
    await LanLinkService.instance.leave();
    if (mounted) setState(() {});
  }

  Future<void> _showLanLinkJoin() async {
    if (_mp.state.value.inSession) {
      showFeedbackNotice(
        context: context,
        title: '先退出官方联机房间',
        content: 'LanLink 与官方联机都占本机 6567 端口，同时开会冲突',
        tone: CuNoticeTone.warning,
      );
      return;
    }
    final room = await _showLanLinkJoinDialog(context);
    if (!mounted || room == null) return;
    setState(() {});
    showFeedbackNotice(
      context: context,
      icon: Icons.cable,
      title: '已加入 LanLink 房间',
      content: '${room.code} ${room.displayName} · 进游戏在「局域网游戏」里找它',
      tone: CuNoticeTone.success,
      duration: const Duration(seconds: 8),
    );
  }

  Future<void> _leaveLanLink() async {
    await LanLinkService.instance.leave();
    if (!mounted) return;
    setState(() {});
    showToast(
      context: context,
      text: '已离开 LanLink 房间',
      icon: Icons.link_off,
      tone: CuNoticeTone.info,
    );
  }

  /// 从整段分享文本里抠出房间码；没有就按原样大写
  String _normalizeJoinCode(String input) {
    final text = input.trim();
    final match = RegExp(r'[0-9a-fA-F]{6,12}').firstMatch(text);
    final code = (match?.group(0) ?? text).toUpperCase();
    // 服务端限制 code <= 32 字符，别把整段日志/链接直接发过去
    return code.length <= 32 ? code : '';
  }

  Future<void> _pasteJoinCode() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (text.isEmpty) return;
    final code = _normalizeJoinCode(text);
    if (code.isEmpty) return;
    _joinCodeController.text = code;
  }

  /// 「启动当前游戏」：用主页选中的版本拉起来，云存档/补全走原本那套
  Future<void> _launchCurrentGame() async {
    final version = config.versionOptions.selectedVersion;
    if (version == null) {
      showFeedbackNotice(
        context: context,
        title: '先在主页选一个游戏版本',
        tone: CuNoticeTone.info,
      );
      return;
    }
    await GameInstance.launch(version);
  }

  /// 房间页的退出：房主走关房确认，成员走离房确认
  Future<void> _leaveRoom() async {
    final state = _mp.state.value;
    if (state.self?.role == 'owner') {
      await _confirmCloseRoom();
      return;
    }
    final confirmed = await CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: '退出房间？',
      message: '退出后要重新拿房间码或邀请才能回来。',
      actions: const [
        CuDialogAction(label: '取消'),
        CuDialogAction(label: '退出房间', style: CuDialogActionStyle.danger),
      ],
    );
    if (confirmed) await _mp.leave();
  }

  Future<void> _confirmCloseRoom() async {
    final confirmed = await CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: '关闭房间？',
      message: '关闭后房间码会失效，成员会被断开；重新开房会生成新的房间码。',
      actions: const [
        CuDialogAction(label: '取消'),
        CuDialogAction(label: '关闭房间', style: CuDialogActionStyle.danger),
      ],
    );
    if (confirmed) await _mp.leave();
  }

  /// 房主重建房间：换一个 Peer，绕开失败分配的 120 秒额度
  Future<void> _rebuildRoom() async {
    final state = _mp.state.value;
    if (state.self?.role != 'owner') {
      showFeedbackNotice(
        context: context,
        title: '只有房主能重建',
        content: '成员先退出房间，再让房主重新开房',
        tone: CuNoticeTone.warning,
      );
      return;
    }
    if (state.inSession) {
      await _mp.leave();
      for (var attempt = 0; attempt < 40; attempt++) {
        if (_mp.state.value.session == null) break;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      if (_mp.state.value.session != null) {
        if (mounted) {
          showFeedbackNotice(
            context: context,
            title: '房间没关掉',
            content: '稍等一下再试',
            tone: CuNoticeTone.danger,
          );
        }
        return;
      }
    }
    await _createRoom();
  }

  Future<void> _joinInvite(MdtbbsInvite invite) async {
    await _mp.acceptInvite(invite.inviteId);
  }

  Future<void> _showInviteDialog() async {
    final state = _mp.state.value;
    if (!state.inSession) {
      showFeedbackNotice(
        context: context,
        title: '先开启房间',
        content: '房间开启后才能邀请好友',
        tone: CuNoticeTone.info,
      );
      return;
    }
    await _showInviteFriendDialog(
      context,
      roomCode: state.joinCode,
      onInvite: (userId) => _mp.inviteFriend(userId),
      onCopyCode: state.joinCode == null
          ? null
          : () => _copy(state.joinCode!, '房间码'),
    );
  }

  Future<void> _refreshRoom() async {
    await _mp.refreshPeers();
    unawaited(_mp.refreshSessionStatus());
    if (_mp.state.value.self?.role == 'owner') {
      unawaited(_mp.refreshJoinRequests());
    }
  }

  String _shareText(MultiplayerState state) {
    final name = state.session?.activityName?.trim();
    return '【Copper 联机】'
        '${name == null || name.isEmpty ? '联机房间' : name}\n'
        '房间码 ${state.joinCode ?? '—'}\n'
        '房间码只是入口；能不能进看房间的加入方式\n'
        '用 Copper 启动器 → 联机 → 我是客人，输入这个码';
  }

  /// 状态主控卡的图标
  IconData _stageIcon(_OnlineStage stage) => switch (stage) {
    _OnlineStage.signedOut => Icons.account_circle_outlined,
    _OnlineStage.idle => Icons.meeting_room_outlined,
    _OnlineStage.creating => Icons.hourglass_top_rounded,
    _OnlineStage.joining => Icons.login_rounded,
    _OnlineStage.hosting => Icons.wifi_tethering_rounded,
    _OnlineStage.guesting => Icons.group_outlined,
  };

  /// 状态主控卡的标题：房间中直接用房间名
  String _stageTitle(MultiplayerState state, _OnlineStage stage) {
    final roomName = state.session?.activityName?.trim();
    return switch (stage) {
      _OnlineStage.signedOut => '还没登录社区账号',
      _OnlineStage.idle => '还没有开启房间',
      _OnlineStage.creating =>
        state.resuming || state.waitingForSession ? '正在恢复房间…' : '正在开启房间…',
      _OnlineStage.joining => '正在加入房间…',
      _OnlineStage.hosting || _OnlineStage.guesting =>
        roomName == null || roomName.isEmpty ? '联机房间' : roomName,
    };
  }

  String _stageDescription(MultiplayerState state, _OnlineStage stage) =>
      switch (stage) {
        _OnlineStage.signedOut => '登录后即可创建房间、用房间码加入好友的房间',
        _OnlineStage.idle => '创建房间并把房间码发给朋友，或用房间码加入',
        _OnlineStage.creating => '正在向社区中继申请房间，稍等片刻',
        _OnlineStage.joining => '正在校验房间码并接入联机通道',
        _OnlineStage.hosting => '房间已开启，你是房主；把房间码或邀请发给朋友',
        _OnlineStage.guesting => '你已作为成员加入房间；启动游戏后在「局域网游戏」里找它',
      };

  String _roomPhaseLabel(MultiplayerState state) {
    final retry = _retrySuffix(state);
    return switch (state.phase) {
      MultiplayerPhase.restoring => '正在恢复房间…',
      MultiplayerPhase.creating => '正在开启房间…',
      MultiplayerPhase.joining => '正在加入房间…',
      MultiplayerPhase.reconnecting =>
        '联机断开了，正在重连（${state.reconnectAttempt}/3）…$retry',
      MultiplayerPhase.preparing => '正在准备联机…',
      MultiplayerPhase.ready => '可以进游戏了',
      MultiplayerPhase.failed => '连不上联机服务器$retry',
      MultiplayerPhase.leaving => '正在离开房间…',
      MultiplayerPhase.idle => '房间已开启，等待准备联机',
    };
  }

  /// 房间里的进游戏提示
  String _gameHint(MultiplayerState state) {
    final isOwner = state.self?.role == 'owner';
    if (!state.proxyRunning) {
      return state.proxyError != null ? '联机通道没起来，先点上面的「重试」' : '正在准备联机通道…';
    }
    if (isOwner) return '进游戏并开「主机」房间，好友就能进来';
    return '进游戏 → 加入游戏 → 在「局域网游戏」里找房间'
        '（没出现就直连 ${state.localAddress ?? '127.0.0.1:6567'}）';
  }

  int? _retrySeconds(MultiplayerState state) {
    final at = state.proxyRetryAt;
    if (at == null) return null;
    final seconds = at.difference(DateTime.now()).inSeconds;
    return seconds < 0 ? 0 : seconds;
  }

  String _retrySuffix(MultiplayerState state) {
    final seconds = _retrySeconds(state);
    if (seconds == null) return '';
    return seconds <= 0 ? '（正在重试…）' : '（$seconds 秒后自动重试）';
  }

  String _diagnostics(MultiplayerState state) {
    return [
      'session=${state.session?.id ?? '—'}',
      'peer=${state.self?.peerId ?? '—'}',
      'role=${state.self?.role ?? '—'}',
      // 房间码是加入凭证：保留前缀 / 后缀便于对照，中段打码
      'joinCode=${state.joinCode == null ? '—' : maskForLog(state.joinCode!)}',
      'proxy=${state.proxyRunning}',
      'local=${state.localAddress ?? '—'}',
      'reconnect=${state.reconnectAttempt}',
      'heartbeatFailures=${state.heartbeatFailures}',
      'error=${state.proxyError ?? '—'}',
    ].join('\n');
  }

  String _effectiveVisibility(MdtbbsMultiplayerCapabilities? caps) {
    if (caps == null) return _visibility;
    if (caps.visibility.contains(_visibility)) return _visibility;
    return caps.visibility.isNotEmpty ? caps.visibility.first : _visibility;
  }

  String _effectiveJoinPolicy(MdtbbsMultiplayerCapabilities? caps) {
    if (caps == null) return _joinPolicy;
    if (caps.joinPolicies.contains(_joinPolicy)) return _joinPolicy;
    return caps.joinPolicies.isNotEmpty ? caps.joinPolicies.first : _joinPolicy;
  }

  String _visibilityLabel(String value) => switch (value) {
    'private' => '不在列表里出现',
    'friends' => '仅好友列表可见',
    'public' => '所有人可见',
    'unlisted' => '不在列表里出现',
    _ => value,
  };

  String _joinPolicyLabel(String value) => switch (value) {
    'invite_only' => '仅受邀者',
    'friends' => '仅好友',
    'public' => '任何入口都可进',
    'open' => '拿到房间码就能进',
    'request' => '需我同意',
    _ => value,
  };

  String _peerStatusLabel(String status) => switch (status) {
    'active' => '在线',
    'joining' => '加入中',
    'disconnected' => '已断开',
    'expired' => '已过期',
    _ => status,
  };

  /// 房间人数：在线成员数优先，未知时显示「—」
  String _roomPlayerLabel(MultiplayerState state) {
    final session = state.session;
    if (session == null) return '—';
    final online = state.onlinePeerCount > 0 ? state.onlinePeerCount : '—';
    return '$online / ${session.maxPlayers} 人';
  }

  /// 列表卡当前可用的子列表：成员 → 加入申请（房主） → 邀请
  List<_OnlineListTab> _listTabs(MultiplayerState state) => [
    if (state.inSession) _OnlineListTab.members,
    if (state.inSession && state.self?.role == 'owner') _OnlineListTab.requests,
    _OnlineListTab.invites,
  ];

  String _listTabLabel(_OnlineListTab tab, MultiplayerState state) =>
      switch (tab) {
        _OnlineListTab.members => '成员 ${state.peers.length}',
        _OnlineListTab.requests => '申请 ${state.joinRequests.length}',
        _OnlineListTab.invites => '邀请 ${state.invites.length}',
      };

  String _presetDescription() =>
      '当前：${_visibilityLabel(_visibility)} · ${_joinPolicyLabel(_joinPolicy)}';

  /// 成员头像：自己用账号头像，好友用好友资料，陌生人用拉到的公开资料
  String? _peerAvatarUrl(String userId, {required bool isSelf}) {
    if (isSelf) return AccountManager.instance.snapshot.value.avatarUrl;
    for (final entry in MdtbbsFriendsService.instance.state.value.friends) {
      if ('${entry.user.userId}' == userId) return entry.user.avatarUrl;
    }
    return _peerProfiles[userId]?.avatarUrl;
  }

  bool _isFriend(String userId) {
    for (final entry in MdtbbsFriendsService.instance.state.value.friends) {
      if ('${entry.user.userId}' == userId) return true;
    }
    return false;
  }

  String? _peerName(String userId) {
    final profile = _peerProfiles[userId];
    if (profile != null && profile.username.isNotEmpty) return profile.username;
    for (final entry in MdtbbsFriendsService.instance.state.value.friends) {
      if ('${entry.user.userId}' == userId) return entry.user.username;
    }
    return null;
  }

  void _ensurePeerProfile(String userId) {
    final id = int.tryParse(userId);
    if (id == null || id <= 0) return;
    if (_peerProfiles.containsKey(userId) ||
        _peerProfileLoading.contains(userId)) {
      return;
    }
    _peerProfileLoading.add(userId);
    unawaited(() async {
      try {
        final token = await AccountManager.instance.ensureAccessToken();
        if (token == null) return;
        final profile = await MdtbbsFriendsApi.userProfile(
          accessToken: token,
          userId: id,
        );
        if (!mounted) return;
        setState(() => _peerProfiles[userId] = profile);
      } on Object {
        // 读不到就继续显示「用户 <id>」
      } finally {
        _peerProfileLoading.remove(userId);
      }
    }());
  }

  Future<void> _addPeerAsFriend(String userId) async {
    final id = int.tryParse(userId);
    if (id == null || id <= 0 || _friendRequestSent.contains(userId)) return;
    try {
      final token = await AccountManager.instance.ensureAccessToken();
      if (token == null) {
        if (mounted) {
          showFeedbackNotice(
            context: context,
            title: '先登录，或检查网络',
            tone: CuNoticeTone.warning,
          );
        }
        return;
      }
      await MdtbbsFriendsApi.sendRequest(accessToken: token, targetUserId: id);
      if (!mounted) return;
      setState(() => _friendRequestSent.add(userId));
      showToast(
        context: context,
        text: '已发送好友请求',
        icon: Icons.check,
        tone: CuNoticeTone.success,
      );
    } on Object catch (error) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: '加好友失败',
        content: removeNewlines('$error'),
        tone: CuNoticeTone.danger,
      );
    }
  }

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

  // ── ① 顶部阻断 / 进行中提示区 ───────────────────────────────

  List<Widget> _buildTopNotices(MultiplayerState state, bool loggedIn) {
    final caps = state.capabilities;
    final retrySeconds = _retrySeconds(state);
    final canRetry =
        !state.startingProxy && (retrySeconds == null || retrySeconds <= 0);
    final session = state.session;
    final notices = <Widget>[
      if (!loggedIn)
        const CuNotice(
          tone: CuNoticeTone.info,
          title: '需要社区账号',
          text: '创建 / 加入房间需要先登录社区账号；LanLink 用社区模组房间码，不登录也能加入',
        ),
      if (caps != null && (!caps.usable || !caps.relayEnabled))
        CuNotice(
          tone: CuNoticeTone.warning,
          title: '联机服务暂不可用',
          text: caps.usable ? '联机中继当前不可用，开房后可能连不上' : '联机功能当前未开放',
        ),
      if (state.reconnecting)
        CuNotice(
          tone: CuNoticeTone.warning,
          title: '联机断开，正在重连',
          text: '第 ${state.reconnectAttempt}/3 次${_retrySuffix(state)}',
        ),
      if (state.proxyError != null)
        CuNotice(
          tone: CuNoticeTone.danger,
          title: '联机通道异常',
          text: '${state.proxyError!}${_retrySuffix(state)}',
          action: CuButton(
            kind: CuButtonKind.quiet,
            icon: Icons.refresh_rounded,
            label: retrySeconds != null && retrySeconds > 0
                ? '$retrySeconds 秒后可重试'
                : '重试',
            enabled: canRetry,
            onTap: canRetry ? () => unawaited(_mp.retryProxy()) : null,
          ),
        )
      else if (state.heartbeatFailures > 0)
        CuNotice(
          tone: CuNoticeTone.warning,
          title: '网络不稳定',
          text: '心跳失败 ${state.heartbeatFailures} 次，游戏里可能卡顿',
        ),
      if (session?.status == 'closing' || session?.status == 'expired')
        CuNotice(
          tone: CuNoticeTone.warning,
          title: session!.status == 'closing' ? '房间正在关闭' : '房间已过期',
          text: '房间关闭后房间码会失效，需要重新开房',
        ),
      if (state.lastMessage != null)
        CuNotice(
          tone: state.lastMessageIsError
              ? CuNoticeTone.danger
              : CuNoticeTone.info,
          text: state.lastMessage!,
          onClose: _mp.clearMessage,
        ),
      if (LanLinkService.instance.isJoined)
        CuNotice(
          tone: CuNoticeTone.note,
          icon: Icons.cable_rounded,
          title: 'LanLink 已加入',
          text: _lanLinkSummary(),
          action: CuButton(
            kind: CuButtonKind.plain,
            icon: Icons.link_off,
            label: '离开 LanLink 房间',
            onTap: () => unawaited(_leaveLanLink()),
          ),
        ),
    ];
    return notices;
  }

  String _lanLinkSummary() {
    final room = LanLinkService.instance.activeRoom;
    final name = room == null || room.displayName.isEmpty
        ? 'LanLink 房间'
        : room.displayName;
    return '${room?.code ?? ''}  $name · 本机桥 ${LanLinkService.instance.localAddress}；'
        '进游戏在「局域网游戏」里找它';
  }

  // ── ② 核心状态主控卡 ──────────────────────────────────────

  Widget _buildMasterCard(MultiplayerState state, _OnlineStage stage) {
    return _buildSectionCard(
      slot: 1,
      enterKey: 'status',
      title: '联机状态',
      subtitle: '创建房间、加入房间与房间运行状态都在这里',
      children: [_buildStatusBlock(state, stage)],
    );
  }

  /// 页面分段的统一卡壳：与 `VersionSettingCard` 同一套视觉（标题在卡外、卡面底 +
  /// 12 圆角 + 1px 描边 + 卡内分割线内衬），区别只在页面自己控制 [StageItem]
  /// 的槽位与 Key，让四段走路由舞台的 0/1/2/3 错峰
  Widget _buildSectionCard({
    required int slot,
    required String enterKey,
    required String title,
    String? subtitle,
    required List<Widget> children,
    Set<int>? dividerAfter,
  }) {
    final decorated = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      // 与 VersionSettingCard 相同：只在这些下标之后补一条带内衬的 1px 线
      if (i > 0 && (dividerAfter?.contains(i - 1) ?? false)) {
        decorated.add(_buildCardDivider());
      }
      decorated.add(children[i]);
    }
    final card = CuContentPanel(
      title: title,
      subtitle: subtitle,
      margin: EdgeInsets.zero,
      children: decorated,
    );
    return StageItem(
      key: ValueKey('online-section-$enterKey'),
      slot: slot,
      transitionBuilder: StageTransitions.depthSlide(
        enterBegin: 0.98,
        exitEnd: 0.985,
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.block),
        child: card,
      ),
    );
  }

  /// 卡内语义分割线：1px 线 + 上下各 4 内衬（与 VersionSettingCard 的卡内线同参）
  Widget _buildCardDivider() {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.tight),
      child: SizedBox(
        height: AppBorderWidth.hairline,
        width: double.infinity,
        child: ColoredBox(color: colors.border),
      ),
    );
  }

  /// 状态主控卡内层的凹槽块：状态头 + 该状态唯一的主行动
  ///
  /// 整块（头 + 体）包在状态段的 [SectionStage] 里：状态切换只在这里播轻量过渡，
  /// 页面其它三段与路由入场不受影响
  Widget _buildStatusBlock(MultiplayerState state, _OnlineStage stage) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.group),
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = _isCompactWidth(
            context,
            constraints.maxWidth,
            threshold: 620,
          );
          final content = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.group,
            children: [
              _buildStatusHeader(state, stage),
              switch (stage) {
                _OnlineStage.signedOut => _buildSignedOutBody(compact),
                _OnlineStage.idle => _buildIdleBody(state, compact),
                _OnlineStage.creating => _buildLoadingBox(
                  state.resuming || state.waitingForSession
                      ? '正在恢复房间…'
                      : '正在开启房间…',
                ),
                _OnlineStage.joining => _buildLoadingBox('正在加入房间…'),
                _OnlineStage.hosting ||
                _OnlineStage.guesting => _buildRoomBody(state, compact),
              },
            ],
          );
          return SectionStage.section(
            key: const ValueKey('online-stage-section'),
            stageId: 'online-stage-${stage.name}',
            direction: StageDirection.none,
            parentSlotOffset: 1,
            animateHeight: true,
            clipContent: true,
            child: StageItem(
              slot: 0,
              transitionBuilder: StageTransitions.fadeScale(
                begin: 0.98,
                exitEnd: 0.99,
              ),
              child: content,
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatusHeader(MultiplayerState state, _OnlineStage stage) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final inRoom =
        stage == _OnlineStage.hosting || stage == _OnlineStage.guesting;
    final refreshing = state.refreshingPeers;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.group,
      children: [
        Container(
          width: AppControlHeight.standard,
          height: AppControlHeight.standard,
          decoration: BoxDecoration(
            color: colors.cardBackground,
            borderRadius: AppRadius.itemShape,
            border: Border.all(
              color: colors.border,
              width: AppBorderWidth.hairline,
            ),
          ),
          child: Icon(
            _stageIcon(stage),
            size: AppIconSize.item,
            color: stage == _OnlineStage.signedOut
                ? colors.itemSecondary
                : colors.accentText,
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.tight,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.related,
                runSpacing: AppSpacing.tight,
                children: [
                  Text(
                    _stageTitle(state, stage),
                    style: textTheme.titleSmall?.copyWith(
                      color: colors.itemPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  ..._buildStatusBadges(state, stage),
                ],
              ),
              Text(
                _stageDescription(state, stage),
                style: textTheme.bodySmall?.copyWith(
                  color: colors.itemSecondary,
                ),
              ),
            ],
          ),
        ),
        if (inRoom)
          CuIconButton(
            icon: Icons.refresh_rounded,
            iconSize: AppIconSize.item,
            hint: '刷新房间状态',
            enabled: !refreshing,
            onTap: refreshing ? null : () => unawaited(_refreshRoom()),
          ),
      ],
    );
  }

  List<Widget> _buildStatusBadges(MultiplayerState state, _OnlineStage stage) {
    final status = state.session?.status;
    return [
      if (stage == _OnlineStage.hosting)
        const CuBadge(label: '房主', tone: CuBadgeTone.accent),
      if (stage == _OnlineStage.guesting)
        const CuBadge(label: '成员', tone: CuBadgeTone.neutral),
      if (stage == _OnlineStage.creating || stage == _OnlineStage.joining)
        const CuBadge(label: '进行中', tone: CuBadgeTone.note),
      if (status == 'closing' || status == 'expired')
        CuBadge(
          label: status == 'closing' ? '正在关闭' : '已过期',
          tone: CuBadgeTone.danger,
        ),
    ];
  }

  Widget _buildLoadingBox(String message) {
    if (!MediaQuery.disableAnimationsOf(context)) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.section),
        child: CuLoadingState(message: message),
      );
    }
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Row(
      spacing: AppSpacing.related,
      children: [
        SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            value: 0.72,
            strokeWidth: 2,
            color: colors.interactive,
          ),
        ),
        Expanded(
          child: Text(
            message,
            style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
          ),
        ),
      ],
    );
  }

  // ── ②-未登录 ──────────────────────────────────────────────

  Widget _buildSignedOutBody(bool compact) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.group,
      children: [
        Text(
          '创建或加入房间需要先登录社区账号；LanLink 用社区模组的房间码，不登录也能加入。',
          style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
        ),
        _buildActionArea(
          compact: compact,
          primary: CuButton(
            kind: CuButtonKind.solid,
            size: CuButtonSize.large,
            icon: Icons.account_circle_outlined,
            label: '去登录',
            expanded: compact,
            onTap: () => Navigator.pushNamed(context, accountPageRouteKey),
          ),
          secondary: [
            CuButton(
              kind: CuButtonKind.plain,
              icon: Icons.cable_rounded,
              label: 'LanLink 加入',
              onTap: () => unawaited(_showLanLinkJoin()),
            ),
          ],
        ),
      ],
    );
  }

  // ── ②-空闲（建房 / 加入 / LanLink） ───────────────────────

  Widget _buildIdleBody(MultiplayerState state, bool compact) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.group,
      children: [
        // 入口分段是页内主分段，但宽布局下不拉满整张卡
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: compact ? double.infinity : 480,
            ),
            child: CuSegment(
              options: const ['创建房间', '加入房间', 'LanLink'],
              value: _mode.index,
              onChanged: (index) {
                if (index == _mode.index) return;
                final forward = index > _mode.index;
                setState(() {
                  _modeDirection = StageDirection.step(
                    forward: forward,
                    horizontal: true,
                  );
                  _mode = _OnlineMode.values[index];
                });
              },
            ),
          ),
        ),
        SectionStage.section(
          key: const ValueKey('online-mode-section'),
          stageId: 'online-mode-${_mode.name}',
          direction: _modeDirection,
          animateHeight: false,
          clipContent: true,
          child: StageItem(
            slot: 0,
            transitionBuilder: StageTransitions.fadeSlide(),
            child: switch (_mode) {
              _OnlineMode.create => _buildCreateForm(state, compact),
              _OnlineMode.join => _buildJoinForm(state, compact),
              _OnlineMode.lanlink => _buildLanLinkForm(compact),
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCreateForm(MultiplayerState state, bool compact) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final caps = state.capabilities;
    final approvalSupported = caps?.requireApprovalSupported ?? true;
    final presetIndex = _roomPresets.indexWhere(
      (preset) =>
          preset.visibility == _visibility && preset.joinPolicy == _joinPolicy,
    );
    final presetLabels = [
      for (final preset in _roomPresets) preset.label,
      if (presetIndex < 0) '自定义',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.group,
      children: [
        CuTextField(
          controller: _roomNameController,
          label: '房间名',
          hint: '好友在邀请里看到的房间名',
        ),
        _buildSettingRow(
          title: '人数',
          description: '房间最多容纳的玩家数',
          controlWidth: 220,
          control: CuSelect<int>(
            expanded: true,
            options: [
              for (final count in _maxPlayerChoices)
                CuSelectOption(value: count, label: '$count 人'),
            ],
            value: _maxPlayers,
            onChanged: (value) => setState(() => _maxPlayers = value),
          ),
        ),
        _buildSettingRow(
          title: '进房需我同意',
          description: approvalSupported
              ? (_requireApproval
                    ? '符合加入条件的人也要我同意才进得来'
                    : '符合条件的人拿到房间码就能直接进')
              : '服务端暂不支持「需我同意」这一项',
          control: CuSwitch(
            value: _requireApproval,
            enabled: approvalSupported,
            onChanged: approvalSupported
                ? (value) => setState(() => _requireApproval = value)
                : null,
          ),
        ),
        Text(
          '加入方式预设',
          style: textTheme.labelMedium?.copyWith(color: colors.itemSecondary),
        ),
        // 宽布局给表单分段固定占宽，别让三格预设拉满整张卡
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: compact ? double.infinity : 380,
            ),
            child: CuSegment(
              options: presetLabels,
              value: presetIndex < 0 ? _roomPresets.length : presetIndex,
              onChanged: (index) {
                if (index >= _roomPresets.length) return;
                final preset = _roomPresets[index];
                setState(() {
                  _visibility = preset.visibility;
                  _joinPolicy = preset.joinPolicy;
                });
              },
            ),
          ),
        ),
        Text(
          _presetDescription(),
          style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
        ),
        _buildAdvancedBlock(caps),
        _buildActionArea(
          compact: compact,
          primary: CuButton(
            kind: CuButtonKind.solid,
            size: CuButtonSize.large,
            icon: Icons.add_rounded,
            label: '创建房间',
            expanded: compact,
            onTap: () => unawaited(_createRoom()),
          ),
          secondary: [
            CuButton(
              kind: CuButtonKind.quiet,
              icon: Icons.refresh_rounded,
              label: '重新读取联机能力',
              onTap: () => unawaited(_mp.loadCapabilities(force: true)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildJoinForm(MultiplayerState state, bool compact) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.group,
      children: [
        CuTextField(
          controller: _joinCodeController,
          focusNode: _joinCodeFocusNode,
          label: '房间码',
          hint: '6~12 位房间码，可粘贴整段分享文本',
          error: _joinCodeError,
          enabled: !state.joining,
          onSubmitted: (_) => unawaited(_joinByCode()),
        ),
        Text(
          '向房主要 6 位房间码；房间码只是入口，能不能进看房主设的加入方式。'
          '加入后启动游戏，在「局域网游戏」里找房间。',
          style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
        ),
        _buildActionArea(
          compact: compact,
          primary: CuButton(
            kind: CuButtonKind.solid,
            size: CuButtonSize.large,
            icon: Icons.login_rounded,
            label: '加入房间',
            expanded: compact,
            enabled: !state.joining,
            onTap: state.joining ? null : () => unawaited(_joinByCode()),
          ),
          secondary: [
            CuButton(
              kind: CuButtonKind.plain,
              icon: Icons.content_paste_rounded,
              label: '粘贴房间码',
              enabled: !state.joining,
              onTap: state.joining ? null : () => unawaited(_pasteJoinCode()),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLanLinkForm(bool compact) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.group,
      children: [
        Text(
          'LanLink 用社区模组的 MDT-XXXXXX 房间码加入；它和官方联机都占本机 6567 端口，'
          '两者不能同时开。加入后进游戏，在「局域网游戏」里找房间。',
          style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
        ),
        _buildActionArea(
          compact: compact,
          primary: CuButton(
            kind: CuButtonKind.solid,
            size: CuButtonSize.large,
            icon: Icons.cable_rounded,
            label: 'LanLink 加入',
            expanded: compact,
            onTap: () => unawaited(_showLanLinkJoin()),
          ),
        ),
      ],
    );
  }

  /// 高级选项：默认收起，展开后是可见范围与加入方式两个正交下拉
  Widget _buildAdvancedBlock(MdtbbsMultiplayerCapabilities? caps) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildExpandHeader(
          icon: Icons.tune_rounded,
          label: _advancedExpanded ? '收起高级选项' : '展开高级选项',
          expanded: _advancedExpanded,
          onTap: () => setState(() => _advancedExpanded = !_advancedExpanded),
        ),
        CuExpand(
          expanded: _advancedExpanded,
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.related),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.group,
              children: [
                if (caps == null)
                  Text(
                    '正在读取服务端能力…',
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.itemHint,
                    ),
                  )
                else ...[
                  _buildSettingRow(
                    title: '谁能看到房间',
                    description: '只决定房间会不会出现在大厅列表里',
                    controlWidth: 220,
                    control: CuSelect<String>(
                      expanded: true,
                      options: [
                        for (final value in caps.visibility)
                          CuSelectOption(
                            value: value,
                            label: _visibilityLabel(value),
                          ),
                      ],
                      value: _effectiveVisibility(caps),
                      onChanged: (value) =>
                          setState(() => _visibility = value),
                    ),
                  ),
                  _buildSettingRow(
                    title: '谁能加入',
                    description: '只决定谁有资格进这个房间',
                    controlWidth: 220,
                    control: CuSelect<String>(
                      expanded: true,
                      options: [
                        for (final value in caps.joinPolicies)
                          CuSelectOption(
                            value: value,
                            label: _joinPolicyLabel(value),
                          ),
                      ],
                      value: _effectiveJoinPolicy(caps),
                      onChanged: (value) =>
                          setState(() => _joinPolicy = value),
                    ),
                  ),
                  Text(
                    '可见范围与加入方式是两个正交选项；「需我同意」是独立的开关。',
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.itemHint,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── ②-房间中（房主 / 房客） ───────────────────────────────

  Widget _buildRoomBody(MultiplayerState state, bool compact) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final session = state.session!;
    final isOwner = state.self?.role == 'owner';
    final code = state.joinCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.group,
      children: [
        _buildJoinCodeBlock(state, compact),
        Wrap(
          spacing: AppSpacing.related,
          runSpacing: AppSpacing.tight,
          children: [
            CuBadge(
              label: _roomPlayerLabel(state),
              tone: CuBadgeTone.neutral,
            ),
            CuBadge(
              label: _visibilityLabel(session.visibility),
              tone: CuBadgeTone.neutral,
            ),
            CuBadge(
              label: _joinPolicyLabel(session.joinPolicy),
              tone: CuBadgeTone.note,
            ),
            if (session.requireApproval == true)
              const CuBadge(label: '需我同意', tone: CuBadgeTone.note),
          ],
        ),
        Text(
          _roomPhaseLabel(state),
          style: textTheme.bodySmall?.copyWith(
            color: state.proxyError != null
                ? colors.error
                : state.proxyRunning
                ? colors.accentText
                : colors.itemSecondary,
          ),
        ),
        Text(
          _gameHint(state),
          style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
        ),
        _buildActionArea(
          compact: compact,
          primary: CuButton(
            kind: CuButtonKind.solid,
            size: CuButtonSize.large,
            icon: Icons.play_arrow_rounded,
            label: '启动当前游戏',
            expanded: compact,
            onTap: () => unawaited(_launchCurrentGame()),
          ),
          secondary: [
            if (isOwner)
              CuButton(
                kind: CuButtonKind.plain,
                icon: Icons.person_add_alt_1_outlined,
                label: '邀请好友',
                onTap: () => unawaited(_showInviteDialog()),
              ),
            if (code != null)
              CuButton(
                kind: CuButtonKind.plain,
                icon: Icons.ios_share_rounded,
                label: '分享房间信息',
                onTap: () => unawaited(_copy(_shareText(state), '房间信息')),
              ),
            if (state.proxyError != null)
              CuButton(
                kind: CuButtonKind.quiet,
                icon: Icons.copy_all_outlined,
                label: '复制诊断',
                onTap: () =>
                    unawaited(_copy(_diagnostics(state), '诊断信息')),
              ),
            if (isOwner && state.proxyError != null)
              CuButton(
                kind: CuButtonKind.quiet,
                icon: Icons.restart_alt,
                label: '重建房间',
                enabled: !state.leaving,
                onTap: state.leaving
                    ? null
                    : () => unawaited(_rebuildRoom()),
              ),
            CuButton(
              kind: CuButtonKind.solid,
              danger: true,
              icon: isOwner
                  ? Icons.stop_circle_outlined
                  : Icons.logout_rounded,
              label: isOwner
                  ? (state.leaving ? '正在关闭…' : '关闭房间')
                  : (state.leaving ? '正在离开…' : '离开房间'),
              enabled: !state.leaving,
              onTap: state.leaving
                  ? null
                  : () => unawaited(
                      isOwner ? _confirmCloseRoom() : _leaveRoom(),
                    ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildJoinCodeBlock(MultiplayerState state, bool compact) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final code = state.joinCode;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.group,
        vertical: AppSpacing.related,
      ),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: AppRadius.controlShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: Row(
        spacing: AppSpacing.related,
        children: [
          Icon(
            Icons.vpn_key_outlined,
            size: AppIconSize.item,
            color: colors.itemHint,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.inline,
              children: [
                Text(
                  '房间码',
                  style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
                ),
                if (code == null)
                  Text(
                    state.inSession
                        ? '这个可见范围没有房间码，只能靠邀请进入'
                        : '开启房间后显示房间码',
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.itemSecondary,
                    ),
                  )
                else
                  CuPressable(
                    onTap: () => unawaited(_copy(code, '房间码')),
                    borderRadius: AppRadius.itemShape,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.tight,
                      vertical: AppSpacing.inline,
                    ),
                    child: Text(
                      code,
                      style:
                          (compact
                                  ? textTheme.headlineSmall
                                  : textTheme.displaySmall)
                              ?.copyWith(
                                color: colors.accentText,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 2,
                              ),
                    ),
                  ),
              ],
            ),
          ),
          if (code != null)
            CuButton(
              kind: CuButtonKind.quiet,
              size: CuButtonSize.compact,
              icon: Icons.copy_rounded,
              label: '复制',
              onTap: () => unawaited(_copy(code, '房间码')),
            ),
        ],
      ),
    );
  }

  // ── ③ 成员 / 加入申请 / 邀请列表卡 ─────────────────────────

  Widget _buildListCard(MultiplayerState state, bool loggedIn) {
    final tabs = _listTabs(state);
    final resolvedIndex = tabs.indexOf(_listTab);
    final tabIndex = resolvedIndex >= 0 ? resolvedIndex : 0;
    return _buildSectionCard(
      slot: 2,
      enterKey: 'list',
      title: state.inSession ? '房间成员与邀请' : '收到的邀请',
      subtitle: state.inSession ? '成员、待处理的加入申请与房间邀请' : '好友发来的房间邀请 5 分钟内有效',
      dividerAfter: const {0},
      children: [
        _buildListHeader(state, loggedIn, tabs, tabIndex),
        // 子列表切段舞台：只有用户主动切段才换 stageId（epoch 自增），
        // 窗口 resize / 状态变化不重播
        SectionStage.section(
          key: const ValueKey('online-list-section'),
          stageId: 'online-list-$_listEpoch',
          direction: _listDirection,
          parentSlotOffset: 2,
          animateInitial: true,
          animateHeight: true,
          clipContent: true,
          child: _buildListBody(state, loggedIn, tabs[tabIndex]),
        ),
      ],
    );
  }

  Widget _buildListHeader(
    MultiplayerState state,
    bool loggedIn,
    List<_OnlineListTab> tabs,
    int tabIndex,
  ) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final tab = tabs[tabIndex];
    final loading = switch (tab) {
      _OnlineListTab.members => state.refreshingPeers,
      _OnlineListTab.requests => state.loadingJoinRequests,
      _OnlineListTab.invites => state.loadingInvites,
    };
    final onRefresh = switch (tab) {
      _OnlineListTab.members => () => unawaited(_refreshRoom()),
      _OnlineListTab.requests => () =>
          unawaited(_mp.refreshJoinRequests(announce: true)),
      _OnlineListTab.invites => () =>
          unawaited(_mp.refreshInvites(announce: true)),
    };
    final segmentOrLabel = tabs.length > 1
        ? CuSegment(
            options: [for (final item in tabs) _listTabLabel(item, state)],
            value: tabIndex,
            onChanged: (index) {
              if (tabs[index] == _listTab) return;
              final forward = index > tabIndex;
              setState(() {
                _listDirection = StageDirection.step(
                  forward: forward,
                  horizontal: true,
                );
                _listTab = tabs[index];
                _listEpoch++;
              });
            },
          )
        : Text(
            _listTabLabel(tab, state),
            style: textTheme.bodyMedium?.copyWith(
              color: colors.itemSecondary,
            ),
          );
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = _isCompactWidth(
          context,
          constraints.maxWidth,
          threshold: 540,
        );
        return Row(
          spacing: AppSpacing.related,
          children: [
            // 窄布局分段撑满剩余宽度；宽布局给固定占宽，别让三格分段拉满整张卡
            if (compact)
              Expanded(child: segmentOrLabel)
            else ...[
              SizedBox(width: 300, child: segmentOrLabel),
              const Spacer(),
            ],
            CuIconButton(
              icon: Icons.refresh_rounded,
              iconSize: AppIconSize.item,
              hint: '刷新列表',
              enabled: loggedIn && !loading,
              onTap: loggedIn && !loading ? onRefresh : null,
            ),
          ],
        );
      },
    );
  }

  Widget _buildListBody(
    MultiplayerState state,
    bool loggedIn,
    _OnlineListTab tab,
  ) {
    if (!loggedIn) {
      return _buildEmpty(
        icon: Icons.mark_email_unread_outlined,
        title: '登录后查看房间邀请',
        message: '好友在房间里点「邀请」后，这里会出现可加入的房间',
      );
    }
    return switch (tab) {
      _OnlineListTab.members => _buildMemberList(state),
      _OnlineListTab.requests => _buildJoinRequestList(state),
      _OnlineListTab.invites => _buildInviteList(state),
    };
  }

  Widget _buildEmpty({
    required IconData icon,
    required String title,
    String? message,
  }) {
    return StageItem(
      slot: 0,
      transitionBuilder: StageTransitions.fadeSlide(),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.section),
        child: CuEmptyState(icon: icon, title: title, message: message),
      ),
    );
  }

  Widget _buildMemberList(MultiplayerState state) {
    if (state.peers.isEmpty) {
      return _buildEmpty(
        icon: Icons.group_outlined,
        title: '还没有成员加入',
        message: '把房间码发给朋友，或点上方「邀请好友」',
      );
    }
    return CuCollectionView<MdtbbsPeer>(
      items: state.peers,
      mode: CuCollectionViewMode.list,
      listWrappedInCard: false,
      lazy: false,
      stageKey: const ValueKey('online-members'),
      cardBuilder: (context, peer, index) => _buildPeerRow(state, peer),
      rowBuilder: (context, peer, index) => _buildPeerRow(state, peer),
    );
  }

  Widget _buildJoinRequestList(MultiplayerState state) {
    if (state.joinRequests.isEmpty) {
      return _buildEmpty(
        icon: Icons.how_to_reg_outlined,
        title: '还没有待处理的加入申请',
        message: '有人申请加入时，这里会出现同意 / 拒绝按钮',
      );
    }
    return CuCollectionView<MdtbbsJoinRequest>(
      items: state.joinRequests,
      mode: CuCollectionViewMode.list,
      listWrappedInCard: false,
      lazy: false,
      stageKey: const ValueKey('online-join-requests'),
      cardBuilder: (context, request, index) =>
          _buildJoinRequestRow(state, request),
      rowBuilder: (context, request, index) =>
          _buildJoinRequestRow(state, request),
    );
  }

  Widget _buildInviteList(MultiplayerState state) {
    if (state.invites.isEmpty) {
      return _buildEmpty(
        icon: Icons.mark_email_unread_outlined,
        title: '还没有收到邀请',
        message: '好友在「好友」页或房间里点「邀请」；也可以直接把房间码发给朋友',
      );
    }
    return CuCollectionView<MdtbbsInvite>(
      items: state.invites,
      mode: CuCollectionViewMode.list,
      listWrappedInCard: false,
      lazy: false,
      stageKey: const ValueKey('online-invites'),
      cardBuilder: (context, invite, index) => _buildInviteRow(state, invite),
      rowBuilder: (context, invite, index) => _buildInviteRow(state, invite),
    );
  }

  Widget _buildPeerRow(MultiplayerState state, MdtbbsPeer peer) {
    final isSelf = state.self?.peerId == peer.peerId;
    final active = peer.status == 'active';
    final friend = _isFriend(peer.userId);
    // 非好友又没资料：先拉一次公开资料，把名字显示出来
    if (!isSelf && !friend) _ensurePeerProfile(peer.userId);
    final known = _peerName(peer.userId);
    final name = isSelf ? '我' : (known ?? '用户 ${peer.userId}');
    final requested = _friendRequestSent.contains(peer.userId);
    return CuListTile(
      leading: UserAvatar(
        url: _peerAvatarUrl(peer.userId, isSelf: isSelf),
        size: 28,
        fallbackIcon: active ? Icons.person : Icons.person_off_outlined,
      ),
      title: Text(name),
      subtitle: Text(peer.role == 'owner' ? '房主' : '成员'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.related,
        children: [
          if (!isSelf && !friend)
            CuButton(
              kind: CuButtonKind.plain,
              size: CuButtonSize.compact,
              icon: Icons.person_add_alt_1_outlined,
              label: requested ? '已发送' : '加好友',
              enabled: !requested,
              onTap: requested
                  ? null
                  : () => unawaited(_addPeerAsFriend(peer.userId)),
            ),
          CuBadge(
            label: _peerStatusLabel(peer.status),
            tone: active ? CuBadgeTone.success : CuBadgeTone.neutral,
          ),
        ],
      ),
    );
  }

  Widget _buildJoinRequestRow(
    MultiplayerState state,
    MdtbbsJoinRequest request,
  ) {
    final busy = state.busyJoinRequestId == request.requestId;
    final createdAt = DateTime.tryParse(request.createdAt ?? '')?.toLocal();
    return CuListTile(
      leading: UserAvatar(
        url: request.avatarUrl,
        size: 28,
        fallbackIcon: Icons.person,
      ),
      title: Text(request.displayName),
      subtitle: Text(
        createdAt == null ? '申请加入房间' : '${timeSince(createdAt)}申请',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.related,
        children: [
          CuButton(
            kind: CuButtonKind.plain,
            size: CuButtonSize.compact,
            label: '拒绝',
            enabled: !busy,
            onTap: busy
                ? null
                : () => unawaited(_mp.rejectJoinRequest(request.requestId)),
          ),
          CuButton(
            kind: CuButtonKind.solid,
            size: CuButtonSize.compact,
            label: busy ? '处理中…' : '同意',
            enabled: !busy,
            onTap: busy
                ? null
                : () => unawaited(_mp.approveJoinRequest(request.requestId)),
          ),
        ],
      ),
    );
  }

  Widget _buildInviteRow(MultiplayerState state, MdtbbsInvite invite) {
    final busy = state.busyInviteId == invite.inviteId;
    final name = invite.session?.activityName?.trim();
    final roomLabel = name == null || name.isEmpty ? '房间' : '「$name」';
    return CuListTile(
      leading: Icon(
        Icons.mark_email_unread_outlined,
        size: AppIconSize.item,
      ),
      title: Text('用户 ${invite.senderUserId} 邀请你加入$roomLabel'),
      subtitle: const Text('邀请 5 分钟内有效，加入后会占用房间名额'),
      trailing: CuButton(
        kind: CuButtonKind.plain,
        size: CuButtonSize.compact,
        icon: Icons.login_rounded,
        label: busy ? '正在加入…' : '加入',
        enabled: !busy,
        onTap: busy ? null : () => unawaited(_joinInvite(invite)),
      ),
    );
  }

  // ── ④ 低频说明与规则折叠卡 ─────────────────────────────────

  Widget _buildMoreCard() {
    return _buildSectionCard(
      slot: 3,
      enterKey: 'rules',
      title: '联机说明与规则',
      subtitle: '房间码、可见范围与端口占用的说明',
      dividerAfter: const {0},
      children: [
        _buildExpandHeader(
          icon: Icons.help_outline_rounded,
          label: _moreExpanded ? '收起说明与规则' : '展开说明与规则',
          expanded: _moreExpanded,
          onTap: () => setState(() => _moreExpanded = !_moreExpanded),
        ),
        CuExpand(
          expanded: _moreExpanded,
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.related),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.group,
              children: [
                _buildRuleItem(
                  Icons.key_rounded,
                  '房间码只发给信任的人，不要发到公开场合；房间码只是入口，'
                      '能不能进看房间的加入方式。',
                ),
                _buildRuleItem(
                  Icons.visibility_outlined,
                  '可见范围只决定谁能发现房间，加入方式只决定谁有资格；'
                      '大厅点击、邀请链接同样只是入口。',
                ),
                _buildRuleItem(
                  Icons.dns_outlined,
                  '房间数据由社区中继转发，服务器忙的时候要等一会儿才能连上；'
                      '进游戏后在「局域网游戏」里找房间，找不到再直连页面提示的地址。',
                ),
                _buildRuleItem(
                  Icons.tune_rounded,
                  '房间开启后，房间名 / 人数 / 可见范围 / 加入方式都不能改；'
                      '要改先关闭房间再重新开房，房间码会跟着换。',
                ),
                _buildRuleItem(
                  Icons.cable_rounded,
                  'LanLink 走社区模组的房间码（MDT-XXXXXX），与官方联机不能同时开：'
                      '两者都占本机 6567 端口。',
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRuleItem(IconData icon, String text) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.related,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.inline),
          child: Icon(icon, size: AppIconSize.inline, color: colors.itemHint),
        ),
        Expanded(
          child: Text(
            text,
            style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
          ),
        ),
      ],
    );
  }

  // ── 通用构建件 ────────────────────────────────────────────

  /// 设置行封装：按真实可用宽度与屏幕档位自适应窄布局
  ///
  /// 下拉 / 分段这类可拉伸控件在单行布局下必须给定占宽，否则 Row 会把无界宽度传给控件
  Widget _buildSettingRow({
    required String title,
    String description = '',
    required Widget control,
    double? controlWidth,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = _isCompactWidth(
          context,
          constraints.maxWidth,
          threshold: 500,
        );
        return VersionSettingRow(
          title: title,
          description: description,
          control: control,
          controlWidth: controlWidth,
          narrow: compact,
        );
      },
    );
  }

  /// 折叠区标题行：整行可点，箭头跟随展开态旋转
  Widget _buildExpandHeader({
    required IconData icon,
    required String label,
    required bool expanded,
    required VoidCallback onTap,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return CuPressable(
      borderRadius: AppRadius.itemShape,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.tight,
        vertical: AppSpacing.related,
      ),
      onTap: onTap,
      child: Row(
        spacing: AppSpacing.related,
        children: [
          Icon(icon, size: AppIconSize.inline + 2, color: colors.itemSecondary),
          Expanded(
            child: Text(
              label,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.itemPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          AnimatedRotation(
            turns: expanded ? 0.5 : 0,
            duration: duration,
            child: Icon(
              Icons.expand_more_rounded,
              size: AppIconSize.item,
              color: colors.itemHint,
            ),
          ),
        ],
      ),
    );
  }

  /// 主行动 + 次要按钮：窄布局主行动撑满整行、次要折到下方；
  /// 宽布局整组右对齐（与云存档页的状态卡动作簇同一口径）
  Widget _buildActionArea({
    required bool compact,
    required Widget primary,
    List<Widget> secondary = const [],
  }) {
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.related,
        children: [
          primary,
          if (secondary.isNotEmpty)
            Wrap(
              spacing: AppSpacing.related,
              runSpacing: AppSpacing.related,
              children: secondary,
            ),
        ],
      );
    }
    if (secondary.isEmpty) {
      return Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: primary,
        ),
      );
    }
    return Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.related,
      runSpacing: AppSpacing.related,
      children: [primary, ...secondary],
    );
  }
}

/// 邀请好友：从好友列表里点，或者手填用户 ID 兜底
Future<void> _showInviteFriendDialog(
  BuildContext context, {
  required String? roomCode,
  required Future<void> Function(int userId) onInvite,
  VoidCallback? onCopyCode,
}) async {
  final state = _InviteFriendState(onInvite: onInvite);
  unawaited(MdtbbsFriendsService.instance.load());
  try {
    await CuDialog.showPanel<void>(
      context,
      title: '邀请好友加入',
      icon: Icons.person_add_alt_1_outlined,
      maxWidth: 440,
      builder: (dialogContext) =>
          _InviteFriendBody(dialogContext: dialogContext, state: state),
      footerBuilder: (dialogContext) => _InviteFriendFooter(
        dialogContext: dialogContext,
        state: state,
        onCopyCode: onCopyCode,
      ),
    );
  } finally {
    state.dispose();
  }
}

class _InviteFriendState extends ChangeNotifier {
  _InviteFriendState({required this.onInvite});

  final Future<void> Function(int userId) onInvite;
  String input = '';
  bool busy = false;
  int? busyUserId;
  String? error;
  bool _disposed = false;

  void updateInput(String value) {
    input = value;
    if (error != null) {
      error = null;
      notifyListeners();
    }
  }

  Future<void> send(BuildContext dialogContext, int userId) async {
    if (busy) return;
    busy = true;
    busyUserId = userId;
    error = null;
    notifyListeners();
    try {
      await onInvite(userId);
      if (!_disposed && dialogContext.mounted) {
        Navigator.of(dialogContext).pop();
      }
    } on Object catch (err) {
      if (!_disposed) {
        error = '$err';
        notifyListeners();
      }
    } finally {
      if (!_disposed) {
        busy = false;
        busyUserId = null;
        notifyListeners();
      }
    }
  }

  Future<void> sendTyped(BuildContext dialogContext) async {
    final userId = int.tryParse(input.trim());
    if (userId == null || userId <= 0) {
      error = '填对方的用户 ID（数字）';
      notifyListeners();
      return;
    }
    await send(dialogContext, userId);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class _InviteFriendBody extends StatefulWidget {
  const _InviteFriendBody({required this.dialogContext, required this.state});

  final BuildContext dialogContext;
  final _InviteFriendState state;

  @override
  State<_InviteFriendBody> createState() => _InviteFriendBodyState();
}

class _InviteFriendBodyState extends State<_InviteFriendBody> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.state.input,
  );

  MdtbbsFriendsService get _friends => MdtbbsFriendsService.instance;
  MdtbbsMultiplayerService get _mp => MdtbbsMultiplayerService.instance;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => widget.state.updateInput(_controller.text));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    return AnimatedBuilder(
      animation: Listenable.merge([widget.state, _friends.state, _mp.state]),
      builder: (context, _) {
        final friends = _friends.state.value;
        final mpState = _mp.state.value;
        return Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              Text(
                friends.friends.isEmpty
                    ? '还没有好友；可以先把房间码发给他，或在下面填用户 ID'
                    : '点好友右边的「邀请」，邀请 5 分钟内有效',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.itemHint,
                ),
              ),
              for (final entry in friends.sortedFriends)
                _buildFriendTile(entry, mpState),
              CuTextField(
                controller: _controller,
                label: '好友用户 ID（数字）',
                error: widget.state.error,
                enabled: !widget.state.busy,
                onSubmitted: (_) =>
                    unawaited(widget.state.sendTyped(widget.dialogContext)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFriendTile(MdtbbsFriendEntry entry, MultiplayerState mpState) {
    final theme = Theme.of(context);
    final userId = entry.user.userId;
    final inRoom = mpState.peers.any((peer) => peer.userId == '$userId');
    final invited = mpState.sentInvites.any(
      (invite) => invite.targetUserId == '$userId',
    );
    final busy = widget.state.busyUserId == userId;
    final label = inRoom
        ? '已在房间'
        : invited
        ? '已邀请'
        : busy
        ? '正在邀请…'
        : '邀请';
    return Row(
      spacing: AppSpacing.related,
      children: [
        UserAvatar(url: entry.user.avatarUrl, size: 24),
        CuStatusDot(
          tone: entry.isOnline ? CuStatusTone.online : CuStatusTone.offline,
          size: 8,
        ),
        Expanded(
          child: Text(
            entry.user.username.isEmpty ? '用户 $userId' : entry.user.username,
            style: theme.textTheme.bodyMedium,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        CuButton(
          label: label,
          icon: Icons.send,
          kind: CuButtonKind.plain,
          size: CuButtonSize.compact,
          enabled: !(widget.state.busy || invited || inRoom),
          onTap: () =>
              unawaited(widget.state.send(widget.dialogContext, userId)),
        ),
      ],
    );
  }
}

class _InviteFriendFooter extends StatelessWidget {
  const _InviteFriendFooter({
    required this.dialogContext,
    required this.state,
    this.onCopyCode,
  });

  final BuildContext dialogContext;
  final _InviteFriendState state;
  final VoidCallback? onCopyCode;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.related,
            runSpacing: AppSpacing.related,
            children: [
              CuButton(
                label: '复制房间码',
                icon: Icons.copy,
                kind: CuButtonKind.plain,
                enabled: onCopyCode != null,
                onTap: () {
                  onCopyCode!();
                  Navigator.of(dialogContext).pop();
                },
              ),
              CuButton(
                label: '取消',
                icon: Icons.close_rounded,
                kind: CuButtonKind.plain,
                enabled: !state.busy,
                onTap: () => Navigator.of(dialogContext).pop(),
              ),
              CuButton(
                label: state.busy ? '正在发送…' : '发送邀请',
                icon: Icons.person_add_alt,
                kind: CuButtonKind.solid,
                enabled: !state.busy,
                onTap: () => unawaited(state.sendTyped(dialogContext)),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// LanLink 加入：填 `MDT-XXXXXX`，解析房间后起本机桥
Future<LanLinkRoom?> _showLanLinkJoinDialog(BuildContext context) async {
  final state = _LanLinkJoinState();
  try {
    return await CuDialog.showPanel<LanLinkRoom>(
      context,
      title: 'LanLink 加入',
      icon: Icons.cable_rounded,
      message: '填房主给的 MDT-XXXXXX 房间码；加入后进游戏，在「局域网游戏」里找这个房间',
      maxWidth: 420,
      builder: (dialogContext) =>
          _LanLinkJoinBody(dialogContext: dialogContext, state: state),
      footerBuilder: (dialogContext) =>
          _LanLinkJoinFooter(dialogContext: dialogContext, state: state),
    );
  } finally {
    state.dispose();
  }
}

class _LanLinkJoinState extends ChangeNotifier {
  String input = '';
  bool busy = false;
  String? error;
  bool _disposed = false;

  void updateInput(String value) {
    input = value;
    if (error != null) {
      error = null;
      notifyListeners();
    }
  }

  Future<void> join(BuildContext dialogContext) async {
    final code = LanLinkRoomCode.tryParse(input);
    if (code == null) {
      error = '房间码是 MDT- 加 6 位，例如 MDT-8FB633';
      notifyListeners();
      return;
    }
    busy = true;
    error = null;
    notifyListeners();
    try {
      final room = await LanLinkService.instance.resolve(code);
      if (room == null) {
        if (!_disposed) {
          error = '房间不存在或已关闭';
          notifyListeners();
        }
        return;
      }
      await LanLinkService.instance.join(room);
      if (!_disposed && dialogContext.mounted) {
        Navigator.of(dialogContext).pop(room);
      }
    } on LanLinkException catch (err) {
      if (_disposed) return;
      error = err.message.isEmpty
          ? '加入失败${err.code.isEmpty ? '' : '（${err.code}）'}'
          : err.message;
      notifyListeners();
    } on Object catch (err) {
      if (_disposed) return;
      error = '加入失败：$err';
      notifyListeners();
    } finally {
      if (!_disposed) {
        busy = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class _LanLinkJoinBody extends StatefulWidget {
  const _LanLinkJoinBody({required this.dialogContext, required this.state});

  final BuildContext dialogContext;
  final _LanLinkJoinState state;

  @override
  State<_LanLinkJoinBody> createState() => _LanLinkJoinBodyState();
}

class _LanLinkJoinBodyState extends State<_LanLinkJoinBody> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.state.input,
  );

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => widget.state.updateInput(_controller.text));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        return Material(
          type: MaterialType.transparency,
          child: CuTextField(
            controller: _controller,
            label: '房间码（MDT-XXXXXX）',
            error: widget.state.error,
            enabled: !widget.state.busy,
            autofocus: true,
            onSubmitted: (_) =>
                unawaited(widget.state.join(widget.dialogContext)),
          ),
        );
      },
    );
  }
}

class _LanLinkJoinFooter extends StatelessWidget {
  const _LanLinkJoinFooter({required this.dialogContext, required this.state});

  final BuildContext dialogContext;
  final _LanLinkJoinState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.related,
            runSpacing: AppSpacing.related,
            children: [
              CuButton(
                label: '取消',
                icon: Icons.close_rounded,
                kind: CuButtonKind.plain,
                enabled: !state.busy,
                onTap: () => Navigator.of(dialogContext).pop(),
              ),
              CuButton(
                label: state.busy ? '正在加入…' : '加入房间',
                icon: Icons.login,
                kind: CuButtonKind.solid,
                enabled: !state.busy,
                onTap: () => unawaited(state.join(dialogContext)),
              ),
            ],
          ),
        );
      },
    );
  }
}
