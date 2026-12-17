import 'dart:io';

import 'package:copper_launcher/domain/cloud/cloud_binding_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('cloud_v3_binding');
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('v3 按账号 + localProfileId 存取，owners 是机器级归属', () {
    final path = p.join(root.path, CloudSaveServiceBindingFile.name);
    final store = CloudBindingStore();
    store.putState(
      '91',
      'default',
      const CloudSyncState(
        slotId: 'slot-default',
        cloudSignature: 'slot:slot-default',
        profileKind: 'default',
        boundTag: null,
        baseline: false,
      ),
    );
    store.putState(
      '91',
      'instance:new-horizon',
      const CloudSyncState(
        slotId: 'slot-instance',
        cloudSignature: 'slot:slot-instance',
        boundTag: 'new horizon',
        baseline: true,
        files: {'settings.bin': 'abc'},
      ),
    );
    store.setOwner('default', '91');
    store.setOwner('instance:new-horizon', '91');
    store.save(path);

    final loaded = CloudBindingStore.load(path);
    expect(loaded.ownerOf('default'), '91');
    expect(loaded.stateOf('91', 'default')?.isDefault, isTrue);
    expect(loaded.stateOf('91', 'default')?.boundTag, isNull);
    expect(
      loaded.stateOf('91', 'instance:new-horizon')?.boundTag,
      'new horizon',
    );
    expect(loaded.stateOf('91', 'instance:new-horizon')?.hasBaseline, isTrue);
    expect(loaded.stateOf('92', 'default'), isNull);
  });

  test('localProfileId：隔离用实例 id，默认用 default，外置用路径哈希', () {
    final isolated = fixtureVersion(root, tag: 'new horizon');
    final normal = fixtureVersion(root, isolation: false);
    expect(localProfileIdOf(isolated), 'instance:new horizon');
    expect(localProfileIdOf(normal), 'default');
  });

  test('云签名由槽位派生，不随机；短码稳定', () {
    final signature = cloudSignatureForSlot('slot-1');
    expect(signature, 'slot:slot-1');
    expect(cloudSignatureShort(signature), cloudSignatureShort(signature));
    expect(cloudSignatureShort(signature), hasLength(8));
  });

  test('旧 v2 文件直接忽略，不做迁移', () {
    final path = p.join(root.path, CloudSaveServiceBindingFile.name);
    File(path).writeAsStringSync(
      '{"version":2,"slots":{"C:\\\\x":{"slot_id":"old-slot"}}}',
    );
    final loaded = CloudBindingStore.load(path);
    expect(loaded.owners, isEmpty);
    expect(loaded.accounts, isEmpty);
  });
}

/// 绑定文件名与 service 保持一致；单独抽出来避免测试依赖 service 的私有路径
class CloudSaveServiceBindingFile {
  static const name = 'mdtbbs_cloud_slots.json';
}
