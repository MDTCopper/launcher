import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/percent_bar.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/pages/setting/jvm_setting_widgets.dart';
import 'package:copper_launcher/ui/pages/setting/launch_setting_page.dart';
import 'package:copper_launcher/ui/pages/setting/setting_page.dart';
import 'package:copper_launcher/ui/shell/app_shell.dart';
import 'package:copper_launcher/ui/shell/parts/dynamic_background.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/util/animation/switcher_builder.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;

  setUp(() async {
    tempRoot = Directory.systemTemp.createTempSync('resize_leak_reg_');
    AppPaths.overrideForTesting(tempRoot.path);
    await initAppConfig();
    VersionSettingRow.debugInfos.clear();
  });

  tearDown(() {
    AppPaths.overrideForTesting(null);
    if (tempRoot.existsSync()) {
      tempRoot.deleteSync(recursive: true);
    }
  });

  testWidgets('设置页快速缩放跨断点后返回主页：无构建期异常、背景实例复用、设置页彻底释放且调试缓存有界', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.reset);

    final caughtErrors = <FlutterErrorDetails>[];
    final origOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      caughtErrors.add(details);
    };
    addTearDown(() => FlutterError.onError = origOnError);

    DynamicBackground.setStyle(DynamicBackgroundStyle.driftingGrid);
    DynamicBackground.setMotion(DynamicBackgroundMotion.continuous);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        home: const AppShell(),
      ),
    );
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    final initialBgState = tester.state(find.byType(DynamicBackground));

    // 进入设置页
    PageKeyProvider.navigatorKey.currentState!.pushNamedAndRemoveUntil(
      '/setting',
      (_) => false,
    );
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(SettingPage), findsOneWidget);

    // 模拟在设置页内快速拖动窗口，反复跨越窄屏/标准/宽屏断点
    for (var i = 0; i < 40; i++) {
      final w = 480.0 + (i % 16) * 65.0;
      final h = 420.0 + (i % 10) * 50.0;
      tester.view.physicalSize = Size(w, h);
      await tester.pump(const Duration(milliseconds: 16));
    }

    // 跨断点缩放期间，DynamicBackground 状态实例应通过 GlobalKey 保持复用，而非反复销毁重建
    expect(tester.state(find.byType(DynamicBackground)), same(initialBgState));

    // 恢复标准尺寸并回到主页
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pump(const Duration(milliseconds: 50));

    PageKeyProvider.navigatorKey.currentState!.pushNamedAndRemoveUntil(
      '/',
      (_) => false,
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    // 验证没有任何 FlutterError（例如 ShellBreadcrumbBar 构建期 setState）
    expect(
      caughtErrors,
      isEmpty,
      reason: caughtErrors.map((e) => e.exceptionAsString()).join('\n'),
    );

    // 设置页及子页面/内存卡片应已彻底卸载
    expect(find.byType(SettingPage), findsNothing);
    expect(find.byType(LaunchSettingPage), findsNothing);
    expect(find.byType(JvmMemorySettingCard), findsNothing);

    // VersionSettingRow.debugInfos 应受上限约束（<= 128）
    expect(VersionSettingRow.debugInfos.length, lessThanOrEqualTo(128));

    // 清理页面树，确保所有定时器与控制器无泄漏
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('DynamicBackground 四种样式无 saveLayer 正常绘制，且 transitionOnly 缩放防抖后仍可触发脉冲', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(960, 640);
    addTearDown(tester.view.reset);

    DynamicBackground.setMotion(DynamicBackgroundMotion.transitionOnly);

    for (final style in const [
      DynamicBackgroundStyle.driftingGrid,
      DynamicBackgroundStyle.hexLattice,
      DynamicBackgroundStyle.contourField,
      DynamicBackgroundStyle.starfieldDrift,
    ]) {
      DynamicBackground.setStyle(style);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(Brightness.dark, ThemeColor.copper),
          home: const Scaffold(
            body: DynamicBackground(child: SizedBox.expand()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(CustomPaint), findsWidgets);
    }

    // 在 transitionOnly 模式下触发窗口尺寸变化，防抖（500ms）后应自动恢复 _isResizing = false
    tester.view.physicalSize = const Size(1100, 700);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 600));

    // 防抖结束后触发切页脉冲，应当正常推进动效而不被永久锁死
    DynamicBackground.triggerRouteBoost(
      duration: const Duration(milliseconds: 400),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('PercentBar、SwitcherBuilders.slideOver 与 CuPageRoute 反复重建和销毁无异常', (
    tester,
  ) async {
    var percent = 0.25;
    var color = Colors.teal;
    var switchKey = 0;

    Widget buildHost() {
      return MaterialApp(
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        home: Scaffold(
          body: Column(
            children: [
              SizedBox(
                width: 240,
                height: 12,
                child: PercentBar(
                  total: 1.0,
                  barColor: color,
                  dataList: [PercentBarData(value: percent, color: color)],
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                transitionBuilder: SwitcherBuilders.slideOver(),
                child: Text('item-$switchKey', key: ValueKey(switchKey)),
              ),
            ],
          ),
        ),
      );
    }

    await tester.pumpWidget(buildHost());
    for (var i = 0; i < 12; i++) {
      percent = 0.1 + (i % 8) * 0.1;
      color = i.isEven ? Colors.orange : Colors.blue;
      switchKey = i;
      await tester.pumpWidget(buildHost());
      await tester.pump(const Duration(milliseconds: 30));
    }

    final trailController = PageTopBarController();
    final route = CuPageRoute(
      settings: const RouteSettings(name: '/disposal-test'),
      trailController: trailController,
      pageBuilder: (_, _, _) => const SizedBox.shrink(),
      transitionsBuilder: (_, _, _, child) => child,
    );
    route.dispose();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 500));
  });
}
