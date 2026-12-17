import 'dart:convert';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/domain/steam_client.dart';
import 'package:flutter_test/flutter_test.dart';

/// 「自动唤醒 Steam」开关的持久化
///
/// 走**真实存盘路径**（`jsonDecode(jsonEncode(...))`）：生成代码里嵌套字段写的是
/// 对象本身，只有 `jsonEncode` 才会去调它们的 `toJson()`（见 `pitfalls.md`）
void main() {
  test('老配置里没有这个字段时，读出来默认是开的', () {
    // 用户要的默认值就是「开」：Steam 版本来就该由 Steam 带着跑
    final options = LaunchOptions.fromJson(const {});
    expect(options.autoWakeSteam, isTrue);
  });

  test('关掉之后能存下来、也能读回来', () {
    final options = LaunchOptions.fromJson(const {})..autoWakeSteam = false;

    final restored = LaunchOptions.fromJson(
      jsonDecode(jsonEncode(options.toJson())) as Map<String, dynamic>,
    );

    expect(restored.autoWakeSteam, isFalse);
  });

  test('整份 Setting 往返也带着它（不会在嵌套里丢掉）', () {
    final setting = Setting.fromJson(const {})
      ..launchOptions.autoWakeSteam = false;

    final restored = Setting.fromJson(
      jsonDecode(jsonEncode(setting.toJson())) as Map<String, dynamic>,
    );

    expect(restored.launchOptions.autoWakeSteam, isFalse);
  });

  group('登录时刻解析（判「刚登录过」用）', () {
    test('多个账号时取最新的那个', () {
      // 玩家在 Steam 里挑哪个账号都行，登进去的那个 Timestamp 会刷新成最新
      const vdf = '''
"users"
{
	"76561198000000001"
	{
		"AccountName"		"old"
		"Timestamp"		"1700000000"
	}
	"76561198980830186"
	{
		"AccountName"		"newer"
		"Timestamp"		"1791039693"
	}
}
''';
      expect(SteamClient.parseLastLoginTimestamp(vdf), 1791039693);
    });

    test('没有 Timestamp 时给 null（读不到就不硬判）', () {
      expect(SteamClient.parseLastLoginTimestamp('"users"\n{\n}'), isNull);
      expect(SteamClient.parseLastLoginTimestamp(''), isNull);
    });

    test('大小写与空白都不敏感', () {
      expect(
        SteamClient.parseLastLoginTimestamp('"timestamp"   "1791039693"'),
        1791039693,
      );
    });
  });

  group('唤醒结果的提醒判据', () {
    test('本来就在跑 / 确认就绪：不打扰玩家', () {
      expect(SteamWakeOutcome.alreadyRunning.shouldWarn, isFalse);
      expect(SteamWakeOutcome.wokeReady.shouldWarn, isFalse);
    });

    test('等不到确认 / 唤不起来：要提醒', () {
      // 这两种情况下这一局很可能「显示 Steam 版本但没有功能」
      expect(SteamWakeOutcome.wokeUnconfirmed.shouldWarn, isTrue);
      expect(SteamWakeOutcome.failed.shouldWarn, isTrue);
    });

    test('玩家自己点了跳过：别再念叨他', () {
      expect(SteamWakeOutcome.skipped.shouldWarn, isFalse);
    });
  });
}
