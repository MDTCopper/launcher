import 'dart:async';

import 'package:copper_launcher/domain/mindustry_launcher.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// 桥那条路的游戏退出判据：游戏 Activity 与启动器同在一个 task，
/// 它起来后启动器退到后台，它结束后启动器回到前台
void main() {
  testWidgets('离开前台又回到前台 ⇒ 判一次游戏退出', (tester) async {
    var exits = 0;
    final watcher = BridgeGameExitWatcher(onGameExit: () => exits++);
    watcher.start();

    // 游戏起来：启动器依次退到后台
    watcher.handleLifecycleState(AppLifecycleState.inactive);
    watcher.handleLifecycleState(AppLifecycleState.hidden);
    watcher.handleLifecycleState(AppLifecycleState.paused);
    expect(exits, 0, reason: '游戏还在跑，不能算退出');

    // 游戏结束：启动器回到前台
    watcher.handleLifecycleState(AppLifecycleState.inactive);
    watcher.handleLifecycleState(AppLifecycleState.resumed);
    expect(exits, 1);

    // 判过一次就收手，后面的流转不再重复报
    watcher.handleLifecycleState(AppLifecycleState.paused);
    watcher.handleLifecycleState(AppLifecycleState.resumed);
    expect(exits, 1);
  });

  testWidgets('没离开前台就收到 resumed ⇒ 不算退出', (tester) async {
    var exits = 0;
    final watcher = BridgeGameExitWatcher(onGameExit: () => exits++);
    watcher.start();

    watcher.handleLifecycleState(AppLifecycleState.resumed);

    expect(exits, 0);
    watcher.stop();
  });

  testWidgets('stop() 之后不再判退出', (tester) async {
    var exits = 0;
    final watcher = BridgeGameExitWatcher(onGameExit: () => exits++);
    watcher.start();
    watcher.handleLifecycleState(AppLifecycleState.paused);

    watcher.stop();
    watcher.handleLifecycleState(AppLifecycleState.resumed);

    expect(exits, 0, reason: '任务已收尾 / 启动器已关，不该再补退出事件');
  });

  testWidgets('游戏还在跑：切回启动器不算退出，真退出时再报', (tester) async {
    var exits = 0;
    var running = true;
    final watcher = BridgeGameExitWatcher(
      onGameExit: () => exits++,
      isGameProcessRunning: () async => running,
    );
    watcher.start();

    watcher.handleLifecycleState(AppLifecycleState.paused);
    watcher.handleLifecycleState(AppLifecycleState.resumed);
    await tester.pump();
    expect(exits, 0, reason: '用户只是从最近任务切回启动器，游戏还在跑');

    running = false;
    watcher.handleLifecycleState(AppLifecycleState.paused);
    watcher.handleLifecycleState(AppLifecycleState.resumed);
    await tester.pump();
    expect(exits, 1, reason: '这一次进程真的没了，才报退出');
  });

  testWidgets('问不到进程状态时先有限重试，仍判不了才按已退出处理', (tester) async {
    var exits = 0;
    var checks = 0;
    final watcher = BridgeGameExitWatcher(
      onGameExit: () => exits++,
      isGameProcessRunning: () async {
        checks++;
        return null;
      },
    );
    watcher.start();

    watcher.handleLifecycleState(AppLifecycleState.paused);
    watcher.handleLifecycleState(AppLifecycleState.resumed);
    // 重试期间一律不报退出：1 秒一次、最多 3 次
    await tester.pump(const Duration(milliseconds: 500));
    expect(exits, 0, reason: '还在重试，不能提前报退出');
    await tester.pump(const Duration(seconds: 4));

    expect(checks, 4, reason: '首次 + 3 次重试');
    expect(exits, 1, reason: '判不了就别让它永远不报退出');
  });

  testWidgets('查进程抛异常时同样走重试，仍判不了才报退出', (tester) async {
    var exits = 0;
    final watcher = BridgeGameExitWatcher(
      onGameExit: () => exits++,
      isGameProcessRunning: () async => throw StateError('通道断了'),
    );
    watcher.start();

    watcher.handleLifecycleState(AppLifecycleState.paused);
    watcher.handleLifecycleState(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 4));

    expect(exits, 1);
  });

  testWidgets('查询还没回来就 stop：不再补退出', (tester) async {
    var exits = 0;
    final gate = Completer<bool?>();
    final watcher = BridgeGameExitWatcher(
      onGameExit: () => exits++,
      isGameProcessRunning: () => gate.future,
    );
    watcher.start();

    watcher.handleLifecycleState(AppLifecycleState.paused);
    watcher.handleLifecycleState(AppLifecycleState.resumed);
    watcher.stop();
    gate.complete(false);
    await tester.pump();

    expect(exits, 0, reason: '任务已经收尾，迟到的查询结果不该再触发退出');
  });

  testWidgets('判不了几次后判定游戏还在跑：不报退出', (tester) async {
    var exits = 0;
    var checks = 0;
    final watcher = BridgeGameExitWatcher(
      onGameExit: () => exits++,
      isGameProcessRunning: () async {
        checks++;
        return checks >= 3 ? true : null;
      },
      undecidedRetryInterval: const Duration(milliseconds: 10),
    );
    watcher.start();

    watcher.handleLifecycleState(AppLifecycleState.paused);
    watcher.handleLifecycleState(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 200));

    expect(checks, 3);
    expect(exits, 0, reason: '判出「还在跑」就不该当已退出');
  });

  testWidgets('判不了几次后判定已退出：只报一次', (tester) async {
    var exits = 0;
    var checks = 0;
    final watcher = BridgeGameExitWatcher(
      onGameExit: () => exits++,
      isGameProcessRunning: () async {
        checks++;
        return checks >= 2 ? false : null;
      },
      undecidedRetryInterval: const Duration(milliseconds: 10),
    );
    watcher.start();

    watcher.handleLifecycleState(AppLifecycleState.paused);
    watcher.handleLifecycleState(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 200));
    expect(exits, 1);

    // 再切一次前后台也不会重复报
    watcher.handleLifecycleState(AppLifecycleState.paused);
    watcher.handleLifecycleState(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 200));
    expect(exits, 1);
  });

  testWidgets('重试期间又切一次前后台：不叠出第二条重试链', (tester) async {
    var exits = 0;
    var checks = 0;
    final watcher = BridgeGameExitWatcher(
      onGameExit: () => exits++,
      isGameProcessRunning: () async {
        checks++;
        return null;
      },
      undecidedRetryInterval: const Duration(milliseconds: 10),
    );
    watcher.start();

    watcher.handleLifecycleState(AppLifecycleState.paused);
    watcher.handleLifecycleState(AppLifecycleState.resumed);
    watcher.handleLifecycleState(AppLifecycleState.paused);
    watcher.handleLifecycleState(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 200));

    // 首次 + 3 次重试；第二次前后台切换不该另起一条链
    expect(checks, 4);
    expect(exits, 1);
  });
}
