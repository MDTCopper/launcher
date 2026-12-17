import 'dart:ui' show PointerDeviceKind;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 检查指定 [CuPressable] 当前是否正在绘制非零 alpha 的悬停覆盖层
bool _hasVisibleHoverOverlay(WidgetTester tester, Key pressableKey) {
  final pressableFinder = find.byKey(pressableKey);
  final colors = AppColors.of(tester.element(pressableFinder));
  final targetColor = colors.highBackgroundOnCard;

  // 只看属于当前 pressable 自身第一层 Stack 里的 DecoratedBox（不深入子 pressable）
  final stackFinder = find.descendant(
    of: pressableFinder,
    matching: find.byType(Stack),
  );
  if (stackFinder.evaluate().isEmpty) return false;

  // 自身 feedbackLayers 是 ClipRRect -> Stack -> Positioned.fill -> AnimatedBuilder -> Stack
  // 其中第 2 个 Stack 即 feedbackLayers 的内部 Stack
  final feedbackStack = stackFinder.at(1);
  final decoratedBoxes = find.descendant(
    of: feedbackStack,
    matching: find.byType(DecoratedBox),
  );
  for (final element in decoratedBoxes.evaluate()) {
    final box = element.widget as DecoratedBox;
    final dec = box.decoration;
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
  testWidgets('嵌套交互组件悬停隔离：悬停上层按钮时，底层行让出悬停显色，移回后恢复', (
    tester,
  ) async {
    const outerKey = ValueKey('outer-row');
    const innerKey = ValueKey('inner-btn');

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              height: 64,
              child: CuPressable(
                key: outerKey,
                onTap: () {},
                child: Row(
                  children: [
                    const Expanded(child: Text('版本条目')),
                    CuPressable(
                      key: innerKey,
                      onTap: () {},
                      padding: const EdgeInsets.all(8),
                      child: const Icon(Icons.star_outline),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);
    await gesture.addPointer(location: Offset.zero);
    await tester.pump();

    // 1. 悬停在底层行空白区：底层显悬停色，上层不显
    final outerRect = tester.getRect(find.byKey(outerKey));
    await gesture.moveTo(Offset(outerRect.left + 20, outerRect.center.dy));
    await tester.pumpAndSettle();
    expect(_hasVisibleHoverOverlay(tester, outerKey), isTrue);
    expect(_hasVisibleHoverOverlay(tester, innerKey), isFalse);

    // 2. 移入上层按钮：底层让出悬停显色，上层清晰显示悬停反馈
    final innerCenter = tester.getCenter(find.byKey(innerKey));
    await gesture.moveTo(innerCenter);
    await tester.pumpAndSettle();
    expect(_hasVisibleHoverOverlay(tester, outerKey), isFalse);
    expect(_hasVisibleHoverOverlay(tester, innerKey), isTrue);

    // 3. 移回底层行空白区：底层恢复悬停显色，上层退出悬停
    await gesture.moveTo(Offset(outerRect.left + 20, outerRect.center.dy));
    await tester.pumpAndSettle();
    expect(_hasVisibleHoverOverlay(tester, outerKey), isTrue);
    expect(_hasVisibleHoverOverlay(tester, innerKey), isFalse);
  });

  testWidgets('悬停禁用态内层按钮不抑制底层悬停；悬停内层 CuSwitch / CuIconButton 时抑制底层悬停', (
    tester,
  ) async {
    const outerKey = ValueKey('outer-row');
    const disabledBtnKey = ValueKey('disabled-btn');
    const iconBtnKey = ValueKey('icon-btn');
    const switchKey = ValueKey('inner-switch');

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              height: 64,
              child: CuPressable(
                key: outerKey,
                onTap: () {},
                child: Row(
                  children: [
                    const Expanded(child: Text('模组行')),
                    CuPressable(
                      key: disabledBtnKey,
                      enabled: false,
                      onTap: () {},
                      padding: const EdgeInsets.all(8),
                      child: const Text('禁用'),
                    ),
                    CuIconButton(
                      key: iconBtnKey,
                      icon: Icons.more_horiz,
                      onTap: () {},
                    ),
                    CuSwitch(
                      key: switchKey,
                      value: true,
                      onChanged: (_) {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);
    await gesture.addPointer(location: Offset.zero);
    await tester.pump();

    // 悬停禁用内层按钮：底层仍保持悬停
    await gesture.moveTo(tester.getCenter(find.byKey(disabledBtnKey)));
    await tester.pumpAndSettle();
    expect(_hasVisibleHoverOverlay(tester, outerKey), isTrue);

    // 悬停可用 CuIconButton：底层让出悬停
    await gesture.moveTo(tester.getCenter(find.byKey(iconBtnKey)));
    await tester.pumpAndSettle();
    expect(_hasVisibleHoverOverlay(tester, outerKey), isFalse);

    // 悬停可用 CuSwitch：底层让出悬停
    await gesture.moveTo(tester.getCenter(find.byKey(switchKey)));
    await tester.pumpAndSettle();
    expect(_hasVisibleHoverOverlay(tester, outerKey), isFalse);
  });

  testWidgets('悬停中的内层按钮被卸载后，底层悬停计数自动归零并恢复悬停', (
    tester,
  ) async {
    const outerKey = ValueKey('outer-row');
    const innerKey = ValueKey('inner-btn');
    var showInner = true;
    late StateSetter setHostState;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              return Center(
                child: SizedBox(
                  width: 320,
                  height: 64,
                  child: CuPressable(
                    key: outerKey,
                    onTap: () {},
                    child: Row(
                      children: [
                        const Expanded(child: Text('条目')),
                        if (showInner)
                          CuPressable(
                            key: innerKey,
                            onTap: () {},
                            padding: const EdgeInsets.all(8),
                            child: const Icon(Icons.delete_outline),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);
    await gesture.addPointer(location: Offset.zero);
    await tester.pump();

    // 悬停内层按钮：底层让出
    await gesture.moveTo(tester.getCenter(find.byKey(innerKey)));
    await tester.pumpAndSettle();
    expect(_hasVisibleHoverOverlay(tester, outerKey), isFalse);

    // 卸载内层按钮：底层计数自动归零，立刻恢复悬停
    setHostState(() => showInner = false);
    await tester.pumpAndSettle();
    expect(_hasVisibleHoverOverlay(tester, outerKey), isTrue);
  });
}
