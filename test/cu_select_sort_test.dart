import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget wrap(Widget child) {
    return MaterialApp(
      theme: ThemeData.dark().copyWith(extensions: [AppColors.dark]),
      home: Scaffold(body: Center(child: child)),
    );
  }

  testWidgets('CuSelect 排序方向作为下拉框内部选项呈现并可点击切换', (tester) async {
    String selected = 'heat';
    bool descending = true;

    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (context, setState) => CuSelect<String>(
            width: 180,
            value: selected,
            sortDescending: descending,
            sortDescendingLabel: '降序',
            sortAscendingLabel: '升序',
            onSortOrderChanged: (next) => setState(() => descending = next),
            onChanged: (next) => setState(() => selected = next),
            options: const [
              CuSelectOption(value: 'heat', label: 'Heat'),
              CuSelectOption(value: 'stars', label: 'Stars'),
            ],
          ),
        ),
      ),
    );

    // 菜单收起时，头部只展示指示箭头，点击头部任意位置（含箭头）展开菜单，不直接翻转
    expect(find.text('降序'), findsNothing);
    await tester.tap(find.byIcon(CuIcons.arrowDown));
    await tester.pumpAndSettle();

    expect(descending, isTrue);
    expect(find.text('降序'), findsOneWidget);
    expect(find.text('Stars'), findsOneWidget);

    // 点击下拉框内部的「降序」选项，切换为升序且菜单内文字同步更新为「升序」
    await tester.tap(find.text('降序'));
    await tester.pumpAndSettle();

    expect(descending, isFalse);
    expect(find.text('升序'), findsOneWidget);
    final rotations = tester.widgetList<AnimatedRotation>(
      find.byType(AnimatedRotation),
    );
    expect(rotations.every((r) => r.turns == 0.5), isTrue);
  });

  testWidgets('CuSelect 展开后点选其他项会切换排序字段，重复点当前项也会翻转顺序', (
    tester,
  ) async {
    String selected = 'heat';
    bool descending = true;

    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (context, setState) => CuSelect<String>(
            width: 180,
            value: selected,
            sortDescending: descending,
            sortDescendingLabel: '降序',
            sortAscendingLabel: '升序',
            onSortOrderChanged: (next) => setState(() => descending = next),
            onChanged: (next) => setState(() => selected = next),
            options: const [
              CuSelectOption(value: 'heat', label: 'Heat'),
              CuSelectOption(value: 'stars', label: 'Stars'),
            ],
          ),
        ),
      ),
    );

    // 点头部展开菜单
    await tester.tap(find.text('Heat'));
    await tester.pumpAndSettle();
    expect(find.text('Stars'), findsOneWidget);

    // 重复点当前已选项（菜单里的 Heat，为第 2 个）翻转顺序
    await tester.tap(find.text('Heat').last);
    await tester.pumpAndSettle();
    expect(descending, isFalse);
    expect(selected, 'heat');

    // 再次展开并切换为 Stars
    await tester.tap(find.text('Heat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stars'));
    await tester.pumpAndSettle();
    expect(selected, 'stars');
  });
}
