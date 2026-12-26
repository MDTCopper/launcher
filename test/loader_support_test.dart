import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/loader_support.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  Mindustry makeVersion({
    required int? versionNumber,
    required String release,
    bool isBe = false,
  }) => Mindustry(
    id: release,
    tag: release,
    release: release,
    path: p.join('root', 'versions'),
    jarPath: p.join('root', 'mindustrys', 'mindustry.jar'),
    launcher: LauncherType.mindustry,
    isBe: isBe,
    isolation: true,
    addTime: DateTime(2026, 9, 19),
    versionNumber: versionNumber,
  );

  group('游戏版本的可比形式（2026-09-19 起去掉主版本号）', () {
    test('正式版：大版本（点 构建号）', () {
      expect(
        makeVersion(versionNumber: 8, release: 'v159.7').gameVersionString,
        '159.7',
      );
      expect(
        makeVersion(versionNumber: 7, release: 'v146').gameVersionString,
        '146',
      );
      expect(
        makeVersion(versionNumber: null, release: 'v160.4').gameVersionString,
        '160.4',
        reason: '不再依赖主版本，刚下载还没读 version.properties 时也能算',
      );
    });

    test('BE：纯构建号（> 4000）', () {
      expect(
        makeVersion(
          versionNumber: 8,
          release: '24369',
          isBe: true,
        ).gameVersionString,
        '24369',
      );
    });

    test('解析不出数字时返回 null，不猜', () {
      expect(
        makeVersion(versionNumber: 8, release: 'custom-build').gameVersionString,
        isNull,
      );
      expect(makeVersion(versionNumber: 8, release: '').gameVersionString, isNull);
    });
  });

  group('适配表判断', () {
    //loader 现在的表：>=0.1 支持 146 - 160.8 || 24369 - 27928
    final support = LoaderSupport.parse({
      '>=0.1': '146 - 160.8 || 24369 - 27928',
    });

    test('支持的组合判 true', () {
      expect(
        support.supports(loaderVersion: '0.2.0', gameVersion: '160.8'),
        isTrue,
      );
      expect(
        support.supports(loaderVersion: '0.1.1', gameVersion: '146'),
        isTrue,
      );
      expect(
        support.supports(loaderVersion: '0.2.0', gameVersion: '24369'),
        isTrue,
        reason: 'BE 走第二支',
      );
      expect(
        support.supports(loaderVersion: '0.2.0', gameVersion: '27928'),
        isTrue,
      );
    });

    test('命中 loader 范围但游戏版本超出区间判 false', () {
      expect(
        support.supports(loaderVersion: '0.1.1', gameVersion: '145'),
        isFalse,
      );
      expect(
        support.supports(loaderVersion: '0.2.0', gameVersion: '160.9'),
        isFalse,
      );
      expect(
        support.supports(loaderVersion: '0.1.1', gameVersion: '24368'),
        isFalse,
      );
      expect(
        support.supports(loaderVersion: '0.2.0', gameVersion: '27929'),
        isFalse,
      );
    });

    test('vX 大版本规则需要 gameMajor 上下文', () {
      final majorSupport = LoaderSupport.parse({'>=0.1': 'v8'});
      expect(
        majorSupport.supports(
          loaderVersion: '0.2.0',
          gameVersion: '160.8',
          gameMajor: 8,
        ),
        isTrue,
      );
      expect(
        majorSupport.supports(
          loaderVersion: '0.2.0',
          gameVersion: '146',
          gameMajor: 7,
        ),
        isFalse,
      );
      expect(
        majorSupport.supports(loaderVersion: '0.2.0', gameVersion: '160.8'),
        isFalse,
      );
    });

    test('loader 版本不在表里、或版本号拿不到时判未知（null）', () {
      expect(
        support.supports(loaderVersion: '0.0.9', gameVersion: '160.4'),
        isNull,
      );
      expect(
        support.supports(loaderVersion: null, gameVersion: '160.4'),
        isNull,
      );
      expect(support.supports(loaderVersion: '0.1.1', gameVersion: null), isNull);
      expect(
        LoaderSupport.empty.supports(
          loaderVersion: '0.1.1',
          gameVersion: '160.4',
        ),
        isNull,
        reason: '拿不到表时一律未知，不拦也不推荐',
      );
    });

    test('表结构不对时不炸，解析成空表', () {
      expect(LoaderSupport.parse('不是对象').entries, isEmpty);
      expect(LoaderSupport.parse(null).entries, isEmpty);
    });

    test('支持 v 前缀、预发布后缀、snapshot 与带 v 前缀的游戏版本（如 160.9）', () {
      final support1609 = LoaderSupport.parse({
        '>=0.1': '146 - 160.9 || 24369 - 27928',
      });
      expect(
        support1609.supports(loaderVersion: '0.2.0', gameVersion: '160.9'),
        isTrue,
      );
      expect(
        support1609.supports(loaderVersion: 'v0.2.0', gameVersion: 'v160.9'),
        isTrue,
      );
      expect(
        support1609.supports(
          loaderVersion: '0.2.0-alpha.1',
          gameVersion: '160.9',
        ),
        isTrue,
      );
      expect(
        support1609.supports(loaderVersion: 'snapshot', gameVersion: '160.9'),
        isTrue,
      );
      expect(
        support1609.supports(loaderVersion: 'snapshot', gameVersion: '161.0'),
        isFalse,
      );
    });
  });
}
