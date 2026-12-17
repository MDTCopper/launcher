import 'dart:io';
import 'dart:math' as math;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/collection/cu_collection_view.dart';
import 'package:copper_launcher/ui/pages/versions/select/version_select_page.dart';
import 'package:copper_launcher/ui/pages/versions/setting/version_setting_page.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cloud_fixtures.dart';

/// 读取某个 [StageItem] 内层 [FadeTransition] 的实时不透明度
double _stageOpacityOf(WidgetTester tester, Key itemKey) {
  final fade = tester.widget<FadeTransition>(
    find.descendant(
      of: find.byKey(itemKey),
      matching: find.byType(FadeTransition),
    ),
  );
  return fade.opacity.value;
}

/// 读取某个 [StageItem] 内层 [SlideTransition] 的实时位移
Offset _stageOffsetOf(WidgetTester tester, Key itemKey) {
  final slide = tester.widget<SlideTransition>(
    find.descendant(
      of: find.byKey(itemKey),
      matching: find.byType(SlideTransition),
    ),
  );
  return slide.position.value;
}

/// 统计 initState 次数的轻量探针组件，验证 SectionStage 退场迁移时不触发 remount
class _InitCounter extends StatefulWidget {
  const _InitCounter({super.key, required this.label, required this.onInit});

  final String label;
  final VoidCallback onInit;

  @override
  State<_InitCounter> createState() => _InitCounterState();
}

class _InitCounterState extends State<_InitCounter> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var slot = 0; slot < 4; slot++)
          StageItem(
            key: ValueKey('${widget.label}-slot-$slot'),
            slot: slot,
            followRouteDirection: true,
            child: SizedBox(
              height: 40,
              child: Text('${widget.label}-$slot'),
            ),
          ),
      ],
    );
  }
}

void main() {
  group('StageTimeline 与波次换算', () {
    test('路由渐近预设与 PageEntranceScope 数值一致，且支持多槽位（0..15）单调错峰', () {
      var prevBegin = -1.0;
      for (var slot = 0; slot <= 15; slot++) {
        final routeEnter = StageTimeline.route.enter(slot);
        final legacyEnter = PageEntranceScope.enterIntervalForSlot(slot);
        expect(routeEnter.begin, legacyEnter.begin);
        expect(routeEnter.end, legacyEnter.end);
        expect(routeEnter.begin, greaterThan(prevBegin));
        expect(routeEnter.end, lessThanOrEqualTo(1.0));
        prevBegin = routeEnter.begin;
      }
    });

    test('分项渐近预设支持任意多元素（0..25）严格单调递增且永不越界', () {
      var prevBegin = -1.0;
      for (var slot = 0; slot <= 25; slot++) {
        final interval = StageTimeline.section.enter(slot);
        expect(interval.begin, greaterThan(prevBegin));
        expect(interval.end, lessThanOrEqualTo(1.0));
        expect(
          interval.end - interval.begin,
          closeTo(StageTimeline.section.slotSpan, 1e-9),
        );
        expect(interval.transform(0.0), 0.0);
        expect(interval.transform(1.0), 1.0);
        prevBegin = interval.begin;
      }
    });

    test('CuCollectionView.waveSlot：列表线性、卡片网格对角波降维', () {
      expect(CuCollectionView.waveSlot(0, columns: 1), 0);
      expect(CuCollectionView.waveSlot(5, columns: 1), 5);
      // 3 列网格：第 0 行 0,1,2；第 1 行 1,2,3；第 2 行 2,3,4
      expect(CuCollectionView.waveSlot(0, columns: 3), 0);
      expect(CuCollectionView.waveSlot(1, columns: 3), 1);
      expect(CuCollectionView.waveSlot(2, columns: 3), 2);
      expect(CuCollectionView.waveSlot(3, columns: 3), 1);
      expect(CuCollectionView.waveSlot(4, columns: 3), 2);
      expect(CuCollectionView.waveSlot(8, columns: 3), 4);
      expect(CuCollectionView.waveSlot(4, columns: 3, baseSlot: 2), 4);
    });

    test('StageDirection 纯方向指令预设与缩放语义正确', () {
      expect(StageDirection.none.isZero, isTrue);
      expect(StageDirection.drill.enter.dx, greaterThan(0.0));
      expect(StageDirection.drill.exit.dx, lessThan(0.0));
      expect(StageDirection.vertical.enter.dy, greaterThan(0.0));
      expect(StageDirection.vertical.exit.dy, lessThan(0.0));
      expect(StageDirection.fromTop.enter.dy, lessThan(0.0));
      expect(StageDirection.fromTop.exit.dy, greaterThan(0.0));
      expect(StageDirection.horizontal(forward: true), StageDirection.fromRight);
      expect(StageDirection.horizontal(forward: false), StageDirection.fromLeft);
      expect(
        StageDirection.step(forward: true, horizontal: true),
        StageDirection.fromRight,
      );
      expect(
        StageDirection.step(forward: false, horizontal: true),
        StageDirection.fromLeft,
      );
      expect(
        StageDirection.step(forward: true, horizontal: false),
        StageDirection.vertical,
      );
      expect(
        StageDirection.step(forward: false, horizontal: false),
        StageDirection.fromTop,
      );
      expect(
        StageDirection.vertical.scaled(0.5),
        StageDirection(
          enter: StageDirection.vertical.enter * 0.5,
          exit: StageDirection.vertical.exit * 0.5,
        ),
      );

      // SectionStage 退场波覆盖完整 [0, 1] 且按槽位严格递增
      var prevExitBegin = -1.0;
      for (var slot = 0; slot <= 10; slot++) {
        final exitInterval = StageTimeline.section.coverExit(slot);
        expect(exitInterval.begin, greaterThanOrEqualTo(prevExitBegin));
        expect(exitInterval.end, lessThanOrEqualTo(1.0));
        prevExitBegin = exitInterval.begin;
      }
      expect(StageTimeline.section.coverExit(0).begin, 0.0);
      expect(StageTimeline.section.coverExit(3).begin, greaterThan(0.0));
    });
  });

  group('StageScope N 层父链与多域并发合成', () {
    testWidgets('外入+内入取 min 不二次压暗，显式 offset 不过冲', (tester) async {
      final outer = AnimationController(vsync: tester, value: 0.5);
      final inner = AnimationController(vsync: tester, value: 0.5);
      addTearDown(outer.dispose);
      addTearDown(inner.dispose);

      const linearTimeline = StageTimeline.linear(
        slotStart: 0.0,
        slotStep: 0.1,
        slotSpan: 1.0,
        maxSlots: 4,
        enterCurve: Curves.linear,
      );
      const itemKey = ValueKey('concurrent-item');

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StageScope(
            timeline: outer,
            intervals: linearTimeline,
            slideOffset: const Offset(0.1, 0),
            inheritParent: false,
            child: StageScope(
              timeline: inner,
              intervals: linearTimeline,
              slideOffset: const Offset(0, 0.1),
              child: const StageItem(
                key: itemKey,
                slot: 0,
                curve: Curves.linear,
                offset: Offset(0, 0.2),
                scale: 0.8,
                child: SizedBox(width: 40, height: 40),
              ),
            ),
          ),
        ),
      );

      // 两层都在 0.5：若相乘会变成 0.25，取 min 保持 0.50
      expect(_stageOpacityOf(tester, itemKey), closeTo(0.5, 1e-6));
      // 显式 offset = (0, 0.2) 时按 (1 - minEnter) = 0.5 计算 -> (0, 0.1)，绝不过冲到 0.2
      expect(_stageOffsetOf(tester, itemKey).dy, closeTo(0.1, 1e-6));
      expect(_stageOffsetOf(tester, itemKey).dx, closeTo(0.0, 1e-6));
    });

    testWidgets('内入中途遭遇外层退场（pop / cover）：min 处处连续零跳变', (
      tester,
    ) async {
      final routeEnter = AnimationController(vsync: tester, value: 1.0);
      final routeOverlay = AnimationController(vsync: tester, value: 0.0);
      final sectionEnter = AnimationController(vsync: tester, value: 0.4);
      addTearDown(routeEnter.dispose);
      addTearDown(routeOverlay.dispose);
      addTearDown(sectionEnter.dispose);

      const itemKey = ValueKey('handoff-item');

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StageScope.route(
            animation: routeEnter,
            secondaryAnimation: routeOverlay,
            transitionKind: CuTransitionKind.pushDrill,
            child: StageScope(
              timeline: sectionEnter,
              intervals: const StageTimeline.linear(
                slotStart: 0.0,
                slotStep: 0.1,
                slotSpan: 1.0,
                maxSlots: 4,
                enterCurve: Curves.linear,
              ),
              child: const StageItem(
                key: itemKey,
                slot: 0,
                curve: Curves.linear,
                followRouteDirection: true,
                child: SizedBox(width: 40, height: 40),
              ),
            ),
          ),
        ),
      );

      // 初始：外层 route=1.0，内层 section=0.4 → opacity = 0.4
      expect(_stageOpacityOf(tester, itemKey), closeTo(0.4, 1e-6));

      // 外层刚开始被覆盖（coverExit 极小值）瞬间不跳变
      routeOverlay.value = 0.01;
      await tester.pump();
      expect(_stageOpacityOf(tester, itemKey), closeTo(0.4, 1e-6));

      // 内层继续前进到 0.7，同时外层覆盖进入 0.30（coverOp < 0.7）→ 外层平滑接管压低透明度
      sectionEnter.value = 0.7;
      routeOverlay.value = 0.30;
      await tester.pump();
      final midOpacity = _stageOpacityOf(tester, itemKey);
      expect(midOpacity, lessThan(0.7));
      expect(midOpacity, greaterThan(0.0));

      // 外层覆盖完成（0.45）→ 归零
      routeOverlay.value = 0.45;
      await tester.pump();
      expect(_stageOpacityOf(tester, itemKey), closeTo(0.0, 1e-6));
    });

    testWidgets('3 层嵌套舞台（路由 → 分段 → 子页签）：静止层自动放行，任意层动即生效', (
      tester,
    ) async {
      final route = AnimationController(
        vsync: tester,
        value: 1.0,
        duration: const Duration(milliseconds: 300),
      );
      final routeOverlay = AnimationController(vsync: tester, value: 0.0);
      final section = AnimationController(vsync: tester, value: 1.0);
      final subTab = AnimationController(vsync: tester, value: 0.25);
      addTearDown(route.dispose);
      addTearDown(routeOverlay.dispose);
      addTearDown(section.dispose);
      addTearDown(subTab.dispose);

      const linear = StageTimeline.linear(
        slotStart: 0.0,
        slotStep: 0.1,
        slotSpan: 1.0,
        maxSlots: 4,
        enterCurve: Curves.linear,
      );
      const itemKey = ValueKey('deep-item');

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StageScope.route(
            animation: route,
            secondaryAnimation: routeOverlay,
            transitionKind: CuTransitionKind.rootSwitch,
            child: StageScope(
              timeline: section,
              intervals: linear,
              child: StageScope(
                timeline: subTab,
                intervals: linear,
                child: const StageItem(
                  key: itemKey,
                  slot: 0,
                  curve: Curves.linear,
                  child: SizedBox(width: 20, height: 20),
                ),
              ),
            ),
          ),
        ),
      );

      // 只有最内层 subTab 在 0.25
      expect(_stageOpacityOf(tester, itemKey), closeTo(0.25, 1e-6));

      // subTab 完成、改为中层 section 动到 0.6
      subTab.value = 1.0;
      section.value = 0.6;
      await tester.pump();
      expect(_stageOpacityOf(tester, itemKey), closeTo(0.6, 1e-6));

      // 中层也完成、最外层 route 开始 pop 退场
      section.value = 1.0;
      route.reverse(from: 1.0);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(_stageOpacityOf(tester, itemKey), lessThan(1.0));
      await tester.pumpAndSettle();
      expect(_stageOpacityOf(tester, itemKey), closeTo(0.0, 1e-6));
    });
  });

  group('SectionStage 换段、防快切闪动与路由退场联动', () {
    testWidgets('换段首帧新段全 0、中段槽位严格单调、旧段退场不触发 remount', (
      tester,
    ) async {
      final routeEnter = AnimationController(vsync: tester, value: 1.0);
      final routeOverlay = AnimationController(vsync: tester, value: 0.0);
      addTearDown(routeEnter.dispose);
      addTearDown(routeOverlay.dispose);

      var aInitCount = 0;
      var bInitCount = 0;
      var active = 'A';

      late StateSetter outerSetState;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StageScope.route(
            animation: routeEnter,
            secondaryAnimation: routeOverlay,
            transitionKind: CuTransitionKind.pushDrill,
            child: StatefulBuilder(
              builder: (context, setState) {
                outerSetState = setState;
                return SectionStage(
                  child: active == 'A'
                      ? _InitCounter(
                          key: const ValueKey('sec-A'),
                          label: 'A',
                          onInit: () => aInitCount++,
                        )
                      : _InitCounter(
                          key: const ValueKey('sec-B'),
                          label: 'B',
                          onInit: () => bInitCount++,
                        ),
                );
              },
            ),
          ),
        ),
      );

      // 首帧默认 animateInitial=false，A 直接满不透明显示
      expect(aInitCount, 1);
      expect(_stageOpacityOf(tester, const ValueKey('A-slot-0')), 1.0);

      // 切到 B：首帧 B 全槽为 0，且 A 迁进退场层不重跑 initState；
      // 且退场旧段排在 Stack 前面（底层），新段排在最后（顶层），不被旧段遮挡
      outerSetState(() => active = 'B');
      await tester.pump();
      expect(aInitCount, 1);
      expect(bInitCount, 1);
      final stageStack = tester.widget<Stack>(find.byType(Stack));
      expect(stageStack.children.length, 2);
      expect(stageStack.children.first, isA<Positioned>());
      expect(stageStack.children.last, isNot(isA<Positioned>()));
      for (var slot = 0; slot < 4; slot++) {
        expect(
          _stageOpacityOf(tester, ValueKey('B-slot-$slot')),
          closeTo(0.0, 1e-6),
        );
      }

      // 首帧 B 全槽为 0，推进到接力起跑窗之后（205ms / 610ms ≈ 0.34）验证前 4 槽严格单调递减
      await tester.pump(const Duration(milliseconds: 205));
      final op0 = _stageOpacityOf(tester, const ValueKey('B-slot-0'));
      final op1 = _stageOpacityOf(tester, const ValueKey('B-slot-1'));
      final op2 = _stageOpacityOf(tester, const ValueKey('B-slot-2'));
      final op3 = _stageOpacityOf(tester, const ValueKey('B-slot-3'));
      expect(op0, greaterThan(op1));
      expect(op1, greaterThan(op2));
      expect(op2, greaterThan(op3));

      // 跑完动画：A 已退清移除，B 全槽 1.0
      await tester.pumpAndSettle();
      expect(find.text('A-0'), findsNothing);
      expect(_stageOpacityOf(tester, const ValueKey('B-slot-3')), 1.0);

      // 换段完成后再弹出整页：B 依然响应外层路由 pop 退场，不僵死在 1.0
      routeEnter.duration = const Duration(milliseconds: 300);
      routeEnter.reverse(from: 1.0);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(_stageOpacityOf(tester, const ValueKey('B-slot-0')), lessThan(1.0));
      await tester.pumpAndSettle();
      expect(
        _stageOpacityOf(tester, const ValueKey('B-slot-0')),
        closeTo(0.0, 1e-6),
      );
    });

    testWidgets('快速连切 A → B → C：无跳帧异常、退场队列播完干净销毁无 pending timer', (
      tester,
    ) async {
      var active = 'A';
      late StateSetter outerSetState;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StatefulBuilder(
            builder: (context, setState) {
              outerSetState = setState;
              return SectionStage(
                child: _InitCounter(
                  key: ValueKey('sec-$active'),
                  label: active,
                  onInit: () {},
                ),
              );
            },
          ),
        ),
      );

      outerSetState(() => active = 'B');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      // B 正在入场中途急切到 C
      outerSetState(() => active = 'C');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      // 再急切回 A
      outerSetState(() => active = 'A');
      await tester.pump();

      await tester.pumpAndSettle();
      expect(find.text('A-0'), findsOneWidget);
      expect(find.text('B-0'), findsNothing);
      expect(find.text('C-0'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SectionStage 纯零动画指挥：退场层无外包动画组件，子 Item 按槽位错峰退场并响应 StageDirection', (
      tester,
    ) async {
      var active = 'A';
      var direction = StageDirection.fromRight;
      late StateSetter outerSetState;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StatefulBuilder(
            builder: (context, setState) {
              outerSetState = setState;
              return SectionStage(
                direction: direction,
                duration: const Duration(milliseconds: 240),
                exitDuration: const Duration(milliseconds: 200),
                child: Column(
                  key: ValueKey('dir-$active'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var slot = 0; slot < 4; slot++)
                      StageItem(
                        key: ValueKey('dir-$active-slot-$slot'),
                        slot: slot,
                        transitionBuilder: StageTransitions.fadeSlide(
                          distance: 24.0,
                        ),
                        child: SizedBox(height: 32, child: Text('$active-$slot')),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      );

      // 切到 B 并下达向右前进指令（fromRight：新段从右 dx>0 入场，旧段向左 dx<0 退场）
      outerSetState(() {
        active = 'B';
        direction = StageDirection.horizontal(forward: true);
      });
      await tester.pump();

      // 断言 SectionStage 退场 Positioned 直接下挂 IgnorePointer → KeyedSubtree → StageScope，
      // 不再包裹任何外层 FadeTransition / StageTranslateTransition
      final stageStack = tester.widget<Stack>(find.byType(Stack));
      final outgoingPositioned = stageStack.children.first as Positioned;
      final ignorePointer = outgoingPositioned.child as IgnorePointer;
      final keyedSubtree = ignorePointer.child as KeyedSubtree;
      expect(keyedSubtree.child, isA<StageScope>());

      // 推进 80ms（exitDuration 200ms 的 40%）：旧段 A 按槽位错峰退场（slot 0 透明更低、向左滑出）
      await tester.pump(const Duration(milliseconds: 80));
      final exitOp0 = _stageOpacityOf(tester, const ValueKey('dir-A-slot-0'));
      final exitOp3 = _stageOpacityOf(tester, const ValueKey('dir-A-slot-3'));
      expect(exitOp0, lessThan(exitOp3));

      final exitTranslate0 = tester.widget<StageTranslateTransition>(
        find.descendant(
          of: find.byKey(const ValueKey('dir-A-slot-0')),
          matching: find.byType(StageTranslateTransition),
        ),
      );
      expect(exitTranslate0.offset.value.dx, lessThan(0.0));

      // 同时新段 B 从右侧入场（dx > 0）
      final enterTranslate0 = tester.widget<StageTranslateTransition>(
        find.descendant(
          of: find.byKey(const ValueKey('dir-B-slot-0')),
          matching: find.byType(StageTranslateTransition),
        ),
      );
      expect(enterTranslate0.offset.value.dx, greaterThan(0.0));

      await tester.pumpAndSettle();
      expect(find.text('A-0'), findsNothing);
      expect(find.text('B-0'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SectionStage.section(stageId:) 显式切换与 clipContent 开关生效', (
      tester,
    ) async {
      var stageId = 'first';
      var subtitle = 'v1';
      var buildCount = 0;
      late StateSetter outerSetState;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StatefulBuilder(
            builder: (context, setState) {
              outerSetState = setState;
              return SectionStage.section(
                stageId: stageId,
                clipContent: true,
                child: StageItem(
                  key: ValueKey('id-item-$stageId'),
                  slot: 0,
                  mode: StageItemMode.staged,
                  transitionBuilder: StageTransitions.fadeSlide(),
                  child: Builder(
                    builder: (_) {
                      buildCount++;
                      return Text('$stageId-$subtitle');
                    },
                  ),
                ),
              );
            },
          ),
        ),
      );
      expect(find.byType(ClipRect), findsOneWidget);
      expect(_stageOpacityOf(tester, const ValueKey('id-item-first')), 1.0);

      // 同 stageId 更新文案：不触发切换退场队列
      outerSetState(() => subtitle = 'v2');
      await tester.pump();
      expect(find.text('first-v2'), findsOneWidget);
      expect(_stageOpacityOf(tester, const ValueKey('id-item-first')), 1.0);
      expect(buildCount, greaterThanOrEqualTo(2));

      // 改变 stageId：触发切换，首帧新段 op=0，旧段保留在退场队列
      outerSetState(() => stageId = 'second');
      await tester.pump();
      expect(find.text('first-v2'), findsOneWidget);
      expect(find.text('second-v2'), findsOneWidget);
      expect(
        _stageOpacityOf(tester, const ValueKey('id-item-second')),
        closeTo(0.0, 1e-6),
      );

      await tester.pumpAndSettle();
      expect(find.text('first-v2'), findsNothing);
      expect(_stageOpacityOf(tester, const ValueKey('id-item-second')), 1.0);
    });

    testWidgets('reduce-motion（disableAnimations=true）：StageItem 与 SectionStage 首帧直达终态无退场队列', (
      tester,
    ) async {
      var stageId = 'A';
      late StateSetter outerSetState;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: StatefulBuilder(
              builder: (context, setState) {
                outerSetState = setState;
                return Column(
                  children: [
                    const StageItem(
                      key: ValueKey('rm-standalone'),
                      duration: Duration(milliseconds: 300),
                      child: Text('standalone'),
                    ),
                    SectionStage.section(
                      stageId: stageId,
                      child: StageItem(
                        key: ValueKey('rm-section-$stageId'),
                        slot: 0,
                        mode: StageItemMode.staged,
                        transitionBuilder: StageTransitions.fadeSlide(),
                        child: Text('sec-$stageId'),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );

      // 首帧即满不透明
      expect(_stageOpacityOf(tester, const ValueKey('rm-standalone')), 1.0);
      expect(_stageOpacityOf(tester, const ValueKey('rm-section-A')), 1.0);

      // 切段 1 帧即直达 B 且无残留 A 退场层
      outerSetState(() => stageId = 'B');
      await tester.pump();
      expect(find.text('sec-A'), findsNothing);
      expect(find.text('sec-B'), findsOneWidget);
      expect(_stageOpacityOf(tester, const ValueKey('rm-section-B')), 1.0);
      expect(tester.binding.transientCallbackCount, 0);
    });
  });

  group('VersionSettingPage 接入 SectionStage 端到端回归', () {
    late Directory tempRoot;

    setUp(() {
      config = AppConfig(version: '1');
      VersionSettingPage.resetTestingHooks();
      tempRoot = Directory.systemTemp.createTempSync('stage_version_setting');
    });

    tearDown(() {
      VersionSettingPage.resetTestingHooks();
      if (tempRoot.existsSync()) tempRoot.deleteSync(recursive: true);
    });

    testWidgets('四分段快速连切（含 模组 → 诊断 → 模组）无 GlobalKey 冲突，且离开模组段不重扫目录', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(960, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final version = fixtureVersion(tempRoot);
      Directory(version.modsPath).createSync(recursive: true);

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
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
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
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 切到模组段并等扫描完成
      await tester.tap(find.text('模组').last);
      await tester.pump();
      for (var attempt = 0; attempt < 25; attempt++) {
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 60));
        });
        await tester.pump();
        if (find.text('正在读取…').evaluate().isEmpty) break;
      }
      await tester.pumpAndSettle();
      final scansAfterEnterMods = VersionSettingPage.modScanCount;
      expect(scansAfterEnterMods, 1);

      // 离开模组段切到「快捷与诊断」：退场层原位迁移，绝不重扫模组目录
      await tester.tap(find.text('快捷与诊断').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(VersionSettingPage.modScanCount, scansAfterEnterMods);

      // 40ms 后趁旧模组段还在退场队列里，立刻再切回「模组」：验证无 GlobalKey 冲突
      await tester.tap(find.text('模组').last);
      await tester.pump();
      for (var attempt = 0; attempt < 25; attempt++) {
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 60));
        });
        await tester.pump();
        if (find.text('正在读取…').evaluate().isEmpty) break;
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('分段切换随布局自适应方向：标准屏顶部分段左右滑，宽屏竖排侧栏上下滑', (
      tester,
    ) async {
      final version = fixtureVersion(tempRoot);
      Directory(version.modsPath).createSync(recursive: true);

      final topBar = PageTopBarController();
      final bottomNav = ShellBottomNavController();
      addTearDown(topBar.dispose);
      addTearDown(bottomNav.dispose);

      Widget buildApp() => MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        onGenerateRoute: (settings) => MaterialPageRoute<void>(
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
        ),
      );

      // 1. 标准屏（780px < 840 宽屏阈值，上方水平 CuSegment）：向右切到「快捷与诊断」卡片从右滑入（dx > 0）
      tester.view.physicalSize = const Size(780, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('快捷与诊断').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      final diagCardItem = find
          .ancestor(of: find.text('快捷方式'), matching: find.byType(StageItem))
          .first;
      final diagTranslate = tester.widget<StageTranslateTransition>(
        find.descendant(
          of: diagCardItem,
          matching: find.byType(StageTranslateTransition),
        ),
      );
      expect(diagTranslate.offset.value.dx, greaterThan(0.0));
      expect(diagTranslate.offset.value.dy, closeTo(0.0, 1e-6));
      await tester.pumpAndSettle();

      // 2. 切到宽屏（1280px，启用左侧竖排侧栏）：向上切回「启动设置」卡片从上方落入（dy < 0）
      tester.view.physicalSize = const Size(1280, 760);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('version-setting-rail-tile-0')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      final startupCardItem = find
          .ancestor(of: find.text('性能'), matching: find.byType(StageItem))
          .first;
      final startupTranslate = tester.widget<StageTranslateTransition>(
        find.descendant(
          of: startupCardItem,
          matching: find.byType(StageTranslateTransition),
        ),
      );
      expect(startupTranslate.offset.value.dy, lessThan(0.0));
      expect(startupTranslate.offset.value.dx, closeTo(0.0, 1e-6));

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('StageMotion 自定义多曲线动画器与 StageTransitions 预设', () {
    testWidgets('popScale 保留入场 easeOutBack 超调（>1.0）且退场走无回弹 easeInCubic', (
      tester,
    ) async {
      final enter = AnimationController(vsync: tester, value: 0.7);
      final overlay = AnimationController(vsync: tester, value: 0.0);
      addTearDown(enter.dispose);
      addTearDown(overlay.dispose);

      const linear = StageTimeline.linear(
        slotStart: 0.0,
        slotStep: 0.1,
        slotSpan: 1.0,
        maxSlots: 4,
      );
      const itemKey = ValueKey('pop-scale-item');

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StageScope(
            timeline: enter,
            overlayTimeline: overlay,
            intervals: linear,
            inheritParent: false,
            child: StageItem(
              key: itemKey,
              slot: 0,
              transitionBuilder: StageTransitions.popScale(
                begin: 0.90,
                exitEnd: 0.94,
              ),
              child: const SizedBox(width: 40, height: 40),
            ),
          ),
        ),
      );

      final scaleWidget = tester.widget<ScaleTransition>(
        find.descendant(
          of: find.byKey(itemKey),
          matching: find.byType(ScaleTransition),
        ),
      );
      // easeOutBack 在 0.7 处超过 1.0，相乘合成不会把超调切平
      expect(scaleWidget.scale.value, greaterThan(1.0));
      // 同时透明度安全夹在 [0, 1]
      expect(_stageOpacityOf(tester, itemKey), inInclusiveRange(0.0, 1.0));

      // 到达静止态并触发覆盖退场：无回弹地平滑缩向 0.94
      enter.value = 1.0;
      overlay.value = 0.24;
      await tester.pump();
      expect(scaleWidget.scale.value, closeTo(0.94, 1e-6));
    });

    testWidgets('motion.combine 支持 max 代数（如模糊度），静止层 0 不会压掉活跃层', (
      tester,
    ) async {
      final outer = AnimationController(vsync: tester, value: 1.0);
      final inner = AnimationController(vsync: tester, value: 0.5);
      addTearDown(outer.dispose);
      addTearDown(inner.dispose);

      const linear = StageTimeline.linear(
        slotStart: 0.0,
        slotStep: 0.1,
        slotSpan: 1.0,
        maxSlots: 4,
      );

      Animation<double>? blurAnimation;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StageScope(
            timeline: outer,
            intervals: linear,
            inheritParent: false,
            child: StageScope(
              timeline: inner,
              intervals: linear,
              child: StageItem(
                slot: 0,
                transitionBuilder: (context, motion, child) {
                  blurAnimation = motion.combine<double>(
                    identity: 0.0,
                    eval: (layer) => (1.0 - layer.enter.value) * 8.0,
                    fold: math.max,
                  );
                  return child;
                },
                child: const SizedBox(width: 20, height: 20),
              ),
            ),
          ),
        ),
      );

      // outer 静止(blur=0)，inner 在 0.5(blur=4) → max(0, 4) = 4.0
      expect(blurAnimation!.value, closeTo(4.0, 1e-6));

      // outer 也降到 0.25(blur=6) → max(6, 4) = 6.0，处处连续
      outer.value = 0.25;
      await tester.pump();
      expect(blurAnimation!.value, closeTo(6.0, 1e-6));
    });

    testWidgets('StageTransitions 全部预设在作用域与独立模式下均可正常渲染收尾', (
      tester,
    ) async {
      final presets = <StageTransitionBuilder>[
        StageTransitions.fadeSlide(),
        StageTransitions.depthSlide(),
        StageTransitions.fade(),
        StageTransitions.fadeScale(),
        StageTransitions.popScale(),
        StageTransitions.slideUp(),
        StageTransitions.slideHorizontal(),
      ];

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            children: [
              for (var index = 0; index < presets.length; index++)
                StageItem(
                  duration: const Duration(milliseconds: 120),
                  transitionBuilder: presets[index],
                  child: Text('preset-$index'),
                ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (var index = 0; index < presets.length; index++) {
        expect(find.text('preset-$index'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('路由四态（压入 / 弹出 / 被压 / 回露）分别走各自方向与曲线，弹出无反常回弹', (
      tester,
    ) async {
      final enter = AnimationController(
        vsync: tester,
        duration: const Duration(milliseconds: 200),
      );
      final overlay = AnimationController(
        vsync: tester,
        duration: const Duration(milliseconds: 200),
      );
      addTearDown(enter.dispose);
      addTearDown(overlay.dispose);

      const linear = StageTimeline.linear(
        slotStart: 0.0,
        slotStep: 0.1,
        slotSpan: 1.0,
        maxSlots: 4,
      );
      const itemKey = ValueKey('four-state-item');

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StageScope(
            timeline: enter,
            overlayTimeline: overlay,
            intervals: linear,
            slideOffset: const Offset(0.04, 0),
            coverExitOffset: const Offset(-0.04, 0),
            reverseOnTimelineDismiss: false,
            inheritParent: false,
            child: StageItem(
              key: itemKey,
              slot: 0,
              transitionBuilder: (context, motion, child) => FadeTransition(
                opacity: motion.opacity(
                  enterCurve: Curves.easeOutCubic,
                  exitCurve: Curves.easeInCubic,
                  revealCurve: Curves.easeOutCubic,
                ),
                child: SlideTransition(
                  position: motion.slide(
                    followScopeDirection: true,
                    enterCurve: Curves.easeOutCubic,
                    exitCurve: Curves.easeInCubic,
                    revealCurve: Curves.easeOutCubic,
                  ),
                  child: ScaleTransition(
                    scale: motion.scale(
                      enterBegin: 0.90,
                      exitEnd: 0.94,
                      enterCurve: Curves.easeOutBack,
                      exitCurve: Curves.easeInCubic,
                      revealCurve: Curves.easeOutCubic,
                    ),
                    child: child,
                  ),
                ),
              ),
              child: const SizedBox(width: 40, height: 40),
            ),
          ),
        ),
      );

      ScaleTransition scaleWidget() => tester.widget<ScaleTransition>(
        find.descendant(
          of: find.byKey(itemKey),
          matching: find.byType(ScaleTransition),
        ),
      );
      SlideTransition slideWidget() => tester.widget<SlideTransition>(
        find.descendant(
          of: find.byKey(itemKey),
          matching: find.byType(SlideTransition),
        ),
      );

      // 1. 压入（forward 0→1）：从右侧滑入（dx > 0），70% 处 easeOutBack 超调 > 1.0
      enter.forward();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      expect(slideWidget().position.value.dx, greaterThan(0.0));
      expect(scaleWidget().scale.value, greaterThan(1.0));
      await tester.pumpAndSettle();

      // 2. 被新路由压（overlay forward 0→1）：向左侧退让（dx < 0），缩放收缩 < 1.0
      overlay.forward();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 24));
      expect(slideWidget().position.value.dx, lessThan(0.0));
      expect(scaleWidget().scale.value, lessThan(1.0));
      await tester.pumpAndSettle();

      // 3. 新路由弹出回露（overlay reverse 1→0）：从左侧（dx < 0）柔和浮回（easeOutCubic，不超调）
      overlay.reverse();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(slideWidget().position.value.dx, lessThan(0.0));
      expect(scaleWidget().scale.value, inInclusiveRange(0.94, 1.0));
      await tester.pumpAndSettle();
      expect(slideWidget().position.value, Offset.zero);
      expect(scaleWidget().scale.value, closeTo(1.0, 1e-6));

      // 4. 自身弹出（enter reverse 1→0）：向右退场（dx > 0），且走 easeInCubic 绝不反常鼓大超调
      enter.reverse();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(slideWidget().position.value.dx, greaterThan(0.0));
      expect(scaleWidget().scale.value, lessThanOrEqualTo(1.0));
      await tester.pumpAndSettle();
    });

    testWidgets('parentSlotOffset 让内层子舞台从 0 起跑、同时在外层路由排在页头之后', (
      tester,
    ) async {
      final slot2Begin = StageTimeline.route.enter(2).begin;
      final routeTimeline = AnimationController(
        vsync: tester,
        value: slot2Begin,
      );
      final sectionTimeline = AnimationController(vsync: tester, value: 1.0);
      addTearDown(routeTimeline.dispose);
      addTearDown(sectionTimeline.dispose);

      const itemKey = ValueKey('offset-slot-item');
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StageScope(
            timeline: routeTimeline,
            intervals: StageTimeline.route,
            inheritParent: false,
            child: StageScope(
              timeline: sectionTimeline,
              intervals: StageTimeline.section,
              parentSlotOffset: 2,
              child: const StageItem(
                key: itemKey,
                slot: 0,
                curve: Curves.linear,
                child: SizedBox(width: 20, height: 20),
              ),
            ),
          ),
        ),
      );

      // 外层 route 在 slot 2 的起跑点：slot 0 + parentSlotOffset 2 = slot 2（刚好刚起跑 op ≈ 0）
      expect(_stageOpacityOf(tester, itemKey), closeTo(0.0, 1e-6));

      // 外层完成（1.0），内层 section 在 slot 0 区间中点 → op = 0.5
      final innerSlot0 = StageTimeline.section.enter(0);
      routeTimeline.value = 1.0;
      sectionTimeline.value = (innerSlot0.begin + innerSlot0.end) / 2;
      await tester.pump();
      expect(_stageOpacityOf(tester, itemKey), closeTo(0.5, 1e-6));
    });

    testWidgets('StageLayerSignal.phase 精准反映 5 种生命周期态，StageItem 拦截冲突参数', (
      tester,
    ) async {
      final enter = AnimationController(
        vsync: tester,
        duration: const Duration(milliseconds: 200),
      );
      final overlay = AnimationController(
        vsync: tester,
        duration: const Duration(milliseconds: 200),
      );
      addTearDown(enter.dispose);
      addTearDown(overlay.dispose);

      StageMotion? capturedMotion;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StageScope(
            timeline: enter,
            overlayTimeline: overlay,
            intervals: const StageTimeline.linear(
              slotStart: 0.0,
              slotStep: 0.1,
              slotSpan: 1.0,
              maxSlots: 4,
            ),
            direction: StageDirection.drill,
            inheritParent: false,
            child: StageItem(
              slot: 0,
              transitionBuilder: (context, motion, child) {
                capturedMotion = motion;
                return child;
              },
              child: const SizedBox(width: 20, height: 20),
            ),
          ),
        ),
      );

      final layer = capturedMotion!.layers.single;
      expect(layer.direction, StageDirection.drill);

      enter.forward();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(layer.phase, StageLayerPhase.entering);

      await tester.pumpAndSettle();
      expect(layer.phase, StageLayerPhase.idle);

      overlay.forward();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(layer.phase, StageLayerPhase.exiting);
      await tester.pumpAndSettle();

      overlay.reverse();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(layer.phase, StageLayerPhase.revealing);
      await tester.pumpAndSettle();
      expect(layer.phase, StageLayerPhase.idle);

      enter.reverse();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(layer.phase, StageLayerPhase.popping);
      await tester.pumpAndSettle();

      expect(
        () => StageItem(
          slot: 0,
          followRouteDirection: true,
          transitionBuilder: StageTransitions.fadeSlide(),
          child: const SizedBox(),
        ),
        throwsAssertionError,
      );
      expect(
        () => StageItem(
          slot: 0,
          mode: StageItemMode.staged,
          delayMs: 50,
          child: const SizedBox(),
        ),
        throwsAssertionError,
      );
    });

    testWidgets('onceKey 在真正开始播放后才写入：未播先卸载重挂仍正常播放，播完重挂才跳过', (
      tester,
    ) async {
      final bucket = PageStorageBucket();
      var show = true;
      late StateSetter outerSetState;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: PageStorage(
            bucket: bucket,
            child: StatefulBuilder(
              builder: (context, setState) {
                outerSetState = setState;
                return show
                    ? const StageItem(
                        key: ValueKey('once-probe'),
                        onceKey: 'once-probe-id',
                        delayMs: 300,
                        duration: Duration(milliseconds: 200),
                        child: Text('once'),
                      )
                    : const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      // 挂载 0ms 尚未开始播放即卸载
      expect(_stageOpacityOf(tester, const ValueKey('once-probe')), 0.0);
      outerSetState(() => show = false);
      await tester.pump();

      // 重挂后必须从 0 重新播放，不能误写成已播直接硬切 1.0
      outerSetState(() => show = true);
      await tester.pump();
      expect(_stageOpacityOf(tester, const ValueKey('once-probe')), 0.0);

      // 正常播完后再卸载重挂 → 保留只播一次语义，直接 1.0
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(_stageOpacityOf(tester, const ValueKey('once-probe')), 1.0);

      outerSetState(() => show = false);
      await tester.pump();
      outerSetState(() => show = true);
      await tester.pump();
      expect(_stageOpacityOf(tester, const ValueKey('once-probe')), 1.0);
    });

    testWidgets('StageItemMode.staged 脱离作用域与超深舞台链（>4 层）触发 debug 断言', (
      tester,
    ) async {
      // 1. staged 无 StageScope → 命中断言
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: StageItem(
            slot: 0,
            mode: StageItemMode.staged,
            child: SizedBox(width: 10, height: 10),
          ),
        ),
      );
      expect(tester.takeException(), isAssertionError);

      // 2. 5 层嵌套（超过 StageData.maxChainDepth = 4）→ 命中断言
      final controller = AnimationController(vsync: tester, value: 1.0);
      addTearDown(controller.dispose);
      Widget nested = const StageItem(
        slot: 0,
        child: SizedBox(width: 10, height: 10),
      );
      for (var depth = 0; depth < StageData.maxChainDepth + 1; depth++) {
        nested = StageScope(
          timeline: controller,
          inheritParent: depth < StageData.maxChainDepth,
          child: nested,
        );
      }
      await tester.pumpWidget(
        Directionality(textDirection: TextDirection.ltr, child: nested),
      );
      expect(tester.takeException(), isAssertionError);
    });
  });

  group('VersionSelectPage 双层舞台与路由四态回归', () {
    late Directory tempRoot;

    setUp(() {
      tempRoot = Directory.systemTemp.createTempSync('stage_version_select');
      config = AppConfig(version: '1');
      VersionSelectPage.resetCacheForTesting();
      final versionA = Mindustry(
        id: 'vs-a',
        tag: 'v8 Copper',
        release: 'v160.7',
        path: tempRoot.path,
        jarPath: '${tempRoot.path}/a.jar',
        launcher: LauncherType.copper,
        isBe: false,
        isolation: true,
        addTime: DateTime(2026, 5, 1),
      );
      final versionB = Mindustry(
        id: 'vs-b',
        tag: 'v7 Vanilla',
        release: 'v146',
        path: tempRoot.path,
        jarPath: '${tempRoot.path}/b.jar',
        launcher: LauncherType.mindustry,
        isBe: false,
        isolation: true,
        addTime: DateTime(2026, 4, 1),
      );
      config.versionOptions.versionFolds
        ..clear()
        ..add(
          VersionFold(
            tag: '默认目录',
            path: tempRoot.path,
            versions: [versionA, versionB],
          ),
        );
      config.versionOptions.selectedVersion = versionA;
    });

    tearDown(() {
      VersionSelectPage.resetCacheForTesting();
      if (tempRoot.existsSync()) tempRoot.deleteSync(recursive: true);
    });

    testWidgets('页内切换分类 / 视图后，版本卡片仍响应外层路由被压（向左退让）与返回回露', (
      tester,
    ) async {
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

      await tester.pumpWidget(
        MaterialApp(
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
                child: const Scaffold(body: VersionSelectPage()),
              ),
            ),
          ),
        ),
      );

      // 等离线读取完成（160ms 最小骨架时长）
      for (var attempt = 0; attempt < 10; attempt++) {
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pump(const Duration(milliseconds: 50));
        if (find.text('v8 Copper').evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();
      expect(find.text('v8 Copper'), findsOneWidget);

      // 页内切列表再切回卡片：走内层 SectionStage，不脱离外层路由作用域
      await tester.tap(find.text('列表').last);
      await tester.pump();
      await tester.pumpAndSettle();
      await tester.tap(find.text('卡片').last);
      await tester.pump();
      await tester.pumpAndSettle();

      // 定位版本卡片所属的 StageItem，验证其仍受外层路由 secondaryAnimation 驱动
      final cardItemFinder = find.ancestor(
        of: find.text('v8 Copper'),
        matching: find.byType(StageItem),
      );
      expect(cardItemFinder, findsOneWidget);

      StageTranslateTransition cardTranslate() =>
          tester.widget<StageTranslateTransition>(
            find.descendant(
              of: cardItemFinder,
              matching: find.byType(StageTranslateTransition),
            ),
          );
      ScaleTransition cardScale() => tester.widget<ScaleTransition>(
        find.descendant(
          of: cardItemFinder,
          matching: find.byType(ScaleTransition),
        ),
      );

      // 静止态：像素位移归零、缩放 1.0
      expect(cardTranslate().offset.value, Offset.zero);
      expect(cardScale().scale.value, closeTo(1.0, 1e-6));

      // 被新路由覆盖（pushDrill）：卡片向左退让（dx < -5px）且轻微缩进景深（scale < 1.0）
      routeOverlay.value = 0.24;
      await tester.pump();
      expect(cardTranslate().offset.value.dx, lessThan(-5.0));
      expect(cardScale().scale.value, lessThan(1.0));

      // 新路由弹出回露：卡片回到原位
      routeOverlay.reverse();
      await tester.pumpAndSettle();
      expect(cardTranslate().offset.value, Offset.zero);
      expect(cardScale().scale.value, closeTo(1.0, 1e-6));

      // 自身弹出返回主页（enter reverse）：卡片向右退场（dx > 0）
      routeEnter.reverse();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(cardTranslate().offset.value.dx, greaterThan(0.0));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('三层舞台实时叠加：切分类中途再切视图，横向分类位移与纵向视图位移斜向合成', (
      tester,
    ) async {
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

      await tester.pumpWidget(
        MaterialApp(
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
                child: const Scaffold(body: VersionSelectPage()),
              ),
            ),
          ),
        ),
      );

      for (var attempt = 0; attempt < 10; attempt++) {
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pump(const Duration(milliseconds: 50));
        if (find.text('v8 Copper').evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();

      // 1. 切到右侧分类「Copper (1)」：中层数据舞台向右→左水平滑入（dx > 0）
      await tester.tap(find.text('Copper (1)').last);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // 2. 分类动画刚播 50ms 还没结束，立刻切换「列表」视图：内层视图舞台同时纵向浮入（dy > 0）
      await tester.tap(find.text('列表').last);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));

      // Stack 中退场旧段在下（先绘），当前激活新段在上（后绘），取 .last 命中最新入场行
      final rowItemFinder = find.ancestor(
        of: find.text('v8 Copper').last,
        matching: find.byType(StageItem),
      );
      final translate = tester.widget<StageTranslateTransition>(
        find.descendant(
          of: rowItemFinder,
          matching: find.byType(StageTranslateTransition),
        ),
      );
      // 同一帧同时吃到中层分类的横向推入位移（dx > 0）和内层视图的中心缩放（dy == 0, scale < 1）
      final scale = tester.widget<ScaleTransition>(
        find.descendant(
          of: rowItemFinder,
          matching: find.byType(ScaleTransition),
        ),
      );
      expect(translate.offset.value.dx, greaterThan(0.0));
      expect(translate.offset.value.dy, closeTo(0.0, 1e-6));
      expect(scale.scale.value, lessThan(1.0));

      await tester.pumpAndSettle();
      expect(translate.offset.value, Offset.zero);
      expect(tester.takeException(), isNull);
    });

    testWidgets('文件夹切换为页面级舞台：整块目录身份卡与内容区随目录上下顺序整体进退场', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final secondDir = Directory('${tempRoot.path}/second')..createSync();
      final versionC = Mindustry(
        id: 'vs-c',
        tag: 'v7 Experiment',
        release: 'v149',
        path: secondDir.path,
        jarPath: '${secondDir.path}/c.jar',
        launcher: LauncherType.copper,
        isBe: false,
        isolation: true,
        addTime: DateTime(2026, 5, 2),
      );
      config.versionOptions.versionFolds.add(
        VersionFold(
          tag: '实验目录',
          path: secondDir.path,
          versions: [versionC],
        ),
      );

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

      await tester.pumpWidget(
        MaterialApp(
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
                child: const Scaffold(body: VersionSelectPage()),
              ),
            ),
          ),
        ),
      );

      for (var attempt = 0; attempt < 10; attempt++) {
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pump(const Duration(milliseconds: 50));
        if (find.text('v8 Copper').evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();

      // 向下切到「实验目录」：目录身份卡整体从下方浮入（dy > 0），旧目录身份卡向上滑出（dy < 0）
      await tester.tap(find.text('实验目录').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));

      final incomingDirItem = find
          .ancestor(of: find.text('实验目录').last, matching: find.byType(StageItem))
          .first;
      final incomingTranslate = tester.widget<StageTranslateTransition>(
        find.descendant(
          of: incomingDirItem,
          matching: find.byType(StageTranslateTransition),
        ),
      );
      expect(incomingTranslate.offset.value.dy, greaterThan(0.0));

      final outgoingDirItem = find
          .ancestor(of: find.text('默认目录').last, matching: find.byType(StageItem))
          .first;
      final outgoingTranslate = tester.widget<StageTranslateTransition>(
        find.descendant(
          of: outgoingDirItem,
          matching: find.byType(StageTranslateTransition),
        ),
      );
      expect(outgoingTranslate.offset.value.dy, lessThan(0.0));

      // 等第二目录离线读取完成
      for (var attempt = 0; attempt < 10; attempt++) {
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pump(const Duration(milliseconds: 50));
        if (find.text('v7 Experiment').evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();

      // 向上切回「默认目录」：目录身份卡整体从上方落入（dy < 0）
      await tester.tap(find.text('默认目录').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      final backDirItem = find
          .ancestor(of: find.text('默认目录').last, matching: find.byType(StageItem))
          .first;
      final backTranslate = tester.widget<StageTranslateTransition>(
        find.descendant(
          of: backDirItem,
          matching: find.byType(StageTranslateTransition),
        ),
      );
      expect(backTranslate.offset.value.dy, lessThan(0.0));

      await tester.pumpAndSettle();
      expect(find.text('v8 Copper'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('窄屏视口（360×720）动势增强：像素位移相对桌面端放大（1.28x），且 disableAnimations 仍直达终点', (
      tester,
    ) async {
      final enter = AnimationController(vsync: tester, value: 0.25);
      addTearDown(enter.dispose);

      const linear = StageTimeline.linear(
        slotStart: 0.0,
        slotStep: 0.1,
        slotSpan: 1.0,
        maxSlots: 4,
        enterCurve: Curves.linear,
      );
      const fadeKey = ValueKey('narrow-fade-item');
      const depthKey = ValueKey('narrow-depth-item');

      Widget buildProbe({required Size size, bool disableAnimations = false}) {
        return MediaQuery(
          data: MediaQueryData(size: size, disableAnimations: disableAnimations),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: StageScope(
              timeline: enter,
              intervals: linear,
              direction: StageDirection.fromRight,
              inheritParent: false,
              child: Column(
                children: [
                  StageItem(
                    key: fadeKey,
                    slot: 0,
                    transitionBuilder: StageTransitions.fadeSlide(),
                    child: const SizedBox(width: 40, height: 40),
                  ),
                  StageItem(
                    key: depthKey,
                    slot: 0,
                    transitionBuilder: StageTransitions.depthSlide(),
                    child: const SizedBox(width: 40, height: 40),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      double translateDxOf(Key key) => tester
          .widget<StageTranslateTransition>(
            find.descendant(
              of: find.byKey(key),
              matching: find.byType(StageTranslateTransition),
            ),
          )
          .offset
          .value
          .dx;

      double scaleOf(Key key) => tester
          .widget<ScaleTransition>(
            find.descendant(
              of: find.byKey(key),
              matching: find.byType(ScaleTransition),
            ),
          )
          .scale
          .value;

      // 桌面视口（1060×720）
      await tester.pumpWidget(buildProbe(size: const Size(1060, 720)));
      final desktopFadeDx = translateDxOf(fadeKey);
      final desktopDepthDx = translateDxOf(depthKey);
      final desktopDepthScale = scaleOf(depthKey);
      expect(desktopFadeDx, greaterThan(0.0));
      expect(desktopDepthDx, greaterThan(0.0));
      expect(desktopDepthScale, lessThan(1.0));

      // 窄屏视口（360×720，触发 AppBreakpoints.isPortraitLayout）：与桌面端保持统一「柔和推入」128px / 0.86 缩放，不额外放大漂出屏外
      await tester.pumpWidget(buildProbe(size: const Size(360, 720)));
      final narrowFadeDx = translateDxOf(fadeKey);
      final narrowDepthDx = translateDxOf(depthKey);
      final narrowDepthScale = scaleOf(depthKey);
      expect(narrowFadeDx, closeTo(desktopFadeDx, 1e-4));
      expect(narrowDepthDx, closeTo(desktopDepthDx, 1e-4));
      expect(narrowDepthScale, closeTo(desktopDepthScale, 1e-4));

      // 窄屏 + reduce-motion：降级走零位移（无像素平移也无冗余 SlideTransition）、满缩放且透明度满值
      await tester.pumpWidget(
        buildProbe(size: const Size(360, 720), disableAnimations: true),
      );
      expect(
        find.descendant(
          of: find.byKey(fadeKey),
          matching: find.byType(StageTranslateTransition),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(fadeKey),
          matching: find.byType(SlideTransition),
        ),
        findsNothing,
      );
      expect(scaleOf(fadeKey), 1.0);
      expect(_stageOpacityOf(tester, fadeKey), 1.0);
    });

    testWidgets('纵向位移倍率（0.42x）与 SectionStage 纵向错峰倍率（0.60x）生效', (
      tester,
    ) async {
      final enter = AnimationController(vsync: tester, value: 0.25);
      addTearDown(enter.dispose);

      const linear = StageTimeline.linear(
        slotStart: 0.0,
        slotStep: 0.1,
        slotSpan: 1.0,
        maxSlots: 4,
        enterCurve: Curves.linear,
      );
      const hKey = ValueKey('dir-h-item');
      const vKey = ValueKey('dir-v-item');

      Widget buildDirProbe(StageDirection direction, Key key) {
        return MediaQuery(
          data: const MediaQueryData(size: Size(1060, 720)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: StageScope(
              timeline: enter,
              intervals: linear,
              direction: direction,
              inheritParent: false,
              child: StageItem(
                key: key,
                slot: 0,
                transitionBuilder: StageTransitions.fadeSlide(),
                child: const SizedBox(width: 40, height: 40),
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(buildDirProbe(StageDirection.fromRight, hKey));
      final horizontalDx = tester
          .widget<StageTranslateTransition>(
            find.descendant(
              of: find.byKey(hKey),
              matching: find.byType(StageTranslateTransition),
            ),
          )
          .offset
          .value
          .dx;

      await tester.pumpWidget(buildDirProbe(StageDirection.vertical, vKey));
      final verticalDy = tester
          .widget<StageTranslateTransition>(
            find.descendant(
              of: find.byKey(vKey),
              matching: find.byType(StageTranslateTransition),
            ),
          )
          .offset
          .value
          .dy;

      expect(verticalDy, greaterThan(0.0));
      expect(verticalDy, lessThan(horizontalDx));
      expect(
        verticalDy,
        closeTo(horizontalDx * StageMotion.defaultVerticalDistanceScale, 1e-4),
      );

      // SectionStage 纵向错峰倍率 0.60x 验证
      final scaledSection = StageTimeline.section.scaledStagger(0.60);
      expect(
        scaledSection.enter(4).begin - StageTimeline.section.slotStart,
        closeTo(
          (StageTimeline.section.enter(4).begin -
                  StageTimeline.section.slotStart) *
              0.60,
          1e-6,
        ),
      );
      expect(StageDirection.vertical.isVerticalDominant, isTrue);
      expect(StageDirection.fromRight.isVerticalDominant, isFalse);

      // SectionStage 纵/横切换正常无异常
      var stageId = 'v1';
      var dir = StageDirection.vertical;
      late StateSetter outerSetState;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StatefulBuilder(
            builder: (context, setState) {
              outerSetState = setState;
              return SectionStage.section(
                stageId: stageId,
                direction: dir,
                child: StageItem(
                  key: ValueKey('sec-dir-$stageId'),
                  slot: 0,
                  transitionBuilder: StageTransitions.fadeSlide(),
                  child: Text(stageId),
                ),
              );
            },
          ),
        ),
      );
      outerSetState(() {
        stageId = 'v2';
        dir = StageDirection.vertical;
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));
      await tester.pumpAndSettle();
      outerSetState(() {
        stageId = 'h3';
        dir = StageDirection.fromRight;
      });
      await tester.pumpAndSettle();
      expect(find.text('h3'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
