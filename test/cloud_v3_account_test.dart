import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

/// 账号作用域 + owner 锁：换账号不能继承开关、不能直接解绑别人的绑定
void main() {
  late Directory root;
  late Mindustry version;

  setUp(() {
    root = Directory.systemTemp.createTempSync('cloud_v3_account');
    CloudSaveService.directoryOverride = root.path;
    CloudSaveService.accountOverride = 'account-a';
    version = fixtureVersion(root);
  });

  tearDown(() {
    CloudSaveService.accountOverride = null;
    CloudSaveService.directoryOverride = null;
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('开关按账号存：A 打开，B 默认关', () async {
    await CloudSaveService.setGlobalEnabled(true);
    expect(await CloudSaveService.setEnabled(version, true), isTrue);
    expect(CloudSaveService.isEnabled(version), isTrue);

    CloudSaveService.accountOverride = 'account-b';
    expect(CloudSaveService.globallyEnabled, isFalse);
    expect(CloudSaveService.isEnabled(version), isFalse);

    CloudSaveService.accountOverride = 'account-a';
    expect(CloudSaveService.isEnabled(version), isTrue);
  });

  test('绑定：写本地 profile 与 owner；解绑只清本地', () async {
    await CloudSaveService.bindSlot(version, 'slot-new');
    final state = CloudSaveService.localState(version);
    expect(state?.slotId, 'slot-new');
    expect(state?.signature, 'slot:slot-new');
    expect(CloudSaveService.ownerOf(version), 'account-a');
    expect(
      CloudSaveService.profileIdBoundToSlot('slot-new'),
      CloudSaveService.profileIdOf(version),
    );

    await CloudSaveService.unbind(version);
    expect(CloudSaveService.localState(version), isNull);
    expect(CloudSaveService.ownerOf(version), isNull);

    await CloudSaveService.bindSlot(version, 'slot-lost');
    await CloudSaveService.discardProfileBinding(
      CloudSaveService.profileIdOf(version),
    );
    expect(CloudSaveService.localState(version), isNull);
    expect(CloudSaveService.profileIdBoundToSlot('slot-lost'), isNull);
  });

  test('owner 锁：B 不能解绑 A 的绑定；takeover 后才归 B', () async {
    await CloudSaveService.setGlobalEnabled(true);
    final profile = CloudSaveService.profileIdOf(version);
    final store = CloudBindingStore()
      ..putState(
        'account-a',
        profile,
        CloudSyncState(
          slotId: 'slot-a',
          cloudSignature: 'slot:slot-a',
          profileKind: 'instance',
          boundTag: version.tag,
          baseline: true,
          files: const {'settings.bin': 'a'},
        ),
      )
      ..setOwner(profile, 'account-a');
    store.save(p.join(root.path, CloudSaveService.bindingFileName));

    CloudSaveService.accountOverride = 'account-b';
    expect(CloudSaveService.isLocked(version), isTrue);
    await expectLater(
      CloudSaveService.unbind(version),
      throwsA(isA<CloudProfileLockedException>()),
    );

    await CloudSaveService.takeover(version);
    expect(CloudSaveService.isLocked(version), isFalse);
    expect(
      CloudSaveService.localState(version)?.slotId,
      isNull,
      reason: 'B 没有自己的绑定；A 的绑定保留为 dormant',
    );
  });
}
