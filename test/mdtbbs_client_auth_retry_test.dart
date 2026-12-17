import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_client.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_config.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mdtbbs_fixtures.dart';

/// 401 自愈：强制续期一次、只重放幂等请求
void main() {
  late FakeMdtbbsServer server;

  setUpAll(setUpMdtbbsEnvironment);

  setUp(() async {
    server = await FakeMdtbbsServer.start();
    MdtbbsConfig.apiBaseOverride = server.apiBase;
    MdtbbsConfig.issuerOverride = server.issuer;
    MdtbbsConfig.clientIdOverride = 'cid-test';
    MdtbbsClient.resetCsrfToken();
  });

  tearDown(() async {
    MdtbbsClient.renewToken = null;
    MdtbbsClient.resetCsrfToken();
    MdtbbsConfig.resetEndpoints();
    await server.close();
  });

  test('GET 401：续期一次后重放，第二次带新 token', () async {
    var calls = 0;
    server.on('GET', '/capabilities', (request) {
      calls++;
      if (calls == 1) return FakeResponse.error(401, 'UNAUTHORIZED');
      return FakeResponse.ok({'ok': true});
    });
    var renewed = 0;
    MdtbbsClient.renewToken = () async {
      renewed++;
      return 'at-new';
    };

    final data = await MdtbbsClient.getJson(
      '/capabilities',
      accessToken: 'at-old',
    );

    expect(data, {'ok': true});
    expect(renewed, 1);
    final requests = server.requestsTo('/capabilities');
    expect(requests, hasLength(2));
    expect(requests.first.header('authorization'), 'Bearer at-old');
    expect(requests.last.header('authorization'), 'Bearer at-new');
  });

  test('续期拿不到 token：不重放，把 401 原样抛出', () async {
    server.reply('GET', '/capabilities', FakeResponse.error(401, 'UNAUTHORIZED'));
    MdtbbsClient.renewToken = () async => null;

    await expectLater(
      MdtbbsClient.getJson('/capabilities', accessToken: 'at-old'),
      throwsA(
        isA<dynamic>().having(
          (error) => '$error',
          'message',
          contains('UNAUTHORIZED'),
        ),
      ),
    );
    expect(server.requestsTo('/capabilities'), hasLength(1));
  });

  test('POST 没有幂等键：401 不重放（避免重复写）', () async {
    server.reply('POST', '/friends/requests', FakeResponse.error(401, 'UNAUTHORIZED'));
    var renewed = 0;
    MdtbbsClient.renewToken = () async {
      renewed++;
      return 'at-new';
    };

    await expectLater(
      MdtbbsClient.postJson(
        '/friends/requests',
        accessToken: 'at-old',
        body: {'to': 'x'},
      ),
      throwsA(isA<dynamic>()),
    );
    expect(renewed, 0);
    expect(server.requestsTo('/friends/requests'), hasLength(1));
  });

  test('POST 带幂等键：允许续期重放一次', () async {
    var calls = 0;
    server.on('POST', '/friends/requests', (request) {
      calls++;
      if (calls == 1) return FakeResponse.error(401, 'UNAUTHORIZED');
      return FakeResponse.ok({'ok': true});
    });
    MdtbbsClient.renewToken = () async => 'at-new';

    await MdtbbsClient.postJson(
      '/friends/requests',
      accessToken: 'at-old',
      body: {'to': 'x'},
      headers: const {'Idempotency-Key': 'key-1'},
    );

    expect(calls, 2);
    expect(
      server.requestsTo('/friends/requests').last.header('authorization'),
      'Bearer at-new',
    );
  });
}
