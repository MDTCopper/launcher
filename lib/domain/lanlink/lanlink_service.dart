import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/data/net/lanlink/lanlink_api.dart';
import 'package:copper_launcher/data/net/lanlink/lanlink_models.dart';
import 'package:copper_launcher/domain/account/account_manager.dart';
import 'package:copper_launcher/domain/lanlink/lanlink_join_session.dart';
import 'package:copper_launcher/util/io/log.dart';

/// 联机会话的门面：房间码解析与本地桥生命周期
class LanLinkService {
  LanLinkService._() {
    // 账号没了就把联机会话也拆掉：否则登出后还留着上一个账号的房间与桥
    _accounts.snapshot.addListener(_onAccountChanged);
  }

  void _onAccountChanged() {
    if (_accounts.isLoggedIn) return;
    unawaited(_tearDownSession());
  }

  Future<void> _tearDownSession() async {
    try {
      await leave();
    } catch (error) {
      addLog(.warning, '登出后断开联机失败：$error', tag: 'LanLink');
    }
  }

  static final LanLinkService instance = LanLinkService._();

  AccountManager get _accounts => AccountManager.instance;

  /// 控制面地址，留空用官方服务
  String? controlUrl;

  LanLinkJoinSession? _active;
  LanLinkRoom? _activeRoom;

  LanLinkJoinSession? get activeSession => _active;
  LanLinkRoom? get activeRoom => _activeRoom;
  bool get isJoined => _active?.isRunning ?? false;

  /// 当前这条桥走的是直连还是节点中继（界面提示用）
  bool get isDirectJoined => _active?.direct ?? false;

  /// MDT 兼容：本机桥地址（游戏「局域网游戏」列表里显示的就是它）
  String get localAddress =>
      _active?.localAddress ??
      '127.0.0.1:${LanLinkJoinSession.defaultLocalPort}';

  // -- 查询 --------------------------------------------------------------

  /// 按房间码解析房间；房间不存在或已关闭返回 null
  Future<LanLinkRoom?> resolve(LanLinkRoomCode code) =>
      LanLinkApi.room(code, controlUrl: controlUrl);

  // -- 本地桥 ------------------------------------------------------------

  /// 加入房间：先拆掉上一条桥，再起新的
  ///
  /// 拆旧桥是必须的：本地端口与组播端口都只有一个，不释放就绑不上
  Future<LanLinkJoinSession> join(LanLinkRoom room) async {
    if (!room.hasRelayAddress) {
      throw const LanLinkException(message: '房间缺少可加入的地址');
    }
    await leave();
    // **直连优先**：候选地址先试连通，都不通才回落节点中继
    final upstream = await _chooseUpstream(room);
    final session = LanLinkJoinSession(
      roomCode: room.code,
      remoteHost: upstream.host,
      remotePort: upstream.tcpPort,
      remoteUdpPort: upstream.udpPort,
      direct: upstream.direct,
      roomName: room.name.isEmpty ? room.code : room.name,
    );
    await session.start();
    _active = session;
    _activeRoom = room;
    return session;
  }

  /// 直连优先：把房间给的候选逐个试 TCP 连通，全不通回落节点中继
  ///
  /// 候选是模组那边发布出来的（`upnp` / `stun` / `manual`），所以这条路
  /// 不需要我们自己打洞；试连超时给得短，别让用户等
  Future<({String host, int tcpPort, int udpPort, bool direct})>
  _chooseUpstream(LanLinkRoom room) async {
    // 房主发布的 loopback / 未指定地址不作为候选：客人连过去只会连到自己
    final candidates = room.usableDirectCandidates;
    if (candidates.isNotEmpty) {
      // **并行**试连：串行会按 1.5 秒 × 候选数加在加入耗时上，
      // 而实测基本都回落中继，不值得让用户等
      final reachable = await Future.wait([
        for (final candidate in candidates)
          _isReachable(candidate.addr, candidate.tcpPort),
      ]);
      for (var index = 0; index < candidates.length; index++) {
        final candidate = candidates[index];
        addLogAndPrint(
          .info,
          '直连候选 ${candidate.mode} ${candidate.addr}:${candidate.tcpPort}'
          ' → ${reachable[index] ? '可用' : '不通'}',
          tag: 'LanLink',
        );
        if (reachable[index]) {
          return (
            host: candidate.addr,
            tcpPort: candidate.tcpPort,
            udpPort: candidate.udpPort,
            direct: true,
          );
        }
      }
    }
    addLogAndPrint(
      .info,
      '直连都不通，回落节点中继 ${room.nodeAddr}:${room.roomPort}',
      tag: 'LanLink',
    );
    return (
      host: room.nodeAddr,
      tcpPort: room.roomPort,
      udpPort: room.roomPort,
      direct: false,
    );
  }

  Future<bool> _isReachable(String host, int port) async {
    try {
      final socket = await Socket.connect(
        host,
        port,
        timeout: const Duration(milliseconds: 1500),
      );
      socket.destroy();
      return true;
    } on Object {
      return false;
    }
  }

  Future<void> leave() async {
    final session = _active;
    _active = null;
    _activeRoom = null;
    await session?.dispose();
  }
}
