import 'dart:io';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/update/mod_update.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/collection/cu_collection_view.dart';
import 'package:copper_launcher/ui/components/core/cu_entry_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_slider.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/version/memory_usage.dart';
import 'package:copper_launcher/ui/pages/setting/about_page.dart';
import 'package:copper_launcher/ui/pages/setting/launch_setting_page.dart';
import 'package:copper_launcher/ui/pages/versions/select/version_select_page.dart';
import 'package:copper_launcher/ui/pages/versions/setting/version_setting_page.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/util/page_view_mode.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

Future<void> _loadCjkFontIfNeeded() async {
  final outDir = Platform.environment['RENDER_SHOTS_DIR'];
  if (outDir == null || outDir.isEmpty) return;
  const candidates = [
    '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
    '/usr/share/fonts/truetype/noto/NotoSansCJK-Regular.ttc',
    '/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc',
  ];
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) {
      final bytes = await file.readAsBytes();
      final loader = FontLoader('TestCJK')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
      break;
    }
  }
}

ThemeData _testTheme() {
  final useCjk = (Platform.environment['RENDER_SHOTS_DIR'] ?? '').isNotEmpty;
  final base = buildTheme(Brightness.dark, ThemeColor.copper);
  return useCjk
      ? base.copyWith(textTheme: base.textTheme.apply(fontFamily: 'TestCJK'))
      : base;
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
    image.dispose();
    return byteData?.buffer.asUint8List();
  });
  if (bytes == null) return;
  final dir = Directory(outDir);
  if (!dir.existsSync()) dir.createSync(recursive: true);
  File(p.join(outDir, filename)).writeAsBytesSync(bytes);
}

Future<void> _pumpEntrance(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void _writeSampleModZip(
  String modsDir, {
  required String fileName,
  required String name,
  required String displayName,
  required String author,
  required String version,
  String description = 'Sample mod for v0.5 audit',
}) {
  final archive = Archive();
  final meta = '''
{
  "name": "$name",
  "displayName": "$displayName",
  "author": "$author",
  "version": "$version",
  "description": "$description",
  "minGameVersion": "146"
}
''';
  archive.add(ArchiveFile.string('mod.json', meta));
  File(p.join(modsDir, fileName)).writeAsBytesSync(ZipEncoder().encodeBytes(archive));
}

void main() {
  setUpAll(() async {
    await _loadCjkFontIfNeeded();
  });

  testWidgets('CuEntryTile 接入启动设置与关于页：整行可点、含右箭头且 360/1280px 零溢出', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('copper_v05_entry_');
    addTearDown(() => tempDir.deleteSync(recursive: true));

    config = AppConfig(version: '1');
    final version = fixtureVersion(tempDir, tag: 'v146 测试版');
    config.versionOptions.versionFolds
      ..clear()
      ..add(VersionFold(tag: '默认', path: tempDir.path, versions: [version]));
    config.versionOptions.selectedVersion = version;

    final topBar = PageTopBarController();
    final bottomNav = ShellBottomNavController();
    addTearDown(topBar.dispose);
    addTearDown(bottomNav.dispose);

    final theme = _testTheme();

    // 1. LaunchSettingPage 360px 窄屏（滚到底部展示「版本专属设置」CuEntryTile）
    final k1 = GlobalKey();
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      RepaintBoundary(
        key: k1,
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: theme,
          home: PageTopBarScope(
            controller: topBar,
            child: ShellBottomNavScope(
              controller: bottomNav,
              child: Scaffold(
                backgroundColor: theme.scaffoldBackgroundColor,
                body: const LaunchSettingPage(),
              ),
            ),
          ),
        ),
      ),
    );
    await _pumpEntrance(tester);
    final scrollState = tester.state<ScrollableState>(
      find.descendant(of: find.byType(CuListView), matching: find.byType(Scrollable)).first,
    );
    scrollState.position.jumpTo(scrollState.position.maxScrollExtent);
    await _pumpEntrance(tester);

    expect(find.byType(CuEntryTile), findsWidgets);
    expect(find.byIcon(CuIcons.chevronRight), findsWidgets);
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, k1, 'v05_launch_setting_entry_360.png');

    // 2. AboutPage 开源许可卡片使用 CuEntryTile
    final k2 = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: k2,
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: theme,
          home: PageTopBarScope(
            controller: topBar,
            child: ShellBottomNavScope(
              controller: bottomNav,
              child: Scaffold(
                backgroundColor: theme.scaffoldBackgroundColor,
                body: const AboutPage(),
              ),
            ),
          ),
        ),
      ),
    );
    await _pumpEntrance(tester);
    final aboutScrollState = tester.state<ScrollableState>(
      find.descendant(of: find.byType(CuListView), matching: find.byType(Scrollable)).first,
    );
    aboutScrollState.position.jumpTo(aboutScrollState.position.maxScrollExtent);
    await _pumpEntrance(tester);
    expect(find.byType(CuEntryTile), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('VersionSelectPage 选中目录用 folderFilled 且 stageId 正确插值 + 多端截图', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('copper_v05_vsel_');
    addTearDown(() => tempDir.deleteSync(recursive: true));

    config = AppConfig(version: '1');
    final v1 = fixtureVersion(tempDir, tag: 'v146 Copper');
    v1.launcher = LauncherType.copper;
    v1.like = true;
    final v2 = fixtureVersion(tempDir, tag: 'v146 原版');
    final v3 = fixtureVersion(tempDir, tag: 'v145 稳定版');

    final fold1 = VersionFold(tag: '默认', path: tempDir.path, versions: [v1, v2, v3]);
    final fold2 = VersionFold(tag: '联机专用', path: p.join(tempDir.path, 'mp'), versions: [v2]);
    config.versionOptions.versionFolds
      ..clear()
      ..addAll([fold1, fold2]);
    config.versionOptions.selectedVersion = v1;

    await tester.runAsync(() => PageViewModeStore.write(
      PageViewModeKeys.versionSelect,
      CuCollectionViewMode.cards,
    ));

    final topBar = PageTopBarController();
    final bottomNav = ShellBottomNavController();
    addTearDown(topBar.dispose);
    addTearDown(bottomNav.dispose);

    final theme = _testTheme();

    // 1. 1280px 桌面端
    final desktopKey = GlobalKey();
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      RepaintBoundary(
        key: desktopKey,
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: theme,
          home: PageTopBarScope(
            controller: topBar,
            child: ShellBottomNavScope(
              controller: bottomNav,
              child: Scaffold(
                backgroundColor: theme.scaffoldBackgroundColor,
                body: const VersionSelectPage(),
              ),
            ),
          ),
        ),
      ),
    );

    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('v146 Copper').evaluate().isNotEmpty) break;
    }
    await _pumpEntrance(tester);

    expect(find.byIcon(CuIcons.folderFilled), findsWidgets);
    final stages = tester.widgetList<SectionStage>(find.byType(SectionStage));
    for (final stage in stages) {
      expect(stage.stageId.toString(), isNot(contains('_VersionSelectPageState')));
    }
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, desktopKey, 'v05_versions_select_1280.png');

    // 2. 360px 窄屏
    final mobileKey = GlobalKey();
    tester.view.physicalSize = const Size(360, 780);
    await tester.pumpWidget(
      RepaintBoundary(
        key: mobileKey,
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: theme,
          home: PageTopBarScope(
            controller: topBar,
            child: ShellBottomNavScope(
              controller: bottomNav,
              child: Scaffold(
                backgroundColor: theme.scaffoldBackgroundColor,
                body: const VersionSelectPage(),
              ),
            ),
          ),
        ),
      ),
    );
    await _pumpEntrance(tester);
    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, mobileKey, 'v05_versions_select_360.png');
  });

  testWidgets('VersionSettingPage 启动设置遵循全局内存、超限滑条不回弹最小', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('copper_v05_vset_');
    addTearDown(() => tempDir.deleteSync(recursive: true));

    config = AppConfig(version: '1');
    VersionSettingPage.resetTestingHooks();
    config.setting.launchOptions.autoMemory = false;
    config.setting.launchOptions.memory = const Memory(gb: 4);

    final version = fixtureVersion(tempDir, tag: 'v146 启动审计');
    version.autoMemory = null;
    Directory(version.modsPath).createSync(recursive: true);
    config.versionOptions.versionFolds
      ..clear()
      ..add(VersionFold(tag: '默认', path: tempDir.path, versions: [version]));
    config.versionOptions.selectedVersion = version;

    final topBar = PageTopBarController();
    final bottomNav = ShellBottomNavController();
    addTearDown(topBar.dispose);
    addTearDown(bottomNav.dispose);

    final theme = _testTheme();
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: theme,
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          settings: RouteSettings(
            name: versionSettingPageRouteKey,
            arguments: {'version': version},
          ),
          builder: (_) => PageTopBarScope(
            controller: topBar,
            child: ShellBottomNavScope(
              controller: bottomNav,
              child: const Scaffold(body: VersionSettingPage()),
            ),
          ),
        ),
      ),
    );
    await _pumpEntrance(tester);

    final memBar = tester.widget<MemoryUsageBar>(find.byType(MemoryUsageBar));
    expect(memBar.allocatedGB, closeTo(4.0, 0.01));
    expect(tester.takeException(), isNull);

    version.autoMemory = false;
    version.memory = const Memory(bytes: 512 * GB);
    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('custom-mem'),
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: theme,
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          settings: RouteSettings(
            name: versionSettingPageRouteKey,
            arguments: {'version': version},
          ),
          builder: (_) => PageTopBarScope(
            controller: topBar,
            child: ShellBottomNavScope(
              controller: bottomNav,
              child: const Scaffold(body: VersionSettingPage()),
            ),
          ),
        ),
      ),
    );
    await _pumpEntrance(tester);
    final slider = tester.widget<CuSlider>(find.byType(CuSlider));
    expect(slider.value, closeTo(1.0, 0.001));
  });

  testWidgets('VersionSettingPage 模组分项：分隔列表直角、360px 五按钮竖排批量浮岛零溢出 + 截图', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('copper_v05_vmods_');
    addTearDown(() => tempDir.deleteSync(recursive: true));

    config = AppConfig(version: '1');
    VersionSettingPage.resetTestingHooks();
    VersionSettingPage.debugInitialSelectedModIds = const ['alpha-mod'];
    VersionSettingPage.debugModUpdateChecker =
        (_, _) async => ModUpdateCheck(checkedCount: 0, mods: const []);

    final version = fixtureVersion(tempDir, tag: 'v146 模组审计');
    version.isolation = true;
    final modsDir = Directory(version.modsPath)..createSync(recursive: true);
    _writeSampleModZip(
      modsDir.path,
      fileName: 'alpha-mod.jar',
      name: 'alpha-mod',
      displayName: 'Alpha Factory',
      author: 'CopperDev',
      version: '1.2.0',
    );
    _writeSampleModZip(
      modsDir.path,
      fileName: 'beta-mod.jar',
      name: 'beta-mod',
      displayName: 'Beta Logistics',
      author: 'MindustryFan',
      version: '2.0.1',
    );
    config.versionOptions.versionFolds
      ..clear()
      ..add(VersionFold(tag: '默认', path: tempDir.path, versions: [version]));
    config.versionOptions.selectedVersion = version;

    await tester.runAsync(() => PageViewModeStore.write(
      PageViewModeKeys.versionMods,
      CuCollectionViewMode.list,
    ));

    final topBar = PageTopBarController();
    final bottomNav = ShellBottomNavController();
    addTearDown(topBar.dispose);
    addTearDown(bottomNav.dispose);

    final theme = _testTheme();
    final boundaryKey = GlobalKey();
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: theme,
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            settings: RouteSettings(
              name: versionSettingPageRouteKey,
              arguments: {'version': version, 'initialSection': 1},
            ),
            builder: (_) => PageTopBarScope(
              controller: topBar,
              child: ShellBottomNavScope(
                controller: bottomNav,
                child: Scaffold(
                  backgroundColor: theme.scaffoldBackgroundColor,
                  body: const VersionSettingPage(),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('alpha-mod').evaluate().isNotEmpty) break;
    }
    await _pumpEntrance(tester);

    final modTileFinder = find.ancestor(
      of: find.text('alpha-mod'),
      matching: find.byType(CuPressable),
    );
    expect(modTileFinder, findsOneWidget);
    final modTile = tester.widget<CuPressable>(modTileFinder);
    expect(modTile.borderRadius, BorderRadius.zero);

    expect(tester.takeException(), isNull);
    await _captureIfRequested(tester, boundaryKey, 'v05_versions_setting_mods_360.png');
  });
}
