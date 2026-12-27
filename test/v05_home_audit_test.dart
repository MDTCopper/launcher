import 'dart:io';
import 'dart:ui' as ui;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/pages/home/home_page.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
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

Future<void> _capture(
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

ThemeData _buildTheme() {
  final useCjk = Platform.environment['RENDER_SHOTS_DIR'] != null;
  final base = buildTheme(Brightness.dark, ThemeColor.copper);
  return useCjk
      ? base.copyWith(textTheme: base.textTheme.apply(fontFamily: 'TestCJK'))
      : base;
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tempDir = await Directory.systemTemp.createTemp('v05_home_audit_');
    AppPaths.overrideForTesting(tempDir.path);
    await initAppConfig();
    await _loadFontsIfRendering();
  });

  tearDownAll(() async {
    if (tempDir.existsSync()) {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    }
  });

  testWidgets('Audit HomePage on 360px portrait (empty & populated) and 1280px desktop', (
    tester,
  ) async {
    // 1. Portrait 360px with no selected version (compact empty dock)
    config.versionOptions.versionFolds.clear();
    config.versionOptions.selectedVersion = null;
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;

    final keyEmpty = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: _buildTheme(),
        home: RepaintBoundary(
          key: keyEmpty,
          child: const Scaffold(body: LaunchPage()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    await _capture(tester, keyEmpty, 'home_portrait_empty_360.png');

    // 2. Populate with sample versions
    final now = DateTime.now();
    final v1 = Mindustry(
      id: 'v146_demo',
      tag: 'Mindustry v146.0',
      release: 'v146',
      path: '${tempDir.path}/v146',
      jarPath: '${tempDir.path}/v146/Mindustry.jar',
      addTime: now.subtract(const Duration(days: 7)),
      isBe: false,
      isolation: true,
      launcher: LauncherType.mindustry,
      playTime: const Duration(hours: 12, minutes: 30),
      lastLaunchTime: now.subtract(const Duration(hours: 2)),
    );
    final v2 = Mindustry(
      id: 'be_demo',
      tag: 'Bleeding Edge 24800',
      release: '24800',
      path: '${tempDir.path}/be',
      jarPath: '${tempDir.path}/be/Mindustry.jar',
      addTime: now.subtract(const Duration(days: 3)),
      isBe: true,
      isolation: false,
      launcher: LauncherType.mindustry,
      playTime: const Duration(minutes: 45),
      lastLaunchTime: now.subtract(const Duration(days: 1)),
    );
    final fold = VersionFold(
      tag: '默认目录',
      path: tempDir.path,
      versions: [v1, v2],
    );
    config.versionOptions.versionFolds.add(fold);
    config.versionOptions.selectedVersion = v1;

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    await _capture(tester, keyEmpty, 'home_portrait_populated_360.png');

    // 3. Desktop 1280x720
    tester.view.physicalSize = const Size(1280, 720);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    final keyDesktop = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: _buildTheme(),
        home: RepaintBoundary(
          key: keyDesktop,
          child: const Scaffold(body: LaunchPage()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    await _capture(tester, keyDesktop, 'home_desktop_1280.png');

    // Clean up
    config.versionOptions.selectedVersion = null;
    config.versionOptions.versionFolds.clear();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    tester.view.reset();
  });
}
