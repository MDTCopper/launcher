import 'package:copper_launcher/ui/components/panel/expandable_section.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget wrap(Widget child) {
    return MaterialApp(
      theme: ThemeData.dark().copyWith(extensions: [AppColors.dark]),
      home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child)),
    );
  }

  testWidgets('ExpandableSection 非受控模式支持展开/收起、标题平滑切换与箭头旋转', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        const ExpandableSection(
          icon: CuIcons.tune,
          title: '展开更多设置',
          expandedTitle: '收起更多设置',
          child: Text('内部配置内容'),
        ),
      ),
    );

    expect(find.text('展开更多设置'), findsOneWidget);
    expect(find.text('内部配置内容'), findsNothing);
    expect(
      tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns,
      0.0,
    );

    await tester.tap(find.text('展开更多设置'));
    await tester.pumpAndSettle();

    expect(find.text('收起更多设置'), findsOneWidget);
    expect(find.text('内部配置内容'), findsOneWidget);
    expect(
      tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns,
      0.5,
    );

    await tester.tap(find.text('收起更多设置'));
    await tester.pumpAndSettle();

    expect(find.text('展开更多设置'), findsOneWidget);
    expect(find.text('内部配置内容'), findsNothing);
  });

  testWidgets('ExpandableSection 受控模式正确回调 onChanged', (tester) async {
    bool expanded = false;
    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (context, setState) => ExpandableSection(
            title: '高级选项',
            expanded: expanded,
            onChanged: (next) => setState(() => expanded = next),
            child: const Text('高级面板'),
          ),
        ),
      ),
    );

    expect(find.text('高级面板'), findsNothing);

    await tester.tap(find.text('高级选项'));
    await tester.pumpAndSettle();

    expect(expanded, isTrue);
    expect(find.text('高级面板'), findsOneWidget);
  });
}
