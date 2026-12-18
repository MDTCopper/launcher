import 'dart:io';
import 'dart:ui' as ui;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/mindustry_top/mindustry_top_map_meta.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/navigation/cu_page_rail.dart';
import 'package:copper_launcher/ui/pages/resource/map_view_page.dart';
import 'package:copper_launcher/ui/pages/resource/mod_view_page.dart';
import 'package:copper_launcher/ui/pages/resource/resource_page.dart';
import 'package:copper_launcher/ui/pages/setting/about_page.dart';
import 'package:copper_launcher/ui/pages/setting/setting_page.dart';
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

Widget _wrapApp(GlobalKey boundaryKey, Widget child) {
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

List<ModOfficialListEntry> _sampleMods() => [
  ModOfficialListEntry(
    repo: 'Anuken/ExampleJavaMod',
    name: 'Example Java Mod',
    author: 'Anuken',
    lastUpdated: DateTime.utc(2026, 11, 10),
    stars: 420,
    minGameVersion: '146',
    hasScripts: false,
    hasJava: true,
    description: '示例 Java 模组，测试窄屏和标准屏排版。',
    totalDownloads: 15800,
    heatRank: 1,
  ),
  ModOfficialListEntry(
    repo: 'rainfallllll/Obelisk',
    name: 'Obelisk 方碑',
    author: 'rainfallllll',
    lastUpdated: DateTime.utc(2026, 12, 1),
    stars: 312,
    minGameVersion: '154',
    hasScripts: false,
    hasJava: true,
    description: '工业热力学与轨道物流科幻拓展模组。',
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
    description: '轻量 JSON 建筑扩展包。',
    totalDownloads: 3400,
    heatRank: 3,
  ),
];

List<MindustryTopMapMeta> _sampleMaps() => [
  MindustryTopMapMeta(
    id: 1001,
    name: '赛普罗裂谷防线',
    description: '多波次混合空地进攻，前期紧凑发育，中后期需要完善电力与冷却防线。',
    latestThreadId: 5001,
    previewUrl: 'https://example.invalid/map-1.png',
    tags: [MindustryTopMapTag.fromRaw('v146')],
    width: 300,
    height: 300,
    mode: MindustryTopMapMode.survive,
  ),
  MindustryTopMapMeta(
    id: 1002,
    name: '双核心对称竞技场',
    description: '标准 2v2 对称 PVP 地图，中路钛与钍资源丰富。',
    latestThreadId: 5002,
    previewUrl: 'https://example.invalid/map-2.png',
    tags: [MindustryTopMapTag.fromRaw('v154')],
    width: 240,
    height: 240,
    mode: MindustryTopMapMode.pvp,
  ),
];

void main() {
  late Directory tempDir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tempDir = await Directory.systemTemp.createTemp('v05_res_set_test_');
    AppPaths.overrideForTesting(tempDir.path);
    await initAppConfig();
    await _loadFontsIfRendering();
  });

  tearDownAll(() async {
    AppPaths.overrideForTesting(null);
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets('ResourcePage 窄屏模组与地图布局零溢出且宽屏侧栏受 StageItem 托管', (
    tester,
  ) async {
    ModViewPage.debugSeedModsForTesting(mods: _sampleMods());
    MapViewPage.debugSeedMapsForTesting(_sampleMaps());

    // 1. 窄屏 360px 模组页
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final modKey = GlobalKey();
    await tester.pumpWidget(_wrapApp(modKey, const ModViewPage()));
    await tester.pumpAndSettle();
    expect(find.text('Example Java Mod'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, modKey, 'resource_mod_narrow_360.png');

    // 2. 窄屏 360px 地图页（行尾下载按钮应隐藏，避免挤压标题）
    final mapKey = GlobalKey();
    await tester.pumpWidget(_wrapApp(mapKey, const MapViewPage()));
    await tester.pumpAndSettle();
    expect(find.text('赛普罗裂谷防线'), findsOneWidget);
    expect(find.widgetWithText(CuButton, '下载'), findsNothing);
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, mapKey, 'resource_map_narrow_360.png');

    // 3. 宽屏 1280px 资源页（CuPageRail 由 StageItem 托管）
    tester.view.physicalSize = const Size(1280, 800);
    ResourcePage.debugResetSection(0);
    final resWideKey = GlobalKey();
    await tester.pumpWidget(_wrapApp(resWideKey, const ResourcePage()));
    await tester.pumpAndSettle();
    expect(
      find.ancestor(
        of: find.byType(CuPageRail),
        matching: find.byType(StageItem),
      ),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, resWideKey, 'resource_wide_1280.png');
  });

  testWidgets('SettingPage 与 AboutPage 在宽屏与窄屏下零溢出且侧栏受 StageItem 托管', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SettingPage.debugResetSection(5); // 关于页
    final settingWideKey = GlobalKey();
    await tester.pumpWidget(_wrapApp(settingWideKey, const SettingPage()));
    await tester.pumpAndSettle();
    expect(find.text('Copper Launcher'), findsOneWidget);
    expect(
      find.ancestor(
        of: find.byType(CuPageRail),
        matching: find.byType(StageItem),
      ),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, settingWideKey, 'setting_about_wide_1280.png');

    // 窄屏 360px 关于页
    tester.view.physicalSize = const Size(360, 780);
    final aboutNarrowKey = GlobalKey();
    await tester.pumpWidget(_wrapApp(aboutNarrowKey, const AboutPage()));
    await tester.pumpAndSettle();
    expect(find.text('Copper Launcher'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, aboutNarrowKey, 'about_narrow_360.png');
  });
}
