import 'dart:async';

import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_client.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_multiplayer_api.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_multiplayer_models.dart';
import 'package:copper_launcher/domain/account/account_manager.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_realtime_service.dart';
import 'package:copper_launcher/domain/account/account_store.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_error_text.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_multiplayer_state.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_relay_proxy.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_relay_tunnel.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_session_task.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:copper_launcher/domain/app_feedback.dart';

part 'mdtbbs_multiplayer_relay.dart';
part 'mdtbbs_multiplayer_session.dart';
part 'mdtbbs_multiplayer_social.dart';

enum _StoredPeerAdoption { adopted, absent, unknown }

/// 官方联机的**唯一状态源**：会话、能力、通道、心跳都由它持有。
class MdtbbsMultiplayerService {
  MdtbbsMultiplayerService._() {
    final snapshot = _accounts.snapshot.value;
    _accountLoggedIn = snapshot.loggedIn;
    _lastAccountSubject = snapshot.subject;
    _accounts.snapshot.addListener(_onAccountSnapshotChanged);
    // 退出账号前先把房间退掉：等 token 撤销之后再退，服务端那边就清不掉了
    AccountManager.registerBeforeLogout(_leaveBeforeLogout);
    // 服务端推「房间没了」时立刻收拾，不用等心跳失败
    MdtbbsRealtimeService.instance.onSessionEvent = _onRealtimeSessionEvent;
  }

  /// 登出前的收尾：还在房间里就先正常退房（失败也继续退出）
  Future<void> _leaveBeforeLogout() async {
    if (_current.session == null) return;
    final epoch = _accountEpoch;
    try {
      await leave();
    } on Object catch (error) {
      addLog(
        .warning,
        '登出前退房失败：$error',
        tag: 'Multiplayer',
      );
    }
    // 退房请求期间账号可能已经变了，别把后续重置重复跑一遍
    if (epoch != _accountEpoch) return;
  }

  /// 实时通道来的会话事件：只有「房间结束」这一类需要动作
  void _onRealtimeSessionEvent(MdtbbsRealtimeEvent event) {
    final session = _current.session;
    if (session == null) return;
    final data = event.data;
    final id = '${data['session_id'] ?? data['id'] ?? ''}';
    if (id.isNotEmpty && id != session.id) return;
    if (event.event.contains('closed') ||
        event.event.contains('ended') ||
        event.event.contains('expired')) {
      addLogAndPrint(.warning, '实时事件通知房间已关闭：${event.event}', tag: 'Multiplayer');
      unawaited(_endBecauseSessionClosed());
    }
  }

  static final MdtbbsMultiplayerService instance = MdtbbsMultiplayerService._();

  final ValueNotifier<MultiplayerState> state = ValueNotifier(
    const MultiplayerState(),
  );

  AccountManager get _accounts => AccountManager.instance;

  MdtbbsRelayTunnel? _tunnel;
  MdtbbsRelayGuestProxy? _guest;
  MdtbbsRelayHostBridge? _host;
  StreamSubscription<MdtbbsRelaySignal>? _signalSubscription;

  late final MultiplayerSessionTask _sessionTask = MultiplayerSessionTask(
    onCancel: leave,
  );

  Timer? _heartbeatTimer;
  String? _heartbeatPeerId;
  String? _heartbeatSessionId;
  int _heartbeatFailures = 0;
  int _heartbeatGeneration = 0;
  int? _heartbeatInFlightGeneration;
  bool _heartbeatRecoveryInFlight = false;

  /// 连续「连不上服务器」的起始时间（网络断了，不是服务端说房间没了）
  ///
  /// 分两种失败很关键：服务端明确回 `SESSION_CLOSED` 要立即退房；
  /// 而完全连不上（超时 / DNS / 断网）时服务端什么都没说，只能靠本地计时兜底——
  /// 否则断网期间房客会一直停在房间里，等网络恢复才被踢出去
  DateTime? _offlineSince;

  /// 断网多久之后就认定「这次联机没救了」，本地退房
  static const _offlineGiveUp = Duration(seconds: 60);
  bool _checkingSessionStatus = false;

  /// 断线重连：2s / 5s / 10s 三次，成功后清零
  static const _reconnectDelays = [
    Duration(seconds: 2),
    Duration(seconds: 5),
    Duration(seconds: 10),
  ];
  Timer? _reconnectTimer;
  int _reconnectAttempt = 0;

  /// 认证失败 / 额度满之后，等这次分配过期再自动重试
  DateTime? _authBlockedUntil;
  Timer? _authBlockedTimer;

  String? _lastAccountSubject;
  bool _accountLoggedIn = false;
  bool _accountResetInFlight = false;
  int _accountEpoch = 0;
  Timer? _accountResetTimer;

  Future<String?> _token() async =>
      tokenOverride != null ? tokenOverride!() : _accounts.ensureAccessToken();

  @visibleForTesting
  static Future<String?> Function()? tokenOverride;

  MultiplayerState get _current => state.value;

  /// token 拿不到时给一句准确的话：是没登录，还是网络不通
  void _notifyTokenUnavailable() {
    if (_accounts.isLoggedIn) {
      _notify(
        '连不上服务器（拿不到访问令牌），检查网络后重试',
        isError: true,
        title: '网络异常',
      );
    } else {
      _notify('请先登录社区账号', isError: true);
    }
  }
  bool _isAccountEpochCurrent(int epoch) => epoch == _accountEpoch;

  void _set(MultiplayerState next) {
    state.value = next;
    if (_sessionTask.status != TaskStatus.process) return;
    // 会话已经没了：卡片必须收尾（房主退出 / 断网 / 被移出都会走到这）
    if (next.session == null) {
      _sessionTask.finish();
      return;
    }
    _sessionTask.updateFrom(next);
  }

  void _beginSessionTask() {
    _sessionTask.reset();
    addTask(_sessionTask);
  }

  void _finishSessionTask() => _sessionTask.finish();

  void _notify(String text, {bool isError = false, String? title}) {
    addLogAndPrint(
      isError ? .warning : .info,
      text,
      tag: 'Multiplayer',
    );
    AppFeedback.notify(
      tone: isError ? FeedbackTone.danger : FeedbackTone.success,
      icon: isError ? FeedbackIcon.error : FeedbackIcon.success,
      title: title ?? (isError ? '联机操作失败' : '联机'),
      content: text,
      duration: const Duration(seconds: 8),
    );
    _set(_current.copyWith(lastMessage: text, lastMessageIsError: isError));
  }

  void clearMessage() => _set(_current.copyWith(clearMessage: true));

  void _onAccountSnapshotChanged() {
    final snapshot = _accounts.snapshot.value;
    if (!snapshot.loggedIn) {
      if (_accountLoggedIn) _accountEpoch++;
      _accountLoggedIn = false;
      _lastAccountSubject = null;
      if (_hasLiveMultiplayerState) _scheduleAccountReset();
      return;
    }

    _accountResetTimer?.cancel();
    _accountResetTimer = null;
    final subject = snapshot.subject;
    final identityChanged =
        _accountLoggedIn &&
        subject != null &&
        subject.isNotEmpty &&
        _lastAccountSubject != null &&
        _lastAccountSubject != subject;
    if (!_accountLoggedIn || identityChanged) _accountEpoch++;
    _accountLoggedIn = true;

    if (subject != null && subject.isNotEmpty) {
      _lastAccountSubject = subject;
    }
    if (identityChanged && _hasLiveMultiplayerState) {
      addLogAndPrint(
        .warning,
        '账号已切换，结束旧账号的联机会话并停止通道',
        tag: 'Multiplayer',
      );
      unawaited(_resetForAccountChange());
    }
  }

  /// 「未登录」可能只是 `AccountManager.restore()` 清内存后广播的一次中间态
  /// （2026-10-21：云存档在启动游戏前调它，把正在用的房间拆了）
  /// ⇒ 等一下再看一次，确认真的退了才拆
  void _scheduleAccountReset() {
    _accountResetTimer?.cancel();
    _accountResetTimer = Timer(const Duration(milliseconds: 600), () {
      _accountResetTimer = null;
      if (_accounts.snapshot.value.loggedIn) return;
      if (!_hasLiveMultiplayerState) return;
      addLogAndPrint(
        .warning,
        '账号已退出，结束联机会话并停止通道',
        tag: 'Multiplayer',
      );
      unawaited(_resetForAccountChange());
    });
  }

  bool get _hasLiveMultiplayerState =>
      _current.session != null ||
      _tunnel != null ||
      _heartbeatSessionId != null ||
      _current.invites.isNotEmpty ||
      _current.sentInvites.isNotEmpty;

  Future<void> _resetForAccountChange() async {
    if (_accountResetInFlight) return;
    _accountResetInFlight = true;
    try {
      stopInvitePolling();
      forgetSession();
      _finishSessionTask();
      _cancelReconnect(reset: true);
      _cancelAuthBlock();
      // 先同步清掉旧账号的可见状态，再异步释放旧网络资源。
      // 这样新账号即使在 teardown 期间登录并建好状态，也不会被旧 reset 的尾声覆盖。
      _set(const MultiplayerState());
      await stopProxy();
    } finally {
      _accountResetInFlight = false;
    }
  }

  // ── 能力 ────────────────────────────────────────────────────

  Future<void> loadCapabilities({bool force = false}) async {
    if (!force && _current.capabilitiesLoaded) return;
    final epoch = _accountEpoch;
    final token = await _token();
    if (token == null || !_isAccountEpochCurrent(epoch)) return;
    _set(_current.copyWith(loadingCapabilities: true));
    try {
      final caps = await MdtbbsMultiplayerApi.capabilities(accessToken: token);
      if (!_isAccountEpochCurrent(epoch)) return;
      addLog(
        .info,
        '联机能力：visibility=${caps.visibility} joinPolicies=${caps.joinPolicies}',
        tag: 'Multiplayer',
      );
      _set(
        _current.copyWith(
          capabilities: caps,
          capabilitiesLoaded: true,
          loadingCapabilities: false,
        ),
      );
    } on Object catch (error) {
      if (!_isAccountEpochCurrent(epoch)) return;
      _set(_current.copyWith(loadingCapabilities: false));
      _notify('读取联机功能状态失败：${describeMdtbbsError(error)}', isError: true);
    }
  }

  // ── 恢复 ────────────────────────────────────────────────────

  Future<void> restore() async {
    if (!_accounts.isConfigured) return;
    if (_current.session != null) return;
    // restore() 会先清内存、广播一次「未登录」；这里只要读一次盘
    await _accounts.ensureRestored();
    final stored = _accounts.multiplayerSession;
    if (stored == null || !stored.isFresh(DateTime.now())) {
      if (stored != null) {
        addLogAndPrint(.info, '落盘的联机会话太旧，丢弃', tag: 'Multiplayer');
        _accounts.clearMultiplayerSession();
      }
      return;
    }
    _set(_current.copyWith(joinCode: stored.joinCode, resuming: true));
    await _restoreStoredSession(stored);
  }

  Future<void> _restoreStoredSession(StoredMultiplayerSession stored) async {
    final epoch = _accountEpoch;
    final token = await _token();
    if (token == null || !_isAccountEpochCurrent(epoch)) {
      if (_isAccountEpochCurrent(epoch)) {
        _set(_current.copyWith(resuming: false));
      }
      return;
    }

    final resumeToken = stored.resumeToken;
    if (resumeToken != null && resumeToken.isNotEmpty) {
      try {
        final joined = await MdtbbsMultiplayerApi.join(
          accessToken: token,
          sessionId: stored.sessionId,
          resumeToken: resumeToken,
        );
        if (!_isAccountEpochCurrent(epoch)) return;
        if (!joined.resumed) {
          throw const MdtbbsException(
            code: 'PEER_RESUME_INVALID',
            message: '服务端没有确认恢复原对端',
          );
        }
        final session = await MdtbbsMultiplayerApi.session(
          accessToken: token,
          sessionId: stored.sessionId,
        );
        if (!_isAccountEpochCurrent(epoch)) return;
        _rememberSession(
          sessionId: session.id,
          peerId: joined.peer.peerId,
          resumeToken: joined.resumeToken,
          joinCode: stored.joinCode,
          activityName: session.activityName ?? stored.activityName,
        );
        _set(
          _current.copyWith(
            session: session,
            self: joined.peer,
            joinCode: stored.joinCode,
            resuming: false,
            heartbeatFailures: 0,
          ),
        );
        _beginSessionTask();
        _armHeartbeat();
        await refreshPeers();
        unawaited(_autoPrepareProxy());
        addLogAndPrint(.info, '已用恢复令牌恢复联机会话 ${session.id}', tag: 'Multiplayer');
        return;
      } on MdtbbsException catch (error) {
        if (!_isAccountEpochCurrent(epoch)) return;
        if (!_isTerminalResumeError(error.code)) {
          _set(_current.copyWith(resuming: false));
          _notify('恢复联机会话失败：${describeMdtbbsError(error)}', isError: true);
          return;
        }
        if (error.code == 'PEER_RESUME_INVALID') {
          _saveSessionWithoutResumeToken(stored);
          final adoption = await _adoptStillActiveStoredPeer(
            stored,
            token,
            expectedAccountEpoch: epoch,
          );
          if (!_isAccountEpochCurrent(epoch)) return;
          if (adoption == _StoredPeerAdoption.adopted) return;
          if (adoption == _StoredPeerAdoption.unknown) {
            _set(_current.copyWith(resuming: false));
            _notify('恢复令牌已失效，但当前房间状态暂时无法核验；已保留本地会话', isError: true);
            return;
          }
        }
        await _clearStoredSessionAfterServerRejection(
          expectedAccountEpoch: epoch,
        );
        return;
      } on Object catch (error) {
        if (!_isAccountEpochCurrent(epoch)) return;
        _set(_current.copyWith(resuming: false));
        _notify('恢复联机会话失败：$error', isError: true);
        return;
      }
    }

    final adoption = await _adoptStillActiveStoredPeer(
      stored,
      token,
      expectedAccountEpoch: epoch,
    );
    if (!_isAccountEpochCurrent(epoch)) return;
    if (adoption == _StoredPeerAdoption.adopted) return;
    if (adoption == _StoredPeerAdoption.unknown) {
      _set(_current.copyWith(resuming: false));
      return;
    }
    await _clearStoredSessionAfterServerRejection(expectedAccountEpoch: epoch);
  }

  bool _isTerminalResumeError(String? code) =>
      code == 'PEER_RESUME_INVALID' ||
      code == 'SESSION_NOT_FOUND' ||
      code == 'SESSION_CLOSED' ||
      code == 'PEER_EXPIRED';

  bool _isConfirmedAbsentPeerError(String? code) =>
      code == 'SESSION_NOT_FOUND' ||
      code == 'SESSION_CLOSED' ||
      code == 'PEER_EXPIRED' ||
      code == 'PEER_NOT_FOUND';

  Future<_StoredPeerAdoption> _adoptStillActiveStoredPeer(
    StoredMultiplayerSession stored,
    String token, {
    required int expectedAccountEpoch,
    bool beginSessionTask = true,
  }) async {
    final peerId = stored.peerId;
    if (peerId == null || peerId.isEmpty) return _StoredPeerAdoption.absent;
    try {
      final session = await MdtbbsMultiplayerApi.currentSession(
        accessToken: token,
      );
      if (!_isAccountEpochCurrent(expectedAccountEpoch)) {
        return _StoredPeerAdoption.unknown;
      }
      if (session == null || session.id != stored.sessionId) {
        return _StoredPeerAdoption.absent;
      }
      final peers = await MdtbbsMultiplayerApi.peers(
        accessToken: token,
        sessionId: session.id,
      );
      if (!_isAccountEpochCurrent(expectedAccountEpoch)) {
        return _StoredPeerAdoption.unknown;
      }
      MdtbbsPeer? self;
      for (final peer in peers) {
        if (peer.peerId == peerId && peer.status == 'active') {
          self = peer;
          break;
        }
      }
      if (self == null) return _StoredPeerAdoption.absent;

      _heartbeatPeerId = self.peerId;
      _heartbeatSessionId = session.id;
      _heartbeatFailures = 0;
      _accounts.saveMultiplayerSession(
        StoredMultiplayerSession(
          sessionId: session.id,
          peerId: self.peerId,
          resumeToken: null,
          joinCode: stored.joinCode,
          activityName: session.activityName ?? stored.activityName,
        ),
      );
      _set(
        _current.copyWith(
          session: session,
          self: self,
          joinCode: stored.joinCode,
          peers: peers,
          resuming: false,
          heartbeatFailures: 0,
        ),
      );
      if (beginSessionTask) _beginSessionTask();
      _armHeartbeat();
      unawaited(_autoPrepareProxy());
      addLogAndPrint(
        .warning,
        '恢复令牌不可用，但服务端仍确认旧 peer 活跃；本次进程继续使用该 peer',
        tag: 'Multiplayer',
      );
      return _StoredPeerAdoption.adopted;
    } on MdtbbsException catch (error) {
      if (_isConfirmedAbsentPeerError(error.code)) {
        return _StoredPeerAdoption.absent;
      }
      return _StoredPeerAdoption.unknown;
    } on Object {
      return _StoredPeerAdoption.unknown;
    }
  }

  void _saveSessionWithoutResumeToken(StoredMultiplayerSession stored) {
    _accounts.saveMultiplayerSession(
      StoredMultiplayerSession(
        sessionId: stored.sessionId,
        peerId: stored.peerId,
        resumeToken: null,
        joinCode: stored.joinCode,
        activityName: stored.activityName,
      ),
    );
  }

  Future<void> _clearStoredSessionAfterServerRejection({
    required int expectedAccountEpoch,
  }) async {
    if (!_isAccountEpochCurrent(expectedAccountEpoch)) return;
    forgetSession();
    _finishSessionTask();
    _cancelReconnect(reset: true);
    _cancelAuthBlock();
    await stopProxy();
    if (!_isAccountEpochCurrent(expectedAccountEpoch)) return;
    _accounts.clearMultiplayerSession();
    _set(
      _current.copyWith(
        clearSession: true,
        clearJoinCode: true,
        clearSelf: true,
        peers: const [],
        resuming: false,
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

  Future<void> verifySession() async {
    final epoch = _accountEpoch;
    final token = await _token();
    if (token == null || !_isAccountEpochCurrent(epoch)) {
      if (_isAccountEpochCurrent(epoch)) {
        _set(_current.copyWith(resuming: false));
      }
      return;
    }
    try {
      final session = await MdtbbsMultiplayerApi.currentSession(
        accessToken: token,
      );
      if (!_isAccountEpochCurrent(epoch)) return;
      if (session == null) {
        await _clearStoredSessionAfterServerRejection(
          expectedAccountEpoch: epoch,
        );
        return;
      }
      final peers = await MdtbbsMultiplayerApi.peers(
        accessToken: token,
        sessionId: session.id,
      );
      if (!_isAccountEpochCurrent(epoch)) return;
      final peerId = _heartbeatPeerId ?? _accounts.multiplayerSession?.peerId;
      MdtbbsPeer? self;
      if (peerId != null) {
        for (final peer in peers) {
          if (peer.peerId == peerId) {
            self = peer;
            break;
          }
        }
      }
      _set(
        _current.copyWith(
          session: session,
          self: self,
          clearSelf: self == null,
          peers: peers,
          resuming: false,
        ),
      );
      _beginSessionTask();
      _armHeartbeat();
      unawaited(_autoPrepareProxy());
    } on Object catch (error) {
      if (!_isAccountEpochCurrent(epoch)) return;
      _set(_current.copyWith(resuming: false));
      _notify('读取房间状态失败：${describeMdtbbsError(error)}', isError: true);
    }
  }


  /// 大厅里的会话（公开 + 好友可见），「直接加入好友房间」靠它
  final ValueNotifier<List<MdtbbsSession>> lobby = ValueNotifier(const []);

  bool _lobbyLoading = false;


  Timer? _inviteTimer;

  /// 服务端文档里没有「已有邀请 / 重复邀请」这类错误码（只有 INVITE_ALREADY_ACCEPTED），
  /// 所以去重和冷却只能客户端自己保证
  /// 键是「账号 subject|目标用户」：换号后不该继承上一个账号的冷却
  final Map<String, DateTime> _inviteSentAt = {};


  static const _inviteCooldown = Duration(seconds: 30);


  /// 盯一下会话还在不在（房主退出后服务端会给一段 closing 宽限）
  ///
  /// 光靠心跳失败要等三轮（90 秒）+ 宽限期才发现房间没了，房客会在这段时间里
  /// 一直停在「房间里」——这个轮询就是为了把这段空白压到十几秒
  Timer? _sessionWatch;
  bool _hostLeftWarned = false;

}
