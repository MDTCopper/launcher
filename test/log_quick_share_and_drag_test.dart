import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/file_drag_out_detector.dart';
import 'package:copper_launcher/ui/dialog/game_log_dialog.dart';
import 'package:copper_launcher/ui/pages/setting/launcher_setting_page.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/util/log_share.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('log_quick_share_');
    AppPaths.overrideForTesting(tempDir.path);
    await initAppConfig();
  });

  tearDown(() {
    AppPaths.overrideForTesting(null);
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('log_share helpers', () {
    test('latestExistingFile 返回存在文件中修改时间最新的一份', () {
      final missing = File(p.join(tempDir.path, 'missing.log'));
      final older = File(p.join(tempDir.path, 'old.log'))..writeAsStringSync('old');
      final newer = File(p.join(tempDir.path, 'new.log'))..writeAsStringSync('new');
      older.setLastModifiedSync(DateTime(2026, 12, 20, 10, 0));
      newer.setLastModifiedSync(DateTime(2026, 12, 27, 12, 0));

      final latest = latestExistingFile([missing, older, newer]);
      expect(latest?.path, newer.path);
    });

    test('copyLogForShare 将日志文件复制到临时目录且内容一致', () {
      final source = File(p.join(tempDir.path, 'latest_test_copy.log'))
        ..writeAsStringSync('hello log');
      final copied = copyLogForShare(source);
      expect(copied.existsSync(), isTrue);
      expect(copied.readAsStringSync(), 'hello log');
      if (copied.path != source.path && copied.existsSync()) {
        copied.deleteSync();
      }
    });
  });

  group('FileDragOutDetector', () {
    testWidgets('鼠标左键短按点击不触发拖拽；移动达到阈值后触发一次 onDragStart', (tester) async {
      final dragStarts = <Offset>[];
      var taps = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: FileDragOutDetector(
                enabled: true,
                onDragStart: dragStarts.add,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => taps++,
                  child: const SizedBox(width: 120, height: 48),
                ),
              ),
            ),
          ),
        ),
      );

      final center = tester.getCenter(find.byType(GestureDetector));

      // 短按点击：只触发 tap，不触发 drag
      final click = await tester.startGesture(
        center,
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryMouseButton,
      );
      await click.moveBy(const Offset(3, 2));
      await click.up();
      await tester.pump();
      expect(taps, 1);
      expect(dragStarts, isEmpty);

      // 拖拽超过 10px：触发一次 onDragStart
      final drag = await tester.startGesture(
        center,
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryMouseButton,
      );
      await drag.moveBy(const Offset(16, 0));
      await drag.moveBy(const Offset(10, 0));
      await drag.up();
      await tester.pump();
      expect(dragStarts, hasLength(1));
    });

    testWidgets('enabled=false 时拖拽不触发回调', (tester) async {
      final dragStarts = <Offset>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: FileDragOutDetector(
                enabled: false,
                onDragStart: dragStarts.add,
                child: const SizedBox(width: 120, height: 48),
              ),
            ),
          ),
        ),
      );

      final center = tester.getCenter(find.byType(SizedBox));
      final drag = await tester.startGesture(
        center,
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryMouseButton,
      );
      await drag.moveBy(const Offset(24, 0));
      await drag.up();
      await tester.pump();
      expect(dragStarts, isEmpty);
    });
  });

  testWidgets('LauncherSettingPage 在桌面端也展示「分享日志」按钮', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1280, 900);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        home: const Scaffold(body: LauncherSettingPage()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    final listScrollable = find
        .descendant(
          of: find.byKey(const PageStorageKey<String>('launcher-setting-scroll')),
          matching: find.byType(Scrollable),
        )
        .first;
    final state = tester.state<ScrollableState>(listScrollable);
    for (var i = 0; i < 6; i++) {
      state.position.jumpTo(state.position.maxScrollExtent);
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('分享日志').evaluate().isNotEmpty) break;
    }

    expect(find.text('分享日志'), findsOneWidget);
  });

  testWidgets('showCrashLogsDialog 渲染「分享日志」按钮且无布局异常', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(960, 720);
    addTearDown(tester.view.reset);

    final logFile = File(p.join(tempDir.path, 'crash-1.txt'))
      ..writeAsStringSync('Crash trace line 1');

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.dark, ThemeColor.copper),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showCrashLogsDialog(
                context,
                directoryPath: tempDir.path,
                files: [logFile],
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('分享日志'), findsOneWidget);
  });
}
