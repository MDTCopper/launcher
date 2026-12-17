import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

/// 云存档清单：一个版本 tag 对应「它的资源 + 它的版本」，
/// 扫本地数据目录生成清单（纯本地、不联网）
void main() {
  late Directory root;
  late String dataDir;

  /// 版本开了隔离，数据就在 `<版本目录>/<tag>/data`
  late Mindustry version;

  setUp(() {
    root = Directory.systemTemp.createTempSync('cloud_manifest');
    version = fixtureVersion(root);
    dataDir = version.dataPath;
    expect(dataDir, startsWith(root.path), reason: '用例要落在临时目录里');
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  Future<CloudManifest> scan({
    String deviceName = '测试机',
    String? account,
    bool includeModBytes = false,
  }) => CloudManifest.scan(
    version: version,
    deviceName: deviceName,
    account: account,
    includeModBytes: includeModBytes,
  );

  test('清单带上游戏版本：tag / release / build / 隔离状态', () async {
    writeMsavFile(
      p.join(dataDir, 'saves', '我的图.msav'),
      msavMeta(mapname: '我的图', mods: '["obelisk:0.9.3"]'),
    );

    final manifest = await scan();

    expect(manifest.game.tag, 'v8 Build 160.5');
    expect(manifest.game.release, 'v160.5');
    expect(manifest.game.build, 8, reason: '大版本号，来自版本记录');
    expect(manifest.game.isBe, isFalse);
    expect(manifest.isIsolated, isTrue);
    expect(manifest.deviceName, '测试机');
  });

  test('存档 / 地图 / 蓝图分开归类；存档的「上一代备份」不进清单', () async {
    writeMsavFile(p.join(dataDir, 'saves', '0.msav'), msavMeta());
    writeMsavFile(
      p.join(dataDir, 'saves', '0.msav-backup.msav'),
      msavMeta(wave: 41, saved: 1758999996000),
    );
    writeMsavFile(
      p.join(dataDir, 'maps', '自定义图.msav'),
      msavMeta(mapname: '自定义图'),
    );
    File(p.join(dataDir, 'schematics', 'core.msch'))
      ..createSync(recursive: true)
      ..writeAsBytesSync(utf8.encode('不是真的蓝图，但清单也要收'));

    final manifest = await scan();

    final saves = manifest.files.where((f) => f.category == CloudCategory.save);
    final maps = manifest.files.where((f) => f.category == CloudCategory.map);
    final schematics = manifest.files.where(
      (f) => f.category == CloudCategory.schematic,
    );

    expect(saves.map((f) => f.name), ['0.msav'], reason: '备份不算第二份存档');
    expect(maps.map((f) => f.name), ['自定义图.msav']);
    expect(schematics.map((f) => f.name), ['core.msch']);
    expect(schematics.first.meta, isNull, reason: '认不出的文件也进清单，只是没 meta');
    expect(schematics.first.sha256, hasLength(64));
  });

  test('存档 meta：能读出地图名、波次、游玩时长与用到的模组', () async {
    writeMsavFile(
      p.join(dataDir, 'saves', '0.msav'),
      msavMeta(mods: '["copper-copper-core:0.1.2","obelisk:0.9.3"]'),
    );

    final save = (await scan()).files.single;

    expect(save.mapSave?.name, 'Ancient Caldera');
    expect(save.mapSave?.wave, 42);
    expect(save.mapSave?.playtime, 7993185);
    expect(save.mapSave?.mods, ['copper-copper-core:0.1.2', 'obelisk:0.9.3']);
    expect(save.savedAt?.millisecondsSinceEpoch, 1759000000000);
  });

  test('模组：解析出内部名与版本、带上启用状态；loader 核心不进清单', () async {
    writeModFile(p.join(dataDir, 'mods', 'obelisk.jar'), 'Obelisk', '0.9.3');
    writeModFile(
      p.join(dataDir, 'copper', 'mods', 'copper-core.jar'),
      'Copper Core',
      '0.1.2',
    );
    writeModFile(
      p.join(dataDir, 'copper', 'mods', 'new-horizon.jar'),
      'New Horizon',
      '2.2.2',
    );
    writeSettingsBin(p.join(dataDir, 'settings.bin'), {
      'mod-obelisk-enabled': false,
      'mod-new-horizon-enabled': true,
      'locale': 'zh_CN',
    });

    final manifest = await scan();

    expect(manifest.mods.map((m) => m.fileName), [
      'obelisk.jar',
      'new-horizon.jar',
    ]);
    final obelisk = manifest.mods.first;
    expect(obelisk.internalName, 'obelisk');
    expect(obelisk.version, '0.9.3');
    expect(obelisk.enabled, isFalse, reason: '启用状态要跟着包走');
    expect(obelisk.isCopper, isFalse);
    expect(manifest.mods.last.isCopper, isTrue);
    expect(manifest.modStates['new-horizon'], isTrue);
  });

  test('配额算法：模组默认只记清单，勾了才把字节算进去', () async {
    writeMsavFile(p.join(dataDir, 'saves', '0.msav'), msavMeta(mapname: 'x'));
    writeModFile(p.join(dataDir, 'mods', 'big.jar'), 'Big Mod', '1.0.0');

    final light = await scan();
    final heavy = await scan(includeModBytes: true);

    expect(light.includedModBytes, isEmpty);
    expect(heavy.includedModBytes, hasLength(1));
    expect(light.totalIncludedBytes, lessThan(heavy.totalIncludedBytes));
    expect(
      heavy.totalIncludedBytes - light.totalIncludedBytes,
      heavy.includedModBytes.first.size,
    );
  });

  test('模组启用状态：settings.bin 里有个 `mod-enabled` 坏键也不该拖垮整份读取', () async {
    writeModFile(p.join(dataDir, 'mods', 'obelisk.jar'), 'Obelisk', '0.9.3');
    writeSettingsBin(p.join(dataDir, 'settings.bin'), {
      // 键名恰好把 `mod-` 与 `-enabled` 一起吃掉：取内部名会越界
      'mod-enabled': true,
      'mod-obelisk-enabled': false,
    });

    final manifest = await scan();

    expect(manifest.modStates, {'obelisk': false}, reason: '坏键只该被跳过');
    expect(manifest.mods.single.enabled, isFalse);
  });

  test('清单能落成 JSON 再读回来（容器里的 copper-save.json）', () async {
    writeMsavFile(p.join(dataDir, 'saves', '0.msav'), msavMeta());
    writeModFile(p.join(dataDir, 'mods', 'obelisk.jar'), 'Obelisk', '0.9.3');
    writeSettingsBin(p.join(dataDir, 'settings.bin'), {
      'mod-obelisk-enabled': true,
    });

    final manifest = await scan(account: 'rainfall');
    final restored = CloudManifest.fromJson(
      jsonDecode(jsonEncode(manifest.toJson())) as Map<String, dynamic>,
    );

    expect(restored.game.release, manifest.game.release);
    expect(restored.game.build, manifest.game.build);
    expect(restored.deviceName, '测试机');
    expect(restored.account, 'rainfall');
    expect(
      restored.files.map((f) => f.name),
      manifest.files.map((f) => f.name),
    );
    expect(restored.mods.first.internalName, 'obelisk');
    expect(restored.mods.first.enabled, isTrue);
    expect(restored.modStates, manifest.modStates);
    expect(restored.totalIncludedBytes, manifest.totalIncludedBytes);
  });
}
