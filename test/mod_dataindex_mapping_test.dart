import 'package:copper_launcher/core/app_constant.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

DataIndexModEntry _entry({
  String modType = 'js',
  String minGameVersion = '146',
  List<GameVersionRange> ranges = const [],
  String? iconUrl,
  bool? hasIcon,
  String? iconHash,
  String? releasesPath,
  DateTime? releaseUpdatedAt,
  DateTime? commitUpdatedAt,
  DateTime? releaseDataUpdatedAt,
  int stars = 42,
  int totalDownloads = 1234,
  Map<String, int> ranks = const {},
}) {
  return DataIndexModEntry(
    repo: 'owner/sample-mod',
    internalName: 'sample-mod',
    name: '示例模组',
    author: '作者',
    description: '简介',
    modType: modType,
    version: '2.0.0',
    minGameVersion: minGameVersion,
    gameVersionRanges: ranges,
    iconUrl: iconUrl,
    hasIcon: hasIcon,
    iconHash: iconHash,
    releasesPath: releasesPath,
    pages: const [],
    releaseCount: 3,
    tagCount: 3,
    stars: stars,
    totalDownloads: totalDownloads,
    allAssetsDownloads: totalDownloads,
    releaseUpdatedAt: releaseUpdatedAt,
    commitUpdatedAt: commitUpdatedAt,
    releaseDataUpdatedAt: releaseDataUpdatedAt,
    score: null,
    ranks: ranks,
  );
}

DataIndexModVersion _version({
  String tag = 'v2.0.0',
  String kind = 'release',
  String modType = 'js',
  String modVersion = '2.0.0',
  String minGameVersion = '154',
  List<GameVersionRange> ranges = const [],
  String? downloadUrl = 'https://example.com/releases/v2.0.0.zip',
  int? sizeBytes = 2048,
  int? downloadCount = 77,
  bool prerelease = false,
  bool removed = false,
  String? releasedAt = '2026-01-02T03:04:05Z',
  String? committedAt = '2026-01-02T02:00:00Z',
}) => DataIndexModVersion(
  tag: tag,
  kind: kind,
  modType: modType,
  modVersion: modVersion,
  minGameVersion: minGameVersion,
  gameVersionRanges: ranges,
  downloadUrl: downloadUrl,
  sizeBytes: sizeBytes,
  downloadCount: downloadCount,
  prerelease: prerelease,
  removed: removed,
  removedAt: removed ? '2026-02-01T00:00:00Z' : null,
  releasedAt: releasedAt,
  committedAt: committedAt,
);

void main() {
  group('ModOfficialListEntry.fromDataIndex', () {
    test('modType 映射：java / js / json → hasJava / hasScripts', () {
      final java = ModOfficialListEntry.fromDataIndex(
        _entry(modType: 'java'),
      );
      expect(java.hasJava, isTrue);
      expect(java.hasScripts, isFalse);

      final js = ModOfficialListEntry.fromDataIndex(_entry(modType: 'js'));
      expect(js.hasJava, isFalse);
      expect(js.hasScripts, isTrue);

      final json = ModOfficialListEntry.fromDataIndex(_entry(modType: 'json'));
      expect(json.hasJava, isFalse);
      expect(json.hasScripts, isFalse);
    });

    test('基础字段映射：repo / name / author / description / stars / 下载量 / 版本门槛', () {
      final entry = ModOfficialListEntry.fromDataIndex(
        _entry(
          minGameVersion: '146',
          stars: 99,
          totalDownloads: 8888,
          releasesPath: 'releases/owner/sample-mod.json',
        ),
      );
      expect(entry.repo, 'owner/sample-mod');
      expect(entry.name, '示例模组');
      expect(entry.author, '作者');
      expect(entry.description, '简介');
      expect(entry.stars, 99);
      expect(entry.totalDownloads, 8888);
      expect(entry.minGameVersion, '146');
      expect(entry.releasesPath, 'releases/owner/sample-mod.json');
    });

    test('更新时间回退：releaseUpdatedAt > commitUpdatedAt > releaseDataUpdatedAt > epoch', () {
      final released = DateTime.utc(2026, 1, 1);
      final committed = DateTime.utc(2026, 2, 2);
      final dataUpdated = DateTime.utc(2026, 3, 3);

      final withRelease = ModOfficialListEntry.fromDataIndex(
        _entry(
          releaseUpdatedAt: released,
          commitUpdatedAt: committed,
          releaseDataUpdatedAt: dataUpdated,
        ),
      );
      expect(withRelease.lastUpdated, released);

      final withCommit = ModOfficialListEntry.fromDataIndex(
        _entry(commitUpdatedAt: committed, releaseDataUpdatedAt: dataUpdated),
      );
      expect(withCommit.lastUpdated, committed);

      final withData = ModOfficialListEntry.fromDataIndex(
        _entry(releaseDataUpdatedAt: dataUpdated),
      );
      expect(withData.lastUpdated, dataUpdated);

      final none = ModOfficialListEntry.fromDataIndex(_entry());
      expect(none.lastUpdated.millisecondsSinceEpoch, 0);
    });

    test('图标：相对路径拼 dataIndexRawBase、http 原样、缺失回落旧官方图标地址', () {
      final relative = ModOfficialListEntry.fromDataIndex(
        _entry(iconUrl: 'icons/owner_sample-mod.png', hasIcon: true),
      );
      expect(
        relative.iconUrl,
        '${dataIndexRawBase}icons/owner_sample-mod.png',
      );
      expect(
        relative.officialIconUrl,
        '${dataIndexRawBase}icons/owner_sample-mod.png',
      );

      final absolute = ModOfficialListEntry.fromDataIndex(
        _entry(iconUrl: 'https://cdn.example.com/icon.png', hasIcon: true),
      );
      expect(absolute.officialIconUrl, 'https://cdn.example.com/icon.png');

      final missing = ModOfficialListEntry.fromDataIndex(_entry(hasIcon: false));
      expect(missing.iconUrl, isNull);
      expect(
        missing.officialIconUrl,
        '$githubModIconBase/owner_sample-mod',
      );
      expect(missing.hasIcon, isFalse);

      final derived = ModOfficialListEntry.fromDataIndex(
        _entry(iconUrl: 'icons/x.png'),
      );
      expect(derived.hasIcon, isTrue);
    });

    test('图标 hash / 热度排名 / 适配区间透传', () {
      final ranges = const [GameVersionRange(from: '154', to: '160.7')];
      final entry = ModOfficialListEntry.fromDataIndex(
        _entry(
          iconHash: 'abc123',
          ranges: ranges,
          ranks: const {'heat': 7, 'stars': 2},
        ),
      );
      expect(entry.iconHash, 'abc123');
      expect(entry.heatRank, 7);
      expect(entry.gameVersionRanges.single.from, '154');
      expect(entry.gameVersionRanges.single.to, '160.7');
    });

    test('ranks 透传：全部分区排名 + heatRank 兼容', () {
      const ranks = {
        'recommended': 1,
        'heat': 8,
        'updated': 69,
        'downloads': 1124,
        'stars': 596,
        'newest': 20,
      };
      final entry = ModOfficialListEntry.fromDataIndex(_entry(ranks: ranks));
      expect(entry.ranks, ranks);
      expect(entry.ranks['downloads'], 1124);
      expect(entry.ranks['recommended'], 1);
      // heatRank 由 ranks['heat'] 兼容保留
      expect(entry.heatRank, 8);
    });

    test('旧上游没有 ranks → 空 map / heatRank 为 null', () {
      final entry = ModOfficialListEntry.fromDataIndex(_entry());
      expect(entry.ranks, isEmpty);
      expect(entry.heatRank, isNull);
    });

    test('resolveDataIndexUrl：空 / 绝对 / 相对（含前导斜杠）', () {
      expect(resolveDataIndexUrl(null), isNull);
      expect(resolveDataIndexUrl('  '), isNull);
      expect(resolveDataIndexUrl('https://a.com/x'), 'https://a.com/x');
      expect(resolveDataIndexUrl('/icons/a.png'), '${dataIndexRawBase}icons/a.png');
      expect(resolveDataIndexUrl('icons/a.png'), '${dataIndexRawBase}icons/a.png');
    });
  });

  group('ModRelease.fromDataIndexVersion / listFromDataIndexVersions', () {
    test('版本字段与 assets 映射：downloadUrl / size / count / 文件名', () {
      final release = ModRelease.fromDataIndexVersion(
        _version(downloadUrl: 'https://example.com/files/mod-2.0.0.zip'),
        isJava: false,
      );
      expect(release.name, '2.0.0');
      expect(release.tag, 'v2.0.0');
      expect(release.releaseDate, '2026-01-02T03:04:05Z');
      expect(release.minGameVersion, '154');
      expect(release.assets, hasLength(1));
      expect(release.assets.single.url, 'https://example.com/files/mod-2.0.0.zip');
      expect(release.assets.single.size, 2048);
      expect(release.assets.single.downloadCount, 77);
      expect(release.assets.single.name, 'mod-2.0.0.zip');
      // 非 Java 模组下载任务按 .zip 后缀选资产
      expect(release.assetsOfType('.zip'), hasLength(1));
    });

    test('无下载地址时 assets 为空，且不抛异常', () {
      final release = ModRelease.fromDataIndexVersion(
        _version(downloadUrl: null, sizeBytes: null, downloadCount: null),
        isJava: true,
      );
      expect(release.assets, isEmpty);
      expect(release.minGameVersion, '154');
    });

    test('下载地址没有后缀时按类型补 .jar / .zip', () {
      final java = ModRelease.fromDataIndexVersion(
        _version(tag: 'v1.0.0', downloadUrl: 'https://example.com/download?id=1'),
        isJava: true,
      );
      expect(java.assets.single.name, 'v1.0.0.jar');

      final zip = ModRelease.fromDataIndexVersion(
        _version(
          tag: 'v1.0.0-rc 1',
          downloadUrl: 'https://example.com/download?id=2',
        ),
        isJava: false,
      );
      expect(zip.assets.single.name, endsWith('.zip'));
      expect(zip.assets.single.name, isNot(contains(' ')));
    });

    test('已有 .jar / .zip 后缀的地址保留原文件名', () {
      final release = ModRelease.fromDataIndexVersion(
        _version(downloadUrl: 'https://example.com/a/b/mod.jar'),
        isJava: true,
      );
      expect(release.assets.single.name, 'mod.jar');
      expect(release.assetsOfType('.jar'), hasLength(1));
    });

    test('modVersion 为空时 name 回退 tag；日期回退 committedAt', () {
      final release = ModRelease.fromDataIndexVersion(
        _version(
          tag: 'v9.9.9',
          modVersion: '',
          releasedAt: null,
          committedAt: '2026-05-05T00:00:00Z',
        ),
        isJava: false,
      );
      expect(release.name, 'v9.9.9');
      expect(release.releaseDate, '2026-05-05T00:00:00Z');
    });

    test('listFromDataIndexVersions 过滤 removed 并保持顺序', () {
      final listed = ModRelease.listFromDataIndexVersions(
        [
          _version(tag: 'v3.0.0'),
          _version(tag: 'v2.0.0', removed: true),
          _version(tag: 'v1.0.0'),
        ],
        isJava: false,
      );
      expect(listed.map((release) => release.tag), ['v3.0.0', 'v1.0.0']);
      // 被删除的留档版本不会再出现在下载候选里
      expect(listed.expand((release) => release.assets), hasLength(2));
    });

    test('版本适配区间透传', () {
      const ranges = [GameVersionRange(from: '154.2', to: '160.7')];
      final release = ModRelease.fromDataIndexVersion(
        _version(ranges: ranges, minGameVersion: '154'),
        isJava: true,
      );
      expect(release.gameVersionRanges.single.from, '154.2');
      expect(release.gameVersionRanges.single.contains('160.7'), isTrue);
      expect(release.gameVersionRanges.single.contains('147'), isFalse);
    });
  });

  group('统一版本支持判断（区间优先、无区间回落旧口径）', () {
    const range154to160 = GameVersionRange(from: '154', to: '160.7');
    const range120to136 = GameVersionRange(from: '120', to: '136');

    bool? resolve({
      List<GameVersionRange> ranges = const [],
      String targetVersion = '160.7',
      double? targetVersionNumber = 160,
      int legacyThreshold = 136,
      String? minGameVersion = '154',
    }) {
      return resolveGameVersionSupport(
        ranges: ranges,
        targetVersion: targetVersion,
        targetVersionNumber: targetVersionNumber,
        legacyThreshold: legacyThreshold,
        minGameVersion: minGameVersion,
      );
    }

    test('区间命中 → 支持，即使 minGameVersion 旧口径会判否', () {
      expect(
        resolve(
          ranges: const [range154to160],
          targetVersion: '160.7',
          minGameVersion: '170',
        ),
        isTrue,
      );
      // 区间下界内的中间版本
      expect(
        resolve(ranges: const [range154to160], targetVersion: '154'),
        isTrue,
      );
    });

    test('区间未命中 → 不支持，即使 minGameVersion 旧口径会判支持', () {
      expect(
        resolve(
          ranges: const [range120to136],
          targetVersion: '160.7',
          minGameVersion: '120',
        ),
        isFalse,
      );
    });

    test('无区间 → 回落到旧「最低版本 + 门禁」口径', () {
      expect(resolve(minGameVersion: '154'), isTrue);
      expect(resolve(minGameVersion: '120'), isFalse);
      expect(resolve(minGameVersion: '161'), isFalse);
      // Java 与脚本的门禁下界不同：120 在 Java 门禁下也算不支持
      expect(
        resolve(minGameVersion: '130', legacyThreshold: 136),
        isFalse,
      );
      expect(
        resolve(minGameVersion: '136', legacyThreshold: 136),
        isTrue,
      );
    });

    test('无法判断 → null：目标版本数值缺失 / 最低版本读不出', () {
      expect(resolve(targetVersionNumber: null), isNull);
      expect(resolve(minGameVersion: '157.1，'), isNull);
      expect(resolve(minGameVersion: ''), isNull);
    });

    test('有区间但目标版本字符串为空 → 回落旧口径', () {
      expect(
        resolve(ranges: const [range154to160], targetVersion: ''),
        isTrue,
      );
    });

    test('区间边界：闭区间两端都算支持', () {
      expect(
        resolve(ranges: const [range154to160], targetVersion: '154'),
        isTrue,
      );
      expect(
        resolve(ranges: const [range154to160], targetVersion: '160.7'),
        isTrue,
      );
      expect(
        resolve(ranges: const [range154to160], targetVersion: '160.8'),
        isFalse,
      );
    });

    test('formatGameVersionRanges：纯区间 `xxx-xxx`（单段 / 多段 / 超段 / 空）', () {
      expect(formatGameVersionRanges(const []), '');
      expect(formatGameVersionRanges(const [range154to160]), '154-160.7');
      expect(
        formatGameVersionRanges(
          const [range154to160, range120to136],
          maxSegments: 2,
        ),
        '120-136 / 154-160.7',
      );
      const third = GameVersionRange(from: '163', to: '170');
      expect(
        formatGameVersionRanges(
          const [range154to160, range120to136, third],
          maxSegments: 2,
        ),
        '120-136 / 154-160.7 等 3 段',
      );
    });

    test('formatFallbackMinGameVersion：无区间回落最简 `154+`，读不出为空', () {
      expect(formatFallbackMinGameVersion('154'), '154+');
      expect(formatFallbackMinGameVersion(' v154 '), '154+');
      expect(formatFallbackMinGameVersion(''), '');
      expect(formatFallbackMinGameVersion(null), '');
    });

    test('formatDownloadCount：999 / 1.2k / 12.3k / 1.2m，空按 0', () {
      expect(formatDownloadCount(null), '0');
      expect(formatDownloadCount(-5), '0');
      expect(formatDownloadCount(0), '0');
      expect(formatDownloadCount(999), '999');
      expect(formatDownloadCount(1000), '1k');
      expect(formatDownloadCount(1200), '1.2k');
      expect(formatDownloadCount(12345), '12.3k');
      expect(formatDownloadCount(1200000), '1.2m');
    });

    test('normalizeGameVersion / parseGameVersionNumber', () {
      expect(normalizeGameVersion(' v160.7 '), '160.7');
      expect(normalizeGameVersion(null), '');
      expect(parseGameVersionNumber('v154'), 154);
      expect(parseGameVersionNumber('154.2'), 154.2);
      expect(parseGameVersionNumber('157.1，'), isNull);
      expect(parseGameVersionNumber(''), isNull);
    });
  });

  group('2026-12 新 schema（defaultSort=heat、explore、版本文件缺字段）', () {
    const newIndexJson = r'''
{
  "formatVersion": "3",
  "generatedAt": "2026-12-11T10:00:00Z",
  "source": "github",
  "skipped": 2,
  "defaultSort": "heat",
  "sortOptions": [
    {"key": "heat", "label": "热度"},
    {"key": "explore", "label": "探索"},
    {"key": "updated", "label": "最近更新"},
    {"key": "downloads", "label": "下载量"},
    {"key": "stars", "label": "星标"},
    {"key": "newest", "label": "最新发布"}
  ],
  "mods": [
    {
      "repo": "owner/new-mod",
      "name": "新模组",
      "namePlain": "新模组",
      "author": "作者",
      "description": "简介",
      "modType": "js",
      "version": "1.0.0",
      "minGameVersion": "146",
      "iconUrl": "icons/owner_new-mod.png",
      "iconHash": "hash-1",
      "releasesPath": "releases/owner/new-mod.json",
      "stars": 12,
      "totalDownloads": 345,
      "score": {"downloadsScore": 0.1, "starsScore": 0.2, "updateScore": 0.3, "penaltyScore": 0, "newModMultiplier": 1.1, "recommendVisible": true},
      "ranks": {"heat": 1, "explore": 2, "updated": 3, "downloads": 4, "stars": 5, "newest": 6}
    }
  ]
}
''';

    const newReleasesJson = r'''
{
  "formatVersion": "3",
  "repo": "owner/new-mod",
  "generatedAt": "2026-12-11T10:00:00Z",
  "modType": "js",
  "meta": {},
  "versions": [
    {
      "tag": "v1.0.0",
      "kind": "release",
      "modType": "js",
      "modVersion": "1.0.0",
      "minGameVersion": "146",
      "gameVersionRanges": [{"from": "146", "to": "160.7"}],
      "downloadUrl": "https://example.com/files/new-mod-v1.0.0.zip",
      "committedAt": "2026-12-01T00:00:00Z"
    }
  ]
}
''';

    test('index 新顶层字段 + 排序项/ranks 新键解析（无 recommended）', () {
      final index = DataIndexModIndex.parse(newIndexJson);
      expect(index, isNotNull);
      expect(index!.formatVersion, '3');
      expect(index.defaultSort, 'heat');
      expect(index.generatedAt, DateTime.utc(2026, 12, 11, 10));
      expect(index.source, 'github');
      expect(index.skipped, 2);
      expect(index.sortOptions.map((option) => option.key), [
        'heat',
        'explore',
        'updated',
        'downloads',
        'stars',
        'newest',
      ]);
      expect(index.sortOptions.map((option) => option.label), [
        '热度',
        '探索',
        '最近更新',
        '下载量',
        '星标',
        '最新发布',
      ]);
      expect(
        index.sortOptions.any((option) => option.key == 'recommended'),
        isFalse,
      );

      final entry = index.mods.single;
      expect(entry.ranks.keys, containsAll(index.sortOptions.map((o) => o.key)));
      expect(entry.ranks.containsKey('recommended'), isFalse);
      expect(entry.ranks['explore'], 2);
      expect(entry.totalDownloads, 345);

      final mapped = ModOfficialListEntry.fromDataIndex(entry);
      expect(mapped.ranks['heat'], 1);
      expect(mapped.ranks['explore'], 2);
      expect(mapped.heatRank, 1);
      expect(mapped.totalDownloads, 345);
    });

    test('版本文件新 schema：缺 sizeBytes/downloadCount/removed/releasedAt 不伪造 0', () {
      final releases = DataIndexModReleases.parse(newReleasesJson);
      expect(releases, isNotNull);
      expect(releases!.repo, 'owner/new-mod');
      expect(releases.count, isNull, reason: '新 schema 顶层无 count');
      expect(releases.pages, isEmpty, reason: '新 schema 顶层无 pages');
      expect(
        releases.gameVersionRanges,
        isEmpty,
        reason: '新 schema 顶层无区间并集',
      );

      final version = releases.versions.single;
      expect(version.tag, 'v1.0.0');
      expect(version.downloadUrl, isNotNull);
      expect(version.sizeBytes, isNull, reason: '缺失 = 未知，不是 0');
      expect(version.downloadCount, isNull, reason: '缺失 = 未知，不是 0');
      expect(version.prerelease, isFalse);
      expect(version.removed, isFalse);
      expect(version.releasedAt, isNull);
      expect(version.committedAt, isNotNull);
      expect(version.gameVersionRanges.single.from, '146');
    });

    test('ModRelease 映射：缺失体积/下载量保留 null（未知），版本不被 removed 过滤', () {
      final releases = DataIndexModReleases.parse(newReleasesJson)!;
      final list = ModRelease.listFromDataIndexVersions(
        releases.versions,
        isJava: false,
      );
      expect(list, hasLength(1), reason: '新 schema 无 removed 字段 → 默认保留');
      final release = list.single;
      expect(release.tag, 'v1.0.0');
      expect(release.name, '1.0.0');
      expect(release.releaseDate, '2026-12-01T00:00:00Z');
      expect(release.downloadCount, isNull, reason: '未知下载量不应被映射成 0');
      expect(release.sizeBytes, isNull, reason: '未知体积不应被映射成 0');
      expect(release.downloadCount, isNot(0));
      expect(release.sizeBytes, isNot(0));
      // assets 仍保留下载地址与可解析文件名，供下载任务使用
      expect(release.assets.single.url, contains('new-mod-v1.0.0.zip'));
      expect(release.assets.single.name, endsWith('.zip'));
      expect(release.assetsOfType('.zip'), hasLength(1));
    });
  });
}
