import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/collection/cu_collection_view.dart';
import 'package:copper_launcher/ui/pages/versions/select/version_select_page.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/util/page_view_mode.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PageViewModeStore', () {
    setUp(() {
      config = AppConfig(version: '1');
    });

    test('无记录时回退默认模式，且不把默认值写回 customSetting', () {
      expect(
        PageViewModeStore.read(PageViewModeKeys.versionMods),
        CuCollectionViewMode.list,
      );
      expect(
        PageViewModeStore.read(
          PageViewModeKeys.versionSelect,
          defaultMode: CuCollectionViewMode.cards,
        ),
        CuCollectionViewMode.cards,
      );
      expect(
        config.setting.customSetting.containsKey(
          PageViewModeStore.storageKey(PageViewModeKeys.versionMods),
        ),
        isFalse,
      );
      expect(
        config.setting.customSetting.containsKey(
          PageViewModeStore.storageKey(PageViewModeKeys.versionSelect),
        ),
        isFalse,
      );
    });

    test('存有非法值时回退默认模式，且不覆盖原值', () {
      final key = PageViewModeStore.storageKey(PageViewModeKeys.resourceMods);
      for (final invalid in <Object?>['grid', '', 42, true]) {
        config.setting.customSetting[key] = invalid;
        expect(
          PageViewModeStore.read(
            PageViewModeKeys.resourceMods,
            defaultMode: CuCollectionViewMode.cards,
          ),
          CuCollectionViewMode.cards,
        );
        expect(config.setting.customSetting[key], invalid);
      }
    });

    test('写入后重读还原对应视图模式', () async {
      await PageViewModeStore.write(
        PageViewModeKeys.versionMods,
        CuCollectionViewMode.cards,
        persist: false,
      );
      expect(
        PageViewModeStore.read(PageViewModeKeys.versionMods),
        CuCollectionViewMode.cards,
      );

      await PageViewModeStore.write(
        PageViewModeKeys.versionMods,
        CuCollectionViewMode.list,
        persist: false,
      );
      expect(
        PageViewModeStore.read(
          PageViewModeKeys.versionMods,
          defaultMode: CuCollectionViewMode.cards,
        ),
        CuCollectionViewMode.list,
      );
    });

    test('多页面键互不干扰', () async {
      await PageViewModeStore.write(
        PageViewModeKeys.versionSelect,
        CuCollectionViewMode.list,
        persist: false,
      );
      await PageViewModeStore.write(
        PageViewModeKeys.versionMods,
        CuCollectionViewMode.cards,
        persist: false,
      );

      expect(
        PageViewModeStore.read(
          PageViewModeKeys.versionSelect,
          defaultMode: CuCollectionViewMode.cards,
        ),
        CuCollectionViewMode.list,
      );
      expect(
        PageViewModeStore.read(PageViewModeKeys.versionMods),
        CuCollectionViewMode.cards,
      );
      expect(
        PageViewModeStore.read(PageViewModeKeys.resourceMods),
        CuCollectionViewMode.list,
      );
    });
  });

  group('VersionSelectPage 视图模式持久化', () {
    late Directory tempRoot;

    setUp(() {
      tempRoot = Directory.systemTemp.createTempSync('page_view_mode_vs');
      config = AppConfig(version: '1');
      VersionSelectPage.resetCacheForTesting();
      final version = Mindustry(
        id: 'vs-1',
        tag: 'v8 Copper',
        release: 'v160.7',
        path: tempRoot.path,
        jarPath: '${tempRoot.path}/a.jar',
        launcher: LauncherType.copper,
        isBe: false,
        isolation: true,
        addTime: DateTime(2026, 5, 1),
      );
      config.versionOptions.versionFolds
        ..clear()
        ..add(
          VersionFold(
            tag: '默认目录',
            path: tempRoot.path,
            versions: [version],
          ),
        );
      config.versionOptions.selectedVersion = version;
    });

    tearDown(() {
      VersionSelectPage.resetCacheForTesting();
      if (tempRoot.existsSync()) tempRoot.deleteSync(recursive: true);
    });

    testWidgets('切换视图模式后重建页面自动恢复上次视图', (tester) async {
      tester.view.physicalSize = const Size(1060, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final routeEnter = AnimationController(
        vsync: tester,
        duration: const Duration(milliseconds: 240),
        value: 1.0,
      );
      final routeOverlay = AnimationController(
        vsync: tester,
        duration: const Duration(milliseconds: 240),
        value: 0.0,
      );
      final topBar = PageTopBarController();
      final bottomNav = ShellBottomNavController();
      addTearDown(routeEnter.dispose);
      addTearDown(routeOverlay.dispose);
      addTearDown(topBar.dispose);
      addTearDown(bottomNav.dispose);

      Widget buildPage(Key pageKey) => MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        home: StageScope.route(
          animation: routeEnter,
          secondaryAnimation: routeOverlay,
          transitionKind: CuTransitionKind.pushDrill,
          child: PageTopBarScope(
            controller: topBar,
            child: ShellBottomNavScope(
              controller: bottomNav,
              child: Scaffold(body: VersionSelectPage(key: pageKey)),
            ),
          ),
        ),
      );

      await tester.pumpWidget(buildPage(const ValueKey('mount-1')));
      for (var attempt = 0; attempt < 10; attempt++) {
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pump(const Duration(milliseconds: 50));
        if (find.text('v8 Copper').evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();

      expect(
        tester.widget<CuViewModeSwitch>(find.byType(CuViewModeSwitch)).mode,
        CuCollectionViewMode.cards,
      );

      await tester.tap(find.text('列表').last);
      await tester.pump();
      await tester.pumpAndSettle();

      expect(
        PageViewModeStore.read(
          PageViewModeKeys.versionSelect,
          defaultMode: CuCollectionViewMode.cards,
        ),
        CuCollectionViewMode.list,
      );

      // 卸载并用新 key 重建，验证恢复为 list 视图
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(buildPage(const ValueKey('mount-2')));
      for (var attempt = 0; attempt < 10; attempt++) {
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pump(const Duration(milliseconds: 50));
        if (find.text('v8 Copper').evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();

      expect(
        tester.widget<CuViewModeSwitch>(find.byType(CuViewModeSwitch)).mode,
        CuCollectionViewMode.list,
      );
    });
  });
}
