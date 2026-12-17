// MindustryVersionSnapshot 测试：
// - parse：快照是 API release 精简版（对象包装 / 裸数组都认），单条坏了不拖垮整份
// - merge：同 tag 以 API 为准，快照补更老的版本，API 列表排在前面

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:copper_launcher/data/net/mindustry/mindustry_release_list_snapshot.dart';
import 'package:copper_launcher/data/net/mindustry/mindustry_release.dart';
import 'package:copper_launcher/util/mindustry_version_era.dart';

Map<String, dynamic> releaseJson(String tag) {
  return {
    'name': 'v8 Build ${tag.replaceFirst('v', '')}',
    'tag_name': tag,
    'published_at': '2026-01-01T00:00:00Z',
    'body': '',
    // 快照里必须保留 reactions 键：null 会被当成 be 版
    'reactions': {'total_count': 0},
    'assets': [
      {
        'name': 'Mindustry.jar',
        'size': 100,
        'download_count': 0,
        'browser_download_url': 'https://example.com/$tag/Mindustry.jar',
      },
    ],
  };
}

String snapshotJson(List<Map<String, dynamic>> releases) {
  return jsonEncode({'update_time': '2026-01-01', 'releases': releases});
}

void main() {
  group('MindustryVersionSnapshot.parse', () {
    test('解析对象包装的快照', () {
      final versions = MindustryReleaseListSnapshot.parse(
        snapshotJson([releaseJson('v159.7'), releaseJson('v88')]),
      );

      expect(versions.map((it) => it.tag), ['v159.7', 'v88']);
      expect(versions.first.name, 'v8 Build 159.7');
      expect(versions.first.releaseDate, '2026-01-01T00:00:00Z');
      expect(versions.first.isBe, isFalse);
      expect(versions.first.desktopJarAsset?.name, 'Mindustry.jar');
    });

    test('裸数组也认', () {
      final versions = MindustryReleaseListSnapshot.parse(
        jsonEncode([releaseJson('v88')]),
      );

      expect(versions.single.tag, 'v88');
    });

    test('空内容 / 非法 json 返回空列表', () {
      expect(MindustryReleaseListSnapshot.parse(null), isEmpty);
      expect(MindustryReleaseListSnapshot.parse('  '), isEmpty);
      expect(MindustryReleaseListSnapshot.parse('{不是 json'), isEmpty);
      expect(MindustryReleaseListSnapshot.parse('{"releases": null}'), isEmpty);
    });

    test('单条损坏时跳过该条，保留其余', () {
      final content = jsonEncode({
        'releases': [
          releaseJson('v159.7'),
          {'tag_name': 'v88'}, // 缺 name / assets，构造失败
          releaseJson('v87'),
        ],
      });

      final versions = MindustryReleaseListSnapshot.parse(content);

      expect(versions.map((it) => it.tag), ['v159.7', 'v87']);
    });
  });

  group('MindustryVersionSnapshot.merge', () {
    test('同 tag 以 API 为准，快照补更老的版本，API 排前面', () {
      final snapshot = MindustryReleaseListSnapshot.parse(
        snapshotJson([releaseJson('v97'), releaseJson('v88')]),
      );
      final latest = [
        MindustryRelease.fromGithubJson(releaseJson('v159.7')),
        MindustryRelease.fromGithubJson(releaseJson('v97')),
      ];

      final merged = MindustryReleaseListSnapshot.merge(snapshot, latest);

      expect(merged.map((it) => it.tag), ['v159.7', 'v97', 'v88']);
      expect(merged.length, 3);
    });

    test('API 为空时只剩快照内容', () {
      final snapshot = MindustryReleaseListSnapshot.parse(
        snapshotJson([releaseJson('v159.7'), releaseJson('v88')]),
      );

      final merged = MindustryReleaseListSnapshot.merge(snapshot, const []);

      expect(merged.map((it) => it.tag), ['v159.7', 'v88']);
    });
  });

  group('真实快照文件 remote/mindustry_versions.json', () {
    test('能解析、都算正式版、有 assets 的都能选出本体 jar、三个时代都有条目', () {
      final content = File('remote/mindustry_versions.json').readAsStringSync();
      final versions = MindustryReleaseListSnapshot.parse(content);

      expect(versions.length, greaterThan(100));
      expect(versions.every((it) => !it.isBe), isTrue);

      final withAssets = [
        for (final version in versions)
          if (version.assets.isNotEmpty) version,
      ];
      expect(withAssets.length, greaterThan(100));
      for (final version in withAssets) {
        expect(version.desktopJarAsset, isNotNull, reason: version.tag);
      }

      final eras = {for (final version in withAssets) version.era};
      expect(eras, containsAll(MindustryVersionEra.values));
    });
  });
}
