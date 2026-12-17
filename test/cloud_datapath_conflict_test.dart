import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_client.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

/// 数据目录身份：default / instance / external 三种 profile，
/// 同一份目录不许被两个版本同时绑（owner 锁按 profile 算，等于分家）
void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('cloud_datapath');
    CloudSaveService.directoryOverride = root.path;
    CloudSaveService.accountOverride = 'account-a';
  });

  tearDown(() {
    CloudSaveService.accountOverride = null;
    CloudSaveService.directoryOverride = null;
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  Mindustry externalVersion() {
    final dir = Directory(p.join(root.path, 'steam-data'))
      ..createSync(recursive: true);
    return Mindustry(
      id: 'steam-160.5',
      tag: 'v8 Build 160.5',
      release: 'v160.5',
      path: root.path,
      jarPath: p.join(root.path, 'mindustry-v160.5.jar'),
      launcher: LauncherType.mindustry,
      isBe: false,
      isolation: false,
      externalDataPath: dir.path,
      addTime: DateTime(2026, 10, 1),
      versionNumber: 8,
    );
  }

  /// 同一个 tag 又装了一次（重新导入目录 / 多出来的记录）：foldPath 相同 ⇒ 数据目录相同
  Mindustry duplicateOf(Mindustry version, String id) => Mindustry(
    id: id,
    tag: version.tag,
    release: version.release,
    path: version.path,
    jarPath: version.jarPath,
    launcher: version.launcher,
    isBe: version.isBe,
    isolation: version.isolation,
    addTime: version.addTime,
    versionNumber: version.versionNumber,
  );

  test('数据目录身份：默认 / 隔离实例 / 外置目录三种 profile', () {
    final defaultVersion = fixtureVersion(root, isolation: false);
    final instance = fixtureVersion(root, tag: 'v8 Build 160.5 (ob)');
    final external = externalVersion();

    expect(CloudSaveService.profileIdOf(defaultVersion), 'default');
    expect(CloudSaveService.profileKindOf('default'), 'default');

    expect(CloudSaveService.profileIdOf(instance), startsWith('instance:'));
    expect(
      CloudSaveService.profileKindOf(CloudSaveService.profileIdOf(instance)),
      'instance',
    );

    expect(CloudSaveService.profileIdOf(external), startsWith('external:'));
    expect(
      CloudSaveService.profileKindOf(CloudSaveService.profileIdOf(external)),
      'external',
    );
  });

  test('同一份数据目录的另一个 profile 会被找出来', () async {
    final first = fixtureVersion(root, tag: 'v8 Build 160.5');
    final second = duplicateOf(first, 'imported-copy');
    await CloudSaveService.bindSlot(first, 'slot-1');

    final conflict = CloudSaveService.conflictingProfileOf(
      'account-a',
      CloudSaveService.profileIdOf(second),
      second.dataPath,
    );
    expect(conflict, CloudSaveService.profileIdOf(first));

    // 自己不算冲突
    expect(
      CloudSaveService.conflictingProfileOf(
        'account-a',
        CloudSaveService.profileIdOf(first),
        first.dataPath,
      ),
      isNull,
    );
  });

  test('绑定前拦截：同一份数据目录不许绑两次；换一份目录就没事', () async {
    final first = fixtureVersion(root, tag: 'v8 Build 160.5');
    await CloudSaveService.bindSlot(first, 'slot-1');

    final second = duplicateOf(first, 'imported-copy');
    await expectLater(
      CloudSaveService.bindSlot(second, 'slot-2'),
      throwsA(
        isA<MdtbbsException>().having(
          (error) => error.message,
          'message',
          contains('已经被另一个版本'),
        ),
      ),
    );
    expect(CloudSaveService.localState(second), isNull);

    final other = fixtureVersion(
      root,
      tag: 'v8 Build 159.7',
      release: 'v159.7',
    );
    await CloudSaveService.bindSlot(other, 'slot-3');
    expect(CloudSaveService.localState(other)?.slotId, 'slot-3');
  });

  test('默认存档槽位按整段判定，不会被实例槽位混过去', () {
    expect(
      CloudSaveService.isDefaultSlotName('DESKTOP-1 · 默认存档 #abcd1234'),
      isTrue,
    );
    expect(
      CloudSaveService.isDefaultSlotName('DESKTOP-1 · v160.5 #abcd1234'),
      isFalse,
    );
    expect(
      CloudSaveService.boundTagOfSlotName('DESKTOP-1 · 默认存档 #abcd1234'),
      isNull,
    );
    expect(
      CloudSaveService.boundTagOfSlotName('DESKTOP-1 · v160.5 #abcd1234'),
      isNull,
      reason: '两段只是「设备 · 发布号」，没有 boundTag',
    );
    expect(
      CloudSaveService.boundTagOfSlotName(
        'DESKTOP-1 · v160.5 · 我的存档 #abcd1234',
      ),
      '我的存档',
    );
  });
}
