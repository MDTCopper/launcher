import 'package:copper_launcher/data/net/github_release.dart';
import 'package:copper_launcher/data/net/mod/mod_release.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/cloud/mod_fill.dart';
import 'package:flutter_test/flutter_test.dart';

/// 缺的模组怎么补：按来源精确匹配 + 与模组页同一套挑产物规则
void main() {
  CloudModEntry missingMod({
    String fileName = 'example.jar',
    String? source = 'Anuken/ExampleMod',
    String? version = '1.2.3',
    String? internalName,
  }) => CloudModEntry(
    fileName: fileName,
    size: 2048,
    sha256: 'sha',
    isCopper: false,
    displayName: 'Example',
    internalName: internalName,
    version: version,
    source: source,
  );

  ModOfficialListEntry listEntry({
    String repo = 'Anuken/ExampleMod',
    bool hasJava = false,
  }) => ModOfficialListEntry(
    repo: repo,
    name: 'Example',
    author: 'Anuken',
    lastUpdated: DateTime(2026, 10, 1),
    stars: 10,
    minGameVersion: '140',
    hasScripts: false,
    hasJava: hasJava,
    description: '',
  );

  ModRelease release(
    String tag, {
    List<GithubApiReleaseAsset> assets = const [],
    String? name,
  }) => ModRelease(
    name: name ?? tag,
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

  group('按来源精确匹配', () {
    test('没记来源 → 补不了（不按名字猜）', () {
      final decision = decideModFill(
        mod: missingMod(source: null),
        officialList: [listEntry()],
        releases: [release('v1.2.3', assets: [asset('example.zip', 100)])],
      );

      expect(decision.isPlan, isFalse);
      expect(decision.skip, ModFillSkip.noSource);
    });

    test('官方列表里没这个仓库 → 补不了', () {
      final decision = decideModFill(
        mod: missingMod(source: 'someone/else'),
        officialList: [listEntry()],
        releases: [release('v1.2.3', assets: [asset('example.zip', 100)])],
      );

      expect(decision.skip, ModFillSkip.notInOfficialList);
    });

    test('仓库名大小写与空格不影响匹配', () {
      final decision = decideModFill(
        mod: missingMod(source: ' anuken/examplemod '),
        officialList: [listEntry(repo: 'Anuken/ExampleMod')],
        releases: [release('v1.2.3', assets: [asset('a.zip', 100)])],
      );

      expect(decision.isPlan, isTrue);
      expect(decision.plan!.entry.repo, 'Anuken/ExampleMod');
    });
  });

  group('按内部名找仓库', () {
    test('没记来源、但有内部名 → 按官方列表的 internalName 对上仓库', () {
      final decision = decideModFill(
        mod: missingMod(source: null, internalName: 'new-horizon'),
        officialList: [listEntry(repo: 'yuria-shikibe/newhorizonmod')],
        releases: [release('v1.2.3', assets: [asset('example.zip', 100)])],
        internalNameToRepo: const {
          'new-horizon': 'yuria-shikibe/newhorizonmod',
        },
      );

      expect(decision.isPlan, isTrue);
      expect(decision.plan!.entry.repo, 'yuria-shikibe/newhorizonmod');
    });

    test('内部名也对不上 → 还是只能自己装', () {
      final decision = decideModFill(
        mod: missingMod(source: null),
        officialList: [listEntry()],
        releases: [release('v1.2.3', assets: [asset('example.zip', 100)])],
        internalNameToRepo: const {'other-mod': 'Someone/Other'},
      );

      expect(decision.skip, ModFillSkip.noSource);
    });

    test('记了来源时优先用来源，不让内部名盖掉它', () {
      final decision = decideModFill(
        mod: missingMod(source: 'Anuken/ExampleMod'),
        officialList: [listEntry()],
        releases: [release('v1.2.3', assets: [asset('example.zip', 100)])],
        internalNameToRepo: const {'example': 'Someone/Else'},
      );

      expect(decision.plan!.entry.repo, 'Anuken/ExampleMod');
    });

    test('记的仓库不在官方列表时，改用内部名对应的官方仓库', () {
      final decision = decideModFill(
        mod: missingMod(
          source: 'Twcash/Tantros-test',
          internalName: 'aquarion',
        ),
        officialList: [listEntry(repo: 'twcash/aquarion')],
        releases: [release('v4.2.9', assets: [asset('aquarion.jar', 100)])],
        internalNameToRepo: const {'aquarion': 'twcash/aquarion'},
        officialRepos: {'twcash/aquarion'},
      );

      expect(decision.plan!.entry.repo, 'twcash/aquarion');
    });
  });

  group('挑产物', () {
    test('非 Java 的模组只认 .zip，取体积最大的那个', () {
      final decision = decideModFill(
        mod: missingMod(),
        officialList: [listEntry()],
        releases: [
          release('v1.2.3', assets: [
            asset('small.zip', 10),
            asset('example.jar', 999),
            asset('example.zip', 500),
          ]),
        ],
      );

      final plan = decision.plan!;
      expect(plan.kind, ModFillKind.zip);
      expect(plan.release!.assets[plan.mainAssetIndex].name, 'example.zip');
    });

    test('hasJava 的模组只认 .jar', () {
      final decision = decideModFill(
        mod: missingMod(),
        officialList: [listEntry(hasJava: true)],
        releases: [
          release('v1.2.3', assets: [
            asset('example.zip', 999),
            asset('example.jar', 500),
          ]),
        ],
      );

      final plan = decision.plan!;
      expect(plan.kind, ModFillKind.java);
      expect(plan.release!.assets[plan.mainAssetIndex].name, 'example.jar');
    });

    test('非 Java 模组一条 release 都没带合适产物 → 回落源码', () {
      final decision = decideModFill(
        mod: missingMod(),
        officialList: [listEntry()],
        releases: [release('v1.2.3', assets: [asset('example.jar', 500)])],
      );

      final plan = decision.plan!;
      expect(plan.kind, ModFillKind.source);
      expect(plan.release, isNull);
    });

    test('Java 模组没有编译产物 → 不排源码（装了也载入不了）', () {
      final decision = decideModFill(
        mod: missingMod(),
        officialList: [listEntry(hasJava: true)],
        releases: [release('v1.2.3', assets: [asset('example.zip', 500)])],
      );

      expect(decision.isPlan, isFalse);
      expect(decision.skip, ModFillSkip.noCompiledAsset);
    });

    test('Java 模组对齐原版按 API 顺序取首个 .jar，不按体积误选更大的 server 包', () {
      final decision = decideModFill(
        mod: missingMod(source: 'xpdustry/claj', fileName: 'claj-client.jar'),
        officialList: [listEntry(repo: 'xpdustry/claj', hasJava: true)],
        releases: [
          release('v2.3.3', assets: [
            asset('claj-client.jar', 345 * 1024),
            asset('claj-server.jar', 1470 * 1024),
          ]),
        ],
      );

      final plan = decision.plan!;
      expect(plan.kind, ModFillKind.java);
      expect(plan.mainAssetIndex, 0);
      expect(plan.release!.assetsOfType('.jar').map((e) => e.name), [
        'claj-client.jar',
        'claj-server.jar',
      ]);
    });

    test('Java 模组对齐原版优先选 dexed 开头的 .jar，即使它排在后面且体积更小', () {
      final decision = decideModFill(
        mod: missingMod(),
        officialList: [listEntry(hasJava: true)],
        releases: [
          release('v1.0.0', assets: [
            asset('example-desktop.jar', 900),
            asset('dexed-example.jar', 400),
            asset('example-server.jar', 1500),
          ]),
        ],
      );

      final plan = decision.plan!;
      expect(plan.mainAssetIndex, 1);
      expect(plan.release!.assetsOfType('.jar').map((e) => e.name), [
        'dexed-example.jar',
        'example-desktop.jar',
        'example-server.jar',
      ]);
    });

    test('release 列表为空 → 回落源码', () {
      final decision = decideModFill(
        mod: missingMod(),
        officialList: [listEntry()],
        releases: const [],
      );

      expect(decision.plan!.kind, ModFillKind.source);
    });
  });

  group('尽量装回当时的版本', () {
    test('优先用 tag 带版本号的那条 release', () {
      final decision = decideModFill(
        mod: missingMod(version: '1.2.3'),
        officialList: [listEntry()],
        releases: [
          release('v2.0.0', assets: [asset('new.zip', 100)]),
          release('v1.2.3', assets: [asset('old.zip', 50)]),
        ],
      );

      final plan = decision.plan!;
      expect(plan.versionMatched, isTrue);
      expect(plan.release!.tag, 'v1.2.3');
      expect(plan.release!.assets[plan.mainAssetIndex].name, 'old.zip');
    });

    test('名字里带版本号也算（`Release 1.2.3`）', () {
      final decision = decideModFill(
        mod: missingMod(version: '1.2.3'),
        officialList: [listEntry()],
        releases: [
          release('latest', name: 'Release 1.2.3', assets: [asset('x.zip', 10)]),
        ],
      );

      expect(decision.plan!.versionMatched, isTrue);
    });

    test('tag 只是版本号多一位（`v3.0.1`）也算对上', () {
      final decision = decideModFill(
        mod: missingMod(version: '3.0'),
        officialList: [listEntry()],
        releases: [
          release('v4.0.0', assets: [asset('new.zip', 10)]),
          release('v3.0.1', assets: [asset('old.zip', 10)]),
        ],
      );

      expect(decision.plan!.release!.tag, 'v3.0.1');
      expect(decision.plan!.versionMatched, isTrue);
    });

    test('不会把 `3.0` 错对到 `13.0.2`（按数字段比，不做字面包含）', () {
      final decision = decideModFill(
        mod: missingMod(version: '3.0'),
        officialList: [listEntry()],
        releases: [
          release('v13.0.2', assets: [asset('a.zip', 10)]),
          release('v12.0.0', assets: [asset('b.zip', 10)]),
        ],
      );

      expect(decision.plan!.versionMatched, isFalse);
      expect(decision.plan!.release!.tag, 'v13.0.2', reason: '对不上就退回最新');
    });

    test('带版本号那条没有合适产物时，退回最新的一条可用 release', () {
      final decision = decideModFill(
        mod: missingMod(version: '1.2.3'),
        officialList: [listEntry(hasJava: true)],
        releases: [
          release('v2.0.0', assets: [asset('new.jar', 100)]),
          release('v1.2.3', assets: [asset('old.zip', 50)]),
        ],
      );

      final plan = decision.plan!;
      expect(plan.versionMatched, isFalse);
      expect(plan.release!.tag, 'v2.0.0');
    });

    test('云清单没记版本号时直接用最新那条', () {
      final decision = decideModFill(
        mod: missingMod(version: null),
        officialList: [listEntry()],
        releases: [
          release('v2.0.0', assets: [asset('new.zip', 100)]),
          release('v1.0.0', assets: [asset('old.zip', 50)]),
        ],
      );

      expect(decision.plan!.release!.tag, 'v2.0.0');
      expect(decision.plan!.versionMatched, isFalse);
    });

    test('清单里是占位的 `0` 时不当版本用（不然会误中 4.0.2）', () {
      final decision = decideModFill(
        mod: missingMod(version: '0'),
        officialList: [listEntry()],
        releases: [
          release('v4.0.2', assets: [asset('a.zip', 100)]),
          release('v3.9.0', assets: [asset('b.zip', 50)]),
        ],
      );

      expect(decision.plan!.release!.tag, 'v4.0.2');
      expect(decision.plan!.versionMatched, isFalse);
    });
  });

  group('计划里的落点', () {
    test('沿用云清单里的文件名（恢复后与包里记录一致）', () {
      final decision = decideModFill(
        mod: missingMod(fileName: '原本的名字.jar'),
        officialList: [listEntry()],
        releases: [release('v1.2.3', assets: [asset('whatever.zip', 10)])],
      );

      expect(decision.plan!.fileName, '原本的名字.jar');
    });
  });
}
