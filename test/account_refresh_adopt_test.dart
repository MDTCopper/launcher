import 'dart:io';

import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_config.dart';
import 'package:copper_launcher/domain/account/account_manager.dart';
import 'package:copper_launcher/domain/account/account_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mdtbbs_fixtures.dart';

/// 另一个进程在刷新期间换掉了盘上的 refresh token：
/// 本进程不能 `return refresh()` 自己等自己
void main() {
  late FakeMdtbbsServer server;
  late Directory tempDir;

  setUpAll(setUpMdtbbsEnvironment);

  setUp(() async {
    server = await FakeMdtbbsServer.start();
    tempDir = Directory.systemTemp.createTempSync('copper_refresh_adopt');
    MdtbbsConfig.apiBaseOverride = server.apiBase;
    MdtbbsConfig.issuerOverride = server.issuer;
    MdtbbsConfig.clientIdOverride = 'cid-test';
    AccountStore.directoryOverride = tempDir.path;
  });

  tearDown(() async {
    MdtbbsConfig.resetEndpoints();
    AccountStore.directoryOverride = null;
    await server.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('invalid_grant 时换用盘上那份重试：不死锁并最终成功', () async {
    AccountStore.save(
      const StoredAccount(clientId: 'cid-test', refreshToken: 'rt-dead'),
    );
    await AccountManager.instance.restore();

    var calls = 0;
    server.on('POST', '/api/token', (request) {
      calls++;
      if (calls == 1) {
        // 另一个进程此刻把盘上的凭证换掉了
        // 对方是刚轮换完的凭证持有者，落盘必须带 tokenOwner
        AccountStore.save(
          const StoredAccount(
            clientId: 'cid-test',
            subject: 'sub-1',
            username: 'builder',
            refreshToken: 'rt-adopted',
          ),
          tokenOwner: true,
        );
        return FakeResponse.oauthError(
          401,
          'invalid_grant',
          '无效或已过期的 refresh_token',
        );
      }
      expect(request.json['refresh_token'], 'rt-adopted');
      return FakeResponse(200, {
        'access_token': 'at-adopted',
        'refresh_token': 'rt-adopted-next',
        'expires_in': 3600,
      });
    });

    // 旧实现在这里会卡死：timeout 把自等待变成显式失败
    final ok = await AccountManager.instance.refresh().timeout(
      const Duration(seconds: 5),
    );

    expect(ok, isTrue);
    expect(calls, 2);
    expect(AccountStore.load()!.refreshToken, 'rt-adopted-next');
  });

  test('换过盘上凭证还是被拒：只再试一次，不替另一个进程登出', () async {
    AccountStore.save(
      const StoredAccount(clientId: 'cid-test', refreshToken: 'rt-dead'),
    );
    await AccountManager.instance.restore();

    var calls = 0;
    server.on('POST', '/api/token', (_) {
      calls++;
      // 每次都装作另一个进程又换了一份新的
      AccountStore.save(
        StoredAccount(
          clientId: 'cid-test',
          subject: 'sub-1',
          username: 'builder',
          refreshToken: 'rt-other-$calls',
        ),
        tokenOwner: true,
      );
      return FakeResponse.oauthError(
        401,
        'invalid_grant',
        '无效或已过期的 refresh_token',
      );
    });

    final ok = await AccountManager.instance.refresh().timeout(
      const Duration(seconds: 5),
    );

    expect(ok, isFalse);
    expect(calls, 2, reason: '换成盘上凭证只再试一次');
    expect(AccountManager.instance.isLoggedIn, isTrue);
  });
}
