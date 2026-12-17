// MindustryVersionEra 测试：
// - 阈值：v70（传统像素风结束）、v97（模组系统诞生）、v104（Linux 认 XDG_DATA_HOME）、
//   v126（数据目录可被外部指定）
// - tag 解析：正式版 `v159.7` / `v88`，be 版是 build 号本身，非数值 tag 返回 null
// - MindustryRelease.era：老版本带下载提示，现代版无提示

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:copper_launcher/data/net/mindustry/mindustry_release.dart';
import 'package:copper_launcher/util/mindustry_version_era.dart';

MindustryRelease buildRelease(String tag) {
  return MindustryRelease.fromGithubJson({
    'name': 'v8 Build $tag',
    'tag_name': tag,
    'published_at': '2026-01-01T00:00:00Z',
    'body': '',
    'assets': <dynamic>[],
    'reactions': {'total_count': 0},
  });
}

void main() {
  group('MindustryVersionEra.ofBuild', () {
    test('v97 起是现代版（含边界）', () {
      expect(MindustryVersionEra.ofBuild(97), MindustryVersionEra.modern);
      expect(MindustryVersionEra.ofBuild(159.7), MindustryVersionEra.modern);
    });

    test('v70–v96 是远古版（含 v70 边界）', () {
      expect(MindustryVersionEra.ofBuild(70), MindustryVersionEra.ancient);
      expect(MindustryVersionEra.ofBuild(96), MindustryVersionEra.ancient);
    });

    test('v70 前是 Classic（官方 v1–v3 原始版本）', () {
      expect(MindustryVersionEra.ofBuild(69.9), MindustryVersionEra.classic);
      expect(MindustryVersionEra.ofBuild(33), MindustryVersionEra.classic);
    });
  });

  group('MindustryVersionEra.ofTag', () {
    test('正式版 tag 带 v 前缀', () {
      expect(MindustryVersionEra.ofTag('v159.7'), MindustryVersionEra.modern);
      expect(MindustryVersionEra.ofTag('v88'), MindustryVersionEra.ancient);
      expect(MindustryVersionEra.ofTag('v58'), MindustryVersionEra.classic);
    });

    test('be 版 tag 就是 build 号，算现代版', () {
      expect(MindustryVersionEra.ofTag('27793'), MindustryVersionEra.modern);
    });

    test('解析不出 build 号时返回 null', () {
      expect(MindustryVersionEra.ofTag('undefined'), isNull);
    });
  });

  group('MindustryVersionEra.supportsDataDirOverride', () {
    test('v126 起数据目录才能被外部指定（含边界）', () {
      expect(MindustryVersionEra.supportsDataDirOverride(126), isTrue);
      expect(MindustryVersionEra.supportsDataDirOverride(159.7), isTrue);
      expect(MindustryVersionEra.supportsDataDirOverride(160.1), isTrue);
    });

    test('v126 前不行：只能靠 AppData 隐式覆盖，数据会被套一层 Mindustry', () {
      expect(MindustryVersionEra.supportsDataDirOverride(125.9), isFalse);
      expect(MindustryVersionEra.supportsDataDirOverride(88), isFalse);
      expect(MindustryVersionEra.supportsDataDirOverride(4), isFalse);
    });

    test('be 版 tag 是 build 号本身，远高于阈值', () {
      expect(MindustryVersionEra.supportsDataDirOverride(27793), isTrue);
    });
  });

  group('MindustryVersionEra.supportsImplicitDataDirOverride', () {
    test('Windows：全版本靠 APPDATA 就能顶走数据目录', () {
      expect(
        MindustryVersionEra.supportsImplicitDataDirOverride(160.5),
        isTrue,
      );
      expect(MindustryVersionEra.supportsImplicitDataDirOverride(125), isTrue);
      expect(MindustryVersionEra.supportsImplicitDataDirOverride(4), isTrue);
    }, skip: Platform.isWindows ? null : '只有 Windows 的 APPDATA 覆盖全版本一致');

    test('Linux：v104 起才认 XDG_DATA_HOME（含边界）', () {
      expect(MindustryVersionEra.supportsImplicitDataDirOverride(104), isTrue);
      expect(MindustryVersionEra.supportsImplicitDataDirOverride(125), isTrue);
      expect(
        MindustryVersionEra.supportsImplicitDataDirOverride(103.9),
        isFalse,
      );
    }, skip: Platform.isLinux ? null : '只有 Linux 才有 XDG_DATA_HOME');

    test(
      'Android / macOS：没有可覆盖的系统目录变量，老版本顶不走',
      () {
        expect(
          MindustryVersionEra.supportsImplicitDataDirOverride(88),
          isFalse,
        );
        expect(
          MindustryVersionEra.supportsImplicitDataDirOverride(160.5),
          isFalse,
        );
      },
      skip: Platform.isAndroid || Platform.isMacOS
          ? null
          : '只有 Android / macOS 没有这类变量',
    );

    test('be 版 tag 是 build 号本身，远高于阈值', () {
      final supported = Platform.isWindows || Platform.isLinux;
      expect(
        MindustryVersionEra.supportsImplicitDataDirOverride(27793),
        supported,
      );
    });
  });

  group('MindustryRelease.era', () {
    test('v88 判为远古版，带不支持模组的下载提示', () {
      final meta = buildRelease('v88');

      expect(meta.era, MindustryVersionEra.ancient);
      expect(meta.era.downloadHint, isNotNull);
    });

    test('v58 判为 Classic，提示里额外带传统像素风', () {
      final meta = buildRelease('v58');

      expect(meta.era, MindustryVersionEra.classic);
      expect(meta.era.downloadHint, contains('传统像素风'));
    });

    test('v159.7 判为现代版，无下载提示', () {
      final meta = buildRelease('v159.7');

      expect(meta.era, MindustryVersionEra.modern);
      expect(meta.era.downloadHint, isNull);
    });
  });
}
