import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/mod/mod_release.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/cloud/cloud_mod_sources.dart';
import 'package:copper_launcher/domain/cloud/mod_fill.dart';
import 'package:copper_launcher/domain/cloud/mod_fill_runner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

/// 私有模组的「下载来源」清单：上传时记地址、恢复时照着下
void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('cloud_mod_sources');
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  CloudModSource sample() => const CloudModSource(
    internalName: 'legacy',
    url: 'https://github.com/a/b/releases/download/v1.0/legacy.jar',
    repo: 'a/b',
    version: '1.0',
    fileName: 'legacy.jar',
    hasJava: true,
  );

  test('清单能写进数据目录再读回来', () {
    final sources = CloudModSources([sample()]);
    final path = p.join(root.path, CloudModSources.fileName);
    File(path).writeAsStringSync(sources.encode());

    final restored = CloudModSources.read(root.path);
    expect(restored, isNotNull);
    expect(restored!.sources, hasLength(1));
    final source = restored.sourceOf(' LEGACY ');
    expect(source, isNotNull);
    expect(source!.url, sample().url);
    expect(source.hasJava, isTrue);
  });

  test('格式对不上 / 文件坏了都按「没有来源」处理，不影响恢复', () {
    File(
      p.join(root.path, CloudModSources.fileName),
    ).writeAsStringSync('{"format":"other","mods":[]}');
    expect(CloudModSources.read(root.path), isNull);

    File(
      p.join(root.path, CloudModSources.fileName),
    ).writeAsStringSync('not json');
    expect(CloudModSources.read(root.path), isNull);
  });

  test('没记来源的模组有下载地址时，补全直接按地址排下载', () async {
    final mod = CloudModEntry(
      fileName: 'legacy.jar',
      size: 1234,
      sha256: 'a' * 64,
      isCopper: false,
      internalName: 'legacy',
      displayName: 'Legacy',
      version: '1.0',
    );

    final outcomes = await planModFills(
      missingMods: [mod],
      officialList: const <ModOfficialListEntry>[],
      version: fixtureVersion(root),
      fetchReleases: (repo) async => const <ModRelease>[],
      sourceHint: (item) =>
          CloudModSources([sample()]).sourceOf(item.internalName),
    );

    expect(outcomes, hasLength(1));
    final outcome = outcomes.single;
    expect(outcome.isQueued, isTrue, reason: '有地址就不用等官方列表');
    final plan = outcome.plan!;
    expect(plan.kind, ModFillKind.java);
    expect(plan.release!.assets.single.url, sample().url);
    expect(plan.fileName, 'legacy.jar');
    expect(plan.versionMatched, isTrue);
  });

  test('没有下载地址的模组仍然按「自己装」处理', () async {
    final mod = CloudModEntry(
      fileName: 'legacy.jar',
      size: 1234,
      sha256: 'a' * 64,
      isCopper: false,
      internalName: 'legacy',
    );

    final outcomes = await planModFills(
      missingMods: [mod],
      officialList: const <ModOfficialListEntry>[],
      version: fixtureVersion(root),
      fetchReleases: (repo) async => const <ModRelease>[],
    );

    expect(outcomes.single.status, ModFillStatus.noSource);
  });
}
