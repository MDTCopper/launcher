import 'dart:io';
import 'dart:ui' as ui;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/pages/resource/mod_view_page.dart';
import 'package:copper_launcher/ui/pages/setting/game/game_setting_page.dart';
import 'package:copper_launcher/ui/pages/setting/launch_setting_page.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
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

List<ModOfficialListEntry> _sampleMods() => [
      ModOfficialListEntry(
        repo: 'Anuken/ExampleJavaMod',
        name: '[accent]Example Java Mod[]',
        author: 'Anuken',
        lastUpdated: DateTime.utc(2026, 11, 10),
        stars: 420,
        minGameVersion: '146',
        hasScripts: false,
        hasJava: true,
        description: '示例 Java 模组，测试窄屏和宽屏卡片视图排版与信息密度。',
        totalDownloads: 15800,
        heatRank: 1,
      ),
      ModOfficialListEntry(
        repo: 'rainfallllll/Obelisk',
        name: '[gold]Obelisk 方碑[]',
        author: 'rainfallllll',
        lastUpdated: DateTime.utc(2026, 12, 1),
        stars: 312,
        minGameVersion: '154',
        hasScripts: false,
        hasJava: true,
        description: '工业热力学与轨道物流科幻拓展模组，包含多阶段战役与完整产线。',
        totalDownloads: 9200,
        heatRank: 2,
      ),
      ModOfficialListEntry(
        repo: 'community/JsonPack',
        name: 'Lightweight Json Pack',
        author: 'Community',
        lastUpdated: DateTime.utc(2026, 10, 15),
        stars: 85,
        minGameVersion: '146',
        hasScripts: false,
        hasJava: false,
        description: '轻量 JSON 建筑扩展包，补充实用物流与防御炮台。',
        totalDownloads: 3400,
        heatRank: 3,
      ),
    ];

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

void main() {
  late Directory tempDir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tempDir = await Directory.systemTemp.createTemp('v05_mod_setting_audit_');
    AppPaths.overrideForTesting(tempDir.path);
    await initAppConfig();
    await _loadFontsIfRendering();
  });

  tearDownAll(() async {
    AppPaths.overrideForTesting(null);
    if (tempDir.existsSync()) {
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    }
  });

  testWidgets('ModViewPage 默认卡片视图在 360px/1280px 零溢出且启用卡片排版', (tester) async {
    ModViewPage.debugSeedModsForTesting(mods: _sampleMods());

    final narrowKey = GlobalKey();
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrapPage(narrowKey, const ModViewPage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 900));
    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey('mod-card-Anuken/ExampleJavaMod')),
      findsOneWidget,
    );
    await _captureIfRequested(tester, narrowKey, 'mod_cards_narrow_360.png');

    final wideKey = GlobalKey();
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpWidget(_wrapPage(wideKey, const ModViewPage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 900));
    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey('mod-card-Anuken/ExampleJavaMod')),
      findsOneWidget,
    );
    await _captureIfRequested(tester, wideKey, 'mod_cards_wide_1280.png');
  });

  testWidgets('LaunchSettingPage 与 GameSettingPage 360px/1280px 零溢出', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;

    // 1. LaunchSettingPage 360px
    final launchNarrowKey = GlobalKey();
    tester.view.physicalSize = const Size(360, 820);
    await tester.pumpWidget(_wrapPage(launchNarrowKey, const LaunchSettingPage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 900));
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, launchNarrowKey, 'launch_setting_narrow_360.png');

    // 2. LaunchSettingPage 1280px
    final launchWideKey = GlobalKey();
    tester.view.physicalSize = const Size(1280, 820);
    await tester.pumpWidget(_wrapPage(launchWideKey, const LaunchSettingPage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 900));
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, launchWideKey, 'launch_setting_wide_1280.png');

    // 3. GameSettingPage 360px
    final gameNarrowKey = GlobalKey();
    tester.view.physicalSize = const Size(360, 820);
    await tester.pumpWidget(_wrapPage(gameNarrowKey, const GameSettingPage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 900));
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, gameNarrowKey, 'game_setting_narrow_360.png');

    // 4. GameSettingPage 1280px
    final gameWideKey = GlobalKey();
    tester.view.physicalSize = const Size(1280, 820);
    await tester.pumpWidget(_wrapPage(gameWideKey, const GameSettingPage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 900));
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, gameWideKey, 'game_setting_wide_1280.png');
  });
}
