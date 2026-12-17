import 'dart:io';

import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';
import 'mdtbbs_fixtures.dart';

/// 「从云拉取」靠槽位名里的发布号找本机版本
void main() {
  setUpAll(setUpMdtbbsEnvironment);

  group('槽位名里取发布号', () {
    test('设备名 · 发布号', () {
      expect(
        CloudSaveService.releaseFromSlotName('DESKTOP-1 · v160.5'),
        'v160.5',
      );
    });

    test('设备名自己带分隔时取最后一段', () {
      expect(
        CloudSaveService.releaseFromSlotName('My · PC · v160.5'),
        'v160.5',
      );
    });

    test('没有分隔就整串当发布号', () {
      expect(CloudSaveService.releaseFromSlotName('v160.5'), 'v160.5');
    });

    test('v3 名字末尾有 boundTag 与短码时仍取发布号', () {
      expect(
        CloudSaveService.releaseFromSlotName(
          'DESKTOP-1 · v160.5 · new horizon #abcd1234',
        ),
        'v160.5',
      );
      expect(
        CloudSaveService.releaseFromSlotName(
          'DESKTOP-1 · 27898 · BE #abcd1234',
        ),
        '27898',
      );
    });

    test('默认存档的名字里没有发布号', () {
      expect(
        CloudSaveService.releaseFromSlotName('LAPTOP · 默认存档 #3836bc2e'),
        '默认存档',
      );
    });
  });

  group('槽位名里取 boundTag', () {
    test('非默认：设备 · release · tag #短码', () {
      expect(
        CloudSaveService.boundTagOfSlotName(
          'DESKTOP-1 · v160.5 · new horizon #abcd1234',
        ),
        'new horizon',
      );
    });

    test('默认存档 / 旧命名没有 boundTag', () {
      expect(
        CloudSaveService.boundTagOfSlotName('DESKTOP-1 · 默认存档 #abcd1234'),
        isNull,
      );
      expect(CloudSaveService.boundTagOfSlotName('DESKTOP-1 · v160.5'), isNull);
    });
  });

  group('认默认存档槽位', () {
    test('标准默认存档名算', () {
      expect(
        CloudSaveService.isDefaultSlotName('LAPTOP · 默认存档 #3836bc2e'),
        isTrue,
      );
      expect(CloudSaveService.isDefaultSlotName('LAPTOP · 默认存档'), isTrue);
    });

    test('实例槽位不算（release 段是发布号）', () {
      expect(
        CloudSaveService.isDefaultSlotName('DESKTOP-1 · v160.5 · 主线 #abcd1234'),
        isFalse,
      );
    });

    test('设备名或标签里带「默认存档」四个字也不算', () {
      expect(
        CloudSaveService.isDefaultSlotName('我的默认存档机 · v160.5 · 主线 #abcd1234'),
        isFalse,
      );
      expect(
        CloudSaveService.isDefaultSlotName(
          'DESKTOP-1 · v160.5 · 默认存档 #abcd1234',
        ),
        isFalse,
      );
    });
  });

  test('采用云端标签：只改本机版本名与文件夹，不动数据', () async {
    final root = Directory.systemTemp.createTempSync('cloud_tag_adopt');
    AppPaths.overrideForTesting(root.path);
    addTearDown(() {
      AppPaths.overrideForTesting(null);
      if (root.existsSync()) root.deleteSync(recursive: true);
    });
    final version = fixtureVersion(root);
    final oldFolder = Directory(p.join(root.path, version.tag))
      ..createSync(recursive: true);
    File(p.join(oldFolder.path, 'data', 'keep.txt'))
      ..createSync(recursive: true)
      ..writeAsStringSync('campaign');

    await CloudSaveService.adoptCloudTag(version, 'new horizon');
    // config.save() 会排一个 1 秒后的延迟写；等它落完再放开 AppPaths 临时根
    await Future<void>.delayed(const Duration(milliseconds: 1200));

    expect(version.tag, 'new horizon');
    expect(oldFolder.existsSync(), isFalse);
    expect(
      File(
        p.join(root.path, 'new horizon', 'data', 'keep.txt'),
      ).readAsStringSync(),
      'campaign',
    );
  });
}
