part of 'online_page.dart';

extension _OnlineActions on _OnlinePageState {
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
      icon: CuIcons.check,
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
      _setState(() {
        _joinCodeError = raw.isEmpty
            ? '还没有房间码，先向房主要 6 位房间码'
            : '房间码格式不对，请输入 6~12 位十六进制';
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
        title: '先退出官方联机房间',
        content: 'LanLink 与官方联机都占本机 6567 端口，同时开会冲突',
        tone: CuNoticeTone.warning,
      );
      return;
    }
    final room = await _showLanLinkJoinDialog(context);
    if (!mounted || room == null) return;
    _setState(() {});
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
    _setState(() {});
    showToast(
      context: context,
      text: '已离开 LanLink 房间',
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
    _OnlineStage.signedOut => CuIcons.accountCircle,
    _OnlineStage.idle => Icons.meeting_room_outlined,
    _OnlineStage.creating => Icons.hourglass_top_rounded,
    _OnlineStage.joining => CuIcons.login,
    _OnlineStage.hosting => CuIcons.lanLink,
    _OnlineStage.guesting => CuIcons.community,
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
            title: '先登录，或检查网络',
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
        text: '已发送好友请求',
        icon: CuIcons.check,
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

}
