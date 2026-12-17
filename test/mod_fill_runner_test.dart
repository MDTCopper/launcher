import 'dart:io';

import 'package:copper_launcher/data/net/github_release.dart';
import 'package:copper_launcher/data/net/mod/mod_release.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/cloud/mod_fill_runner.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cloud_fixtures.dart';
import 'mdtbbs_fixtures.dart';

/// 补全执行器：逐个模组定计划（不联网、不排队）
void main() {
  // 计划链里会读全局 config（门禁与日志都要它）
  setUpAll(setUpMdtbbsEnvironment);

  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('copper_mod_fill');
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  CloudModEntry missingMod({
    String fileName = 'example.jar',
    String? source = 'Anuken/ExampleMod',
    String? version = '1.2.3',
    String? internalName,
    bool includeBytes = false,
  }) => CloudModEntry(
    fileName: fileName,
    size: 2048,
    sha256: 'sha-$fileName',
    isCopper: false,
    displayName: 'Example',
    internalName: internalName,
    version: version,
    source: source,
    includeBytes: includeBytes,
  );

  ModOfficialListEntry listEntry({
    String repo = 'Anuken/ExampleMod',
    bool hasJava = false,
    String minGameVersion = '140',
  }) => ModOfficialListEntry(
    repo: repo,
    name: 'Example',
    author: 'Anuken',
    lastUpdated: DateTime(2026, 10, 1),
    stars: 10,
    minGameVersion: minGameVersion,
    hasScripts: false,
    hasJava: hasJava,
    description: '',
  );

  ModRelease release(
    String tag, {
    List<GithubApiReleaseAsset> assets = const [],
  }) => ModRelease(
    name: tag,
    tag: tag,
    releaseDate: '2026-10-01T00:00:00Z',
    assets: assets,
    describe: '',
  );

  GithubApiReleaseAsset asset(String name, int size) => GithubApiReleaseAsset(
    url: 'https://example/$name',
    size: size,
    downloadCount: 0,
    name: name,
  );

  Future<List<ModFillOutcome>> plan(
    List<CloudModEntry> mods, {
    List<ModOfficialListEntry>? list,
    Map<String, List<ModRelease>>? releases,
    Map<String, Object>? failures,
    Map<String, String> internalNames = const {},
    Future<String?> Function(String repo)? resolveRepo,
    void Function(String repo)? onFetch,
  }) {
    final calls = <String>[];
    return planModFills(
      missingMods: mods,
      officialList: list ?? [listEntry()],
      version: fixtureVersion(root),
      internalNameToRepo: internalNames,
      resolveRepo: resolveRepo,
      fetchReleases: (repo) async {
        calls.add(repo);
        onFetch?.call(repo);
        final failure = failures?[repo];
        if (failure != null) throw failure;
        return releases?[repo] ?? const [];
      },
    );
  }

  group('排得上队的', () {
    test('有来源、有产物、版本也兼容 → queued，产物取体积最大的那个', () async {
      final outcomes = await plan(
        [missingMod()],
        releases: {
          'Anuken/ExampleMod': [
            release(
              'v1.2.3',
              assets: [asset('small.zip', 10), asset('example.zip', 900)],
            ),
          ],
        },
      );

      final outcome = outcomes.single;
      expect(outcome.status, ModFillStatus.queued);
      expect(outcome.plan!.entry.repo, 'Anuken/ExampleMod');
      expect(
        outcome.plan!.release!.assets[outcome.plan!.mainAssetIndex].name,
        'example.zip',
      );
      expect(outcome.displayName, 'Example');
    });

    test('声明的最低版本读不出来时放行（官方列表里出现过 `157.1，`）', () async {
      final outcomes = await plan(
        [missingMod()],
        list: [listEntry(minGameVersion: '157.1，')],
        releases: {
          'Anuken/ExampleMod': [
            release('v1.2.3', assets: [asset('a.zip', 10)]),
          ],
        },
      );

      expect(outcomes.single.status, ModFillStatus.queued);
    });

    test('记的仓库不在官方列表、内部名能对上 → 改用官方那个，错的仓库不拉', () async {
      final fetched = <String>[];
      final outcomes = await plan(
        [
          missingMod(source: 'Twcash/Tantros-test', internalName: 'aquarion'),
        ],
        list: [listEntry(repo: 'twcash/aquarion')],
        internalNames: const {'aquarion': 'twcash/aquarion'},
        releases: {
          'twcash/aquarion': [
            release('v4.2.9', assets: [asset('aquarion.jar', 900)]),
          ],
        },
        onFetch: fetched.add,
      );

      final outcome = outcomes.single;
      expect(outcome.status, ModFillStatus.queued);
      expect(outcome.plan!.entry.repo, 'twcash/aquarion');
      expect(fetched, ['twcash/aquarion']);
    });

    test('记的是改名前的旧仓库名 → 按 GitHub 的重定向结果对上官方列表', () async {
      final fetched = <String>[];
      final outcomes = await plan(
        [missingMod(source: 'Twcash/Tantros-test')],
        list: [listEntry(repo: 'twcash/aquarion')],
        resolveRepo: (repo) async =>
            repo.toLowerCase() == 'twcash/tantros-test'
            ? 'Twcash/Aquarion'
            : null,
        releases: {
          'Twcash/Aquarion': [
            release('v4.2.9', assets: [asset('Aquarion.jar', 900)]),
          ],
        },
        onFetch: fetched.add,
      );

      final outcome = outcomes.single;
      expect(outcome.status, ModFillStatus.queued);
      expect(outcome.plan!.entry.repo, 'twcash/aquarion');
      expect(fetched, ['Twcash/Aquarion']);
    });
  });

  group('排不上的，原因要说清', () {
    test('云包没记来源', () async {
      final outcomes = await plan([missingMod(source: null)]);

      expect(outcomes.single.status, ModFillStatus.noSource);
      expect(outcomes.single.plan, isNull);
    });

    test('官方列表里没这个仓库', () async {
      final outcomes = await plan(
        [missingMod(source: 'someone/else')],
        releases: {
          'someone/else': [release('v1', assets: [asset('a.zip', 1)])],
        },
      );

      expect(outcomes.single.status, ModFillStatus.notInOfficialList);
    });

    test('仓库不在官方列表 → 不去白拉 release', () async {
      final fetched = <String>[];
      final outcomes = await plan(
        [missingMod(source: 'Twcash/Tantros-test')],
        onFetch: fetched.add,
      );

      expect(outcomes.single.status, ModFillStatus.notInOfficialList);
      expect(fetched, isEmpty);
    });

    test('Java 模组没有 release → 标「没有编译产物」，不排源码', () async {
      final outcomes = await plan(
        [missingMod()],
        list: [listEntry(hasJava: true)],
      );

      expect(outcomes.single.status, ModFillStatus.noCompiledAsset);
      expect(outcomes.single.plan, isNull);
    });

    test('本机版本跑不了它 → 不排队（要能说出为什么）', () async {
      final outcomes = await plan(
        [missingMod(version: '1.0.0')],
        // 声明要 200+，本机是 v160.5
        list: [listEntry(minGameVersion: '200')],
        releases: {
          'Anuken/ExampleMod': [
            release('v2.0.0', assets: [asset('a.zip', 10)]),
          ],
        },
      );

      final outcome = outcomes.single;
      expect(outcome.status, ModFillStatus.incompatible);
      expect(outcome.detail, contains('200'));
      expect(outcome.detail, contains('v160.5'));
    });

    test('清单版本与发布 tag 对得上时，最新版要求更高也按当时那版装', () async {
      final outcomes = await plan(
        [missingMod(version: '3.0')],
        // 官方列表的 minGameVersion 是「最新那版」的：160.6+，本机 160.5 不够
        list: [listEntry(minGameVersion: '160.6')],
        releases: {
          'Anuken/ExampleMod': [
            release('v4.2.9', assets: [asset('new.zip', 10)]),
            release('v3.0', assets: [asset('old.zip', 10)]),
          ],
        },
      );

      final outcome = outcomes.single;
      expect(outcome.status, ModFillStatus.queued);
      expect(outcome.plan!.release!.tag, 'v3.0');
      expect(outcome.plan!.versionMatched, isTrue);
    });

    test('本来随包带了字节却没落地 → 该重下快照，连 release 都不去拉', () async {
      var fetched = 0;
      final outcomes = await plan(
        [missingMod(includeBytes: true)],
        onFetch: (_) => fetched++,
      );

      expect(outcomes.single.status, ModFillStatus.carriedInPackage);
      expect(fetched, 0);
    });

    test('拉 release 失败 → failed 并带原文', () async {
      final outcomes = await plan(
        [missingMod()],
        failures: {'Anuken/ExampleMod': StateError('限流了')},
      );

      expect(outcomes.single.status, ModFillStatus.failed);
      expect(outcomes.single.detail, contains('限流了'));
    });
  });

  group('省请求 / 互不牵连', () {
    test('同一个仓库的多个缺件只拉一次 release', () async {
      final calls = <String>[];
      final outcomes = await plan(
        [missingMod(fileName: 'a.jar'), missingMod(fileName: 'b.jar')],
        releases: {
          'Anuken/ExampleMod': [
            release('v1.2.3', assets: [asset('a.zip', 10)]),
          ],
        },
        onFetch: calls.add,
      );

      expect(outcomes.map((it) => it.status), everyElement(ModFillStatus.queued));
      expect(calls, ['Anuken/ExampleMod']);
    });

    test('同源失败也只试一次（不逐个重试）', () async {
      final calls = <String>[];
      final outcomes = await plan(
        [missingMod(fileName: 'a.jar'), missingMod(fileName: 'b.jar')],
        failures: {'Anuken/ExampleMod': StateError('断了')},
        onFetch: calls.add,
      );

      expect(outcomes.map((it) => it.status), everyElement(ModFillStatus.failed));
      expect(calls, ['Anuken/ExampleMod']);
    });

    test('一个仓库挂了不影响另一个', () async {
      final outcomes = await plan(
        [
          missingMod(fileName: 'a.jar', source: 'Anuken/ExampleMod'),
          missingMod(fileName: 'b.jar', source: 'other/Mod'),
        ],
        list: [listEntry(), listEntry(repo: 'other/Mod')],
        releases: {
          'other/Mod': [release('v1', assets: [asset('b.zip', 5)])],
        },
        failures: {'Anuken/ExampleMod': StateError('断了')},
      );

      expect(outcomes.first.status, ModFillStatus.failed);
      expect(outcomes.last.status, ModFillStatus.queued);
    });
  });

  group('一句话说清补全结果', () {
    ModFillOutcome outcome(String name, ModFillStatus status) => ModFillOutcome(
      mod: missingMod(fileName: '$name.jar'),
      status: status,
    );

    test('全排上了', () async {
      final outcomes = await plan(
        [missingMod(fileName: 'a.jar'), missingMod(fileName: 'b.jar')],
        releases: {
          'Anuken/ExampleMod': [
            release('v1.2.3', assets: [asset('a.zip', 10)]),
          ],
        },
      );

      expect(describeFillOutcomes(outcomes), contains('已排入下载 2 个'));
    });

    test('混着来时每一类都说到', () {
      final text = describeFillOutcomes([
        outcome('a', ModFillStatus.queued),
        outcome('b', ModFillStatus.noSource),
        outcome('c', ModFillStatus.incompatible),
        outcome('d', ModFillStatus.carriedInPackage),
        outcome('e', ModFillStatus.failed),
      ]);

      expect(text, contains('已排入下载 1 个'));
      expect(text, contains('要你自己装 1 个'));
      expect(text, contains('版本对不上 1 个'));
      expect(text, contains('该重新下载云端快照'));
      expect(text, contains('补不了 1 个'));
    });

    test('名单超过三个用「等」收掉', () {
      final text = describeFillOutcomes([
        for (var i = 0; i < 4; i++)
          outcome('m$i', ModFillStatus.queued),
      ]);

      expect(text, contains('等'));
    });

    test('一个都没有时也给一句', () {
      expect(describeFillOutcomes(const []), '没有要补的');
    });
  });
}
