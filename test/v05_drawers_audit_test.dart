import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/avatar/user_avatar.dart';
import 'package:copper_launcher/ui/shell/app_shell.dart';
import 'package:copper_launcher/ui/shell/drawer/info_drawer.dart';
import 'package:copper_launcher/ui/shell/drawer/log_list.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _DemoTask extends Task {
  _DemoTask({
    required super.id,
    required this.title,
    required TaskStatus initialStatus,
    double? initialProgress,
    this.autoComplete = false,
  }) {
    status = initialStatus;
    progress = initialProgress;
  }

  final String title;
  final bool autoComplete;
  Completer<void>? _completer;

  @override
  TaskIcon get displayIcon => TaskIcon.cloudDownload;

  @override
  String get displayTitle => title;

  @override
  Future<void> runTask() async {
    if (autoComplete) {
      status = TaskStatus.completed;
      progress = 1.0;
      return;
    }
    _completer = Completer<void>();
    await _completer!.future;
  }

  @override
  void cancel() {
    super.cancel();
    if (_completer != null && !_completer!.isCompleted) {
      _completer!.complete();
    }
  }
}

Future<void> _loadFontsIfRendering() async {
  if (Platform.environment['RENDER_SHOTS_DIR'] == null) return;
  final cjk = File('/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc');
  if (cjk.existsSync()) {
    await (FontLoader('TestCJK')
          ..addFont(Future.value(ByteData.sublistView(cjk.readAsBytesSync()))))
        .load();
  }
  final icons = File('assets/fonts/copper_icons.ttf');
  if (icons.existsSync()) {
    await (FontLoader('CopperIcons')
          ..addFont(
            Future.value(ByteData.sublistView(icons.readAsBytesSync())),
          ))
        .load();
  }
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String filename,
) async {
  final outDir = Platform.environment['RENDER_SHOTS_DIR'];
  if (outDir == null || outDir.isEmpty) return;
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 2.0);
  final bytes = await tester.runAsync(() async {
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  });
  if (bytes == null) return;
  final dir = Directory(outDir);
  if (!dir.existsSync()) dir.createSync(recursive: true);
  File('$outDir/$filename').writeAsBytesSync(bytes);
}

ThemeData _buildTheme() {
  final useCjk = Platform.environment['RENDER_SHOTS_DIR'] != null;
  final base = buildTheme(Brightness.dark, ThemeColor.copper);
  return useCjk
      ? base.copyWith(textTheme: base.textTheme.apply(fontFamily: 'TestCJK'))
      : base;
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tempDir = await Directory.systemTemp.createTemp('v05_drawers_audit_');
    AppPaths.overrideForTesting(tempDir.path);
    await initAppConfig();
    await _loadFontsIfRendering();
  });

  tearDownAll(() async {
    taskManager.debugReset();
    TaskLogManager.removeAll();
    if (tempDir.existsSync()) {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    }
  });

  testWidgets('Audit left & right drawers on 360px and 1280px', (tester) async {
    taskManager.debugReset();
    TaskLogManager.removeAll();
    InfoList.debugResetTab();

    final t1 = _DemoTask(
      id: 'demo_dl_1',
      title: '下载 Mindustry v146.0',
      initialStatus: TaskStatus.process,
      initialProgress: 0.64,
    );
    final t2 = _DemoTask(
      id: 'demo_mod_2',
      title: '安装 Mod：Exogenesis',
      initialStatus: TaskStatus.completed,
      initialProgress: 1.0,
      autoComplete: true,
    );
    addTask(t1);
    addTask(t2);
    TaskLogManager.addLog(LogEntry(LogType.info, '正在检查更新与镜像节点…'));
    TaskLogManager.addLog(LogEntry(LogType.success, 'Mindustry v146 校验通过'));
    TaskLogManager.addLog(LogEntry(LogType.warning, '直连 GitHub 超时，已切换镜像节点'));
    TaskLogManager.addLog(LogEntry(LogType.error, '拉取 Mod 列表失败：连接被重置'));

    for (final cfg in [
      (tag: 'narrow_360', size: const Size(360, 720)),
      (tag: 'wide_1280', size: const Size(1280, 720)),
    ]) {
      tester.view.physicalSize = cfg.size;
      tester.view.devicePixelRatio = 1.0;

      final boundaryKey = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: _buildTheme(),
          home: RepaintBoundary(key: boundaryKey, child: const AppShell()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final scaffold = tester.state<ScaffoldState>(find.byType(Scaffold));

      // 1. Open Left Drawer (Account)
      scaffold.openDrawer();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      await _capture(tester, boundaryKey, 'drawer_left_${cfg.tag}.png');
      scaffold.closeDrawer();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // 2. Open Right Drawer (Tasks tab)
      InfoList.debugResetTab();
      scaffold.openEndDrawer();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      await _capture(tester, boundaryKey, 'drawer_right_tasks_${cfg.tag}.png');

      // 3. Switch to Logs tab
      await tester.tap(
        find.ancestor(
          of: find.text('日志').first,
          matching: find.byType(InkWell),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      await _capture(tester, boundaryKey, 'drawer_right_logs_${cfg.tag}.png');

      scaffold.closeEndDrawer();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
    }

    t1.cancel();
    taskManager.debugReset();
    TaskLogManager.removeAll();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    tester.view.reset();
  });

  test('UserAvatar.sizedUrl scales by DPR and keeps query params intact', () {
    const base = 'https://bbs.example.com/u/1.png';
    // 1x: 40px -> 64, 80px -> 128, 160px -> original (no size param)
    expect(
      UserAvatar.sizedUrl(base, 40, devicePixelRatio: 1.0),
      'https://bbs.example.com/u/1.png?size=64',
    );
    expect(
      UserAvatar.sizedUrl(base, 80, devicePixelRatio: 1.0),
      'https://bbs.example.com/u/1.png?size=128',
    );
    expect(
      UserAvatar.sizedUrl(base, 160, devicePixelRatio: 1.0),
      'https://bbs.example.com/u/1.png',
    );
    // 3x mobile phone: 40dp -> 120px -> 128; 48dp -> 144px -> original
    expect(
      UserAvatar.sizedUrl(base, 40, devicePixelRatio: 3.0),
      'https://bbs.example.com/u/1.png?size=128',
    );
    expect(
      UserAvatar.sizedUrl(base, 48, devicePixelRatio: 3.0),
      'https://bbs.example.com/u/1.png',
    );
    // Preserves existing query params and replaces stale ?size=32
    expect(
      UserAvatar.sizedUrl(
        'https://bbs.example.com/u/1.png?v=2&size=32',
        40,
        devicePixelRatio: 3.0,
      ),
      'https://bbs.example.com/u/1.png?v=2&size=128',
    );
    expect(
      UserAvatar.sizedUrl(
        'https://bbs.example.com/u/1.png?v=2&size=32',
        48,
        devicePixelRatio: 3.0,
      ),
      'https://bbs.example.com/u/1.png?v=2',
    );
  });

  testWidgets('TaskLogList supports multi-select log level filtering', (
    tester,
  ) async {
    TaskLogManager.removeAll();
    TaskLogManager.addLog(LogEntry(LogType.info, 'INFO_MSG_A'));
    TaskLogManager.addLog(LogEntry(LogType.success, 'SUCCESS_MSG_B'));
    TaskLogManager.addLog(LogEntry(LogType.warning, 'WARN_MSG_C'));
    TaskLogManager.addLog(LogEntry(LogType.error, 'ERR_MSG_D'));

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: _buildTheme(),
        home: const Scaffold(body: TaskLogList()),
      ),
    );
    await tester.pumpAndSettle();

    // Initially all 4 visible
    expect(find.text('INFO_MSG_A'), findsOneWidget);
    expect(find.text('WARN_MSG_C'), findsOneWidget);
    expect(find.text('ERR_MSG_D'), findsOneWidget);

    // Select Warning only
    await tester.tap(find.text('警告'));
    await tester.pumpAndSettle();
    expect(find.text('WARN_MSG_C'), findsOneWidget);
    expect(find.text('INFO_MSG_A'), findsNothing);
    expect(find.text('ERR_MSG_D'), findsNothing);

    // Also select Error -> both Warning and Error visible
    await tester.tap(find.text('错误'));
    await tester.pumpAndSettle();
    expect(find.text('WARN_MSG_C'), findsOneWidget);
    expect(find.text('ERR_MSG_D'), findsOneWidget);
    expect(find.text('INFO_MSG_A'), findsNothing);

    // Tap "全部" to clear filter
    await tester.tap(find.text('全部'));
    await tester.pumpAndSettle();
    expect(find.text('INFO_MSG_A'), findsOneWidget);
    expect(find.text('SUCCESS_MSG_B'), findsOneWidget);
    expect(find.text('WARN_MSG_C'), findsOneWidget);
    expect(find.text('ERR_MSG_D'), findsOneWidget);

    TaskLogManager.removeAll();
  });
}
