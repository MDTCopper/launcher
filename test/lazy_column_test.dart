import 'package:copper_launcher/ui/components/scroll/lazy_column.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('定高模式只构建视口与缓冲区内的子项并保持外饰总高精确', (tester) async {
    final builtIndices = <int>{};
    final controller = ScrollController();
    const itemCount = 200;
    const itemExtent = 60.0;
    const spacing = 4.0;
    const expectedTotalHeight =
        itemCount * itemExtent + (itemCount - 1) * spacing;
    final shellKey = GlobalKey();

    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 400,
          height: 500,
          child: SingleChildScrollView(
            controller: controller,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 120),
                Stack(
                  key: shellKey,
                  children: [
                    const Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: Colors.grey),
                      ),
                    ),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: CuLazyColumn(
                        itemCount: itemCount,
                        itemExtent: itemExtent,
                        spacing: spacing,
                        cacheExtent: 120,
                        itemBuilder: (context, index) {
                          builtIndices.add(index);
                          return SizedBox(
                            height: itemExtent,
                            child: Text('row-$index'),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // 首屏加缓冲远小于全量 200 项，但外饰容器总高必须精确等于全量高度
    expect(builtIndices.length, lessThan(25));
    expect(find.text('row-0'), findsOneWidget);
    expect(find.text('row-199'), findsNothing);
    expect(
      tester.getSize(find.byKey(shellKey)).height,
      moreOrLessEquals(expectedTotalHeight),
    );

    // 滚动到中段：旧项卸载，新项按需构建
    controller.jumpTo(6000);
    await tester.pump();
    expect(find.text('row-0'), findsNothing);
    expect(find.text('row-95'), findsOneWidget);

    // 滚动到底部：末项出现，外饰总高保持不变
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    expect(find.text('row-199'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(shellKey)).height,
      moreOrLessEquals(expectedTotalHeight),
    );
  });

  testWidgets('上方动态头部高度变化时自动校准可见窗口', (tester) async {
    final controller = ScrollController();
    var headerHeight = 600.0;
    late StateSetter setOuterState;

    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 400,
          height: 400,
          child: StatefulBuilder(
            builder: (context, setState) {
              setOuterState = setState;
              return SingleChildScrollView(
                controller: controller,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: headerHeight),
                    CuLazyColumn(
                      itemCount: 80,
                      itemExtent: 50,
                      cacheExtent: 50,
                      itemBuilder: (context, index) => SizedBox(
                        height: 50,
                        child: Text('item-$index'),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();

    // 头部高 600，视口 400 + 缓冲 50 时列表仍在视口下方，收起头部后应自动补齐可见项
    setOuterState(() => headerHeight = 50.0);
    await tester.pump();
    await tester.pump();
    expect(find.text('item-0'), findsOneWidget);
    expect(find.text('item-6'), findsOneWidget);
  });

  testWidgets('不定高模式按实测高度缓存并正常滚动到底部', (tester) async {
    final controller = ScrollController();
    final builtIndices = <int>{};

    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 400,
          height: 400,
          child: SingleChildScrollView(
            controller: controller,
            child: CuLazyColumn(
              itemCount: 60,
              estimatedItemExtent: 50,
              spacing: 4,
              cacheExtent: 100,
              itemBuilder: (context, index) {
                builtIndices.add(index);
                final height = index.isEven ? 40.0 : 90.0;
                return SizedBox(height: height, child: Text('var-$index'));
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(builtIndices.length, lessThan(20));
    expect(find.text('var-0'), findsOneWidget);
    expect(find.text('var-59'), findsNothing);

    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    await tester.pump();
    expect(find.text('var-59'), findsOneWidget);
  });

  testWidgets('无外层滚动容器时安全降级渲染全量条目', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: CuLazyColumn(
            itemCount: 5,
            itemExtent: 40,
            itemBuilder: (context, index) =>
                SizedBox(height: 40, child: Text('plain-$index')),
          ),
        ),
      ),
    );
    await tester.pump();

    for (var i = 0; i < 5; i++) {
      expect(find.text('plain-$i'), findsOneWidget);
    }
  });

  testWidgets('窗口拉高与缩放后新露出的子项自动渲染不留空白', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(800, 400);
    tester.view.devicePixelRatio = 1.0;

    final controller = ScrollController();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            controller: controller,
            children: [
              const SizedBox(height: 100),
              CuLazyColumn(
                itemCount: 100,
                itemExtent: 50,
                cacheExtent: 50,
                itemBuilder: (context, index) =>
                    SizedBox(height: 50, child: Text('resize-$index')),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    // 矮窗口（高 400）下，顶部 100 + 视口 300 + 缓冲 50 => 只建到约第 7 项，第 14 项不在树中
    expect(find.text('resize-0'), findsOneWidget);
    expect(find.text('resize-14'), findsNothing);

    // 拉高窗口（400 → 950）且不触发滚动，新露出的第 14 项必须立刻被渲染出来
    tester.view.physicalSize = const Size(800, 950);
    await tester.pump();
    await tester.pump();
    expect(find.text('resize-14'), findsOneWidget);

    // 滚动到中段后横向缩窄 + 压矮再拉高，当前视口项始终完整渲染
    controller.jumpTo(2000);
    await tester.pump();
    tester.view.physicalSize = const Size(420, 600);
    await tester.pump();
    await tester.pump();
    expect(find.text('resize-42'), findsOneWidget);
  });

  testWidgets('CuLazyRow 在横向滚动容器内只构建可见项并保持总宽精确', (tester) async {
    final controller = ScrollController();
    final builtIndices = <int>{};
    const itemCount = 100;
    const itemWidth = 80.0;
    const spacing = 8.0;
    const expectedWidth = itemCount * itemWidth + (itemCount - 1) * spacing;
    final boxKey = GlobalKey();

    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 400,
          height: 120,
          child: SingleChildScrollView(
            controller: controller,
            scrollDirection: Axis.horizontal,
            child: DecoratedBox(
              key: boxKey,
              decoration: const BoxDecoration(color: Colors.grey),
              child: CuLazyRow(
                itemCount: itemCount,
                itemExtent: itemWidth,
                spacing: spacing,
                cacheExtent: 100,
                itemBuilder: (context, index) {
                  builtIndices.add(index);
                  return SizedBox(
                    width: itemWidth,
                    height: 80,
                    child: Text('col-$index'),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(builtIndices.length, lessThan(15));
    expect(find.text('col-0'), findsOneWidget);
    expect(find.text('col-99'), findsNothing);
    expect(
      tester.getSize(find.byKey(boxKey)).width,
      moreOrLessEquals(expectedWidth),
    );

    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    expect(find.text('col-99'), findsOneWidget);
    expect(find.text('col-0'), findsNothing);
  });

  testWidgets('滚动方向不匹配时自动降级为全量渲染', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 600,
          height: 300,
          child: SingleChildScrollView(
            scrollDirection: Axis.vertical,
            child: CuLazyRow(
              itemCount: 4,
              itemExtent: 60,
              itemBuilder: (context, index) =>
                  SizedBox(width: 60, height: 40, child: Text('fallback-$index')),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    for (var i = 0; i < 4; i++) {
      expect(find.text('fallback-$i'), findsOneWidget);
    }
  });
}
