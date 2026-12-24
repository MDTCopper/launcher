import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/shell/parts/auxiliary_input_bar.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 辅助输入条：键盘弹起时浮在键盘上方，内容与当前聚焦的输入框双向同步，
/// 启动器自己的布局不因输入法改变（与 `CopperLauncherState` 里的接线一致）
void main() {
  const screen = Size(800, 600);
  const keyboardHeight = 300.0;
  const fieldKey = ValueKey('app-field');

  /// 逻辑尺寸与物理尺寸对齐，键盘高度不用再乘像素比
  void useFixedScreen(WidgetTester tester) {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = screen;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewInsets);
  }

  /// 按产品里的接法装一棵：输入条包住整棵应用，应用子树看不到底部输入法内边距
  Future<TextEditingController> pumpLauncher(
    WidgetTester tester, {
    bool obscureText = false,
  }) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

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
          body: Center(
            child: TextField(
              key: fieldKey,
              controller: controller,
              obscureText: obscureText,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return controller;
  }

  Future<void> focusField(WidgetTester tester) async {
    await tester.tap(find.byKey(fieldKey));
    await tester.pump();
    // 焦点变化后的刷新挪到了帧后
    await tester.pump();
  }

  Future<void> showKeyboard(WidgetTester tester) async {
    tester.view.viewInsets = const FakeViewPadding(bottom: keyboardHeight);
    await tester.pump();
    // 条现在是滑上来的，量位置前得等它到位
    await tester.pumpAndSettle();
  }

  /// 条里的输入框：应用自己那个用 key 找，两者都是 TextField
  Finder barField() => find.byType(CuTextField);

  testWidgets('输入法没弹起时不显示输入条', (tester) async {
    useFixedScreen(tester);
    await pumpLauncher(tester);
    await focusField(tester);

    expect(barField(), findsNothing);
  });

  testWidgets('输入法弹起后浮在键盘上方，启动器尺寸不变', (tester) async {
    useFixedScreen(tester);
    await pumpLauncher(tester);
    await focusField(tester);

    final fieldCenterBefore = tester.getCenter(find.byKey(fieldKey));
    await showKeyboard(tester);

    expect(barField(), findsOneWidget);
    expect(tester.getCenter(find.byKey(fieldKey)), fieldCenterBefore);

    // 条坐在键盘上沿那条 60px 带里
    final barRect = tester.getRect(barField());
    expect(barRect.bottom, lessThanOrEqualTo(screen.height - keyboardHeight));
    expect(barRect.top, greaterThan(screen.height - keyboardHeight - 60));
  });

  testWidgets('两边内容互通：条里打字落到原输入框，原输入框改动映射回条', (tester) async {
    useFixedScreen(tester);
    final controller = await pumpLauncher(tester);
    await focusField(tester);
    await showKeyboard(tester);

    await tester.enterText(barField(), 'copper');
    await tester.pump();
    expect(controller.text, 'copper');

    controller.text = 'launcher';
    await tester.pump();
    expect(
      find.descendant(of: barField(), matching: find.text('launcher')),
      findsOneWidget,
    );
  });

  testWidgets('点完成收起输入条', (tester) async {
    useFixedScreen(tester);
    await pumpLauncher(tester);
    await focusField(tester);
    await showKeyboard(tester);
    expect(barField(), findsOneWidget);

    await tester.tap(find.text('完成'));
    // 收起现在是滑下去的，等它播完
    await tester.pumpAndSettle();

    expect(barField(), findsNothing);
  });

  testWidgets('密码框不接管：内容不镜像到公共的条上', (tester) async {
    useFixedScreen(tester);
    await pumpLauncher(tester, obscureText: true);
    await focusField(tester);
    await showKeyboard(tester);

    expect(barField(), findsNothing);
  });

  testWidgets('条的收起是滑下去的，不是一瞬', (tester) async {
    useFixedScreen(tester);
    await pumpLauncher(tester);
    await focusField(tester);
    await showKeyboard(tester);
    expect(barField(), findsOneWidget);

    await tester.tap(find.text('完成'));
    await tester.pump(); // 焦点变化 → 帧后刷新
    await tester.pump(const Duration(milliseconds: 16));
    expect(barField(), findsOneWidget, reason: '退场动画期间条还该在树上');

    await tester.pumpAndSettle();
    expect(barField(), findsNothing);
  });

  testWidgets('键盘被系统收起时放掉焦点，不会又把输入法拉起来', (tester) async {
    useFixedScreen(tester);
    await pumpLauncher(tester);
    await focusField(tester);
    await showKeyboard(tester);
    expect(barField(), findsOneWidget);

    // 点进条里：焦点从原输入框转到条上
    final fieldNode = tester
        .state<EditableTextState>(
          find.descendant(
            of: find.byKey(fieldKey),
            matching: find.byType(EditableText),
          ),
        )
        .widget
        .focusNode;
    await tester.tap(barField());
    await tester.pump();
    expect(fieldNode.hasFocus, isFalse, reason: '这时焦点应该在条上');

    // 输入法自己退出：键盘收起
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();

    expect(barField(), findsNothing);
    // 留在原输入框上的话，它会自己把输入法再请求回来（用户报的「又进入输入」）；
    // 释放后主焦点会落在 scope 上（scope 的 hasFocus 本来就是 true），
    // 所以这里要判的是「没有任何输入框还握着焦点」
    expect(fieldNode.hasFocus, isFalse);
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorStateOfType<EditableTextState>(),
      isNull,
      reason: '不该有任何输入框还握着焦点',
    );
  });

  testWidgets('聚焦 CuTextField 时在辅助输入条上方带动画显示提示语与实时错误提示', (tester) async {
    useFixedScreen(tester);
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    String? errorText;
    late StateSetter setPageState;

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
          body: StatefulBuilder(
            builder: (context, setState) {
              setPageState = setState;
              return Center(
                child: CuTextField(
                  key: fieldKey,
                  controller: controller,
                  label: '实例名称',
                  hint: '请输入新的实例名称',
                  error: errorText,
                  maxLength: 20,
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();

    await focusField(tester);
    await showKeyboard(tester);

    final promptFinder = find.byKey(const ValueKey('auxiliary_input_prompt'));
    expect(promptFinder, findsOneWidget);
    expect(
      find.descendant(of: promptFinder, matching: find.text('实例名称')),
      findsOneWidget,
    );

    // 提示胶囊位于辅助输入条上方附近
    final promptRect = tester.getRect(promptFinder);
    final auxBarField = find.byType(CuTextField).last;
    final barFieldRect = tester.getRect(auxBarField);
    expect(promptRect.bottom, lessThanOrEqualTo(barFieldRect.top));

    // 触发校验错误：提示语实时切换为错误文案并带过渡动画
    setPageState(() => errorText = '名称不能为空');
    await tester.pump();
    await tester.pump(); // metadataRevision 帧后同步
    await tester.pump(const Duration(milliseconds: 60));

    expect(
      find.descendant(of: promptFinder, matching: find.text('名称不能为空')),
      findsOneWidget,
    );

    // 清除错误后恢复原标签提示语
    setPageState(() => errorText = null);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: promptFinder, matching: find.text('实例名称')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: promptFinder, matching: find.text('名称不能为空')),
      findsNothing,
    );
  });
}
