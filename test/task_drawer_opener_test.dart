import 'dart:async';

import 'package:copper_launcher/core/app_runtime.dart';
import 'package:copper_launcher/domain/app_feedback.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/shell/parts/task_drawer_opener.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeTask extends Task {
  _FakeTask({required super.id});

  final Completer<void> _completer = Completer<void>();

  void finishSuccess() {
    progress = 1.0;
    status = TaskStatus.completed;
    updateDisplay();
    if (!_completer.isCompleted) _completer.complete();
  }

  void finishFailed() {
    status = TaskStatus.failed;
    updateDisplay();
    if (!_completer.isCompleted) _completer.complete();
  }

  void finishCancel() {
    status = TaskStatus.cancel;
    updateDisplay();
    if (!_completer.isCompleted) _completer.complete();
  }

  @override
  Future<void> runTask() => _completer.future;
}

Widget _buildHost({bool disableAnimations = false}) {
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

  testWidgets('任务正常完成后展示 2 秒绿色已完成微态，随后恢复 checklist 图标', (tester) async {
    await tester.pumpWidget(_buildHost());

    expect(find.byIcon(CuIcons.checklist), findsOneWidget);
    expect(find.text('已完成'), findsNothing);

    final task = _FakeTask(id: 't1');
    addTask(task);

    // 推进过 TaskManager 节流窗口与入队 200ms 微脉冲
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('后台任务 '), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('后台任务 '), findsOneWidget);
    expect(find.text('1'), findsOneWidget);

    task.finishSuccess();
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('task_drawer_opener_success')), findsOneWidget);
    expect(find.text('已完成'), findsOneWidget);
    expect(find.byIcon(CuIcons.checkCircle), findsOneWidget);

    // 1.5 秒时仍在绿色微态
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text('已完成'), findsOneWidget);

    // 满 2 秒后柔和收起恢复常规图标
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.text('已完成'), findsNothing);
    expect(find.byIcon(CuIcons.checklist), findsOneWidget);
  });

  testWidgets('任务失败或取消时不展示绿色已完成微态', (tester) async {
    await tester.pumpWidget(_buildHost());

    final failedTask = _FakeTask(id: 't-fail');
    addTask(failedTask);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('后台任务 '), findsOneWidget);
    expect(find.text('1'), findsOneWidget);

    failedTask.finishFailed();
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();
    expect(find.text('已完成'), findsNothing);
    expect(find.text('出现问题'), findsOneWidget);
    expect(find.byIcon(CuIcons.error), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.byIcon(CuIcons.checklist), findsOneWidget);

    final cancelledTask = _FakeTask(id: 't-cancel');
    addTask(cancelledTask);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('后台任务 '), findsOneWidget);
    expect(find.text('1'), findsOneWidget);

    cancelledTask.finishCancel();
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();
    expect(find.text('已完成'), findsNothing);
    expect(find.byIcon(CuIcons.checklist), findsOneWidget);
  });

  testWidgets('2 秒绿色微态期间有新任务启动时立即打断并切回进度胶囊', (tester) async {
    await tester.pumpWidget(_buildHost());

    final task1 = _FakeTask(id: 't-a');
    addTask(task1);
    await tester.pump(const Duration(milliseconds: 50));
    task1.finishSuccess();
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();
    expect(find.text('已完成'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 500));
    final task2 = _FakeTask(id: 't-b');
    addTask(task2);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('已完成'), findsNothing);
    expect(find.text('后台任务 '), findsOneWidget);
    expect(find.text('1'), findsOneWidget);

    task2.finishSuccess();
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();
    expect(find.text('已完成'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.byIcon(CuIcons.checklist), findsOneWidget);
  });

  testWidgets('disableAnimations 为 true 时正常切换且 dispose 清理全部 Timer 无泄漏', (
    tester,
  ) async {
    await tester.pumpWidget(_buildHost(disableAnimations: true));

    final task = _FakeTask(id: 't-no-anim');
    addTask(task);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('后台任务 '), findsOneWidget);
    expect(find.text('1'), findsOneWidget);

    task.finishSuccess();
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('已完成'), findsOneWidget);

    // 在 2s Timer 尚未到期前卸载组件，确保无 Timer/Controller 泄漏报错
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  });

  test('Task.feedbackNotice 在无壳层 context 环境下安全不崩溃', () {
    final task = _FakeTask(id: 't-headless');
    expect(
      () => task.feedbackNotice(
        tone: FeedbackTone.danger,
        title: '测试异常',
        content: '无 context 降级验证',
        groupKey: 'test_group',
      ),
      returnsNormally,
    );
  });
}
