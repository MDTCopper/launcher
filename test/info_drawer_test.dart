import 'dart:async';

import 'package:copper_launcher/core/app_runtime.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/shell/drawer/info_drawer.dart';
import 'package:copper_launcher/ui/shell/drawer/log_list.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeTask extends Task {
  _FakeTask({
    required super.id,
    required this.title,
    TaskStatus initialStatus = TaskStatus.pending,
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

ThemeData _buildTheme({bool dark = true}) => ThemeData(
  brightness: dark ? Brightness.dark : Brightness.light,
  extensions: [
    AppColors.seeded(seed: const Color(0xFFD89148), dark: dark),
  ],
);

Finder _findHint(String hint) => find.byWidgetPredicate(
  (widget) => widget is HintLayer && widget.hint == hint,
);

Widget _buildDrawerHost({
  required GlobalKey<ScaffoldState> scaffoldKey,
  required double drawerWidth,
}) {
  return MaterialApp(
    locale: const Locale('zh'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: _buildTheme(),
    home: Scaffold(
      key: scaffoldKey,
      endDrawer: Drawer(
        width: drawerWidth,
        child: const InfoList(),
      ),
      body: const Center(child: Text('MainPage')),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    AppRuntime.headless = true;
    InfoList.debugResetTab();
    taskManager.debugReset();
    TaskLogManager.removeAll();
  });

  tearDown(() {
    InfoList.debugResetTab();
    taskManager.debugReset();
    TaskLogManager.removeAll();
  });

  group('InfoList drawer open/close & tab switching', () {
    testWidgets('close button shows and closes endDrawer on 360x450 narrow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 450);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final scaffoldKey = GlobalKey<ScaffoldState>();
      await tester.pumpWidget(
        _buildDrawerHost(scaffoldKey: scaffoldKey, drawerWidth: 360.0),
      );

      scaffoldKey.currentState!.openEndDrawer();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 550));

      expect(scaffoldKey.currentState!.isEndDrawerOpen, isTrue);
      expect(_findHint('关闭抽屉 / 返回'), findsOneWidget);
      expect(find.byType(Tooltip), findsNothing);

      await tester.tap(_findHint('关闭抽屉 / 返回'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(scaffoldKey.currentState!.isEndDrawerOpen, isFalse);
      expect(tester.takeException(), isNull);
    });

    for (final desktopCase in [
      (name: '880x495', size: const Size(880, 495), drawerWidth: 440.0),
      (name: '1280x720', size: const Size(1280, 720), drawerWidth: 537.6),
    ]) {
      testWidgets(
        'hides close button and closes via Escape on ${desktopCase.name}',
        (tester) async {
          tester.view.physicalSize = desktopCase.size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          final scaffoldKey = GlobalKey<ScaffoldState>();
          await tester.pumpWidget(
            _buildDrawerHost(
              scaffoldKey: scaffoldKey,
              drawerWidth: desktopCase.drawerWidth,
            ),
          );

          scaffoldKey.currentState!.openEndDrawer();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 550));

          expect(scaffoldKey.currentState!.isEndDrawerOpen, isTrue);
          expect(_findHint('关闭抽屉 / 返回'), findsNothing);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));

          expect(scaffoldKey.currentState!.isEndDrawerOpen, isFalse);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('switches between 任务 and 日志 tabs via SectionStage', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final scaffoldKey = GlobalKey<ScaffoldState>();
      await tester.pumpWidget(
        _buildDrawerHost(scaffoldKey: scaffoldKey, drawerWidth: 520),
      );

      scaffoldKey.currentState!.openEndDrawer();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 550));

      expect(find.byType(SectionStage), findsOneWidget);
      // Default tab is 任务 (empty state)
      expect(find.text('暂无任务'), findsOneWidget);

      await tester.tap(
        find.ancestor(
          of: find.text('日志').first,
          matching: find.byType(InkWell),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 550));
      expect(find.text('暂无运行日志'), findsOneWidget);

      await tester.tap(
        find.ancestor(
          of: find.text('任务').first,
          matching: find.byType(InkWell),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 550));
      expect(find.text('暂无任务'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Header inline alignment & CuSegment stretch', () {
    testWidgets(
      'title and CuSegment share same row and stretch across 360/420/620',
      (tester) async {
        final segmentWidths = <double>[];

        for (final width in [360.0, 420.0, 620.0]) {
          tester.view.physicalSize = Size(width, 640);
          tester.view.devicePixelRatio = 1.0;

          final runningTask = _FakeTask(
            id: 't-inline-$width',
            title: '下载运行库',
            initialProgress: 0.4,
          );
          addTask(runningTask);

          await tester.pumpWidget(
            MaterialApp(
              locale: const Locale('zh'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: _buildTheme(),
              home: const Scaffold(body: InfoList()),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 550));

          final titleFinder = find.text('任务与日志');
          final segmentFinder = find.byType(CuSegment);
          expect(titleFinder, findsOneWidget);
          expect(segmentFinder, findsOneWidget);

          final titleCenterY = tester.getCenter(titleFinder).dy;
          final segmentRect = tester.getRect(segmentFinder);
          expect((titleCenterY - segmentRect.center.dy).abs(), lessThanOrEqualTo(4.0));

          // Stretches to right edge (12px right padding)
          expect(width - segmentRect.right, closeTo(12.0, 1.0));
          segmentWidths.add(segmentRect.width);

          if (width < 420) {
            expect(_findHint('关闭抽屉 / 返回'), findsOneWidget);
          } else {
            expect(_findHint('关闭抽屉 / 返回'), findsNothing);
          }
          expect(tester.takeException(), isNull);
          taskManager.debugReset();
        }

        expect(segmentWidths[1], greaterThan(segmentWidths[0]));
        expect(segmentWidths[2], greaterThan(segmentWidths[1]));
      },
    );

    testWidgets(
      'disableAnimations: true settles immediately and leaves no pending timers',
      (tester) async {
        tester.view.physicalSize = const Size(620, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: _buildTheme(),
            home: const MediaQuery(
              data: MediaQueryData(
                size: Size(620, 640),
                disableAnimations: true,
              ),
              child: Scaffold(body: InfoList()),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('暂无任务'), findsOneWidget);

        await tester.tap(
          find.ancestor(
            of: find.text('日志').first,
            matching: find.byType(InkWell),
          ),
        );
        await tester.pump();
        expect(find.text('暂无运行日志'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Unmount cleanly without pending timer assertion
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  });

  group('Responsive 0-overflow across 360px, 420px, 620px', () {
    for (final width in [360.0, 420.0, 620.0]) {
      testWidgets('empty states at width $width', (tester) async {
        tester.view.physicalSize = Size(width, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: _buildTheme(),
            home: const Scaffold(body: InfoList()),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('暂无任务'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(
          find.ancestor(
            of: find.text('日志').first,
            matching: find.byType(InkWell),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('暂无运行日志'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('populated tasks and multi-level logs at width $width', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final runningTask = _FakeTask(
          id: 't-run',
          title: '下载 Mindustry v146 核心包与内置运行库资源文件（超长标题省略测试）',
          initialProgress: 0.48,
        );
        final subTask = _FakeTask(
          id: 't-sub',
          title: '校验 SHA256 摘要信息并解压归档',
          initialProgress: 0.75,
        );
        runningTask.attachSubTask(subTask);
        addTask(runningTask);

        final completedTask = _FakeTask(
          id: 't-done',
          title: '安装 Java 21 运行时',
          autoComplete: true,
        );
        addTask(completedTask);

        final failedTask = _FakeTask(
          id: 't-fail',
          title: '同步云端存档与模组配置清单',
          initialProgress: 0.3,
        );
        addTask(failedTask);
        failedTask.status = TaskStatus.failed;
        failedTask.updateDisplay();

        TaskLogManager.addLog(LogEntry(LogType.info, '检查模组更新状态'));
        TaskLogManager.addLog(LogEntry(LogType.success, 'Java 21 运行时校验通过'));
        TaskLogManager.addLog(
          LogEntry(LogType.warning, '镜像节点响应较慢，已自动切换备用线路以保证下载稳定性'),
        );
        TaskLogManager.addLog(
          LogEntry(
            LogType.error,
            '启动失败：找不到游戏可执行文件',
            mono: true,
            detail: 'ExitCode: 1\nPath: C:\\Games\\Mindustry\\Mindustry.jar',
          ),
        );
        TaskLogManager.addLog(
          LogEntry(LogType.info, '下载资源包 (78.4 MB)', progress: 0.64),
        );

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: _buildTheme(),
            home: const Scaffold(body: InfoList()),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        // Verify task badges & actions are rendered with 0 overflow
        expect(find.text('运行中'), findsOneWidget);
        expect(find.text('已完成'), findsOneWidget);
        expect(find.text('失败'), findsOneWidget);
        expect(find.text('清理已完成'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Switch to 日志 tab
        await tester.tap(
          find.ancestor(
            of: find.text('日志').first,
            matching: find.byType(InkWell),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.text('检查模组更新状态'), findsOneWidget);
        expect(find.text('Java 21 运行时校验通过'), findsOneWidget);
        expect(find.text('启动失败：找不到游戏可执行文件'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Switch back to 任务 tab for deterministic next test
        await tester.tap(
          find.ancestor(
            of: find.descendant(
              of: find.byType(CuSegment),
              matching: find.textContaining('任务'),
            ).first,
            matching: find.byType(InkWell),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(tester.takeException(), isNull);
        taskManager.debugReset();
      });
    }
  });

  group('TaskList & TaskLogList interactions', () {
    testWidgets('TaskList clear finished and cancel running task', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(420, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final running = _FakeTask(
        id: 'run-1',
        title: '下载模组包',
        initialProgress: 0.5,
      );
      addTask(running);

      final done = _FakeTask(
        id: 'done-1',
        title: '校验资源',
        autoComplete: true,
      );
      addTask(done);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: _buildTheme(),
          home: const Scaffold(body: InfoList()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('下载模组包'), findsOneWidget);
      expect(find.text('校验资源'), findsOneWidget);

      await tester.tap(find.text('清理已完成'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('校验资源'), findsNothing);
      expect(find.text('下载模组包'), findsOneWidget);

      await tester.tap(find.text('取消'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(running.status, TaskStatus.cancel);
      expect(find.text('已取消'), findsOneWidget);
      expect(tester.takeException(), isNull);
      taskManager.debugReset();
    });

    testWidgets('TaskLogList filter chips, search and clear all', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(420, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      TaskLogManager.addLog(LogEntry(LogType.info, '普通信息日志'));
      TaskLogManager.addLog(LogEntry(LogType.error, '严重错误日志'));

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: _buildTheme(),
          home: const Scaffold(body: TaskLogList()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('普通信息日志'), findsOneWidget);
      expect(find.text('严重错误日志'), findsOneWidget);

      // Filter by 错误
      await tester.tap(find.text('错误'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('普通信息日志'), findsNothing);
      expect(find.text('严重错误日志'), findsOneWidget);

      // Search non-matching text -> empty filter state + reset
      await tester.enterText(find.byType(TextField), '不存在的关键字');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('没有匹配的日志'), findsOneWidget);

      await tester.tap(find.text('重置筛选'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('普通信息日志'), findsOneWidget);
      expect(find.text('严重错误日志'), findsOneWidget);

      // Clear all logs
      await tester.tap(_findHint('清空日志'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('暂无运行日志'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
