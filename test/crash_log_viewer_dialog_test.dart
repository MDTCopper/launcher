import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/dialog/game_log_dialog.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

Widget _buildHost({
  required Size size,
  required Widget Function(BuildContext) builder,
}) {
  return MediaQuery(
    data: MediaQueryData(size: size, disableAnimations: true),
    child: MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildTheme(Brightness.dark, ThemeColor.copper),
      home: Scaffold(body: Builder(builder: builder)),
    ),
  );
}

Future<BuildContext> _pumpHost(
  WidgetTester tester, {
  Size size = const Size(1280, 720),
}) async {
  late BuildContext capturedContext;
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    _buildHost(
      size: size,
      builder: (context) {
        capturedContext = context;
        return const SizedBox.shrink();
      },
    ),
  );
  return capturedContext;
}

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('crash_log_viewer_test_');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      try {
        tempDir.deleteSync(recursive: true);
      } on FileSystemException {
        // 忽略 Windows 临时目录释放延迟
      }
    }
  });

  testWidgets('单文件崩溃日志查看器正确读取内容、支持复制且 360px 窄屏零溢出', (tester) async {
    final file = File(p.join(tempDir.path, 'crash-2026-12-08.txt'))
      ..writeAsStringSync('java.lang.OutOfMemoryError: Java heap space');

    String? copiedText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText = (call.arguments as Map)['text'] as String?;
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

    final ctx = await _pumpHost(tester, size: const Size(360, 720));
    final future = showCrashLogsDialog(
      ctx,
      directoryPath: tempDir.path,
      files: [file],
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('崩溃日志'), findsOneWidget);
    expect(find.text('crash-2026-12-08.txt'), findsOneWidget);
    expect(
      find.text('java.lang.OutOfMemoryError: Java heap space'),
      findsOneWidget,
    );
    expect(find.byType(CuSelect<String>), findsNothing);

    await tester.tap(find.text('复制'));
    await tester.pump();
    expect(copiedText, equals('java.lang.OutOfMemoryError: Java heap space'));

    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();
    await future;
  });

  testWidgets('多文件崩溃日志查看器默认选首份、支持 CuSelect 切换与错误兜底', (tester) async {
    final file1 = File(p.join(tempDir.path, 'crash-latest.txt'))
      ..writeAsStringSync('LATEST CRASH STACK');
    final file2 = File(p.join(tempDir.path, 'crash-older.txt'))
      ..writeAsStringSync('OLDER CRASH STACK');
    final missing = File(p.join(tempDir.path, 'crash-missing.txt'));

    final ctx = await _pumpHost(tester, size: const Size(1280, 720));
    final future = showCrashLogsDialog(
      ctx,
      directoryPath: tempDir.path,
      files: [file1, file2, missing],
    );
    await tester.pumpAndSettle();

    expect(find.byType(CuSelect<String>), findsOneWidget);
    expect(find.text('LATEST CRASH STACK'), findsOneWidget);

    // 切换到第二份日志
    await tester.tap(find.byType(CuSelect<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('crash-older.txt').last);
    await tester.pumpAndSettle();
    expect(find.text('OLDER CRASH STACK'), findsOneWidget);

    // 切换到不存在的文件给出友好错误提示
    await tester.tap(find.byType(CuSelect<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('crash-missing.txt').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('读取崩溃日志失败'), findsOneWidget);

    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();
    await future;
  });
}
