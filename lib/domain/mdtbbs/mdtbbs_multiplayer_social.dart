part of 'mdtbbs_multiplayer_service.dart';

extension MdtbbsMultiplayerSocialActions on MdtbbsMultiplayerService {
  // ── 邀请 ────────────────────────────────────────────────────

  void startInvitePolling({Duration interval = const Duration(seconds: 20)}) {
    stopInvitePolling();
    _inviteTimer = Timer.periodic(interval, (_) {
      unawaited(refreshInvites());
    });
  }

  void stopInvitePolling() {
    _inviteTimer?.cancel();
    _inviteTimer = null;
  }

  Future<void> refreshInvites({bool announce = false}) async {
    final epoch = _accountEpoch;
    final token = await _token();
    if (token == null || !_isAccountEpochCurrent(epoch)) return;
    _set(_current.copyWith(loadingInvites: true));
    try {
      final invites = await MdtbbsMultiplayerApi.invites(accessToken: token);
      if (!_isAccountEpochCurrent(epoch)) return;
      _set(_current.copyWith(invites: invites, loadingInvites: false));
      if (announce) {
        _notify(invites.isEmpty ? '没有待处理的邀请' : '待处理邀请 ${invites.length} 条');
      }
    } on Object catch (error) {
      if (!_isAccountEpochCurrent(epoch)) return;
      _set(_current.copyWith(loadingInvites: false));
      if (announce) {
        _notify('读取邀请失败：${describeMdtbbsError(error)}', isError: true);
      } else {
        addLogAndPrint(
          .debug,
          '读取邀请失败（轮询）：${describeMdtbbsError(error)}',
          tag: 'Multiplayer',
        );
      }
    }
  }

  /// 房主刷新待处理加入申请；非房主会收到 SESSION_PERMISSION_DENIED
  Future<void> refreshJoinRequests({bool announce = false}) async {
    final session = _current.session;
    if (session == null) return;
    final epoch = _accountEpoch;
    final token = await _token();
    if (token == null || !_isAccountEpochCurrent(epoch)) return;
    _set(_current.copyWith(loadingJoinRequests: true));
    try {
      final page = await MdtbbsMultiplayerApi.joinRequests(
        accessToken: token,
        sessionId: session.id,
      );
      if (!_isAccountEpochCurrent(epoch)) return;
      _set(
        _current.copyWith(
          joinRequests: page.requests,
          loadingJoinRequests: false,
        ),
      );
      if (announce) {
        _notify(
          page.requests.isEmpty
              ? '没有待处理的加入申请'
              : '待处理加入申请 ${page.requests.length} 条',
        );
      }
    } on Object catch (error) {
      if (!_isAccountEpochCurrent(epoch)) return;
      _set(_current.copyWith(loadingJoinRequests: false));
      final message = describeMdtbbsError(error);
      if (announce) {
        _notify('读取加入申请失败：$message', isError: true);
      } else {
        addLogAndPrint(.debug, '读取加入申请失败：$message', tag: 'Multiplayer');
      }
    }
  }

  Future<bool> approveJoinRequest(String requestId) async {
    if (requestId.isEmpty || _current.busyJoinRequestId != null) return false;
    final epoch = _accountEpoch;
    final token = await _token();
    if (token == null || !_isAccountEpochCurrent(epoch)) return false;
    _set(_current.copyWith(busyJoinRequestId: requestId));
    try {
      await MdtbbsMultiplayerApi.approveJoinRequest(
        accessToken: token,
        requestId: requestId,
      );
      if (!_isAccountEpochCurrent(epoch)) return false;
      _set(
        _current.copyWith(
          joinRequests: _withoutJoinRequest(requestId),
          clearBusyJoinRequest: true,
        ),
      );
      _notify('已批准加入申请');
      return true;
    } on Object catch (error) {
      if (!_isAccountEpochCurrent(epoch)) return false;
      _set(_current.copyWith(clearBusyJoinRequest: true));
      _notify('批准失败：${describeMdtbbsError(error)}', isError: true);
      return false;
    }
  }

  Future<bool> rejectJoinRequest(String requestId) async {
    if (requestId.isEmpty || _current.busyJoinRequestId != null) return false;
    final epoch = _accountEpoch;
    final token = await _token();
    if (token == null || !_isAccountEpochCurrent(epoch)) return false;
    _set(_current.copyWith(busyJoinRequestId: requestId));
    try {
      await MdtbbsMultiplayerApi.rejectJoinRequest(
        accessToken: token,
        requestId: requestId,
      );
      if (!_isAccountEpochCurrent(epoch)) return false;
      _set(
        _current.copyWith(
          joinRequests: _withoutJoinRequest(requestId),
          clearBusyJoinRequest: true,
        ),
      );
      _notify('已拒绝加入申请');
      return true;
    } on Object catch (error) {
      if (!_isAccountEpochCurrent(epoch)) return false;
      _set(_current.copyWith(clearBusyJoinRequest: true));
      _notify('拒绝失败：${describeMdtbbsError(error)}', isError: true);
      return false;
    }
  }

  List<MdtbbsJoinRequest> _withoutJoinRequest(String requestId) => [
    for (final request in _current.joinRequests)
      if (request.requestId != requestId) request,
  ];

  /// 每个好友的邀请冷却：30 秒内不重复发
  ///
  String _inviteKey(int targetUserId) =>
      '${_accounts.subject ?? ''}|$targetUserId';

  /// 清掉冷却：用例之间共享同一个单例，上一次发过的冷却会漏到下一次
  @visibleForTesting
  void clearInviteCooldownsForTesting() => _inviteSentAt.clear();

  /// 距离下次可邀请还有几秒（0 表示现在就能发）
  int inviteCooldownLeft(int targetUserId) {
    final at = _inviteSentAt[_inviteKey(targetUserId)];
    if (at == null) return 0;
    final left = MdtbbsMultiplayerService._inviteCooldown - DateTime.now().difference(at);
    return left.inSeconds <= 0 ? 0 : left.inSeconds;
  }

  Future<void> inviteFriend(int targetUserId) async {
    final session = _current.session;
    if (session == null) {
      _notify('先创建或加入一个房间，再邀请好友', isError: true);
      return;
    }
    if (targetUserId <= 0) {
      _notify('用户 ID 不对', isError: true);
      return;
    }
    // 已经有一条待处理的邀请就别重复发
    final pending = _current.sentInvites.any(
      (invite) => invite.targetUserId == '$targetUserId',
    );
    if (pending) {
      _notify('已经邀请过了，等对方回应', isError: true);
      return;
    }
    final left = inviteCooldownLeft(targetUserId);
    if (left > 0) {
      _notify('刚邀请过，$left 秒后再试', isError: true);
      return;
    }
    if (_current.inviting) return;
    final epoch = _accountEpoch;
    final token = await _token();
    if (token == null || !_isAccountEpochCurrent(epoch)) return;
    _set(_current.copyWith(inviting: true));
    try {
      final invite = await MdtbbsMultiplayerApi.createInvite(
        accessToken: token,
        sessionId: session.id,
        targetUserId: targetUserId,
      );
      if (!_isAccountEpochCurrent(epoch) ||
          _current.session?.id != session.id) {
        return;
      }
      _inviteSentAt[_inviteKey(targetUserId)] = DateTime.now();
      _set(
        _current.copyWith(
          sentInvites: [
            invite,
            for (final sent in _current.sentInvites)
              if (sent.inviteId != invite.inviteId) sent,
          ],
          inviting: false,
        ),
      );
      _notify('已邀请用户 $targetUserId（邀请 5 分钟内有效）');
    } on Object catch (error) {
      if (!_isAccountEpochCurrent(epoch)) return;
      _set(_current.copyWith(inviting: false));
      _notify('邀请失败：${describeMdtbbsError(error)}', isError: true);
    }
  }

  Future<bool> revokeInvite(String inviteId) =>
      _respondInvite(inviteId, revoke: true);

  Future<bool> declineInvite(String inviteId) =>
      _respondInvite(inviteId, revoke: false);

  Future<bool> _respondInvite(
    String inviteId, {
    required bool revoke,
  }) async {
    if (inviteId.isEmpty) {
      _notify('这条邀请没有 ID，无法处理', isError: true);
      return false;
    }
    if (_current.busyInviteId != null) return false;
    final epoch = _accountEpoch;
    final token = await _token();
    if (token == null || !_isAccountEpochCurrent(epoch)) return false;
    _set(_current.copyWith(busyInviteId: inviteId));
    try {
      await MdtbbsMultiplayerApi.respondInvite(
        accessToken: token,
        inviteId: inviteId,
        revoke: revoke,
      );
      if (!_isAccountEpochCurrent(epoch)) return false;
      _set(
        _current.copyWith(
          clearBusyInvite: true,
          invites: revoke ? _current.invites : _withoutInvite(inviteId),
          sentInvites: revoke
              ? _withoutSentInvite(inviteId)
              : _current.sentInvites,
        ),
      );
      _notify(revoke ? '已撤销邀请' : '已拒绝邀请');
      return true;
    } on Object catch (error) {
      if (!_isAccountEpochCurrent(epoch)) return false;
      _set(_current.copyWith(clearBusyInvite: true));
      _notify(
        '${revoke ? '撤销' : '拒绝'}邀请失败：${describeMdtbbsError(error)}',
        isError: true,
      );
      return false;
    }
  }

  Future<bool> acceptInvite(String inviteId) async {
    // 邀请可能来自实时通知，本会话还没拉过邀请列表：先补一次再找
    var invite = _inviteOf(inviteId);
    if (invite == null) {
      await refreshInvites();
      invite = _inviteOf(inviteId);
    }
    if (invite == null) {
      _notify('这条邀请已经不在了', isError: true);
      return false;
    }
    if (_current.session != null) {
      _notify('已经在房间里了，先离开再接受邀请', isError: true);
      return false;
    }
    if (_current.busyInviteId != null) return false;
    final epoch = _accountEpoch;
    final token = await _token();
    if (token == null || !_isAccountEpochCurrent(epoch)) return false;
    _set(_current.copyWith(busyInviteId: inviteId));
    try {
      final intent = await MdtbbsMultiplayerApi.acceptInvite(
        accessToken: token,
        inviteId: inviteId,
      );
      if (!_isAccountEpochCurrent(epoch)) return false;
      // 服务端没给加入意图时退回「带着邀请直接加入」：
      // 邀请已经接受了，会话认这条凭证，比卡在空 intent id 上强
      final joined = intent.intentId.isEmpty
          ? await MdtbbsMultiplayerApi.join(
              accessToken: token,
              sessionId: invite.sessionId,
              inviteId: inviteId,
            )
          : await MdtbbsMultiplayerApi.consumeJoinIntent(
              accessToken: token,
              intentId: intent.intentId,
            );
      if (!_isAccountEpochCurrent(epoch)) return false;
      final session = await MdtbbsMultiplayerApi.session(
        accessToken: token,
        sessionId: invite.sessionId,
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
          clearJoinCode: true,
          clearBusyInvite: true,
          invites: _withoutInvite(inviteId),
        ),
      );
      _beginSessionTask();
      _notify('已接受邀请，进入房间（${session.id}）');
      _armHeartbeat();
      unawaited(refreshPeers());
      unawaited(_autoPrepareProxy());
      return true;
    } on Object catch (error) {
      if (!_isAccountEpochCurrent(epoch)) return false;
      _set(_current.copyWith(clearBusyInvite: true));
      _notify('接受邀请失败：${describeMdtbbsError(error)}', isError: true);
      return false;
    }
  }

  MdtbbsInvite? _inviteOf(String inviteId) {
    for (final invite in _current.invites) {
      if (invite.inviteId == inviteId) return invite;
    }
    return null;
  }

  List<MdtbbsInvite> _withoutInvite(String inviteId) => [
    for (final invite in _current.invites)
      if (invite.inviteId != inviteId) invite,
  ];

  List<MdtbbsInvite> _withoutSentInvite(String inviteId) => [
    for (final invite in _current.sentInvites)
      if (invite.inviteId != inviteId) invite,
  ];

}
