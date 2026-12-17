import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/net/mindustry/mindustry_release.dart';
import 'package:copper_launcher/data/net/mindustry/mindustry_release_manifest.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// 造一份最小的 manifest：字段名与真实接口一致
  String manifest(List<Object?> releases) =>
      '''
{
  "schema_version": 1,
  "games": [
    {"id": "other", "releases": [{"tag": "v1"}]},
    {"id": "mindustry", "releases": ${_json(releases)}}
  ]
}
''';

  test('转成版本元数据：地址指向国内源、tag/时间/大小都在', () {
    final releases = parseMindustryManifest(
      manifest([
        {
          'tag': 'v160.5',
          'channel': 'stable',
          'published_at': '2026-09-20T13:56:41Z',
          'assets': [
            {
              'file_name': 'Mindustry.jar',
              'size': 88902250,
              'platform': 'desktop',
              'sha256':
                  'c2fd5a5dcb8d306525bb47ff28121237d4d25f53868562946491f2ef261dc272',
              'download_url':
                  '/d/Mindustry/Main/Stable/v160.5/desktop/Mindustry.jar',
            },
            {
              'file_name': 'server-release.jar',
              'size': 18721499,
              'platform': 'server',
              'download_url':
                  '/d/Mindustry/Main/Stable/v160.5/server/server-release.jar',
            },
          ],
        },
      ]),
    );

    expect(releases, hasLength(1));
    final release = releases.single;
    expect(release.tag, 'v160.5');
    expect(release.name, 'v160.5', reason: '论坛还没给 build_name 时退回 tag');
    expect(release.releaseDate, '2026-09-20T13:56:41Z');
    expect(release.isBe, isFalse, reason: '补了 reactions 占位，别被当成 BE 版');
    expect(release.assets, hasLength(1), reason: 'server 资产不进列表');

    final asset = release.desktopJarAsset;
    expect(asset, isNotNull);
    expect(
      asset!.domesticUrl,
      'https://file.mdtbbs.cn/d/Mindustry/Main/Stable/v160.5/desktop/Mindustry.jar',
      reason: '相对路径要拼上基址',
    );
    expect(
      asset.officialUrl,
      'https://github.com/Anuken/Mindustry/releases/download/v160.5/Mindustry.jar',
      reason: 'manifest 只给文件名，官方地址按仓库命名推',
    );
    expect(asset.size, 88902250);
    expect(
      asset.sha256,
      'c2fd5a5dcb8d306525bb47ff28121237d4d25f53868562946491f2ef261dc272',
      reason: 'manifest 带 sha256，下载任务靠它核对内容',
    );
  });

  test('来源策略决定尝试顺序：优先的在前，只用的只有一个', () {
    final release = parseMindustryManifest(
      manifest([
        {
          'tag': 'v160.5',
          'published_at': '2026-09-20T13:56:41Z',
          'assets': [
            {
              'file_name': 'Mindustry.jar',
              'size': 88902250,
              'platform': 'desktop',
              'download_url': '/d/Mindustry/Main/Stable/v160.5/desktop/Mindustry.jar',
            },
          ],
        },
      ]),
    ).single;
    final asset = release.desktopJarAsset!;

    expect(
      asset.urlsFor(BodySourceStrategy.domesticFirst),
      [asset.domesticUrl, asset.officialUrl],
      reason: '优先国内：先国内，失败再换官方',
    );
    expect(
      asset.urlsFor(BodySourceStrategy.githubFirst),
      [asset.officialUrl, asset.domesticUrl],
      reason: '优先官方：反过来',
    );
    expect(asset.urlsFor(BodySourceStrategy.domesticOnly), [asset.domesticUrl]);
    expect(asset.urlsFor(BodySourceStrategy.githubOnly), [asset.officialUrl]);
  });

  test('只有官方地址的条目（GitHub API / 快照来的）不会硬凑国内地址', () {
    final release = MindustryRelease.fromGithubJson({
      'name': 'v8 Build 159.7',
      'tag_name': 'v159.7',
      'published_at': '2026-07-19T21:41:43Z',
      'body': '',
      'reactions': {'total_count': 100},
      'assets': [
        {
          'name': 'Mindustry.jar',
          'size': 86634761,
          'browser_download_url':
              'https://github.com/Anuken/Mindustry/releases/download/v159.7/Mindustry.jar',
        },
      ],
    });
    final asset = release.desktopJarAsset!;

    expect(asset.domesticUrl, isNull, reason: '国内路径带渠道段，猜不得');
    expect(asset.urlsFor(BodySourceStrategy.domesticOnly), isEmpty);
    expect(
      asset.urlsFor(BodySourceStrategy.domesticFirst),
      [asset.officialUrl],
      reason: '国内没有就退回官方，不能空手',
    );
  });

  test('build_name 就是 release 名（论坛预留字段，有就用它）', () {
    final releases = parseMindustryManifest(
      manifest([
        {
          'tag': 'v159',
          'build_name': 'v8 Build 159',
          'published_at': '2026-07-06T23:38:42Z',
          'assets': [
            {
              'file_name': 'Mindustry.jar',
              'size': 85175278,
              'platform': 'desktop',
              'download_url': '/d/Mindustry/v8/build-159-stable/Mindustry.jar',
            },
          ],
        },
      ]),
    );

    expect(releases.single.name, 'v8 Build 159');
    expect(releases.single.tag, 'v159');
  });

  test('没有桌面本体的 release 跳过，坏项也跳过', () {
    final releases = parseMindustryManifest(
      manifest([
        {
          'tag': 'v1',
          'assets': [
            {
              'file_name': 'server-release.jar',
              'size': 1,
              'platform': 'server',
              'download_url': '/d/x.jar',
            },
          ],
        },
        {'tag': ''},
        'not-an-object',
        {
          'tag': 'v2',
          'assets': [
            {
              'file_name': 'Mindustry.jar',
              'size': 2,
              'platform': 'desktop',
              'download_url': '/d/y.jar',
            },
          ],
        },
      ]),
    );

    expect(releases.map((it) => it.tag), ['v2']);
  });

  test('内容不对时抛 FormatException（调用方据此退 GitHub API）', () {
    expect(() => parseMindustryManifest('不是 JSON'), throwsFormatException);
    expect(() => parseMindustryManifest('[]'), throwsFormatException);
    expect(
      () => parseMindustryManifest('{"games": []}'),
      throwsFormatException,
    );
    expect(
      () => parseMindustryManifest('{"games": [{"id": "mindustry"}]}'),
      throwsFormatException,
      reason: '一个可用版本都没有也算失败',
    );
  });
}

String _json(Object? value) {
  if (value is List) return '[${value.map(_json).join(',')}]';
  if (value is Map) {
    return '{${value.entries.map((e) => '${_json(e.key.toString())}:${_json(e.value)}').join(',')}}';
  }
  if (value is String) return '"${value.replaceAll('"', r'\"')}"';
  return '$value';
}
