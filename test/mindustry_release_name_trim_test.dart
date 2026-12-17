// MindustryRelease 的 name 清洗测试：
// GitHub release 的 name 会带尾随空格，原样当下载页默认 tag 会带进版本目录名、
// 也会被 WindowsFileNameValidator 判成「首尾不能为空格」；解析层先 trim 掉

import 'package:copper_launcher/data/net/mindustry/mindustry_release.dart';
import 'package:flutter_test/flutter_test.dart';

/// 造一条 GitHub API / 快照形状的 release
Map<String, dynamic> githubJson({
  String name = 'v8 Build 159.7',
  String tag = 'v159.7',
}) => {
  'name': name,
  'tag_name': tag,
  'published_at': '2026-07-19T21:41:43Z',
  'body': '',
  'reactions': {'total_count': 0},
  'assets': [
    {
      'name': 'Mindustry.jar',
      'size': 86634761,
      'browser_download_url':
          'https://github.com/Anuken/Mindustry/releases/download/$tag/Mindustry.jar',
    },
  ],
};

/// 造一条国内 manifest 形状的 release；buildName 为 null 时整个字段不出现
Map<String, dynamic> manifestJson({
  String? buildName = 'v8 Build 159',
  String tag = 'v159',
}) => {
  'tag': tag,
  'build_name': ?buildName,
  'published_at': '2026-07-06T23:38:42Z',
  'assets': [
    {
      'file_name': 'Mindustry.jar',
      'size': 85175278,
      'platform': 'desktop',
      'download_url': '/d/Mindustry/v8/build-159-stable/Mindustry.jar',
    },
  ],
};

void main() {
  group('fromGithubJson', () {
    test('尾随空格去掉', () {
      final release = MindustryRelease.fromGithubJson(
        githubJson(name: '7.0 Build 146 '),
      );

      expect(release.name, '7.0 Build 146');
      expect(release.tag, 'v159.7', reason: 'tag 本来就干净，别动');
    });

    test('正常名不受影响', () {
      expect(
        MindustryRelease.fromGithubJson(
          githubJson(name: 'v8 Build 159.7'),
        ).name,
        'v8 Build 159.7',
      );
    });
  });

  group('fromManifestJson', () {
    test('build_name 尾随空格去掉', () {
      final release = MindustryRelease.fromManifestJson(
        manifestJson(buildName: '7.0 Build 146 '),
      );

      expect(release.name, '7.0 Build 146');
    });

    test('build_name 只有空格：回退 tag', () {
      final release = MindustryRelease.fromManifestJson(
        manifestJson(buildName: '   '),
      );

      expect(release.name, 'v159');
    });

    test('build_name 缺失：回退 tag', () {
      final release = MindustryRelease.fromManifestJson(
        manifestJson(buildName: null),
      );

      expect(release.name, 'v159');
    });

    test('正常 build_name 不受影响', () {
      expect(
        MindustryRelease.fromManifestJson(manifestJson()).name,
        'v8 Build 159',
      );
    });
  });
}
