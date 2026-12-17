import 'package:copper_launcher/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// `release` 来自配置文件与网络，可能是空串或非数字（手改过的配置、异常的 tag）：
/// `releaseDouble` / `releaseInt` 要能兜住，不能把一条脏数据升级成异常
void main() {
  Mindustry makeVersion({required String release, bool isBe = false}) =>
      Mindustry(
        id: 'x',
        tag: 'tag',
        release: release,
        path: 'versions',
        jarPath: 'mindustrys/mindustry.jar',
        launcher: LauncherType.mindustry,
        isBe: isBe,
        isolation: false,
        addTime: DateTime(2026, 10, 12),
      );

  group('正常形态照旧', () {
    test('正式版 v159.7 / v146', () {
      expect(makeVersion(release: 'v159.7').releaseDouble, 159.7);
      expect(makeVersion(release: 'v159.7').releaseInt, 159);
      expect(makeVersion(release: 'v146').releaseDouble, 146);
      expect(makeVersion(release: 'v146').releaseInt, 146);
    });

    test('BE 直接是数字', () {
      expect(
        makeVersion(release: '0.24369', isBe: true).releaseDouble,
        0.24369,
      );
      expect(makeVersion(release: '24369', isBe: true).releaseInt, 24369);
    });
  });

  group('读不出数字的 release', () {
    test('空串 / 只有前缀 / 非数字：给 0，不抛', () {
      for (final bad in ['', 'v', 'abc', 'Build ?']) {
        final version = makeVersion(release: bad);
        expect(version.releaseDouble, 0, reason: 'release=[$bad]');
        expect(version.releaseInt, 0, reason: 'release=[$bad]');
      }
    });

    test('多段小数：double 读不出给 0，int 仍能取到首段', () {
      final version = makeVersion(release: 'v1.2.3');
      expect(version.releaseDouble, 0);
      expect(version.releaseInt, 1);
    });

    test('少了 `v` 前缀也认（不靠砍掉第一个字符）', () {
      expect(makeVersion(release: '159.7').releaseDouble, 159.7);
    });
  });

  test('脏 release 不拦住启动判断：按最保守的方向收，当成老版本', () {
    final version = makeVersion(release: '');
    expect(version.supportsLoader, isFalse);
    expect(version.supportsResourceImport, isFalse);
    expect(version.gameVersionString, isNull, reason: '读不出来就说读不出来');
  });
}
