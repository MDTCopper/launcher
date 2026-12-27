import 'dart:io';
import 'dart:ui' as ui;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/pages/setting/about_page.dart';
import 'package:copper_launcher/ui/pages/setting/download_setting_page.dart';
import 'package:copper_launcher/ui/pages/setting/launcher_setting_page.dart';
import 'package:copper_launcher/ui/pages/setting/license_page.dart';
import 'package:copper_launcher/ui/pages/setting/mobile_runtime_page.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _loadFontsIfRendering() async {
  if (Platform.environment['RENDER_SHOTS_DIR'] == null) return;
  final cjk = File('/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc');
  if (cjk.existsSync()) {
    await (FontLoader('TestCJK')
          ..addFont(Future.value(ByteData.sublistView(cjk.readAsBytesSync()))))
        .load();
  }
  final icons = File('assets/fonts/copper_icons.ttf');
  if (icons.existsSync()) {
    await (FontLoader('CopperIcons')
          ..addFont(
            Future.value(ByteData.sublistView(icons.readAsBytesSync())),
          ))
        .load();
  }
}

Future<void> _captureIfRequested(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String filename,
) async {
  final outDir = Platform.environment['RENDER_SHOTS_DIR'];
  if (outDir == null || outDir.isEmpty) return;
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 2.0);
  final bytes = await tester.runAsync(() async {
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  });
  if (bytes == null) return;
  final dir = Directory(outDir);
  if (!dir.existsSync()) dir.createSync(recursive: true);
  File('$outDir/$filename').writeAsBytesSync(bytes);
}

Widget _wrapPage(GlobalKey boundaryKey, Widget child) {
  final useCjk = Platform.environment['RENDER_SHOTS_DIR'] != null;
  final base = buildTheme(Brightness.dark, ThemeColor.copper);
  final colors = base.extension<AppColors>()!;
  final theme = useCjk
      ? base.copyWith(
          textTheme: base.textTheme.apply(fontFamily: 'TestCJK'),
        )
      : base;
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: const Locale('zh'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: theme,
    home: RepaintBoundary(
      key: boundaryKey,
      child: Scaffold(
        backgroundColor: colors.pageBackground,
        body: child,
      ),
    ),
  );
}

Future<void> _pumpEntrance(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 900));
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tempDir = await Directory.systemTemp.createTemp('v05_setting_tail_');
    AppPaths.overrideForTesting(tempDir.path);
    await initAppConfig();
    await _loadFontsIfRendering();
    LicenseRegistry.addLicense(() async* {
      yield const LicenseEntryWithLineBreaks(
        ['copper_sample_pkg'],
        'MIT License\n\nPermission is hereby granted, free of charge.',
      );
      yield const LicenseEntryWithLineBreaks(
        ['flutter'],
        'BSD 3-Clause License\n\nRedistribution and use in source and binary forms.',
      );
    });
  });

  tearDownAll(() async {
    MobileRuntimePage.debugVersionsLoader = null;
    AppPaths.overrideForTesting(null);
    if (tempDir.existsSync()) {
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    }
  });

  testWidgets('启动器设置、下载设置、移动端运行环境在 360px/1280px 零溢出', (tester) async {
    MobileRuntimePage.debugVersionsLoader = () async => (
      jreVersions: const ['25', '21', '17'],
      bridgeTags: const ['v0.5.0', 'v0.4.2'],
    );
    addTearDown(() => MobileRuntimePage.debugVersionsLoader = null);
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;

    // 1. LauncherSettingPage 360px & 1280px
    final k1 = GlobalKey();
    tester.view.physicalSize = const Size(360, 820);
    await tester.pumpWidget(_wrapPage(k1, const LauncherSettingPage()));
    await _pumpEntrance(tester);
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, k1, 'launcher_setting_narrow_360.png');

    final k2 = GlobalKey();
    tester.view.physicalSize = const Size(1280, 820);
    await tester.pumpWidget(_wrapPage(k2, const LauncherSettingPage()));
    await _pumpEntrance(tester);
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, k2, 'launcher_setting_wide_1280.png');

    // 2. DownloadSettingPage 360px & 1280px
    final k3 = GlobalKey();
    tester.view.physicalSize = const Size(360, 820);
    await tester.pumpWidget(_wrapPage(k3, const DownloadSettingPage()));
    await _pumpEntrance(tester);
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, k3, 'download_setting_narrow_360.png');

    final k4 = GlobalKey();
    tester.view.physicalSize = const Size(1280, 820);
    await tester.pumpWidget(_wrapPage(k4, const DownloadSettingPage()));
    await _pumpEntrance(tester);
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, k4, 'download_setting_wide_1280.png');

    // 3. MobileRuntimePage 360px
    final k5 = GlobalKey();
    tester.view.physicalSize = const Size(360, 820);
    await tester.pumpWidget(_wrapPage(k5, const MobileRuntimePage()));
    await _pumpEntrance(tester);
    expect(tester.takeException(), isNull);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 100));
    await _captureIfRequested(tester, k5, 'mobile_runtime_narrow_360.png');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets('关于页与开源许可页在 360px/1280px 零溢出且许可展开正常', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;

    // 1. AboutPage 360px & 1280px
    final k1 = GlobalKey();
    tester.view.physicalSize = const Size(360, 820);
    await tester.pumpWidget(_wrapPage(k1, const AboutPage()));
    await _pumpEntrance(tester);
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, k1, 'about_narrow_360.png');

    final k2 = GlobalKey();
    tester.view.physicalSize = const Size(1280, 820);
    await tester.pumpWidget(_wrapPage(k2, const AboutPage()));
    await _pumpEntrance(tester);
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, k2, 'about_wide_1280.png');

    // 2. OpenSourceLicensePage 360px & 1280px (including expanded tile)
    final k3 = GlobalKey();
    tester.view.physicalSize = const Size(360, 820);
    await tester.pumpWidget(_wrapPage(k3, const OpenSourceLicensePage()));
    await _pumpEntrance(tester);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('copper_sample_pkg'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, k3, 'license_narrow_360.png');

    final k4 = GlobalKey();
    tester.view.physicalSize = const Size(1280, 820);
    await tester.pumpWidget(_wrapPage(k4, const OpenSourceLicensePage()));
    await _pumpEntrance(tester);
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, k4, 'license_wide_1280.png');
  });
}
