import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/overlay_layer/back_to_top_layer.dart';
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
      '120-160.7',
    );
  });

  testWidgets('CuPager 点击页码展开内置输入框并支持输入跳转与越界裁剪', (tester) async {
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
    expect(find.byType(TextField), findsNothing);

    await tester.tap(find.byKey(const ValueKey('cu_pager_pill')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('cu_pager_input')), findsOneWidget);
    await tester.enterText(find.byType(TextField), '9');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();

    expect(jumpedTo, 9);
    expect(find.byKey(const ValueKey('cu_pager_pill')), findsOneWidget);

    // 越界页码自动裁剪到末页
    await tester.tap(find.byKey(const ValueKey('cu_pager_pill')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '99');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    expect(jumpedTo, 15);
  });

  testWidgets('BackToTopLayer 长按后左右滑动快捷调整并松手跳转页码', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    int? jumpedTo;

    await tester.pumpWidget(
      _wrap(
        BackToTopLayer(
          controller: controller,
          showThreshold: 100,
          hideThreshold: 50,
          currentPage: 3,
          totalPages: 10,
          onPageSelected: (p) => jumpedTo = p,
          child: ListView.builder(
            controller: controller,
            itemCount: 40,
            itemBuilder: (_, i) => SizedBox(height: 60, child: Text('Item $i')),
          ),
        ),
      ),
    );

    // 滚动超过阈值显示回顶按钮
    controller.jumpTo(300);
    await tester.pumpAndSettle();

    final buttonCenter = tester.getCenter(
      find.byKey(const ValueKey('back_to_top_button')),
    );
    final gesture = await tester.startGesture(buttonCenter);
    await tester.pump(const Duration(milliseconds: 600)); // 触发长按
    // 向右滑动 72px（约 +3 页：3 -> 6）
    await gesture.moveBy(const Offset(72, 0));
    await tester.pump();
    expect(find.text('第 6 / 10 页'), findsOneWidget);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(jumpedTo, 6);
  });
}
