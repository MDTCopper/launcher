import 'dart:io';

import 'package:copper_launcher/domain/crash/crash_diagnoser.dart';
import 'package:copper_launcher/domain/crash/crash_evidence.dart';
import 'package:copper_launcher/domain/crash/launch_evidence.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 崩溃报告的时间窗：只有本局启动之后写下的报告才算本局的
///
/// 历史报告留在 crashes 目录里，若不分时间窗，一次正常退出也会被判成崩溃
void main() {
  late Directory root;
  late String dataDirPath;
  late String defaultCrashesPath;

  setUp(() {
    root = Directory.systemTemp.createTempSync('crash_window');
    dataDirPath = p.join(root.path, 'data');
    defaultCrashesPath = p.join(root.path, 'appdata', 'crashes');
    Directory(dataDirPath).createSync(recursive: true);
    Directory(defaultCrashesPath).createSync(recursive: true);
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  /// 在默认崩溃目录里写一份报告并把 mtime 定成 [modifiedAt]
  File writeReport(DateTime modifiedAt, {String text = 'old report'}) {
    final file = File(p.join(defaultCrashesPath, 'crash-report-test.txt'))
      ..writeAsStringSync(text)
      ..setLastModifiedSync(modifiedAt);
    return file;
  }

  test('只有历史报告：正常退出不判崩溃', () {
    writeReport(DateTime(2026, 1, 1));

    final evidence = assembleCrashEvidence(
      LaunchEvidenceInput(
        exitLog: 'exit 0',
        dataDirPath: dataDirPath,
        defaultCrashesPath: defaultCrashesPath,
        launchStartedAt: DateTime.now(),
      ),
    );

    expect(evidence.crashReportPath, isNull);
    expect(evidence.crashReport, isNull);
    expect(diagnose(evidence), isNull, reason: '历史报告不能算到本局头上');
  });

  test('本局刚写的报告：照旧算本局崩溃', () {
    final reportPath = writeReport(DateTime.now().subtract(
      const Duration(seconds: 30),
    ));

    final evidence = assembleCrashEvidence(
      LaunchEvidenceInput(
        exitLog: 'exit 0',
        dataDirPath: dataDirPath,
        defaultCrashesPath: defaultCrashesPath,
        launchStartedAt: DateTime.now(),
      ),
    );

    expect(evidence.crashReportPath, reportPath.path);
    expect(evidence.crashReport, 'old report');
    expect(evidence.crashReportOfThisLaunch, 'old report');
    expect(diagnose(evidence), isNotNull);
  });

  test('启动时刻往前留了余量：刚过窗口边界的报告仍认', () {
    final launchStartedAt = DateTime.now();
    // 落在「启动前 1 分钟」：在 2 分钟余量内
    writeReport(launchStartedAt.subtract(const Duration(minutes: 1)));

    final evidence = assembleCrashEvidence(
      LaunchEvidenceInput(
        exitLog: 'exit 0',
        dataDirPath: dataDirPath,
        defaultCrashesPath: defaultCrashesPath,
        launchStartedAt: launchStartedAt,
      ),
    );

    expect(evidence.crashReport, isNotNull);
  });

  test('手工拼的证据也会挡掉窗口外的报告', () {
    final evidence = CrashEvidence(
      exitCode: 0,
      crashReport: _coordReport,
      crashReportModifiedAt: DateTime(2026, 1, 1),
      launchStartedAt: DateTime(2026, 11, 16),
    );

    expect(evidence.crashReportOfThisLaunch, isNull);
    expect(evidence.evidenceTexts, isEmpty);
    expect(diagnose(evidence), isNull);
  });

  test('没有启动时刻时不做时间窗判断', () {
    const evidence = CrashEvidence(exitCode: 0, crashReport: _coordReport);

    expect(evidence.crashReportOfThisLaunch, _coordReport);
  });

  test('extraCrashesPaths 中的兜底目录可被扫描到（适配 Android APK 崩溃目录）', () {
    final hostCrashesDir = Directory(p.join(root.path, 'host_files', 'crashes'))
      ..createSync(recursive: true);
    final hostReport = File(
      p.join(hostCrashesDir.path, 'crash-report-apk.txt'),
    )..writeAsStringSync(_coordReport);

    final evidence = assembleCrashEvidence(
      LaunchEvidenceInput(
        exitLog: 'exit 0',
        exitCodeUnavailable: true,
        dataDirPath: dataDirPath,
        defaultCrashesPath: defaultCrashesPath,
        extraCrashesPaths: [hostCrashesDir.path],
        launchStartedAt: DateTime.now().subtract(const Duration(seconds: 5)),
      ),
    );

    expect(evidence.crashReportPath, hostReport.path);
    expect(evidence.crashReport, contains('IllegalStateException'));
  });

  test('游戏进程主动回传的 recordedCrashReportPath 优先于目录扫描', () {
    final recordedDir = Directory(p.join(root.path, 'recorded', 'crashes'))
      ..createSync(recursive: true);
    final recordedFile = File(
      p.join(recordedDir.path, 'crash-report-recorded.txt'),
    )..writeAsStringSync('Mindustry has crashed.\nMode: android-wrapper\nBoom');

    final evidence = assembleCrashEvidence(
      LaunchEvidenceInput(
        exitLog: 'exit 0',
        exitCodeUnavailable: true,
        dataDirPath: dataDirPath,
        defaultCrashesPath: defaultCrashesPath,
        recordedCrashReportPath: recordedFile.path,
        launchStartedAt: DateTime.now().subtract(const Duration(seconds: 5)),
      ),
    );

    expect(evidence.crashReportPath, recordedFile.path);
    expect(evidence.crashReport, contains('android-wrapper'));
  });

  test('早于本局启动窗口的残留 recordedCrashReportPath 会被忽略', () {
    final staleRecorded = File(
      p.join(root.path, 'android_stale', 'crash-report-stale.txt'),
    )..createSync(recursive: true);
    staleRecorded.writeAsStringSync('Mode: android-wrapper\n$_coordReport');
    staleRecorded.setLastModifiedSync(
      DateTime.now().subtract(const Duration(minutes: 10)),
    );

    final evidence = assembleCrashEvidence(
      LaunchEvidenceInput(
        exitLog: 'exit 0',
        exitCodeUnavailable: true,
        dataDirPath: dataDirPath,
        defaultCrashesPath: defaultCrashesPath,
        recordedCrashReportPath: staleRecorded.path,
        launchStartedAt: DateTime.now(),
      ),
    );

    expect(evidence.crashReportPath, isNull);
    expect(evidence.crashReport, isNull);
  });

  test('Android last_log.txt 中的 JVM 非零退出码可被解析并触发崩溃诊断', () {
    File(p.join(dataDirPath, 'last_log.txt')).writeAsStringSync(
      '[I] copper.bridge.art.JvmBootstrap: starting JVM\n'
      '[E] failed to start the JVM\n'
      '[I] the JVM exited with code 1\n',
    );

    final evidence = assembleCrashEvidence(
      LaunchEvidenceInput(
        exitLog: 'exit 0',
        exitCodeUnavailable: true,
        dataDirPath: dataDirPath,
        defaultCrashesPath: defaultCrashesPath,
        launchStartedAt: DateTime.now().subtract(const Duration(seconds: 5)),
      ),
    );

    expect(evidence.exitCode, 1);
    final result = diagnose(evidence);
    expect(result, isNotNull);
    expect(result!.fatal, isTrue);
    expect(result.code, 'BRIDGE_RUNTIME_FAILED');
  });

  test('早于本局启动窗口的历史 last_log.txt 不会触发误报', () {
    File(p.join(dataDirPath, 'last_log.txt'))
      ..writeAsStringSync(
        '[E] failed to start the JVM\n'
        '[I] the JVM exited with code 1\n',
      )
      ..setLastModifiedSync(DateTime(2026, 1, 1));

    final evidence = assembleCrashEvidence(
      LaunchEvidenceInput(
        exitLog: 'exit 0',
        exitCodeUnavailable: true,
        dataDirPath: dataDirPath,
        defaultCrashesPath: defaultCrashesPath,
        launchStartedAt: DateTime.now(),
      ),
    );

    expect(evidence.exitCode, isNull);
    expect(evidence.lastLog, isNull);
    expect(diagnose(evidence), isNull);
  });

  test('Android wrapper_log.txt 出现 Wrapper build failed 时无崩溃报告也能诊断', () {
    File(p.join(dataDirPath, 'wrapper_log.txt')).writeAsStringSync(
      '[E] Wrapper build failed\n'
      'java.io.IOException: broken apk\n',
    );

    final evidence = assembleCrashEvidence(
      LaunchEvidenceInput(
        exitLog: 'exit 0',
        exitCodeUnavailable: true,
        dataDirPath: dataDirPath,
        defaultCrashesPath: defaultCrashesPath,
        launchStartedAt: DateTime.now().subtract(const Duration(seconds: 5)),
      ),
    );

    final result = diagnose(evidence);
    expect(result, isNotNull);
    expect(result!.fatal, isTrue);
    expect(result.code, 'WRAPPER_RUNTIME_FAILED');
  });

  test('Android bridge 缺少 arc 原生库日志可命中 ARC_NATIVE_MISSING', () {
    File(p.join(dataDirPath, 'last_log.txt')).writeAsStringSync(
      '[E] no native libraries under /data/arc/arm64-v8a\n'
      '[I] the JVM exited with code 1\n',
    );

    final evidence = assembleCrashEvidence(
      LaunchEvidenceInput(
        exitLog: 'exit 0',
        exitCodeUnavailable: true,
        dataDirPath: dataDirPath,
        defaultCrashesPath: defaultCrashesPath,
        launchStartedAt: DateTime.now().subtract(const Duration(seconds: 5)),
      ),
    );

    final result = diagnose(evidence);
    expect(result, isNotNull);
    expect(result!.fatal, isTrue);
    expect(result.code, 'ARC_NATIVE_MISSING');
  });

  test('Copper Loader 经 Bridge 启动时 Launcher.main 捕错并 System.exit(1)（无退出码与崩溃报告）能抓到', () {
    File(p.join(dataDirPath, 'last_log.txt')).writeAsStringSync(
      '[I] CopperLoader 0.3.0\n'
      '[I] Game info: DESKTOP v146\n'
      '[E] java.lang.RuntimeException: failed to bootstrap mod: demo-mod\n'
      '\tat copper.loader.mod.CopperModHandler.bootstrap(CopperModHandler.java:53)\n'
      '\tat copper.loader.mod.Mods.bootstrap(Mods.java:412)\n'
      '\tat copper.standalone.Launcher.main(Launcher.java:70)\n'
      '\tat copper.wrapper.Main.main(Main.java:27)\n',
    );

    final evidence = assembleCrashEvidence(
      LaunchEvidenceInput(
        exitLog: 'exit 0',
        exitCodeUnavailable: true,
        viaLoader: true,
        dataDirPath: dataDirPath,
        defaultCrashesPath: defaultCrashesPath,
        launchStartedAt: DateTime.now().subtract(const Duration(seconds: 5)),
      ),
    );

    expect(evidence.exitCode, isNull);
    final result = diagnose(evidence);
    expect(result, isNotNull);
    expect(result!.fatal, isTrue);
    expect(result.code, 'LOADER_RUNTIME_FAILED');
    expect(result.detail, contains('demo-mod'));
  });

  test('Copper Loader 经 Bridge 发生 Mixin 注入失败并直接 System.exit(1) 能命中 MIXIN_FAILED', () {
    File(p.join(dataDirPath, 'last_log.txt')).writeAsStringSync(
      '[I] CopperLoader 0.3.0\n'
      '[E] org.spongepowered.asm.mixin.transformer.throwables.MixinTransformerError: An unexpected critical error was encountered\n'
      '\tat copper.standalone.Launcher.main(Launcher.java:57)\n'
      '\tat copper.wrapper.Main.main(Main.java:27)\n',
    );

    final evidence = assembleCrashEvidence(
      LaunchEvidenceInput(
        exitLog: 'exit 0',
        exitCodeUnavailable: true,
        viaLoader: true,
        dataDirPath: dataDirPath,
        defaultCrashesPath: defaultCrashesPath,
        launchStartedAt: DateTime.now().subtract(const Duration(seconds: 5)),
      ),
    );

    final result = diagnose(evidence);
    expect(result, isNotNull);
    expect(result!.fatal, isTrue);
    expect(result.code, 'MIXIN_FAILED');
  });

  test('Copper Loader 经 Bridge 因游戏版本不兼容中止时命中 MOD_GAME_VERSION_MISMATCH 并提取模组名', () {
    File(p.join(dataDirPath, 'last_log.txt')).writeAsStringSync(
      '[I] CopperLoader 0.3.0\n'
      '[E] java.lang.RuntimeException: game version is rejected by my-copper-mod : v146\n'
      '\tat copper.loader.mod.Mods.checkVersions(Mods.java:279)\n'
      '\tat copper.standalone.Launcher.main(Launcher.java:57)\n'
      '\tat copper.wrapper.Main.main(Main.java:27)\n',
    );

    final evidence = assembleCrashEvidence(
      LaunchEvidenceInput(
        exitLog: 'exit 0',
        exitCodeUnavailable: true,
        viaLoader: true,
        dataDirPath: dataDirPath,
        defaultCrashesPath: defaultCrashesPath,
        launchStartedAt: DateTime.now().subtract(const Duration(seconds: 5)),
      ),
    );

    final result = diagnose(evidence);
    expect(result, isNotNull);
    expect(result!.fatal, isTrue);
    expect(result.code, 'MOD_GAME_VERSION_MISMATCH');
    expect(result.detail, contains('my-copper-mod'));
  });

  test('Copper Loader 经 Bridge 出现 copper.wrapper.Main + UnsatisfiedLinkError 不误报为 android-wrapper APK 架构冲突', () {
    File(p.join(dataDirPath, 'last_log.txt')).writeAsStringSync(
      '[I] copper.bridge.jvm.Main: starting\n'
      '[E] java.lang.UnsatisfiedLinkError: dlopen failed: library "libcopperbridge.so" not found\n'
      '\tat copper.bridge.jvm.Main.main(Main.java:30)\n'
      '\tat copper.standalone.Launcher.main(Launcher.java:73)\n'
      '\tat copper.wrapper.Main.main(Main.java:27)\n',
    );

    final evidence = assembleCrashEvidence(
      LaunchEvidenceInput(
        exitLog: 'exit 0',
        exitCodeUnavailable: true,
        viaLoader: true,
        dataDirPath: dataDirPath,
        defaultCrashesPath: defaultCrashesPath,
        launchStartedAt: DateTime.now().subtract(const Duration(seconds: 5)),
      ),
    );

    final result = diagnose(evidence);
    expect(result, isNotNull);
    expect(result!.fatal, isTrue);
    expect(result.code, isNot('WRAPPER_ABI_INCOMPATIBLE'));
    expect(result.code, 'BRIDGE_RUNTIME_FAILED');
  });

  test('Copper Loader 读模组阶段非致命跳过坏模组后正常启动并退出不会误报崩溃', () {
    File(p.join(dataDirPath, 'last_log.txt')).writeAsStringSync(
      '[I] CopperLoader 0.3.0\n'
      '[E] failed to read mod: /data/mods/broken.zip\n'
      '[E] java.lang.RuntimeException: bad zip\n'
      '\tat copper.loader.mod.Mods.read(Mods.java:128)\n'
      '\tat copper.loader.Loader.init(Loader.java:61)\n'
      '\tat copper.standalone.Launcher.main(Launcher.java:52)\n'
      '\tat copper.wrapper.Main.main(Main.java:27)\n'
      '[I] Launching game.\n'
      '[I] Total time to load: 2150ms\n'
      '[I] the JVM exited with code 0\n',
    );

    final evidence = assembleCrashEvidence(
      LaunchEvidenceInput(
        exitLog: 'exit 0',
        exitCodeUnavailable: true,
        viaLoader: true,
        reachedMainMenu: true,
        dataDirPath: dataDirPath,
        defaultCrashesPath: defaultCrashesPath,
        launchStartedAt: DateTime.now().subtract(const Duration(seconds: 5)),
      ),
    );

    expect(evidence.exitCode, 0);
    expect(diagnose(evidence), isNull);
  });
}

const _coordReport =
    'Mindustry has crashed. How unfortunate.\n'
    '\n'
    'java.lang.IllegalStateException: block coordinates out of bounds\n'
    '\tat mindustry.world.Block.getBuilding(Block.java:1)';
