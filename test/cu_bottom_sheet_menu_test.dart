import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_bottom_sheet_menu.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final size in [const Size(360, 640), const Size(880, 760)]) {
    testWidgets(
      'CuBottomSheetMenu 悬浮留白、四角圆角与中性波纹 (${size.width.toInt()}x${size.height.toInt()})',
      (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        const bottomViewPadding = 12.0;

        await tester.pumpWidget(
          MaterialApp(
            theme: buildTheme(Brightness.light, ThemeColor.copper),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                size: size,
                viewPadding: const EdgeInsets.only(bottom: bottomViewPadding),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: ElevatedButton(
                    onPressed: () {
                      CuBottomSheetMenu.show(
                        context,
                        title: '测试菜单',
                        actions: [
                          CuBottomSheetAction(
                            icon: Icons.folder_outlined,
                            label: '默认目录',
                            checked: true,
                            onTap: () {},
                          ),
                          CuBottomSheetAction(
                            icon: Icons.add,
                            label: '新建目录',
                            onTap: () {},
                          ),
                        ],
                      );
                    },
                    child: const Text('打开菜单'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('打开菜单'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final sheetFinder = find.byKey(CuBottomSheetMenu.sheetKey);
        expect(sheetFinder, findsOneWidget);

        // 1. 底栏外壳紧贴屏幕底边伸出
        final rect = tester.getRect(sheetFinder);
        expect(rect.bottom, closeTo(size.height, 0.5));

        // 2. 仅顶部两角圆角
        final container = tester.widget<Container>(sheetFinder);
        final decoration = container.decoration! as BoxDecoration;
        expect(
          decoration.borderRadius,
          BorderRadius.vertical(top: Radius.circular(AppRadius.panel)),
        );

        // 3. 内容区最后一条菜单项底部留白 >= viewPadding.bottom + AppSpacing.section
        final lastItemPressable = find
            .ancestor(
              of: find.text('新建目录'),
              matching: find.byType(CuPressable),
            )
            .first;
        final lastItemRect = tester.getRect(lastItemPressable);
        expect(
          size.height - lastItemRect.bottom,
          greaterThanOrEqualTo(bottomViewPadding + AppSpacing.section - 0.5),
        );

        // 4. 菜单项不使用主题色波纹（rippleColor == null，走 CuPressable 默认中性 splash）
        final itemPressable = tester.widget<CuPressable>(
          find
              .ancestor(
                of: find.text('默认目录'),
                matching: find.byType(CuPressable),
              )
              .first,
        );
        expect(itemPressable.rippleColor, isNull);
      },
    );
  }
}
