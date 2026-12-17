import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_account_api.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_client.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_config.dart';
import 'package:copper_launcher/domain/account/account_manager.dart';
import 'package:copper_launcher/domain/account/account_store.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'mdtbbs_fixtures.dart';

void main() {
  late FakeMdtbbsServer server;
  late Directory tempDir;

  setUpAll(setUpMdtbbsEnvironment);

  setUp(() async {
    server = await FakeMdtbbsServer.start();
    tempDir = Directory.systemTemp.createTempSync('copper_account_test');
    MdtbbsConfig.apiBaseOverride = server.apiBase;
    MdtbbsConfig.issuerOverride = server.issuer;
    MdtbbsConfig.clientIdOverride = 'cid-test';
    AccountStore.directoryOverride = tempDir.path;
    CloudSaveService.directoryOverride = tempDir.path;
    CloudSaveService.accountOverride = 'test-account';
  });

  tearDown(() async {
    MdtbbsConfig.resetEndpoints();
    AccountStore.directoryOverride = null;
    CloudSaveService.directoryOverride = null;
    CloudSaveService.accountOverride = null;
    await server.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  group('账号态落盘', () {
    test('存了能读回来，未决刷新的三件套也留着', () {
      final at = DateTime.now();
      AccountStore.save(
        StoredAccount(
          clientId: 'cid-test',
          subject: 'sub-1',
          username: 'builder',
          refreshToken: 'rt-1',
          pendingRefreshKey: 'key-1',
          pendingRefreshToken: 'rt-0',
          pendingRefreshAt: at,
        ),
      );

      final loaded = AccountStore.load()!;
      expect(loaded.clientId, 'cid-test');
      expect(loaded.subject, 'sub-1');
      expect(loaded.username, 'builder');
      expect(loaded.refreshToken, 'rt-1');
      expect(loaded.pendingRefreshKey, 'key-1');
      expect(loaded.pendingRefreshToken, 'rt-0');
      expect(loaded.hasPendingRefresh, isTrue);
      expect(loaded.isLoggedIn, isTrue);
    });

    test('access token 与账号资料也落盘（启动时省一次刷新、头像先显示）', () {
      final expiresAt = DateTime.now().add(const Duration(minutes: 10));
      AccountStore.save(
        StoredAccount(
          clientId: 'cid-test',
          subject: 'sub-1',
          username: 'builder',
          refreshToken: 'rt-1',
          accessToken: 'at-cached',
          accessTokenExpiresAt: expiresAt,
          avatar: '/uploads/avatars/123-builder.jpg',
          phoneVerified: true,
        ),
      );

      final loaded = AccountStore.load()!;
      expect(loaded.accessToken, 'at-cached');
      expect(
        loaded.accessTokenExpiresAt!.difference(expiresAt).inMilliseconds.abs(),
        lessThan(1000),
      );
      expect(loaded.avatar, '/uploads/avatars/123-builder.jpg');
      expect(loaded.phoneVerified, isTrue);
    });

    test('恢复账号时直接用盘上的 access token，不打刷新请求', () async {
      AccountStore.save(
        StoredAccount(
          clientId: 'cid-test',
          subject: 'sub-1',
          username: 'builder',
          refreshToken: 'rt-1',
          accessToken: 'at-cached',
          accessTokenExpiresAt: DateTime.now().add(
            const Duration(minutes: 10),
          ),
          avatar: '/uploads/avatars/123-builder.jpg',
          phoneVerified: true,
        ),
      );

      await AccountManager.instance.restore();

      // 快照里立刻就有用户名 / 头像 / 验证态：不用等 /me
      final snapshot = AccountManager.instance.snapshot.value;
      expect(snapshot.loggedIn, isTrue);
      expect(snapshot.username, 'builder');
      expect(snapshot.avatarUrl, '/uploads/avatars/123-builder.jpg');
      expect(snapshot.phoneVerified, isTrue);
      expect(await AccountManager.instance.ensureAccessToken(), 'at-cached');
      expect(
        server.requestsTo('/me'),
        isEmpty,
        reason: '缓存的 access token 没过期就不该再刷新',
      );
    });

    test('六十四个十六进制的 refresh token 能原样存回（曾被误判成密文丢掉）', () {
      // 危险点：64 位十六进制**恰好是合法 base64**、解出 48 字节、48 % 16 == 0
      // ⇒ TokenEncryptor.isEncrypted 那个「base64 可解 + 长度是 16 的倍数」的
      // 判据必然命中，明文会被当成「解不开的密文」直接丢弃、登录态每次都没了。
      // 所以账号态自己记「这一份加没加密」，不靠猜
      const hexToken =
          'df563eee0123456789abcdef0123456789abcdef0123456789abcdefa929a611';
      expect(hexToken.length, 64);

      AccountStore.save(
        const StoredAccount(clientId: 'cid-test', refreshToken: hexToken),
      );

      final loaded = AccountStore.load()!;
      expect(loaded.refreshToken, hexToken);
      expect(loaded.isLoggedIn, isTrue);
    });

    test('clear 之后读不到', () {
      AccountStore.save(const StoredAccount(refreshToken: 'rt-1'));
      expect(AccountStore.load(), isNotNull);
      AccountStore.clear();
      expect(AccountStore.load(), isNull);
    });

    test('文件坏了按未登录处理，不抛', () {
      File(AccountStore.filePath).writeAsStringSync('{ 这不是 json');
      expect(AccountStore.load(), isNull);
    });

    test('未决刷新只在 10 分钟窗口内算新鲜', () {
      final now = DateTime.now();
      final fresh = StoredAccount(
        pendingRefreshKey: 'k',
        pendingRefreshToken: 't',
        pendingRefreshAt: now.subtract(const Duration(minutes: 9)),
      );
      final stale = StoredAccount(
        pendingRefreshKey: 'k',
        pendingRefreshToken: 't',
        pendingRefreshAt: now.subtract(const Duration(minutes: 11)),
      );
      expect(fresh.isPendingRefreshFresh(now), isTrue);
      expect(stale.isPendingRefreshFresh(now), isFalse);
    });
  });

  group('刷新的幂等行为', () {
    test('发请求前先把幂等键落盘；成功后换新 token 并清掉未决尝试', () async {
      AccountStore.save(
        const StoredAccount(clientId: 'cid-test', refreshToken: 'rt-1'),
      );
      server.reply(
        'POST',
        '/api/token',
        FakeResponse(200, {
          'access_token': 'at-2',
          'refresh_token': 'rt-2',
          'expires_in': 3600,
        }),
      );

      await AccountManager.instance.restore();
      final ok = await AccountManager.instance.refresh();

      expect(ok, isTrue);
      final request = server.requestsTo('/api/token').single;
      final key = request.header('idempotency-key');
      expect(key, isNotNull);
      expect(request.json['refresh_token'], 'rt-1');

      final saved = AccountStore.load()!;
      expect(saved.refreshToken, 'rt-2', reason: '刷新会轮换，必须存新的那份');
      expect(saved.pendingRefreshKey, isNull, reason: '成功后要清掉未决尝试');
      expect(saved.pendingRefreshAt, isNull);
      expect(key, isNot('rt-1'));
    });

    test('失败（结果未知）后重试：用原 refresh token + 同一个幂等键', () async {
      AccountStore.save(
        const StoredAccount(clientId: 'cid-test', refreshToken: 'rt-1'),
      );
      // 第一次 500（结果未知），第二次成功
      var calls = 0;
      server.on('POST', '/api/token', (request) {
        calls++;
        if (calls == 1) return FakeResponse.error(500, 'SERVER_ERROR');
        return FakeResponse(200, {
          'access_token': 'at-2',
          'refresh_token': 'rt-2',
          'expires_in': 3600,
        });
      });

      await AccountManager.instance.restore();
      expect(await AccountManager.instance.refresh(), isFalse);

      final firstAttempt = server.requestsTo('/api/token').first;
      final firstKey = firstAttempt.header('idempotency-key');
      expect(AccountStore.load()!.pendingRefreshKey, firstKey);

      expect(await AccountManager.instance.refresh(), isTrue);

      final secondAttempt = server.requestsTo('/api/token').last;
      expect(
        secondAttempt.header('idempotency-key'),
        firstKey,
        reason: '重试必须复用同一个 key，换 key 会被判重放',
      );
      expect(
        secondAttempt.json['refresh_token'],
        'rt-1',
        reason: '重试要用原来那个 refresh token，不是新生成的',
      );
    });

    test('invalid_grant 表示登录已失效：清掉本地账号态', () async {
      AccountStore.save(
        const StoredAccount(clientId: 'cid-test', refreshToken: 'rt-dead'),
      );
      server.reply(
        'POST',
        '/api/token',
        FakeResponse.oauthError(400, 'invalid_grant', '已失效'),
      );

      await AccountManager.instance.restore();
      expect(AccountManager.instance.isLoggedIn, isTrue);

      expect(await AccountManager.instance.refresh(), isFalse);
      expect(AccountManager.instance.isLoggedIn, isFalse);
      expect(AccountStore.load(), isNull, reason: '废掉的凭证不该留在盘上');
    });

    test('登录态先落盘再广播：监听者立刻要 token 也不会把登录态清掉', () async {
      // 与冷启动后点登录一样：已经 restore 过、盘上没有账号
      AccountStore.clear();
      await AccountManager.instance.restore();
      expect(AccountManager.instance.isLoggedIn, isFalse);

      final tokenFutures = <Future<String?>>[];
      void listener() {
        if (!AccountManager.instance.isLoggedIn) return;
        // 在线服务就是这样：账号态一变就立刻去拿 token
        tokenFutures.add(AccountManager.instance.ensureAccessToken());
      }

      AccountManager.instance.snapshot.addListener(listener);
      addTearDown(
        () => AccountManager.instance.snapshot.removeListener(listener),
      );

      await AccountManager.instance.commitLoginTokens(
        const StoredAccount(
          clientId: 'cid-test',
          refreshToken: 'rt-login',
          accessToken: 'at-login',
        ),
      );

      expect(
        AccountManager.instance.isLoggedIn,
        isTrue,
        reason: '不能因为监听者同步去对账就被判成「另一个进程清掉了」',
      );
      expect(AccountStore.load(), isNotNull, reason: '登录凭证要留在盘上');
      await Future.wait(tokenFutures);
      expect(
        AccountManager.instance.isLoggedIn,
        isTrue,
      );
    });

    test('本地时间判定 refresh token 已过期：直接登出，不打换 token', () async {
      AccountStore.save(
        StoredAccount(
          clientId: 'cid-test',
          refreshToken: 'rt-expired',
          refreshTokenExpiresAt: DateTime.now().subtract(
            const Duration(minutes: 1),
          ),
        ),
      );

      await AccountManager.instance.restore();

      expect(AccountManager.instance.isLoggedIn, isFalse);
      expect(AccountStore.load(), isNull);
      expect(
        server.requestsTo('/api/token'),
        isEmpty,
        reason: '本地就知道过期了，不该再白打一次网络',
      );
    });

    test('本地时间还没到期的 refresh token 照常去刷新', () async {
      AccountStore.save(
        StoredAccount(
          clientId: 'cid-test',
          refreshToken: 'rt-alive',
          refreshTokenExpiresAt: DateTime.now().add(const Duration(days: 3)),
          // 故意让 access token 过期，逼出刷新
          accessToken: 'at-old',
          accessTokenExpiresAt: DateTime.now().subtract(
            const Duration(minutes: 1),
          ),
        ),
      );
      server.reply(
        'POST',
        '/api/token',
        FakeResponse(200, {
          'access_token': 'at-new',
          'refresh_token': 'rt-new',
          'expires_in': 3600,
          'refresh_expires_in': 2592000,
        }),
      );

      await AccountManager.instance.restore();
      expect(await AccountManager.instance.ensureAccessToken(), 'at-new');
      expect(server.requestsTo('/api/token'), hasLength(1));

      final stored = AccountStore.load()!;
      expect(stored.refreshTokenExpiresAt, isNotNull);
      expect(
        stored.refreshTokenExpiresAt!.isAfter(
          DateTime.now().add(const Duration(days: 29)),
        ),
        isTrue,
        reason: '服务端给了 refresh_expires_in 就要记下来',
      );
      expect(stored.refreshTokenIssuedAt, isNotNull);
    });

    test('401 + invalid_grant：一样按登出处理，不留废凭证', () async {
      AccountStore.save(
        const StoredAccount(clientId: 'cid-test', refreshToken: 'rt-dead'),
      );
      server.reply(
        'POST',
        '/api/token',
        FakeResponse.oauthError(401, 'invalid_grant', '无效或已过期的 refresh_token'),
      );

      await AccountManager.instance.restore();
      expect(await AccountManager.instance.refresh(), isFalse);
      expect(AccountManager.instance.isLoggedIn, isFalse);
      expect(AccountStore.load(), isNull);
    });

    test('换 token 端点自己 401：不自愈、直接抛 invalid_grant', () async {
      server.reply(
        'POST',
        '/api/token',
        FakeResponse.oauthError(401, 'invalid_grant', '无效或已过期的 refresh_token'),
      );
      final originalHook = MdtbbsClient.renewToken;
      addTearDown(() => MdtbbsClient.renewToken = originalHook);
      var renewCalls = 0;
      MdtbbsClient.renewToken = () async {
        renewCalls++;
        return null;
      };

      MdtbbsClient.resetCsrfToken();
      final watch = Stopwatch()..start();
      await expectLater(
        MdtbbsAccountApi.refresh(
          refreshToken: 'rt-dead',
          idempotencyKey: 'key-401',
        ),
        throwsA(
          isA<MdtbbsException>().having(
            (error) => error.code,
            'code',
            'invalid_grant',
          ),
        ),
      );
      expect(
        renewCalls,
        0,
        reason: '认证端点回 401 时不能再回头调 refresh（会自己等自己）',
      );
      expect(
        watch.elapsedMilliseconds,
        lessThan(5000),
        reason: '不该卡十几秒',
      );
      expect(
        server.requestsTo('/capabilities'),
        isEmpty,
        reason: '换 token 是跨域写请求，不该为它先串 CSRF 的 GET',
      );
    });

    test('重启后仍在重试窗口内：接着用上次那个 key', () async {
      AccountStore.save(
        StoredAccount(
          clientId: 'cid-test',
          refreshToken: 'rt-1',
          pendingRefreshKey: 'key-from-before',
          pendingRefreshToken: 'rt-1',
          pendingRefreshAt: DateTime.now().subtract(const Duration(minutes: 2)),
        ),
      );
      server.reply(
        'POST',
        '/api/token',
        FakeResponse(200, {
          'access_token': 'at-3',
          'refresh_token': 'rt-3',
          'expires_in': 3600,
        }),
      );

      await AccountManager.instance.restore();
      expect(await AccountManager.instance.refresh(), isTrue);

      expect(
        server.requestsTo('/api/token').last.header('idempotency-key'),
        'key-from-before',
      );
    });

    test('client_id 换过就按未登录处理（那份 token 属于别的应用）', () async {
      AccountStore.save(
        const StoredAccount(clientId: 'cid-别的', refreshToken: 'rt-1'),
      );

      await AccountManager.instance.restore();

      expect(AccountManager.instance.isLoggedIn, isFalse);
      expect(AccountStore.load(), isNull);
    });

    test('ensureAccessToken 在没有登录时不发请求', () async {
      await AccountManager.instance.restore();
      expect(await AccountManager.instance.ensureAccessToken(), isNull);
      expect(server.requests, isEmpty);
    });
  });

  group('并发 / 跨进程 / 失效', () {
    test('刷新失败时不交出过期 token', () async {
      AccountStore.save(
        const StoredAccount(clientId: 'cid-test', refreshToken: 'rt-1'),
      );
      server.reply('POST', '/api/token', FakeResponse.error(500, 'SERVER_ERROR'));

      await AccountManager.instance.restore();
      expect(await AccountManager.instance.ensureAccessToken(), isNull);
    });

    test('并发取 token 只刷新一次', () async {
      AccountStore.save(
        const StoredAccount(clientId: 'cid-test', refreshToken: 'rt-1'),
      );
      server.reply(
        'POST',
        '/api/token',
        FakeResponse(200, {
          'access_token': 'at-1',
          'refresh_token': 'rt-2',
          'expires_in': 3600,
        }),
      );

      await AccountManager.instance.restore();
      final results = await Future.wait([
        AccountManager.instance.ensureAccessToken(),
        AccountManager.instance.ensureAccessToken(),
        AccountManager.instance.ensureAccessToken(),
      ]);

      expect(results, everyElement('at-1'));
      expect(server.requestsTo('/api/token'), hasLength(1), reason: '并发要单飞');
    });

    test('退出登录时还在飞的刷新，结果作废、不写回', () async {
      AccountStore.save(
        const StoredAccount(clientId: 'cid-test', refreshToken: 'rt-1'),
      );
      server.reply(
        'POST',
        '/api/token',
        FakeResponse(200, {
          'access_token': 'at-1',
          'refresh_token': 'rt-2',
          'expires_in': 3600,
        }),
      );
      server.reply('POST', '/api/token/revoke', FakeResponse.ok(null));

      await AccountManager.instance.restore();
      final refreshing = AccountManager.instance.refresh();
      await AccountManager.instance.logout();
      await refreshing;

      expect(AccountManager.instance.isLoggedIn, isFalse);
      expect(AccountStore.load(), isNull, reason: '退出后不能被在飞的刷新写回来');
    });

    test('另一个进程换了 refresh token：采用盘上的那份', () async {
      AccountStore.save(
        const StoredAccount(clientId: 'cid-test', refreshToken: 'rt-old'),
      );
      await AccountManager.instance.restore();

      // 模拟另一个进程轮换成功、把盘上的 token 换了（它是 token 所有者）
      AccountStore.save(
        const StoredAccount(clientId: 'cid-test', refreshToken: 'rt-new'),
        tokenOwner: true,
      );
      server.reply(
        'POST',
        '/api/token',
        FakeResponse(200, {
          'access_token': 'at-1',
          'refresh_token': 'rt-new-2',
          'expires_in': 3600,
        }),
      );

      expect(await AccountManager.instance.ensureAccessToken(), 'at-1');
      expect(
        server.requestsTo('/api/token').last.json['refresh_token'],
        'rt-new',
        reason: '别拿内存里的旧 token 去刷新（会被判重放）',
      );
    });

    test('两个 locked 交替写 lanlinkToken 与会话：两份都不丢', () async {
      AccountStore.save(
        const StoredAccount(clientId: 'cid-test', refreshToken: 'rt-1'),
      );

      final firstEntered = Completer<void>();
      final releaseFirst = Completer<void>();
      // 第一个写者拿到盘上初始值后停住，模拟它正在写、还没释放锁
      final first = AccountStore.locked((disk) async {
        firstEntered.complete();
        await releaseFirst.future;
        AccountStore.save(disk!.copyWith(lanlinkToken: 'll-1'));
      });
      await firstEntered.future;

      // 第二个写者这时只能等锁，进来时读到的必须是第一个写者写完的盘
      String? lanlinkSeenBySecond;
      final second = AccountStore.locked((disk) {
        lanlinkSeenBySecond = disk?.lanlinkToken;
        AccountStore.save(
          disk!.copyWith(
            multiplayerSession: const StoredMultiplayerSession(
              sessionId: 's-1',
            ),
          ),
        );
      });
      await Future<void>.delayed(const Duration(milliseconds: 100));
      releaseFirst.complete();
      await Future.wait([first, second]);

      expect(lanlinkSeenBySecond, 'll-1', reason: '后进锁的要看到前一个写者的结果');
      final loaded = AccountStore.load()!;
      expect(loaded.lanlinkToken, 'll-1');
      expect(loaded.multiplayerSession?.sessionId, 's-1');
      expect(loaded.refreshToken, 'rt-1');
    });

    test('密文解不开就按未登录处理，不留「已登录」假象', () {
      final file = File(p.join(tempDir.path, AccountStore.fileName));
      file.writeAsStringSync(
        jsonEncode({
          'clientId': 'cid-test',
          'subject': 'sub-1',
          'refreshToken': 'bm90LWEtcmVhbC1jaXBoZXI=',
          'refreshTokenEncrypted': true,
        }),
      );

      final loaded = AccountStore.load();
      expect(loaded?.isLoggedIn ?? false, isFalse);
      expect(loaded?.subject, 'sub-1', reason: '其它字段照留，只是登录态作废');
    });
  });


  test('登出前会跑收尾钩子（多人房间等先正常退掉）', () async {
    var called = 0;
    Future<void> hook() async => called++;
    AccountManager.registerBeforeLogout(hook);

    await AccountManager.instance.logout();

    expect(called, 1);
  });


  test('写回时若盘上凭证更新过，采用盘上那份（别把别的进程刷新的盖掉）', () {
    AccountStore.save(
      const StoredAccount(clientId: 'cid-test', refreshToken: 'rt-new'),
      tokenOwner: true,
    );

    // 普通调用方拿的是旧内存快照（rt-old）：只改自己那一项
    AccountStore.save(
      const StoredAccount(
        clientId: 'cid-test',
        refreshToken: 'rt-old',
        lanlinkToken: 'll-1',
      ),
    );

    final loaded = AccountStore.load()!;
    expect(loaded.refreshToken, 'rt-new', reason: '凭证要用盘上更新的那份');
    expect(loaded.lanlinkToken, 'll-1', reason: '自己要改的字段照改');
  });

  test('tokenOwner 写回时以自己的凭证为准（刷新 / 登录刚拿到）', () {
    AccountStore.save(
      const StoredAccount(clientId: 'cid-test', refreshToken: 'rt-old'),
      tokenOwner: true,
    );
    AccountStore.save(
      const StoredAccount(clientId: 'cid-test', refreshToken: 'rt-new'),
      tokenOwner: true,
    );

    expect(AccountStore.load()!.refreshToken, 'rt-new');
  });

  group('云槽位命名与绑定', () {
    test('槽位名是「设备名 · 游戏版本」，并截到 100 字符内', () {
      const game = CloudGameInfo(tag: 'v160.5', release: 'v160.5', build: 160);

      expect(
        CloudSaveService.slotNameFor(deviceName: 'DESKTOP-ABC', game: game),
        'DESKTOP-ABC · v160.5',
      );

      final long = CloudSaveService.slotNameFor(
        deviceName: 'X' * 200,
        game: game,
      );
      expect(long.length, 100, reason: '契约要求 name 不超过 100 字符');
    });

    test('删槽位会顺手清掉本地绑定', () async {
      final bindingFile = File(
        p.join(tempDir.path, CloudSaveService.bindingFileName),
      );
      bindingFile.writeAsStringSync(
        '{"version":3,"owners":{"default":"test-account","instance:other":"test-account"},'
        '"accounts":{"test-account":{"profiles":{'
        '"default":{"slot_id":"slot-1","cloud_signature":"slot:slot-1","profile_kind":"default","baseline":true},'
        '"instance:other":{"slot_id":"slot-2","cloud_signature":"slot:slot-2","profile_kind":"instance","bound_tag":"other","baseline":true}'
        '}}}}',
      );

      server.reply('DELETE', '/game-saves/slot-1', FakeResponse.ok(null));
      await CloudSaveService.deleteSlot(accessToken: 'at', slotId: 'slot-1');

      final saved = bindingFile.readAsStringSync();
      expect(saved, isNot(contains('slot-1')));
      expect(saved, contains('slot-2'), reason: '别的绑定不该被误删');
    });
  });

  group('启动提速：资料缓存', () {
    test('资料还新鲜：loadAccount 直接用缓存，不打 /me', () async {
      AccountStore.save(
        StoredAccount(
          clientId: 'cid-test',
          subject: 'subject-1',
          username: 'rainfall',
          avatar: '/uploads/avatars/1-rainfall.jpg',
          refreshToken: 'rt-1',
          profileFetchedAt: DateTime.now(),
        ),
      );

      await AccountManager.instance.restore();
      final account = await AccountManager.instance.loadAccount();

      expect(account.username, 'rainfall');
      expect(account.avatar, '/uploads/avatars/1-rainfall.jpg');
      expect(
        server.requestsTo('/me'),
        isEmpty,
        reason: '资料不到 24 小时，冷启动不该再等一趟 /me',
      );
    });

    test('资料超过 24 小时：先用缓存，后台补一次 /me', () async {
      AccountStore.save(
        StoredAccount(
          clientId: 'cid-test',
          subject: 'subject-1',
          username: 'old-name',
          refreshToken: 'rt-1',
          profileFetchedAt: DateTime.now().subtract(
            const Duration(hours: 25),
          ),
        ),
      );
      server.reply(
        'POST',
        '/api/token',
        FakeResponse(200, {
          'access_token': 'at-1',
          'refresh_token': 'rt-2',
          'expires_in': 3600,
        }),
      );
      server.reply(
        'GET',
        '/me',
        FakeResponse(200, {'sub': 'subject-1', 'username': 'new-name'}),
      );

      await AccountManager.instance.restore();
      final cached = await AccountManager.instance.loadAccount();
      expect(cached.username, 'old-name', reason: '首帧先给缓存');

      // 等后台补拉跑完（全量并行跑时事件循环更挤，给足 5 秒）
      for (var i = 0; i < 200 && server.requestsTo('/me').isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      expect(server.requestsTo('/me'), hasLength(1));
      for (var i = 0; i < 200; i++) {
        if (AccountManager.instance.snapshot.value.username == 'new-name') break;
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      expect(AccountManager.instance.snapshot.value.username, 'new-name');
    });
  });

  group('登录态是缓存的，不是每次进页面重来', () {
    test('ensureRestored 只在第一次读盘：之后再进来不清内存', () async {
      AccountStore.save(
        const StoredAccount(clientId: 'cid-test', refreshToken: 'rt-1'),
      );
      await AccountManager.instance.restore();
      expect(AccountManager.instance.isLoggedIn, isTrue);

      // 盘上被清掉（模拟别处写过盘）：ensureRestored 不该因此把内存也清空
      AccountStore.clear();
      await AccountManager.instance.ensureRestored();

      expect(AccountManager.instance.isLoggedIn, isTrue);
    });

    test('loadAccount 内存里有时不再打 /me', () async {
      AccountStore.save(
        const StoredAccount(clientId: 'cid-test', refreshToken: 'rt-1'),
      );
      server.reply(
        'POST',
        '/api/token',
        FakeResponse(200, {
          'access_token': 'at-1',
          'refresh_token': 'rt-2',
          'expires_in': 3600,
        }),
      );
      server.reply(
        'GET',
        '/me',
        FakeResponse(200, {'sub': 'subject-1', 'username': 'rainfall'}),
      );

      await AccountManager.instance.restore();
      final first = await AccountManager.instance.loadAccount();
      final second = await AccountManager.instance.loadAccount();

      expect(identical(first, second), isTrue);
      expect(server.requestsTo('/me'), hasLength(1));
    });
  });
}
