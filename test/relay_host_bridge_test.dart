import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_multiplayer_models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_relay_frames.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_relay_proxy.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_relay_tunnel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mdtbbs_fixtures.dart';

/// 房主侧中继桥：服务端发 `tcp_open` 时要连本机游戏并回 `tcp_open_result`，
/// 之后双向搬字节
void main() {
  setUp(setUpMdtbbsEnvironment);

  late HttpServer relayServer;
  late WebSocket relaySocket;
  late ServerSocket gameServer;
  late RawDatagramSocket gameUdp;
  late MdtbbsRelayTunnel tunnel;
  late MdtbbsRelayHostBridge bridge;

  final tcpOpenResult = Completer<Map<String, dynamic>>();
  final binaryFrames = <Uint8List>[];
  final gameSocket = Completer<Socket>();
  final gameReceived = <int>[];
  final gameUdpReceived = <int>[];

  setUp(() async {
    relayServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final upgraded = Completer<void>();
    relayServer.listen((request) async {
      relaySocket = await WebSocketTransformer.upgrade(request);
      relaySocket.listen(
        (message) {
          if (message is String) {
            final frame = (jsonDecode(message) as Map).cast<String, dynamic>();
            switch (frame['op']) {
              case 'auth':
                relaySocket.add(
                  jsonEncode({
                    'op': 'auth_ok',
                    'session_id': 'session-1',
                    'peer_id': 'peer-owner',
                    'peer_role': 'owner',
                    'expires_at': DateTime.now()
                        .toUtc()
                        .add(const Duration(minutes: 5))
                        .toIso8601String(),
                  }),
                );
              case 'tcp_open_result':
                if (!tcpOpenResult.isCompleted) tcpOpenResult.complete(frame);
            }
          } else if (message is List<int>) {
            binaryFrames.add(Uint8List.fromList(message));
          }
        },
        onDone: () {},
      );
      upgraded.complete();
    });

    gameServer = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    gameServer.listen((socket) {
      if (!gameSocket.isCompleted) gameSocket.complete(socket);
      socket.listen(gameReceived.addAll, onError: (_) {});
    });
    // 真游戏在同一个端口上同时听 TCP 与 UDP
    gameUdp = await RawDatagramSocket.bind(
      InternetAddress.loopbackIPv4,
      gameServer.port,
    );
    gameUdp.listen((event) {
      if (event != RawSocketEvent.read) return;
      final datagram = gameUdp.receive();
      if (datagram != null) gameUdpReceived.addAll(datagram.data);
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
    await upgraded.future;

    bridge = MdtbbsRelayHostBridge(tunnel: tunnel, gamePort: gameServer.port);
    await bridge.start();
  });

  tearDown(() async {
    await bridge.dispose();
    await tunnel.dispose();
    await relaySocket.close();
    await relayServer.close(force: true);
    await gameServer.close();
    gameUdp.close();
  });

  test('tcp_open：连上本机游戏并回 ok，随后双向搬字节', () async {
    relaySocket.add(jsonEncode({'op': 'tcp_open', 'stream_id': 7}));

    final result = await tcpOpenResult.future.timeout(
      const Duration(seconds: 2),
    );
    expect(result['ok'], isTrue);

    final game = await gameSocket.future.timeout(const Duration(seconds: 2));
    final frame = MdtbbsRelayFrame.tcpData(7, [1, 2, 3])!;
    relaySocket.add(frame);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(gameReceived, [1, 2, 3]);

    game.add([9, 8, 7]);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(binaryFrames, isNotEmpty);
    final reply = MdtbbsRelayFrame.parse(binaryFrames.last)!;
    expect(reply.type, MdtbbsRelayFrame.typeTcpData);
    expect(reply.streamId, 7);
    expect(reply.payload, [9, 8, 7]);
  });

  test('没有 TCP 流时，房客的局域网探测也要转给本机游戏', () async {
    gameUdpReceived.clear();
    relaySocket.add(MdtbbsRelayFrame.udpDatagram('peer-probe', [0xFE, 0x01])!);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(gameUdpReceived, [0xFE, 0x01]);
  });

  test('同一 peer 换流之后，UDP 仍要送到本机游戏', () async {    Future<void> openStream(int streamId) async {
      relaySocket.add(
        jsonEncode({
          'op': 'tcp_open',
          'stream_id': streamId,
          'peer_id': 'peer-a',
        }),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }

    Future<void> expectUdp(int byte) async {
      gameUdpReceived.clear();
      relaySocket.add(MdtbbsRelayFrame.udpDatagram('peer-a', [byte])!);
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(gameUdpReceived, [byte]);
    }

    await openStream(21);
    await expectUdp(1);

    // 换流会把旧 UDP 桥关掉，新的桥必须能重新绑出来
    relaySocket.add(MdtbbsRelayFrame.tcpClose(21));
    await Future<void>.delayed(const Duration(milliseconds: 100));

    await openStream(22);
    await expectUdp(2);
  });
}
