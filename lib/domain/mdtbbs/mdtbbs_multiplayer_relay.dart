part of 'mdtbbs_multiplayer_service.dart';

extension MdtbbsMultiplayerRelayActions on MdtbbsMultiplayerService {
  // ── 心跳 ────────────────────────────────────────────────────

  void _armHeartbeat() {
    _heartbeatTimer?.cancel();
    final sessionId = _heartbeatSessionId;
    final peerId = _heartbeatPeerId;
    if (sessionId == null || peerId == null) return;
    final generation = ++_heartbeatGeneration;
    // 先立刻打一次：服务端把「没心跳过的 Peer」当中继上不可达，
    // 房主第一次往房客发 UDP 会拿到 PEER_UNAVAILABLE（10-22 实测）
    unawaited(_beat(sessionId, peerId, generation));
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_heartbeatInFlightGeneration == generation) return;
      unawaited(_beat(sessionId, peerId, generation));
    });
    _armSessionWatch();
    // 订阅这个会话的实时事件：房主关房时服务端会推过来
    MdtbbsRealtimeService.instance.subscribeSessions([sessionId]);
  }

  bool _isCurrentHeartbeat(String sessionId, String peerId, int generation) =>
      generation == _heartbeatGeneration &&
      _heartbeatSessionId == sessionId &&
      _heartbeatPeerId == peerId;

  Future<void> _beat(String sessionId, String peerId, int generation) async {
    if (!_isCurrentHeartbeat(sessionId, peerId, generation) ||
        _heartbeatInFlightGeneration == generation) {
      return;
    }
    _heartbeatInFlightGeneration = generation;
    try {
      final token = await _token();
      if (token == null ||
          !_isCurrentHeartbeat(sessionId, peerId, generation)) {
        return;
      }
      final beat = await MdtbbsMultiplayerApi.peerHeartbeat(
        accessToken: token,
        sessionId: sessionId,
        peerId: peerId,
      );
      if (!_isCurrentHeartbeat(sessionId, peerId, generation)) return;
      _heartbeatFailures = 0;
      _noteReachable();
      _set(
        _current.copyWith(
          lastHeartbeatAt: DateTime.now(),
          heartbeatFailures: 0,
        ),
      );
      addLogAndPrint(
        .debug,
        '心跳成功（服务端节奏 ${beat.heartbeatIntervalSeconds}s / 判定 ${beat.expiresInSeconds}s）',
        tag: 'Multiplayer',
      );
    } on Object catch (error) {
      if (!_isCurrentHeartbeat(sessionId, peerId, generation)) return;
      // 服务端已经明确说「会话没了」，就别再等三轮、更别等宽限期
      if (error is MdtbbsException &&
          (error.code == 'SESSION_CLOSED' ||
              error.code == 'SESSION_NOT_FOUND' ||
              error.code == 'SESSION_EXPIRED')) {
        addLogAndPrint(
          .warning,
          '心跳报会话已关闭：${describeMdtbbsError(error)}',
          tag: 'Multiplayer',
        );
        await _endBecauseSessionClosed();
        return;
      }
      // 不是服务端说房间没了，就是「联系不上」：DNS 失败、超时、5xx 都算
      await _noteUnreachable(error);
      _heartbeatFailures++;
      _set(_current.copyWith(heartbeatFailures: _heartbeatFailures));
      addLogAndPrint(
        .warning,
        '心跳失败（第 $_heartbeatFailures 次）：$error',
        tag: 'Multiplayer',
      );
      if (_heartbeatFailures >= 3 && !_heartbeatRecoveryInFlight) {
        unawaited(_recoverHeartbeatSession(sessionId, peerId, generation));
      }
    } finally {
      if (_heartbeatInFlightGeneration == generation) {
        _heartbeatInFlightGeneration = null;
      }
    }
  }

  Future<void> _recoverHeartbeatSession(
    String sessionId,
    String peerId,
    int generation,
  ) async {
    if (_heartbeatRecoveryInFlight ||
        !_isCurrentHeartbeat(sessionId, peerId, generation)) {
      return;
    }
    _heartbeatRecoveryInFlight = true;
    final epoch = _accountEpoch;
    try {
      final stored = _accounts.multiplayerSession;
      final token = await _token();
      if (!_isAccountEpochCurrent(epoch) ||
          !_isCurrentHeartbeat(sessionId, peerId, generation) ||
          stored == null ||
          stored.sessionId != sessionId ||
          token == null) {
        return;
      }

      final resumeToken = stored.resumeToken;
      if (resumeToken != null && resumeToken.isNotEmpty) {
        try {
          final joined = await MdtbbsMultiplayerApi.join(
            accessToken: token,
            sessionId: sessionId,
            resumeToken: resumeToken,
          );
          if (!_isAccountEpochCurrent(epoch) ||
              !_isCurrentHeartbeat(sessionId, peerId, generation)) {
            return;
          }
          if (joined.resumed) {
            final session = await MdtbbsMultiplayerApi.session(
              accessToken: token,
              sessionId: sessionId,
            );
            if (!_isAccountEpochCurrent(epoch) ||
                !_isCurrentHeartbeat(sessionId, peerId, generation)) {
              return;
            }
            _rememberSession(
              sessionId: session.id,
              peerId: joined.peer.peerId,
              resumeToken: joined.resumeToken,
              joinCode: stored.joinCode,
              activityName: session.activityName ?? stored.activityName,
            );
            _heartbeatFailures = 0;
            _set(
              _current.copyWith(
                session: session,
                self: joined.peer,
                heartbeatFailures: 0,
              ),
            );
            _armHeartbeat();
            unawaited(refreshPeers());
            unawaited(_autoPrepareProxy());
            addLogAndPrint(.info, '心跳异常后已恢复原联机 peer', tag: 'Multiplayer');
            return;
          }
        } on MdtbbsException catch (error) {
          if (!_isAccountEpochCurrent(epoch) ||
              !_isCurrentHeartbeat(sessionId, peerId, generation)) {
            return;
          }
          if (!_isTerminalResumeError(error.code)) {
            addLogAndPrint(
              .warning,
              '心跳恢复请求失败，保留会话等待下一轮：${describeMdtbbsError(error)}',
              tag: 'Multiplayer',
            );
            return;
          }
          if (error.code == 'PEER_RESUME_INVALID') {
            _saveSessionWithoutResumeToken(stored);
          }
        } on Object catch (error) {
          addLogAndPrint(
            .warning,
            '心跳恢复请求失败，保留会话等待下一轮：$error',
            tag: 'Multiplayer',
          );
          return;
        }
      }

      final adoption = await _adoptStillActiveStoredPeer(
        stored,
        token,
        expectedAccountEpoch: epoch,
        beginSessionTask: false,
      );
      if (!_isAccountEpochCurrent(epoch) ||
          !_isCurrentHeartbeat(sessionId, peerId, generation)) {
        return;
      }
      if (adoption == _StoredPeerAdoption.adopted) return;
      if (adoption == _StoredPeerAdoption.unknown) {
        addLogAndPrint(
          .warning,
          '心跳恢复后仍无法确认服务端状态，保留本地会话等待下一轮',
          tag: 'Multiplayer',
        );
        return;
      }

      addLogAndPrint(.error, '心跳连续失败且服务端确认原 peer 已失效', tag: 'Multiplayer');
      await _clearStoredSessionAfterServerRejection(
        expectedAccountEpoch: epoch,
      );
    } finally {
      _heartbeatRecoveryInFlight = false;
    }
  }

  void forgetSession() {
    final closingSessionId = _heartbeatSessionId ?? _current.session?.id;
    if (closingSessionId != null) {
      MdtbbsRealtimeService.instance.unsubscribeSessions([closingSessionId]);
    }
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _sessionWatch?.cancel();
    _sessionWatch = null;
    _hostLeftWarned = false;
    _heartbeatGeneration++;
    _heartbeatInFlightGeneration = null;
    _heartbeatRecoveryInFlight = false;
    _heartbeatPeerId = null;
    _heartbeatSessionId = null;
    _heartbeatFailures = 0;
  }

  void _armSessionWatch() {
    _sessionWatch?.cancel();
    if (_current.session == null) return;
    _sessionWatch = Timer.periodic(const Duration(seconds: 15), (_) {
      unawaited(_checkSessionAlive());
    });
    unawaited(_checkSessionAlive());
  }

  Future<void> _checkSessionAlive() async {
    final session = _current.session;
    if (session == null) {
      _sessionWatch?.cancel();
      _sessionWatch = null;
      return;
    }
    final token = await _token();
    if (token == null || _current.session?.id != session.id) return;
    try {
      final latest = await MdtbbsMultiplayerApi.session(
        accessToken: token,
        sessionId: session.id,
      );
      if (_current.session?.id != session.id) return;
      if (latest.status == 'closed') {
        await _endBecauseSessionClosed();
        return;
      }
      _noteReachable();
      if (latest.status == 'closing' && !_hostLeftWarned) {
        _hostLeftWarned = true;
        _notify('房主已离开，房间即将关闭', isError: true);
        addLogAndPrint(.info, '会话进入 closing：房主已退出', tag: 'Multiplayer');
      }
    } on MdtbbsException catch (error) {
      if (error.code == 'SESSION_NOT_FOUND' ||
          error.code == 'SESSION_CLOSED' ||
          error.code == 'SESSION_EXPIRED') {
        await _endBecauseSessionClosed();
        return;
      }
      // 其它错误（DNS、超时、5xx）都是「联系不上」，记断网时长
      await _noteUnreachable(error);
    } on Object catch (error) {
      // 网络抖动不当成房间没了，但要记断网时长：断太久就本地退房
      await _noteUnreachable(error);
    }
  }

  /// 服务端确认房间已经关了：本地直接收拾干净，并告诉用户原因
  Future<void> _endBecauseSessionClosed() async {
    if (_current.session == null) return;
    addLogAndPrint(.warning, '房间已关闭，退出本地会话', tag: 'Multiplayer');
    final epoch = _accountEpoch;
    // 走退房同一套收尾：代理、重连定时器、proxyRunning 一并停
    await _finishLeaveLocally(epoch);
    if (!_isAccountEpochCurrent(epoch)) return;
    _notify('房主已离开，房间已关闭', isError: true, title: '已退出房间');
  }

  /// 有一个请求成功到过服务器：清掉断网计时
  void _noteReachable() {
    if (_offlineSince == null) return;
    _offlineSince = null;
    addLogAndPrint(.info, '与服务器恢复连通', tag: 'Multiplayer');
  }

  /// 一次「根本没连上服务器」的失败：累计断网时长，超时就本地退房
  Future<void> _noteUnreachable(Object error) async {
    final since = _offlineSince ??= DateTime.now();
    final seconds = DateTime.now().difference(since).inSeconds;
    addLog(.debug, '连不上服务器已 $seconds 秒：$error', tag: 'Multiplayer');
    if (seconds < MdtbbsMultiplayerService._offlineGiveUp.inSeconds) return;
    await _endBecauseOffline();
  }

  /// 断网太久：服务端那边我们的 peer 早过期了，本地没有理由继续「在房间里」
  Future<void> _endBecauseOffline() async {
    if (_current.session == null) return;
    _offlineSince = null;
    addLogAndPrint(
      .warning,
      '断网超过 ${MdtbbsMultiplayerService._offlineGiveUp.inSeconds} 秒，本地退出房间',
      tag: 'Multiplayer',
    );
    final epoch = _accountEpoch;
    // 走退房同一套收尾：代理、重连定时器、proxyRunning 一并停
    await _finishLeaveLocally(epoch);
    if (!_isAccountEpochCurrent(epoch)) return;
    _notify('与服务器断开超过 60 秒，已退出房间', isError: true, title: '网络中断');
  }

  // ── 联机通道 ────────────────────────────────────────────────

  /// 建房 / 加房 / 恢复后自动准备，玩家不再自己点「启动通道」
  Future<void> _autoPrepareProxy() async {
    if (_current.session == null ||
        _tunnel != null ||
        _current.startingProxy) {
      return;
    }
    final caps = _current.capabilities;
    if (caps != null && !caps.relayEnabled) return;
    await _startProxy(auto: true);
  }

  /// 自动重连都失败后，界面上的「重试」
  Future<void> retryProxy() async {
    final blocked = _authBlockedUntil;
    if (blocked != null && blocked.isAfter(DateTime.now())) {
      final seconds = blocked.difference(DateTime.now()).inSeconds;
      _notify('联机服务器刚拒绝过，等约 $seconds 秒再试', isError: true);
      return;
    }
    _cancelAuthBlock();
    _cancelReconnect(reset: true);
    _set(
      _current.copyWith(
        reconnecting: false,
        reconnectAttempt: 0,
        clearProxyError: true,
        clearProxyRetryAt: true,
      ),
    );
    await _startProxy(auto: false);
  }

  Future<void> _startProxy({required bool auto}) async {
    final session = _current.session;
    if (session == null) {
      if (!auto) _notify('当前不在任何房间中', isError: true);
      return;
    }
    if (_tunnel != null || _current.startingProxy) return;

    final epoch = _accountEpoch;
    String? cachedToken = await _token();
    if (cachedToken == null || !_isAccountEpochCurrent(epoch)) {
      if (!auto && _isAccountEpochCurrent(epoch)) {
        _notifyTokenUnavailable();
      }
      return;
    }

    _set(
      _current.copyWith(
        startingProxy: true,
        clearProxyError: true,
        clearProxyRetryAt: true,
      ),
    );

    MdtbbsRelayTunnel? tunnel;
    MdtbbsRelayAuthOk? auth;
    try {
      final created = MdtbbsRelayTunnel(
        allocateRelay: () async {
          if (!_isAccountEpochCurrent(epoch)) {
            throw const MdtbbsRelayException('账号已切换，中止旧会话的中继续签');
          }
          final accessToken = cachedToken ?? await _token();
          cachedToken = null;
          if (accessToken == null || !_isAccountEpochCurrent(epoch)) {
            throw const MdtbbsRelayException('登录状态已失效，无法续签中继凭证');
          }
          return MdtbbsMultiplayerApi.allocateRelay(
            accessToken: accessToken,
            sessionId: session.id,
          );
        },
      );
      tunnel = created;
      auth = await created.start().timeout(const Duration(seconds: 30));

      final openedTunnel = tunnel;
      final openedAuth = auth;
      if (!_isAccountEpochCurrent(epoch) ||
          _current.session?.id != session.id) {
        _set(_current.copyWith(startingProxy: false));
        await openedTunnel.dispose();
        return;
      }
      _heartbeatPeerId = openedAuth.peerId;
      _heartbeatSessionId = session.id;
      _accounts.saveMultiplayerSession(
        StoredMultiplayerSession(
          sessionId: session.id,
          peerId: openedAuth.peerId,
          resumeToken: _accounts.multiplayerSession?.resumeToken,
          joinCode: _current.joinCode,
          activityName: session.activityName,
        ),
      );

      String? address;
      MdtbbsRelayProxyPorts? unownedPorts;
      try {
        if (openedAuth.peerRole == 'owner') {
          final bridge = MdtbbsRelayHostBridge(tunnel: openedTunnel);
          await bridge.start().timeout(const Duration(seconds: 10));
          if (!_isAccountEpochCurrent(epoch) ||
              _current.session?.id != session.id) {
            await bridge.dispose();
            await openedTunnel.dispose();
            return;
          }
          _host = bridge;
          address = '127.0.0.1:6567';
        } else {
          final ports = await bindRelayProxyPorts();
          if (ports == null) {
            throw const MdtbbsRelayException('本机端口 6567 起不来（游戏或别的程序占着？）');
          }
          unownedPorts = ports;
          final peersToken = await _token();
          if (peersToken == null || !_isAccountEpochCurrent(epoch)) {
            throw const MdtbbsRelayException('登录状态已失效，无法读取房间成员');
          }
          final peers = await MdtbbsMultiplayerApi.peers(
            accessToken: peersToken,
            sessionId: session.id,
          ).timeout(const Duration(seconds: 15));
          if (!_isAccountEpochCurrent(epoch) ||
              _current.session?.id != session.id) {
            throw const MdtbbsRelayException('会话或账号已经切换');
          }
          final owner = peers.where((p) => p.role == 'owner').toList();
          if (owner.isEmpty) {
            throw const MdtbbsRelayException('会话里没有房主对端');
          }
          final proxy = MdtbbsRelayGuestProxy(
            tunnel: openedTunnel,
            ownerPeerId: owner.first.peerId,
            ports: ports,
          );
          await proxy.start();
          _guest = proxy;
          unownedPorts = null;
          address = '127.0.0.1:${ports.port}';
        }
      } on Object {
        await _closeProxyPorts(unownedPorts);
        await openedTunnel.dispose();
        rethrow;
      }

      if (!_isAccountEpochCurrent(epoch) ||
          _current.session?.id != session.id) {
        _set(_current.copyWith(startingProxy: false));
        await _closeGuestAndHost();
        await openedTunnel.dispose();
        return;
      }
      _tunnel = openedTunnel;
      _signalSubscription = openedTunnel.signals.listen((signal) {
        if (signal is MdtbbsRelayClosed) {
          addLogAndPrint(
            .warning,
            '联机服务器连接断开：${signal.reason}',
            tag: 'Multiplayer',
          );
          // 旧 tunnel 的 closed 事件如果在 teardown 期间晚到，不能去停掉新 tunnel
          if (identical(_tunnel, openedTunnel)) {
            unawaited(_onRelayLost(openedTunnel));
          }
        }
      });
      _cancelReconnect();
      _reconnectAttempt = 0;
      _cancelAuthBlock();
      _set(
        _current.copyWith(
          proxyRunning: true,
          localAddress: address,
          startingProxy: false,
          reconnecting: false,
          reconnectAttempt: 0,
          clearProxyError: true,
          clearProxyRetryAt: true,
        ),
      );
      if (!auto) _notify('已连上联机服务器');
      unawaited(refreshPeers());
    } on Object catch (error) {
      await tunnel?.dispose();
      if (!_isAccountEpochCurrent(epoch) ||
          _current.session?.id != session.id) {
        _set(_current.copyWith(startingProxy: false));
        return;
      }
      await _onProxyStartFailed(error, auto: auto);
    }
  }

  Future<void> _onRelayLost(MdtbbsRelayTunnel tunnel) async {
    if (!identical(_tunnel, tunnel)) return;
    await stopProxy();
    if (_current.session == null || _current.leaving) return;
    _scheduleReconnect();
  }

  Future<void> _onProxyStartFailed(Object error, {required bool auto}) async {
    addLogAndPrint(.warning, '联机准备失败：$error', tag: 'Multiplayer');

    // 认证失败 / 额度满：服务端会把这次分配挂 120 秒，立刻再申请只会 429
    // ⇒ 等它过期再自动试一次，别把客户端自己锁死
    if (_isRelayAuthRejected(error) || _isRelayLimitReached(error)) {
      _blockUntilAllocationExpires(
        authRejected: _isRelayAuthRejected(error),
      );
      return;
    }

    final message = _describeProxyError(error);
    final retryExhausted =
        !auto || _reconnectAttempt >= MdtbbsMultiplayerService._reconnectDelays.length;
    if (retryExhausted) {
      _set(
        _current.copyWith(
          startingProxy: false,
          reconnecting: false,
          proxyError: message,
          clearProxyRetryAt: true,
        ),
      );
      _notify(
        auto ? '$message（已自动重试 ${MdtbbsMultiplayerService._reconnectDelays.length} 次）' : message,
        isError: true,
      );
      return;
    }
    _scheduleReconnect();
  }

  bool _isRelayAuthRejected(Object error) =>
      error is MdtbbsRelayException && error.authRejected;

  bool _isRelayLimitReached(Object error) =>
      '$error'.contains('RELAY_LIMIT_REACHED');

  void _blockUntilAllocationExpires({required bool authRejected}) {
    const wait = Duration(seconds: 125);
    _cancelReconnect(reset: true);
    _authBlockedTimer?.cancel();
    _authBlockedUntil = DateTime.now().add(wait);
    final owner = _current.self?.role == 'owner';
    final hint = owner
        ? '；也可以关闭房间后重新创建（换新房间码）'
        : '；也可以退出房间重新加入';
    final message = authRejected
        ? '联机服务器没通过这次连接（服务端问题）$hint'
        : '联机服务器上还有这个房间的旧连接$hint';
    _set(
      _current.copyWith(
        startingProxy: false,
        reconnecting: false,
        proxyError: message,
        proxyRetryAt: _authBlockedUntil,
      ),
    );
    addLogAndPrint(.warning, '等这次中继分配过期后再试：$message', tag: 'Multiplayer');
    _authBlockedTimer = Timer(wait, () {
      _authBlockedTimer = null;
      _authBlockedUntil = null;
      if (_current.session == null) return;
      _set(_current.copyWith(clearProxyRetryAt: true));
      unawaited(_startProxy(auto: true));
    });
  }

  void _cancelAuthBlock() {
    _authBlockedTimer?.cancel();
    _authBlockedTimer = null;
    _authBlockedUntil = null;
  }

  void _scheduleReconnect() {
    final session = _current.session;
    if (session == null || _current.leaving) return;
    _reconnectAttempt++;
    final delay = MdtbbsMultiplayerService._reconnectDelays[_reconnectAttempt - 1];
    _reconnectTimer?.cancel();
    _set(
      _current.copyWith(
        startingProxy: false,
        reconnecting: true,
        reconnectAttempt: _reconnectAttempt,
        proxyRetryAt: DateTime.now().add(delay),
      ),
    );
    addLogAndPrint(
      .info,
      '${delay.inSeconds} 秒后重连联机服务器（第 $_reconnectAttempt 次）',
      tag: 'Multiplayer',
    );
    _reconnectTimer = Timer(delay, () {
      if (_current.session?.id != session.id) return;
      unawaited(_startProxy(auto: true));
    });
  }

  void _cancelReconnect({bool reset = false}) {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    if (reset) _reconnectAttempt = 0;
  }

  Future<void> _closeGuestAndHost() async {
    final guest = _guest;
    final host = _host;
    _guest = null;
    _host = null;
    await guest?.dispose();
    await host?.dispose();
  }

  Future<void> _closeProxyPorts(MdtbbsRelayProxyPorts? ports) async {
    if (ports == null) return;
    try {
      await ports.tcpServer.close();
    } on Object {
      // 已关闭
    }
    ports.udpSocket.close();
  }

  Future<void> stopProxy() async {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    final guest = _guest;
    final host = _host;
    final tunnel = _tunnel;
    final subscription = _signalSubscription;
    _guest = null;
    _host = null;
    _tunnel = null;
    _signalSubscription = null;

    if (_current.proxyRunning) {
      _set(
        _current.copyWith(
          proxyRunning: false,
          clearLocalAddress: true,
          stoppingProxy: false,
        ),
      );
    }

    // 先摘掉 service 层 closed 回调，再拆 guest/host，避免旧 tunnel teardown
    // 期间的晚到事件重新进入 stopProxy 并碰到后续的新 tunnel。
    await subscription?.cancel();
    await guest?.dispose();
    await host?.dispose();
    await tunnel?.dispose();
  }

  String _describeProxyError(Object error) {
    final text = '$error';
    if (text.contains('AUTH_INVALID')) {
      return '登录状态已失效，请到账户页重新登录后再联机';
    }
    if (text.contains('RELAY_LIMIT_REACHED') || text.contains('额度已满')) {
      return '联机服务器还有一份你的旧连接，等 1 分钟再试';
    }
    if (text.contains('端口 6567')) {
      return '本机联机端口被占用，关掉游戏后再试';
    }
    if (text.contains('没有房主')) {
      return '房间信息还没同步好，稍后重试';
    }
    return '联机准备失败，请稍后再试';
  }

  // ── 落盘 ────────────────────────────────────────────────────

  void _rememberSession({
    required String sessionId,
    required String peerId,
    required String resumeToken,
    String? joinCode,
    String? activityName,
  }) {
    _heartbeatPeerId = peerId;
    _heartbeatSessionId = sessionId;
    _accounts.saveMultiplayerSession(
      StoredMultiplayerSession(
        sessionId: sessionId,
        peerId: peerId,
        resumeToken: resumeToken,
        joinCode: joinCode,
        activityName: activityName,
      ),
    );
  }
}
