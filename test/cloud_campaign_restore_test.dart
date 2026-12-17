import 'dart:io';

import 'package:copper_launcher/domain/cloud/cloud_archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

/// 战役关键文件必须成对落地：
/// `settings.bin` 里的 SectorInfo / 解锁 与 `saves/sector-*.msav` 是同一份进度，
/// 不能一个覆盖、一个留成 `-cloud-` 副本。
void main() {
  late Directory root;
  late Directory sourceRoot;
  late Directory target;

  setUp(() {
    root = Directory.systemTemp.createTempSync('cloud_campaign_restore');
    sourceRoot = Directory.systemTemp.createTempSync('cloud_campaign_source');
    target = Directory.systemTemp.createTempSync('cloud_campaign_target');
  });

  tearDown(() {
    for (final dir in [root, sourceRoot, target]) {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    }
  });

  test('keepBoth 下 settings.bin + sector 存档也成对覆盖，并留本机备份', () async {
    final source = fixtureVersion(sourceRoot);
    final targetVersion = fixtureVersion(root);

    writeSettingsBin(p.join(source.dataPath, 'settings.bin'), {
      'serpulo-s-170-info': '云端进度',
      'serpulo-unlocked': true,
    });
    writeMsavFile(
      p.join(source.dataPath, 'saves', 'sector-serpulo-170.msav'),
      msavMeta(mapname: '云端区块'),
    );
    writeSettingsBin(p.join(targetVersion.dataPath, 'settings.bin'), {
      'serpulo-s-170-info': '本机旧进度',
      'keybind-up': 'W',
    });
    writeMsavFile(
      p.join(targetVersion.dataPath, 'saves', 'sector-serpulo-170.msav'),
      msavMeta(mapname: '本机旧区块'),
    );

    final archivePath = p.join(root.path, 'campaign.zip');
    await CloudArchive.export(
      version: source,
      outputPath: archivePath,
      deviceName: 'SOURCE',
    );

    final backupDir = p.join(root.path, 'campaign-backups');
    final report = await (await CloudArchiveReader.open(archivePath)).extractTo(
      dataPath: targetVersion.dataPath,
      mode: CloudImportMode.keepBoth,
      backupDirPath: backupDir,
    );

    expect(report.campaignOverwritten, isNotEmpty);
    expect(
      report.campaignBackups,
      isNotEmpty,
      reason: '覆盖前要把本机 settings/sector 复制到备份目录',
    );

    final landedSettings = File(
      p.join(targetVersion.dataPath, 'settings.bin'),
    ).readAsBytesSync();
    final sourceSettings = File(
      p.join(source.dataPath, 'settings.bin'),
    ).readAsBytesSync();
    expect(landedSettings, sourceSettings, reason: 'settings.bin 要整份覆盖');

    final landedSector = File(
      p.join(targetVersion.dataPath, 'saves', 'sector-serpulo-170.msav'),
    ).readAsBytesSync();
    final sourceSector = File(
      p.join(source.dataPath, 'saves', 'sector-serpulo-170.msav'),
    ).readAsBytesSync();
    expect(landedSector, sourceSector, reason: 'sector 存档要跟着覆盖');

    final cloudSettingsCopies = Directory(targetVersion.dataPath)
        .listSync()
        .whereType<File>()
        .where((file) => p.basename(file.path).startsWith('settings-cloud-'))
        .toList();
    expect(cloudSettingsCopies, isEmpty, reason: '不能再留 settings-cloud-* 副本');
  });
}
