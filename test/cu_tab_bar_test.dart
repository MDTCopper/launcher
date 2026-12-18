import 'dart:ui' show PointerDeviceKind;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/components/collection/cu_collection_view.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/core/cu_tab_bar.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

bool _hasTabHoverOverlay(WidgetTester tester, String tabLabel, Color target) {
  final inkWell = find
      .ancestor(of: find.text(tabLabel).last, matching: find.byType(InkWell))
      .first;
  final boxes = find.descendant(of: inkWell, matching: find.byType(DecoratedBox));
  for (final element in boxes.evaluate()) {
    final dec = (element.widget as DecoratedBox).decoration;
    if (dec is BoxDecoration && dec.color != null) {
      final c = dec.color!;
      if (c.a > 0.01 &&
          (c.r - target.r).abs() < 0.05 &&
          (c.g - target.g).abs() < 0.05 &&
          (c.b - target.b).abs() < 0.05) {
        return true;
      }
    }
  }
  return false;
}

void main() {
  testWidgets('CuTabBar 选中项悬停有可见叠层渲染，禁用项无悬停叠层', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        home: Scaffold(
          body: Center(
            child: CuTabBar(
              tabs: const ['全部', '收藏', '禁用项'],
              value: 0,
              disabledTabs: const {2},
              onTap: (_) {},
            ),
          ),
        ),
      ),
    );

    final skin = cuSkinOf(tester.element(find.byType(CuTabBar)));
    final hoverTarget = skin.hoverOn(skin.page);

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);

    // 1. 悬停选中项（index 0）-> 有可见悬停叠层
    await gesture.moveTo(tester.getCenter(find.text('全部').last));
    await tester.pumpAndSettle();
    expect(_hasTabHoverOverlay(tester, '全部', hoverTarget), isTrue);

    // 2. 悬停禁用项（index 2）-> 无悬停叠层
    await gesture.moveTo(tester.getCenter(find.text('禁用项').last));
    await tester.pumpAndSettle();
    expect(_hasTabHoverOverlay(tester, '禁用项', hoverTarget), isFalse);
  });

  testWidgets('CuViewModeSwitch 与 CuSearchField 默认高度为 40.0 且文字图标无裁切溢出', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light, ThemeColor.copper),
        home: Scaffold(
          body: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                SizedBox(
                  width: 220,
                  child: CuSearchField(controller: controller),
                ),
                CuViewModeSwitch(
                  mode: CuCollectionViewMode.cards,
                  onChanged: (_) {},
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(CuSearchField)).height, 40.0);
    expect(tester.getSize(find.byType(CuViewModeSwitch)).height, 40.0);
    expect(find.text('卡片'), findsAtLeastNWidgets(1));
    expect(find.text('列表'), findsAtLeastNWidgets(1));
    expect(find.byIcon(CuIcons.gridView), findsOneWidget);
    expect(find.byIcon(Icons.view_agenda_outlined), findsOneWidget);
  });
}
