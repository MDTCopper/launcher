import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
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

  testWidgets('CuPager 单击页码展开内置数字键盘并支持实体键盘输入与跳转', (tester) async {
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
    expect(find.byKey(const ValueKey('cu_pager_keypad')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('cu_pager_pill')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('cu_pager_keypad')), findsOneWidget);
    expect(find.byKey(const ValueKey('cu_pager_input')), findsOneWidget);
    final field = tester.widget<CuTextField>(find.byType(CuTextField));
    expect(field.controller?.text, '2');

    await tester.enterText(find.byType(EditableText), '9');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(jumpedTo, 9);
    expect(find.byKey(const ValueKey('cu_pager_keypad')), findsNothing);

    // 越界页码自动裁剪到末页
    await tester.tap(find.byKey(const ValueKey('cu_pager_pill')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText), '99');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(jumpedTo, 15);
  });

  testWidgets('CuPager 内置数字键盘按键支持首击覆盖、连续输入、退格与确认跳转', (tester) async {
    int? jumpedTo;
    await tester.pumpWidget(
      _wrap(
        Center(
          child: CuPager(
            page: 3,
            totalPages: 24,
            onPageChanged: (p) => jumpedTo = p,
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('cu_pager_pill')));
    await tester.pumpAndSettle();

    // 首击数字键覆盖原值 3 -> 1，再按 4 -> 14，退格 -> 1，再按 2 -> 12
    await tester.tap(find.byKey(const ValueKey('cu_pager_key_1')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('cu_pager_key_4')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('cu_pager_key_backspace')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('cu_pager_key_2')));
    await tester.pump();

    final field = tester.widget<CuTextField>(find.byType(CuTextField));
    expect(field.controller?.text, '12');

    await tester.tap(find.byKey(const ValueKey('cu_pager_key_submit')));
    await tester.pumpAndSettle();

    expect(jumpedTo, 12);
    expect(find.byKey(const ValueKey('cu_pager_keypad')), findsNothing);
  });

  testWidgets('CuPagerLayout.leadingIndicator 将页码排在所有箭头左侧', (tester) async {
    await tester.pumpWidget(
      _wrap(
        Center(
          child: CuPager(
            page: 2,
            totalPages: 5,
            showEdgeButtons: false,
            mainAxisSize: MainAxisSize.min,
            layout: CuPagerLayout.leadingIndicator,
            onPageChanged: (_) {},
          ),
        ),
      ),
    );

    final pillRight = tester
        .getTopRight(find.byKey(const ValueKey('cu_pager_pill')))
        .dx;
    final firstArrowLeft = tester
        .getTopLeft(find.byType(CuIconButton).first)
        .dx;
    expect(pillRight, lessThanOrEqualTo(firstArrowLeft));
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

  testWidgets('CuPager 在偏移嵌套 Navigator 右上角展开数字键盘时不超出窗口右边界', (tester) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(960, 540);
    tester.view.devicePixelRatio = 1.0;

    int? jumpedTo;
    await tester.pumpWidget(
      _wrap(
        Padding(
          padding: const EdgeInsets.only(left: 168, top: 56),
          child: Navigator(
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (_) => Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12, right: 16),
                  child: CuPager(
                    page: 2,
                    totalPages: 49,
                    showEdgeButtons: false,
                    mainAxisSize: MainAxisSize.min,
                    layout: CuPagerLayout.leadingIndicator,
                    onPageChanged: (p) => jumpedTo = p,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('cu_pager_pill')));
    await tester.pumpAndSettle();

    final keypadFinder = find.byKey(const ValueKey('cu_pager_keypad'));
    expect(keypadFinder, findsOneWidget);
    final rect = tester.getRect(keypadFinder);
    expect(rect.left, greaterThanOrEqualTo(12.0));
    expect(rect.right, lessThanOrEqualTo(960.0 - 12.0));
    expect(rect.top, greaterThanOrEqualTo(8.0));
    expect(rect.bottom, lessThanOrEqualTo(540.0 - 8.0));

    // 右侧列按钮（3 / 确认）完整落在视口内并可直接点击
    await tester.tap(find.byKey(const ValueKey('cu_pager_key_3')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('cu_pager_key_submit')));
    await tester.pumpAndSettle();
    expect(jumpedTo, 3);
  });
}
