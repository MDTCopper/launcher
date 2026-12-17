import 'dart:convert';

import 'package:copper_launcher/core/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

/// 启动器行为设置：默认值、老配置迁移与 JSON 往返
void main() {
  group('默认值', () {
    test('关窗 / 游戏运行时关窗 / 游戏启动后 / 快捷方式退出', () {
      final personalization = PersonalizationOptions.fromJson({});

      expect(personalization.windowCloseAction, WindowCloseAction.exit);
      expect(
        personalization.gameRunningCloseAction,
        GameRunningCloseAction.closeKeepService,
      );
      expect(
        personalization.launcherPostLaunchBehavior,
        LauncherPostLaunchBehavior.none,
      );
      expect(
        personalization.shortcutExitAction,
        ShortcutExitAction.backToLauncher,
      );
    });

    test('游戏启动后有三档，不再有旧值 tray', () {
      final names = LauncherPostLaunchBehavior.values
          .map((behavior) => behavior.name)
          .toList();

      expect(names, ['none', 'closeKeepService', 'minimizeToTray']);
    });
  });

  group('老配置迁移', () {
    test('launcherPostLaunchBehavior 的 tray 迁到 minimizeToTray', () {
      final personalization = PersonalizationOptions.fromJson({
        'launcherPostLaunchBehavior': 'tray',
      });

      expect(
        personalization.launcherPostLaunchBehavior,
        LauncherPostLaunchBehavior.minimizeToTray,
      );
    });

    test('认不出的枚举值回退默认', () {
      final personalization = PersonalizationOptions.fromJson({
        'launcherPostLaunchBehavior': 'no-such-behavior',
        'gameRunningCloseAction': 'no-such-action',
      });

      expect(
        personalization.launcherPostLaunchBehavior,
        LauncherPostLaunchBehavior.none,
      );
      expect(
        personalization.gameRunningCloseAction,
        GameRunningCloseAction.closeKeepService,
      );
      expect(personalization.windowCloseAction, WindowCloseAction.exit);
    });

    test('新值按名字读回，旧字段 restoreWindowOnGameExit 不再影响行为', () {
      final personalization = PersonalizationOptions.fromJson({
        'launcherPostLaunchBehavior': 'closeKeepService',
        'gameRunningCloseAction': 'minimizeToTray',
        'restoreWindowOnGameExit': false,
      });

      expect(
        personalization.launcherPostLaunchBehavior,
        LauncherPostLaunchBehavior.closeKeepService,
      );
      expect(
        personalization.gameRunningCloseAction,
        GameRunningCloseAction.minimizeToTray,
      );
    });
  });

  group('JSON 往返', () {
    test('AppConfig 存盘再读回，三个行为都保持', () {
      final config = AppConfig(
        version: 'test',
        setting: Setting.fromJson({
          'personalizationOptions': {
            'windowCloseAction': 'minimizeToTray',
            'gameRunningCloseAction': 'minimizeToTray',
            'launcherPostLaunchBehavior': 'closeKeepService',
            'shortcutExitAction': 'backToHome',
          },
        }),
      );

      final restored = AppConfig.fromJson(
        jsonDecode(jsonEncode(config.toJson())) as Map<String, dynamic>,
      );
      final personalization = restored.setting.personalizationOptions;

      expect(
        personalization.windowCloseAction,
        WindowCloseAction.minimizeToTray,
      );
      expect(
        personalization.gameRunningCloseAction,
        GameRunningCloseAction.minimizeToTray,
      );
      expect(
        personalization.launcherPostLaunchBehavior,
        LauncherPostLaunchBehavior.closeKeepService,
      );
      expect(personalization.shortcutExitAction, ShortcutExitAction.backToHome);
    });

    test('迁移后的旧配置会按新名字写回', () {
      final personalization = PersonalizationOptions.fromJson({
        'launcherPostLaunchBehavior': 'tray',
      });
      final json =
          jsonDecode(jsonEncode(personalization.toJson()))
              as Map<String, dynamic>;

      expect(json['launcherPostLaunchBehavior'], 'minimizeToTray');
      expect(json['gameRunningCloseAction'], 'closeKeepService');
    });
  });
}
