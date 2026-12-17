import 'dart:io';

import 'package:copper_launcher/data/mindustry/settings/key_code.dart';
import 'package:copper_launcher/data/mindustry/settings/keybind_metadata.dart';
import 'package:copper_launcher/data/mindustry/settings/keybind_settings.dart';
import 'package:copper_launcher/data/mindustry/settings/settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

/// 键位在 settings.bin 里的读写：键名 / 缺省值 / 写回时清掉另一形态的旧值
void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('keybind_settings');
  });

  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  String settingsPath() => p.join(dir.path, 'settings.bin');

  MindustrySettings read(Map<String, Object?> values) {
    writeSettingsBin(settingsPath(), values);
    return MindustrySettings.fromFile(settingsPath());
  }

  group('读取', () {
    test('一个键位键都没有 → null（用游戏默认）', () {
      final settings = read({'locale': 'zh_CN'});
      expect(settings.keybindValue('move_x'), isNull);
      expect(settings.keybindValue('pause'), isNull);
    });

    test('单键：-single + -key', () {
      final settings = read({
        'keybind-default-keyboard-pause-single': true,
        'keybind-default-keyboard-pause-key': 38,
      });
      final value = settings.keybindValue('pause');
      expect(value, isNotNull);
      expect(value!.isAxis, isFalse);
      expect(value.key, 38);
    });

    test('-single 缺省按 true，只认 -key', () {
      final settings = read({'keybind-default-keyboard-pause-key': 38});
      expect(settings.keybindValue('pause')?.key, 38);
    });

    test('只有 -single、没有 -key：按没绑处理，回落默认', () {
      final settings = read({'keybind-default-keyboard-pause-single': true});
      expect(settings.keybindValue('pause'), isNull);
    });

    test('-key 为 182（unset）算「未绑定」，不是回落默认', () {
      final settings = read({
        'keybind-default-keyboard-skip_wave-single': true,
        'keybind-default-keyboard-skip_wave-key': mindustryUnsetKeyOrdinal,
      });
      final value = settings.keybindValue('skip_wave');
      expect(value?.key, mindustryUnsetKeyOrdinal);
    });

    test('轴键位：-single=false + -min / -max', () {
      final settings = read({
        'keybind-default-keyboard-move_x-single': false,
        'keybind-default-keyboard-move_x-min': 38,
        'keybind-default-keyboard-move_x-max': 51,
      });
      final value = settings.keybindValue('move_x');
      expect(value?.isAxis, isTrue);
      expect(value?.min, 38);
      expect(value?.max, 51);
    });

    test('轴键位任一侧是 unset → 按没绑处理', () {
      final settings = read({
        'keybind-default-keyboard-move_x-single': false,
        'keybind-default-keyboard-move_x-min': 38,
        'keybind-default-keyboard-move_x-max': mindustryUnsetKeyOrdinal,
      });
      expect(settings.keybindValue('move_x'), isNull);
    });
  });

  group('写入', () {
    test('写单键：-single=true / -key，并清掉轴键', () {
      final settings = read({
        'keybind-default-keyboard-pause-min': 1,
        'keybind-default-keyboard-pause-max': 2,
      });
      settings.setKeybindSingle('pause', 38);

      expect(settings['keybind-default-keyboard-pause-single'], isTrue);
      expect(settings['keybind-default-keyboard-pause-key'], 38);
      expect(
        settings.containsKey('keybind-default-keyboard-pause-min'),
        isFalse,
      );
      expect(
        settings.containsKey('keybind-default-keyboard-pause-max'),
        isFalse,
      );
    });

    test('写轴：-single=false / -min / -max，并清掉单键', () {
      final settings = read({
        'keybind-default-keyboard-move_x-single': true,
        'keybind-default-keyboard-move_x-key': 9,
      });
      settings.setKeybindAxis('move_x', 38, 51);

      expect(settings['keybind-default-keyboard-move_x-single'], isFalse);
      expect(settings['keybind-default-keyboard-move_x-min'], 38);
      expect(settings['keybind-default-keyboard-move_x-max'], 51);
      expect(
        settings.containsKey('keybind-default-keyboard-move_x-key'),
        isFalse,
      );
    });

    test('恢复默认：四个键全删', () {
      final settings = read({
        'keybind-default-keyboard-move_x-single': false,
        'keybind-default-keyboard-move_x-min': 38,
        'keybind-default-keyboard-move_x-max': 51,
        'keybind-default-keyboard-move_x-key': 9,
      });
      settings.resetKeybind('move_x');

      for (final suffix in ['single', 'key', 'min', 'max']) {
        expect(
          settings.containsKey('keybind-default-keyboard-move_x-$suffix'),
          isFalse,
        );
      }
    });

    test('真实字节往返：写进 settings.bin 再读回来一致', () async {
      final settings = read({'locale': 'zh_CN'});
      settings.setKeybindSingle('pause', 38);
      settings.setKeybindAxis('move_x', 38, 51);
      await settings.saveAsync();

      final reloaded = MindustrySettings.fromFile(settingsPath());
      expect(reloaded.getString('locale'), 'zh_CN');
      expect(reloaded.keybindValue('pause')?.key, 38);
      expect(reloaded.keybindValue('move_x')?.min, 38);
      expect(reloaded.keybindValue('move_x')?.max, 51);
    });
  });

  group('目录与键码表', () {
    test('键码表：序号与名字对齐', () {
      expect(mindustryKeyCodeOf(38)?.name, 'a');
      expect(mindustryKeyCodeOf(182)?.name, 'unset');
      expect(mindustryUnsetKeyOrdinal, 182);
      expect(mindustryKeyCodeNamed('mouseLeft')?.ordinal, 21);
      expect(mindustryKeyCodeNamed('not-a-key'), isNull);
    });

    test('两版键位目录：名字不重复、标题与默认键都在表里', () {
      for (final catalog in [keybindCatalogV7, keybindCatalogV8]) {
        final names = catalog.map((s) => s.name).toList();
        expect(names.toSet().length, names.length);

        for (final spec in catalog) {
          expect(spec.title, isNotEmpty, reason: spec.name);
          expect(
            mindustryKeyCodeNamed(spec.defaultKey),
            isNotNull,
            reason: '${spec.name} 的默认键 ${spec.defaultKey}',
          );
          if (spec.axis) {
            expect(spec.defaultKeyMax, isNotNull, reason: spec.name);
            expect(
              mindustryKeyCodeNamed(spec.defaultKeyMax!),
              isNotNull,
              reason: '${spec.name} 的默认键 ${spec.defaultKeyMax}',
            );
          }
        }
      }
    });

    test('按大版本取目录；老配置缺版本号时按 build 猜', () {
      expect(
        keybindCatalogFor(fixtureVersion(dir, versionNumber: 8)),
        same(keybindCatalogV8),
      );
      expect(
        keybindCatalogFor(fixtureVersion(dir, versionNumber: 7)),
        same(keybindCatalogV7),
      );
      expect(
        keybindCatalogFor(
          fixtureVersion(
            dir,
            tag: '7.0 Build 146',
            release: 'v146',
            versionNumber: null,
          ),
        ),
        same(keybindCatalogV7),
      );
      expect(
        keybindCatalogFor(
          fixtureVersion(
            dir,
            tag: 'v8 Build 160.5',
            release: 'v160.5',
            versionNumber: null,
          ),
        ),
        same(keybindCatalogV8),
      );
      expect(
        keybindCatalogFor(
          fixtureVersion(
            dir,
            tag: '4.0 Build 88',
            release: 'v88',
            versionNumber: 4,
          ),
        ),
        isNull,
      );
    });
  });
}
