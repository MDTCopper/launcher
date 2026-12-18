part of 'online_page.dart';

extension _OnlineActions on _OnlinePageState {
  Future<void> _initialize() async {
    try {
      await _mp.restore();
    } on Object {
      // 本地会话恢复失败不阻塞联机页初始化
    }
    unawaited(_mp.refreshPeers());
    unawaited(_mp.refreshSessionStatus());
    if (_accounts.isLoggedIn && _accounts.account == null) {
      try {
        await _accounts.loadAccount();
      } on Object {
        // 读不到就按未知处理，页面照常
      }
    }
    try {
      await _mp.loadCapabilities();
    } on Object {
      // 能力拉取失败时页面仍可展示离线/重连提示
    }
    if (_accounts.isLoggedIn) unawaited(_friends.load());
    if (!mounted) return;
    if (_roomNameController.text.trim().isEmpty) {
      final name = _accounts.account?.username;
      _roomNameController.text = name == null || name.isEmpty
          ? AppL10n.current.onlineMyRoom
          : AppL10n.current.onlineNamedRoom(name);
    }
    final state = _mp.state.value;
    if (state.inSession && state.self?.role == 'owner') {
      unawaited(_mp.refreshJoinRequests());
    }
    _syncInvitePolling();
    _setState(() {});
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
      title: AppL10n.current.onlineNeedAccountTitle,
      content: AppL10n.current.onlineNeedAccountContent,
      tone: CuNoticeTone.warning,
    );
    return false;
  }

  Future<void> _copy(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    showToast(
      context: context,
      text: AppL10n.current.onlineCopiedLabel(label),
      icon: CuIcons.check,
      tone: CuNoticeTone.success,
    );
  }

  Future<void> _createRoom() async {
    final caps = _mp.state.value.capabilities;
    if (caps != null && (!caps.usable || !caps.relayEnabled)) {
      showFeedbackNotice(
        context: context,
        title: AppL10n.current.onlineServerClosedTitle,
        content: caps.usable ? AppL10n.current.onlineRelayDownText : AppL10n.current.onlineFeatureClosedText,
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
          ? AppL10n.current.onlineMyRoom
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
      _setState(() {
        _joinCodeError = raw.isEmpty
            ? AppL10n.current.onlineEmptyCodeErr
            : AppL10n.current.onlineInvalidCodeErr;
      });
      _joinCodeFocusNode.requestFocus();
      return;
    }
    if (_joinCodeError != null) {
      _setState(() => _joinCodeError = null);
    }
    _joinCodeController.text = code;
    await _stopLanLinkIfJoined();
    await _mp.joinByCode(code);
  }

  /// 两种联机都占本机 6567 与组播 20151，同时开必冲突
  Future<void> _stopLanLinkIfJoined() async {
    if (!LanLinkService.instance.isJoined) return;
    await LanLinkService.instance.leave();
    if (mounted) _setState(() {});
  }

  Future<void> _showLanLinkJoin() async {
    if (_mp.state.value.inSession) {
      showFeedbackNotice(
        context: context,
        title: AppL10n.current.onlineLeaveOfficialFirstTitle,
        content: AppL10n.current.onlineLeaveOfficialFirstContent,
        tone: CuNoticeTone.warning,
      );
      return;
    }
    final room = await _showLanLinkJoinDialog(context);
    if (!mounted || room == null) return;
    _setState(() {});
    showFeedbackNotice(
      context: context,
      icon: CuIcons.cable,
      title: AppL10n.current.onlineLanLinkJoinedNoticeTitle,
      content: AppL10n.current.onlineLanLinkJoinedNoticeContent(room.code, room.displayName),
      tone: CuNoticeTone.success,
      duration: const Duration(seconds: 8),
    );
  }

  Future<void> _leaveLanLink() async {
    await LanLinkService.instance.leave();
    if (!mounted) return;
    _setState(() {});
    showToast(
      context: context,
      text: AppL10n.current.onlineLanLinkLeftToast,
      icon: CuIcons.linkOff,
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
        title: AppL10n.current.onlineSelectVersionFirst,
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
      title: AppL10n.current.onlineLeaveRoomTitle,
      message: AppL10n.current.onlineLeaveRoomMsg,
      actions: [
        CuDialogAction(label: AppL10n.current.commonCancel),
        CuDialogAction(label: AppL10n.current.onlineLeaveRoom, style: CuDialogActionStyle.danger),
      ],
    );
    if (confirmed) await _mp.leave();
  }

  Future<void> _confirmCloseRoom() async {
    final confirmed = await CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: AppL10n.current.onlineCloseRoomTitle,
      message: AppL10n.current.onlineCloseRoomMsg,
      actions: [
        CuDialogAction(label: AppL10n.current.commonCancel),
        CuDialogAction(label: AppL10n.current.onlineCloseRoom, style: CuDialogActionStyle.danger),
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
        title: AppL10n.current.onlineOnlyHostRebuildTitle,
        content: AppL10n.current.onlineOnlyHostRebuildContent,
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
            title: AppL10n.current.onlineCloseFailedTitle,
            content: AppL10n.current.onlineTryAgainShortly,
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
        title: AppL10n.current.onlineStartRoomFirstTitle,
        content: AppL10n.current.onlineStartRoomFirstContent,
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
          : () => _copy(state.joinCode!, AppL10n.current.onlineRoomCodeLabel),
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
    return AppL10n.current.onlineShareTemplate(name == null || name.isEmpty ? AppL10n.current.onlineRoomGeneric : name, state.joinCode ?? '—');
  }

  /// 状态主控卡的图标
  IconData _stageIcon(_OnlineStage stage) => switch (stage) {
    _OnlineStage.signedOut => CuIcons.accountCircle,
    _OnlineStage.idle => CuIcons.doorOpen,
    _OnlineStage.creating => CuIcons.clock,
    _OnlineStage.joining => CuIcons.login,
    _OnlineStage.hosting => CuIcons.lanLink,
    _OnlineStage.guesting => CuIcons.community,
  };

  /// 状态主控卡的标题：房间中直接用房间名
  String _stageTitle(MultiplayerState state, _OnlineStage stage) {
    final roomName = state.session?.activityName?.trim();
    return switch (stage) {
      _OnlineStage.signedOut => AppL10n.current.onlineStageSignedOutTitle,
      _OnlineStage.idle => AppL10n.current.onlineStageIdleTitle,
      _OnlineStage.creating =>
        state.resuming || state.waitingForSession ? AppL10n.current.onlineRestoringRoom : AppL10n.current.onlineCreatingRoom,
      _OnlineStage.joining => AppL10n.current.onlineJoiningRoom,
      _OnlineStage.hosting || _OnlineStage.guesting =>
        roomName == null || roomName.isEmpty ? AppL10n.current.onlineRoomGeneric : roomName,
    };
  }

  String _stageDescription(MultiplayerState state, _OnlineStage stage) =>
      switch (stage) {
        _OnlineStage.signedOut => AppL10n.current.onlineStageSignedOutSub,
        _OnlineStage.idle => AppL10n.current.onlineStageIdleSub,
        _OnlineStage.creating => AppL10n.current.onlineStageCreatingSub,
        _OnlineStage.joining => AppL10n.current.onlineStageJoiningSub,
        _OnlineStage.hosting => AppL10n.current.onlineStageHostingSub,
        _OnlineStage.guesting => AppL10n.current.onlineStageGuestingSub,
      };

  String _roomPhaseLabel(MultiplayerState state) {
    final retry = _retrySuffix(state);
    return switch (state.phase) {
      MultiplayerPhase.restoring => AppL10n.current.onlineRestoringRoom,
      MultiplayerPhase.creating => AppL10n.current.onlineCreatingRoom,
      MultiplayerPhase.joining => AppL10n.current.onlineJoiningRoom,
      MultiplayerPhase.reconnecting =>
        AppL10n.current.onlinePhaseReconnecting(state.reconnectAttempt, retry),
      MultiplayerPhase.preparing => AppL10n.current.onlinePhasePreparing,
      MultiplayerPhase.ready => AppL10n.current.onlinePhaseReady,
      MultiplayerPhase.failed => AppL10n.current.onlinePhaseFailed(retry),
      MultiplayerPhase.leaving => AppL10n.current.onlineLeavingRoom,
      MultiplayerPhase.idle => AppL10n.current.onlinePhaseIdle,
    };
  }

  /// 房间里的进游戏提示
  String _gameHint(MultiplayerState state) {
    final isOwner = state.self?.role == 'owner';
    if (!state.proxyRunning) {
      return state.proxyError != null ? AppL10n.current.onlineProxyErrorHint : AppL10n.current.onlineProxyPreparingHint;
    }
    if (isOwner) return AppL10n.current.onlineProxyHostHint;
    return AppL10n.current.onlineProxyGuestHint(state.localAddress ?? '127.0.0.1:6567');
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
    return seconds <= 0 ? AppL10n.current.onlineRetryNowSuffix : AppL10n.current.onlineRetryInSuffix(seconds);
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
    'private' => AppL10n.current.onlineVisPrivate,
    'friends' => AppL10n.current.onlineVisFriends,
    'public' => AppL10n.current.onlineVisPublic,
    'unlisted' => AppL10n.current.onlineVisPrivate,
    _ => value,
  };

  String _joinPolicyLabel(String value) => switch (value) {
    'invite_only' => AppL10n.current.onlinePolicyInviteOnly,
    'friends' => AppL10n.current.onlinePresetFriends,
    'public' => AppL10n.current.onlinePolicyPublic,
    'open' => AppL10n.current.onlinePolicyOpen,
    'request' => AppL10n.current.onlineApprovalBadge,
    _ => value,
  };

  String _peerStatusLabel(String status) => switch (status) {
    'active' => AppL10n.current.friendsOnline,
    'joining' => AppL10n.current.onlinePeerJoining,
    'disconnected' => AppL10n.current.onlinePeerDisconnected,
    'expired' => AppL10n.current.onlineStatusExpired,
    _ => status,
  };

  /// 房间人数：在线成员数优先，未知时显示「—」
  String _roomPlayerLabel(MultiplayerState state) {
    final session = state.session;
    if (session == null) return '—';
    final online = state.onlinePeerCount > 0 ? state.onlinePeerCount : '—';
    return AppL10n.current.onlineOnlineRatio('$online', '${session.maxPlayers}');
  }

  /// 列表卡当前可用的子列表：成员 → 加入申请（房主） → 邀请
  List<_OnlineListTab> _listTabs(MultiplayerState state) => [
    if (state.inSession) _OnlineListTab.members,
    if (state.inSession && state.self?.role == 'owner') _OnlineListTab.requests,
    _OnlineListTab.invites,
  ];

  String _listTabLabel(_OnlineListTab tab, MultiplayerState state) =>
      switch (tab) {
        _OnlineListTab.members => AppL10n.current.onlineTabMembers(state.peers.length),
        _OnlineListTab.requests => AppL10n.current.onlineTabRequests(state.joinRequests.length),
        _OnlineListTab.invites => AppL10n.current.onlineTabInvites(state.invites.length),
      };

  String _presetDescription() =>
      AppL10n.current.onlineCurrentPolicy(_visibilityLabel(_visibility), _joinPolicyLabel(_joinPolicy));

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
        _setState(() => _peerProfiles[userId] = profile);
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
            title: AppL10n.current.onlineSignInOrCheckNet,
            tone: CuNoticeTone.warning,
          );
        }
        return;
      }
      await MdtbbsFriendsApi.sendRequest(accessToken: token, targetUserId: id);
      if (!mounted) return;
      _setState(() => _friendRequestSent.add(userId));
      showToast(
        context: context,
        text: AppL10n.current.onlineFriendRequestSent,
        icon: CuIcons.check,
        tone: CuNoticeTone.success,
      );
    } on Object catch (error) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: AppL10n.current.onlineAddFriendFailed,
        content: removeNewlines('$error'),
        tone: CuNoticeTone.danger,
      );
    }
  }

}
