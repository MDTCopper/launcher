// MindustryMajorVersion 测试：
// - 区间是从官方 release 名（`v8 Build 159.7` / `7.0 Build 146`）反推的，这里把
//   每档的首尾都钉住，免得以后改表把边界挪错
// - 上界由相邻那档的起点推出来，不另写一遍

import 'package:copper_launcher/util/mindustry_major_version.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MindustryMajorVersion.ofBuild', () {
    test('v8 或以上：v147 起没有上界', () {
      expect(MindustryMajorVersion.ofBuild(147), MindustryMajorVersion.v8Plus);
      expect(
        MindustryMajorVersion.ofBuild(159.7),
        MindustryMajorVersion.v8Plus,
      );
      expect(
        MindustryMajorVersion.ofBuild(999),
        MindustryMajorVersion.v8Plus,
        reason: '将来出的 v9 也落这档',
      );
    });

    test('各档首尾都对（含小数 build）', () {
      expect(MindustryMajorVersion.ofBuild(127), MindustryMajorVersion.v7);
      expect(MindustryMajorVersion.ofBuild(146), MindustryMajorVersion.v7);

      expect(MindustryMajorVersion.ofBuild(105), MindustryMajorVersion.v6);
      expect(MindustryMajorVersion.ofBuild(126.2), MindustryMajorVersion.v6);

      expect(MindustryMajorVersion.ofBuild(97), MindustryMajorVersion.v5);
      expect(MindustryMajorVersion.ofBuild(104.6), MindustryMajorVersion.v5);

      expect(MindustryMajorVersion.ofBuild(41), MindustryMajorVersion.v4);
      expect(MindustryMajorVersion.ofBuild(69), MindustryMajorVersion.v4);
      expect(
        MindustryMajorVersion.ofBuild(96),
        MindustryMajorVersion.v4,
        reason: 'v70 只是 v4 内部的像素风分界，不换大版本',
      );

      expect(
        MindustryMajorVersion.ofBuild(40),
        MindustryMajorVersion.v3OrOlder,
      );
      expect(
        MindustryMajorVersion.ofBuild(33),
        MindustryMajorVersion.v3OrOlder,
      );
    });
  });

  group('区间与显示顺序', () {
    test('表按从新到旧排，列表显示就用这个顺序', () {
      expect(MindustryMajorVersion.values.first, MindustryMajorVersion.v8Plus);
      expect(MindustryMajorVersion.values.last, MindustryMajorVersion.v3OrOlder);
    });

    test('上界是相邻那档的起点，最新那档没有上界', () {
      expect(MindustryMajorVersion.v8Plus.maxBuild, isNull);
      expect(MindustryMajorVersion.v7.maxBuild, 147);
      expect(MindustryMajorVersion.v6.maxBuild, 127);
      expect(MindustryMajorVersion.v5.maxBuild, 105);
      expect(MindustryMajorVersion.v4.maxBuild, 97);
      expect(MindustryMajorVersion.v3OrOlder.maxBuild, 41);
    });
  });

  group('MindustryMajorVersion.ofTag', () {
    test('正式版 tag 带 v 前缀', () {
      expect(
        MindustryMajorVersion.ofTag('v159.7'),
        MindustryMajorVersion.v8Plus,
      );
      expect(MindustryMajorVersion.ofTag('v88'), MindustryMajorVersion.v4);
      expect(
        MindustryMajorVersion.ofTag('v58'),
        MindustryMajorVersion.v4,
        reason: 'v58 是 v4 的像素风阶段',
      );
    });

    test('解析不出 build 号时返回 null', () {
      expect(MindustryMajorVersion.ofTag('be-27793'), isNull);
      expect(MindustryMajorVersion.ofTag(''), isNull);
    });
  });
}
