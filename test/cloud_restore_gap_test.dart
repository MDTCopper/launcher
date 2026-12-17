import 'dart:io';

import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/cloud/cloud_restore_gap.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 恢复后的缺口计算：本机缺哪些模组、缺哪个游戏版本
void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('copper_restore_gap');
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  CloudModEntry mod(
    String fileName, {
    String? displayName,
    String? internalName,
    String? source,
    bool includeBytes = false,
  }) => CloudModEntry(
    fileName: fileName,
    size: 1024,
    sha256: 'sha-$fileName',
    isCopper: false,
    displayName: displayName,
    internalName: internalName,
    source: source,
    includeBytes: includeBytes,
  );

  CloudManifest manifestWith({
    required List<CloudModEntry> mods,
    String tag = 'v8 Build 160.5',
    String release = 'v160.5',
    int? build = 1605,
  }) => CloudManifest(
    game: CloudGameInfo(tag: tag, release: release, build: build),
    exportedAt: DateTime(2026, 10, 13),
    deviceName: 'DESKTOP-1',
    mods: mods,
  );

  void writeMod(String relativePath, {String content = 'jar'}) {
    final file = File(p.joinAll([root.path, ...relativePath.split('/')]));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(content);
  }

  group('模组缺口', () {
    test('本机一个都没有时全算缺', () {
      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(mods: [mod('a.jar'), mod('b.jar')]),
        installedGameTags: ['v8 Build 160.5'],
      );

      expect(gap.missingMods.map((it) => it.fileName), ['a.jar', 'b.jar']);
      expect(gap.missingGame, isNull);
      expect(gap.isEmpty, isFalse);
    });

    test('manifest 快照的文件名是猜的：按内部名认已装', () {
      // 云端只记内部名，回填的文件名是 `<内部名>.jar`，本机实际文件叫别的名字
      writeMod('mods/NewHorizon-2.4.jar');

      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(
          mods: [mod('new-horizon.jar', internalName: 'new-horizon')],
        ),
        installedGameTags: ['v8 Build 160.5'],
        installedModInternalNames: const {'new-horizon'},
      );

      expect(gap.missingMods, isEmpty);
      expect(gap.isEmpty, isTrue);
    });

    test('内部名对不上时仍算缺', () {
      writeMod('mods/NewHorizon-2.4.jar');

      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(
          mods: [mod('other.jar', internalName: 'other-mod')],
        ),
        installedGameTags: ['v8 Build 160.5'],
        installedModInternalNames: const {'new-horizon'},
      );

      expect(gap.missingMods.map((it) => it.fileName), ['other.jar']);
    });

    test('装在 mods/ 里的不算缺', () {
      writeMod('mods/a.jar');

      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(mods: [mod('a.jar'), mod('b.jar')]),
        installedGameTags: ['v8 Build 160.5'],
      );

      expect(gap.missingMods.map((it) => it.fileName), ['b.jar']);
    });

    test('Copper 原生模组在 copper/mods/ 下，也算装了', () {
      writeMod('copper/mods/c.jar');

      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(mods: [mod('c.jar')]),
        installedGameTags: ['v8 Build 160.5'],
      );

      expect(gap.missingMods, isEmpty);
    });

    test('被禁用的模组（后缀被改掉）也算装了', () {
      writeMod('mods/a.jar.disable');
      writeMod('mods/b.jar.disabled');

      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(mods: [mod('a.jar'), mod('b.jar')]),
        installedGameTags: ['v8 Build 160.5'],
      );

      expect(gap.missingMods, isEmpty);
    });

    test('云端清单记的是禁用态文件名，本机也是禁用态 → 不算缺', () {
      writeMod('mods/a.jar.disable');

      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(mods: [mod('a.jar.disable')]),
        installedGameTags: ['v8 Build 160.5'],
      );

      expect(gap.missingMods, isEmpty);
    });

    test('云端禁用、本机启用（或反过来）都按装了算', () {
      writeMod('mods/b.jar');

      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(mods: [mod('b.jar.disable')]),
        installedGameTags: ['v8 Build 160.5'],
      );

      expect(gap.missingMods, isEmpty);
    });

    test('大小写不算差别', () {
      writeMod('mods/A.JAR');

      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(mods: [mod('a.jar')]),
        installedGameTags: ['v8 Build 160.5'],
      );

      expect(gap.missingMods, isEmpty);
    });

    test('数据目录还不存在时不抛，当作全缺', () {
      final gap = computeRestoreGap(
        dataPath: p.join(root.path, 'not-there'),
        manifest: manifestWith(mods: [mod('a.jar')]),
        installedGameTags: ['v8 Build 160.5'],
      );

      expect(gap.missingMods, hasLength(1));
    });
  });

  group('能不能一键补', () {
    test('记了来源、字节不在包里的 → 能下', () {
      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(
          mods: [mod('a.jar', source: 'Anuken/ExampleMod')],
        ),
        installedGameTags: ['v8 Build 160.5'],
      );

      expect(gap.downloadableMods.single.source, 'Anuken/ExampleMod');
      expect(gap.undownloadableMods, isEmpty);
    });

    test('没记来源但有内部名 → 能下（官方列表带 internalName，能查到仓库）', () {
      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(
          mods: [mod('new-horizon.jar', internalName: 'new-horizon')],
        ),
        installedGameTags: ['v8 Build 160.5'],
      );

      expect(gap.downloadableMods.single.internalName, 'new-horizon');
      expect(gap.undownloadableMods, isEmpty);
    });

    test('没记来源的 → 只能提示（官方列表里同名不同仓库有 6 对，按名字猜会下错）', () {
      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(mods: [mod('a.jar')]),
        installedGameTags: ['v8 Build 160.5'],
      );

      expect(gap.downloadableMods, isEmpty);
      expect(gap.undownloadableMods.single.fileName, 'a.jar');
    });

    test('本来随包带了字节却没落地 → 该重新下快照，不是去下模组', () {
      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(
          mods: [mod('a.jar', source: 'someone/a', includeBytes: true)],
        ),
        installedGameTags: ['v8 Build 160.5'],
      );

      expect(gap.downloadableMods, isEmpty);
      expect(gap.undownloadableMods.single.includeBytes, isTrue);
    });

    test('显示名优先，其次内部名，最后文件名', () {
      expect(
        CloudRestoreGap.displayNameOf(mod('a.jar', displayName: '显示名')),
        '显示名',
      );
      expect(
        CloudRestoreGap.displayNameOf(
          CloudModEntry(
            fileName: 'a.jar',
            size: 1,
            sha256: 'x',
            isCopper: false,
            internalName: 'internal',
          ),
        ),
        'internal',
      );
      expect(CloudRestoreGap.displayNameOf(mod('a.jar')), 'a.jar');
    });
  });

  group('游戏版本缺口', () {
    test('本机有同名 tag → 不缺', () {
      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(mods: const []),
        installedGameTags: ['v7 Build 146', 'v8 Build 160.5'],
      );

      expect(gap.missingGame, isNull);
      expect(gap.isEmpty, isTrue);
    });

    test('tag 改过、发布号还在 → 也算有这个版本', () {
      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(mods: const []),
        installedGameTags: ['我给 160.5 起的名字', 'v160.5'],
      );

      expect(gap.missingGame, isNull);
    });

    test('本机没有 → 给出包里那个版本（带发布号与 build）', () {
      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(mods: const []),
        installedGameTags: ['v7 Build 146'],
      );

      expect(gap.missingGame?.tag, 'v8 Build 160.5');
      expect(gap.missingGame?.release, 'v160.5');
      expect(gap.missingGame?.build, 1605);
      expect(gap.isEmpty, isFalse);
    });

    test('数据目录与包里的目录都带上（提示里要说清恢复到了哪儿）', () {
      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(mods: const []),
        installedGameTags: const [],
      );

      expect(gap.dataPath, root.path);
    });
  });

  group('清单侧的来源字段', () {
    test('来源随清单往返（老包没有这个键也不炸）', () {
      final entry = CloudModEntry(
        fileName: 'a.jar',
        size: 10,
        sha256: 'abc',
        isCopper: false,
        source: 'someone/repo',
      );

      final restored = CloudModEntry.fromJson(entry.toJson());
      expect(restored.source, 'someone/repo');

      final legacy = CloudModEntry.fromJson({
        'fileName': 'b.jar',
        'size': 10,
        'sha256': 'def',
        'isCopper': false,
      });
      expect(legacy.source, isNull);
    });

    test('空来源不写进 JSON', () {
      final entry = CloudModEntry(
        fileName: 'a.jar',
        size: 10,
        sha256: 'abc',
        isCopper: false,
        source: '',
      );

      expect(entry.toJson().containsKey('source'), isFalse);
    });
  });

  group('一句话说清缺什么', () {
    test('只缺模组', () {
      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(mods: [mod('a.jar'), mod('b.jar')]),
        installedGameTags: ['v8 Build 160.5'],
      );

      expect(describeRestoreGap(gap), '缺 2 个模组（恢复到 ${root.path}）');
    });

    test('只缺游戏版本', () {
      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(mods: const []),
        installedGameTags: const [],
      );

      expect(describeRestoreGap(gap), contains('本机没有游戏版本 v160.5'));
    });

    test('两样都缺', () {
      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(mods: [mod('a.jar')]),
        installedGameTags: const [],
      );

      final text = describeRestoreGap(gap);
      expect(text, contains('缺 1 个模组'));
      expect(text, contains('本机没有游戏版本 v160.5'));
    });

    test('什么都不缺时也给一句（调用方据此不弹窗）', () {
      writeMod('mods/a.jar');
      final gap = computeRestoreGap(
        dataPath: root.path,
        manifest: manifestWith(mods: [mod('a.jar')]),
        installedGameTags: ['v8 Build 160.5'],
      );

      expect(gap.isEmpty, isTrue);
      expect(describeRestoreGap(gap), '什么都不缺');
    });
  });
}
