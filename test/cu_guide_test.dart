import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/overlay_layer/guide/cu_guide.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const screenSize = Size(880, 495);

  void useFixedScreen(WidgetTester tester, {Size size = screenSize}) {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewPadding);
  }

  /// 呼吸光环是无限 repeat 动画，测试里推进有限时长而不是 pumpAndSettle
  Future<void> pumpTransition(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Widget wrapApp({
    required CuGuideController controller,
    required Widget body,
    Brightness brightness = Brightness.dark,
  }) {
    return MaterialApp(
      theme: buildTheme(brightness, ThemeColor.copper),
      home: Scaffold(
        body: CuGuideOverlay(controller: controller, child: body),
      ),
    );
  }

  testWidgets('导览步精准定位气泡、步进回退并正常回调 completed', (tester) async {
    useFixedScreen(tester);
    final controller = CuGuideController();
    addTearDown(controller.dispose);
    CuGuideFinishReason? finishReason;

    await tester.pumpWidget(
      wrapApp(
        controller: controller,
        body: Stack(
          children: [
            Positioned(
              left: 48,
              top: 48,
              child: CuGuideTarget(
                id: 'step.one',
                borderRadius: AppRadius.item,
                child: CuButton(
                  label: '目标一',
                  icon: Icons.play_arrow_rounded,
                  onTap: () {},
                ),
              ),
            ),
            Positioned(
              right: 48,
              bottom: 48,
              child: CuGuideTarget(
                id: 'step.two',
                borderRadius: AppRadius.item,
                child: CuButton(
                  label: '目标二',
                  icon: Icons.settings_outlined,
                  onTap: () {},
                ),
              ),
            ),
          ],
        ),
      ),
    );

    controller.start(
      CuGuideFlow(
        id: 'test.basic',
        onFinished: (reason) => finishReason = reason,
        steps: const [
          CuGuideStep(
            title: '第一步标题',
            description: '第一步说明文字',
            targetIds: ['step.one'],
          ),
          CuGuideStep(
            title: '第二步标题',
            description: '第二步说明文字',
            targetIds: ['step.two'],
          ),
        ],
      ),
    );
    await pumpTransition(tester);

    expect(find.byKey(CuGuideOverlay.cardKey), findsOneWidget);
    expect(find.text('第一步标题'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);

    // 气泡完整落在视口内
    final cardRect = tester.getRect(find.byKey(CuGuideOverlay.cardKey));
    expect(cardRect.left, greaterThanOrEqualTo(0));
    expect(cardRect.top, greaterThanOrEqualTo(0));
    expect(cardRect.right, lessThanOrEqualTo(screenSize.width));
    expect(cardRect.bottom, lessThanOrEqualTo(screenSize.height));

    // 推进到第二步
    await tester.tap(find.byKey(CuGuideOverlay.nextButtonKey));
    await pumpTransition(tester);
    expect(find.text('第二步标题'), findsOneWidget);
    expect(find.text('2 / 2'), findsOneWidget);

    // 回退到第一步
    await tester.tap(find.byKey(CuGuideOverlay.prevButtonKey));
    await pumpTransition(tester);
    expect(find.text('第一步标题'), findsOneWidget);

    // 再次前进并完成
    await tester.tap(find.byKey(CuGuideOverlay.nextButtonKey));
    await pumpTransition(tester);
    await tester.tap(find.byKey(CuGuideOverlay.nextButtonKey));
    await pumpTransition(tester);

    expect(controller.isActive, isFalse);
    expect(finishReason, CuGuideFinishReason.completed);
    expect(find.byKey(CuGuideOverlay.cardKey), findsNothing);
  });

  testWidgets('导览步点暗罩不误关、拦截底层点击且不触发系统提示音', (tester) async {
    useFixedScreen(tester);
    final controller = CuGuideController();
    addTearDown(controller.dispose);
    var backgroundTapped = false;
    final sounds = <Object?>[];

    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemSound.play') {
          sounds.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    await tester.pumpWidget(
      wrapApp(
        controller: controller,
        body: Stack(
          children: [
            Positioned(
              left: 48,
              top: 48,
              child: CuGuideTarget(
                id: 'observe.btn',
                child: CuButton(
                  label: '高亮按钮',
                  icon: Icons.star_outline_rounded,
                  onTap: () => backgroundTapped = true,
                ),
              ),
            ),
            Positioned(
              right: 48,
              top: 48,
              child: CuButton(
                label: '外部按钮',
                icon: Icons.block_rounded,
                onTap: () => backgroundTapped = true,
              ),
            ),
          ],
        ),
      ),
    );

    controller.start(
      const CuGuideFlow(
        id: 'test.barrier',
        steps: [
          CuGuideStep(
            title: '只看不可点',
            description: '导览模式下点击目标和外部都应被屏障拦截',
            targetIds: ['observe.btn'],
          ),
        ],
      ),
    );
    await pumpTransition(tester);

    await tester.tapAt(const Offset(800, 70));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(tester.getCenter(find.text('高亮按钮')));
    await tester.pump(const Duration(milliseconds: 100));

    expect(backgroundTapped, isFalse);
    expect(controller.isActive, isTrue);
    expect(sounds, isEmpty);
  });

  testWidgets('实操穿透步放行洞内真实点击并借 notifyAction 自动推进，洞外仍拦截', (
    tester,
  ) async {
    useFixedScreen(tester);
    final controller = CuGuideController();
    addTearDown(controller.dispose);
    var targetHits = 0;
    var outsideHits = 0;

    await tester.pumpWidget(
      wrapApp(
        controller: controller,
        body: Stack(
          children: [
            Positioned(
              left: 48,
              top: 48,
              child: CuGuideTarget(
                id: 'interactive.btn',
                child: CuButton(
                  label: '点我推进',
                  icon: Icons.touch_app_rounded,
                  onTap: () {
                    targetHits++;
                    controller.notifyAction('interactive.tapped');
                  },
                ),
              ),
            ),
            Positioned(
              right: 48,
              bottom: 48,
              child: CuButton(
                label: '洞外按钮',
                icon: Icons.close_rounded,
                onTap: () => outsideHits++,
              ),
            ),
          ],
        ),
      ),
    );

    controller.start(
      const CuGuideFlow(
        id: 'test.interactive',
        steps: [
          CuGuideStep(
            title: '请点击高亮按钮',
            description: '洞内点击应透传到底层按钮',
            targetIds: ['interactive.btn'],
            allowTargetInteraction: true,
            completeActionId: 'interactive.tapped',
          ),
          CuGuideStep(title: '推进成功', description: '已自动进入第二步'),
        ],
      ),
    );
    await pumpTransition(tester);

    // 洞外按钮仍被拦截
    await tester.tapAt(tester.getCenter(find.text('洞外按钮')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(outsideHits, 0);

    // 洞内按钮穿透命中并触发下一步
    await tester.tap(find.text('点我推进'));
    await pumpTransition(tester);
    expect(targetHits, 1);
    expect(find.text('推进成功'), findsOneWidget);
  });

  testWidgets('无暗罩自由操作步放行全屏交互并展示浮标条', (tester) async {
    useFixedScreen(tester);
    final controller = CuGuideController();
    addTearDown(controller.dispose);
    var freeHits = 0;

    await tester.pumpWidget(
      wrapApp(
        controller: controller,
        body: Stack(
          children: [
            Positioned(
              left: 48,
              top: 48,
              child: CuGuideTarget(
                id: 'soft.area',
                child: const SizedBox(width: 120, height: 48),
              ),
            ),
            Positioned(
              right: 48,
              bottom: 48,
              child: CuButton(
                label: '任意按钮',
                icon: Icons.add_rounded,
                onTap: () => freeHits++,
              ),
            ),
          ],
        ),
      ),
    );

    controller.start(
      const CuGuideFlow(
        id: 'test.soft',
        steps: [
          CuGuideStep(
            title: '自由挑选版本',
            description: '页面保持完全可交互',
            targetIds: ['soft.area'],
            softFollow: true,
          ),
        ],
      ),
    );
    await pumpTransition(tester);

    expect(find.byKey(CuGuideOverlay.softBarKey), findsOneWidget);
    expect(find.byKey(CuGuideOverlay.cardKey), findsNothing);

    await tester.tap(find.text('任意按钮'));
    await tester.pump();
    expect(freeHits, 1);
  });

  testWidgets('多候选锚点自动回退与目标缺失时优雅居中降级', (tester) async {
    useFixedScreen(tester, size: const Size(360, 720));
    final controller = CuGuideController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      wrapApp(
        controller: controller,
        body: Stack(
          children: [
            Positioned(
              left: 24,
              bottom: 24,
              child: CuGuideTarget(
                id: 'portrait.nav',
                child: const SizedBox(width: 312, height: 56),
              ),
            ),
          ],
        ),
      ),
    );

    controller.start(
      const CuGuideFlow(
        id: 'test.fallback',
        steps: [
          CuGuideStep(
            title: '竖屏自动命中候选二',
            description: '横屏侧栏未挂载时自动命中底部浮岛',
            targetIds: ['desktop.nav', 'portrait.nav'],
          ),
          CuGuideStep(
            title: '无可见目标居中展示',
            description: '所有候选锚点都不存在时退化为居中卡',
            targetIds: ['missing.one', 'missing.two'],
          ),
        ],
      ),
    );
    await pumpTransition(tester);

    // 竖屏底部有目标，气泡应落在该目标上方
    final firstCard = tester.getRect(find.byKey(CuGuideOverlay.cardKey));
    expect(firstCard.bottom, lessThan(720 - 24 - 56));

    // 第二步无目标，退化居中且不越界
    await tester.tap(find.byKey(CuGuideOverlay.nextButtonKey));
    await pumpTransition(tester);

    final centeredCard = tester.getRect(find.byKey(CuGuideOverlay.cardKey));
    expect((centeredCard.center.dx - 180).abs(), lessThan(2));
    expect((centeredCard.center.dy - 360).abs(), lessThan(2));
  });

  testWidgets('skipIf 动态跳步、键盘控制与 Esc 中途跳过返回 dismissed', (tester) async {
    useFixedScreen(tester);
    final controller = CuGuideController();
    addTearDown(controller.dispose);
    CuGuideFinishReason? finishReason;

    await tester.pumpWidget(
      wrapApp(controller: controller, body: const SizedBox.expand()),
    );

    controller.start(
      CuGuideFlow(
        id: 'test.keys',
        onFinished: (reason) => finishReason = reason,
        steps: [
          CuGuideStep(
            title: '应被跳过的登录步',
            description: '已登录时跳过',
            skipIf: () => true,
          ),
          const CuGuideStep(title: '有效第一步', description: '按右键推进'),
          const CuGuideStep(title: '有效第二步', description: '按 Esc 退出'),
        ],
      ),
    );
    await pumpTransition(tester);

    expect(find.text('有效第一步'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await pumpTransition(tester);
    expect(find.text('有效第二步'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await pumpTransition(tester);
    expect(find.text('有效第一步'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await pumpTransition(tester);
    expect(controller.isActive, isFalse);
    expect(finishReason, CuGuideFinishReason.dismissed);
  });

  testWidgets('路由变化保护：进入下一步路由自动推进，切去无关页安全中止', (tester) async {
    final controller = CuGuideController();
    addTearDown(controller.dispose);
    CuGuideFinishReason? finishReason;

    controller.start(
      CuGuideFlow(
        id: 'test.route',
        onFinished: (reason) => finishReason = reason,
        steps: const [
          CuGuideStep(
            title: '主页入口',
            description: '点去联机页',
            requiredRoute: '/',
          ),
          CuGuideStep(
            title: '联机页说明',
            description: '建房或加房',
            requiredRoute: '/online',
          ),
        ],
      ),
    );

    expect(controller.currentStepIndex, 0);

    // 用户亲自点进下一步所在路由 → 自动推进
    controller.onRouteChanged('/online');
    expect(controller.currentStepIndex, 1);
    expect(controller.isActive, isTrue);

    // 切去无关设置页 → 安全中止，不标 completed
    controller.onRouteChanged('/setting');
    expect(controller.isActive, isFalse);
    expect(finishReason, CuGuideFinishReason.aborted);
  });

  testWidgets('滚动容器内的离屏目标会自动滚入视口再定位', (tester) async {
    useFixedScreen(tester, size: const Size(600, 400));
    final controller = CuGuideController();
    addTearDown(controller.dispose);
    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);

    await tester.pumpWidget(
      wrapApp(
        controller: controller,
        body: SingleChildScrollView(
          controller: scrollController,
          child: Column(
            children: [
              const SizedBox(height: 900),
              CuGuideTarget(
                id: 'deep.target',
                child: CuButton(
                  label: '底部深处按钮',
                  icon: Icons.south_rounded,
                  onTap: () {},
                ),
              ),
              const SizedBox(height: 200),
            ],
          ),
        ),
      ),
    );

    expect(scrollController.offset, 0);

    controller.start(
      const CuGuideFlow(
        id: 'test.scroll',
        steps: [
          CuGuideStep(
            title: '自动滚动入屏',
            description: '应把离屏目标滚进视口',
            targetIds: ['deep.target'],
          ),
        ],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(scrollController.offset, greaterThan(400));
    final targetRect = tester.getRect(find.text('底部深处按钮'));
    expect(targetRect.top, greaterThanOrEqualTo(0));
    expect(targetRect.bottom, lessThanOrEqualTo(400));
  });
}
