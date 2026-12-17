import 'dart:io';

import 'package:copper_launcher/data/mindustry/settings/settings.dart';
import 'package:copper_launcher/data/mindustry/settings/setting_metadata.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('设置目录', () {
    test('key 唯一，数量与考古记录一致', () {
      final keys = mindustrySettingCatalog.map((s) => s.key).toList();
      expect(keys.toSet().length, keys.length, reason: 'key 不应重复，重复靠多分类表达');
      expect(
        keys.length,
        65,
        reason:
            '考古 63 + blocksync + swapdiagonal + locale + logiclocalization（v160.1）'
            '− fullscreen（数据作者移除，归 launchSetting）− animatedshields（v160 移除）',
      );
      expect(keys, isNot(contains('fullscreen')));
      expect(keys, isNot(contains('animatedshields')), reason: 'v160 上游已移除');
      expect(keys, isNot(contains('touchscreen')), reason: '上游只注册在注释块里，未启用');
    });

    test('平台归属：按上游注册守卫标注', () {
      SettingSpec spec(String key) =>
          mindustrySettingCatalog.firstWhere((s) => s.key == key);

      expect(spec('autotarget').platforms, [SettingPlatform.android]);
      expect(spec('keyboard').platforms, [SettingPlatform.android]);
      expect(spec('landscape').platforms, [
        SettingPlatform.android,
      ], reason: '上游在 else if(!ios) 分支（移动端），不是桌面');
      expect(spec('macnotch').platforms, [SettingPlatform.macos]);
      expect(spec('vsync').platforms, [SettingPlatform.desktop]);
      expect(spec('playerlimit').platforms, [SettingPlatform.desktop]);
      expect(
        spec('effects').platforms,
        isEmpty,
        reason: '无守卫 = 全平台：别因 else 链把后续键误判成桌面',
      );
      expect(
        spec('doubletapmine').platforms,
        isEmpty,
        reason: '上游未加平台守卫（考古记录标"移动端"是它的自判）',
      );
      expect(spec('hints').platforms, isEmpty, reason: '无守卫 = 全平台');
    });

    test('「常用」栏为数据作者挑选的 21 项', () {
      final common = mindustrySettingCatalog
          .where((s) => s.categories.contains(SettingCategory.common))
          .map((s) => s.key)
          .toSet();
      expect(common.length, 21);
      expect(
        common,
        containsAll([
          'uiscale',
          'fps',
          'hints',
          'screenshake',
          'detach-camera',
          'vsync',
        ]),
      );
      expect(
        SettingCategory.values
            // 键位不是设置项分类，界面走独立的键位面板
            .where(
              (c) =>
                  c != SettingCategory.common && c != SettingCategory.keybind,
            )
            .every(
              (c) =>
                  mindustrySettingCatalog.any((s) => s.categories.contains(c)),
            ),
        isTrue,
      );
    });

    test('多分类设置：screenshake 同时属于游戏与图像', () {
      final spec = mindustrySettingCatalog.firstWhere(
        (s) => s.key == 'screenshake',
      );
      expect(
        spec.categories,
        containsAll([SettingCategory.game, SettingCategory.graphics]),
      );
    });
  });

  group('SettingSpec 往返', () {
    test('多分类 + 滑块参数往返', () {
      const spec = SettingSpec.intSlider(
        'fpscap',
        '最大帧数',
        [SettingCategory.game, SettingCategory.graphics],
        min: 10,
        max: 245,
        step: 5,
      );
      final restored = SettingSpec.fromJson(spec.toJson());
      expect(restored, isNotNull);
      expect(restored!.key, 'fpscap');
      expect(restored.categories, [
        SettingCategory.game,
        SettingCategory.graphics,
      ]);
      expect(restored.min, 10);
      expect(restored.max, 245);
      expect(restored.step, 5);
      expect(restored.type, SettingType.int);
    });

    test('旧格式单值 category 兼容读取', () {
      final restored = SettingSpec.fromJson({
        'key': 'fullscreen',
        'title': '全屏',
        'category': 'graphics',
        'type': 'bool',
      });
      expect(restored, isNotNull);
      expect(restored!.categories, [SettingCategory.graphics]);
      expect(restored.platforms, isEmpty, reason: '无 platforms = 全平台');
    });

    test('平台字段往返', () {
      const spec = SettingSpec.bool(
        'autotarget',
        '自动瞄准',
        [SettingCategory.game],
        platforms: [SettingPlatform.android],
      );
      final restored = SettingSpec.fromJson(spec.toJson());
      expect(restored, isNotNull);
      expect(restored!.platforms, [SettingPlatform.android]);
    });

    test('分类缺失或未知返回 null', () {
      expect(
        SettingSpec.fromJson({
          'key': 'x',
          'title': 'x',
          'type': 'bool',
          'category': 'unknown',
        }),
        isNull,
      );
    });
  });

  group('MindustrySettingsPatch 通用读写', () {
    test('setValue/getValue 往返，null 清除', () {
      final patch = MindustrySettingsPatch();
      patch.setValue('saveinterval', 120);
      expect(patch.getValue('saveinterval'), 120);
      expect(patch.saveInterval, 120);

      patch.setValue('fullscreen', true);
      expect(patch.getValue('fullscreen'), true);

      patch.setValue('fullscreen', null);
      expect(patch.getValue('fullscreen'), isNull);

      patch.setValue('locale', 'zh_CN');
      expect(patch.getValue('locale'), 'zh_CN');
    });

    test('目录中每个 key 都可读写', () {
      final patch = MindustrySettingsPatch();
      for (final spec in mindustrySettingCatalog) {
        dynamic sample;
        switch (spec.type) {
          case SettingType.bool:
            sample = true;
          case SettingType.int:
            sample = (spec.min! + spec.max!) ~/ 2;
          case SettingType.options:
            sample = spec.options!.first;
        }
        patch.setValue(spec.key, sample);
        expect(patch.getValue(spec.key), sample, reason: spec.key);
      }
    });

    test('目录中每个 key 经 applyPatch 都真的落到 settings.data（不静默丢键）', () {
      for (final spec in mindustrySettingCatalog) {
        dynamic sample;
        switch (spec.type) {
          case SettingType.bool:
            sample = true;
          case SettingType.int:
            sample = (spec.min! + spec.max!) ~/ 2;
          case SettingType.options:
            sample = spec.options!.first;
        }
        final patch = MindustrySettingsPatch();
        patch.setValue(spec.key, sample);
        final settings = MindustrySettings.fromFile(
          '${Directory.systemTemp.path}/copper_metadata_probe_'
          '${DateTime.now().microsecondsSinceEpoch}/settings.bin',
        );
        settings.applyPatch(patch);
        expect(
          settings[spec.key],
          sample,
          reason: '${spec.key} 被 applyPatch 丢了',
        );
      }
    });

    test('远端设置表里有、内置目录里没有的 fullscreen 也能落进 data', () {
      final patch = MindustrySettingsPatch();
      patch.setValue('fullscreen', true);
      final settings = MindustrySettings.fromFile(
        '${Directory.systemTemp.path}/copper_metadata_probe_'
        '${DateTime.now().microsecondsSinceEpoch}/settings.bin',
      );
      settings.applyPatch(patch);
      expect(settings['fullscreen'], true);
    });
  });
}
