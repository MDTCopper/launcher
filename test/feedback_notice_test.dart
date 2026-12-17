import 'dart:ui';

import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/io/log.dart';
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

Future<void> _drain(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 10));
  await tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 10),
  );
}

Widget _buildHost({
  required void Function(BuildContext) onContext,
  bool disableAnimations = false,
  VoidCallback? onBodyTap,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: const Size(880, 495),
      disableAnimations: disableAnimations,
    ),
    child: MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(extensions: const [AppColors.light]),
      home: Builder(
        builder: (context) {
          onContext(context);
          return Scaffold(
            body: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onBodyTap,
              child: const SizedBox.expand(),
            ),
          );
        },
      ),
    ),
  );
}

void main() {
  tearDown(() {
    NotificationManager.debugReset();
    ToastManager.debugReset();
  });

  testWidgets('桌面端最多层叠显示 3 条，竖屏最多层叠 2 条', (tester) async {
    tester.view.physicalSize = const Size(880, 495);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late BuildContext ctx;
    await tester.pumpWidget(_buildHost(onContext: (c) => ctx = c));

    showFeedbackNotice(context: ctx, title: '第一条');
    await _waitForText(tester, '第一条');
    showFeedbackNotice(context: ctx, title: '第二条');
    await _waitForText(tester, '第二条');
    showFeedbackNotice(context: ctx, title: '第三条');
    await _waitForText(tester, '第三条');
    showFeedbackNotice(context: ctx, title: '第四条');
    await _waitForText(tester, '第四条');

    expect(find.text('第一条'), findsNothing);
    expect(find.text('第二条'), findsOneWidget);
    expect(find.text('第三条'), findsOneWidget);
    expect(find.text('第四条'), findsOneWidget);

    await _drain(tester);

    // 切到竖屏验证上限 2 条层叠
    NotificationManager.debugReset();
    tester.view.physicalSize = const Size(360, 720);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(360, 720)),
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: ThemeData(extensions: const [AppColors.light]),
          home: Builder(
            builder: (context) {
              ctx = context;
              return const Scaffold(body: SizedBox.expand());
            },
          ),
        ),
      ),
    );

    showFeedbackNotice(context: ctx, title: '竖屏1');
    await _waitForText(tester, '竖屏1');
    showFeedbackNotice(context: ctx, title: '竖屏2');
    await _waitForText(tester, '竖屏2');
    showFeedbackNotice(context: ctx, title: '竖屏3');
    await _waitForText(tester, '竖屏3');

    expect(find.text('竖屏1'), findsNothing);
    expect(find.text('竖屏2'), findsOneWidget);
    expect(find.text('竖屏3'), findsOneWidget);

    await _drain(tester);
  });

  testWidgets('groupKey 同源合并显示 ×N 徽标并重置倒计时', (tester) async {
    tester.view.physicalSize = const Size(880, 495);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late BuildContext ctx;
    await tester.pumpWidget(_buildHost(onContext: (c) => ctx = c));

    showFeedbackNotice(
      context: ctx,
      title: '模组下载失败',
      content: 'a.zip',
      tone: CuNoticeTone.warning,
      groupKey: 'mod_err',
      duration: const Duration(seconds: 3),
    );
    await _waitForText(tester, '模组下载失败');

    // 过 2 秒后再来同 groupKey 通知，应重置为 3 秒且累加 ×2
    await tester.pump(const Duration(seconds: 2));
    showFeedbackNotice(
      context: ctx,
      title: '模组下载失败',
      content: 'b.zip',
      tone: CuNoticeTone.warning,
      groupKey: 'mod_err',
      duration: const Duration(seconds: 3),
    );
    await _waitForText(tester, 'b.zip');

    expect(find.text('×2'), findsOneWidget);
    expect(find.text('a.zip'), findsNothing);

    // 再过 2 秒（距首次已 4 秒，但距第二次仅 2 秒）仍然存在
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('模组下载失败'), findsOneWidget);

    await _drain(tester);
  });

  testWidgets('sticky 常驻不自动消失；点卡体不关闭；点关闭钮或动作钮关闭', (tester) async {
    tester.view.physicalSize = const Size(880, 495);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late BuildContext ctx;
    await tester.pumpWidget(_buildHost(onContext: (c) => ctx = c));

    var actionTapped = 0;
    showFeedbackNotice(
      context: ctx,
      title: '致命崩溃诊断',
      content: '请查看运行日志',
      tone: CuNoticeTone.danger,
      sticky: true,
      writeLog: false,
      action: CuNoticeAction(
        label: '查看日志',
        onTap: () => actionTapped++,
      ),
    );
    await _waitForText(tester, '致命崩溃诊断');

    // 等 20 秒也不应自动消失
    await tester.pump(const Duration(seconds: 20));
    await tester.pumpAndSettle();
    expect(find.text('致命崩溃诊断'), findsOneWidget);

    // 点击卡体本身不会关闭通知
    await tester.tap(find.text('致命崩溃诊断'));
    await tester.pumpAndSettle();
    expect(find.text('致命崩溃诊断'), findsOneWidget);

    // 点击动作按钮触发回调并关闭
    await tester.tap(find.text('查看日志'));
    await tester.pumpAndSettle();
    expect(actionTapped, 1);
    expect(find.text('致命崩溃诊断'), findsNothing);

    // 再发一条 sticky，通过右上角关闭按钮关闭
    showFeedbackNotice(
      context: ctx,
      title: '需要手动关闭',
      sticky: true,
    );
    await _waitForText(tester, '需要手动关闭');
    await tester.tap(find.byIcon(CuIcons.close));
    await tester.pumpAndSettle();
    expect(find.text('需要手动关闭'), findsNothing);
  });

  testWidgets('桌面端 MouseRegion 悬停暂停倒计时，移出至少保留 1.5s', (tester) async {
    tester.view.physicalSize = const Size(880, 495);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late BuildContext ctx;
    await tester.pumpWidget(_buildHost(onContext: (c) => ctx = c));

    showFeedbackNotice(
      context: ctx,
      title: '悬停测试',
      duration: const Duration(seconds: 2),
    );
    await _waitForText(tester, '悬停测试');

    // 先过 1.2s（剩 0.8s），再把鼠标移入卡片
    await tester.pump(const Duration(milliseconds: 1200));
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await tester.pump();
    await gesture.moveTo(tester.getCenter(find.text('悬停测试')));
    await tester.pump();

    // 悬停期间等 5 秒也不应消失
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('悬停测试'), findsOneWidget);

    // 移出鼠标，至少保留 1.5s
    await gesture.moveTo(Offset.zero);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.text('悬停测试'), findsOneWidget);

    await _drain(tester);
    expect(find.text('悬停测试'), findsNothing);
  });

  testWidgets('日志解耦：Icons.close 不误记 error，仅 danger 或 writeLog 写 error', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(880, 495);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final logged = <(RunTimeLogType, String, String?)>[];
    NotificationManager.debugLogObserver = (type, message, tag) {
      logged.add((type, message, tag));
    };

    late BuildContext ctx;
    await tester.pumpWidget(_buildHost(onContext: (c) => ctx = c));

    // 旧 addNotice 传 Icons.close / Icons.delete_forever 不再误记 error
    NotificationManager.addNotice(
      context: ctx,
      icon: Icons.close,
      title: '已取消上传',
    );
    await _waitForText(tester, '已取消上传');
    NotificationManager.addNotice(
      context: ctx,
      icon: Icons.delete_forever,
      title: '已删除云端存档',
    );
    await _waitForText(tester, '已删除云端存档');
    expect(logged, isEmpty);

    // danger 默认写 error 日志
    showFeedbackNotice(
      context: ctx,
      title: '启动失败',
      content: '缺少依赖',
      tone: CuNoticeTone.danger,
    );
    await _waitForText(tester, '启动失败');
    expect(logged.length, 1);
    expect(logged.first.$1, RunTimeLogType.error);
    expect(logged.first.$2, '启动失败：缺少依赖');

    // writeLog: false 可显式抑制 danger 写日志
    showFeedbackNotice(
      context: ctx,
      title: '不记日志的危险提示',
      tone: CuNoticeTone.danger,
      writeLog: false,
    );
    await _waitForText(tester, '不记日志的危险提示');
    expect(logged.length, 1);

    await _drain(tester);
  });

  testWidgets('showToast 单条原地替换、事件穿透与 disableAnimations 降级', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(880, 495);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late BuildContext ctx;
    var bodyTapped = 0;
    await tester.pumpWidget(
      _buildHost(
        onContext: (c) => ctx = c,
        disableAnimations: true,
        onBodyTap: () => bodyTapped++,
      ),
    );

    showToast(
      context: ctx,
      text: '第一条轻提示',
      tone: CuNoticeTone.info,
      duration: const Duration(milliseconds: 2400),
    );
    await _waitForText(tester, '第一条轻提示');

    // 点击 Toast 所在位置，应穿透到下方 Scaffold body
    await tester.tap(find.text('第一条轻提示'), warnIfMissed: false);
    await tester.pump();
    expect(bodyTapped, 1);

    // 原地替换
    showToast(
      context: ctx,
      text: '第二条轻提示',
      icon: Icons.check,
      tone: CuNoticeTone.success,
      duration: const Duration(milliseconds: 2400),
    );
    await _waitForText(tester, '第二条轻提示');
    expect(find.text('第一条轻提示'), findsNothing);

    await _drain(tester);
    expect(find.text('第二条轻提示'), findsNothing);
  });

  testWidgets('全部通知关闭后回收 OverlayEntry，且 addNoticeWidget 兼容 onTap', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(880, 495);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late BuildContext ctx;
    await tester.pumpWidget(_buildHost(onContext: (c) => ctx = c));

    var customTapped = 0;
    // ignore: deprecated_member_use_from_same_package
    NotificationManager.addNoticeWidget(
      context: ctx,
      widget: const Text('自定义通知内容'),
      onTap: () => customTapped++,
    );
    await _waitForText(tester, '自定义通知内容');
    expect(NotificationManager.debugHasOverlayEntry, isTrue);

    await tester.tap(find.text('自定义通知内容'));
    await tester.pumpAndSettle();
    expect(customTapped, 1);
    expect(find.text('自定义通知内容'), findsNothing);
    expect(NotificationManager.debugHasOverlayEntry, isFalse);
  });

  testWidgets('反馈卡片恢复旧版 Copper 桌面质感（cardBackground、elevation 4、圆角 8、无左侧 3px 竖条）', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(880, 495);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late BuildContext ctx;
    await tester.pumpWidget(_buildHost(onContext: (c) => ctx = c));

    showFeedbackNotice(
      context: ctx,
      title: '旧版质感还原',
      content: '卡片底 + 1px 描边 + 无左竖条',
      tone: CuNoticeTone.info,
    );
    await _waitForText(tester, '旧版质感还原');

    final cardMaterial = tester.widget<Material>(
      find.ancestor(
        of: find.text('旧版质感还原'),
        matching: find.byType(Material),
      ).first,
    );
    expect(cardMaterial.color, equals(AppColors.light.cardBackground));
    expect(cardMaterial.elevation, equals(4));
    expect(cardMaterial.borderRadius, equals(BorderRadius.circular(8)));

    // 确认无左侧 3px 竖条容器
    final threePxBars = tester
        .widgetList<Container>(
          find.ancestor(
            of: find.text('旧版质感还原'),
            matching: find.byType(Container),
          ),
        )
        .where((c) => c.constraints?.maxWidth == 3);
    expect(threePxBars, isEmpty);

    await _drain(tester);
  });

  testWidgets('通知卡片不使用 SizeTransition/ClipRect 硬裁切阴影', (tester) async {
    tester.view.physicalSize = const Size(880, 495);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late BuildContext ctx;
    await tester.pumpWidget(_buildHost(onContext: (c) => ctx = c));

    showFeedbackNotice(context: ctx, title: '亮色阴影测试', content: '无边缘硬裁切');
    await _waitForText(tester, '亮色阴影测试');

    final cardFinder = find
        .ancestor(of: find.text('亮色阴影测试'), matching: find.byType(Material))
        .first;
    expect(
      find.ancestor(of: cardFinder, matching: find.byType(SizeTransition)),
      findsNothing,
    );
    expect(
      find.ancestor(of: cardFinder, matching: find.byType(ClipRect)),
      findsNothing,
    );

    await _drain(tester);
  });

  testWidgets('超限顶掉旧通知时播放退场动画而非瞬间消失', (tester) async {
    tester.view.physicalSize = const Size(880, 495);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    late BuildContext ctx;
    await tester.pumpWidget(_buildHost(onContext: (c) => ctx = c));

    showFeedbackNotice(context: ctx, title: '通知A');
    await _waitForText(tester, '通知A');
    showFeedbackNotice(context: ctx, title: '通知B');
    await _waitForText(tester, '通知B');
    showFeedbackNotice(context: ctx, title: '通知C');
    await _waitForText(tester, '通知C');

    // 发送第 4 条顶掉通知A：动画中途（60ms）通知A仍在执行退场动画而非瞬间消失
    showFeedbackNotice(context: ctx, title: '通知D');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('通知A'), findsOneWidget);
    expect(find.text('通知D'), findsOneWidget);

    // 动画结束后通知A移除，仅留 B、C、D 三层叠放
    await tester.pumpAndSettle();
    expect(find.text('通知A'), findsNothing);
    expect(find.text('通知B'), findsOneWidget);
    expect(find.text('通知C'), findsOneWidget);
    expect(find.text('通知D'), findsOneWidget);

    await _drain(tester);
  });
}
