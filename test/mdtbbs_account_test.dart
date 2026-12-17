import 'dart:io';

import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_account_api.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_client.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_config.dart';
import 'package:copper_launcher/domain/account/oauth_loopback_server.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mdtbbs_fixtures.dart';

void main() {
  late FakeMdtbbsServer server;

  setUpAll(() {
    // 用例只打本地假服务端，别被系统代理带走
    setUpMdtbbsEnvironment();
  });

  setUp(() async {
    server = await FakeMdtbbsServer.start();
    MdtbbsConfig.apiBaseOverride = server.apiBase;
    MdtbbsConfig.issuerOverride = server.issuer;
  });

  tearDown(() async {
    MdtbbsConfig.resetEndpoints();
    await server.close();
  });

  group('授权地址', () {
    test('带上 PKCE 参数与登记的回调，scope 用 %20 而不是 +', () {
      final url = MdtbbsAccountApi.authorizeUrl(
        redirectUri: 'http://127.0.0.1:51234/oauth/callback',
        state: 'state-abc',
        codeChallenge: 'challenge-xyz',
        clientId: 'cid-1',
        scopes: const ['openid', 'profile', 'forum.read'],
      );

      expect(url, startsWith('${server.issuer}/api/authorize?'));
      expect(url, contains('response_type=code'));
      expect(url, contains('client_id=cid-1'));
      expect(url, contains('code_challenge_method=S256'));
      expect(url, contains('code_challenge=challenge-xyz'));
      expect(url, contains('state=state-abc'));
      expect(url, contains('redirect_uri='));
      // 官方示例是 %20；`+` 虽然多数服务端也当空格，但不照抄示例容易踩
      expect(url, contains('scope=openid%20profile%20forum.read'));
      expect(url, isNot(contains('+')));
    });

    test('默认 scope 一次申请全（云存档 + 资源 + 联机）', () {
      final url = MdtbbsAccountApi.authorizeUrl(
        redirectUri: 'http://127.0.0.1:1/oauth/callback',
        state: 's',
        codeChallenge: 'c',
        clientId: 'cid',
      );
      final scope = Uri.parse(url).queryParameters['scope']!;
      expect(scope, contains('game_content.saves.read'));
      expect(scope, contains('game_content.saves.write'));
      expect(scope, contains('game_content.saves.delete'));
      expect(scope, contains('resource.upload'));
      expect(scope, contains('presence.write'));
      expect(scope, contains('multiplayer.write'));
    });

    test('scope 列表要带 openid：联机换令牌那条路要求它', () {
      // 口径改过两次，别再翻回去：
      // · 10-03：以为本应用未获批 openid（带上会 invalid_scope）⇒ 当时移除了
      // · 10-11（提交 73cb802）：联机服务的换令牌端点**实测要求 openid**，
      //   对照组（模组客户端）带 openid 就通 ⇒ 加回来。获批清单可用公开目录接口核对：
      //   GET https://auth.mdtbbs.cn/api/public/apps/<clientId>
      expect(
        MdtbbsConfig.scopes,
        contains('openid'),
        reason: '联机换令牌要求 openid；它给的是稳定账号标识 sub',
      );
      expect(MdtbbsConfig.scopes, contains('profile'));
      expect(MdtbbsConfig.scopes, contains('multiplayer.write'));
    });

    test('公开客户端不带 client_secret', () {
      final url = MdtbbsAccountApi.authorizeUrl(
        redirectUri: 'http://127.0.0.1:1/oauth/callback',
        state: 's',
        codeChallenge: 'c',
        clientId: 'cid',
      );
      expect(url, isNot(contains('client_secret')));
    });
  });

  group('token 交换与刷新', () {
    test('授权码换 token：发 JSON、带 verifier、不带 client_secret', () async {
      server.reply(
        'POST',
        '/api/token',
        FakeResponse(200, {
          'access_token': 'at-1',
          'refresh_token': 'rt-1',
          'expires_in': 3600,
          'token_type': 'Bearer',
        }),
      );

      final tokens = await MdtbbsAccountApi.exchangeCode(
        code: 'code-1',
        codeVerifier: 'verifier-1',
        redirectUri: 'http://127.0.0.1:9999/oauth/callback',
        clientId: 'cid-1',
      );

      expect(tokens.accessToken, 'at-1');
      expect(tokens.refreshToken, 'rt-1');
      expect(tokens.expiresIn, 3600);

      final request = server.requestsTo('/api/token').single;
      expect(request.method, 'POST');
      expect(request.json['grant_type'], 'authorization_code');
      expect(request.json['client_id'], 'cid-1');
      expect(request.json['code'], 'code-1');
      expect(request.json['code_verifier'], 'verifier-1');
      expect(
        request.json['redirect_uri'],
        'http://127.0.0.1:9999/oauth/callback',
      );
      expect(request.json.containsKey('client_secret'), isFalse);
    });

    test('刷新：带 Idempotency-Key，并取回轮换后的新 refresh token', () async {
      server.reply(
        'POST',
        '/api/token',
        FakeResponse(200, {
          'access_token': 'at-2',
          'refresh_token': 'rt-2',
          'expires_in': 3600,
        }),
      );

      final tokens = await MdtbbsAccountApi.refresh(
        refreshToken: 'rt-1',
        idempotencyKey: 'key-1',
        clientId: 'cid-1',
      );

      expect(tokens.accessToken, 'at-2');
      expect(tokens.refreshToken, 'rt-2');

      final request = server.requestsTo('/api/token').single;
      expect(request.header('Idempotency-Key'), 'key-1');
      expect(request.json['grant_type'], 'refresh_token');
      expect(request.json['refresh_token'], 'rt-1');
      expect(request.json.containsKey('client_secret'), isFalse);
    });

    test('账号资料请求带上 Bearer', () async {
      server.reply(
        'GET',
        '/me',
        FakeResponse.ok({
          'id': 7,
          'username': 'builder',
          'verification': {'phone': true},
        }),
      );

      final account = await MdtbbsAccountApi.me(accessToken: 'at-9');

      expect(account.username, 'builder');
      expect(account.phoneVerified, isTrue);
      expect(
        server.requestsTo('/me').single.header('authorization'),
        'Bearer at-9',
      );
    });
  });

  group('错误映射', () {
    test('论坛信封错误：code / request_id / details 都带出来', () async {
      server.reply(
        'GET',
        '/me',
        FakeResponse.error(
          403,
          'PHONE_NOT_VERIFIED',
          message: '请先验证手机号后再继续操作',
          details: [
            {
              'requiredScopes': ['game_content.saves.write'],
            },
          ],
        ),
      );

      await expectLater(
        MdtbbsAccountApi.me(accessToken: 'at'),
        throwsA(
          isA<MdtbbsException>()
              .having((e) => e.statusCode, 'statusCode', 403)
              .having((e) => e.code, 'code', 'PHONE_NOT_VERIFIED')
              .having((e) => e.requestId, 'requestId', 'req_test')
              .having((e) => e.details, 'details', isNotEmpty),
        ),
      );
    });

    test('MindAuth 的 OAuth 字符串错误码也能认（不是信封结构）', () async {
      server.reply(
        'POST',
        '/api/token',
        FakeResponse.oauthError(400, 'invalid_grant', '刷新凭证已失效'),
      );

      await expectLater(
        MdtbbsAccountApi.refresh(refreshToken: 'rt', idempotencyKey: 'k'),
        throwsA(
          isA<MdtbbsException>()
              .having((e) => e.code, 'code', 'invalid_grant')
              .having((e) => e.statusCode, 'statusCode', 400)
              .having((e) => e.message, 'message', contains('失效')),
        ),
      );
    });

    test('scope 不够时能识别 INSUFFICIENT_SCOPE', () async {
      server.reply(
        'GET',
        '/me',
        FakeResponse.error(
          403,
          'INSUFFICIENT_SCOPE',
          details: [
            {
              'requiredScopes': ['profile'],
            },
          ],
        ),
      );

      await expectLater(
        MdtbbsAccountApi.me(accessToken: 'at'),
        throwsA(
          isA<MdtbbsException>().having(
            (e) => e.isInsufficientScope,
            'isInsufficientScope',
            isTrue,
          ),
        ),
      );
    });
  });

  group('桌面回调服务', () {
    test('认 /oauth/callback：状态码 200、取回 code 与 state', () async {
      final loopback = await OAuthLoopbackServer.start(
        expectedState: 'state-1',
      );
      final client = HttpClient();

      // 浏览器会顺手要 favicon，那种不算回调
      final favicon = await client.getUrl(
        Uri.parse('http://127.0.0.1:${loopback.port}/favicon.ico'),
      );
      expect((await favicon.close()).statusCode, 404);

      final callback = await client.getUrl(
        Uri.parse(
          'http://127.0.0.1:${loopback.port}'
          '/oauth/callback?code=code-9&state=state-1',
        ),
      );
      final response = await callback.close();
      expect(response.statusCode, 200);
      await response.drain<void>();

      final result = await loopback.waitForCallback(
        timeout: const Duration(seconds: 5),
      );
      expect(result.isSuccess, isTrue);
      expect(result.code, 'code-9');
      expect(result.state, 'state-1');

      client.close();
    });

    test('state 不一致时拒绝，不把 code 交出去', () async {
      final loopback = await OAuthLoopbackServer.start(
        expectedState: 'state-1',
      );
      final client = HttpClient();

      final callback = await client.getUrl(
        Uri.parse(
          'http://127.0.0.1:${loopback.port}'
          '/oauth/callback?code=code-9&state=WRONG',
        ),
      );
      await (await callback.close()).drain<void>();

      final result = await loopback.waitForCallback(
        timeout: const Duration(seconds: 5),
      );
      expect(result.isSuccess, isFalse);
      expect(result.error, 'state_mismatch');
      expect(result.code, isNull);

      client.close();
    });

    test('浏览器带回 error 时按失败返回', () async {
      final loopback = await OAuthLoopbackServer.start(
        expectedState: 'state-1',
      );
      final client = HttpClient();

      final callback = await client.getUrl(
        Uri.parse(
          'http://127.0.0.1:${loopback.port}'
          '/oauth/callback?error=access_denied&error_description=%E7%94%A8%E6%88%B7%E6%8B%92%E7%BB%9D',
        ),
      );
      await (await callback.close()).drain<void>();

      final result = await loopback.waitForCallback(
        timeout: const Duration(seconds: 5),
      );
      expect(result.isSuccess, isFalse);
      expect(result.error, 'access_denied');

      client.close();
    });

    test('没人回调时超时返回，且不留下监听端口', () async {
      final loopback = await OAuthLoopbackServer.start(expectedState: 's');
      final port = loopback.port;

      final result = await loopback.waitForCallback(
        timeout: const Duration(milliseconds: 150),
      );
      expect(result.isSuccess, isFalse);
      expect(result.error, 'timeout');

      // 关了之后应当再也连不上
      final client = HttpClient();
      await expectLater(
        client
            .getUrl(Uri.parse('http://127.0.0.1:$port/oauth/callback?state=s'))
            .then((request) => request.close()),
        throwsA(isA<SocketException>()),
      );
      client.close();
    });

    test('回调地址只换端口：主机与 path 与登记值一致', () async {
      final loopback = await OAuthLoopbackServer.start(expectedState: 's');
      expect(
        loopback.redirectUri,
        'http://127.0.0.1:${loopback.port}/oauth/callback',
      );
      expect(
        MdtbbsConfig.registeredRedirectUri,
        'http://127.0.0.1:0/oauth/callback',
      );
      await loopback.close();
    });
  });
}
