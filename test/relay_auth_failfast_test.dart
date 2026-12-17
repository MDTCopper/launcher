import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_multiplayer_models.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_relay_tunnel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mdtbbs_fixtures.dart';

/// 中继认证失败那条口径（站长 PR #4 的 `5e03a3f`「fail relay auth errors immediately」）：
///
/// - **AUTH_INVALID 一到就失败**：错误帧一进来就 `completeError`，**不等 `authTimeout`**
/// - **同一份凭证不重试**：认证被拒直接抛，由上层换一份新分配再试
///
/// 用本机假中继（`dart:io` 的 HttpServer + WebSocket，**不走 `cio`**，所以不受
/// 「测试绑定把 HTTP 弄成 400」那条坑影响）
void main() {
  setUp(setUpMdtbbsEnvironment);

  late HttpServer server;
  var connections = 0;
  final received = <Map<String, dynamic>>[];

  /// 起一个假中继：把收到的每帧记下来，按 [reply] 回一帧
  Future<int> startFakeRelay(
    Map<String, dynamic> Function(Map<String, dynamic> frame) reply,
  ) async {
    connections = 0;
    received.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      if (!WebSocketTransformer.isUpgradeRequest(request)) {
        request.response.statusCode = HttpStatus.badRequest;
        await request.response.close();
        return;
      }
      final socket = await WebSocketTransformer.upgrade(request);
      connections++;
      socket.listen(
        (message) {
          final frame = (jsonDecode('$message') as Map).cast<String, dynamic>();
          received.add(frame);
          socket.add(jsonEncode(reply(frame)));
        },
        onDone: () => socket.close(),
        onError: (_) => socket.close(),
      );
    });
    return server.port;
  }

  MdtbbsRelayTunnel tunnelFor(int port) => MdtbbsRelayTunnel(
    allocateRelay: () async => MdtbbsRelayAllocation(
      allocationId: 'alloc-test',
      agentId: 'official-cn-1',
      endpoint: 'ws://127.0.0.1:$port/relay/v1',
      credential: 'fake-credential',
      expiresIn: 120,
      requestId: 'req-test',
    ),
    authTimeout: const Duration(seconds: 5),
  );

  tearDown(() async => server.close(force: true));

  test('AUTH_INVALID：错误帧一到就失败，不是干等到 authTimeout', () async {
    final port = await startFakeRelay(
      (_) => {'op': 'error', 'code': 'AUTH_INVALID'},
    );
    final tunnel = tunnelFor(port);

    final clock = Stopwatch()..start();
    await expectLater(
      tunnel.start(),
      throwsA(
        isA<MdtbbsRelayException>()
            .having((error) => error.authRejected, 'authRejected', isTrue)
            .having((error) => error.message, 'message', contains('AUTH_INVALID')),
      ),
    );
    clock.stop();

    // 远小于 authTimeout(5s)：说明失败来自「错误帧」，不是「等超时」
    expect(clock.elapsed, lessThan(const Duration(seconds: 4)));
    expect(connections, 1, reason: '同一份凭证不再重试，交给上层换分配');
    expect(received, hasLength(1));
    expect(received.every((frame) => frame['op'] == 'auth'), isTrue);
    // 认证帧就三个字段：op / version / credential（agentId 只在日志里，不进帧）
    expect(received.first['credential'], 'fake-credential');
    expect(received.first['version'], isNotNull);
    expect(received.first.containsKey('agent'), isFalse);

    await tunnel.dispose();
  });

  test('非认证类错误：一次就抛（不重试）', () async {
    final port = await startFakeRelay(
      (_) => {'op': 'error', 'code': 'SOMETHING_ELSE'},
    );
    final tunnel = tunnelFor(port);

    await expectLater(
      tunnel.start(),
      throwsA(
        isA<MdtbbsRelayException>().having(
          (error) => error.authRejected,
          'authRejected',
          isFalse,
        ),
      ),
    );

    expect(connections, 1, reason: '非认证类错误不该重试');
    await tunnel.dispose();
  });

  test('认证成功（对照组）：一次连上就返回，凭证挂着给后续用', () async {
    final port = await startFakeRelay(
      (_) => {
        'op': 'auth_ok',
        'session_id': 'session-1',
        'peer_id': 'peer-1',
        'peer_role': 'host',
        'expires_at': '2026-10-16T23:59:00Z',
      },
    );
    final tunnel = tunnelFor(port);

    final auth = await tunnel.start();

    expect(auth.sessionId, 'session-1');
    expect(auth.peerId, 'peer-1');
    expect(auth.peerRole, 'host');
    expect(connections, 1);
    expect(tunnel.credentialExpiresAt, isNotNull);

    await tunnel.dispose();
  });

  test('服务端把连接掐了（没有错误帧）：也算失败，但不算认证被拒', () async {
    connections = 0;
    received.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final socket = await WebSocketTransformer.upgrade(request);
      connections++;
      // 收到 auth 帧就把连接关掉（模拟没有回复就断）
      socket.listen((_) => socket.close());
    });
    final tunnel = tunnelFor(server.port);

    await expectLater(
      tunnel.start(),
      throwsA(isA<MdtbbsRelayException>()),
    );
    expect(connections, 1, reason: '连接类失败不重试');

    await tunnel.dispose();
  });
}
