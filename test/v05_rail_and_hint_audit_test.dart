import 'dart:io';
import 'dart:ui' as ui;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/tile/navigation_tile.dart';
import 'package:copper_launcher/ui/pages/versions/setting/version_setting_page.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/shell/navigation_rail.dart' as cu_rail;
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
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

List<cu_rail.RailSection> _sectionsFor(AppLocalizations l10n) => [
      cu_rail.RailSection(
        label: l10n.navSectionOverview,
        items: [
          cu_rail.RailItem(
            label: l10n.navHome,
            icon: CuIcons.home,
            selectedIcon: CuIcons.homeFilled,
            route: '/',
          ),
          cu_rail.RailItem(
            label: l10n.navOnline,
            icon: CuIcons.globe,
            selectedIcon: CuIcons.globeFilled,
            route: '/online',
          ),
        ],
      ),
      cu_rail.RailSection(
        label: l10n.navSectionDiscover,
        items: [
          cu_rail.RailItem(
            label: l10n.navMindustry,
            icon: CuIcons.deployedCode,
            selectedIcon: CuIcons.deployedCodeFilled,
            route: '/mindustry_download',
          ),
          cu_rail.RailItem(
            label: l10n.navResources,
            icon: CuIcons.flame,
            selectedIcon: CuIcons.flameFilled,
            route: '/community_resources',
          ),
        ],
      ),
    ];

List<cu_rail.RailItem> _bottomItemsFor(AppLocalizations l10n) => [
      cu_rail.RailItem(
        label: l10n.navSettings,
        icon: CuIcons.settings,
        selectedIcon: CuIcons.settingsFilled,
        route: '/setting',
      ),
    ];

void main() {
  setUpAll(() async {
    await _loadCjkFontIfNeeded();
  });

  testWidgets(
    'NavigationRail collapsed keeps short Chinese labels and preserves constant item Y positions in both zh & en',
    (tester) async {
      config = AppConfig(version: '1');
      tester.view.physicalSize = const Size(640, 440);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Future<List<double>> measureTileYs({
        required Locale locale,
        required bool collapsed,
      }) async {
        config.setting.personalizationOptions.navigationCollapse = collapsed;
        final navKey = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: _testTheme(),
            home: Builder(
              builder: (context) {
                final l10n = AppLocalizations.of(context);
                return Scaffold(
                  body: Row(
                    children: [
                      cu_rail.NavigationRail(
                        navigatorKey: navKey,
                        currentRoute: '/',
                        currentRootRoute: '/',
                        onNavigate: (_) {},
                        sections: _sectionsFor(l10n),
                        itemsAtBottom: _bottomItemsFor(l10n),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 350));
        final tiles = find.byType(NavigationTile);
        expect(tiles, findsNWidgets(5));
        return [
          for (var i = 0; i < 5; i++) tester.getTopLeft(tiles.at(i)).dy,
        ];
      }

      // 1. Chinese: expanded vs collapsed
      final zhExpandedYs = await measureTileYs(
        locale: const Locale('zh'),
        collapsed: false,
      );
      final zhCollapsedYs = await measureTileYs(
        locale: const Locale('zh'),
        collapsed: true,
      );
      // Short Chinese section labels remain visible (no divider fallback)
      expect(find.text('概览'), findsOneWidget);
      expect(find.text('发现'), findsOneWidget);
      expect(find.byKey(const ValueKey('rail-section-divider')), findsNothing);
      // Overall vertical layout height is invariant when collapsing
      expect(zhCollapsedYs, equals(zhExpandedYs));

      // 2. English: expanded vs collapsed
      final enExpandedYs = await measureTileYs(
        locale: const Locale('en'),
        collapsed: false,
      );
      final enCollapsedYs = await measureTileYs(
        locale: const Locale('en'),
        collapsed: true,
      );
      // Long English section labels fall back to dividers in collapsed mode
      expect(
        find.byKey(const ValueKey('rail-section-divider')),
        findsNWidgets(2),
      );
      // Overall vertical layout height is STILL invariant when collapsing
      expect(enCollapsedYs, equals(enExpandedYs));

      // 3. Render visual comparison sheet (ZH expanded | ZH collapsed | EN expanded | EN collapsed)
      if ((Platform.environment['RENDER_SHOTS_DIR'] ?? '').isNotEmpty) {
        final boundaryKey = GlobalKey();
        Widget buildPanel({
          required Locale locale,
          required bool collapsed,
          required String caption,
        }) {
          final navKey = GlobalKey<NavigatorState>();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  caption,
                  style: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ),
              Expanded(
                child: Builder(
                  builder: (parentCtx) => Localizations.override(
                    context: parentCtx,
                    locale: locale,
                    child: Builder(
                      builder: (ctx) {
                        final l10n = AppLocalizations.of(ctx);
                        config.setting.personalizationOptions.navigationCollapse =
                            collapsed;
                        return DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.white24),
                          ),
                          child: cu_rail.NavigationRail(
                            navigatorKey: navKey,
                            currentRoute: '/',
                            currentRootRoute: '/',
                            onNavigate: (_) {},
                            sections: _sectionsFor(l10n),
                            itemsAtBottom: _bottomItemsFor(l10n),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: _testTheme(),
            home: Scaffold(
              body: RepaintBoundary(
                key: boundaryKey,
                child: Container(
                  color: const Color(0xFF141210),
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    spacing: 20,
                    children: [
                      buildPanel(
                        locale: const Locale('zh'),
                        collapsed: false,
                        caption: 'ZH 展开',
                      ),
                      buildPanel(
                        locale: const Locale('zh'),
                        collapsed: true,
                        caption: 'ZH 折叠',
                      ),
                      buildPanel(
                        locale: const Locale('en'),
                        collapsed: false,
                        caption: 'EN Expanded',
                      ),
                      buildPanel(
                        locale: const Locale('en'),
                        collapsed: true,
                        caption: 'EN Collapsed',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 350));
        await _captureIfRequested(
          tester,
          boundaryKey,
          'v05_rail_collapse_compare.png',
        );
      }
    },
  );

  testWidgets(
    'VersionSettingPage JVM args hint reads 留空则使用全局参数 (zh) and Leave empty to use global parameters (en)',
    (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('copper_v05_hint_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      config = AppConfig(version: '1');
      VersionSettingPage.resetTestingHooks();
      final version = fixtureVersion(tempDir, tag: 'v146 参数提示测试');
      Directory(version.modsPath).createSync(recursive: true);
      config.versionOptions.versionFolds
        ..clear()
        ..add(VersionFold(tag: '默认', path: tempDir.path, versions: [version]));
      config.versionOptions.selectedVersion = version;

      final topBar = PageTopBarController();
      final bottomNav = ShellBottomNavController();
      addTearDown(topBar.dispose);
      addTearDown(bottomNav.dispose);

      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final boundaryKey = GlobalKey();
      Future<void> pumpForLocale(Locale locale) async {
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: _testTheme(),
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              settings: RouteSettings(
                name: versionSettingPageRouteKey,
                arguments: {'version': version},
              ),
              builder: (_) => PageTopBarScope(
                controller: topBar,
                child: ShellBottomNavScope(
                  controller: bottomNav,
                  child: Scaffold(
                    body: RepaintBoundary(
                      key: boundaryKey,
                      child: const VersionSettingPage(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 60));
        }
      }

      // Chinese
      await pumpForLocale(const Locale('zh'));
      final zhFieldFinder = find.byType(CuTextField).first;
      await tester.ensureVisible(zhFieldFinder);
      await tester.pump(const Duration(milliseconds: 100));
      final zhField = tester.widget<CuTextField>(zhFieldFinder);
      expect(zhField.hint, '留空则使用全局参数');
      expect(find.text('留空则使用全局参数'), findsOneWidget);
      await _captureIfRequested(
        tester,
        boundaryKey,
        'v05_startup_jvm_hint_zh.png',
      );

      // English
      await pumpForLocale(const Locale('en'));
      final enFieldFinder = find.byType(CuTextField).first;
      await tester.ensureVisible(enFieldFinder);
      await tester.pump(const Duration(milliseconds: 100));
      final enField = tester.widget<CuTextField>(enFieldFinder);
      expect(enField.hint, 'Leave empty to use global parameters');
      expect(find.text('Leave empty to use global parameters'), findsOneWidget);
    },
  );
}
