import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_account_api.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_client.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_config.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mdtbbs_fixtures.dart';

/// 有状态轮换服务端的自检：阶段 0 的基线行为都钉在这里
void main() {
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

  test('旧 refresh token 用过即作废，换 key 再刷按 invalid_grant 拒掉', () async {
    final rotation = server.enableRefreshRotation(initialTokens: ['rt-1']);

    final first = await MdtbbsAccountApi.refresh(
      refreshToken: 'rt-1',
      idempotencyKey: 'key-1',
    );
    expect(first.refreshToken, 'rt-rotated-1');
    expect(rotation.usedTokens, {'rt-1'});
    expect(rotation.validTokens, {'rt-rotated-1'});

    await expectLater(
      MdtbbsAccountApi.refresh(refreshToken: 'rt-1', idempotencyKey: 'key-2'),
      throwsA(
        isA<MdtbbsException>().having((e) => e.code, 'code', 'invalid_grant'),
      ),
    );
    expect(
      rotation.validTokens,
      {'rt-rotated-1'},
      reason: '只拒这一次，新发出去的那份还要能用',
    );
    expect(rotation.rotationCount, 1);
  });

  test('同一个 Idempotency-Key 重试：回放首次结果，不产生第二次轮换', () async {
    final rotation = server.enableRefreshRotation(initialTokens: ['rt-1']);

    final first = await MdtbbsAccountApi.refresh(
      refreshToken: 'rt-1',
      idempotencyKey: 'key-1',
    );
    final retry = await MdtbbsAccountApi.refresh(
      refreshToken: 'rt-1',
      idempotencyKey: 'key-1',
    );

    expect(retry.accessToken, first.accessToken);
    expect(retry.refreshToken, first.refreshToken);
    expect(rotation.rotationCount, 1);
    expect(server.requestsTo('/api/token'), hasLength(2));
  });

  test('配置为撤销全族：换 key 用旧 token 会让新 token 一起失效', () async {
    final rotation = server.enableRefreshRotation(
      initialTokens: ['rt-1'],
      oldTokenPolicy: FakeOldTokenPolicy.revokeFamily,
    );

    await MdtbbsAccountApi.refresh(
      refreshToken: 'rt-1',
      idempotencyKey: 'key-1',
    );
    await expectLater(
      MdtbbsAccountApi.refresh(refreshToken: 'rt-1', idempotencyKey: 'key-2'),
      throwsA(
        isA<MdtbbsException>().having((e) => e.code, 'code', 'invalid_grant'),
      ),
    );

    expect(rotation.familyRevoked, isTrue);
    expect(rotation.validTokens, isEmpty);
    await expectLater(
      MdtbbsAccountApi.refresh(
        refreshToken: 'rt-rotated-1',
        idempotencyKey: 'key-3',
      ),
      throwsA(
        isA<MdtbbsException>().having((e) => e.code, 'code', 'invalid_grant'),
      ),
    );
  });
}
