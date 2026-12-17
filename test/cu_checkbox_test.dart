import 'package:copper_launcher/ui/components/core/cu_checkbox.dart';
import 'package:copper_launcher/ui/components/selection/multi_check_group.dart';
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

  group('CuCheckbox', () {
    testWidgets('带文字时渲染为胶囊按钮，整块可点且选中后展示勾选图标', (tester) async {
      bool value = false;
      await tester.pumpWidget(
        wrap(
          StatefulBuilder(
            builder: (context, setState) => CuCheckbox(
              value: value,
              label: 'Mods',
              onChanged: (next) => setState(() => value = next),
            ),
          ),
        ),
      );

      expect(find.text('Mods'), findsOneWidget);
      expect(find.byIcon(CuIcons.check), findsNothing);

      await tester.tap(find.text('Mods'));
      await tester.pumpAndSettle();

      expect(value, isTrue);
      expect(find.byIcon(CuIcons.check), findsOneWidget);

      await tester.tap(find.text('Mods'));
      await tester.pumpAndSettle();

      expect(value, isFalse);
      expect(find.byIcon(CuIcons.check), findsNothing);
    });

    testWidgets('半选态（null）展示减号图标，点击后转为选中', (tester) async {
      bool? value;
      await tester.pumpWidget(
        wrap(
          StatefulBuilder(
            builder: (context, setState) => CuCheckbox(
              value: value,
              label: 'Partial',
              onChanged: (next) => setState(() => value = next),
            ),
          ),
        ),
      );

      expect(find.byIcon(CuIcons.remove), findsOneWidget);
      await tester.tap(find.text('Partial'));
      await tester.pumpAndSettle();
      expect(value, isTrue);
      expect(find.byIcon(CuIcons.check), findsOneWidget);
    });

    testWidgets('纯方框模式（无文字无图标）可独立切换且禁用态不响应点击', (tester) async {
      bool value = false;
      bool disabledTapped = false;
      await tester.pumpWidget(
        wrap(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              StatefulBuilder(
                builder: (context, setState) => CuCheckbox(
                  key: const ValueKey('active-box'),
                  value: value,
                  onChanged: (next) => setState(() => value = next),
                ),
              ),
              CuCheckbox(
                key: const ValueKey('disabled-box'),
                value: false,
                enabled: false,
                onChanged: (_) => disabledTapped = true,
              ),
            ],
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('active-box')));
      await tester.pumpAndSettle();
      expect(value, isTrue);

      await tester.tap(find.byKey(const ValueKey('disabled-box')));
      await tester.pumpAndSettle();
      expect(disabledTapped, isFalse);
    });
  });

  group('MultiCheckGroup', () {
    testWidgets('支持多选集合切换与单项禁用', (tester) async {
      Set<String> selected = {'mods'};
      await tester.pumpWidget(
        wrap(
          StatefulBuilder(
            builder: (context, setState) => MultiCheckGroup<String>(
              options: const [
                MultiCheckOption(value: 'mods', label: 'Mods'),
                MultiCheckOption(value: 'saves', label: 'Saves'),
                MultiCheckOption(
                  value: 'maps',
                  label: 'Maps',
                  enabled: false,
                ),
              ],
              selectedValues: selected,
              onChanged: (next) => setState(() => selected = next),
            ),
          ),
        ),
      );

      expect(find.byIcon(CuIcons.check), findsOneWidget);

      await tester.tap(find.text('Saves'));
      await tester.pumpAndSettle();
      expect(selected, {'mods', 'saves'});
      expect(find.byIcon(CuIcons.check), findsNWidgets(2));

      // 禁用项不触发变更
      await tester.tap(find.text('Maps'));
      await tester.pumpAndSettle();
      expect(selected, {'mods', 'saves'});

      // 取消选中已有项
      await tester.tap(find.text('Mods'));
      await tester.pumpAndSettle();
      expect(selected, {'saves'});
    });
  });
}
