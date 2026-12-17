import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_models.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/pages/account/cloud_overview_page.dart';
import 'package:copper_launcher/ui/pages/home/home_page.dart';
import 'package:copper_launcher/ui/pages/versions/setting/version_setting_page.dart';
import 'package:copper_launcher/ui/shell/app_navigation.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

Mindustry _makeVersion(
  Directory root, {
  String id = 'v160.5-isolated',
  String tag = 'v8 Build 160.5',
  String release = 'v160.5',
  bool isolation = true,
}) => Mindustry(
  id: id,
  tag: tag,
  release: release,
  path: root.path,
  jarPath: p.join(root.path, 'mindustry-$release.jar'),
  launcher: LauncherType.mindustry,
  isBe: false,
  isolation: isolation,
  addTime: DateTime(2026, 10, 1),
  versionNumber: 8,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;
  final recordedErrors = <FlutterErrorDetails>[];
  FlutterExceptionHandler? previousOnError;

  setUp(() async {
    tempRoot = Directory.systemTemp.createTempSync('cloud_phase_b_ui_test_');
    AppPaths.overrideForTesting(tempRoot.path);
    await initAppConfig();
    recordedErrors.clear();
    previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      recordedErrors.add(details);
    };
  });

  tearDown(() {
    FlutterError.onError = previousOnError;
    AppNavigation.pushHandler = null;
    AppNavigation.handler = null;
    NotificationManager.debugReset();
    ToastManager.debugReset();
    AppPaths.overrideForTesting(null);
    if (tempRoot.existsSync()) {
      try {
        tempRoot.deleteSync(recursive: true);
      } on FileSystemException {
        // 忽略 Windows 临时目录句柄释放延迟
      }
    }
  });

  void expectNoLayoutOverflow() {
    final overflowErrors = recordedErrors.where((details) {
      final text = details.exceptionAsString();
      return text.contains('RenderFlex overflowed') ||
          text.contains('A RenderFlex overflowed');
    }).toList();
    expect(overflowErrors, isEmpty, reason: '不应出现任何布局溢出');
  }

  testWidgets('CloudOverviewPage 在 360px / 420px / 620px 抽屉宽度下零溢出', (
    tester,
  ) async {
    final quota = CloudSaveQuota(
      usedBytes: 12 * 1024 * 1024,
      limitBytes: 100 * 1024 * 1024,
      logicalBytes: 16 * 1024 * 1024,
      slotsUsed: 2,
      slotsLimit: 10,
      maxFileSizeBytes: 20 * 1024 * 1024,
    );
    final slots = [
      CloudSaveSlot(
        id: 'slot-default',
        name: 'default',
        updatedAt: DateTime.now().subtract(const Duration(minutes: 5)),
      ),
      CloudSaveSlot(
        id: 'slot-unbound-1',
        name: 'WinPC · v160.5 · 生存主档 #a1b2',
        updatedAt: DateTime.now().subtract(const Duration(hours: 2)),
      ),
    ];

    for (final width in const [360.0, 420.0, 460.0, 620.0]) {
      for (final embedded in const [false, true]) {
        recordedErrors.clear();
        tester.view.physicalSize = Size(width, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final page = CloudOverviewPage(
          embeddedInDrawer: embedded,
          initialQuotaForTest: quota,
          initialSlotsForTest: slots,
        );

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: buildTheme(Brightness.dark, ThemeColor.copper),
            home: Scaffold(
              body: SizedBox(
                width: width,
                height: 640,
                child: embedded
                    ? CuSingleChildScrollView(
                        padding: const EdgeInsets.all(12),
                        child: page,
                      )
                    : page,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));

        expect(find.text('云存档总控'), findsOneWidget);
        expect(find.text('账号云盘配额'), findsOneWidget);
        expect(find.text('默认存档'), findsOneWidget);
        expect(find.text('下载为新版本'), findsWidgets);
        expectNoLayoutOverflow();
      }
    }
  });

  testWidgets('LaunchPage 主页云存档状态卡在桌面与 360px 竖屏零溢出且支持直达第 2 段设置', (
    tester,
  ) async {
    final version = _makeVersion(tempRoot);
    config.versionOptions.selectedVersion = null;
    config.setting.personalizationOptions.homeBoardCards = [
      'recent_play',
      'cloud_sync',
    ];

    for (final size in const [Size(1280, 720), Size(360, 640)]) {
      recordedErrors.clear();
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: buildTheme(Brightness.dark, ThemeColor.copper),
          home: const Scaffold(body: LaunchPage()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));

      expect(find.byKey(const ValueKey('home-cloud-status-card')), findsOneWidget);
      expect(find.text('未选版本'), findsOneWidget);
      expectNoLayoutOverflow();
    }

    // 选中版本但未登录时展示「未登录」，点击「去设置」携带 initialSection: 2 跳转
    if (config.versionOptions.versionFolds.isEmpty) {
      config.versionOptions.versionFolds.add(
        VersionFold(tag: '默认分组', path: tempRoot.path, versions: [version]),
      );
    } else {
      config.versionOptions.versionFolds.first.versions.add(version);
    }
    config.versionOptions.selectedVersion = version;
    String? pushedRoute;
    Object? pushedArgs;

    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        onGenerateRoute: (settings) {
          if (settings.name == versionSettingPageRouteKey) {
            pushedRoute = settings.name;
            pushedArgs = settings.arguments;
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => const Scaffold(body: SizedBox.shrink()),
            );
          }
          return null;
        },
        home: const Scaffold(body: LaunchPage()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    expect(find.text('未登录'), findsOneWidget);
    await tester.tap(find.text('去设置'));
    await tester.pumpAndSettle();

    expect(pushedRoute, versionSettingPageRouteKey);
    expect(pushedArgs, isA<Map>());
    expect((pushedArgs as Map)['initialSection'], 2);
    expect((pushedArgs as Map)['version'], version);
  });

  testWidgets('VersionSettingPage 支持 initialSection: 2 直达云存档分项', (
    tester,
  ) async {
    final version = _makeVersion(tempRoot);
    await CloudSaveService.setGlobalEnabled(false);

    tester.view.physicalSize = const Size(1280, 720);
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
              arguments: {'version': version, 'initialSection': 2},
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

    // 云存档分项中应可见云存档相关内容（而非启动设置）
    expect(find.text('云存档'), findsWidgets);
    expect(find.text('Java 虚拟机'), findsNothing);
    expectNoLayoutOverflow();
  });
}
