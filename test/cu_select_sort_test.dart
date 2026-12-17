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

  testWidgets('CuSelect 内嵌排序方向按钮可独立翻转并触发旋转动画', (tester) async {
    String selected = 'heat';
    bool descending = true;

    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (context, setState) => CuSelect<String>(
            width: 180,
            value: selected,
            sortDescending: descending,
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

    final rotationBefore = tester.widget<AnimatedRotation>(
      find.byType(AnimatedRotation),
    );
    expect(rotationBefore.turns, 0.0);

    // 点击头部内嵌的升降序按钮：翻转顺序且不展开下拉列表
    await tester.tap(find.byIcon(CuIcons.arrowDown));
    await tester.pumpAndSettle();

    expect(descending, isFalse);
    final rotationAfter = tester.widget<AnimatedRotation>(
      find.byType(AnimatedRotation),
    );
    expect(rotationAfter.turns, 0.5);
    expect(find.text('Stars'), findsNothing);
  });

  testWidgets('CuSelect 展开后重复点击当前排序项会翻转顺序，点选其他项会切换排序字段', (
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

    // 点头部文字展开菜单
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
