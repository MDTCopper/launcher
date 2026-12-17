import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_slider.dart';
import 'package:copper_launcher/ui/pages/setting/download_setting_page.dart';
import 'package:copper_launcher/ui/pages/setting/launcher_setting_page.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;

  setUp(() async {
    tempRoot = Directory.systemTemp.createTempSync('setting_ui_regression_');
    AppPaths.overrideForTesting(tempRoot.path);
    await initAppConfig();
  });

  tearDown(() {
    AppPaths.overrideForTesting(null);
    if (tempRoot.existsSync()) {
      tempRoot.deleteSync(recursive: true);
    }
  });

  Widget wrapPage(Widget child, {Locale locale = const Locale('en')}) {
    return MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildTheme(Brightness.dark, ThemeColor.copper),
      home: Scaffold(body: child),
    );
  }

  testWidgets('DownloadSettingPage 线程滑动条按 1..16 归一化映射并准确写回 maxTread', (
    tester,
  ) async {
    config.setting.downloadOptions.maxTread = 8;

    await tester.pumpWidget(wrapPage(const DownloadSettingPage()));
    await tester.pumpAndSettle();

    final sliderFinder = find.byKey(
      const ValueKey('downloadSettingThreadsSlider'),
    );
    expect(sliderFinder, findsOneWidget);

    CuSlider slider = tester.widget<CuSlider>(sliderFinder);
    expect(slider.min, 1);
    expect(slider.max, 16);
    expect(slider.divisions, 15);
    expect(slider.value, closeTo(7 / 15, 1e-6));

    // 模拟拉到最左 (0.0 -> 1)
    slider.onChanged(0.0);
    await tester.pump();
    expect(config.setting.downloadOptions.maxTread, 1);
    slider = tester.widget<CuSlider>(sliderFinder);
    expect(slider.value, closeTo(0.0, 1e-6));

    // 模拟拉到中间 (0.5 -> 9)
    slider.onChanged(0.5);
    await tester.pump();
    expect(config.setting.downloadOptions.maxTread, 9);
    slider = tester.widget<CuSlider>(sliderFinder);
    expect(slider.value, closeTo(8 / 15, 1e-6));

    // 模拟拉到最右 (1.0 -> 16)
    slider.onChanged(1.0);
    await tester.pump(const Duration(seconds: 2));
    expect(config.setting.downloadOptions.maxTread, 16);
    slider = tester.widget<CuSlider>(sliderFinder);
    expect(slider.value, closeTo(1.0, 1e-6));
  });

  testWidgets('LauncherSettingPage 语言切换使用下拉框 CuSelect 且切换生效', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    config.setting.personalizationOptions.localeCode = '';

    await tester.pumpWidget(wrapPage(const LauncherSettingPage()));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('launcherLanguageSegment')),
      findsNothing,
    );

    final selectFinder = find.byKey(const ValueKey('launcherLanguageSelect'));
    expect(selectFinder, findsOneWidget);

    final select = tester.widget<CuSelect<String>>(selectFinder);
    expect(select.value, '');
    expect(select.options.map((o) => o.value).toList(), ['', 'zh', 'en']);
    expect(select.options.first.label, 'Follow System');

    select.onChanged('en');
    await tester.pump(const Duration(seconds: 2));
    expect(config.setting.personalizationOptions.localeCode, 'en');
  });
}
