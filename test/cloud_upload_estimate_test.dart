import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

/// 上传前的体积预估：清单合计（未压缩），模组字节默认不算
void main() {
  late Directory root;
  late Mindustry version;
  late String dataDir;

  setUp(() {
    root = Directory.systemTemp.createTempSync('copper_estimate');
    CloudSaveService.directoryOverride = root.path;
    version = fixtureVersion(root);
    dataDir = version.dataPath;
  });

  tearDown(() {
    CloudSaveService.directoryOverride = null;
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('数据目录还没建：0 字节 0 份，不抛', () async {
    final estimate = await CloudSaveService.estimateUpload(version);

    expect(estimate.isEmpty, isTrue);
    expect(estimate.fileCount, 0);
    expect(estimate.modCount, 0);
  });

  test('只算进包的那几份：存档 + settings，游戏自己写的 -backup 不算', () async {
    writeMsavFile(p.join(dataDir, 'saves', '0.msav'), msavMeta());
    writeMsavFile(
      p.join(dataDir, 'saves', '0.msav-backup.msav'),
      msavMeta(wave: 41),
    );
    writeSettingsBin(p.join(dataDir, 'settings.bin'), {
      'mod-obelisk-enabled': true,
    });

    final estimate = await CloudSaveService.estimateUpload(version);

    final expected =
        File(p.join(dataDir, 'saves', '0.msav')).lengthSync() +
        File(p.join(dataDir, 'settings.bin')).lengthSync();
    expect(estimate.bytes, expected);
    expect(estimate.fileCount, 2);
  });

  test('模组只数个数、字节默认不进包（与「模组默认不传字节」那条硬口径一致）', () async {
    writeMsavFile(p.join(dataDir, 'saves', '0.msav'), msavMeta());
    writeModFile(p.join(dataDir, 'mods', 'obelisk.jar'), 'Obelisk', '0.9.3');
    writeModFile(
      p.join(dataDir, 'copper', 'mods', 'new-horizon.jar'),
      'New Horizon',
      '2.2.2',
    );

    final estimate = await CloudSaveService.estimateUpload(version);

    expect(
      estimate.bytes,
      File(p.join(dataDir, 'saves', '0.msav')).lengthSync(),
    );
    expect(estimate.modCount, 2);
  });

  test('有来源链接的模组不算上传字节，与自备份收字节同一份分类', () async {
    writeMsavFile(p.join(dataDir, 'saves', '0.msav'), msavMeta());
    writeModFile(
      p.join(dataDir, 'mods', 'private.jar'),
      'Private',
      '1.0.0',
    );
    writeModFile(
      p.join(dataDir, 'mods', 'linked.jar'),
      'Linked',
      '1.0.0',
      repo: 'someone/linked',
    );

    final estimate = await CloudSaveService.estimateUpload(
      version,
      includeBytesWhen: (mod) => true,
    );

    expect(
      estimate.bytes,
      File(p.join(dataDir, 'saves', '0.msav')).lengthSync() +
          File(p.join(dataDir, 'mods', 'private.jar')).lengthSync(),
      reason: '能按链接装回的私有模组不重复算成上传字节',
    );
    expect(estimate.modCount, 2);
  });
}
