import 'dart:io';

import 'package:copper_launcher/data/mindustry/settings/key_code.dart';
import 'package:copper_launcher/data/mindustry/settings/keybind_metadata.dart';
import 'package:copper_launcher/data/mindustry/settings/keybind_settings.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/pages/setting/game/keybind_panel.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/util/window_ime.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'cloud_fixtures.dart';

/// 键位面板的交互冒烟：点键位 → 捕获弹窗 → 按一个键 → 写进 settings.bin
void main() {
  late Directory root;
  late Mindustry version;

  setUp(() {
    root = Directory.systemTemp.createTempSync('keybind_panel');
    version = fixtureVersion(root);
    Directory(p.join(version.dataPath)).createSync(recursive: true);
    // 用例共享进程：上一次没走完的输入法摘除会漏到下一次
    WindowIme.resetForTesting();
  });

  tearDown(() {
    // 刚写完的文件在 Windows 上偶尔还被占用，删不掉就留给系统临时目录
    try {
      if (root.existsSync()) root.deleteSync(recursive: true);
    } on FileSystemException {
      // 忽略
    }
  });

  Future<void> pumpPanel(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData(extensions: [AppColors.dark]),
        home: Scaffold(
          body: SingleChildScrollView(
            child: KeybindPanel(version: version, specs: keybindCatalogV8),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// 打开某个键位的捕获弹窗；[label] 是当前显示的键名
  Future<void> openCapture(WidgetTester tester, String label) async {
    final chip = find.text(label);
    expect(chip, findsOneWidget);
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.text('请按一个键'), findsOneWidget);
  }

  /// 等写盘完成（真实 IO 要用 runAsync 放行，再 pump 让 setState 落地）
  Future<MindustryKeybindValue?> waitForWrite(
    WidgetTester tester,
    String name,
  ) async {
    final path = version.settingPath;
    for (var attempt = 0; attempt < 30; attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      if (File(path).existsSync()) {
        final value = MindustrySettings.fromFile(path).keybindValue(name);
        if (value != null) return value;
      }
    }
    return null;
  }

  /// 等写盘把某个键位清掉
  Future<bool> waitForCleared(WidgetTester tester, String name) async {
    final path = version.settingPath;
    for (var attempt = 0; attempt < 30; attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      if (File(path).existsSync() &&
          MindustrySettings.fromFile(path).keybindValue(name) == null) {
        return true;
      }
    }
    return false;
  }

  testWidgets('点键位、按一个键：settings.bin 里写入新键位', (tester) async {
    await pumpPanel(tester);
    await openCapture(tester, 'Space');

    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.pumpAndSettle();

    final value = await waitForWrite(tester, 'pause');
    expect(value, isNotNull, reason: '按键后没有写进 settings.bin');
    await tester.pumpAndSettle();

    expect(value?.key, mindustryKeyCodeNamed('k')!.ordinal);
    expect(find.text('K'), findsOneWidget);
  });

  testWidgets('按 Enter 也能绑定（不会被取消按钮抢走）', (tester) async {
    await pumpPanel(tester);
    await openCapture(tester, 'Escape');

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    final value = await waitForWrite(tester, 'menu');
    expect(value, isNotNull, reason: 'Enter 被弹窗里的按钮吃掉了');
    expect(value?.key, mindustryKeyCodeNamed('enter')!.ordinal);
  });

  testWidgets('捕获弹窗里点取消：不写文件', (tester) async {
    await pumpPanel(tester);
    await openCapture(tester, 'Space');

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    expect(find.text('请按一个键'), findsNothing);
    expect(File(version.settingPath).existsSync(), isFalse);
  });

  testWidgets('按住取消的同时按 Ctrl：不能连关两层（黑屏）', (tester) async {
    await pumpPanel(tester);
    await openCapture(tester, 'Space');

    // 按住「取消」不放
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('取消')),
    );
    await tester.pump();

    // 这时按 Ctrl：弹窗按「捕获到键」关掉
    await tester.sendKeyEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();

    // 松手：取消按钮的 onTap 也会想关一次
    await gesture.up();
    await tester.pumpAndSettle();

    // 只允许关掉弹窗，底下的键位面板必须还在
    expect(find.text('请按一个键'), findsNothing);
    expect(find.byType(KeybindPanel), findsOneWidget);
  });

  testWidgets('先点取消、退出动画里再按 Ctrl：也不能多关', (tester) async {
    await pumpPanel(tester);
    await openCapture(tester, 'Space');

    await tester.tap(find.text('取消'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.sendKeyEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(find.text('请按一个键'), findsNothing);
    expect(find.byType(KeybindPanel), findsOneWidget);
  });

  testWidgets('先按 Ctrl、退出动画里再点取消：也不能多关', (tester) async {
    await pumpPanel(tester);
    await openCapture(tester, 'Space');

    await tester.sendKeyEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('取消'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.text('请按一个键'), findsNothing);
    expect(find.byType(KeybindPanel), findsOneWidget);
  });

  testWidgets('输入法送来的 Process 键被忽略，不会绑成别的', (tester) async {
    await pumpPanel(tester);
    await openCapture(tester, 'Space');

    // Process 是输入法拦键时送的逻辑键，事件模拟器没有对应的物理键，直接派发
    HardwareKeyboard.instance.handleKeyEvent(
      KeyDownEvent(
        physicalKey: PhysicalKeyboardKey.keyA,
        logicalKey: LogicalKeyboardKey.process,
        timeStamp: Duration.zero,
      ),
    );
    HardwareKeyboard.instance.handleKeyEvent(
      KeyUpEvent(
        physicalKey: PhysicalKeyboardKey.keyA,
        logicalKey: LogicalKeyboardKey.process,
        timeStamp: Duration.zero,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('请按一个键'), findsOneWidget);
    expect(find.text('这个键不能绑定，换一个试试'), findsNothing);
    expect(File(version.settingPath).existsSync(), isFalse);
  });

  testWidgets('打开捕获弹窗会收起输入法', (tester) async {
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.textInput, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.textInput, null);
    });

    await pumpPanel(tester);
    await openCapture(tester, 'Space');

    expect(calls, contains('TextInput.hide'));
  });

  testWidgets('捕获期间摘掉窗口输入法，关掉后挂回去', (tester) async {
    WindowIme.debugIsWindowsOverride = true;
    addTearDown(WindowIme.resetForTesting);
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    const channel = MethodChannel('io.github.copper.launcher/window_ime');
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return call.method == 'detach' ? true : null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
    });

    await pumpPanel(tester);
    await openCapture(tester, 'Space');
    expect(calls, contains('detach'));

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(calls, contains('restore'));
  });

  testWidgets('绑定后这个键的「恢复默认」立即可点', (tester) async {
    await pumpPanel(tester);
    await openCapture(tester, 'Space');
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.pumpAndSettle();
    expect(await waitForWrite(tester, 'pause'), isNotNull);

    final row = find
        .ancestor(of: find.text('暂停'), matching: find.byType(Row))
        .first;
    await tester.ensureVisible(row);
    final resetIcon = find.descendant(
      of: row,
      matching: find.byIcon(CuIcons.history),
    );
    expect(resetIcon, findsOneWidget);

    await tester.tap(resetIcon);
    await tester.pumpAndSettle();

    expect(
      await waitForCleared(tester, 'pause'),
      isTrue,
      reason: '绑定之后重置按钮点不动',
    );
    await tester.pumpAndSettle();
    expect(find.text('Space'), findsOneWidget);
  });

  testWidgets('绑定后「全部恢复默认」立即可点', (tester) async {
    await pumpPanel(tester);
    await openCapture(tester, 'Space');
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.pumpAndSettle();
    expect(await waitForWrite(tester, 'pause'), isNotNull);

    final resetAll = find.text('全部恢复默认');
    await tester.ensureVisible(resetAll);
    await tester.tap(resetAll);
    await tester.pumpAndSettle();
    // 轻量二次确认：气泡里带确认按钮，点它才真正恢复
    expect(find.text('确认恢复默认'), findsOneWidget);
    await tester.tap(find.text('确认恢复默认'));
    await tester.pumpAndSettle();

    expect(
      await waitForCleared(tester, 'pause'),
      isTrue,
      reason: '绑定之后「全部恢复默认」点不动',
    );
  });
}
