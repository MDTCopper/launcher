import 'dart:async';

import 'package:copper_launcher/core/app_runtime.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/shell/parts/task_drawer_opener.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// TaskDrawerOpener 的 initState 崩溃回归
///
/// 线上异常：挂载时已有进行中任务 → `initState` 里 `_syncFromTasks` 走到
/// `_syncGlowAnimation` → 在 initState 阶段读 `MediaQuery.disableAnimationsOf`
/// → `dependOnInheritedWidgetOfExactType ... before initState() completed` 断言。
/// 上游重构后 initState 路径不再读 MediaQuery，本用例保留作回归保护。
class _FakeTask extends Task {
  _FakeTask({required super.id});

  final Completer<void> _completer = Completer<void>();

  @override
  Future<void> runTask() => _completer.future;
}

Widget _host({bool disableAnimations = false}) {
  return MediaQuery(
    data: MediaQueryData(
      size: const Size(880, 495),
      disableAnimations: disableAnimations,
    ),
    child: MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(extensions: const [AppColors.light]),
      home: const Scaffold(body: Center(child: TaskDrawerOpener())),
    ),
  );
}

void main() {
  setUp(() {
    AppRuntime.headless = true;
    taskManager.debugReset();
  });

  tearDown(() {
    taskManager.debugReset();
  });

  testWidgets('挂载前已有进行中任务：initState 不读 MediaQuery，不再抛断言', (tester) async {
    // 关键前置：先有 process 任务，initState 的 _syncFromTasks 才会走 changed 分支
    addTask(_FakeTask(id: 'init-running'));
    await tester.pumpWidget(_host());

    expect(
      tester.takeException(),
      isNull,
      reason: 'initState 阶段不得依赖 MediaQuery（旧代码在此抛断言）',
    );

    await tester.pump(const Duration(milliseconds: 50));
    expect(
      find.byKey(const ValueKey('task_drawer_opener_process')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    // 排空 TaskManager._notify 的 100ms 去抖计时器，避免测试收尾报 pending timer
    await tester.pump(const Duration(milliseconds: 150));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('disableAnimations=true + 已有进行中任务：挂载同样安全', (tester) async {
    addTask(_FakeTask(id: 'init-running-no-anim'));
    await tester.pumpWidget(_host(disableAnimations: true));

    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      find.byKey(const ValueKey('task_drawer_opener_process')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 150));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('运行中切换 disableAnimations：不崩溃且保持进行中状态', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    addTask(_FakeTask(id: 'switch-anim'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      find.byKey(const ValueKey('task_drawer_opener_process')),
      findsOneWidget,
    );

    // 动画开关变化会让 MediaQuery 依赖变化，widget 重建后仍应稳定
    await tester.pumpWidget(_host(disableAnimations: true));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey('task_drawer_opener_process')),
      findsOneWidget,
    );

    // 再切回开动画
    await tester.pumpWidget(_host());
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 120));
  });
}
