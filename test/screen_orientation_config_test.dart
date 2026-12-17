import 'dart:convert';

import 'package:copper_launcher/core/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

/// 横屏锁定配置项（`PersonalizationOptions.landscapeLock`）：
/// 默认关、JSON 往返、老配置（没有该字段）按关闭解码
void main() {
  group('默认值', () {
    test('空 JSON 解码为关闭', () {
      final options = PersonalizationOptions.fromJson(<String, dynamic>{});

      expect(options.landscapeLock, isFalse);
    });

    test('整个配置缺 PersonalizationOptions 时也是关闭', () {
      final config = AppConfig.fromJson(<String, dynamic>{
        'version': 'test',
        'setting': <String, dynamic>{},
      });

      expect(config.setting.personalizationOptions.landscapeLock, isFalse);
    });
  });

  group('JSON 往返', () {
    test('true / false 都能写进 JSON 再读回来', () {
      final options = PersonalizationOptions.fromJson(<String, dynamic>{});
      options.landscapeLock = true;

      final json = options.toJson();
      expect(json['landscapeLock'], isTrue);
      expect(PersonalizationOptions.fromJson(json).landscapeLock, isTrue);

      json['landscapeLock'] = false;
      expect(PersonalizationOptions.fromJson(json).landscapeLock, isFalse);
    });

    test('Setting 层存盘再读回保留开关', () {
      final setting = Setting.fromJson(<String, dynamic>{
        'personalizationOptions': <String, dynamic>{'landscapeLock': true},
      });
      expect(setting.personalizationOptions.landscapeLock, isTrue);

      // 模拟落盘 / 读盘：先 JSON 编码成字符串，再解码回 Map
      final restored = Setting.fromJson(
        jsonDecode(jsonEncode(setting.toJson())) as Map<String, dynamic>,
      );
      expect(restored.personalizationOptions.landscapeLock, isTrue);
    });
  });

  group('旧配置', () {
    test('没有 landscapeLock 字段的老配置解码为关闭', () {
      final config = AppConfig.fromJson(<String, dynamic>{
        'version': 'test',
        'setting': <String, dynamic>{
          'personalizationOptions': <String, dynamic>{
            'fullscreen': false,
            'homeDockStyle': 'island',
            'localeCode': 'en',
          },
        },
      });

      expect(config.setting.personalizationOptions.landscapeLock, isFalse);
      // 同层其它字段照常生效，缺字段不影响整份配置解码
      expect(config.setting.personalizationOptions.fullscreen, isFalse);
      expect(config.setting.personalizationOptions.localeCode, 'en');
    });
  });
}
