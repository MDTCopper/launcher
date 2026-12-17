import 'dart:io';

import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_config.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_multiplayer_api.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mdtbbs_fixtures.dart';

/// 房主读取待处理加入申请：接口形状 + 分页摘要
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  late FakeMdtbbsServer server;

  setUpAll(setUpMdtbbsEnvironment);

  setUp(() async {
    server = await FakeMdtbbsServer.start();
    MdtbbsConfig.apiBaseOverride = server.apiBase;
    MdtbbsConfig.issuerOverride = server.issuer;
  });

  tearDown(() async {
    MdtbbsConfig.resetEndpoints();
    await server.close();
  });

  test('joinRequests 按会话读列表，并解析 meta.pagination', () async {
    server.reply(
      'GET',
      '/multiplayer/sessions/ses_1/join-requests',
      FakeResponse.ok(
        [
          {
            'id': 'jr_1',
            'created_at': '2026-10-30T12:00:00.000Z',
            'expires_at': '2026-10-30T12:05:00.000Z',
            'user': {
              'id': 92,
              'username': 'builder',
              'avatar_url': 'https://example.com/a.png',
            },
          },
        ],
        meta: {
          'pagination': {'page': 1, 'limit': 50, 'total': 1},
        },
      ),
    );

    final page = await MdtbbsMultiplayerApi.joinRequests(
      accessToken: 'at',
      sessionId: 'ses_1',
    );

    expect(page.requests, hasLength(1));
    expect(page.requests.single.requestId, 'jr_1');
    expect(page.requests.single.userId, '92');
    expect(page.requests.single.displayName, 'builder');
    expect(page.page, 1);
    expect(page.limit, 50);
    expect(page.total, 1);

    final request = server
        .requestsTo('/multiplayer/sessions/ses_1/join-requests')
        .single;
    expect(request.query['page'], '1');
    expect(request.query['limit'], '50');
  });

  test('未知用户 / 坏项不会拖垮整页', () async {
    server.reply(
      'GET',
      '/multiplayer/sessions/ses_1/join-requests',
      FakeResponse.ok([
        {'id': 'jr_1'},
        {'no_id': true},
        'not-a-map',
      ]),
    );

    final page = await MdtbbsMultiplayerApi.joinRequests(
      accessToken: 'at',
      sessionId: 'ses_1',
    );

    expect(page.requests, hasLength(1));
    expect(page.requests.single.requestId, 'jr_1');
    expect(page.requests.single.displayName, '未知用户');
  });
}
