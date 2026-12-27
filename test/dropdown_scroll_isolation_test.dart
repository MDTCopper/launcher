import 'package:copper_launcher/ui/components/overlay_layer/dropdown_layer.dart';
import 'package:copper_launcher/ui/components/scroll/desktop_scroll_view.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget wrap(Widget child) {
    return MaterialApp(
      theme: ThemeData.dark().copyWith(extensions: [AppColors.dark]),
      home: Scaffold(body: child),
    );
  }

  group('DropdownLayer & Scroll 隔离（防滚动透传关闭菜单）', () {
    testWidgets(
      'DesktopScrollViewContainer 开启 absorbBoundaryScroll 后到边界不再向父级透传滚轮',
      (tester) async {
        final outerController = ScrollController();
        final innerController = ScrollController();
        addTearDown(() {
          outerController.dispose();
          innerController.dispose();
        });

        await tester.pumpWidget(
          wrap(
            SizedBox(
              width: 360,
              height: 400,
              child: DesktopScrollViewContainer(
                controller: outerController,
                child: ListView(
                  controller: outerController,
                  children: [
                    const SizedBox(height: 80),
                    SizedBox(
                      key: const Key('isolated_inner'),
                      height: 160,
                      child: DesktopScrollViewContainer(
                        controller: innerController,
                        absorbBoundaryScroll: true,
                        child: SingleChildScrollView(
                          controller: innerController,
                          child: const SizedBox(height: 320),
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

        final innerCenter = tester.getCenter(
          find.byKey(const Key('isolated_inner')),
        );

        // 向下滚轮超过内层 maxScrollExtent（160），内层滚到底，外层保持 0
        for (var i = 0; i < 10; i++) {
          tester.binding.handlePointerEvent(
            PointerScrollEvent(
              position: innerCenter,
              scrollDelta: const Offset(0, 80),
            ),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
        await tester.pumpAndSettle();

        expect(
          innerController.offset,
          closeTo(innerController.position.maxScrollExtent, 1.0),
        );
        expect(outerController.offset, 0.0);
      },
    );

    testWidgets(
      'DropdownLayer 菜单滚到顶部/底部后继续滚轮，底层页面不滚动且下拉菜单保持打开',
      (tester) async {
        final pageController = ScrollController();
        var ancestorScrollNotifications = 0;
        addTearDown(pageController.dispose);

        final options = List.generate(
          20,
          (i) => DropdownOption<int>(value: i, label: 'Option $i'),
        );

        await tester.pumpWidget(
          wrap(
            NotificationListener<ScrollNotification>(
              onNotification: (n) {
                ancestorScrollNotifications++;
                return false;
              },
              child: SizedBox(
                width: 480,
                height: 600,
                child: CuSingleChildScrollView(
                  controller: pageController,
                  child: Column(
                    children: [
                      const SizedBox(height: 40),
                      SizedBox(
                        width: 240,
                        child: DropdownLayer<int>(
                          initialValue: 0,
                          menuHeight: 160,
                          options: options,
                          onSelect: (_) {},
                        ),
                      ),
                      const SizedBox(height: 1200),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(pageController.position.maxScrollExtent, greaterThan(400));

        // 展开下拉菜单
        await tester.tap(find.text('Option 0'));
        await tester.pumpAndSettle();
        expect(find.text('Option 1'), findsOneWidget);

        final menuCenter = tester.getCenter(find.text('Option 2'));
        ancestorScrollNotifications = 0;

        // 持续向下滚轮，冲过菜单最大滚动偏移
        for (var i = 0; i < 18; i++) {
          tester.binding.handlePointerEvent(
            PointerScrollEvent(
              position: menuCenter,
              scrollDelta: const Offset(0, 100),
            ),
          );
          await tester.pump(const Duration(milliseconds: 40));
        }
        await tester.pumpAndSettle();

        expect(pageController.offset, 0.0);
        // 菜单仍打开，且已经滚到尾部选项可见
        expect(find.text('Option 19'), findsOneWidget);
        expect(ancestorScrollNotifications, 0);

        // 反向持续向上滚轮，冲过菜单最小滚动偏移
        for (var i = 0; i < 18; i++) {
          tester.binding.handlePointerEvent(
            PointerScrollEvent(
              position: menuCenter,
              scrollDelta: const Offset(0, -100),
            ),
          );
          await tester.pump(const Duration(milliseconds: 40));
        }
        await tester.pumpAndSettle();

        expect(pageController.offset, 0.0);
        expect(find.text('Option 1'), findsOneWidget);
        expect(ancestorScrollNotifications, 0);
      },
    );

    testWidgets(
      'DropdownLayer 菜单不可滚（内容少于 maxHeight）时在菜单上滚轮也不会关闭菜单或滚动底层页面',
      (tester) async {
        final pageController = ScrollController();
        addTearDown(pageController.dispose);

        await tester.pumpWidget(
          wrap(
            SizedBox(
              width: 480,
              height: 600,
              child: CuSingleChildScrollView(
                controller: pageController,
                child: Column(
                  children: [
                    const SizedBox(height: 40),
                    SizedBox(
                      width: 240,
                      child: DropdownLayer<int>(
                        initialValue: 0,
                        menuHeight: 200,
                        options: const [
                          DropdownOption(value: 0, label: 'Only One'),
                          DropdownOption(value: 1, label: 'Only Two'),
                        ],
                        onSelect: (_) {},
                      ),
                    ),
                    const SizedBox(height: 1200),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Only One'));
        await tester.pumpAndSettle();
        expect(find.text('Only Two'), findsOneWidget);

        // 菜单内容高度小于 maxHeight（不可滚），在菜单上滚轮依然不能透传或关闭
        final itemCenter = tester.getCenter(find.text('Only Two'));
        for (var i = 0; i < 5; i++) {
          tester.binding.handlePointerEvent(
            PointerScrollEvent(
              position: itemCenter,
              scrollDelta: const Offset(0, 100),
            ),
          );
          await tester.pump(const Duration(milliseconds: 40));
        }
        await tester.pumpAndSettle();

        expect(pageController.offset, 0.0);
        expect(find.text('Only Two'), findsOneWidget);
      },
    );
  });
}
