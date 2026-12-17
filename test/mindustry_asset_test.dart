// MindustryRelease.desktopJarAsset 测试：
// - 正式版 release 里挑出本体 Mindustry.jar（排除 server / assets / dependencies）
// - be 版（MindustryBuilds）挑出 Mindustry-BE-Desktop-<build>.jar（排除 server / apk）
// - 没有本体时返回 null，下载任务据 null 报错，不再抛 `Bad state: no element`

import 'package:flutter_test/flutter_test.dart';

import 'package:copper_launcher/data/net/mindustry/mindustry_release.dart';

/// 构造一条 release：be 版无 reactions 字段（isBe 判定依据）
MindustryRelease buildRelease({
  required bool isBe,
  required List<String> assetNames,
}) {
  final json = <String, dynamic>{
    'name': isBe ? 'Build 27793' : 'v8 Build 159.7',
    'tag_name': isBe ? '27793' : 'v159.7',
    'published_at': '2026-01-01T00:00:00Z',
    'body': '',
    'assets': [
      for (final assetName in assetNames)
        {
          'name': assetName,
          'browser_download_url': 'https://example.com/$assetName',
          'size': 100,
          'download_count': 0,
        },
    ],
    if (!isBe) 'reactions': {'total_count': 0},
  };
  return MindustryRelease.fromGithubJson(json);
}

void main() {
  group('MindustryRelease.desktopJarAsset', () {
    test('正式版挑 Mindustry.jar，不挑 server / assets / dependencies', () {
      final meta = buildRelease(
        isBe: false,
        assetNames: [
          'assets.jar',
          'dependencies.jar',
          'Mindustry.jar',
          'server-release.jar',
        ],
      );

      expect(meta.desktopJarAsset?.name, 'Mindustry.jar');
    });

    test('be 版挑 Mindustry-BE-Desktop-<build>.jar，不挑 server / apk', () {
      final meta = buildRelease(
        isBe: true,
        assetNames: [
          'Mindustry-BE-Android-27793.apk',
          'Mindustry-BE-Desktop-27793.jar',
          'Mindustry-BE-Server-27793.jar',
        ],
      );

      expect(meta.desktopJarAsset?.name, 'Mindustry-BE-Desktop-27793.jar');
    });

    test('只有服务端和依赖包时返回 null', () {
      final meta = buildRelease(
        isBe: true,
        assetNames: ['Mindustry-BE-Server-27793.jar', 'assets.jar'],
      );

      expect(meta.desktopJarAsset, isNull);
    });

    test('无 assets 时返回 null', () {
      final meta = buildRelease(isBe: false, assetNames: []);

      expect(meta.desktopJarAsset, isNull);
    });

    test('isBe 判定：be（无 reactions）为 true，正式版为 false', () {
      expect(buildRelease(isBe: true, assetNames: []).isBe, isTrue);
      expect(buildRelease(isBe: false, assetNames: []).isBe, isFalse);
    });
  });
}
