import 'dart:async';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/pages/home/home_canvas_toolbar.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget wrapToolbar(HomeCanvasToolbar toolbar) {
    return MaterialApp(
      theme: buildTheme(Brightness.dark, ThemeColor.copper),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: toolbar,
          ),
        ),
      ),
    );
  }

  List<HomeCanvasToolbarItem> buildItems({
    FutureOr<void> Function(BuildContext)? onBoardTap,
  }) => [
    HomeCanvasToolbarItem(
      icon: CuIcons.dashboardCustomize,
      label: '看板',
      onTap: onBoardTap ?? (_) {},
    ),
    HomeCanvasToolbarItem(
      icon: CuIcons.dockRight,
      label: '布局',
      onTap: (_) {},
    ),
    HomeCanvasToolbarItem(
      icon: CuIcons.image,
      label: '背景',
      onTap: (_) {},
    ),
  ];

  testWidgets('默认折叠为铅笔图标，悬停有高亮变化，点击后展开所有编辑项', (tester) async {
    await tester.pumpWidget(
      wrapToolbar(
        HomeCanvasToolbar(
          items: buildItems(),
          expandHint: '编辑主页看板',
          isMobile: false,
        ),
      ),
    );

    final trigger = find.byKey(const ValueKey('home-canvas-toolbar-trigger'));
    expect(trigger, findsOneWidget);
    expect(find.byIcon(CuIcons.edit), findsOneWidget);
    expect(find.text('看板'), findsNothing);
    expect(find.text('布局'), findsNothing);
    expect(find.text('背景'), findsNothing);

    expect(find.byType(CuFrostedPanel), findsNothing);
    final collapsedSize = tester.getSize(trigger);
    expect(collapsedSize.width, collapsedSize.height);

    final colors = AppColors.of(tester.element(trigger));
    expect(
      tester.widget<Icon>(find.byIcon(CuIcons.edit)).color,
      colors.itemHint,
    );

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);

    await mouse.moveTo(tester.getCenter(trigger));
    await tester.pump(const Duration(milliseconds: 150));

    // 悬停铅笔按钮时图标提亮，但不自动展开
    expect(
      tester.widget<Icon>(find.byIcon(CuIcons.edit)).color,
      colors.itemPrimary,
    );
    expect(find.text('看板'), findsNothing);

    // 点击后展开原有按钮
    await tester.tap(trigger);
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('看板'), findsOneWidget);
    expect(find.text('布局'), findsOneWidget);
    expect(find.text('背景'), findsOneWidget);
    final expandedRow = find.byKey(const ValueKey('home-canvas-toolbar-expanded'));
    expect(tester.getSize(expandedRow).height, collapsedSize.height);
  });

  testWidgets('桌面端：鼠标停留在展开区时不折叠，移出后延迟折叠，重新移入取消折叠', (tester) async {
    const desktopDelay = Duration(milliseconds: 800);
    await tester.pumpWidget(
      wrapToolbar(
        HomeCanvasToolbar(
          items: buildItems(),
          expandHint: '编辑主页看板',
          isMobile: false,
          desktopAutoCollapseDelay: desktopDelay,
        ),
      ),
    );

    final trigger = find.byKey(const ValueKey('home-canvas-toolbar-trigger'));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);

    await mouse.moveTo(tester.getCenter(trigger));
    await tester.pump();
    await tester.tap(trigger);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('看板'), findsOneWidget);

    // 鼠标一直在展开区域内，超过延迟时间也不会折叠
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('看板'), findsOneWidget);

    // 鼠标移出展开区域，未满延迟时保持展开
    await mouse.moveTo(const Offset(5, 5));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('看板'), findsOneWidget);

    // 延迟到达前重新移回，取消折叠
    await mouse.moveTo(tester.getCenter(find.text('看板')));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('看板'), findsOneWidget);

    // 再次移出并等待超过延迟，自动折叠回铅笔按钮
    await mouse.moveTo(const Offset(5, 5));
    await tester.pump(desktopDelay);
    await tester.pump(const Duration(milliseconds: 250));

    expect(
      find.byKey(const ValueKey('home-canvas-toolbar-trigger')),
      findsOneWidget,
    );
    expect(find.text('看板'), findsNothing);
  });

  testWidgets('移动端：默认延迟长于桌面端，未按住时延迟折叠，按住期间不折叠', (tester) async {
    expect(
      HomeCanvasToolbar.defaultMobileAutoCollapseDelay >
          HomeCanvasToolbar.defaultDesktopAutoCollapseDelay,
      isTrue,
    );

    const desktopDelay = Duration(milliseconds: 600);
    const mobileDelay = Duration(milliseconds: 2000);
    await tester.pumpWidget(
      wrapToolbar(
        HomeCanvasToolbar(
          items: buildItems(),
          expandHint: '编辑主页看板',
          isMobile: true,
          desktopAutoCollapseDelay: desktopDelay,
          mobileAutoCollapseDelay: mobileDelay,
        ),
      ),
    );

    final trigger = find.byKey(const ValueKey('home-canvas-toolbar-trigger'));
    await tester.tap(trigger);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('看板'), findsOneWidget);

    // 超过桌面延迟但未到移动端延迟时仍保持展开（累计 1050ms < 2000ms）
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('看板'), findsOneWidget);

    // 手指按住展开区域期间，超过移动端延迟也不会折叠
    final hold = await tester.startGesture(tester.getCenter(find.text('看板')));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('看板'), findsOneWidget);

    // 松手后重新开始移动端延迟计时
    await hold.up();
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.text('看板'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      find.byKey(const ValueKey('home-canvas-toolbar-trigger')),
      findsOneWidget,
    );
    expect(find.text('看板'), findsNothing);
  });

  testWidgets('展开后打开子菜单期间暂停自动折叠，菜单关闭后再恢复延迟折叠', (tester) async {
    const mobileDelay = Duration(milliseconds: 1500);
    final menuCompleter = Completer<void>();

    await tester.pumpWidget(
      wrapToolbar(
        HomeCanvasToolbar(
          items: buildItems(onBoardTap: (_) => menuCompleter.future),
          expandHint: '编辑主页看板',
          isMobile: true,
          mobileAutoCollapseDelay: mobileDelay,
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('home-canvas-toolbar-trigger')));
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(find.text('看板'));
    await tester.pump();

    // 菜单未关闭期间超过延迟也不折叠
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('看板'), findsOneWidget);

    // 菜单关闭后开始计时并折叠
    menuCompleter.complete();
    await tester.pump();
    await tester.pump(mobileDelay);
    await tester.pump(const Duration(milliseconds: 250));

    expect(
      find.byKey(const ValueKey('home-canvas-toolbar-trigger')),
      findsOneWidget,
    );
    expect(find.text('看板'), findsNothing);
  });
}
