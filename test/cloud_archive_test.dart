import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/cloud/cloud_archive.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

/// 云包容器：打包 → 打开 → 解回本机，以及路径安全 / 哈希校验 / 撞名留两份
void main() {
  late Directory root;
  late Directory target;
  late Mindustry version;
  late String dataDir;

  setUp(() {
    root = Directory.systemTemp.createTempSync('cloud_archive');
    target = Directory.systemTemp.createTempSync('cloud_restore');
    version = fixtureVersion(root);
    dataDir = version.dataPath;
  });

  tearDown(() {
    for (final directory in [root, target]) {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    }
  });

  /// 一份典型的本地数据目录：两份存档（其中一份是游戏自己写的备份）、一张地图、
  /// 一个蓝图、两个模组（一个启用一个禁用）、一份 settings.bin
  String seedDataDir() {
    writeMsavFile(p.join(dataDir, 'saves', '0.msav'), msavMeta());
    writeMsavFile(
      p.join(dataDir, 'saves', '0.msav-backup.msav'),
      msavMeta(wave: 41),
    );
    writeMsavFile(
      p.join(dataDir, 'maps', '竞技场.msav'),
      msavMeta(mapname: '竞技场'),
    );
    File(p.join(dataDir, 'schematics', 'core.msch'))
      ..createSync(recursive: true)
      ..writeAsBytesSync(utf8.encode('蓝图字节'));
    writeModFile(p.join(dataDir, 'mods', 'obelisk.jar'), 'Obelisk', '0.9.3');
    writeModFile(
      p.join(dataDir, 'copper', 'mods', 'new-horizon.jar'),
      'New Horizon',
      '2.2.2',
    );
    writeSettingsBin(p.join(dataDir, 'settings.bin'), {
      'mod-obelisk-enabled': false,
      'mod-new-horizon-enabled': true,
    });
    return dataDir;
  }

  String archivePath() => p.join(root.path, 'copper-save.zip');

  test('打包：清单进包、备份不进包、包内条目压缩方式按内容挑', () async {
    seedDataDir();

    final result = await CloudArchive.export(
      version: version,
      outputPath: archivePath(),
      deviceName: '测试机',
    );

    expect(File(result.path).existsSync(), isTrue);
    expect(result.bytes, greaterThan(0));
    expect(result.includedFiles, [
      'saves/0.msav',
      'maps/竞技场.msav',
      'schematics/core.msch',
      // settings.bin 整份同步（键位 / UI / 存档标题都在里面）
      'settings.bin',
    ]);
    expect(result.dropped, isEmpty);

    final reader = await CloudArchiveReader.open(archivePath());
    expect(reader.entries.keys, containsAll(['saves/0.msav', 'maps/竞技场.msav']));
    expect(
      reader.entries.keys.any((name) => name.contains('backup')),
      isFalse,
      reason: '游戏自己写的上一代备份不算第二份存档',
    );

    final archive = ZipDecoder().decodeBytes(
      File(archivePath()).readAsBytesSync(),
    );
    final save = archive.files.firstWhere((f) => f.name == 'saves/0.msav');
    final mod = archive.files.firstWhere((f) => f.name == 'mods/manifest.json');
    expect(save.compression, CompressionType.none, reason: 'msav 本来就压过了');
    expect(mod.compression, isNot(CompressionType.none), reason: '清单值得压');
  });

  test('解包：内容一致地落回另一份数据目录，条目一个不少', () async {
    seedDataDir();
    await CloudArchive.export(
      version: version,
      outputPath: archivePath(),
      deviceName: '测试机',
    );

    final reader = await CloudArchiveReader.open(archivePath());
    final report = await reader.extractTo(dataPath: target.path);

    expect(report.rejected, isEmpty);
    expect(report.keptBoth, isEmpty);
    expect(report.writtenBytes, reader.manifest.includedBytes);
    expect(
      File(p.join(target.path, 'saves', '0.msav')).readAsBytesSync(),
      File(p.join(dataDir, 'saves', '0.msav')).readAsBytesSync(),
    );
    expect(
      File(p.join(target.path, 'maps', '竞技场.msav')).existsSync(),
      isTrue,
      reason: '中文名字也要原样还原',
    );

    // 存档能被游戏那套读法读出来（不是只搬了字节）
    final restored = await FileReader.fromPath(
      p.join(target.path, 'saves', '0.msav'),
    );
    expect(restored.type, ResourceType.mapSave);
    expect(restored.meta?['mapname'], 'Ancient Caldera');
  });

  test('模组：默认只记清单，得重新下载；勾了才随包带字节并落回对应目录', () async {
    seedDataDir();

    await CloudArchive.export(
      version: version,
      outputPath: p.join(root.path, 'light.zip'),
      deviceName: '测试机',
    );
    final light = await CloudArchiveReader.open(p.join(root.path, 'light.zip'));
    expect(light.carriedMods, isEmpty);
    expect(
      light.missingMods.map((mod) => mod.internalName),
      containsAll(['obelisk', 'new-horizon']),
      reason: '社区侧没有模组管理，只能提示重新下载',
    );

    await CloudArchive.export(
      version: version,
      outputPath: p.join(root.path, 'heavy.zip'),
      deviceName: '测试机',
      includeModBytes: true,
    );
    final heavy = await CloudArchiveReader.open(p.join(root.path, 'heavy.zip'));
    expect(heavy.carriedMods, hasLength(2));
    expect(
      heavy.entries.keys,
      contains(CloudArchive.modBytesName(heavy.carriedMods.first.sha256)),
    );

    //目标机上先有两份模组：同一个 mod 的旧版本（文件名不同）要清掉，
    //不同 mod 不能动（恢复是覆盖语义，新文件赢）
    writeModFile(
      p.join(target.path, 'mods', 'obelisk-0.9.jar'),
      'Obelisk',
      '0.9',
    );
    writeModFile(p.join(target.path, 'mods', 'other.jar'), 'Other', '1.0');
    //目标机上已经有内容完全一样的那份：走 unchanged 分支，但旧版本副本也要清掉
    File(p.join(target.path, 'mods', 'obelisk.jar'))
      ..createSync(recursive: true)
      ..writeAsBytesSync(
        File(p.join(dataDir, 'mods', 'obelisk.jar')).readAsBytesSync(),
      );
    writeModFile(
      p.join(target.path, 'mods', 'obelisk-0.5.jar'),
      'Obelisk',
      '0.5',
    );

    final report = await heavy.extractTo(dataPath: target.path);
    expect(report.rejected, isEmpty);
    expect(report.missingMods, isEmpty);
    expect(
      File(p.join(target.path, 'mods', 'obelisk-0.9.jar')).existsSync(),
      isFalse,
      reason: '同一个 mod 的旧版本文件要清掉',
    );
    expect(
      File(p.join(target.path, 'mods', 'obelisk-0.5.jar')).existsSync(),
      isFalse,
      reason: '内容相同的 unchanged 分支也要清旧版本',
    );
    expect(
      File(p.join(target.path, 'mods', 'other.jar')).existsSync(),
      isTrue,
      reason: '不同 mod 不动',
    );
    expect(
      File(p.join(target.path, 'mods', 'obelisk.jar')).lengthSync(),
      File(p.join(dataDir, 'mods', 'obelisk.jar')).lengthSync(),
    );
    expect(
      File(
        p.join(target.path, 'copper', 'mods', 'new-horizon.jar'),
      ).existsSync(),
      isTrue,
      reason: 'Copper 原生模组要落回 copper/mods',
    );
    expect(
      heavy.manifest.mods
          .firstWhere((m) => m.internalName == 'obelisk')
          .enabled,
      isFalse,
      reason: '启用状态跟着包走',
    );
  });

  test('撞名：内容一样就跳过，内容不同就留两份，绝不静默覆盖', () async {
    seedDataDir();
    await CloudArchive.export(
      version: version,
      outputPath: archivePath(),
      deviceName: '测试机',
    );

    // 目标机上先有一份同名的、内容不同的「0.msav」
    writeMsavFile(
      p.join(target.path, 'saves', '0.msav'),
      msavMeta(mapname: '本机原有', saved: 1758000000000),
    );
    // 还有一份内容相同的蓝图（应该被判为「不用动」）
    File(p.join(target.path, 'schematics', 'core.msch'))
      ..createSync(recursive: true)
      ..writeAsBytesSync(utf8.encode('蓝图字节'));

    final reader = await CloudArchiveReader.open(archivePath());
    final report = await reader.extractTo(
      dataPath: target.path,
      mode: CloudImportMode.keepBoth,
    );

    expect(report.unchanged, [p.join(target.path, 'schematics', 'core.msch')]);
    expect(report.keptBoth, hasLength(1));
    //留两份也是「包里确实带了这一份」，不能同时报成没带
    expect(report.rejected, isEmpty);
    expect(
      p.basename(report.keptBoth.single),
      startsWith('0-cloud-'),
      reason: '留两份时用哈希区分，本机那份不动',
    );
    final kept = await FileReader.fromPath(
      p.join(target.path, 'saves', p.basename(report.keptBoth.single)),
    );
    expect(kept.meta?['mapname'], 'Ancient Caldera');
    expect(
      (await FileReader.fromPath(
        p.join(target.path, 'saves', '0.msav'),
      )).meta?['mapname'],
      '本机原有',
    );

    // 第二次解同一个包：一模一样，什么都不用做
    final second = await (await CloudArchiveReader.open(
      archivePath(),
    )).extractTo(dataPath: target.path, mode: CloudImportMode.keepBoth);
    expect(second.keptBoth, isEmpty);
    expect(second.isNoop, isTrue);
  });

  test('覆盖模式：同名不同内容直接盖掉本机那份，记进 overwritten', () async {
    seedDataDir();
    await CloudArchive.export(
      version: version,
      outputPath: archivePath(),
      deviceName: '测试机',
    );

    writeMsavFile(
      p.join(target.path, 'saves', '0.msav'),
      msavMeta(mapname: '本机原有', saved: 1758000000000),
    );

    final report = await (await CloudArchiveReader.open(
      archivePath(),
    )).extractTo(dataPath: target.path, mode: CloudImportMode.overwrite);

    expect(report.overwritten, [p.join(target.path, 'saves', '0.msav')]);
    expect(
      report.written,
      contains(p.join(target.path, 'saves', '0.msav')),
      reason: '覆盖也算落地：界面「写入 N 份」按 written 数',
    );
    expect(report.keptBoth, isEmpty, reason: '覆盖模式下不该再留第二份');
    expect(report.rejected, isEmpty);
    expect(
      (await FileReader.fromPath(
        p.join(target.path, 'saves', '0.msav'),
      )).meta?['mapname'],
      'Ancient Caldera',
      reason: '本机那份应当被云上的替换',
    );
  });

  test('跳过模式：同名不同内容不落地，记进 conflicts', () async {
    seedDataDir();
    await CloudArchive.export(
      version: version,
      outputPath: archivePath(),
      deviceName: '测试机',
    );

    writeMsavFile(
      p.join(target.path, 'saves', '0.msav'),
      msavMeta(mapname: '本机原有', saved: 1758000000000),
    );

    final report = await (await CloudArchiveReader.open(
      archivePath(),
    )).extractTo(dataPath: target.path, mode: CloudImportMode.skip);

    expect(report.conflicts, [p.join(target.path, 'saves', '0.msav')]);
    expect(report.keptBoth, isEmpty);
    expect(report.overwritten, isEmpty);
    expect(
      (await FileReader.fromPath(
        p.join(target.path, 'saves', '0.msav'),
      )).meta?['mapname'],
      '本机原有',
      reason: '跳过模式一个字节都不该动',
    );
  });

  test('settings.bin 整份进云包，恢复时逐字节落地（不再由我们改写）', () async {
    writeSettingsBin(p.join(dataDir, 'settings.bin'), {
      'uiscale': 120,
      'keybind-up': 'W',
      'save-0-name': '我的存档',
    });
    seedDataDir();

    await CloudArchive.export(
      version: version,
      outputPath: archivePath(),
      deviceName: '测试机',
    );

    // 清单里要有这一类，包里要有这一份（名字就在根下，不带前缀）
    final reader = await CloudArchiveReader.open(archivePath());
    final entry = reader.manifest.includedFiles.firstWhere(
      (file) => file.category == CloudCategory.settings,
    );
    expect(entry.name, 'settings.bin');
    expect(reader.manifest.fileHashes['settings.bin'], entry.sha256);
    final archive = ZipDecoder().decodeBytes(
      File(archivePath()).readAsBytesSync(),
    );
    expect(archive.files.any((f) => f.name == 'settings.bin'), isTrue);

    // 解到空目录：settings.bin 必须与源文件逐字节一致（键位 / 存档标题都在里面）
    final target = Directory.systemTemp.createTempSync('settings_restore');
    try {
      final report = await reader.extractTo(dataPath: target.path);
      expect(report.rejected, isEmpty);
      expect(
        File(p.join(target.path, 'settings.bin')).readAsBytesSync(),
        File(p.join(dataDir, 'settings.bin')).readAsBytesSync(),
      );
    } finally {
      target.deleteSync(recursive: true);
    }
  });

  test('路径安全：包里带 `../` 或绝对路径的条目一律不收', () async {
    seedDataDir();
    await CloudArchive.export(
      version: version,
      outputPath: archivePath(),
      deviceName: '测试机',
    );

    // 拿真包加两个坏条目，模拟被人动过手的包
    final archive = ZipDecoder().decodeBytes(
      File(archivePath()).readAsBytesSync(),
    );
    const evil = '不该出现在这里';
    archive
      ..add(ArchiveFile.string('../../evil.msav', evil))
      ..add(ArchiveFile.string('saves/../../evil2.msav', evil))
      ..add(ArchiveFile.string('saves/多余的一份.msav', evil));
    File(archivePath()).writeAsBytesSync(ZipEncoder().encodeBytes(archive));

    final reader = await CloudArchiveReader.open(archivePath());
    final report = await reader.extractTo(dataPath: target.path);

    expect(report.rejected, hasLength(3));
    expect(
      report.rejected.map((item) => item.path),
      containsAll([
        '../../evil.msav',
        'saves/../../evil2.msav',
        'saves/多余的一份.msav',
      ]),
    );
    expect(File(p.join(target.path, 'evil.msav')).existsSync(), isFalse);
    expect(File(p.join(root.path, 'evil.msav')).existsSync(), isFalse);
    expect(File(p.join(root.path, 'evil2.msav')).existsSync(), isFalse);
  });

  test('哈希校验：内容和清单对不上就不落地', () async {
    seedDataDir();
    await CloudArchive.export(
      version: version,
      outputPath: archivePath(),
      deviceName: '测试机',
    );

    // 把包里的存档换成别的字节，清单还写着原来的哈希
    final archive = ZipDecoder().decodeBytes(
      File(archivePath()).readAsBytesSync(),
    );
    final index = archive.files.indexWhere((f) => f.name == 'saves/0.msav');
    archive.modifyAtIndex(
      index,
      ArchiveFile.bytes('saves/0.msav', utf8.encode('被换过的内容')),
    );
    File(archivePath()).writeAsBytesSync(ZipEncoder().encodeBytes(archive));

    final report = await (await CloudArchiveReader.open(
      archivePath(),
    )).extractTo(dataPath: target.path);

    expect(report.rejected.map((item) => item.path), contains('saves/0.msav'));
    expect(File(p.join(target.path, 'saves', '0.msav')).existsSync(), isFalse);
    expect(
      File(p.join(target.path, 'maps', '竞技场.msav')).existsSync(),
      isTrue,
      reason: '一份坏不影响别的',
    );
  });

  test('模组启用状态：包里的 settings/progress.json 带得回来', () async {
    seedDataDir();
    await CloudArchive.export(
      version: version,
      outputPath: archivePath(),
      deviceName: '测试机',
    );

    final archive = ZipDecoder().decodeBytes(
      File(archivePath()).readAsBytesSync(),
    );
    final progress = archive.files.firstWhere(
      (f) => f.name == CloudArchive.progressName,
    );
    final json =
        jsonDecode(utf8.decode(progress.content)) as Map<String, dynamic>;
    expect(json['modStates'], {'obelisk': false, 'new-horizon': true});

    final reader = await CloudArchiveReader.open(archivePath());
    expect(reader.manifest.modStates['obelisk'], isFalse);
    expect(reader.manifest.modStates['new-horizon'], isTrue);
  });

  test('只读清单：不解包就能知道这是哪个版本的存档、多大', () async {
    seedDataDir();
    await CloudArchive.export(
      version: version,
      outputPath: archivePath(),
      deviceName: '平板',
      account: 'rainfall',
    );

    final manifest = await CloudArchive.readManifest(archivePath());
    expect(manifest.profileKind, 'instance');
    expect(manifest.game.release, 'v160.5');
    expect(manifest.deviceName, '平板');
    expect(manifest.account, 'rainfall');
    expect(manifest.isIsolated, isTrue);
    expect(manifest.includedBytes, greaterThan(0));
  });

  test('解包的临时文件放数据目录的 tmp/，不落在 Steam 云会扫的目录里', () async {
    seedDataDir();
    await CloudArchive.export(
      version: version,
      outputPath: archivePath(),
      deviceName: '测试机',
    );

    final report = await (await CloudArchiveReader.open(
      archivePath(),
    )).extractTo(dataPath: target.path);
    expect(report.rejected, isEmpty);

    // Steam 云对这五个目录的规则是 `*`（saves/saves、maps、mods、schematics、assetCache），
    // 半个 .importing 也会被传上去 —— 临时文件必须写在规则外的 tmp/
    final leftovers = <String>[];
    for (final entity in Directory(target.path).listSync(recursive: true)) {
      if (entity is File && entity.path.contains('.importing')) {
        leftovers.add(entity.path);
      }
    }
    expect(leftovers, isEmpty, reason: '不该留下临时文件');
    expect(
      Directory(p.join(target.path, 'tmp')).existsSync(),
      isTrue,
      reason: '临时文件写在数据目录的 tmp/ 下（不在 Steam 云规则里）',
    );
  });

  test('递归：saves 子目录与嵌套数据根 finalCampaign 都进包并落回', () async {
    seedDataDir();
    writeMsavFile(
      p.join(dataDir, 'saves', 'sectors', '0.msav'),
      msavMeta(wave: 77),
    );
    writeMsavFile(
      p.join(dataDir, 'finalCampaign', 'saves', '1.msav'),
      msavMeta(mapname: 'Legacy', wave: 12),
    );
    writeSettingsBin(p.join(dataDir, 'finalCampaign', 'settings.bin'), {
      'mod-legacy-enabled': true,
    });

    final result = await CloudArchive.export(
      version: version,
      outputPath: archivePath(),
      deviceName: '测试机',
    );
    final reader = await CloudArchiveReader.open(result.path);
    final paths = {for (final file in reader.manifest.files) file.entryPath};
    expect(paths, contains('saves/sectors/0.msav'));
    expect(paths, contains('finalCampaign/saves/1.msav'));
    expect(paths, contains('finalCampaign/settings.bin'));

    await reader.extractTo(dataPath: target.path);
    expect(
      File(p.join(target.path, 'saves', 'sectors', '0.msav')).existsSync(),
      isTrue,
    );
    expect(
      File(
        p.join(target.path, 'finalCampaign', 'saves', '1.msav'),
      ).existsSync(),
      isTrue,
    );
    expect(
      File(p.join(target.path, 'finalCampaign', 'settings.bin')).existsSync(),
      isTrue,
    );
  });

  test('坏包：不是 zip / 少了清单，都要说人话', () async {
    final notZip = File(p.join(root.path, 'bad.zip'))
      ..createSync(recursive: true)
      ..writeAsStringSync('这不是 zip');
    await expectLater(
      CloudArchiveReader.open(notZip.path),
      throwsA(isA<CloudArchiveException>()),
    );

    final emptyZip = File(p.join(root.path, 'empty.zip'))
      ..writeAsBytesSync(ZipEncoder().encodeBytes(Archive()));
    await expectLater(
      CloudArchiveReader.open(emptyZip.path),
      throwsA(isA<CloudArchiveException>()),
    );
  });
}
