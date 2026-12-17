import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/version_variant.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('variant_inherit_test');
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  ///隔离版本的数据目录 = `<版本目录>/data`，用例直接拿两套目录当源与目标
  Mindustry makeVersion({required String id, required String path}) => Mindustry(
    id: id,
    tag: id,
    release: 'v160.4',
    path: path,
    jarPath: p.join(path, 'mindustry.jar'),
    launcher: LauncherType.copper,
    isBe: false,
    isolation: true,
    addTime: DateTime(2026, 9, 19),
    versionNumber: 8,
  );

  Future<void> writeFile(String path, String content) async {
    await File(path).create(recursive: true);
    await File(path).writeAsString(content);
  }

  test('拷类数据（存档）：源保留、目标多一份', () async {
    final source = makeVersion(id: 'source', path: p.join(root.path, 'a'));
    final target = makeVersion(id: 'target', path: p.join(root.path, 'b'));
    final sourceSave = p.join(source.dataPath, 'saves', 'game.msav');
    await writeFile(sourceSave, 'save');

    final count = await inheritVersionData(
      source,
      target,
      VersionDataKind.saves,
    );

    expect(count, 1);
    expect(await File(sourceSave).exists(), isTrue, reason: '拷：源数据留着');
    expect(
      await File(p.join(target.dataPath, 'saves', 'game.msav')).exists(),
      isTrue,
    );
  });

  test('拷类数据（Copper 模组）：源保留、目标多一份', () async {
    final source = makeVersion(id: 'source', path: p.join(root.path, 'a'));
    final target = makeVersion(id: 'target', path: p.join(root.path, 'b'));
    final sourceMod = p.join(source.dataPath, 'copper', 'mods', 'some-mod.jar');
    await writeFile(sourceMod, 'mod');

    final count = await inheritVersionData(
      source,
      target,
      VersionDataKind.copperMods,
    );

    expect(count, 1);
    expect(
      await File(sourceMod).exists(),
      isTrue,
      reason: 'Copper 模组是继承（拷）不是搬：loader 版本可以换，源版本的模组要留着',
    );
    expect(
      await File(
        p.join(target.dataPath, 'copper', 'mods', 'some-mod.jar'),
      ).exists(),
      isTrue,
    );
  });

  test('Copper 模组的继承路径在 copper/mods 下（不是原版 mods）', () {
    final version = makeVersion(id: 'v', path: p.join(root.path, 'a'));

    expect(
      VersionDataKind.copperMods.pathIn(version.dataPath),
      p.join(version.dataPath, 'copper', 'mods'),
    );
    expect(VersionDataKind.mods.pathIn(version.dataPath), version.modsPath);
  });
}
