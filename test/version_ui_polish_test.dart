import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/button/icon_text_button.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/collection/cu_collection_view.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_menu.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_bottom_sheet_menu.dart';
import 'package:copper_launcher/ui/components/version/version_row.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/pages/versions/select/version_select_page.dart';
import 'package:copper_launcher/ui/pages/versions/setting/version_setting_page.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/util/page_view_mode.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

Mindustry _setupTestVersion(Directory tempDir, {required String tag}) {
  config = AppConfig(version: '1');
  VersionSettingPage.resetTestingHooks();
  final version = fixtureVersion(tempDir, tag: tag);
  Directory(version.modsPath).createSync(recursive: true);
  config.versionOptions.versionFolds
    ..clear()
    ..add(VersionFold(tag: '默认', path: tempDir.path, versions: [version]));
  config.versionOptions.selectedVersion = version;
  return version;
}

Future<void> _pumpVersionSettingPage(
  WidgetTester tester, {
  required Mindustry version,
  Size surfaceSize = const Size(1280, 800),
}) async {
  tester.view.physicalSize = surfaceSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final topBar = PageTopBarController();
  final bottomNav = ShellBottomNavController();
  addTearDown(topBar.dispose);
  addTearDown(bottomNav.dispose);

  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildTheme(Brightness.dark, ThemeColor.copper),
      onGenerateRoute: (settings) {
        return MaterialPageRoute<void>(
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
        );
      },
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpVersionSelectPage(
  WidgetTester tester, {
  required Size surfaceSize,
  required String waitForTag,
}) async {
  tester.view.physicalSize = surfaceSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final topBar = PageTopBarController();
  final bottomNav = ShellBottomNavController();
  addTearDown(topBar.dispose);
  addTearDown(bottomNav.dispose);

  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildTheme(Brightness.dark, ThemeColor.copper),
      home: PageTopBarScope(
        controller: topBar,
        child: ShellBottomNavScope(
          controller: bottomNav,
          child: const Scaffold(body: VersionSelectPage()),
        ),
      ),
    ),
  );

  for (var attempt = 0; attempt < 20; attempt++) {
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump(const Duration(milliseconds: 50));
    if (find.text(waitForTag).evaluate().isNotEmpty) break;
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('VersionRow 在 360px 窄屏与 1280px 宽屏正确展示云存档标签且零溢出', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('copper_vrow_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });
    final version = _setupTestVersion(tempDir, tag: 'v146-cloud-row');
    final beNoIsoVersion = Mindustry(
      id: 'be-1',
      tag: 'BE 24501',
      release: '24501',
      path: tempDir.path,
      jarPath: '${tempDir.path}/be.jar',
      launcher: LauncherType.mindustry,
      isBe: true,
      isolation: false,
      addTime: DateTime(2026, 10, 1),
    );

    for (final width in [360.0, 1280.0]) {
      tester.view.physicalSize = Size(width, 400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: buildTheme(Brightness.dark, ThemeColor.copper),
          home: Scaffold(
            body: Column(
              children: [
                VersionRow(
                  version: version,
                  current: true,
                  selected: true,
                  showPath: width >= 800,
                  cloudSave: true,
                  onTap: () {},
                  onToggleLike: () {},
                ),
                VersionRow(
                  version: beNoIsoVersion,
                  current: false,
                  selected: false,
                  showPath: width >= 800,
                  cloudSave: false,
                  onTap: () {},
                  onToggleLike: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.widgetWithText(CuBadge, '云存档'), findsOneWidget);
      // BE 版本强制隔离，两个版本行都应展示「隔离」徽标
      expect(find.widgetWithText(CuBadge, '隔离'), findsNWidgets(2));
      final beBadge = tester.widget<CuBadge>(
        find.widgetWithText(CuBadge, '测试'),
      );
      expect(beBadge.tone, CuBadgeTone.danger);

      // 列表行收藏按钮与菜单按钮尺寸一致为 28×28
      final favBtn = tester.getSize(
        find.byType(CuIconButton).first,
      );
      expect(favBtn, const Size(28, 28));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('VersionSelectPage 载入态使用 DotMatrixLoading、960px 标准布局 2 列、工具栏高 40 且收藏按钮 28×28', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('copper_vsel_polish_');
    addTearDown(() {
      VersionSelectPage.resetCacheForTesting();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    config = AppConfig(version: '1');
    VersionSettingPage.resetTestingHooks();
    VersionSelectPage.resetCacheForTesting();
    final v1 = fixtureVersion(tempDir, tag: 'v-one');
    final v2 = fixtureVersion(tempDir, tag: 'v-two');
    final v3 = fixtureVersion(tempDir, tag: 'v-three');
    config.versionOptions.versionFolds
      ..clear()
      ..add(VersionFold(tag: '默认', path: tempDir.path, versions: [v1, v2, v3]));
    config.versionOptions.selectedVersion = v1;

    await tester.runAsync(() async {
      await PageViewModeStore.write(
        PageViewModeKeys.versionSelect,
        CuCollectionViewMode.cards,
      );
    });

    tester.view.physicalSize = const Size(960, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final topBar = PageTopBarController();
    final bottomNav = ShellBottomNavController();
    addTearDown(topBar.dispose);
    addTearDown(bottomNav.dispose);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        home: PageTopBarScope(
          controller: topBar,
          child: ShellBottomNavScope(
            controller: bottomNav,
            child: const Scaffold(body: VersionSelectPage()),
          ),
        ),
      ),
    );
    await tester.pump();

    // 1. 载入态渲染 DotMatrixLoading 且无骨架屏
    expect(find.byType(DotMatrixLoading), findsOneWidget);
    expect(find.byType(VersionSkeletonList), findsNothing);
    expect(find.byType(VersionRowSkeleton), findsNothing);

    // 等离线读取完成
    for (var attempt = 0; attempt < 20; attempt++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('v-one').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();

    // 2. 工具栏三控件高度统一为 40.0
    expect(tester.getSize(find.byType(CuSearchField)).height, 40.0);
    expect(
      tester.getSize(find.byType(CuSelect<VersionSortMode>)).height,
      40.0,
    );
    expect(tester.getSize(find.byType(CuViewModeSwitch)).height, 40.0);

    // 3. 标准布局 960px 卡片网格最多 2 列（v1 与 v2 同行，v3 在第二行）
    final y1 = tester.getTopLeft(find.text('v-one')).dy;
    final y2 = tester.getTopLeft(find.text('v-two')).dy;
    final y3 = tester.getTopLeft(find.text('v-three')).dy;
    expect(y1, y2);
    expect(y3, greaterThan(y1));

    // 4. 卡片收藏按钮与菜单按钮尺寸一致为 28×28
    expect(tester.getSize(find.byType(CuIconButton).first), const Size(28, 28));
    expect(tester.getSize(find.byType(CuMenuButton).first), const Size(28, 28));
    expect(tester.takeException(), isNull);
  });

  testWidgets('VersionSelectPage 为开启云存档的版本展示云存档标签且 360–1280px 零溢出', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('copper_vsel_cloud_');
    addTearDown(() {
      CloudSaveService.directoryOverride = null;
      CloudSaveService.accountOverride = null;
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    final vEnabled = _setupTestVersion(tempDir, tag: 'v146-cloud-on');
    CloudSaveService.directoryOverride = tempDir.path;
    CloudSaveService.accountOverride = 'user-1';
    await tester.runAsync(() async {
      await CloudSaveService.setGlobalEnabled(true);
      await CloudSaveService.setEnabled(vEnabled, true);
      await PageViewModeStore.write(
        PageViewModeKeys.versionSelect,
        CuCollectionViewMode.cards,
      );
    });

    VersionSelectPage.resetCacheForTesting();
    addTearDown(VersionSelectPage.resetCacheForTesting);

    for (final size in [const Size(360, 760), const Size(1280, 800)]) {
      await _pumpVersionSelectPage(
        tester,
        surfaceSize: size,
        waitForTag: 'v146-cloud-on',
      );
      expect(find.widgetWithText(CuBadge, '云存档'), findsOneWidget);
      expect(
        find.text('1 个版本'),
        size.width < 600 ? findsOneWidget : findsAtLeastNWidgets(1),
      );
      expect(find.text('0 个收藏'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    // 360px 窄屏点击文件夹选择瓦片弹出 CuBottomSheetMenu
    await _pumpVersionSelectPage(
      tester,
      surfaceSize: const Size(360, 760),
      waitForTag: 'v146-cloud-on',
    );
    await tester.tap(
      find.descendant(
        of: find.ancestor(
          of: find.text('1 个版本'),
          matching: find.byType(CuFrostedPanel),
        ),
        matching: find.byIcon(CuIcons.chevronDown),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(CuBottomSheetMenu.sheetKey), findsOneWidget);
    expect(find.text('默认 · 1 个版本'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('启动设置：分割线规则与高级选项安全科普说明完整展示且零溢出', (tester) async {
    final tempDir = Directory.systemTemp.createTempSync('copper_startup_ui_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });
    final version = _setupTestVersion(tempDir, tag: 'v146-startup');

    for (final size in [const Size(360, 800), const Size(1280, 800)]) {
      await _pumpVersionSettingPage(
        tester,
        version: version,
        surfaceSize: size,
      );

      // 高级选项安全说明 CuNotice(tone: CuNoticeTone.note) 与当前文案匹配
      final noticeFinder = find.byWidgetPredicate(
        (w) => w is CuNotice && w.tone == CuNoticeTone.note,
      );
      expect(noticeFinder, findsOneWidget);
      final notice = tester.widget<CuNotice>(noticeFinder);
      expect(notice.tone, CuNoticeTone.note);
      expect(notice.title, '安全提示');
      expect(
        notice.text,
        '若不确定这是什么，说明您并不需要使用该功能，忽略并保持该项为空即可。',
      );
      expect(notice.onClose, isNotNull);

      // 窄屏下版本身份卡操作按钮可见且在视口内
      if (size.width < 600) {
        for (final icon in [
          CuIcons.folder,
          CuIcons.share,
          CuIcons.star,
        ]) {
          final btnFinder = find.byIcon(icon).first;
          expect(btnFinder, findsOneWidget);
          final rect = tester.getRect(btnFinder);
          expect(rect.top, greaterThanOrEqualTo(0));
          expect(rect.bottom, lessThan(size.height));
          expect(rect.right, lessThanOrEqualTo(size.width));
        }
      }

      // 「启动选项」卡在存档隔离与游戏 Java 之间补齐分割线
      final startupCard = tester.widget<VersionSettingCard>(
        find.byWidgetPredicate(
          (w) => w is VersionSettingCard && w.enterKey == 'setting-startup',
        ),
      );
      expect(startupCard.dividerAfter, contains(0));

      // 「性能」卡保持仅在内存组与显卡之间有 1 条分割线
      final perfCard = tester.widget<VersionSettingCard>(
        find.byWidgetPredicate(
          (w) => w is VersionSettingCard && w.enterKey == 'setting-performance',
        ),
      );
      expect(perfCard.dividerAfter?.length, 1);

      expect(tester.takeException(), isNull);
    }

    // 验证关闭安全声明并持久化记住关闭状态
    final safetyNoticeFinder = find.byWidgetPredicate(
      (w) => w is CuNotice && w.tone == CuNoticeTone.note,
    );
    final noticeWidget = tester.widget<CuNotice>(safetyNoticeFinder);
    noticeWidget.onClose!();
    await tester.pumpAndSettle();
    expect(safetyNoticeFinder, findsNothing);
    expect(
      config.setting.customSetting['version_setting.advanced_notice_dismissed'],
      isTrue,
    );

    // 验证 Java「跟随全局」与「自动选择 ('auto')」配置不被抹除
    version.java = 'auto';
    await _pumpVersionSettingPage(
      tester,
      version: version,
      surfaceSize: const Size(1280, 800),
    );
    expect(version.java, 'auto');
    expect(find.text('自动选择'), findsAtLeastNWidgets(1));

    // 重新挂载页面后安全声明仍保持隐藏
    expect(safetyNoticeFinder, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('快捷与诊断：统一 Copper 风格、响应式网格、补齐分割线且 360–1280px 零溢出', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('copper_diag_ui_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });
    final version = _setupTestVersion(tempDir, tag: 'v146-diag');
    config.versionOptions.selectedVersion = version;

    for (final size in [
      const Size(360, 800),
      const Size(440, 800),
      const Size(1280, 800),
    ]) {
      await _pumpVersionSettingPage(
        tester,
        version: version,
        surfaceSize: size,
      );

      // 切换到「快捷与诊断」分项（有 CuSegment 时在其后代找，宽屏侧栏直接找「快捷与诊断」）
      final Finder diagTab;
      if (find.byType(CuSegment).evaluate().isNotEmpty) {
        final segmentFinder = find.byType(CuSegment).first;
        diagTab =
            find
                .descendant(
                  of: segmentFinder,
                  matching: find.text('快捷与诊断'),
                )
                .evaluate()
                .isNotEmpty
            ? find
                  .descendant(
                    of: segmentFinder,
                    matching: find.text('快捷与诊断'),
                  )
                  .last
            : find.descendant(of: segmentFinder, matching: find.text('诊断')).last;
      } else {
        diagTab = find.text('快捷与诊断').last;
      }
      await tester.tap(diagTab);
      await tester.pumpAndSettle();

      // 无残留旧 IconTextButton
      expect(find.byType(IconTextButton), findsNothing);

      // 数据文件夹与导出网格项均使用标准 CuButton
      expect(find.widgetWithText(CuButton, '存档'), findsAtLeastNWidgets(2));
      expect(find.widgetWithText(CuButton, '地图'), findsAtLeastNWidgets(2));
      expect(find.widgetWithText(CuButton, '蓝图'), findsAtLeastNWidgets(2));

      // 「版本信息」（含合并后的版本图标行）与「新建变体」补齐分割线，独立「版本图标」卡已移除
      expect(
        find.byWidgetPredicate(
          (w) => w is VersionSettingCard && w.enterKey == 'about-icon',
        ),
        findsNothing,
      );
      expect(find.widgetWithText(CuButton, '更换图标'), findsOneWidget);
      expect(find.widgetWithText(CuButton, '恢复默认'), findsOneWidget);
      expect(find.widgetWithText(CuButton, '查看'), findsOneWidget);
      expect(find.widgetWithText(CuButton, '定位'), findsOneWidget);
      expect(find.widgetWithText(CuButton, '导出'), findsOneWidget);

      final infoCard = tester.widget<VersionSettingCard>(
        find.byWidgetPredicate(
          (w) => w is VersionSettingCard && w.enterKey == 'about-info',
        ),
      );
      expect(infoCard.dividerAfter, {0, 1, 2, 3, 4});

      final variantCard = tester.widget<VersionSettingCard>(
        find.byWidgetPredicate(
          (w) => w is VersionSettingCard && w.enterKey == 'about-variant',
        ),
      );
      expect(variantCard.dividerAfter, {0});

      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('快捷与诊断：崩溃日志查看弹窗、加载器图标与全宽描述、320–1280px 资源导入与缺失态零溢出', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('copper_diag_ext_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    config = AppConfig(version: '1');
    VersionSettingPage.resetTestingHooks();
    final version = Mindustry(
      id: 'v146-copper-missing',
      tag: 'v146 Copper',
      release: 'v146',
      path: tempDir.path,
      jarPath: p.join(tempDir.path, 'mindustry-v146.jar'),
      launcher: LauncherType.copper,
      launcherPath: null,
      isBe: false,
      isolation: true,
      addTime: DateTime(2026, 10, 1),
      versionNumber: 8,
    );
    Directory(version.modsPath).createSync(recursive: true);
    config.versionOptions.versionFolds
      ..clear()
      ..add(VersionFold(tag: '默认', path: tempDir.path, versions: [version]));
    config.versionOptions.selectedVersion = version;

    // 1. 全宽度档位（含资源导入 + 加载器缺失态）零溢出验证
    for (final size in [
      const Size(320, 800),
      const Size(360, 800),
      const Size(440, 800),
      const Size(480, 800),
      const Size(1280, 800),
    ]) {
      await _pumpVersionSettingPage(
        tester,
        version: version,
        surfaceSize: size,
      );

      final hasSegment = find.byType(CuSegment).evaluate().isNotEmpty;
      final Finder diagTab;
      if (hasSegment) {
        final segmentFinder = find.byType(CuSegment).first;
        diagTab =
            find
                .descendant(
                  of: segmentFinder,
                  matching: find.text('快捷与诊断'),
                )
                .evaluate()
                .isNotEmpty
            ? find
                  .descendant(
                    of: segmentFinder,
                    matching: find.text('快捷与诊断'),
                  )
                  .last
            : find.descendant(of: segmentFinder, matching: find.text('诊断')).last;
      } else {
        diagTab = find.text('快捷与诊断').last;
      }
      await tester.tap(diagTab);
      await tester.pumpAndSettle();

      expect(find.widgetWithText(CuButton, '选择文件'), findsOneWidget);
      expect(find.widgetWithText(CuButton, '批量导入'), findsOneWidget);
      expect(find.widgetWithText(CuButton, '补齐加载器'), findsOneWidget);

      // 宽屏下模组加载器描述占满整行宽度（不受右侧控件挤压）
      if (size.width >= 1200) {
        final descFinder = find.textContaining('加载器文件缺失');
        expect(descFinder, findsOneWidget);
        final cardWidth = tester
            .getSize(
              find.byWidgetPredicate(
                (w) => w is VersionSettingCard && w.enterKey == 'about-info',
              ),
            )
            .width;
        expect(tester.getSize(descFinder).width, greaterThan(cardWidth * 0.6));
      }

      expect(tester.takeException(), isNull);
    }

    // 2. 写入临时崩溃日志并点击「查看」弹出崩溃日志查看器
    final crashesDir = Directory(version.crashesPath)..createSync(recursive: true);
    File(p.join(crashesDir.path, 'crash-test.txt'))
        .writeAsStringSync('Crash log line 1\nException in thread main');

    final viewBtn = find.widgetWithText(CuButton, '查看');
    await tester.ensureVisible(viewBtn);
    await tester.pumpAndSettle();
    await tester.tap(viewBtn);
    await tester.pump();
    for (var attempt = 0; attempt < 20; attempt++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('crash-test.txt').evaluate().isNotEmpty &&
          find.textContaining('Crash log line 1').evaluate().isNotEmpty) {
        break;
      }
    }
    await tester.pumpAndSettle();

    expect(find.text('crash-test.txt'), findsAtLeastNWidgets(1));
    expect(find.textContaining('Crash log line 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Android 启动项页：APK 不显示模式提醒，JAR 在最顶部卡片外展示提示语',
    (tester) async {

    final tempDir = Directory.systemTemp.createTempSync('android_startup_tip_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    config = AppConfig(version: '1');
    VersionSettingPage.resetTestingHooks();

    // 1. APK 实例：去掉提醒横幅
    final apkVersion = Mindustry(
      id: 'apk-v150',
      tag: 'v150 APK',
      release: 'v150',
      path: tempDir.path,
      jarPath: p.join(tempDir.path, 'mindustry-v150.apk'),
      launcher: LauncherType.mindustry,
      isBe: false,
      isolation: true,
      addTime: DateTime(2026, 12, 1),
      versionNumber: 8,
    );
    config.versionOptions.versionFolds
      ..clear()
      ..add(VersionFold(tag: '默认', path: tempDir.path, versions: [apkVersion]));
    config.versionOptions.selectedVersion = apkVersion;

    await _pumpVersionSettingPage(
      tester,
      version: apkVersion,
      surfaceSize: const Size(420, 800),
    );
    expect(find.byType(CuNotice), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    // 2. JAR 实例：提示语放在最顶部且不在任何卡片内
    final jarVersion = Mindustry(
      id: 'jar-v150',
      tag: 'v150 JAR',
      release: 'v150',
      path: tempDir.path,
      jarPath: p.join(tempDir.path, 'mindustry-v150.jar'),
      launcher: LauncherType.mindustry,
      isBe: false,
      isolation: true,
      addTime: DateTime(2026, 12, 1),
      versionNumber: 8,
    );
    config.versionOptions.versionFolds
      ..clear()
      ..add(VersionFold(tag: '默认', path: tempDir.path, versions: [jarVersion]));
    config.versionOptions.selectedVersion = jarVersion;

    await _pumpVersionSettingPage(
      tester,
      version: jarVersion,
      surfaceSize: const Size(420, 800),
    );

    expect(find.byKey(const ValueKey('vs_android_jar_notice')), findsNothing);
    final backendCard = find.byKey(
      const ValueKey('vs_android_backend_runtime_card'),
    );
    expect(backendCard, findsOneWidget);
    expect(
      tester.widget<VersionSettingCard>(find.byType(VersionSettingCard).first)
          .enterKey,
      'setting-backend-runtime',
    );
    expect(find.descendant(of: backendCard, matching: find.text('JVM 后端（JAR）')), findsOneWidget);
    expect(find.descendant(of: backendCard, matching: find.text('切换运行时')), findsOneWidget);
    expect(find.descendant(of: backendCard, matching: find.text('本体文件类型')), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets('启动设置：Copper 模组加载器原版模式开关仅对加载器实例展示并可三态覆写', (tester) async {
    final tempDir = Directory.systemTemp.createTempSync('copper_vanilla_ui_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        try {
          tempDir.deleteSync(recursive: true);
        } catch (_) {}
      }
    });

    // 1. 非加载器版本不展示「原版模式」行
    final plainVersion = _setupTestVersion(tempDir, tag: 'v150-plain');
    await _pumpVersionSettingPage(
      tester,
      version: plainVersion,
      surfaceSize: const Size(1280, 800),
    );
    expect(find.byKey(const ValueKey('vs_loader_vanilla_mode_row')), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    // 2. Copper 模组加载器版本展示「原版模式」三态开关并正确写回配置
    final copperVersion = Mindustry(
      id: 'v150-copper',
      tag: 'v150 Copper',
      release: 'v150',
      path: tempDir.path,
      jarPath: p.join(tempDir.path, 'mindustry-v150.jar'),
      launcher: LauncherType.copper,
      isBe: false,
      isolation: true,
      addTime: DateTime(2026, 12, 1),
      versionNumber: 8,
    );
    config.versionOptions.versionFolds
      ..clear()
      ..add(
        VersionFold(tag: '默认', path: tempDir.path, versions: [copperVersion]),
      );
    config.versionOptions.selectedVersion = copperVersion;

    await _pumpVersionSettingPage(
      tester,
      version: copperVersion,
      surfaceSize: const Size(1280, 1200),
    );
    final rowFinder = find.byKey(const ValueKey('vs_loader_vanilla_mode_row'));
    expect(rowFinder, findsOneWidget);

    final segmentFinder = find.descendant(
      of: rowFinder,
      matching: find.byType(CuSegment),
    );
    expect(tester.widget<CuSegment>(segmentFinder).value, 0);

    // 切到「开启」→ true
    tester.widget<CuSegment>(segmentFinder).onChanged(2);
    await tester.pump();
    expect(copperVersion.loaderVanillaMode, isTrue);

    // 切到「关闭」→ false
    tester.widget<CuSegment>(segmentFinder).onChanged(1);
    await tester.pump();
    expect(copperVersion.loaderVanillaMode, isFalse);

    // 切回「跟随全局」→ null
    tester.widget<CuSegment>(segmentFinder).onChanged(0);
    await tester.pump();
    expect(copperVersion.loaderVanillaMode, isNull);
    expect(tester.takeException(), isNull);
  });
}
