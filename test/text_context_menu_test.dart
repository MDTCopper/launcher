import 'package:copper_launcher/ui/components/button/rebound_button.dart';
import 'package:copper_launcher/ui/components/input/outlined_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// 平台用 `variant` 定，别自己写 `debugDefaultTargetPlatformOverride`：
/// 测试环境默认是 android，而右键出菜单是桌面行为、长按出菜单是触摸行为；
/// variant 的设定与还原发生在 runTest 内部，自己放 addTearDown 里还原太晚
/// （用例体结束时框架要检查 foundation 调试变量是否已还原）
final _desktop = TargetPlatformVariant.only(TargetPlatform.windows);
final _touch = TargetPlatformVariant.only(TargetPlatform.android);

/// 记录剪贴板调用，顺带让框架拿得到剪贴板状态
///
/// 不装这个 mock 的话 `Clipboard.hasStrings` 会抛缺插件，框架就一个条目都不给
List<MethodCall> _installClipboard(WidgetTester tester, {String text = ''}) {
  final calls = <MethodCall>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      calls.add(call);
      switch (call.method) {
        case 'Clipboard.getData':
          return <String, dynamic>{'text': text};
        case 'Clipboard.hasStrings':
          // 这条要的是 Map 不是 bool，框架读 result['value']
          return <String, dynamic>{'value': true};
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return calls;
}

Future<void> _pumpField(
  WidgetTester tester, {
  String text = 'hello world',
}) async {
  final controller = TextEditingController(text: text);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        brightness: Brightness.dark,
        extensions: const [AppColors.dark],
      ),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 320,
            child: OutlinedTextField(controller: controller),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

EditableTextState _state(WidgetTester tester) =>
    tester.state<EditableTextState>(find.byType(EditableText));

/// 「hello」里那个 h 的位置：长按与右键都点这儿
Offset _overFirstWord(WidgetTester tester) =>
    _state(tester).renderEditable.localToGlobal(
      _state(tester).renderEditable
          .getLocalRectForCaret(const TextPosition(offset: 3))
          .center,
    );

Future<void> _openByRightClick(WidgetTester tester) async {
  await tester.tapAt(_overFirstWord(tester), buttons: kSecondaryButton);
  await tester.pumpAndSettle();
}

/// 铜面板本体的矩形（最外层那圈 DecoratedBox 就是壳）
Rect _panelRect(WidgetTester tester, String label) => tester.getRect(
  find
      .ancestor(of: find.text(label), matching: find.byType(DecoratedBox))
      .first,
);

/// 条目自己的矩形（瓦片那层 ReboundButton）
Rect _tileRect(WidgetTester tester, String label) => tester.getRect(
  find
      .ancestor(of: find.text(label), matching: find.byType(ReboundButton))
      .first,
);

void main() {
  tearDown(() => ContextMenu.dismiss(immediate: true));

  // 桌面右键**先收掉选区再弹菜单**（点在选区内也一样，实测过），
  // 所以框架只会给「粘贴 / 全选」—— 这不是我们丢条目，别按「应该出剪切复制」去改
  testWidgets('桌面右键：出铜面板，条目是中文的', (tester) async {
    _installClipboard(tester, text: 'hello');
    await _pumpField(tester);

    await _openByRightClick(tester);

    expect(find.byType(ContextMenuPanel), findsOneWidget);
    expect(find.text('粘贴'), findsOneWidget);
    expect(find.text('全选'), findsOneWidget);
    // 桌面保持竖排：两条目不在一行
    expect(_tileRect(tester, '粘贴').top, lessThan(_tileRect(tester, '全选').top));
    // 框架那份英文灰条不该出现
    expect(find.text('Paste'), findsNothing);
    expect(find.text('Select all'), findsNothing);
  }, variant: _desktop);

  // 触摸平台长按会选中词，框架这时给满五项（安卓还多一个分享）
  testWidgets('长按：中文映射齐，且面板在触点上方', (tester) async {
    _installClipboard(tester, text: 'hello');
    await _pumpField(tester);

    final touch = _overFirstWord(tester);
    await tester.longPressAt(touch);
    await tester.pumpAndSettle();

    expect(find.byType(ContextMenuPanel), findsOneWidget);
    expect(find.text('剪切'), findsOneWidget);
    expect(find.text('复制'), findsOneWidget);
    expect(find.text('粘贴'), findsOneWidget);
    expect(find.text('分享'), findsOneWidget);
    expect(find.text('全选'), findsOneWidget);
    // 触摸平台的文本菜单是横排：两条目同一行，整排比高更宽
    expect(
      _tileRect(tester, '粘贴').top,
      closeTo(_tileRect(tester, '全选').top, 1),
    );
    final panel = _panelRect(tester, '全选');
    expect(panel.width, greaterThan(panel.height));
    expect(panel.bottom, lessThan(touch.dy));
  }, variant: _touch);

  testWidgets('点「复制」真进剪贴板', (tester) async {
    final calls = _installClipboard(tester, text: 'hello');
    await _pumpField(tester);

    await tester.longPressAt(_overFirstWord(tester));
    await tester.pumpAndSettle();
    await tester.tap(find.text('复制'));
    await tester.pumpAndSettle();

    final setData = calls.firstWhere(
      (call) => call.method == 'Clipboard.setData',
      orElse: () => const MethodCall('none'),
    );
    expect(setData.method, 'Clipboard.setData');
    // 长按选中的是第一个词
    expect((setData.arguments as Map)['text'], 'hello');
    expect(find.byType(ContextMenuPanel), findsNothing);
  }, variant: _touch);

  testWidgets('Esc 关掉之后，再右键还能再出现', (tester) async {
    _installClipboard(tester, text: 'hello');
    await _pumpField(tester);

    await _openByRightClick(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(ContextMenuPanel), findsNothing);

    // 回归位：铜面板收掉时没把框架那份也收掉的话，
    // 第二次右键会被 toggleToolbar() 当成「关」，菜单出不来
    await _openByRightClick(tester);
    expect(find.byType(ContextMenuPanel), findsOneWidget);
    expect(find.text('粘贴'), findsOneWidget);
  }, variant: _desktop);

  testWidgets('点菜单外关闭', (tester) async {
    _installClipboard(tester, text: 'hello');
    await _pumpField(tester);

    await _openByRightClick(tester);
    expect(find.byType(ContextMenuPanel), findsOneWidget);

    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.byType(ContextMenuPanel), findsNothing);
  }, variant: _desktop);

  // 框架自己收菜单的路径（滚动 / 失焦 / 文本变化都走它）：
  // 桥接 widget 被 dispose ⇒ 铜面板得跟着收
  testWidgets('框架收菜单时铜面板跟着收', (tester) async {
    _installClipboard(tester, text: 'hello');
    await _pumpField(tester);

    await _openByRightClick(tester);
    expect(find.byType(ContextMenuPanel), findsOneWidget);

    _state(tester).hideToolbar();
    await tester.pumpAndSettle();
    expect(find.byType(ContextMenuPanel), findsNothing);
  }, variant: _desktop);

  // 回归位：第一个框的收尾（dispose → 延迟收）不能把第二个框刚开的菜单收掉，
  // 也不能在 dispose 里直接收（那时整棵树锁着，会撞「widget tree was locked」）
  testWidgets('右键另一个输入框：菜单跟过去，不被上一个框的收尾带走', (tester) async {
    _installClipboard(tester, text: 'hello');
    final first = TextEditingController(text: 'hello world');
    final second = TextEditingController(text: 'hello world');
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          brightness: Brightness.dark,
          extensions: const [AppColors.dark],
        ),
        home: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 320,
                  child: OutlinedTextField(controller: first),
                ),
                SizedBox(
                  width: 320,
                  child: OutlinedTextField(controller: second),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(EditableText);
    await tester.tapAt(
      tester.getRect(fields.at(0)).center,
      buttons: kSecondaryButton,
    );
    await tester.pumpAndSettle();
    expect(find.byType(ContextMenuPanel), findsOneWidget);

    await tester.tapAt(
      tester.getRect(fields.at(1)).center,
      buttons: kSecondaryButton,
    );
    await tester.pumpAndSettle();
    // 第二个框的菜单还在：第一个框的 dispose 只该收自己那份
    expect(find.byType(ContextMenuPanel), findsOneWidget);
    expect(find.text('粘贴'), findsOneWidget);
  }, variant: _desktop);
}
