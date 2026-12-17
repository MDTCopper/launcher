import 'dart:ui' show PointerDeviceKind;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 检查 [CuTextField] 自身的悬停底色叠加层是否正在绘制非零 alpha
bool _hasFieldHoverOverlay(WidgetTester tester, Key fieldKey) {
  final fieldFinder = find.byKey(fieldKey);
  final skin = cuSkinOf(tester.element(fieldFinder));
  final targetColor = skin.hoverOn(skin.sunken);

  // _buildFieldBox 内的第 1 个 Stack 即外框 Stack；其直接子级 AnimatedBuilder 里的 DecoratedBox 为悬停层
  final boxStack = find
      .descendant(of: fieldFinder, matching: find.byType(Stack))
      .first;
  final decoratedBoxes = find.descendant(
    of: boxStack,
    matching: find.byType(DecoratedBox),
  );
  for (final element in decoratedBoxes.evaluate()) {
    // 跳过内层 CuPressable 里的 DecoratedBox
    if (find
        .ancestor(
          of: find.byWidget(element.widget),
          matching: find.byType(CuPressable),
        )
        .evaluate()
        .isNotEmpty) {
      continue;
    }
    final dec = (element.widget as DecoratedBox).decoration;
    if (dec is BoxDecoration && dec.color != null) {
      final c = dec.color!;
      if (c.a > 0.05 &&
          (c.r - targetColor.r).abs() < 0.05 &&
          (c.g - targetColor.g).abs() < 0.05 &&
          (c.b - targetColor.b).abs() < 0.05) {
        return true;
      }
    }
  }
  return false;
}

/// 检查指定 [CuPressable] 当前是否正在绘制非零 alpha 的悬停覆盖层
bool _hasPressableHoverOverlay(WidgetTester tester, Key pressableKey) {
  final pressableFinder = find.byKey(pressableKey);
  final colors = AppColors.of(tester.element(pressableFinder));
  final targetColor = colors.highBackgroundOnCard;

  final stackFinder = find.descendant(
    of: pressableFinder,
    matching: find.byType(Stack),
  );
  if (stackFinder.evaluate().length < 2) return false;
  final feedbackStack = stackFinder.at(1);
  final decoratedBoxes = find.descendant(
    of: feedbackStack,
    matching: find.byType(DecoratedBox),
  );
  for (final element in decoratedBoxes.evaluate()) {
    final dec = (element.widget as DecoratedBox).decoration;
    if (dec is BoxDecoration && dec.color != null) {
      final c = dec.color!;
      if (c.a > 0.05 &&
          (c.r - targetColor.r).abs() < 0.05 &&
          (c.g - targetColor.g).abs() < 0.05 &&
          (c.b - targetColor.b).abs() < 0.05) {
        return true;
      }
    }
  }
  return false;
}

void main() {
  testWidgets('CuTextField 悬停隔离：悬停可点后缀按钮时外框让出悬停显色，移回/卸载后恢复', (
    tester,
  ) async {
    const fieldKey = ValueKey('search-field');
    const clearKey = ValueKey('clear-btn');
    final controller = TextEditingController(text: 'hello');
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: StatefulBuilder(
                builder: (context, setState) => CuTextField(
                  key: fieldKey,
                  controller: controller,
                  hint: '搜索',
                  suffix: controller.text.isEmpty
                      ? null
                      : CuPressable(
                          key: clearKey,
                          onTap: () => setState(() => controller.clear()),
                          padding: const EdgeInsets.all(4),
                          child: const Icon(Icons.close, size: 16),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);

    // 1. 悬停输入框主体 -> 外框显示悬停底色
    final fieldRect = tester.getRect(find.byKey(fieldKey));
    await gesture.moveTo(Offset(fieldRect.left + 40, fieldRect.center.dy));
    await tester.pumpAndSettle();
    expect(_hasFieldHoverOverlay(tester, fieldKey), isTrue);

    // 2. 移到清除按钮 -> 外框让出悬停底色，清除按钮自身显示悬停反馈
    await gesture.moveTo(tester.getCenter(find.byKey(clearKey)));
    await tester.pumpAndSettle();
    expect(_hasFieldHoverOverlay(tester, fieldKey), isFalse);
    expect(_hasPressableHoverOverlay(tester, clearKey), isTrue);

    // 3. 移回输入框主体 -> 外框恢复悬停底色
    await gesture.moveTo(Offset(fieldRect.left + 40, fieldRect.center.dy));
    await tester.pumpAndSettle();
    expect(_hasFieldHoverOverlay(tester, fieldKey), isTrue);

    // 4. 悬停清除按钮并点击使其从树中卸载 -> 零报错、外框恢复悬停底色
    await gesture.moveTo(tester.getCenter(find.byKey(clearKey)));
    await tester.pumpAndSettle();
    expect(_hasFieldHoverOverlay(tester, fieldKey), isFalse);
    await tester.tap(find.byKey(clearKey));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(clearKey), findsNothing);
    expect(_hasFieldHoverOverlay(tester, fieldKey), isTrue);
  });

  testWidgets('CuTextField 悬停隔离：禁用后缀按钮不抑制外框悬停显色', (tester) async {
    const fieldKey = ValueKey('disabled-suffix-field');
    const disabledSuffixKey = ValueKey('disabled-suffix');

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: CuTextField(
                key: fieldKey,
                hint: '搜索',
                suffix: const CuIconButton(
                  key: disabledSuffixKey,
                  icon: Icons.close,
                  enabled: false,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);

    await gesture.moveTo(tester.getCenter(find.byKey(disabledSuffixKey)));
    await tester.pumpAndSettle();
    expect(_hasFieldHoverOverlay(tester, fieldKey), isTrue);
  });
}
