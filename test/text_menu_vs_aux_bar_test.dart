import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/components/input/outlined_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/shell/parts/auxiliary_input_bar.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// 剪贴板 mock：不装的话框架拿不到剪贴板状态，一个条目都不给
void _installClipboard(WidgetTester tester) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async => switch (call.method) {
      'Clipboard.getData' => <String, dynamic>{'text': 'hello'},
      'Clipboard.hasStrings' => <String, dynamic>{'value': true},
      _ => null,
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
}

/// 文本菜单与辅助输入条的协调：菜单不能被条盖住
///
/// 条浮在应用内容之上、自带一份 Overlay，而菜单默认插在应用自己的 Overlay 里 ——
/// 不登记「条占了多高」也不换层的话，菜单弹出来正好被条压住
void main() {
  const screen = Size(800, 600);
  const keyboardHeight = 300.0;
  const fieldKey = ValueKey('app-field');

  /// 应用那个输入框放屏幕上半部分：菜单就会落到触点下方（往键盘那边去），
  /// 也就是真机上被辅助条盖住的那种情形
  Future<void> pumpLauncher(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = screen;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        builder: (context, child) => AuxiliaryInputBar(
          child: MediaQuery(
            data: MediaQuery.of(context).removeViewInsets(removeBottom: true),
            child: child!,
          ),
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: 100),
              child: SizedBox(
                width: 320,
                child: OutlinedTextField(
                  key: fieldKey,
                  controller: TextEditingController(text: 'hello world'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('长按输入框：菜单压在辅助条上方，不被它盖住', (tester) async {
    _installClipboard(tester);
    await pumpLauncher(tester);

    await tester.tap(find.byKey(fieldKey));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: keyboardHeight);
    await tester.pumpAndSettle();
    expect(find.text('完成'), findsOneWidget, reason: '键盘弹起后条应该在');

    final touch = tester.getRect(find.byKey(fieldKey)).center;
    await tester.longPressAt(touch);
    await tester.pumpAndSettle();
    expect(find.byType(ContextMenuPanel), findsOneWidget);

    // 条的顶边：菜单必须整块在它上方
    final barTop = tester
        .getRect(
          find
              .ancestor(of: find.text('完成'), matching: find.byType(Material))
              .first,
        )
        .top;
    final panel = tester.getRect(
      find
          .ancestor(of: find.text('粘贴'), matching: find.byType(DecoratedBox))
          .first,
    );
    expect(find.text('粘贴'), findsOneWidget);
    expect(
      panel.bottom,
      lessThanOrEqualTo(barTop + 0.5),
      reason: '菜单被辅助输入条盖住了',
    );

    ContextMenu.dismiss(immediate: true);
  });
}
