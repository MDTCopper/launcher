import 'package:copper_launcher/ui/components/scroll/desktop_scroll_view.dart';
import 'package:copper_launcher/ui/components/scroll/nested_scroll_handoff.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NestedScrollHandoff（触屏嵌套同轴滚动边界接力）', () {
    testWidgets('内层滚到底部后继续向上拖会接力滚动外层，反向回顶后再向下拖可回滚外层', (
      tester,
    ) async {
      final outerController = ScrollController();
      final innerController = ScrollController();
      addTearDown(() {
        outerController.dispose();
        innerController.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 500,
              child: ListView(
                controller: outerController,
                physics: const ClampingScrollPhysics(),
                children: [
                  const SizedBox(height: 120),
                  SizedBox(
                    key: const Key('inner_box'),
                    height: 200,
                    child: NestedScrollHandoff(
                      scrollDirection: Axis.vertical,
                      child: SingleChildScrollView(
                        controller: innerController,
                        physics: const ClampingScrollPhysics(),
                        child: const SizedBox(height: 360),
                      ),
                    ),
                  ),
                  const SizedBox(height: 600),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(innerController.position.maxScrollExtent, 160);
      expect(outerController.position.maxScrollExtent, greaterThan(200));

      final innerCenter = tester.getCenter(find.byKey(const Key('inner_box')));

      // 1. 在内层区域一口气向上拖 320px：前 160px 滚完内层，剩余位移接力滚外层
      final gesture1 = await tester.startGesture(innerCenter);
      for (var i = 0; i < 16; i++) {
        await gesture1.moveBy(const Offset(0, -20));
        await tester.pump();
      }
      await gesture1.up();
      await tester.pumpAndSettle();

      expect(innerController.offset, closeTo(160, 1.0));
      expect(outerController.offset, greaterThan(80));
      final outerAfterFirstDrag = outerController.offset;

      // 2. 内层已在底部，再起一次新拖动继续向上拖：外层继续往下滚
      final innerCenter2 = tester.getCenter(find.byKey(const Key('inner_box')));
      final gesture2 = await tester.startGesture(innerCenter2);
      for (var i = 0; i < 5; i++) {
        await gesture2.moveBy(const Offset(0, -20));
        await tester.pump();
      }
      await gesture2.up();
      await tester.pumpAndSettle();

      expect(outerController.offset, greaterThan(outerAfterFirstDrag + 40));
      final outerPeak = outerController.offset;

      // 3. 反向向下拖 320px：先滚回内层顶部，剩余位移接力把外层滚回去
      final innerCenter3 = tester.getCenter(find.byKey(const Key('inner_box')));
      final gesture3 = await tester.startGesture(innerCenter3);
      for (var i = 0; i < 16; i++) {
        await gesture3.moveBy(const Offset(0, 20));
        await tester.pump();
      }
      await gesture3.up();
      await tester.pumpAndSettle();

      expect(innerController.offset, closeTo(0, 1.0));
      expect(outerController.offset, lessThan(outerPeak - 60));
    });

    testWidgets('BouncingScrollPhysics 内层越界拖动可接力外层，且外层到顶时不吞掉 OverscrollNotification', (
      tester,
    ) async {
      final outerController = ScrollController();
      final innerController = ScrollController();
      var ancestorOverscrollCount = 0;
      addTearDown(() {
        outerController.dispose();
        innerController.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NotificationListener<OverscrollNotification>(
              onNotification: (_) {
                ancestorOverscrollCount++;
                return false;
              },
              child: SizedBox(
                width: 360,
                height: 500,
                child: ListView(
                  controller: outerController,
                  physics: const ClampingScrollPhysics(),
                  children: [
                    const SizedBox(height: 100),
                    SizedBox(
                      key: const Key('bouncing_inner_box'),
                      height: 200,
                      child: NestedScrollHandoff(
                        scrollDirection: Axis.vertical,
                        child: SingleChildScrollView(
                          controller: innerController,
                          physics: const BouncingScrollPhysics(
                            parent: AlwaysScrollableScrollPhysics(),
                          ),
                          child: const SizedBox(height: 300),
                        ),
                      ),
                    ),
                    const SizedBox(height: 600),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final center = tester.getCenter(find.byKey(const Key('bouncing_inner_box')));
      final dragDown = await tester.startGesture(center);
      for (var i = 0; i < 16; i++) {
        await dragDown.moveBy(const Offset(0, -20));
        await tester.pump();
      }
      await dragDown.up();
      await tester.pumpAndSettle();
      expect(outerController.offset, greaterThan(40));

      // 回滚到内外层都在顶部后继续向下拉，通知应透传到外层监听者（兼容 RefreshIndicator）
      outerController.jumpTo(0);
      innerController.jumpTo(0);
      await tester.pump();
      ancestorOverscrollCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NotificationListener<OverscrollNotification>(
              onNotification: (_) {
                ancestorOverscrollCount++;
                return false;
              },
              child: SizedBox(
                width: 360,
                height: 500,
                child: ListView(
                  controller: outerController,
                  physics: const ClampingScrollPhysics(),
                  children: [
                    SizedBox(
                      key: const Key('clamping_inner_box'),
                      height: 200,
                      child: NestedScrollHandoff(
                        scrollDirection: Axis.vertical,
                        child: SingleChildScrollView(
                          controller: innerController,
                          physics: const ClampingScrollPhysics(),
                          child: const SizedBox(height: 300),
                        ),
                      ),
                    ),
                    const SizedBox(height: 600),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final topCenter = tester.getCenter(find.byKey(const Key('clamping_inner_box')));
      final pullDown = await tester.startGesture(topCenter);
      for (var i = 0; i < 4; i++) {
        await pullDown.moveBy(const Offset(0, 30));
        await tester.pump();
      }
      await pullDown.up();
      await tester.pump();
      expect(ancestorOverscrollCount, greaterThan(0));
    });
  });

  group('DesktopScrollViewContainer（桌面端嵌套滚轮边界冒泡）', () {
    testWidgets('内层滚轮动画目标已达底部时，后续同向滚轮不再被吞而是冒泡给外层', (
      tester,
    ) async {
      final outerController = ScrollController();
      final innerController = ScrollController();
      addTearDown(() {
        outerController.dispose();
        innerController.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 480,
              height: 500,
              child: DesktopScrollViewContainer(
                controller: outerController,
                child: ListView(
                  controller: outerController,
                  children: [
                    const SizedBox(height: 80),
                    SizedBox(
                      key: const Key('desktop_inner_box'),
                      height: 200,
                      child: DesktopScrollViewContainer(
                        controller: innerController,
                        child: SingleChildScrollView(
                          controller: innerController,
                          child: const SizedBox(height: 300),
                        ),
                      ),
                    ),
                    const SizedBox(height: 600),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final innerCenter = tester.getCenter(
        find.byKey(const Key('desktop_inner_box')),
      );

      // 连续快速滚动：第一下滚轮把内层目标直接推到 maxScrollExtent（100px），
      // 紧接着（动画尚未播完）第二下同向滚轮应立即冒泡驱动外层滚动
      tester.binding.handlePointerEvent(
        PointerScrollEvent(
          position: innerCenter,
          scrollDelta: const Offset(0, 120),
        ),
      );
      await tester.pump(const Duration(milliseconds: 16));

      tester.binding.handlePointerEvent(
        PointerScrollEvent(
          position: innerCenter,
          scrollDelta: const Offset(0, 120),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(innerController.offset, closeTo(100, 1.0));
      expect(outerController.offset, greaterThan(50));
    });
  });
}
