import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/pages/account/account_page.dart';
import 'package:copper_launcher/ui/pages/overview/home_launch_dock.dart';
import 'package:copper_launcher/ui/pages/overview/launch.dart';
import 'package:copper_launcher/ui/shell/app_shell.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _waitForText(WidgetTester tester, String text) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    if (find.text(text).evaluate().isNotEmpty) break;
  }
  expect(find.text(text), findsOneWidget, reason: '未出现：$text');
  await tester.pumpAndSettle();
}

Future<void> _drainOverlays(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 10));
  await tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 10),
  );
}

Rect _toastRect(WidgetTester tester, String text) => tester.getRect(
  find.ancestor(of: find.text(text), matching: find.byType(Material)).first,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;

  setUp(() async {
    tempRoot = Directory.systemTemp.createTempSync('ntf1_toast_avoidance_');
    AppPaths.overrideForTesting(tempRoot.path);
    await initAppConfig();
  });

  tearDown(() {
    NotificationManager.debugReset();
    ToastManager.debugReset();
    AppPaths.overrideForTesting(null);
    if (tempRoot.existsSync()) {
      try {
        tempRoot.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows 下日志/配置句柄偶发未立即释放，忽略临时目录清理异常
      }
    }
  });

  testWidgets('桌面主页 island 启动舱让出 Toast 避让高度，切走或销毁后归零', (tester) async {
    tester.view.physicalSize = const Size(1100, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    config.setting.personalizationOptions.homeDockStyle =
        HomeDockStyle.island.storageKey;

    late BuildContext pageContext;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        home: Builder(
          builder: (context) {
            pageContext = context;
            return const Scaffold(body: LaunchPage());
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(ToastManager.extraBottomReserve.value, greaterThanOrEqualTo(60));
    expect(NotificationManager.extraBottomReserve.value, 0);

    showToast(
      context: pageContext,
      text: '已保存设置',
      icon: Icons.check,
      tone: CuNoticeTone.success,
    );
    await _waitForText(tester, '已保存设置');

    final dockRect = tester.getRect(find.byType(HomeLaunchDock));
    expect(
      ToastManager.extraBottomReserve.value,
      closeTo(dockRect.height + AppSpacing.related, 0.5),
    );
    final toastRect = _toastRect(tester, '已保存设置');
    expect(toastRect.bottom, lessThanOrEqualTo(dockRect.top));

    await _drainOverlays(tester);

    // 离开主页（push 新页面）后归零
    Navigator.of(pageContext).push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: SizedBox.expand()),
      ),
    );
    await tester.pumpAndSettle();
    expect(ToastManager.extraBottomReserve.value, 0);
    expect(NotificationManager.extraBottomReserve.value, 0);

    // 返回主页恢复避让，销毁后再次归零
    Navigator.of(pageContext).pop();
    await tester.pumpAndSettle();
    expect(ToastManager.extraBottomReserve.value, greaterThanOrEqualTo(60));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(ToastManager.extraBottomReserve.value, 0);
    expect(NotificationManager.extraBottomReserve.value, 0);
  });

  testWidgets('桌面主页 cornerPod 与 splitAnchors 启动舱让出 L5 通知避让高度', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final style in [
      HomeDockStyle.cornerPod,
      HomeDockStyle.splitAnchors,
    ]) {
      config.setting.personalizationOptions.homeDockStyle = style.storageKey;

      late BuildContext pageContext;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: buildTheme(Brightness.dark, ThemeColor.copper),
          home: Builder(
            builder: (context) {
              pageContext = context;
              return const Scaffold(body: LaunchPage());
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        NotificationManager.extraBottomReserve.value,
        greaterThanOrEqualTo(60),
        reason: '${style.name} 应设置 NotificationManager.extraBottomReserve',
      );
      expect(ToastManager.extraBottomReserve.value, 0);

      showFeedbackNotice(
        context: pageContext,
        title: '测试通知-${style.name}',
        tone: CuNoticeTone.warning,
      );
      await _waitForText(tester, '测试通知-${style.name}');

      final dockRect = tester.getRect(find.byType(HomeLaunchDock));
      expect(
        NotificationManager.extraBottomReserve.value,
        closeTo(dockRect.height + AppSpacing.related, 0.5),
      );
      final noticeRect = _toastRect(tester, '测试通知-${style.name}');
      expect(noticeRect.bottom, lessThanOrEqualTo(dockRect.top));

      await _drainOverlays(tester);
      NotificationManager.debugReset();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
  });

  testWidgets('竖屏 AppShell 根 Overlay showToast 自动避让底部浮岛', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        home: const AppShell(windowActions: ShellWindowActions()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(ToastManager.extraBottomReserve.value, greaterThan(0));

    final shellCtx = tester.element(find.byType(AppShell));
    showToast(
      context: shellCtx,
      text: '再按一次返回键退到后台',
      icon: Icons.exit_to_app,
      tone: CuNoticeTone.info,
    );
    await _waitForText(tester, '再按一次返回键退到后台');

    final toastRect = _toastRect(tester, '再按一次返回键退到后台');
    final screen = tester.getSize(find.byType(MaterialApp));
    expect(
      screen.height - toastRect.bottom,
      closeTo(ToastManager.extraBottomReserve.value + AppSpacing.group, 1.0),
    );

    await _drainOverlays(tester);
  });

  testWidgets('AccountPage 空游戏名保存走 L1 内联 error，不弹全局通知', (tester) async {
    tester.view.physicalSize = const Size(640, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        home: const Scaffold(body: AccountPage()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await tester.tap(find.byKey(const ValueKey('account-identity-save')));
    await tester.pumpAndSettle();

    expect(find.text('游戏内名称不能为空'), findsOneWidget);
    expect(NotificationManager.debugHasOverlayEntry, isFalse);
  });
}
