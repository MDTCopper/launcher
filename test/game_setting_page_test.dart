import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_checkbox.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_slider.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/pages/setting/game/game_setting_page.dart';
import 'package:copper_launcher/ui/pages/setting/setting_page.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrapPage(Widget child) {
  final theme = buildTheme(Brightness.dark, ThemeColor.copper);
  final colors = theme.extension<AppColors>()!;
  return MaterialApp(
    theme: theme,
    locale: const Locale('zh'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(backgroundColor: colors.pageBackground, body: child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('game_setting_page_test_');
    AppPaths.overrideForTesting(tempDir.path);
    await initAppConfig();
  });

  tearDown(() async {
    AppPaths.overrideForTesting(null);
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  Mindustry makeVersionWithSettingsBin(Map<String, dynamic> entries) {
    final versionDir = Directory('${tempDir.path}/v146')
      ..createSync(recursive: true);
    final version = Mindustry(
      id: 'v146',
      tag: 'v146',
      release: '146',
      path: versionDir.path,
      jarPath: '${versionDir.path}/Mindustry.jar',
      launcher: LauncherType.mindustry,
      isBe: false,
      isolation: true,
      addTime: DateTime(2026, 10, 1),
    );
    final settingsBin = MindustrySettings.defaults();
    for (final entry in entries.entries) {
      settingsBin[entry.key] = entry.value;
    }
    File(version.settingPath).parent.createSync(recursive: true);
    settingsBin.saveTo(version.settingPath);
    return version;
  }

  testWidgets(
    '单项覆盖按钮控制控件可用性，未覆盖时展示 settings.bin 配置，且无左侧竖条',
    (tester) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1280, 900);

      final version = makeVersionWithSettingsBin({
        'hints': false,
        'locale': 'ja',
        'bridgeopacity': 45,
      });
      final fold = VersionFold(
        tag: 'Default',
        path: tempDir.path,
        versions: [version],
      );
      config.versionOptions.versionFolds.add(fold);
      config.versionOptions.selectedVersion = version;
      config.setting.mindustrySettingsOverride = true;

      await tester.pumpWidget(_wrapPage(const GameSettingPage()));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();

      Future<void> searchFor(String query) async {
        final field = find.byType(CuTextField).first;
        await tester.enterText(field, query);
        await tester.pumpAndSettle();
      }

      // 1. 开关项（hints）：未覆盖时禁用，且显示 settings.bin 中的 false
      await searchFor('hints');
      final hintsRow = find.byKey(const ValueKey('game-setting-spec-hints'));
      expect(hintsRow, findsOneWidget);

      final hintsToggle = find.byKey(
        const ValueKey('game-setting-override-hints'),
      );
      expect(hintsToggle, findsOneWidget);
      expect(tester.widget<CuCheckbox>(hintsToggle).value, isFalse);

      final hintsSwitchFinder = find.descendant(
        of: hintsRow,
        matching: find.byType(CuSwitch),
      );
      var hintsSwitch = tester.widget<CuSwitch>(hintsSwitchFinder);
      expect(hintsSwitch.enabled, isFalse);
      expect(hintsSwitch.value, isFalse);

      // 按下覆盖按钮：初始化为 settings.bin 当前值并解锁开关
      await tester.tap(hintsToggle);
      await tester.pumpAndSettle();

      expect(tester.widget<CuCheckbox>(hintsToggle).value, isTrue);
      hintsSwitch = tester.widget<CuSwitch>(hintsSwitchFinder);
      expect(hintsSwitch.enabled, isTrue);
      expect(hintsSwitch.value, isFalse);
      expect(config.setting.mindustrySettings.getValue('hints'), isFalse);

      // 验证已覆盖项没有左侧 3px 竖条装饰
      final leftBarDecorations = find.descendant(
        of: hintsRow,
        matching: find.byWidgetPredicate((widget) {
          if (widget is! DecoratedBox) return false;
          final dec = widget.decoration;
          if (dec is! BoxDecoration) return false;
          final border = dec.border;
          return border is Border && border.left.width == 3;
        }),
      );
      expect(leftBarDecorations, findsNothing);

      // 开启开关修改覆盖值
      await tester.tap(hintsSwitchFinder);
      await tester.pumpAndSettle();
      expect(config.setting.mindustrySettings.getValue('hints'), isTrue);
      expect(tester.widget<CuSwitch>(hintsSwitchFinder).value, isTrue);

      // 关闭覆盖按钮：清除覆盖、重新禁用并回显 settings.bin 中的 false
      await tester.tap(hintsToggle);
      await tester.pumpAndSettle();
      expect(config.setting.mindustrySettings.getValue('hints'), isNull);
      hintsSwitch = tester.widget<CuSwitch>(hintsSwitchFinder);
      expect(hintsSwitch.enabled, isFalse);
      expect(hintsSwitch.value, isFalse);

      // 2. 选项项（locale）：未覆盖时禁用并显示 settings.bin 中的 ja
      await searchFor('locale');
      final localeRow = find.byKey(const ValueKey('game-setting-spec-locale'));
      expect(localeRow, findsOneWidget);
      final localeToggle = find.byKey(
        const ValueKey('game-setting-override-locale'),
      );
      final localeSelectFinder = find.descendant(
        of: localeRow,
        matching: find.byType(CuSelect<String>),
      );
      var localeSelect = tester.widget<CuSelect<String>>(localeSelectFinder);
      expect(localeSelect.enabled, isFalse);
      expect(localeSelect.value, 'ja');

      await tester.tap(localeToggle);
      await tester.pumpAndSettle();
      localeSelect = tester.widget<CuSelect<String>>(localeSelectFinder);
      expect(localeSelect.enabled, isTrue);
      expect(localeSelect.value, 'ja');
      expect(config.setting.mindustrySettings.getValue('locale'), 'ja');

      await tester.tap(localeToggle);
      await tester.pumpAndSettle();
      expect(config.setting.mindustrySettings.getValue('locale'), isNull);
      expect(
        tester.widget<CuSelect<String>>(localeSelectFinder).enabled,
        isFalse,
      );

      // 3. 整数滑条项（bridgeopacity）：未覆盖时禁用并显示 settings.bin 中的 45
      await searchFor('bridgeopacity');
      final bridgeRow = find.byKey(
        const ValueKey('game-setting-spec-bridgeopacity'),
      );
      expect(bridgeRow, findsOneWidget);
      final bridgeToggle = find.byKey(
        const ValueKey('game-setting-override-bridgeopacity'),
      );
      final bridgeSliderFinder = find.descendant(
        of: bridgeRow,
        matching: find.byType(CuSlider),
      );
      var bridgeSlider = tester.widget<CuSlider>(bridgeSliderFinder);
      expect(bridgeSlider.enabled, isFalse);
      expect(bridgeSlider.valueLabel, '45%');

      await tester.tap(bridgeToggle);
      await tester.pumpAndSettle();
      bridgeSlider = tester.widget<CuSlider>(bridgeSliderFinder);
      expect(bridgeSlider.enabled, isTrue);
      expect(config.setting.mindustrySettings.getValue('bridgeopacity'), 45);
    },
  );

  testWidgets(
    '设置页分项来回切换时，游戏设置页的大滚动偏移不会莫名跳到最底部',
    (tester) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(1280, 720);
      SettingPage.debugResetSection(1);

      await tester.pumpWidget(_wrapPage(const SettingPage()));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();

      ScrollableState findGameScrollable() {
        final listFinder = find.descendant(
          of: find.byType(GameSettingPage),
          matching: find.byType(Scrollable),
        );
        return tester.state<ScrollableState>(listFinder.first);
      }

      for (final scrollTo in [1000.0, 1400.0, 1800.0]) {
        final beforeScrollable = findGameScrollable();
        beforeScrollable.position.jumpTo(scrollTo);
        await tester.pumpAndSettle();
        final expectedPixels = beforeScrollable.position.pixels;

        // 切换到启动项分项
        await tester.tap(find.byIcon(CuIcons.rocket));
        await tester.pumpAndSettle();

        // 切回游戏内设置分项
        await tester.tap(find.byIcon(CuIcons.gamepad));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();

        final afterScrollable = findGameScrollable();
        expect(
          afterScrollable.position.pixels,
          closeTo(expectedPixels, 1.0),
          reason:
              '切回游戏设置页后偏移量应保持在 $expectedPixels 附近，实际为 ${afterScrollable.position.pixels} / ${afterScrollable.position.maxScrollExtent}',
        );
      }
    },
  );
}
