import 'dart:io';

import 'package:copper_launcher/data/mindustry/settings/settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

/// `mod-<内部名>-enabled` 的读取：settings.bin 是磁盘上的游戏文件，
/// 键名边界（如恰好叫 `mod-enabled`）不能把整份启用状态读崩
void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('settings_modstates');
  });

  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  Map<String, bool> statesOf(Map<String, Object?> values) {
    final path = p.join(dir.path, 'settings.bin');
    writeSettingsBin(path, values);
    return MindustrySettings.fromFile(path).modStates;
  }

  test('正常键：内部名取前后缀中间那段', () {
    expect(statesOf({'mod-obelisk-enabled': false, 'locale': 'zh_CN'}), {
      'obelisk': false,
    });
    expect(statesOf({'mod-new-horizon-enabled': true}), {'new-horizon': true});
  });

  test('键名恰好是 `mod-enabled`：跳过它，别的照读', () {
    expect(statesOf({'mod-enabled': true, 'mod-obelisk-enabled': false}), {
      'obelisk': false,
    });
  });

  test('前后缀拼起来只剩空名（`mod--enabled`）：跳过去，不写空键', () {
    expect(statesOf({'mod--enabled': true, 'mod-obelisk-enabled': true}), {
      'obelisk': true,
    });
  });

  test('只沾一边的键名不算', () {
    expect(
      statesOf({'mod-': true, '-enabled': true, 'mod-obelisk': true}),
      isEmpty,
    );
  });

  test('值不是 bool 的不算启用状态', () {
    expect(statesOf({'mod-obelisk-enabled': 1}), isEmpty);
  });
}
