import 'dart:io';

import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/cloud/cloud_mod_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

/// 云清单里的模组启用态怎么落回本机（恢复 / 补全两条路）
void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('copper_mod_state');
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  CloudModEntry mod(
    String fileName, {
    bool? enabled,
    String? internalName,
    bool isCopper = false,
  }) => CloudModEntry(
    fileName: fileName,
    size: 1,
    sha256: 'sha',
    isCopper: isCopper,
    internalName: internalName,
    enabled: enabled,
  );

  CloudManifest manifestWith(
    List<CloudModEntry> mods, {
    Map<String, bool> modStates = const {},
  }) => CloudManifest(
    game: const CloudGameInfo(tag: 'v8 Build 160.5', release: 'v160.5'),
    exportedAt: DateTime(2026, 10, 18),
    deviceName: 'DESKTOP-1',
    mods: mods,
    modStates: modStates,
  );

  File writeMod(String relativePath, {String content = 'jar'}) {
    final file = File(p.joinAll([root.path, ...relativePath.split('/')]));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(content);
    return file;
  }

  bool exists(String relativePath) =>
      File(p.joinAll([root.path, ...relativePath.split('/')])).existsSync();

  group('恢复后按清单调整启用态', () {
    test('清单说禁用 → 给本机文件加 .disable', () async {
      writeMod('mods/a.jar');

      final report = await applyModEnabledStates(
        dataPath: root.path,
        manifest: manifestWith([mod('a.jar', enabled: false)]),
      );

      expect(report.disabled, 1);
      expect(exists('mods/a.jar.disable'), isTrue);
      expect(exists('mods/a.jar'), isFalse);
    });

    test('清单说启用、本机是禁用态 → 去掉后缀', () async {
      writeMod('mods/a.jar.disable');

      final report = await applyModEnabledStates(
        dataPath: root.path,
        manifest: manifestWith([mod('a.jar.disable', enabled: true)]),
      );

      expect(report.enabled, 1);
      expect(exists('mods/a.jar'), isTrue);
      expect(exists('mods/a.jar.disable'), isFalse);
    });

    test('只有 modStates（老包没有逐模组 enabled）也能驱动', () async {
      writeMod('mods/a.jar');

      final report = await applyModEnabledStates(
        dataPath: root.path,
        manifest: manifestWith(
          [mod('a.jar', internalName: 'a-mod')],
          modStates: {'a-mod': false},
        ),
      );

      expect(report.disabled, 1);
      expect(exists('mods/a.jar.disable'), isTrue);
    });

    test('清单和 modStates 都没记 → 不动文件', () async {
      writeMod('mods/a.jar');

      final report = await applyModEnabledStates(
        dataPath: root.path,
        manifest: manifestWith([mod('a.jar')]),
      );

      expect(report.isEmpty, isTrue);
      expect(exists('mods/a.jar'), isTrue);
    });

    test('本机没有这个模组 → 记 missing，不抛', () async {
      final report = await applyModEnabledStates(
        dataPath: root.path,
        manifest: manifestWith([mod('a.jar', enabled: false)]),
      );

      expect(report.missing, 1);
      expect(report.disabled, 0);
    });

    test('Copper 原生模组在 copper/mods 下同理', () async {
      writeMod('copper/mods/core.jar');

      final report = await applyModEnabledStates(
        dataPath: root.path,
        manifest: manifestWith([
          mod('core.jar', enabled: false, isCopper: true),
        ]),
      );

      expect(report.disabled, 1);
      expect(exists('copper/mods/core.jar.disable'), isTrue);
    });

    test('按文件名找不到时按内部名找：补全 / 下载的文件名可能与清单不同', () async {
      //本机这份是补全下载的，文件名与清单记的 `new-horizon.jar` 不一样
      writeModFile(
        p.join(root.path, 'mods', 'NewHorizon-2.4.jar'),
        'New Horizon',
        '2.4',
      );

      final report = await applyModEnabledStates(
        dataPath: root.path,
        manifest: manifestWith([
          mod('new-horizon.jar', enabled: false, internalName: 'new-horizon'),
        ]),
      );

      expect(report.disabled, 1);
      expect(exists('mods/NewHorizon-2.4.jar.disable'), isTrue);
      expect(exists('mods/NewHorizon-2.4.jar'), isFalse);
    });

    test('目标名已经被占用 → 记 conflicts，不乱覆盖', () async {
      writeMod('mods/a.jar');
      writeMod('mods/a.jar.disable', content: '另一个文件');

      final report = await applyModEnabledStates(
        dataPath: root.path,
        manifest: manifestWith([mod('a.jar', enabled: false)]),
      );

      expect(report.conflicts, 1);
      expect(exists('mods/a.jar'), isTrue);
    });
  });
}
