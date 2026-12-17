import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Rect _cardRect(WidgetTester tester, String text) => tester.getRect(
  find.ancestor(of: find.text(text), matching: find.byType(Material)).first,
);

Future<void> _waitForText(WidgetTester tester, String text) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    if (find.text(text).evaluate().isNotEmpty) break;
  }
  expect(find.text(text), findsOneWidget, reason: '提示没弹出来：$text');
  await tester.pumpAndSettle();
}

Future<void> _drain(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 10));
  await tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 10),
  );
}

void main() {
  tearDown(() {
    NotificationManager.debugReset();
    ToastManager.debugReset();
  });

  testWidgets('桌面端 L5 通知停靠右下角且多条右边缘对齐（1.A）', (tester) async {
    tester.view.physicalSize = const Size(880, 495);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late BuildContext pageContext;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [AppColors.light]),
        home: Builder(
          builder: (context) {
            pageContext = context;
            return const Scaffold(body: SizedBox.expand());
          },
        ),
      ),
    );

    const short = '短';
    const long = '很长很长很长很长很长的通知标题';

    showFeedbackNotice(context: pageContext, title: short);
    await _waitForText(tester, short);

    final screen = tester.getSize(find.byType(MaterialApp));
    final shortCard = _cardRect(tester, short);
    expect(shortCard.right, closeTo(screen.width - 16, 0.5));
    expect(shortCard.bottom, closeTo(screen.height - 16, 0.5));

    showFeedbackNotice(context: pageContext, title: long);
    await _waitForText(tester, long);

    final shortAfter = _cardRect(tester, short);
    final longCard = _cardRect(tester, long);
    expect(longCard.right, closeTo(screen.width - 16, 0.5));
    // 默认叠放态：旧通知叠在新通知后方并从顶部探出（顶部高于新通知顶部）
    expect(shortAfter.top, lessThan(longCard.top));
    expect(shortAfter.bottom, greaterThan(longCard.top));

    await _drain(tester);
  });

  testWidgets('竖屏端 L5 通知停靠顶栏正下方居中（1.A）', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late BuildContext pageContext;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 720),
          viewPadding: EdgeInsets.only(top: 10),
        ),
        child: MaterialApp(
          theme: ThemeData(extensions: const [AppColors.light]),
          home: Builder(
            builder: (context) {
              pageContext = context;
              return const Scaffold(body: SizedBox.expand());
            },
          ),
        ),
      ),
    );

    showFeedbackNotice(context: pageContext, title: '竖屏通知');
    await _waitForText(tester, '竖屏通知');

    final rect = _cardRect(tester, '竖屏通知');
    expect(rect.top, closeTo(40 + 10 + 8, 0.5));
    expect(rect.left, closeTo(12, 0.5));
    expect(rect.right, closeTo(360 - 12, 0.5));

    await _drain(tester);
  });

  testWidgets('L3 showToast 底部居中并在竖屏避让 ShellBottomNavInsets（2.A）', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = ShellBottomNavController()
      ..update(
        const ShellBottomNavState(
          active: true,
          docked: false,
          dockSide: null,
          bottomReserve: 74,
          leftObstacle: 0,
          rightObstacle: 0,
        ),
      );
    addTearDown(controller.dispose);

    late BuildContext pageContext;
    await tester.pumpWidget(
      ShellBottomNavScope(
        controller: controller,
        child: MaterialApp(
          theme: ThemeData(extensions: const [AppColors.light]),
          home: Builder(
            builder: (context) {
              pageContext = context;
              return const Scaffold(body: SizedBox.expand());
            },
          ),
        ),
      ),
    );

    showToast(
      context: pageContext,
      text: '已复制房间码',
      icon: Icons.check,
      tone: CuNoticeTone.success,
    );
    await _waitForText(tester, '已复制房间码');

    final rect = _cardRect(tester, '已复制房间码');
    // bottom = 74 + 12 = 86 -> rect.bottom = 720 - 86 = 634
    expect(rect.bottom, closeTo(720 - (74 + 12), 0.5));

    await _drain(tester);
  });
}
