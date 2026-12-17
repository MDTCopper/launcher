import 'package:copper_launcher/ui/components/scroll/desktop_scroll_view.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('DesktopScrollViewContainer 点击轨道空白处可平滑跳跃', (tester) async {
    final controller = ScrollController();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            height: 400,
            child: DesktopScrollViewContainer(
              controller: controller,
              child: SingleChildScrollView(
                controller: controller,
                child: const SizedBox(width: 300, height: 2400),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(controller.offset, 0.0);

    // 用鼠标点击右侧滚动条轨道靠近底部处（x=296, y=350）
    final gesture = await tester.startGesture(
      const Offset(296, 350),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(controller.offset, greaterThan(1200));
  });

  testWidgets('DesktopScrollViewContainer 拖拽滑块期间总高跳变时仍按起点锁定比例滚动', (
    tester,
  ) async {
    final controller = ScrollController();
    var contentHeight = 2400.0;
    late StateSetter setOuterState;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            height: 400,
            child: StatefulBuilder(
              builder: (context, setState) {
                setOuterState = setState;
                return DesktopScrollViewContainer(
                  controller: controller,
                  child: SingleChildScrollView(
                    controller: controller,
                    child: SizedBox(width: 300, height: contentHeight),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    // 初始 maxScroll=2000，viewport=400，thumbHeight=400/2400*400=66.67，maxThumb=333.33，比例=6.0
    final gesture = await tester.startGesture(
      const Offset(296, 20),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(0, 50));
    await tester.pump();
    final offsetBeforeJump = controller.offset;
    expect(offsetBeforeJump, moreOrLessEquals(300.0, epsilon: 5.0));

    // 拖拽中途内容高度突然翻倍（2400 → 4400），继续下移 50px 应仍按 6.0 比例增 300px 而非猛跳
    setOuterState(() => contentHeight = 4400.0);
    await tester.pump();
    await gesture.moveBy(const Offset(0, 50));
    await tester.pump();
    final offsetAfterJump = controller.offset;

    expect(offsetAfterJump - offsetBeforeJump, moreOrLessEquals(300.0, epsilon: 5.0));
    expect(offsetAfterJump, moreOrLessEquals(600.0, epsilon: 5.0));

    await gesture.up();
    await tester.pump();
  });

  testWidgets('CuDesktopScrollbar 点击轨道跳跃与拖拽锁定比例均正常', (tester) async {
    final controller = ScrollController();
    var contentHeight = 2400.0;
    late StateSetter setOuterState;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            height: 400,
            child: StatefulBuilder(
              builder: (context, setState) {
                setOuterState = setState;
                return Stack(
                  children: [
                    SingleChildScrollView(
                      controller: controller,
                      child: SizedBox(width: 300, height: contentHeight),
                    ),
                    Positioned.fill(
                      child: CuDesktopScrollbar(controller: controller),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    // 1. 点击轨道跳跃
    final tap = await tester.startGesture(
      const Offset(296, 350),
      kind: PointerDeviceKind.mouse,
    );
    await tap.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(controller.offset, greaterThan(1200));

    // 2. 回到顶部后按住滑块拖动，中途总高翻倍仍按起点比例推进
    controller.jumpTo(0);
    await tester.pump();
    final drag = await tester.startGesture(
      const Offset(296, 20),
      kind: PointerDeviceKind.mouse,
    );
    await drag.moveBy(const Offset(0, 50));
    await tester.pump();
    final before = controller.offset;

    setOuterState(() => contentHeight = 4400.0);
    await tester.pump();
    await drag.moveBy(const Offset(0, 50));
    await tester.pump();
    final after = controller.offset;

    expect(after - before, moreOrLessEquals(300.0, epsilon: 5.0));
    await drag.up();
    await tester.pump();
  });
}
