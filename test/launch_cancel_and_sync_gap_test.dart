import 'dart:io';

import 'package:archive/archive.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/mindustry_launcher.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/tasks/launch_mindustry_task.dart';
import 'package:copper_launcher/util/game_process_watch.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('launch_cancel_test');
    AppPaths.overrideForTesting(root.path);
  });

  tearDown(() {
    AppPaths.overrideForTesting(null);
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  Mindustry makeVersion() => Mindustry(
    id: 'v160.4 Build',
    tag: 'v160.4 Build',
    release: 'v160.4',
    path: root.path,
    jarPath: p.join(root.path, 'mindustry.jar'),
    launcher: LauncherType.mindustry,
    isBe: false,
    isolation: true,
    useBetterGPU: false,
    addTime: DateTime(2026, 12, 7),
    versionNumber: 8,
  );

  test('GameProcessWatch.kill 能立即结束子进程树', () async {
    final proc = Platform.isWindows
        ? await Process.start('cmd', ['/c', 'ping -n 30 127.0.0.1 >nul'])
        : await Process.start('sleep', ['30']);
    final pid = proc.pid;

    expect(GameProcessWatch.kill(pid), isTrue);
    final code = await proc.exitCode.timeout(const Duration(seconds: 5));
    expect(code, isNotNull);
  });

  test('LaunchMindustryTask.cancel 在无活跃进程时幂等且状态置为 cancel', () async {
    final task = LaunchMindustryTask(makeVersion());
    task.status = TaskStatus.process;

    task.cancel();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(task.status, TaskStatus.cancel);
    // 再次调用 cancel 不会抛异常也不会卡住
    task.cancel();
    expect(task.status, TaskStatus.cancel);
  });

  test('MindustryLauncher.stopMindustryJar 在无进程时安全返回 true', () async {
    final launcher = MindustryLauncher();
    expect(await launcher.stopMindustryJar(), isTrue);
    expect(launcher.processId, isNull);
    launcher.dispose();
  });

  test('LaunchMindustryTask.cancel 持有真实存活 Java 子进程时能可靠杀掉进程且状态保持 cancel', () async {
    String? findTool(String name) {
      final probe = Process.runSync(name, ['-version']);
      if (probe.exitCode == 0) return name;
      if (Platform.isWindows) {
        final jdk23 = File('C:\\Program Files\\Java\\jdk-23\\bin\\$name.exe');
        if (jdk23.existsSync()) return jdk23.path;
      }
      return null;
    }

    final javac = findTool('javac');
    final java = findTool('java');
    if (javac == null || java == null) {
      markTestSkipped('测试环境未安装 JDK (javac/java)，跳过真实 JVM 进程用例');
      return;
    }

    final buildDir = Directory(p.join(root.path, 'jar_build'))
      ..createSync(recursive: true);
    final javaSrc = File(p.join(buildDir.path, 'SleepMain.java'))
      ..writeAsStringSync(
        'public class SleepMain {\n'
        '  public static void main(String[] args) throws Exception {\n'
        '    System.out.println("Total time to load: 1ms");\n'
        '    System.out.flush();\n'
        '    Thread.sleep(30000);\n'
        '  }\n'
        '}\n',
      );
    final compileResult = Process.runSync(javac, [javaSrc.path]);
    expect(compileResult.exitCode, 0, reason: '${compileResult.stderr}');

    final classBytes = File(
      p.join(buildDir.path, 'SleepMain.class'),
    ).readAsBytesSync();
    final manifestBytes = 'Manifest-Version: 1.0\r\nMain-Class: SleepMain\r\n\r\n'
        .codeUnits;
    final archive = Archive()
      ..addFile(
        ArchiveFile('META-INF/MANIFEST.MF', manifestBytes.length, manifestBytes),
      )
      ..addFile(ArchiveFile('SleepMain.class', classBytes.length, classBytes));
    final jarFile = File(p.join(root.path, 'mindustry.jar'))
      ..writeAsBytesSync(ZipEncoder().encode(archive));
    expect(jarFile.existsSync(), isTrue);

    final version = makeVersion();
    final task = LaunchMindustryTask(version);
    task.status = TaskStatus.process;

    final started = await task.launcher.start(version, javaExecutable: java);
    expect(
      started,
      isTrue,
      reason: 'java=$java, jarExists=${jarFile.existsSync()}',
    );
    final pid = task.launcher.processId;
    expect(pid, isNotNull);
    expect(GameProcessWatch.isAlive(pid!), isTrue);

    // 主动中断游戏
    task.cancel();

    // 等待进程真正退出且任务状态收敛（最长 5 秒）
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while ((GameProcessWatch.isAlive(pid) || task.status == TaskStatus.process) &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }

    expect(GameProcessWatch.isAlive(pid), isFalse, reason: '进程应已被彻底杀掉');
    expect(task.launcher.processId, isNull);
    expect(task.status, TaskStatus.cancel);
  });

  test(
    'Task.updateDisplay 遍历期间 listener 自我移除时不会抛 ConcurrentModificationError 且仍杀掉真实进程',
    () async {
      String? findTool(String name) {
        final probe = Process.runSync(name, ['-version']);
        if (probe.exitCode == 0) return name;
        if (Platform.isWindows) {
          final jdk23 = File('C:\\Program Files\\Java\\jdk-23\\bin\\$name.exe');
          if (jdk23.existsSync()) return jdk23.path;
        }
        return null;
      }

      final javac = findTool('javac');
      final java = findTool('java');
      if (javac == null || java == null) {
        markTestSkipped('测试环境未安装 JDK (javac/java)，跳过真实 JVM 进程用例');
        return;
      }

      final buildDir = Directory(p.join(root.path, 'jar_build_reentrant'))
        ..createSync(recursive: true);
      final javaSrc = File(p.join(buildDir.path, 'SleepMain.java'))
        ..writeAsStringSync(
          'public class SleepMain {\n'
          '  public static void main(String[] args) throws Exception {\n'
          '    Thread.sleep(30000);\n'
          '  }\n'
          '}\n',
        );
      final compileResult = Process.runSync(javac, [javaSrc.path]);
      expect(compileResult.exitCode, 0, reason: '${compileResult.stderr}');

      final classBytes = File(
        p.join(buildDir.path, 'SleepMain.class'),
      ).readAsBytesSync();
      final manifestBytes = 'Manifest-Version: 1.0\r\nMain-Class: SleepMain\r\n\r\n'
          .codeUnits;
      final archive = Archive()
        ..addFile(
          ArchiveFile('META-INF/MANIFEST.MF', manifestBytes.length, manifestBytes),
        )
        ..addFile(ArchiveFile('SleepMain.class', classBytes.length, classBytes));
      File(
        p.join(root.path, 'mindustry.jar'),
      ).writeAsBytesSync(ZipEncoder().encode(archive));

      final version = makeVersion();
      final task = LaunchMindustryTask(version);
      task.status = TaskStatus.process;

      final started = await task.launcher.start(version, javaExecutable: java);
      expect(started, isTrue);
      final pid = task.launcher.processId!;
      expect(GameProcessWatch.isAlive(pid), isTrue);

      var selfRemovedCalls = 0;
      var secondListenerCalls = 0;
      late final void Function() selfRemovingListener;
      selfRemovingListener = () {
        selfRemovedCalls++;
        if (task.status != TaskStatus.process) {
          task.removeListener(selfRemovingListener);
        }
      };
      void secondListener() {
        secondListenerCalls++;
      }

      task.addListener(selfRemovingListener);
      task.addListener(secondListener);

      // 不应抛出 ConcurrentModificationError
      task.cancel();

      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while ((GameProcessWatch.isAlive(pid) ||
              task.status == TaskStatus.process) &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }

      expect(selfRemovedCalls, 1);
      expect(secondListenerCalls, greaterThanOrEqualTo(1));
      expect(GameProcessWatch.isAlive(pid), isFalse, reason: '进程应已被彻底杀掉');
      expect(task.launcher.processId, isNull);
      expect(task.status, TaskStatus.cancel);
    },
  );
}
