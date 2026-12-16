part of 'mdtbbs_multiplayer_service.dart';

extension MdtbbsMultiplayerSessionActions on MdtbbsMultiplayerService {
  // ── 会话动作 ────────────────────────────────────────────────

  Future<void> create({
    required String activityName,
    required String visibility,
    required String joinPolicy,
    bool requireApproval = false,
    required int maxPlayers,
  }) async {
    if (_current.creating) return;
    if (maxPlayers < 2 || maxPlayers > 64) {
      _notify('人数上限需在 2–64 之间', isError: true);
      return;
    }
    final epoch = _accountEpoch;
    final token = await _token();
    if (token == null || !_isAccountEpochCurrent(epoch)) {
      if (_isAccountEpochCurrent(epoch)) _notifyTokenUnavailable();
      return;
    }
    _set(_current.copyWith(creating: true));
    try {
      final created = await MdtbbsMultiplayerApi.createSession(
        accessToken: token,
        gameId: 'mindustry',
        activityName: activityName,
        visibility: visibility,
        joinPolicy: joinPolicy,
        requireApproval: requireApproval,
        maxPlayers: maxPlayers,
      );
      if (!_isAccountEpochCurrent(epoch)) return;
      _rememberSession(
        sessionId: created.session.id,
        peerId: created.peer.peerId,
        resumeToken: created.resumeToken,
        joinCode: created.joinCode,
        activityName: activityName,
      );
      _set(
        _current.copyWith(
          session: created.session,
          self: created.peer,
          joinCode: created.joinCode,
          resuming: false,
          creating: false,
        ),
      );
      _beginSessionTask();
      final joinCode = created.joinCode;
      if (joinCode != null) {
        try {
          await Clipboard.setData(ClipboardData(text: joinCode));
        } on Object {
          // 剪贴板不可用不影响建房
        }
      }
      if (!_isAccountEpochCurrent(epoch)) return;
      _notify(
        joinCode == null
            ? '房间已创建（${created.session.id}）；这个可见范围不给房间码，只能靠邀请'
            : '房间已创建，房间码 $joinCode（已复制到剪贴板）',
      );
      _armHeartbeat();
      unawaited(refreshPeers());
      unawaited(_autoPrepareProxy());
    } on Object catch (error) {
      if (!_isAccountEpochCurrent(epoch)) return;
      _set(_current.copyWith(creating: false));
      // 每账号只允许一个活跃会话：已经有一个就直接接管，别让用户看到一条失败提示
      if (error is MdtbbsException &&
          error.code == 'SESSION_ALREADY_ACTIVE') {
        addLogAndPrint(.info, '已有活跃会话，切过去', tag: 'Multiplayer');
        final adopted = await _adoptExistingSession(token, epoch);
        if (adopted) {
          _notify('你已有一个房间，已经切过去了', title: '联机');
          return;
        }
      }
      _notify('创建房间失败：${describeMdtbbsError(error)}', isError: true);
    }
  }

  /// `SESSION_ALREADY_ACTIVE` 时把服务端已有的会话接过来
  Future<bool> _adoptExistingSession(String token, int epoch) async {
    try {
      final session = await MdtbbsMultiplayerApi.currentSession(
        accessToken: token,
      );
      if (!_isAccountEpochCurrent(epoch) || session == null) return false;
      final peers = await MdtbbsMultiplayerApi.peers(
        accessToken: token,
        sessionId: session.id,
      );
      if (!_isAccountEpochCurrent(epoch)) return false;
      _set(
        _current.copyWith(
          session: session,
          self: null,
          clearSelf: true,
          peers: peers,
          resuming: false,
          creating: false,
          clearJoinCode: true,
        ),
      );
      _beginSessionTask();
      _armHeartbeat();
      unawaited(refreshPeers());
      unawaited(_autoPrepareProxy());
      return true;
    } on Object catch (error) {
      addLog(.warning, '接管已有会话失败：$error', tag: 'Multiplayer');
      return false;
    }
  }

  /// 申请加入需要审批的房间（房主那边同意后才进得去）
  Future<bool> requestJoin(String sessionId) async {
    if (sessionId.isEmpty) return false;
    final token = await _token();
    if (token == null) {
      _notifyTokenUnavailable();
      return false;
    }
    try {
      await MdtbbsMultiplayerApi.createJoinRequest(
        accessToken: token,
        sessionId: sessionId,
      );
      _notify('已发送加入申请，等房主同意', title: '联机');
      return true;
    } on Object catch (error) {
      _notify('申请加入失败：${describeMdtbbsError(error)}', isError: true);
      return false;
    }
  }

  /// 拉一次会话列表（失败不打扰，保持上一次的结果）
  Future<void> refreshLobby() async {
    if (_lobbyLoading) return;
    _lobbyLoading = true;
    try {
      final token = await _token();
      if (token == null) return;
      final sessions = await MdtbbsMultiplayerApi.sessions(
        accessToken: token,
        gameId: 'mindustry',
      );
      lobby.value = sessions;
      addLogAndPrint(
        .debug,
        '大厅：${sessions.length} 个会话',
        tag: 'Multiplayer',
      );
    } on Object catch (error) {
      addLog(.debug, '读取大厅失败：${error.runtimeType} / $error', tag: 'Multiplayer');
    } finally {
      _lobbyLoading = false;
    }
  }

  /// 某个好友正在开的房间（没有就 null）
  MdtbbsSession? lobbySessionOf(String userId) {
    for (final session in lobby.value) {
      if (session.ownerUserId == userId) return session;
    }
    return null;
  }

  /// 直接加入一个已知会话（好友房间 / 大厅点进来）
  Future<bool> joinSession(String sessionId) async {
    if (_current.session != null) {
      _notify('已经在房间里了，先离开', isError: true);
      return false;
    }
    if (_current.joining) return false;
    final epoch = _accountEpoch;
    final token = await _token();
    if (token == null || !_isAccountEpochCurrent(epoch)) return false;
    _set(_current.copyWith(joining: true));
    try {
      final joined = await MdtbbsMultiplayerApi.join(
        accessToken: token,
        sessionId: sessionId,
      );
      if (!_isAccountEpochCurrent(epoch)) return false;
      final session = await MdtbbsMultiplayerApi.session(
        accessToken: token,
        sessionId: sessionId,
      );
      if (!_isAccountEpochCurrent(epoch)) return false;
      _rememberSession(
        sessionId: session.id,
        peerId: joined.peer.peerId,
        resumeToken: joined.resumeToken,
        activityName: session.activityName,
      );
      _set(
        _current.copyWith(
          session: session,
          self: joined.peer,
          resuming: false,
          joining: false,
        ),
      );
      _beginSessionTask();
      _notify('已加入房间（${session.id}）');
      _armHeartbeat();
      unawaited(refreshPeers());
      unawaited(_autoPrepareProxy());
      return true;
    } on Object catch (error) {
      if (!_isAccountEpochCurrent(epoch)) return false;
      _set(_current.copyWith(joining: false));
      _notify('加入房间失败：${describeMdtbbsError(error)}', isError: true);
      return false;
    }
  }

  Future<void> joinByCode(String code) async {
    if (_current.joining) return;
    final trimmed = code.trim();
    if (trimmed.isEmpty) {
      _notify('请输入房间码', isError: true);
      return;
    }
    final epoch = _accountEpoch;
    final token = await _token();
    if (token == null || !_isAccountEpochCurrent(epoch)) {
      if (_isAccountEpochCurrent(epoch)) _notifyTokenUnavailable();
      return;
    }
    _set(_current.copyWith(joining: true));
    try {
      final session = await MdtbbsMultiplayerApi.resolveCode(
        accessToken: token,
        code: trimmed,
      );
      if (!_isAccountEpochCurrent(epoch)) return;
      final joined = await MdtbbsMultiplayerApi.join(
        accessToken: token,
        sessionId: session.id,
        joinCode: trimmed,
      );
      if (!_isAccountEpochCurrent(epoch)) return;
      _rememberSession(
        sessionId: session.id,
        peerId: joined.peer.peerId,
        resumeToken: joined.resumeToken,
        joinCode: trimmed,
      );
      _set(
        _current.copyWith(
          session: session,
          self: joined.peer,
          joinCode: trimmed,
          resuming: false,
          joining: false,
        ),
      );
      _beginSessionTask();
      _notify('已加入房间（${session.id}）');
      _armHeartbeat();
      unawaited(refreshPeers());
      unawaited(_autoPrepareProxy());
    } on Object catch (error) {
      if (!_isAccountEpochCurrent(epoch)) return;
      _set(_current.copyWith(joining: false));
      _notify('加入房间失败：${describeMdtbbsError(error)}', isError: true);
    }
  }

  Future<void> leave() async {
    final session = _current.session;
    if (session == null) {
      _notify('当前不在任何房间中', isError: true);
      return;
    }
    final epoch = _accountEpoch;
    final token = await _token();
    if (token == null || !_isAccountEpochCurrent(epoch)) {
      if (_isAccountEpochCurrent(epoch)) {
        _notify('登录状态已失效，请到账户页重新登录', isError: true);
      }
      return;
    }
    _set(_current.copyWith(leaving: true));
    try {
      final outcome = await MdtbbsMultiplayerApi.leave(
        accessToken: token,
        sessionId: session.id,
      );
      await _finishLeaveLocally(epoch);
      if (!_isAccountEpochCurrent(epoch)) return;
      _notify(
        outcome.isOwnerLeaving
            ? '已离开房间；你是房主，房间将在 ${outcome.graceSeconds} 秒后关闭'
            : '已离开房间',
      );
    } on Object catch (error) {
      if (!_isAccountEpochCurrent(epoch)) return;
      // 房主先走了 / 会话已过期：服务端已经没这个房间了，本地照常收尾
      if (_isSessionAlreadyGone(error)) {
        await _finishLeaveLocally(epoch);
        if (!_isAccountEpochCurrent(epoch)) return;
        _notify('房间已经关闭，已退出');
        return;
      }
      _set(_current.copyWith(leaving: false));
      _notify('离开房间失败：${describeMdtbbsError(error)}', isError: true);
    }
  }

  bool _isSessionAlreadyGone(Object error) {
    if (error is! MdtbbsException) return false;
    return const {
      'SESSION_CLOSED',
      'SESSION_NOT_FOUND',
      'SESSION_EXPIRED',
    }.contains(error.code);
  }

  /// 离开 / 房间已不存在后的本地收尾；调用方负责提示
  Future<void> _finishLeaveLocally(int epoch) async {
    forgetSession();
    _finishSessionTask();
    _cancelReconnect(reset: true);
    _cancelAuthBlock();
    await stopProxy();
    if (!_isAccountEpochCurrent(epoch)) return;
    _accounts.clearMultiplayerSession();
    _set(
      _current.copyWith(
        clearSession: true,
        clearJoinCode: true,
        clearSelf: true,
        peers: const [],
        leaving: false,
        startingProxy: false,
        stoppingProxy: false,
        reconnecting: false,
        reconnectAttempt: 0,
        clearProxyError: true,
        clearProxyRetryAt: true,
        clearSentInvites: true,
        clearJoinRequests: true,
      ),
    );
  }

  Future<void> refreshPeers({bool announce = false}) async {
    final session = _current.session;
    if (session == null) return;
    final epoch = _accountEpoch;
    final token = await _token();
    if (token == null || !_isAccountEpochCurrent(epoch)) {
      if (announce && _isAccountEpochCurrent(epoch)) {
        _notify('登录状态已失效，请到账户页重新登录', isError: true);
      }
      return;
    }
    _set(_current.copyWith(refreshingPeers: true));
    try {
      final peers = await MdtbbsMultiplayerApi.peers(
        accessToken: token,
        sessionId: session.id,
      );
      if (!_isAccountEpochCurrent(epoch) ||
          _current.session?.id != session.id) {
        return;
      }
      _set(_current.copyWith(peers: peers, refreshingPeers: false));
      if (_current.self?.role == 'owner') {
        _host?.closePeersNotIn(peers.map((peer) => peer.peerId).toSet());
      }
      if (announce) {
        _notify(peers.isEmpty ? '成员：暂无' : '成员：${peers.length} 人');
      }
    } on Object catch (error) {
      if (!_isAccountEpochCurrent(epoch) ||
          _current.session?.id != session.id) {
        return;
      }
      _set(_current.copyWith(refreshingPeers: false));
      if (announce) _notify('刷新成员失败：${describeMdtbbsError(error)}', isError: true);
    }
  }

  /// 房客侧：房主关闭房间后服务端会先标 `closing`（60 秒宽限），
  /// 不能等心跳 90 秒兜底，否则房客会一直挂在房间里
  Future<void> refreshSessionStatus() async {
    final session = _current.session;
    if (session == null ||
        _current.leaving ||
        _checkingSessionStatus ||
        _current.self?.role == 'owner') {
      return;
    }
    _checkingSessionStatus = true;
    final epoch = _accountEpoch;
    try {
      final token = await _token();
      if (token == null || !_isAccountEpochCurrent(epoch)) return;
      final latest = await MdtbbsMultiplayerApi.session(
        accessToken: token,
        sessionId: session.id,
      );
      if (!_isAccountEpochCurrent(epoch) ||
          _current.session?.id != session.id) {
        return;
      }
      if (latest.status == 'closing' ||
          latest.status == 'closed' ||
          latest.status == 'expired') {
        _notify('房主已关闭房间');
        await leave();
        return;
      }
      if (latest.status != session.status ||
          latest.currentPlayers != session.currentPlayers) {
        _set(_current.copyWith(session: latest));
      }
    } on Object {
      // 状态查询失败不打扰用户；真正的关闭会由心跳 / leave 兜底
    } finally {
      _checkingSessionStatus = false;
    }
  }

}
