import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_multiplayer_models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_relay_frames.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_relay_proxy.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_relay_tunnel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mdtbbs_fixtures.dart';

/// 房客侧代理：中继分配完流之前就到的 tcp-data 不能丢，
/// 丢了游戏侧字节流会从中间错位（Mindustry 的 TCP 帧没有重同步）
void main() {
  setUp(setUpMdtbbsEnvironment);

  late HttpServer relayServer;
  late WebSocket relaySocket;
  late MdtbbsRelayTunnel tunnel;
  late MdtbbsRelayProxyPorts ports;
  late MdtbbsRelayGuestProxy proxy;
  final relayFrames = <MdtbbsRelayFrame>[];

  /// 代理要求 TCP 与 UDP 绑同一个端口，系统临时端口常被占用，从固定区间挑
  Future<MdtbbsRelayProxyPorts> bindProxyPorts() async {
    final start = 47000 + Random().nextInt(800);
    for (var port = start; port < start + 20; port++) {
      final bound = await bindRelayProxyPorts(preferred: port);
      if (bound != null) return bound;
    }
    fail('没有可用的本机代理端口');
  }

  setUp(() async {
    relayServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    relayServer.listen((request) async {
      relaySocket = await WebSocketTransformer.upgrade(request);
      relaySocket.listen((message) {
        if (message is String) {
          final frame = (jsonDecode(message) as Map).cast<String, dynamic>();
          switch (frame['op']) {
            case 'auth':
              relaySocket.add(
                jsonEncode({
                  'op': 'auth_ok',
                  'session_id': 'session-1',
                  'peer_id': 'peer-guest',
                  'peer_role': 'member',
                  'expires_at': DateTime.now()
                      .toUtc()
                      .add(const Duration(minutes: 5))
                      .toIso8601String(),
                }),
              );
            case 'tcp_open':
              // 先到数据、后到 tcp_opened：这段必须缓住再补发
              relaySocket.add(
                jsonEncode({'op': 'tcp_open_pending', 'stream_id': 11}),
              );
              relaySocket.add(MdtbbsRelayFrame.tcpData(11, [1, 2, 3, 4])!);
              relaySocket.add(
                jsonEncode({'op': 'tcp_opened', 'stream_id': 11}),
              );
          }
        } else if (message is List<int>) {
          final parsed = MdtbbsRelayFrame.parse(Uint8List.fromList(message));
          if (parsed != null) relayFrames.add(parsed);
        }
      });
    });

    tunnel = MdtbbsRelayTunnel(
      allocateRelay: () async => MdtbbsRelayAllocation(
        allocationId: 'alloc-1',
        agentId: 'official-cn-1',
        endpoint: 'ws://127.0.0.1:${relayServer.port}/relay/v1',
        credential: 'credential-1',
        expiresIn: 120,
        requestId: 'req-1',
      ),
    );
    await tunnel.start();

    ports = await bindProxyPorts();
    proxy = MdtbbsRelayGuestProxy(
      tunnel: tunnel,
      ownerPeerId: 'peer-owner',
      ports: ports,
    );
    await proxy.start();
  });

  tearDown(() async {
    await proxy.dispose();
    await tunnel.dispose();
    await relaySocket.close();
    await relayServer.close(force: true);
  });

  test('tcp-data 早于 tcp_opened 到达：缓住并补发给游戏', () async {
    final game = await Socket.connect(InternetAddress.loopbackIPv4, ports.port);
    final received = <int>[];
    final gotAll = Completer<void>();
    game.listen((data) {
      received.addAll(data);
      if (received.length >= 4 && !gotAll.isCompleted) gotAll.complete();
    }, onError: (_) {});

    await gotAll.future.timeout(const Duration(seconds: 2));
    expect(received, [1, 2, 3, 4]);

    game.add([9, 9]);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final reply = relayFrames.lastWhere(
      (frame) => frame.type == MdtbbsRelayFrame.typeTcpData,
    );
    expect(reply.streamId, 11);
    expect(reply.payload, [9, 9]);

    // 中继在流已经跑起来之后补发 open_failed：不能因此拆掉本地连接
    relaySocket.add(jsonEncode({'op': 'tcp_open_failed', 'stream_id': 11}));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    relaySocket.add(MdtbbsRelayFrame.tcpData(11, [7])!);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(received, [1, 2, 3, 4, 7]);

    await game.close();
  });
}
