import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_client.dart';
import 'package:copper_launcher/domain/cloud/cloud_archive.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

/// 覆盖前自备份：列出来、还原回去（还原前还要再留一份，所以「还原」也能退回去）
void main() {
  late Directory root;
  late Mindustry version;
  late String dataDir;

  setUp(() {
    root = Directory.systemTemp.createTempSync('copper_backup');
    CloudSaveService.directoryOverride = root.path;
    version = fixtureVersion(root);
    dataDir = version.dataPath;
  });

  tearDown(() {
    CloudSaveService.directoryOverride = null;
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  /// 一份本机数据目录：两份存档 + 一个模组
  void seedDataDir() {
    writeMsavFile(p.join(dataDir, 'saves', '0.msav'), msavMeta());
    writeMsavFile(p.join(dataDir, 'saves', '1.msav'), msavMeta(wave: 7));
    writeModFile(p.join(dataDir, 'mods', 'obelisk.jar'), 'Obelisk', '0.9.3');
  }

  String backupDirPath() => CloudSaveService.backupDirPathFor(version);

  File writeBackup(String stamp) {
    final file =
        File(
            p.join(
              backupDirPath(),
              '${CloudSaveService.backupFilePrefix}$stamp.zip',
            ),
          )
          ..createSync(recursive: true)
          ..writeAsBytesSync(List<int>.filled(16, 7));
    return file;
  }

  group('列出来', () {
    test('目录不存在时给空表，不抛', () {
      expect(CloudSaveService.backups(version), isEmpty);
    });

    test('只列自己的备份，最新在前，时刻能从名字里解出来', () {
      writeBackup('2026-10-15T19-30-00');
      writeBackup('2026-10-15T20-05-00');
      writeBackup('2026-10-14T09-00-00');
      // 无关文件不该混进来
      File(p.join(backupDirPath(), 'someone-else.zip')).writeAsBytesSync([1]);

      final backups = CloudSaveService.backups(version);

      expect(backups, hasLength(3));
      expect(backups.first.name, contains('2026-10-15T20-05-00'));
      expect(backups.last.name, contains('2026-10-14T09-00-00'));
      expect(backups.first.createdAt, DateTime(2026, 10, 15, 20, 5, 0));
      expect(backups.first.bytes, 16);
    });

    test('名字解不出时刻也照样列出来（还原不靠它）', () {
      writeBackup('not-a-timestamp');

      final backups = CloudSaveService.backups(version);

      expect(backups, hasLength(1));
      expect(backups.single.createdAt, isNull);
    });
  });

  group('还原', () {
    test('把本机覆盖回备份那份，并先给当前状态也留一份', () async {
      seedDataDir();
      final backupPath = p.join(
        backupDirPath(),
        'cloud-backup-2026-10-15T19-00-00.zip',
      );
      final exported = await CloudArchive.export(
        version: version,
        outputPath: backupPath,
        deviceName: '测试机',
      );
      final originalBytes = File(
        p.join(dataDir, 'saves', '0.msav'),
      ).readAsBytesSync();

      // 之后本机被改：删一份、改一份
      File(p.join(dataDir, 'saves', '1.msav')).deleteSync();
      File(p.join(dataDir, 'saves', '0.msav')).writeAsStringSync('改坏了');

      final result = await CloudSaveService.restoreBackup(
        version: version,
        backupPath: backupPath,
      );

      // 备份那份回来了（逐字节）
      expect(
        File(p.join(dataDir, 'saves', '0.msav')).readAsBytesSync(),
        originalBytes,
      );
      expect(File(p.join(dataDir, 'saves', '1.msav')).existsSync(), isTrue);
      expect(result.report.written, isNotEmpty);
      // 这次覆盖前那份也留下来了 ⇒ 列表里多一份、且新的在最前
      expect(File(result.backupPath).existsSync(), isTrue);
      expect(result.backupBytes, greaterThan(0));
      final backups = CloudSaveService.backups(version);
      expect(backups, hasLength(2));
      expect(backups.first.path, result.backupPath);
      expect(exported.path, backupPath);
    });

    test('备份没了就拒绝动手，抛给人话', () async {
      seedDataDir();

      await expectLater(
        CloudSaveService.restoreBackup(
          version: version,
          backupPath: p.join(
            backupDirPath(),
            'cloud-backup-2026-10-15T19-00-00.zip',
          ),
        ),
        throwsA(
          isA<MdtbbsException>().having(
            (error) => error.message,
            'message',
            contains('已经不在了'),
          ),
        ),
      );
    });

    test('不动本地同步记录（本机内容已与云端不一致，别谎报已同步）', () async {
      seedDataDir();
      final backupPath = p.join(
        backupDirPath(),
        'cloud-backup-2026-10-15T19-00-00.zip',
      );
      await CloudArchive.export(
        version: version,
        outputPath: backupPath,
        deviceName: '测试机',
      );
      // 记一份「上次同步到快照 X」的绑定，还原后必须原样还在
      final binding = File(CloudSaveService.bindingPath)
        ..createSync(recursive: true)
        ..writeAsStringSync('{"$dataDir":"slot-1"}');
      final before = binding.readAsStringSync();

      await CloudSaveService.restoreBackup(
        version: version,
        backupPath: backupPath,
      );

      expect(binding.readAsStringSync(), before);
    });
  });

  group('覆盖前自备份的模组字节', () {
    test('没有来源链接的模组字节进备份，有来源链接的不重复收', () async {
      writeMsavFile(p.join(dataDir, 'saves', '0.msav'), msavMeta());
      writeModFile(
        p.join(dataDir, 'mods', 'private.jar'),
        'Private',
        '0.1.0',
      );
      writeModFile(
        p.join(dataDir, 'mods', 'linked.jar'),
        'Linked',
        '1.2.3',
        repo: 'someone/linked',
      );
      // 旧备份（整包没带字节）当还原源：还原前那份新备份才是本次要看的
      final oldBackupPath = p.join(
        backupDirPath(),
        'cloud-backup-2026-10-15T19-00-00.zip',
      );
      await CloudArchive.export(
        version: version,
        outputPath: oldBackupPath,
        deviceName: '测试机',
      );

      final result = await CloudSaveService.restoreBackup(
        version: version,
        backupPath: oldBackupPath,
      );

      final safety = await CloudArchiveReader.open(result.backupPath);
      final privateMod = safety.manifest.mods.firstWhere(
        (mod) => mod.internalName == 'private',
      );
      expect(privateMod.hasSourceLink, isFalse);
      expect(privateMod.includeBytes, isTrue);
      expect(
        safety.carriedMods.map((mod) => mod.internalName),
        contains('private'),
        reason: '私有模组没法重新下载，备份里要带字节',
      );
      expect(
        safety.carriedMods.map((mod) => mod.internalName),
        isNot(contains('linked')),
        reason: '有来源链接的按链接恢复，不重复占空间',
      );
      expect(
        safety.entries.keys,
        contains(CloudArchive.modBytesName(privateMod.sha256)),
        reason: '字节真的在包里',
      );
      final linkedMod = safety.manifest.mods.firstWhere(
        (mod) => mod.internalName == 'linked',
      );
      expect(
        safety.entries.keys,
        isNot(contains(CloudArchive.modBytesName(linkedMod.sha256))),
        reason: '能按链接装的不进包，省空间',
      );

      // 旧备份（清单里没有字节）仍然能读、能还原，缺的模组列出来说一声
      final old = await CloudArchiveReader.open(oldBackupPath);
      expect(old.manifest.mods.every((mod) => !mod.includeBytes), isTrue);
      expect(old.carriedMods, isEmpty);
      expect(old.missingMods, hasLength(2));
      expect(result.report.rejected, isEmpty);
    });
  });
}
