import 'dart:async';

import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/l10n/locale_switch_blackout.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('黑屏转场期间拦截点击与按键，完全黑屏后才执行切换，结束后恢复交互', (tester) async {
    final hostKey = GlobalKey<LocaleSwitchBlackoutHostState>();
    var buttonTapCount = 0;
    var applyCount = 0;
    var keyEventsSeenByChild = 0;
    var currentLabel = '中文';

    await tester.pumpWidget(
      MaterialApp(
        home: LocaleSwitchBlackoutHost(
          key: hostKey,
          fadeInDuration: const Duration(milliseconds: 200),
          holdDuration: const Duration(milliseconds: 100),
          fadeOutDuration: const Duration(milliseconds: 200),
          child: StatefulBuilder(
            builder: (context, setState) {
              return Focus(
                autofocus: true,
                onKeyEvent: (_, _) {
                  keyEventsSeenByChild++;
                  return KeyEventResult.handled;
                },
                child: Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      key: const ValueKey('targetButton'),
                      onPressed: () {
                        buttonTapCount++;
                        setState(() {});
                      },
                      child: Text(currentLabel),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    // 转场前可以正常点击
    await tester.tap(find.byKey(const ValueKey('targetButton')));
    await tester.pump();
    expect(buttonTapCount, 1);

    // 触发黑屏转场
    final future = hostKey.currentState!.runTransition(() {
      applyCount++;
      currentLabel = 'English';
    });
    await tester.pump();

    expect(hostKey.currentState!.isTransitioning, isTrue);
    expect(
      find.byKey(const ValueKey('localeSwitchBlackoutBarrier')),
      findsOneWidget,
    );

    // 淡入中段：尚未执行切换回调，点击与按键均被拦截，重复触发也被忽略
    await tester.pump(const Duration(milliseconds: 100));
    expect(applyCount, 0);

    await tester.tap(
      find.byKey(const ValueKey('targetButton')),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(buttonTapCount, 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(keyEventsSeenByChild, 0);

    // 转场中重复调用会被忽略
    unawaited(
      hostKey.currentState!.runTransition(() {
        applyCount += 100;
      }),
    );

    // 推进到完全黑屏之后，回调执行一次
    await tester.pump(const Duration(milliseconds: 120));
    expect(applyCount, 1);
    expect(hostKey.currentState!.isTransitioning, isTrue);

    // 保持期间仍不可点击
    await tester.tap(
      find.byKey(const ValueKey('targetButton')),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(buttonTapCount, 1);

    // 完成保持 + 淡出，转场结束并恢复交互
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 250));
    await future;
    await tester.pump();

    expect(hostKey.currentState!.isTransitioning, isFalse);
    expect(
      find.byKey(const ValueKey('localeSwitchBlackoutBarrier')),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey('targetButton')));
    await tester.pump();
    expect(buttonTapCount, 2);
  });

  test('横屏隐藏状态栏本地化标题已更新', () {
    final zh = lookupAppLocalizations(const Locale('zh'));
    final en = lookupAppLocalizations(const Locale('en'));
    expect(zh.launcherSettingFullscreenTitle, '横屏隐藏状态栏');
    expect(zh.launcherSettingFullscreenDesc, contains('竖屏不可修改'));
    expect(en.launcherSettingFullscreenTitle, 'Hide Status Bar in Landscape');
  });
}
