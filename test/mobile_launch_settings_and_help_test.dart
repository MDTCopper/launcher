import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_help_link_button.dart';
import 'package:copper_launcher/ui/pages/setting/help_page.dart';
import 'package:copper_launcher/ui/pages/setting/mobile_backend_pages.dart';
import 'package:copper_launcher/ui/pages/setting/mobile_runtime_page.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child, {Map<String, WidgetBuilder> routes = const {}}) {
  final theme = buildTheme(Brightness.dark, ThemeColor.copper);
  final colors = theme.extension<AppColors>()!;
  return MaterialApp(
    locale: const Locale('zh'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: theme,
    routes: routes,
    home: Scaffold(
      backgroundColor: colors.pageBackground,
      body: child,
    ),
  );
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tempDir = await Directory.systemTemp.createTemp('copper_help_test_');
    AppPaths.overrideForTesting(tempDir.path);
    await initAppConfig();
  });

  tearDownAll(() async {
    AppPaths.overrideForTesting(null);
    if (tempDir.existsSync()) {
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    }
  });

  setUp(() {
    HelpNavigation.pendingAnchor.value = null;
  });

  testWidgets('HelpLinkButton navigates to /setting/help with pending anchor', (
    tester,
  ) async {
    var pushedHelp = false;
    await tester.pumpWidget(
      _wrap(
        const Center(
          child: HelpLinkButton(
            anchor: HelpAnchor.angle,
            tooltip: '查看 ANGLE 说明',
          ),
        ),
        routes: {
          HelpNavigation.routeKey: (_) {
            pushedHelp = true;
            return const Scaffold(body: HelpPage());
          },
        },
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(HelpLinkButton));
    await tester.pumpAndSettle();

    expect(pushedHelp, isTrue);
    expect(find.byType(HelpPage), findsOneWidget);
    expect(HelpNavigation.pendingAnchor.value, isNull);
  });

  testWidgets('HelpPage renders all 7 concise topics at 360px with zero overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    HelpNavigation.pendingAnchor.value = HelpAnchor.jvmArgs;
    await tester.pumpWidget(_wrap(const HelpPage()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('APK 运行方式（ART）'), findsOneWidget);
    expect(find.text('JAR 运行方式（JVM）'), findsOneWidget);
    expect(find.text('渲染模式（OpenGL ES / GL2 / GL3）'), findsOneWidget);
    expect(find.text('ANGLE 图形库'), findsOneWidget);
    expect(find.text('JVM 虚拟机参数与默认调优'), findsOneWidget);
    expect(find.text('附加启动参数（android-bridge）'), findsOneWidget);
    expect(find.text('日志级别与系统日志（logcat）'), findsOneWidget);
    expect(HelpNavigation.pendingAnchor.value, isNull);
  });

  testWidgets('MobileArtRuntimePage renders cleanly at 360px', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(const MobileArtRuntimePage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(tester.takeException(), isNull);
    expect(find.byType(MobileRuntimeSection), findsOneWidget);
    final section = tester.widget<MobileRuntimeSection>(
      find.byType(MobileRuntimeSection),
    );
    expect(section.filter, MobileRuntimeBackendFilter.art);
  });

  testWidgets('MobileJvmRuntimePage renders cleanly at 360px', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(const MobileJvmRuntimePage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(tester.takeException(), isNull);
    expect(find.byType(MobileRuntimeSection), findsOneWidget);
    final section = tester.widget<MobileRuntimeSection>(
      find.byType(MobileRuntimeSection),
    );
    expect(section.filter, MobileRuntimeBackendFilter.jvm);
  });
}
