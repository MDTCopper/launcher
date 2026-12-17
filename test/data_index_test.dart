import 'dart:io';

import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/data_index/data_index_client.dart';
import 'package:copper_launcher/data/net/data_index/data_index_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GameVersionRange', () {
    test('两端都包含', () {
      const range = GameVersionRange(from: '154', to: '160.7');
      expect(range.contains('154'), isTrue);
      expect(range.contains('160.7'), isTrue);
      expect(range.contains('158.1'), isTrue);
      expect(range.contains('153.9'), isFalse);
      expect(range.contains('161'), isFalse);
      expect(range.contains(''), isFalse);
    });

    test('缺 from / to 的区间解析不出来', () {
      expect(GameVersionRange.fromJson({'from': '154'}), isNull);
      expect(GameVersionRange.fromJson('x'), isNull);
      expect(
        GameVersionRange.fromJson({'from': '154', 'to': '160'})?.to,
        '160',
      );
    });
  });

  group('DataIndexModEntry / 索引解析', () {
    final indexContent = '''
{
  "formatVersion": 3,
  "mods": [
    {
      "repo": "a/example",
      "internalName": "example-mod",
      "name": "Example Mod",
      "namePlain": "Example Mod",
      "authorPlain": "Tester",
      "descriptionPlain": "desc",
      "modType": "java",
      "version": "1.2.3",
      "minGameVersion": "146",
      "gameVersionRanges": [{"from": "146", "to": "160.7"}],
      "stars": 7,
      "iconUrl": "https://example.invalid/icon.png",
      "releasesPath": "releases/a/example.json",
      "pages": [
        {"page": 1, "count": 1, "gameVersionRanges": [], "path": "releases/a/example.json"},
        {"page": 2, "count": 1, "path": "releases/a/example/page-2.json"}
      ],
      "releaseCount": 1,
      "tagCount": 0,
      "totalDownloads": 12,
      "releaseUpdatedAt": "2026-10-01T00:00:00Z",
      "commitUpdatedAt": "not-a-date",
      "score": {
        "downloadsScore": 0.25,
        "starsScore": 0.4,
        "updateScore": 0.5,
        "penaltyScore": 0,
        "newModMultiplier": 1.1,
        "recommendVisible": true
      },
      "ranks": {"recommended": 2, "heat": 3, "updated": 9}
    },
    {
      "repo": "b/no-internal-name",
      "name": "No Internal Name",
      "version": "0.1"
    }
  ],
  "sortOptions": [{"key": "updated", "label": "最近更新"}],
  "defaultSort": "updated"
}
''';

    test('解析字段', () {
      final index = DataIndexModIndex.parse(indexContent);
      expect(index, isNotNull);
      expect(index!.formatVersion, '3');
      expect(index.mods, hasLength(2));
      expect(index.defaultSort, 'updated');
      expect(index.sortOptions.single.key, 'updated');

      final example = index.findByInternalName('example-mod');
      expect(example, isNotNull);
      expect(example!.repo, 'a/example');
      expect(example.name, 'Example Mod');
      expect(example.author, 'Tester');
      expect(example.version, '1.2.3');
      expect(example.isJava, isTrue);
      expect(example.stars, 7);
      expect(example.totalDownloads, 12);
      expect(example.gameVersionRanges.single.from, '146');
      expect(example.pages, hasLength(2));
      expect(example.pages.last.path, 'releases/a/example/page-2.json');
      expect(example.ranks['heat'], 3);
      expect(example.ranks['recommended'], 2);
      expect(example.score, isNotNull);
      expect(example.score!.downloadsScore, 0.25);
      expect(example.score!.newModMultiplier, 1.1);
      expect(example.recommendVisible, isTrue);
      expect(example.releaseUpdatedAt, isNotNull);
      expect(example.commitUpdatedAt, isNull);
    });

    test('缺内部名时按名字推：小写、空格换 -', () {
      final index = DataIndexModIndex.parse(indexContent)!;
      final derived = index.findByInternalName('no-internal-name');
      expect(derived, isNotNull);
      expect(derived!.releasesPath, isNull);
      expect(derived.modType, '');
    });

    test('坏 JSON / 没有 mods 不崩', () {
      expect(DataIndexModIndex.parse('not json'), isNull);
      expect(DataIndexModIndex.parse('{"mods": 3}')!.mods, isEmpty);
    });

    test('同名不同仓库：findAll 全给，find 取第一个', () {
      const content = '''
{"mods": [
  {"repo": "a/dup", "internalName": "dup", "name": "Dup", "version": "1.0"},
  {"repo": "b/dup", "internalName": "dup", "name": "Dup", "version": "2.0"}
]}
''';
      final index = DataIndexModIndex.parse(content)!;
      expect(index.findAllByInternalName('dup'), hasLength(2));
      expect(index.findAllByInternalName('dup').last.repo, 'b/dup');
      expect(index.findByInternalName('dup')!.repo, 'a/dup');
      expect(index.findAllByInternalName('missing'), isEmpty);
    });
  });

  group('DataIndexModReleases', () {
    final releasesContent = '''
{
  "formatVersion": 3,
  "repo": "a/example",
  "modType": "java",
  "versions": [
    {"tag": "1.3", "kind": "release", "modVersion": "1.3", "gameVersionRanges": [{"from": "160", "to": "160.7"}], "downloadUrl": "https://example.invalid/1.3.jar", "sizeBytes": 10},
    {"tag": "1.2", "kind": "release", "modVersion": "1.2", "gameVersionRanges": [{"from": "146", "to": "160.7"}], "downloadUrl": "https://example.invalid/1.2.jar"},
    {"tag": "1.1", "kind": "release", "modVersion": "1.1", "removed": true, "downloadUrl": "https://example.invalid/1.1.jar"},
    {"tag": "1.0", "kind": "tag", "modVersion": "1.0", "gameVersionRanges": [{"from": "146", "to": "160.7"}]}
  ]
}
''';

    test('版本顺序 / 可下载 / 兼容判定', () {
      final releases = DataIndexModReleases.parse(releasesContent)!;
      expect(releases.versions, hasLength(4));
      expect(releases.repo, 'a/example');
      expect(releases.versions.map((v) => v.tag), ['1.3', '1.2', '1.1', '1.0']);

      // 1.3 只适配 160 段，1.2 从 146 起
      expect(releases.versions[0].supportsGameVersion('160.7'), isTrue);
      expect(releases.versions[0].supportsGameVersion('154'), isFalse);
      expect(releases.versions[1].supportsGameVersion('154'), isTrue);

      // 已删除 / 没有下载地址的版本不算可下载
      expect(releases.versions[2].downloadable, isFalse);
      expect(releases.versions[3].downloadable, isFalse);
      expect(releases.versions[0].downloadable, isTrue);
    });

    test('区间缺失时退到最低版本要求', () {
      final version = DataIndexModVersion.fromJson({
        'tag': '2.0',
        'modVersion': '2.0',
        'minGameVersion': '150',
        'downloadUrl': 'https://example.invalid/2.0.jar',
      })!;
      expect(version.supportsGameVersion('154'), isTrue);
      expect(version.supportsGameVersion('149'), isFalse);
      expect(version.supportsGameVersion(null), isTrue);
    });
  });

  group('DataIndexClient 路径与缓存', () {
    test('相对路径规范化；拒绝绝对路径与越界', () {
      expect(
        DataIndexClient.safeRelativePath(r'releases\a\b.json'),
        'releases/a/b.json',
      );
      expect(
        DataIndexClient.safeRelativePath('releases/a/../b.json'),
        'releases/b.json',
      );
      expect(DataIndexClient.safeRelativePath('../index.json'), isNull);
      expect(DataIndexClient.safeRelativePath('/index.json'), isNull);
      expect(DataIndexClient.safeRelativePath('C:/index.json'), isNull);
      expect(DataIndexClient.safeRelativePath('  '), isNull);
    });

    test('缓存未过期时直接读缓存，不联网', () async {
      final cacheDir = Directory(AppPaths.dataIndexCache);
      await cacheDir.create(recursive: true);
      final cacheFile = File(
        '${AppPaths.dataIndexCache}${Platform.pathSeparator}mindustry${Platform.pathSeparator}versions.json',
      );
      await cacheFile.parent.create(recursive: true);
      await cacheFile.writeAsString('cached-content');

      final content = await DataIndexClient.loadText(
        'mindustry/versions.json',
        maxAge: const Duration(hours: 1),
      );
      expect(content, 'cached-content');
    });
  });
}
