import 'dart:io';

import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_client.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_config.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mdtbbs_fixtures.dart';

/// postEnvelope 的 timeout 必须真正下传：服务端卡住时按调用方给的时间收手，
/// 而且超时要归成 [MdtbbsException]，调用方只 catch 这一种就够
void main() {
  // cio 的连接工厂要读全局 config，不先装好这一步请求根本发不出去
  setUpAll(setUpMdtbbsEnvironment);

  late HttpServer server;

  setUp(() async {
    // 只接请求、永不回应答：模拟线上真实的中继分配卡死
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      // 故意什么都不做
    });
    MdtbbsConfig.apiBaseOverride = 'http://127.0.0.1:${server.port}/api/v1';
    MdtbbsClient.resetCsrfToken();
  });

  tearDown(() async {
    MdtbbsConfig.resetEndpoints();
    MdtbbsClient.resetCsrfToken();
    await server.close(force: true);
  });

  test('postEnvelope(timeout:) 到点抛 MdtbbsException，不干等 cio 的 600 秒', () async {
    final clock = Stopwatch()..start();

    await expectLater(
      MdtbbsClient.postEnvelope(
        '/sessions/s1/relay',
        body: const {},
        timeout: const Duration(milliseconds: 300),
      ),
      throwsA(
        isA<MdtbbsException>()
            .having((error) => error.message, 'message', contains('超时'))
            .having((error) => error.retryable, 'retryable', isTrue),
      ),
    );

    clock.stop();
    expect(clock.elapsed.inSeconds, lessThan(10), reason: '超时必须生效');
  });

  test('超时也走 _send 那条路：getJson(timeout:) 同样抛 MdtbbsException', () async {
    final clock = Stopwatch()..start();

    await expectLater(
      MdtbbsClient.getJson(
        '/capabilities',
        timeout: const Duration(milliseconds: 300),
      ),
      throwsA(isA<MdtbbsException>()),
    );

    clock.stop();
    expect(clock.elapsed.inSeconds, lessThan(10));
  });
}
