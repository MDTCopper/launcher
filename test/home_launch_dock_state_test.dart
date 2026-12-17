import 'dart:async';
import 'dart:io';
import 'dart:ui' show PointerDeviceKind;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/game_session.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/cloud_sync_task.dart';
import 'package:copper_launcher/domain/tasks/launch_mindustry_task.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_inline_confirm.dart';
import 'package:copper_launcher/ui/pages/overview/home_launch_dock.dart';
import 'package:copper_launcher/ui/pages/overview/launch.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/game_process_watch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Mindustry _sampleVersion() => Mindustry(
      id: 'v146-test',
      tag: 'Mindustry v146',
      release: 'v146',
      path: 'versions/v146',
      jarPath: 'versions/v146/Mindustry.jar',
      launcher: LauncherType.mindustry,
      isBe: false,
      isolation: true,
      addTime: DateTime(2026, 1, 1),
    );

Widget _buildDockHost({
  required HomeLaunchButtonState launchState,
  HomeDockStyle style = HomeDockStyle.island,
  AppColors colors = AppColors.dark,
  bool compact = false,
  bool disableAnimations = true,
  VoidCallback? onLaunchTap,
  VoidCallback? onSyncingForceLaunch,
  VoidCallback? onStopRunningConfirm,
  VoidCallback? onErrorTap,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: const Size(960, 640),
      disableAnimations: disableAnimations,
    ),
    child: MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      themeAnimationDuration: Duration.zero,
      theme: ThemeData(
        brightness: identical(colors, AppColors.light)
            ? Brightness.light
            : Brightness.dark,
        extensions: [colors],
      ),
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: HomeLaunchDock(
              style: style,
              compact: compact,
              selectedVersion: _sampleVersion(),
              hasAnyVersion: true,
              recentVersionMenuBuilder: (_) => const [],
              onSelectVersionTap: () {},
              onVersionSettingTap: () {},
              onLaunchTap: onLaunchTap ?? () {},
              launchState: launchState,
              onSyncingForceLaunch: onSyncingForceLaunch,
              onStopRunningConfirm: onStopRunningConfirm,
              onErrorTap: onErrorTap,
            ),
          ),
        ),
      ),
    ),
  );
}

BoxDecoration _surfaceDecoration(WidgetTester tester) {
  final surface = tester.widget<AnimatedContainer>(
    find.byKey(HomeLaunchDock.launchSurfaceKey),
  );
  return surface.decoration! as BoxDecoration;
}

CuPressable _findLaunchPressable(WidgetTester tester) => tester.widget<CuPressable>(
      find.descendant(
        of: find.byKey(HomeLaunchDock.launchButtonKey),
        matching: find.byType(CuPressable),
      ),
    );

void main() {
  group('HomeLaunchDock 6 态状态机', () {
    testWidgets('idle 态显示「启动游戏」且使用主题实心底色与无边框', (tester) async {
      var launched = 0;
      await tester.pumpWidget(
        _buildDockHost(
          launchState: HomeLaunchButtonState.idle,
          onLaunchTap: () => launched++,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('启动游戏'), findsOneWidget);
      final deco = _surfaceDecoration(tester);
      expect(deco.color, equals(AppColors.dark.interactive));
      expect(deco.border, isNull);
      expect(_findLaunchPressable(tester).backgroundColor, equals(Colors.transparent));
      expect(
        _findLaunchPressable(tester).hoverBase,
        equals(AppColors.dark.interactive),
      );

      await tester.tap(find.byKey(HomeLaunchDock.launchButtonKey));
      await tester.pump();
      expect(launched, 1);
    });

    testWidgets('syncing 态使用中性卡面底与透明底点矩阵，单击弹气泡，二次点击收起，点强制启动触发回调', (tester) async {
      var forceLaunched = 0;
      await tester.pumpWidget(
        _buildDockHost(
          launchState: HomeLaunchButtonState.syncing,
          onSyncingForceLaunch: () => forceLaunched++,
        ),
      );
      await tester.pump();

      expect(find.text('同步中...'), findsOneWidget);
      final deco = _surfaceDecoration(tester);
      expect(deco.color, equals(AppColors.dark.highBackgroundOnCard));
      expect(
        deco.border,
        equals(
          Border.all(
            color: AppColors.dark.border,
            width: AppBorderWidth.hairline,
          ),
        ),
      );
      final dots = tester.widget<DotMatrixLoading>(find.byType(DotMatrixLoading));
      expect(dots.accentColor, equals(AppColors.dark.itemPrimary));
      expect(dots.trackColor, isNull);
      expect(dots.steadyAll, isFalse);

      // 首次点击弹出确认气泡
      await tester.tap(find.byKey(HomeLaunchDock.launchButtonKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(CuInlineConfirm.bubbleKey), findsOneWidget);
      expect(find.text('云存档正在同步，强制启动将中断同步？'), findsOneWidget);
      expect(find.text('强制启动'), findsOneWidget);
      expect(find.text('取消'), findsOneWidget);
      expect(forceLaunched, 0);

      // 再次点击按钮收起气泡
      await tester.tap(find.byKey(HomeLaunchDock.launchButtonKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(CuInlineConfirm.bubbleKey), findsNothing);

      // 再次打开并点击「强制启动」
      await tester.tap(find.byKey(HomeLaunchDock.launchButtonKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.byKey(CuInlineConfirm.confirmKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(forceLaunched, 1);
    });

    testWidgets('launching 与 launchedSuccess 态使用中性卡面底与无背景点阵', (tester) async {
      await tester.pumpWidget(
        _buildDockHost(launchState: HomeLaunchButtonState.launching),
      );
      await tester.pump();
      expect(find.text('启动中...'), findsOneWidget);
      expect(
        _surfaceDecoration(tester).color,
        equals(AppColors.dark.highBackgroundOnCard),
      );
      final launchingDots = tester.widget<DotMatrixLoading>(
        find.byType(DotMatrixLoading),
      );
      expect(launchingDots.accentColor, equals(AppColors.dark.itemPrimary));
      expect(launchingDots.trackColor, isNull);
      expect(launchingDots.steadyAll, isFalse);

      await tester.pumpWidget(
        _buildDockHost(launchState: HomeLaunchButtonState.launchedSuccess),
      );
      await tester.pump();
      expect(find.text('已启动成功'), findsOneWidget);
      expect(
        _surfaceDecoration(tester).color,
        equals(AppColors.dark.highBackgroundOnCard),
      );
      final successDots = tester.widget<DotMatrixLoading>(
        find.byType(DotMatrixLoading),
      );
      expect(successDots.accentColor, equals(AppColors.dark.success));
      expect(successDots.trackColor, isNull);
      expect(successDots.steadyAll, isFalse);
    });

    testWidgets('running 态使用中性卡面底、支持二次点击切换气泡、确认中断及绿色主题避让', (tester) async {
      var stopped = 0;
      await tester.pumpWidget(
        _buildDockHost(
          launchState: HomeLaunchButtonState.running,
          onStopRunningConfirm: () => stopped++,
        ),
      );
      await tester.pump();

      expect(find.text('运行中...'), findsOneWidget);
      expect(
        _surfaceDecoration(tester).color,
        equals(AppColors.dark.highBackgroundOnCard),
      );
      final normalDots = tester.widget<DotMatrixLoading>(
        find.byType(DotMatrixLoading),
      );
      expect(normalDots.accentColor, equals(AppColors.dark.success));
      expect(normalDots.trackColor, isNull);

      // 首次点击弹出气泡，二次点击按钮关闭气泡（CuInlineConfirmController.toggle）
      await tester.tap(find.byKey(HomeLaunchDock.launchButtonKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(CuInlineConfirm.bubbleKey), findsOneWidget);

      await tester.tap(find.byKey(HomeLaunchDock.launchButtonKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(CuInlineConfirm.bubbleKey), findsNothing);

      // 再次点击弹出并点确认中断
      await tester.tap(find.byKey(HomeLaunchDock.launchButtonKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.byKey(CuInlineConfirm.confirmKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(stopped, 1);

      // 绿色系主题（色相 120°）自动切换为 itemPrimary 中性高对比色
      final greenColors = AppColors.dark.copyWith(
        interactive: const Color(0xFF2E9E5B),
      );
      await tester.pumpWidget(
        _buildDockHost(
          launchState: HomeLaunchButtonState.running,
          colors: greenColors,
        ),
      );
      await tester.pump();
      final greenThemeDots = tester.widget<DotMatrixLoading>(
        find.byType(DotMatrixLoading),
      );
      expect(greenThemeDots.accentColor, equals(greenColors.itemPrimary));
    });

    testWidgets('error 态使用中性卡面底、亮红随机闪点且无黑圈底衬（compact 兼容）', (
      tester,
    ) async {
      var errorTapped = 0;
      await tester.pumpWidget(
        _buildDockHost(
          launchState: HomeLaunchButtonState.error,
          compact: true,
          onErrorTap: () => errorTapped++,
        ),
      );
      await tester.pump();

      expect(find.text('出了点问题'), findsOneWidget);
      final deco = _surfaceDecoration(tester);
      expect(deco.color, equals(AppColors.dark.highBackgroundOnCard));
      expect(
        deco.border,
        equals(
          Border.all(
            color: AppColors.dark.border,
            width: AppBorderWidth.hairline,
          ),
        ),
      );
      final dots = tester.widget<DotMatrixLoading>(find.byType(DotMatrixLoading));
      expect(dots.accentColor, equals(AppColors.dark.error));
      expect(dots.trackColor, isNull);
      expect(dots.steadyAll, isFalse);

      // 确认无圆形黑色底衬包装
      final circleBackings = tester
          .widgetList<DecoratedBox>(
            find.ancestor(
              of: find.byType(DotMatrixLoading),
              matching: find.byType(DecoratedBox),
            ),
          )
          .where((box) {
            final d = box.decoration;
            return d is BoxDecoration && d.shape == BoxShape.circle;
          });
      expect(circleBackings, isEmpty);

      await tester.tap(find.byKey(HomeLaunchDock.launchButtonKey));
      await tester.pump();
      expect(errorTapped, 1);
    });

    testWidgets('连续状态切换开启动效时流畅过渡无异常', (tester) async {
      for (final state in HomeLaunchButtonState.values) {
        await tester.pumpWidget(
          _buildDockHost(launchState: state, disableAnimations: false),
        );
        await tester.pump(const Duration(milliseconds: 110));
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
      '开启动画(disableAnimations: false)下 launching→launchedSuccess→running 鼠标悬停点击气泡中断游戏（全布局）',
      (tester) async {
        final configs = <(HomeDockStyle, bool, String)>[
          (HomeDockStyle.island, false, 'island'),
          (HomeDockStyle.cornerPod, false, 'cornerPod'),
          (HomeDockStyle.splitAnchors, false, 'splitAnchors'),
          (HomeDockStyle.island, true, 'compact'),
        ];

        for (final (style, compact, label) in configs) {
          var stopped = 0;

          Future<void> pumpState(HomeLaunchButtonState state) => tester.pumpWidget(
                _buildDockHost(
                  style: style,
                  compact: compact,
                  launchState: state,
                  disableAnimations: false,
                  onStopRunningConfirm: () => stopped++,
                ),
              );

          await pumpState(HomeLaunchButtonState.launching);
          await tester.pump(const Duration(milliseconds: 100));
          await pumpState(HomeLaunchButtonState.launchedSuccess);
          await tester.pump(const Duration(milliseconds: 100));
          await pumpState(HomeLaunchButtonState.running);
          // 模拟刚进入 running（AnimatedSize 尚在 220ms 过渡中）即鼠标悬停并点击
          await tester.pump(const Duration(milliseconds: 50));

          final gesture = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await gesture.addPointer(location: Offset.zero);
          addTearDown(gesture.removePointer);
          await tester.pump();

          final btnCenter = tester.getCenter(
            find.byKey(HomeLaunchDock.launchButtonKey),
          );
          await gesture.moveTo(btnCenter);
          await tester.pump(const Duration(milliseconds: 32));
          await gesture.down(btnCenter);
          await tester.pump(const Duration(milliseconds: 32));
          await gesture.up();

          // 停顿数帧（模拟用户移动鼠标去点气泡内的「中断游戏」）
          await tester.pump(const Duration(milliseconds: 80));
          await tester.pump(const Duration(milliseconds: 80));
          await tester.pump(const Duration(milliseconds: 80));

          expect(
            find.byKey(CuInlineConfirm.bubbleKey),
            findsOneWidget,
            reason: '$label 布局下点击运行中按钮后气泡不应被 _onAnchorChanged 提前关闭',
          );

          final confirmCenter = tester.getCenter(
            find.byKey(CuInlineConfirm.confirmKey),
          );
          await gesture.moveTo(confirmCenter);
          await tester.pump(const Duration(milliseconds: 32));
          await gesture.down(confirmCenter);
          await tester.pump(const Duration(milliseconds: 32));
          await gesture.up();
          await tester.pump(const Duration(milliseconds: 200));

          expect(stopped, 1, reason: '$label 布局下点击中断游戏必须触发 onStopRunningConfirm');
          await gesture.removePointer();
        }
      },
    );

    testWidgets('进出 running 态时 AnimatedSwitcher 与 AnimatedSize 节点不被卸载重建', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildDockHost(
          launchState: HomeLaunchButtonState.launchedSuccess,
          disableAnimations: false,
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      final switcherBefore = find
          .descendant(
            of: find.byKey(HomeLaunchDock.launchButtonKey),
            matching: find.byType(AnimatedSwitcher),
          )
          .evaluate()
          .single;
      final sizeBefore = find
          .descendant(
            of: find.byKey(HomeLaunchDock.launchButtonKey),
            matching: find.byType(AnimatedSize),
          )
          .evaluate()
          .single;

      await tester.pumpWidget(
        _buildDockHost(
          launchState: HomeLaunchButtonState.running,
          disableAnimations: false,
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      final switcherRunning = find
          .descendant(
            of: find.byKey(HomeLaunchDock.launchButtonKey),
            matching: find.byType(AnimatedSwitcher),
          )
          .evaluate()
          .single;
      final sizeRunning = find
          .descendant(
            of: find.byKey(HomeLaunchDock.launchButtonKey),
            matching: find.byType(AnimatedSize),
          )
          .evaluate()
          .single;

      expect(identical(switcherBefore, switcherRunning), isTrue);
      expect(identical(sizeBefore, sizeRunning), isTrue);

      await tester.pumpWidget(
        _buildDockHost(
          launchState: HomeLaunchButtonState.idle,
          disableAnimations: false,
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      final switcherIdle = find
          .descendant(
            of: find.byKey(HomeLaunchDock.launchButtonKey),
            matching: find.byType(AnimatedSwitcher),
          )
          .evaluate()
          .single;
      final sizeIdle = find
          .descendant(
            of: find.byKey(HomeLaunchDock.launchButtonKey),
            matching: find.byType(AnimatedSize),
          )
          .evaluate()
          .single;

      expect(identical(switcherBefore, switcherIdle), isTrue);
      expect(identical(sizeBefore, sizeIdle), isTrue);
    });
  });

  group('LaunchPage 端到端中断游戏链路复现', () {
    late Directory tempRoot;

    setUp(() async {
      tempRoot = Directory.systemTemp.createTempSync('launch_dock_e2e_');
      AppPaths.overrideForTesting(tempRoot.path);
      await initAppConfig();
    });

    tearDown(() {
      taskManager.debugReset();
      NotificationManager.debugReset();
      ToastManager.debugReset();
      AppPaths.overrideForTesting(null);
      if (tempRoot.existsSync()) {
        try {
          tempRoot.deleteSync(recursive: true);
        } on FileSystemException {
          // 忽略 Windows 临时文件占用
        }
      }
    });

    testWidgets('真实 LaunchPage + TaskManager 运行中点击气泡中断调用 task.cancel() 且退出 running', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1100, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final version = _sampleVersion();
      config.versionOptions.versionFolds
        ..clear()
        ..add(
          VersionFold(
            tag: '默认',
            path: tempRoot.path,
            versions: [version],
          ),
        );
      config.versionOptions.selectedVersion = version;

      final fakeTask = _FakeRunningLaunchTask(version);
      addTask(fakeTask);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: buildTheme(Brightness.dark, ThemeColor.copper),
          home: const Scaffold(body: LaunchPage()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('运行中...'), findsOneWidget);

      final gesture = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);

      final btnCenter = tester.getCenter(
        find.byKey(HomeLaunchDock.launchButtonKey),
      );
      await gesture.moveTo(btnCenter);
      await tester.pump(const Duration(milliseconds: 32));
      await gesture.down(btnCenter);
      await tester.pump(const Duration(milliseconds: 32));
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byKey(CuInlineConfirm.bubbleKey), findsOneWidget);

      final confirmCenter = tester.getCenter(
        find.byKey(CuInlineConfirm.confirmKey),
      );
      await gesture.moveTo(confirmCenter);
      await tester.pump(const Duration(milliseconds: 32));
      await gesture.down(confirmCenter);
      await tester.pump(const Duration(milliseconds: 32));
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 250));

      expect(fakeTask.cancelCalls, 1);
      expect(fakeTask.status, equals(TaskStatus.cancel));
      expect(find.text('启动游戏'), findsOneWidget);

      await gesture.removePointer();
      await tester.pump(const Duration(seconds: 2));
      taskManager.debugReset();
    });

    testWidgets('外部活跃会话(_hasActiveExternalSession)点击中断游戏可杀掉进程 PID 并提示', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1100, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final version = _sampleVersion();
      config.versionOptions.versionFolds
        ..clear()
        ..add(
          VersionFold(
            tag: '默认',
            path: tempRoot.path,
            versions: [version],
          ),
        );
      config.versionOptions.selectedVersion = version;

      final dummyProc = await tester.runAsync(
        () => Platform.isWindows
            ? Process.start('cmd', ['/c', 'ping -n 30 127.0.0.1 >nul'])
            : Process.start('sleep', ['30']),
      );
      expect(dummyProc, isNotNull);
      addTearDown(() => dummyProc!.kill());

      await tester.runAsync(
        () => GameSessionStore.save(
          GameSession(
            id: 'ext-session-1',
            versionId: version.id,
            tag: version.tag,
            phase: 'running',
            startedAt: DateTime.now(),
            servicePid: pid,
            gamePid: dummyProc!.pid,
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: buildTheme(Brightness.dark, ThemeColor.copper),
          home: const Scaffold(body: LaunchPage()),
        ),
      );
      // 等待 initState 的异步 _refreshExternalSession 完成
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        if (find.text('运行中...').evaluate().isNotEmpty) break;
      }
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('运行中...'), findsOneWidget);

      await tester.tap(find.byKey(HomeLaunchDock.launchButtonKey));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(CuInlineConfirm.bubbleKey), findsOneWidget);

      await tester.tap(find.byKey(CuInlineConfirm.confirmKey));
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        if (!GameProcessWatch.isAlive(dummyProc!.pid)) break;
      }
      await tester.pump(const Duration(milliseconds: 200));

      expect(GameProcessWatch.isAlive(dummyProc!.pid), isFalse);
      expect(tester.takeException(), isNull);

      // 清理 Toast 与 TaskManager 定时器
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 300));
      taskManager.debugReset();
    });

    testWidgets('点击 syncing 气泡「强制启动」等待 syncTask.done 空档期间保持 launching 不回弹 idle', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1100, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final version = _sampleVersion();
      config.versionOptions.versionFolds
        ..clear()
        ..add(
          VersionFold(
            tag: '默认',
            path: tempRoot.path,
            versions: [version],
          ),
        );
      config.versionOptions.selectedVersion = version;

      final syncGate = Completer<String>();
      final syncTask = CloudSyncTask(
        direction: CloudSyncDirection.upload,
        versionTag: version.tag,
        onRun: (_) => syncGate.future,
      );
      addTask(syncTask);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: buildTheme(Brightness.dark, ThemeColor.copper),
          home: const Scaffold(body: LaunchPage()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('同步中...'), findsOneWidget);

      // 点击「同步中...」打开确认气泡并点「强制启动」
      await tester.tap(find.byKey(HomeLaunchDock.launchButtonKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(CuInlineConfirm.bubbleKey), findsOneWidget);

      await tester.tap(find.byKey(CuInlineConfirm.confirmKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // syncTask.done 尚未完成期间，应保持「启动中...」而不是闪回「启动游戏」
      expect(find.text('启动中...'), findsOneWidget);
      expect(find.text('启动游戏'), findsNothing);

      if (!syncGate.isCompleted) {
        syncGate.complete('cancelled');
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(seconds: 2));
      taskManager.debugReset();
    });
  });
}

class _FakeRunningLaunchTask extends LaunchMindustryTask {
  _FakeRunningLaunchTask(super.mindustry);

  int cancelCalls = 0;

  @override
  bool get reachedMainMenu => true;

  @override
  Future<void> runTask() async {
    await Completer<void>().future;
  }

  @override
  void cancel() {
    cancelCalls++;
    super.cancel();
  }
}
