import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_client.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_cloud_save_api.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_config.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mdtbbs_fixtures.dart';

/// 写请求的 CSRF：**不带就一个写操作都做不了**
///
/// 真实论坛对写操作做双提交式校验（`Cookie: csrf_token` + `X-CSRF-Token`），
/// 官方文档的上传流程里没提这件事，只在 403 的
/// `{"success":false,"message":"CSRF token invalid"}` 里露出来（2026-10-03 实测）
void main() {
  late FakeMdtbbsServer server;

  setUpAll(setUpMdtbbsEnvironment);

  setUp(() async {
    server = await FakeMdtbbsServer.start();
    server.csrfGuardEnabled = true;
    MdtbbsConfig.apiBaseOverride = server.apiBase;
    MdtbbsConfig.issuerOverride = server.issuer;
    MdtbbsConfig.clientIdOverride = 'cid-test';
    MdtbbsClient.resetCsrfToken();
  });

  tearDown(() async {
    MdtbbsConfig.resetEndpoints();
    MdtbbsClient.resetCsrfToken();
    await server.close();
  });

  test('客户端自己把令牌引出来：写请求不用调用方操心', () async {
    server.reply('POST', '/game-saves', FakeResponse.ok({'id': 'slot-1'}));

    final slot = await MdtbbsCloudSaveApi.createSlot(
      accessToken: 'at',
      name: '测试槽',
    );

    expect(slot.id, 'slot-1');
    // 先发一个与业务无关的 GET 取 cookie（不占用业务接口语义），再发写请求
    expect(server.requests.first.method, 'GET');
    expect(server.requests.first.path, '/capabilities');
    expect(server.requests.last.method, 'POST');
    expect(server.requests.last.path, '/game-saves');
  });

  test('写请求同时带上 Cookie 与 X-CSRF-Token，且是同一个值', () async {
    server.reply('POST', '/game-saves', FakeResponse.ok({'id': 'slot-1'}));

    await MdtbbsCloudSaveApi.createSlot(accessToken: 'at', name: '测试槽');

    final write = server.requests.last;
    expect(write.method, 'POST');
    expect(write.header('x-csrf-token'), server.csrfToken);
    expect(write.header('cookie'), contains('csrf_token=${server.csrfToken}'));
  });

  test('PUT 上传字节也是写请求，同样要带令牌', () async {
    server.reply('PUT', '/game-saves/uploads/u1/file', FakeResponse.ok(null));

    await MdtbbsCloudSaveApi.putUploadBytes(
      accessToken: 'at',
      session: const CloudSaveUploadSession(
        uploadId: 'u1',
        url: '/api/v1/game-saves/uploads/u1/file',
      ),
      bytes: const [1, 2, 3],
    );

    final write = server.requests.last;
    expect(write.method, 'PUT');
    expect(write.header('x-csrf-token'), server.csrfToken);
    expect(write.header('cookie'), contains('csrf_token=${server.csrfToken}'));
  });

  test('令牌被拒一次后：自动重新引令牌并重试，调用方无感', () async {
    server.reply('POST', '/game-saves', FakeResponse.ok({'id': 'slot-1'}));
    // 服务端先拒一次（模拟令牌过期 / 轮换过）
    server.csrfRejectNextWrite = true;

    final slot = await MdtbbsCloudSaveApi.createSlot(
      accessToken: 'at',
      name: '测试槽',
    );

    expect(slot.id, 'slot-1', reason: '重试之后应当成功');
    final posts = server
        .requestsTo('/game-saves')
        .where((request) => request.method == 'POST')
        .toList();
    expect(posts.length, 2, reason: '被拒一次后应当重试一次');
    for (final post in posts) {
      expect(post.header('x-csrf-token'), isNotNull);
      expect(post.header('cookie'), contains('csrf_token='));
    }
  });

  test('不是 CSRF 的 403 不会被误判成令牌问题（不重试）', () async {
    server.reply('GET', '/game-saves', FakeResponse.ok({'slots': <Object>[]}));
    server.reply(
      'POST',
      '/game-saves',
      FakeResponse.error(403, 'PHONE_NOT_VERIFIED', message: '请先验证手机号'),
    );

    await expectLater(
      MdtbbsCloudSaveApi.createSlot(accessToken: 'at', name: '测试槽'),
      throwsA(
        isA<MdtbbsException>()
            .having((e) => e.code, 'code', 'PHONE_NOT_VERIFIED')
            .having((e) => e.isCsrfFailure, 'isCsrfFailure', isFalse),
      ),
    );

    expect(
      server
          .requestsTo('/game-saves')
          .where((request) => request.method == 'POST')
          .length,
      1,
      reason: '不是令牌问题就不该重试',
    );
  });

  test('CSRF 的错误体不是 V1 信封，但仍能读出 message 并认出来', () async {
    // 服务端一直拒（令牌对不上）：客户端重试一次后放弃，
    // 异常里要带上真实原因而不是 dio 那句通用文案
    server.reply(
      'POST',
      '/game-saves',
      const FakeResponse(403, {
        'success': false,
        'message': 'CSRF token invalid',
      }),
    );

    await expectLater(
      MdtbbsCloudSaveApi.createSlot(accessToken: 'at', name: '测试槽'),
      throwsA(
        isA<MdtbbsException>()
            .having((e) => e.statusCode, 'statusCode', 403)
            .having((e) => e.message, 'message', contains('CSRF'))
            .having((e) => e.isCsrfFailure, 'isCsrfFailure', isTrue),
      ),
    );
  });
}
