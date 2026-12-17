import 'dart:io';

import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_config.dart';
import 'package:copper_launcher/domain/account/account_manager.dart';
import 'package:copper_launcher/domain/account/account_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mdtbbs_fixtures.dart';

/// 无界面进程没人调 restore()：第一次问登录态时要自己读盘
void main() {
  late FakeMdtbbsServer server;
  late Directory tempDir;

  setUpAll(setUpMdtbbsEnvironment);

  setUp(() async {
    server = await FakeMdtbbsServer.start();
    tempDir = Directory.systemTemp.createTempSync('copper_account_lazy');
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

  test('没 restore 过也能读到盘上的登录态', () async {
    AccountStore.save(
      const StoredAccount(
        clientId: 'cid-test',
        subject: 'sub-1',
        refreshToken: 'rt-1',
      ),
      tokenOwner: true,
    );

    // 模拟无界面进程：直接问登录态，没有 restore()
    expect(AccountManager.instance.isLoggedIn, isTrue);
    expect(AccountManager.instance.subject, 'sub-1');
  });
}
