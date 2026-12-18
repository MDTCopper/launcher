import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/pager.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    locale: const Locale('zh'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: ThemeData(extensions: const [AppColors.light]),
    home: Scaffold(body: child),
  );
}

void main() {
  test('formatGameVersionSpan 合并多段区间为最小支持到最大支持', () {
    expect(formatGameVersionSpan(const []), '');
    expect(
      formatGameVersionSpan(const [
        GameVersionRange(from: 'v146', to: '146'),
      ]),
      '146',
    );
    expect(
      formatGameVersionSpan(const [
        GameVersionRange(from: '154', to: '160.7'),
        GameVersionRange(from: '120', to: '136'),
        GameVersionRange(from: '146', to: '146'),
      ]),
      '160.7-120',
    );
  });

  testWidgets('CuPager 单击页码展开 CuTextField 输入框并正确显示数字与跳转', (tester) async {
    int? jumpedTo;
    await tester.pumpWidget(
      _wrap(
        Center(
          child: CuPager(
            page: 2,
            totalPages: 15,
            onPageChanged: (p) => jumpedTo = p,
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('cu_pager_pill')), findsOneWidget);
    expect(find.byType(CuTextField), findsNothing);

    await tester.tap(find.byKey(const ValueKey('cu_pager_pill')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('cu_pager_input')), findsOneWidget);
    final field = tester.widget<CuTextField>(find.byType(CuTextField));
    expect(field.controller?.text, '2');

    await tester.enterText(find.byType(EditableText), '9');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(jumpedTo, 9);
    expect(find.byKey(const ValueKey('cu_pager_pill')), findsOneWidget);

    // 越界页码自动裁剪到末页
    await tester.tap(find.byKey(const ValueKey('cu_pager_pill')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), '99');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(jumpedTo, 15);
  });

  testWidgets('CuPager 长按页码后左右滑动快捷调整并松手跳转页码', (tester) async {
    int? jumpedTo;
    await tester.pumpWidget(
      _wrap(
        Center(
          child: CuPager(
            page: 3,
            totalPages: 10,
            onPageChanged: (p) => jumpedTo = p,
          ),
        ),
      ),
    );

    final pillCenter = tester.getCenter(
      find.byKey(const ValueKey('cu_pager_pill')),
    );
    final gesture = await tester.startGesture(pillCenter);
    await tester.pump(const Duration(milliseconds: 600)); // 触发长按

    // 向右滑动 66px（约 +3 页：3 -> 6）
    await gesture.moveBy(const Offset(66, 0));
    await tester.pump();
    expect(find.byKey(const ValueKey('cu_pager_scrub_pill')), findsOneWidget);
    expect(find.text('第 6 / 10 页'), findsWidgets);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(jumpedTo, 6);
    expect(find.byKey(const ValueKey('cu_pager_scrub_pill')), findsNothing);
  });
}
