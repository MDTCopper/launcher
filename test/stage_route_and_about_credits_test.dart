import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/launcher_update.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/pages/resource/mod_download_page.dart';
import 'package:copper_launcher/ui/pages/setting/about_page.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('路由覆盖方向与段内错峰回归', () {
    testWidgets('rootSwitch 页面被 pushDrill 压入时横向左退，pushDrill 被 rootSwitch 压入时纵向上退', (
      tester,
    ) async {
      final rootToDrillKey = GlobalKey();
      final drillToRootKey = GlobalKey();

      Widget buildCoverProbe({
        required Key itemKey,
        required CuTransitionKind ownKind,
        required CuTransitionKind coverKind,
      }) {
        return Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(1280, 800)),
            child: StageScope.route(
              animation: const AlwaysStoppedAnimation<double>(1.0),
              secondaryAnimation: const AlwaysStoppedAnimation<double>(0.5),
              transitionKind: ownKind,
              coverTransitionKind: coverKind,
              child: StageItem(
                key: itemKey,
                slot: 0,
                transitionBuilder: StageTransitions.fadeSlide(),
                child: const SizedBox(width: 40, height: 40),
              ),
            ),
          ),
        );
      }

      // rootSwitch（如设置页 / 资源页）被 pushDrill（如模组版本页 / 版本设置页）压入：应向左退让
      await tester.pumpWidget(
        buildCoverProbe(
          itemKey: rootToDrillKey,
          ownKind: CuTransitionKind.rootSwitch,
          coverKind: CuTransitionKind.pushDrill,
        ),
      );
      final rootCoveredOffset = tester
          .widget<StageTranslateTransition>(
            find.descendant(
              of: find.byKey(rootToDrillKey),
              matching: find.byType(StageTranslateTransition),
            ),
          )
          .offset
          .value;
      expect(rootCoveredOffset.dx, lessThan(0.0));
      expect(rootCoveredOffset.dy, closeTo(0.0, 1e-6));

      // pushDrill 被 rootSwitch 压入：应向上退让
      await tester.pumpWidget(
        buildCoverProbe(
          itemKey: drillToRootKey,
          ownKind: CuTransitionKind.pushDrill,
          coverKind: CuTransitionKind.rootSwitch,
        ),
      );
      final drillCoveredOffset = tester
          .widget<StageTranslateTransition>(
            find.descendant(
              of: find.byKey(drillToRootKey),
              matching: find.byType(StageTranslateTransition),
            ),
          )
          .offset
          .value;
      expect(drillCoveredOffset.dy, lessThan(0.0));
      expect(drillCoveredOffset.dx, closeTo(0.0, 1e-6));
    });

    testWidgets('CuPageRoute.didChangeNext 同步新压入路由的 transitionKind 且返回时保持对称方向', (
      tester,
    ) async {
      final rootTrail = PageTopBarController();
      final drillTrail = PageTopBarController();
      final switchTrail = PageTopBarController();
      addTearDown(rootTrail.dispose);
      addTearDown(drillTrail.dispose);
      addTearDown(switchTrail.dispose);

      late CuPageRoute rootRoute;
      final navKey = GlobalKey<NavigatorState>();

      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navKey,
          onGenerateRoute: (settings) {
            rootRoute = CuPageRoute(
              settings: settings,
              trailController: rootTrail,
              transitionKind: CuTransitionKind.rootSwitch,
              pageBuilder: (_, _, _) => const SizedBox.shrink(),
              transitionsBuilder: (_, _, _, child) => child,
            );
            return rootRoute;
          },
        ),
      );

      expect(rootRoute.coverTransitionKind.value, CuTransitionKind.rootSwitch);

      // 压入 pushDrill 子页：底页 coverTransitionKind 变为 pushDrill
      navKey.currentState!.push(
        CuPageRoute(
          settings: const RouteSettings(name: '/mod_view/download'),
          trailController: drillTrail,
          transitionKind: CuTransitionKind.pushDrill,
          pageBuilder: (_, _, _) => const SizedBox.shrink(),
          transitionsBuilder: (_, _, _, child) => child,
        ),
      );
      await tester.pump();
      expect(rootRoute.coverTransitionKind.value, CuTransitionKind.pushDrill);

      // 弹出子页期间保持 pushDrill（确保返回回露与压入退让方向对称）
      navKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(rootRoute.coverTransitionKind.value, CuTransitionKind.pushDrill);

      // 再次压入 rootSwitch 路由：底页 coverTransitionKind 切回 rootSwitch
      navKey.currentState!.push(
        CuPageRoute(
          settings: const RouteSettings(name: '/setting'),
          trailController: switchTrail,
          transitionKind: CuTransitionKind.rootSwitch,
          pageBuilder: (_, _, _) => const SizedBox.shrink(),
          transitionsBuilder: (_, _, _, child) => child,
        ),
      );
      await tester.pump();
      expect(rootRoute.coverTransitionKind.value, CuTransitionKind.rootSwitch);
    });

    testWidgets('SectionStage 纵向切换时多槽位具备清晰错峰分离', (tester) async {
      final verticalTimeline = StageTimeline.section.scaledStagger(0.80);
      final b0 = verticalTimeline.enter(0).begin;
      final b1 = verticalTimeline.enter(1).begin;
      final b2 = verticalTimeline.enter(2).begin;
      final b3 = verticalTimeline.enter(3).begin;
      expect(b1, greaterThan(b0));
      expect(b2, greaterThan(b1));
      expect(b3, greaterThan(b2));
      expect(b3 - b0, greaterThan(0.14));

      var section = 'a';
      late StateSetter outerSetState;
      final k0 = GlobalKey();
      final k1 = GlobalKey();
      final k2 = GlobalKey();

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(1280, 800)),
            child: StatefulBuilder(
              builder: (context, setState) {
                outerSetState = setState;
                return SectionStage.section(
                  stageId: section,
                  direction: StageDirection.vertical,
                  child: Column(
                    key: ValueKey('col-$section'),
                    children: [
                      StageItem(
                        key: section == 'b' ? k0 : null,
                        slot: 0,
                        transitionBuilder: StageTransitions.fadeSlide(),
                        child: const SizedBox(width: 40, height: 20),
                      ),
                      StageItem(
                        key: section == 'b' ? k1 : null,
                        slot: 1,
                        transitionBuilder: StageTransitions.fadeSlide(),
                        child: const SizedBox(width: 40, height: 20),
                      ),
                      StageItem(
                        key: section == 'b' ? k2 : null,
                        slot: 2,
                        transitionBuilder: StageTransitions.fadeSlide(),
                        child: const SizedBox(width: 40, height: 20),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );

      outerSetState(() => section = 'b');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));

      double opacityOf(GlobalKey key) => tester
          .widget<FadeTransition>(
            find.descendant(
              of: find.byKey(key),
              matching: find.byType(FadeTransition),
            ),
          )
          .opacity
          .value;

      final o0 = opacityOf(k0);
      final o1 = opacityOf(k1);
      final o2 = opacityOf(k2);
      expect(o0, greaterThan(o1));
      expect(o1, greaterThan(o2));
      await tester.pumpAndSettle();
    });
  });

  group('模组版本页横幅舞台托管与关于页鸣谢回归', () {
    late Directory tempDir;

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      tempDir = Directory.systemTemp.createTempSync('copper_stage_about_');
      AppPaths.overrideForTesting(tempDir.path);
      await initAppConfig();
    });

    tearDownAll(() {
      ModDownloadPage.debugSelectedVersionOverride = null;
      if (tempDir.existsSync()) {
        try {
          tempDir.deleteSync(recursive: true);
        } catch (_) {}
      }
    });

    testWidgets('ModDownloadPage 提示横幅受 StageItem 托管', (tester) async {
      final mod = ModOfficialListEntry(
        repo: 'rainfallllll/obelisk',
        name: 'Obelisk',
        author: 'rainfallllll',
        description: 'Test mod',
        stars: 10,
        lastUpdated: DateTime.now(),
        hasJava: true,
        hasScripts: false,
        hasIcon: false,
        totalDownloads: 100,
        minGameVersion: '146',
        releasesPath: 'mods/test.json',
        gameVersionRanges: const [GameVersionRange(from: '146', to: '154')],
      );
      ModDownloadPage.debugSelectedVersionOverride = null;
      ModDownloadPage.debugSeedForTesting(mod: mod, releases: const []);

      final colors = AppColors.dark;
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: ThemeData.dark().copyWith(extensions: [colors]),
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            settings: RouteSettings(
              name: '/mod_view/download',
              arguments: {'mod': mod},
            ),
            builder: (_) => const Scaffold(body: ModDownloadPage()),
          ),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 500));

      final noticeFinder = find.byType(CuNotice);
      expect(noticeFinder, findsOneWidget);
      final stageAncestor = find.ancestor(
        of: noticeFinder,
        matching: find.byType(StageItem),
      );
      expect(stageAncestor, findsWidgets);
    });

    testWidgets('AboutPage 鸣谢展示扩展后的 MDTBBS 介绍与 mindustry-oxygen-core 条目', (
      tester,
    ) async {
      LauncherUpdate.debugSelectedChannelOverride =
          LauncherUpdate.currentBuildChannel;
      addTearDown(() => LauncherUpdate.debugSelectedChannelOverride = null);

      final theme = buildTheme(Brightness.dark, ThemeColor.copper);
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: theme,
          home: const Scaffold(body: AboutPage()),
        ),
      );
      await tester.pumpAndSettle();

      // 滚动至鸣谢区域
      await tester.scrollUntilVisible(
        find.text('mindustry-oxygen-core'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Mindustry 中文社区，提供国内下载节点与联机支持'), findsOneWidget);
      expect(find.text('mindustry-oxygen-core'), findsOneWidget);
      expect(find.textContaining('EmmmM9O/mindustry-oxygen-core'), findsOneWidget);
    });
  });
}
