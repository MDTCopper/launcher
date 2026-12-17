import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/local_save_import.dart';
import 'package:copper_launcher/domain/version_variant.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

/// 本机存档一键导入：谁能用、覆盖语义、搬了哪几类
void main() {
  late Directory root;
  late String source;
  late String fold;

  setUp(() {
    root = Directory.systemTemp.createTempSync('local_save_import');
    source = p.join(root.path, 'shared', 'Mindustry');
    fold = p.join(root.path, 'versions', 'my');
    Directory(source).createSync(recursive: true);
    Directory(fold).createSync(recursive: true);
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  Mindustry makeVersion({
    bool isolation = true,
    bool steam = false,
    String? externalDataPath,
  }) => Mindustry(
    id: 'v',
    tag: 'v8 Build 160.5',
    release: 'v160.5',
    path: p.join(root.path, 'versions'),
    jarPath: p.join(fold, 'mindustry.jar'),
    launcher: LauncherType.mindustry,
    isBe: false,
    isolation: isolation,
    addTime: DateTime(2026, 10, 2),
    versionNumber: 8,
    steam: steam,
    externalDataPath: externalDataPath,
  );

  /// 本机那份：一份存档、一张地图、一个蓝图、两个模组（原版 + Copper 原生）、一份设置
  void seedSource() {
    writeMsavFile(p.join(source, 'saves', '0.msav'), msavMeta(mapname: '本机存档'));
    writeMsavFile(p.join(source, 'maps', 'a.msav'), msavMeta(mapname: '本机地图'));
    File(p.join(source, 'schematics', 'b.msch'))
      ..createSync(recursive: true)
      ..writeAsStringSync('本机蓝图');
    writeModFile(p.join(source, 'mods', 'x.jar'), 'X Mod', '1.0.0');
    writeModFile(
      p.join(source, 'copper', 'mods', 'core-extra.jar'),
      'Core Extra',
      '0.2.0',
    );
    writeSettingsBin(p.join(source, 'settings.bin'), {'locale': 'zh_CN'});
  }

  test('canImport：只有隔离版本能用；非隔离 / Steam / 绑外置目录都不行', () {
    expect(LocalSaveImport.canImport(makeVersion()), isTrue);
    expect(LocalSaveImport.canImport(makeVersion(isolation: false)), isFalse);
    expect(LocalSaveImport.canImport(makeVersion(steam: true)), isFalse);
    expect(
      LocalSaveImport.canImport(
        makeVersion(
          steam: true,
          externalDataPath: p.join(root.path, 'steam', 'saves'),
        ),
      ),
      isFalse,
    );
  });

  test('导入：存档 / 地图 / 蓝图 / 模组都搬过来，同名**直接覆盖**，游戏设置不碰', () async {
    seedSource();
    final version = makeVersion();
    // 目标版本里已经有旧的同名存档（内容不同）⇒ 必须被覆盖
    writeMsavFile(
      p.join(version.dataPath, 'saves', '0.msav'),
      msavMeta(mapname: '目标里旧的'),
    );

    final report = await LocalSaveImport.run(
      version: version,
      sourceDataPath: source,
    );

    expect(report, isNotNull);
    expect(report!.counts[VersionDataKind.saves], 1);
    expect(report.counts[VersionDataKind.maps], 1);
    expect(report.counts[VersionDataKind.schematics], 1);
    expect(report.counts[VersionDataKind.mods], 1, reason: '模组也一起搬');
    expect(
      report.counts[VersionDataKind.copperMods],
      1,
      reason: 'Copper 原生模组搬进 copper/mods',
    );
    expect(report.counts.containsKey(VersionDataKind.settings), isFalse);
    expect(report.total, 5);
    expect(report.bytes, greaterThan(0));
    expect(report.summary, contains('存档 1 项'));

    final imported = File(p.join(version.dataPath, 'saves', '0.msav'));
    expect(
      imported.readAsBytesSync(),
      File(p.join(source, 'saves', '0.msav')).readAsBytesSync(),
      reason: '覆盖成源文件的内容',
    );
    expect(
      File(p.join(version.dataPath, 'maps', 'a.msav')).existsSync(),
      isTrue,
    );
    expect(
      File(p.join(version.dataPath, 'schematics', 'b.msch')).readAsStringSync(),
      '本机蓝图',
    );
    expect(
      File(p.join(version.dataPath, 'mods', 'x.jar')).existsSync(),
      isTrue,
    );
    expect(
      File(
        p.join(version.dataPath, 'copper', 'mods', 'core-extra.jar'),
      ).existsSync(),
      isTrue,
    );
    expect(
      File(p.join(version.dataPath, 'settings.bin')).existsSync(),
      isFalse,
      reason: '游戏设置按设备各留',
    );
  });

  test('导入：不同名的旧文件留着（只覆盖，不清理）', () async {
    seedSource();
    final version = makeVersion();
    writeMsavFile(
      p.join(version.dataPath, 'saves', '54.msav'),
      msavMeta(mapname: '目标里独有的'),
    );

    await LocalSaveImport.run(version: version, sourceDataPath: source);

    expect(
      File(p.join(version.dataPath, 'saves', '54.msav')).existsSync(),
      isTrue,
    );
    expect(
      File(p.join(version.dataPath, 'saves', '0.msav')).existsSync(),
      isTrue,
    );
  });

  test('导入：同一个 mod 只留新文件，即使源文件版本更低', () async {
    final version = makeVersion();
    //源里是低版本，目标里已有高版本；新文件（源这份）仍要覆盖旧的
    writeModFile(p.join(source, 'mods', 'x-0.9.jar'), 'X Mod', '0.9');
    writeModFile(p.join(version.dataPath, 'mods', 'x-1.0.jar'), 'X Mod', '1.0');

    final report = await LocalSaveImport.run(
      version: version,
      sourceDataPath: source,
    );

    expect(report!.counts[VersionDataKind.mods], 1);
    expect(
      File(p.join(version.dataPath, 'mods', 'x-1.0.jar')).existsSync(),
      isFalse,
      reason: '旧版本的同一个 mod 要删掉',
    );
    expect(
      File(p.join(version.dataPath, 'mods', 'x-0.9.jar')).existsSync(),
      isTrue,
    );
  });

  test('导入：源模组在子目录里也平铺进模组目录，并参与去重', () async {
    final version = makeVersion();
    writeModFile(p.join(source, 'mods', 'pack', 'x-0.9.jar'), 'X Mod', '0.9');
    writeModFile(p.join(version.dataPath, 'mods', 'x-1.0.jar'), 'X Mod', '1.0');

    await LocalSaveImport.run(version: version, sourceDataPath: source);

    expect(
      File(p.join(version.dataPath, 'mods', 'x-1.0.jar')).existsSync(),
      isFalse,
      reason: '旧版本要按内部名清掉',
    );
    expect(
      File(p.join(version.dataPath, 'mods', 'x-0.9.jar')).existsSync(),
      isTrue,
      reason: '平铺到模组目录第一层',
    );
  });

  test('导入：本机那份是空的就给个 0 项的报告，不当失败', () async {
    final version = makeVersion();
    final report = await LocalSaveImport.run(
      version: version,
      sourceDataPath: p.join(root.path, 'nowhere'),
    );

    expect(report, isNotNull);
    expect(report!.total, 0);
    expect(report.summary, contains('没有可导入'));
  });

  test('导入：不该导的版本直接返回 null（UI 也不给入口）', () async {
    seedSource();
    expect(
      await LocalSaveImport.run(
        version: makeVersion(isolation: false),
        sourceDataPath: source,
      ),
      isNull,
    );
    expect(
      await LocalSaveImport.run(
        version: makeVersion(
          steam: true,
          externalDataPath: p.join(root.path, 'steam', 'saves'),
        ),
        sourceDataPath: source,
      ),
      isNull,
    );
  });

  test('导入：源与目标同一份目录时拒绝（自己拷自己没有意义）', () async {
    seedSource();
    final version = makeVersion(); // 隔离版本：dataPath = <版本目录>/data

    final report = await LocalSaveImport.run(
      version: version,
      sourceDataPath: version.dataPath,
    );

    expect(report, isNull);
    expect(
      Directory(p.join(version.dataPath, 'saves')).existsSync(),
      isFalse,
      reason: '拒绝了就什么都没动',
    );
  });
}
