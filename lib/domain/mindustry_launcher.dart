import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/angle_library.dart';
import 'package:copper_launcher/domain/bridge_installer.dart';
import 'package:copper_launcher/domain/bridge_launch_params.dart';
import 'package:copper_launcher/domain/bridge_launcher.dart';
import 'package:copper_launcher/domain/bridge_payload.dart';
import 'package:copper_launcher/domain/bridge_runtime_options.dart';
import 'package:copper_launcher/domain/jre_library.dart';
import 'package:copper_launcher/domain/launch_arg_guard.dart';
import 'package:copper_launcher/domain/loader_library.dart';
import 'package:copper_launcher/domain/steam_client.dart';
import 'package:copper_launcher/domain/steam_library.dart';
import 'package:copper_launcher/domain/wrapper_launcher.dart';
import 'package:copper_launcher/domain/wrapper_library.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/generated/android_call.g.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/gpu_preference.dart';
import 'package:copper_launcher/util/mindustry_version_era.dart';
import 'package:flutter/foundation.dart' show kDebugMode, visibleForTesting;
import 'package:flutter/widgets.dart'
    show AppLifecycleListener, AppLifecycleState;

import 'package:path/path.dart' as p;

import '../core/app_config.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/domain/app_feedback.dart';

class MindustryLauncher {
  Process? _jarProcess;

  /// 正在跑的游戏进程 pid；没在跑为 null
  int? get processId => _jarProcess?.pid;
  StreamController<String>? _logController;
  Stream<String>? get logStream => _logController?.stream;

  /// 当前启动的游戏数据目录（用于定位 launchid.dat）。
  String? _dataPath;

  /// 是否为启动器主动停止游戏（含应用退出时的强杀）。
  ///
  /// 主动停止后要清理残留的 launchid.dat 哨兵文件，避免下次启动被
  /// Mindustry 误判为「mod 加载崩溃」而全部禁用 mod
  bool _stoppedByLauncher = false;

  /// 桥那条路的游戏退出监听（桌面那条路靠 [Process.exitCode]，Android 没有句柄）
  BridgeGameExitWatcher? _bridgeExitWatcher;

  /// 同一局只提示一次模组不一致
  bool _reportedModMismatch = false;

  // 校验 Java 环境是否可用
  //
  // `java -version` 每次要 80~100ms；路径与 mtime 没变时直接用上次的成功结果。
  // 真坏了还有后面的启动失败兜底，不会把人挡在「明明能玩」的门外。
  Future<bool> _checkJavaEnv({String? javaExecutable}) async {
    final javaCmd = javaExecutable ?? 'java';
    String? cacheKey;
    if (javaExecutable != null) {
      final javaFile = File(javaExecutable);
      if (await javaFile.exists()) {
        final mtime = (await javaFile.lastModified()).millisecondsSinceEpoch;
        cacheKey = '$javaExecutable|$mtime';
      }
    }
    final cacheFile = cacheKey == null
        ? null
        : File(p.join(AppPaths.copperLauncher, 'java_check_cache.json'));
    if (cacheFile != null && await cacheFile.exists()) {
      try {
        final cached = jsonDecode(await cacheFile.readAsString());
        if (cached is Map &&
            cached['key'] == cacheKey &&
            DateTime.now().difference(
                  DateTime.tryParse(cached['checkedAt'] as String? ?? '') ??
                      DateTime.fromMillisecondsSinceEpoch(0),
                ) <
                const Duration(days: 7)) {
          addLog(.debug, 'Java 环境校验命中缓存：$javaExecutable', tag: 'Launch');
          return true;
        }
      } catch (_) {
        // 缓存坏了就重跑
      }
    }
    try {
      // 执行 java -version 命令，验证 Java 是否可调用
      final process = await Process.start(javaCmd, ['-version']);

      // 捕获错误流（java -version 输出在 stderr，非 stdout）
      final errorOutput = await process.stderr
          .transform(systemEncoding.decoder)
          .join();
      await process.exitCode;

      // 若输出含 "java version" 或 "openjdk version"，说明 Java 可用
      final available =
          errorOutput.contains('java version') ||
          errorOutput.contains('openjdk version');
      if (available && cacheKey != null && cacheFile != null) {
        try {
          await cacheFile.writeAsString(
            jsonEncode({
              'key': cacheKey,
              'checkedAt': DateTime.now().toIso8601String(),
            }),
          );
        } catch (_) {
          // 缓存写不了不影响启动
        }
      }
      return available;
    } catch (e) {
      addLogAndPrint(
        .warning,
        'Java 环境校验失败：${removeNewlines('$e')}',
        tag: 'Launch',
      );
      return false;
    }
  }

  Future<bool> start(
    Mindustry mindustry, {
    WindowSize? windowSize,
    bool? maximize,
    Memory? maxMemory,
    String? javaExecutable,
    List<String>? extraArgs = const [],

    /// Android 桥参数（版本设置页按版本落盘；桌面路与 wrapper 路忽略）
    BridgeLaunchParams? bridgeParams,

    /// 启动准备阶段状态回调（如 wrapper 构建缓存提示）
    void Function(String status)? onStatus,
  }) async {
    final cleanedExtraArgs = LaunchArgGuard.guardJvmArgList(
      extraArgs ?? const [],
    ).args;

    // Android 上按本体类型分流：.apk 走 android-wrapper（ART），.jar 走 android-bridge（真 JVM）
    if (Platform.isAndroid) {
      if (mindustry.usesAndroidWrapper) {
        return _startWithWrapper(mindustry, onStatus: onStatus);
      }
      return _startWithBridge(
        mindustry,
        maxMemory: maxMemory,
        extraArgs: cleanedExtraArgs,
        bridgeParams: bridgeParams,
      );
    }

    // 校验 Java 环境
    final isJavaAvailable = await _checkJavaEnv(javaExecutable: javaExecutable);
    if (!isJavaAvailable) {
      addLogAndPrint(.warning, '未检测到 Java 环境，请先安装并配置 Java', tag: 'Launch');
      return false;
    }

    // 校验 Jar 文件是否存在
    final jarFile = File(mindustry.resolvedJarPath);
    if (!await jarFile.exists()) {
      addLogAndPrint(
        .warning,
        '游戏本体不存在：${mindustry.resolvedJarPath}',
        tag: 'Launch',
      );
      return false;
    }

    // 走加载器时先确认 loader jar 在：没有就别硬起（调用方会收尾成启动失败）
    final loaderPath = mindustry.isViaLoader
        ? usableLoaderPath(mindustry)
        : null;
    if (mindustry.isViaLoader && loaderPath == null) {
      addLogAndPrint(
        .warning,
        '没有可用的模组加载器：${mindustry.launcherPath ?? '（该版本未指定 loader）'}',
        tag: 'Launch',
      );
      return false;
    }

    try {
      // 初始化日志控制器
      if (_logController == null || _logController!.isClosed) {
        _logController = StreamController<String>.broadcast();
      }

      final args = buildLaunchArguments(
        mindustry: mindustry,
        loaderPath: loaderPath,
        maxMemory: maxMemory,
        windowSize: windowSize,
        maximize: maximize,
        extraArgs: cleanedExtraArgs,
        loaderArgs: _loaderArgsOf(mindustry),
      );

      final javaCmd = javaExecutable ?? 'java';

      // 「使用高性能显卡」：版本级三态覆盖全局开关（null = 跟随全局）
      final preferHighPerformance =
          mindustry.useBetterGPU ??
          config.setting.launchOptions.javaOptions.useBetterGPU;

      // Windows 的显卡首选项是系统级、按 exe 记的：启动前对齐一次（已一致就不写）
      GpuPreference.applyToExecutable(
        executablePath: javaCmd,
        preferHighPerformance: preferHighPerformance,
      );

      // 隔离时补环境变量：官方 ClientLauncher 先读 -Dmindustry.data.dir、读不到退回
      // MINDUSTRY_DATA_DIR；更低版本只能靠系统目录变量被顶走，游戏会在覆盖值后面
      // 再套一层 Mindustry；高性能显卡在 Linux 上就是靠环境变量让游戏走独显。
      // **Steam 版不走这一支**：它的数据目录靠工作目录定，改 APPDATA 反而指歪
      final gpuEnvironment = GpuPreference.launchEnvironment(
        preferHighPerformance: preferHighPerformance,
      );

      // Steam 版必须带 SteamAppId / SteamGameId，否则 Steam 客户端在跑时游戏会秒退
      // 并交给 Steam（见 `SteamLibrary.launchEnvironment`）
      final extraEnvironment = {
        ...gpuEnvironment,
        if (mindustry.steam) ...SteamLibrary.launchEnvironment(),
      };
      final dataDirOverridePath = mindustry.dataDirOverridePath;
      final releaseBuild = mindustry.releaseDouble;
      // Linux 老版本没有数据目录参数，只能靠 XDG_DATA_HOME 顶走（v104 起才认）
      final needsLinuxXdgDataHome =
          Platform.isLinux &&
          !MindustryVersionEra.supportsDataDirOverride(releaseBuild) &&
          MindustryVersionEra.supportsImplicitDataDirOverride(releaseBuild);
      final environment =
          mindustry.isolation && !mindustry.isViaLoader && !mindustry.steam
          ? {
              ...Platform.environment,
              'MINDUSTRY_DATA_DIR': dataDirOverridePath,
              'MINDUSTRY': dataDirOverridePath,
              if (Platform.isWindows) 'APPDATA': dataDirOverridePath,
              if (needsLinuxXdgDataHome) 'XDG_DATA_HOME': dataDirOverridePath,
              ...extraEnvironment,
            }
          : extraEnvironment.isEmpty
          ? null
          : {...Platform.environment, ...extraEnvironment};

      // 「自动唤醒 Steam」：先唤醒客户端，再等它真的登录进去 ——
      // 只等进程起来就往下走会得到「显示 Steam 版本但没有功能」（见 `SteamClient`）
      if (mindustry.steam && config.setting.launchOptions.autoWakeSteam) {
        // 点了通知就跳过等待：闭包共享这个标记，每轮询问一次
        var skipWaiting = false;
        final wake = await SteamClient.ensureRunning(
          // 等登录最长 90 秒
          onWaking: () => AppFeedback.notify(
            tone: FeedbackTone.info,
            icon: FeedbackIcon.hourglass,
            title: '正在启动 Steam',
            content:
                '若 Steam 启动后弹出「谁在玩游戏？」请先选好账号，后续才能使用 Steam 功能',
            duration: const Duration(seconds: 20),
            groupKey: 'steam_wake',
            action: FeedbackAction(
              label: '直接启动',
              onTap: () => skipWaiting = true,
            ),
          ),
          shouldSkip: () => skipWaiting,
        );
        if (wake.shouldWarn) {
          AppFeedback.notify(
            tone: FeedbackTone.warning,
            icon: FeedbackIcon.info,
            title: 'Steam 可能还没就绪',
            content: wake == SteamWakeOutcome.failed
                ? '没找到 Steam 客户端，将无法使用 Steam 功能；\n'
                      '（云存档 / 游戏时长 / 联机）'
                : 'Steam 是刚唤醒的，可能还没选好账号。若弹出「谁在玩游戏？」'
                      '请先选好，否则用不了 Steam 功能',
            duration: const Duration(seconds: 12),
            groupKey: 'steam_wake',
          );
        }
      }

      _reportedModMismatch = false;
      _jarProcess = await Process.start(
        javaCmd,
        args,
        runInShell: false,
        // Steam 版的数据目录算在工作目录上，其余版本用本体所在目录
        workingDirectory: mindustry.launchWorkingDirectory,
        environment: environment,
      );

      // 记录游戏数据目录，用于退出时清理 launchid.dat
      _dataPath = mindustry.dataPath;

      addLogAndPrint(
        .info,
        '进程 ID：${_jarProcess?.pid}，命令：java ${args.join(' ')}',
        tag: 'Launch',
      );

      // 监听进程日志（stdout + stderr）
      _listenToJarLogs();

      // 监听进程退出（释放资源）
      _jarProcess?.exitCode.then((code) {
        _logController?.add('exit $code');
        _logController?.close();
        _jarProcess = null;
        // 启动器主动停止后删掉残留哨兵，
        // 避免下次启动被误判为 mod 加载崩溃
        if (_stoppedByLauncher) {
          _stoppedByLauncher = false;
          _removeLaunchSentinelIfAny();
        }
      });
      return true;
    } catch (e) {
      _logController?.close();
      return false;
    }
  }

  /// Android：载荷齐了就把参数交给桥（这条路没有 `java -jar`，Java 是载荷里的 JRE）
  ///
  /// 与桌面那条路的区别：不校验桌面 JDK、不认窗口参数、不建 [Process]（游戏由桥在
  /// 自己起的进程里跑）；arc 原生库跟着**具体游戏版本**走，缺了就在这儿现下（同版本
  /// 只下一次）。`Bridge.launch` 只是把参数交出去，起没起来要看界面切没切到游戏
  /// 或 `<数据目录>/last_log.txt`；退出没有进程回调，由 [_watchBridgeGameExit] 盯
  /// Activity 生命周期
  Future<bool> _startWithBridge(
    Mindustry mindustry, {
    Memory? maxMemory,
    List<String> extraArgs = const [],
    BridgeLaunchParams? bridgeParams,
  }) async {
    if (_logController == null || _logController!.isClosed) {
      _logController = StreamController<String>.broadcast();
    }

    // 版本自己的安卓桥参数（GL 模式 / ANGLE / 禁用内置 JVM 参数 / 日志级别 / logcat / 额外桥参数）；未设置时跟随全局配置
    final runtimeOptions = BridgeRuntimeOptions.load();
    final params = bridgeParams ?? BridgeLaunchParams.loadFor(mindustry);
    final effectiveGlMode = params.resolveGlMode(
      globalDefault: runtimeOptions.bridgeGlMode,
    );
    final effectiveAngle = params.resolveAngle(
      globalDefault: runtimeOptions.bridgeAngle,
    );
    final rawAnglePath = params.resolveAnglePath(
      globalDefault: runtimeOptions.bridgeAnglePath,
    );
    final effectiveAnglePath = AngleLibrary.resolvePath(rawAnglePath);
    final effectiveNoJvmArgs = params.resolveNoJvmArgs(
      globalDefault: runtimeOptions.bridgeNoJvmArgs,
    );
    final effectiveLogLevel = params.resolveLogLevel(
      globalDefault: runtimeOptions.bridgeLogLevel,
    );
    final effectiveLogcat = params.resolveLogcat(
      globalDefault: runtimeOptions.bridgeLogcat,
    );
    final effectiveExtraArgs = params.resolveExtraArgs(
      globalDefault: runtimeOptions.bridgeExtraArgs,
    );
    addLogAndPrint(
      .info,
      'Android 桥：${params.describeForLaunch(glMode: effectiveGlMode, angle: effectiveAngle, anglePath: effectiveAnglePath, noJvmArgs: effectiveNoJvmArgs, logLevel: effectiveLogLevel, logcatEnabled: effectiveLogcat, extraText: effectiveExtraArgs)}'
      '${params.readError == null ? '' : '；读取失败原因：${params.readError}'}',
      tag: 'Launch',
    );

    if (!BridgeInstaller.isRuntimeReady()) {
      addLogAndPrint(
        .warning,
        'Android 桥的载荷不齐（缺 JRE 或 bridge.jar）：先走安装页',
        tag: 'Launch',
      );
      return false;
    }
    final bridgeJar =
        BridgeLibrary.selectedBridgeJar(preferredTag: params.bridgeTagOverride) ??
        BridgePayload.installedBridgeJar();
    if (bridgeJar == null) return false;

    final abi = await BridgeInstaller.detectDeviceAbi();
    if (abi == null) {
      addLogAndPrint(
        .warning,
        '问不出设备 ABI：载荷按 ABI 分包，起不来（设备信息请反馈）',
        tag: 'Launch',
      );
      return false;
    }

    // 走 Copper 加载器时直接注入 loader jar（loader-wrapper 已集成进 MDTCopper/loader，
    // 主类仍为 copper.wrapper.Main）；缺失时按原版启动，避免点了没反应
    var loaderJars = const <String>[];
    String? loaderMainClass;
    if (mindustry.isViaLoader) {
      final desktopLoader = usableLoaderPath(mindustry);
      if (desktopLoader != null) {
        loaderJars = [desktopLoader];
        loaderMainClass = BridgePayload.wrapperMainClass;
      } else {
        addLogAndPrint(
          .warning,
          'Android 桥：模组加载器缺失，这次按原版启动，mod 不会加载',
          tag: 'Launch',
        );
      }
    }

    final nativePlan = await BridgeLauncher.nativePlanOf(
      mindustry,
      onStatus: (status) =>
          addLogAndPrint(.info, 'Android 桥：$status', tag: 'Bridge'),
    );
    String? arcDirPath;
    if (nativePlan == null) {
      addLogAndPrint(
        .warning,
        '查不到这个版本用的原生库：不带原生库启动，游戏很可能起不来',
        tag: 'Launch',
      );
    } else {
      final nativeDirPath = AppPaths.bridgeArcDirPath(nativePlan.ref, abi);
      arcDirPath = nativeDirPath;
      final nativeFolder = Directory(nativeDirPath);
      // GDX 的两个文件是固定名单：缺一个就补装（上次下载 / 解压失败留下的半份）
      final needsInstall = nativePlan.isGdx
          ? BridgePayload.gdxAndroidLibNames.any(
              (name) => !File(p.join(nativeDirPath, name)).existsSync(),
            )
          : (!nativeFolder.existsSync() || nativeFolder.listSync().isEmpty);
      if (needsInstall) {
        try {
          await BridgeInstaller.installNatives(
            plan: nativePlan,
            abi: abi,
            onStatus: (status) =>
                addLogAndPrint(.info, 'Android 桥：$status', tag: 'Bridge'),
          );
        } catch (error) {
          addLogAndPrint(
            .warning,
            '原生库装不上：${removeNewlines('$error')}（先照起）',
            tag: 'Launch',
          );
        }
      }
    }

    final jvmArgs = [
      ...BridgeLauncher.jvmArgsFrom(maxMemory: maxMemory),
      ...extraArgs.where(
        (arg) => arg.isNotEmpty && !BridgeLauncher.isDesktopOnlyJvmArg(arg),
      ),
      ...BridgeLauncher.gcSafetyArgsFor(abi),
    ];

    final perVersionJre = JreLibrary.versionFromMindustryJava(mindustry.java);
    final jreDirPath =
        perVersionJre != null && JreLibrary.hasVersion(perVersionJre)
        ? JreLibrary.jreRootPathOf(perVersionJre)
        : JreLibrary.selectedJreRoot();

    final args = BridgeLauncher.buildArguments(
      gameJar: mindustry.resolvedJarPath,
      dataPath: mindustry.dataPath,
      cacheDirPath: BridgeLauncher.cacheDirPathFor(mindustry),
      jreDirPath: jreDirPath,
      arcDirPath: arcDirPath,
      jvmArgs: jvmArgs,
      loaderJars: loaderJars,
      loaderMainClass: loaderMainClass,
      loaderArgs: _loaderArgsOf(mindustry),
      glMode: effectiveGlMode,
      angle: effectiveAngle,
      angleDirPath: effectiveAnglePath,
      noJvmArgs: effectiveNoJvmArgs,
      logLevel: effectiveLogLevel,
      logcat: effectiveLogcat,
      extraBridgeArgs: LaunchArgGuard.guardBridgeArgs(effectiveExtraArgs).args,
    );

    try {
      await AndroidCall.launchBridge(bridgeJar.path, args);
    } catch (error) {
      addLogAndPrint(
        .error,
        '交给桥启动失败：${removeNewlines('$error')}',
        tag: 'Launch',
      );
      _logController?.close();
      return false;
    }

    _dataPath = mindustry.dataPath;
    _watchBridgeGameExit();
    addLogAndPrint(
      .info,
      'Android 桥：已交给桥启动（${mindustry.tag}）：${args.join(' ')}',
      tag: 'Launch',
    );
    return true;
  }

  /// Android ART 直跑路径（`android-wrapper`）：直接运行官方或第三方 `.apk`
  ///
  /// 跳过 `BridgeInstaller.isRuntimeReady()` 的 JRE 检查与 arc/GDX 原生库安装，
  /// 按两阶段执行：`buildWrapper`（后台线程准备按实例隔离的 `-C` 缓存）→ `launchWrapper`，
  /// 随后直接复用 `_watchBridgeGameExit()` 监听 `:mdt_process` 退出。
  Future<bool> _startWithWrapper(
    Mindustry mindustry, {
    void Function(String status)? onStatus,
  }) async {
    if (_logController == null || _logController!.isClosed) {
      _logController = StreamController<String>.broadcast();
    }

    if (mindustry.isViaLoader) {
      const msg =
          'APK 版本走 android-wrapper（ART 路径），不支持 Copper 模组加载器；'
          '请切回原版启动或使用桌面版 .jar 走 Android 桥';
      addLogAndPrint(.warning, msg, tag: 'Wrapper');
      _logController?.add(msg);
      _logController?.close();
      return false;
    }

    final apkPath = mindustry.resolvedJarPath;
    if (!await File(apkPath).exists()) {
      addLogAndPrint(.warning, '游戏 APK 不存在：$apkPath', tag: 'Wrapper');
      _logController?.close();
      return false;
    }

    final wrapperParams = WrapperLaunchParams.loadFor(mindustry);
    final wrapperJar = await WrapperLibrary.ensureWrapperJar(
      preferredTag: wrapperParams.wrapperTagOverride,
      onStatus: (status) {
        onStatus?.call(status);
        addLogAndPrint(.info, 'android-wrapper：$status', tag: 'Wrapper');
      },
    );
    if (wrapperJar == null || !wrapperJar.existsSync()) {
      addLogAndPrint(
        .error,
        'android-wrapper 载荷不可用：缺少 wrapper.jar，请检查网络或手动放入内部存储',
        tag: 'Wrapper',
      );
      _logController?.close();
      return false;
    }

    final cacheDir = WrapperLauncher.cacheDirPathFor(mindustry);
    final dataDir = mindustry.dataPath;
    await Directory(cacheDir).create(recursive: true);
    await Directory(dataDir).create(recursive: true);

    final wrapperDebug =
        wrapperParams.resolveDebug(
          globalDefault: BridgeRuntimeOptions.load().androidWrapperDebug,
        ) ||
        kDebugMode;
    final buildArgs = WrapperLauncher.buildArguments(
      apkPath: apkPath,
      cacheDirPath: cacheDir,
      debug: wrapperDebug,
    );
    final launchArgs = WrapperLauncher.launchArguments(
      apkPath: apkPath,
      dataPath: dataDir,
      cacheDirPath: cacheDir,
      debug: wrapperDebug,
    );

    try {
      onStatus?.call('正在准备运行缓存…');
      addLogAndPrint(
        .info,
        'android-wrapper：准备缓存（${mindustry.tag}）：${buildArgs.join(' ')}',
        tag: 'Wrapper',
      );
      await AndroidCall.buildWrapper(wrapperJar.path, buildArgs);

      onStatus?.call('正在启动游戏…');
      await AndroidCall.launchWrapper(wrapperJar.path, launchArgs);
    } catch (error) {
      final line = 'android-wrapper 启动失败：${removeNewlines('$error')}';
      addLogAndPrint(.error, line, tag: 'Wrapper');
      _logController?.add(line);
      _logController?.close();
      return false;
    }

    _dataPath = dataDir;
    _watchBridgeGameExit();
    addLogAndPrint(
      .info,
      'android-wrapper：已交给 wrapper 启动（${mindustry.tag}）：${launchArgs.join(' ')}',
      tag: 'Launch',
    );
    return true;
  }

  /// 桥启动之后开始盯游戏退出
  ///
  /// 桥在自己的进程里跑游戏（`:mdt_process`），Dart 侧没有 [Process] 可以等；能用的
  /// 信号只有 Activity 生命周期 —— 游戏 Activity 与启动器同在一个 task，它起来后
  /// 启动器退到后台，它结束（正常退出或崩掉）后启动器回到前台
  void _watchBridgeGameExit() {
    _bridgeExitWatcher?.stop();
    _bridgeExitWatcher = BridgeGameExitWatcher(
      onGameExit: _reportBridgeGameExit,
      isGameProcessRunning: Platform.isAndroid
          ? AndroidCall.isGameProcessRunning
          : null,
    )..start();
  }

  /// 桥的这次运行结束了：往日志流补一条退出事件，任务侧现成的退出分支照常收尾
  ///
  /// 桥不给退出码，崩溃与正常退出在 Activity 上分不出来，一律按正常退出报
  void _reportBridgeGameExit() {
    final controller = _logController;
    if (controller == null || controller.isClosed) return;
    controller.add('exit 0');
    controller.close();
  }

  void _listenToJarLogs() {
    if (_jarProcess == null || _logController == null) return;

    // 监听标准输出（游戏正常日志）
    _jarProcess!.stdout.transform(systemEncoding.decoder).listen((log) {
      if (log.isNotEmpty) {
        _logController?.add(' ${log.trim()}');
        addCustomLog(' ${log.trim()}');
        _maybeReportModMismatch(log);
      }
    });

    // 监听错误输出（异常/报错日志）
    _jarProcess!.stderr.transform(systemEncoding.decoder).listen((error) {
      if (error.isNotEmpty) {
        _logController?.add(' ${error.trim()}');
        addCustomLog(' ${error.trim()}');
        _maybeReportModMismatch(error);
      }
    });
  }

  void _maybeReportModMismatch(String line) {
    if (_reportedModMismatch || !line.contains('Incompatible mods')) return;
    _reportedModMismatch = true;
    AppFeedback.notify(
      tone: FeedbackTone.warning,
      icon: FeedbackIcon.extensionOff,
      title: '模组不一致，房客被踢',
      content: '双方启用的模组必须一致；先把多余模组关掉再联机',
      groupKey: 'mod_mismatch',
    );
  }

  /// 结束游戏。
  ///
  /// Android 上游戏由桥跑在 `:mdt_process` 里，Dart 侧没有句柄 ⇒ 请宿主去杀
  /// （`GameProcess` 那套 —— 桥每次启动前清上一局用的也是同一份）。
  /// 进程一没，游戏 Activity 就结束、启动器回到前台，退出事件由
  /// [BridgeGameExitWatcher] 照常上报
  Future<bool> stopMindustryJar() async {
    if (Platform.isAndroid) {
      addLogAndPrint(.info, '请求结束游戏进程', tag: 'Launch');
      try {
        await AndroidCall.killGameProcess();
      } on Object catch (error) {
        addLog(.warning, '结束游戏进程失败：${removeNewlines('$error')}', tag: 'Launch');
      }
      return true;
    }

    final process = _jarProcess;
    if (process == null) return true;

    try {
      _stoppedByLauncher = true; // 主动停止：退出后清理残留哨兵
      final pid = process.pid;
      if (Platform.isWindows) {
        // Windows 上用 taskkill /T /F 连带结束整个进程树，避免子进程残留
        final result = await Process.run('taskkill', ['/PID', '$pid', '/T', '/F']);
        if (result.exitCode != 0) {
          process.kill(ProcessSignal.sigkill);
        }
        await process.exitCode.timeout(
          const Duration(seconds: 3),
          onTimeout: () => -1,
        );
      } else {
        process.kill(ProcessSignal.sigterm);
        await process.exitCode.timeout(
          const Duration(seconds: 2),
          onTimeout: () async {
            process.kill(ProcessSignal.sigkill);
            return process.exitCode.timeout(
              const Duration(seconds: 2),
              onTimeout: () => -1,
            );
          },
        );
      }
      addLogAndPrint(.info, '游戏进程已关闭', tag: 'Launch');
      _logController?.close();
      _jarProcess = null;
      return true;
    } catch (e) {
      addLogAndPrint(
        .warning,
        '关闭游戏进程失败：${removeNewlines('$e')}',
        tag: 'Launch',
      );
      return false;
    }
  }

  /// 组装启动参数（纯函数，方便用例覆盖两种启动方式）
  ///
  /// 官方 Jar：`-jar <游戏本体> <游戏参数>`
  /// 走加载器：`-jar <loader> -G <游戏本体> -D <数据目录> [loader 参数] -- <游戏参数>`，
  /// 数据目录交给加载器（它自己把目录注入游戏），所以不再塞 `-Dmindustry.data.dir`
  @visibleForTesting
  static List<String> buildLaunchArguments({
    required Mindustry mindustry,
    required String? loaderPath,
    Memory? maxMemory,
    WindowSize? windowSize,
    bool? maximize,
    List<String> extraArgs = const [],
    List<String> loaderArgs = const [],
  }) {
    return [
      if (maxMemory != null && maxMemory.inGB > 0.1)
        '-Xmx${maxMemory.mb}m'
      else
        '-Xmx512m',
      if (mindustry.needsDataDirArg)
        '-Dmindustry.data.dir=${mindustry.dataDirOverridePath}',
      ...extraArgs.where((arg) => arg.isNotEmpty),
      '-jar',
      if (mindustry.isViaLoader) loaderPath! else mindustry.resolvedJarPath,
      if (mindustry.isViaLoader) ...[
        '-G',
        mindustry.resolvedJarPath,
        '-D',
        mindustry.dataDirOverridePath,
        ...loaderArgs,
        '--',
      ],
      ..._buildMindustryArgs(windowSize: windowSize, maximize: maximize),
    ];
  }

  /// 取这个版本可用的 loader：优先它自己指定的，其次库里第一个；都没有返回 null
  static String? usableLoaderPath(Mindustry mindustry) =>
      LoaderLibrary.usablePath(mindustry.resolvedLauncherPath);

  /// 该版本当前是否实际处于 Copper 模组加载器的原版模式（`--vanilla`）：
  /// 仅对走 Copper 模组加载器的版本生效，综合「手写 `loaderArgs` 包含 `--vanilla`」
  /// 与「单版本覆写 > 全局默认」开关。
  @visibleForTesting
  static bool isVanillaModeActive(
    Mindustry version, {
    bool? globalVanillaMode,
  }) {
    if (!version.isViaLoader) return false;
    final guarded = LaunchArgGuard.guardLoaderArgs(version.loaderArgs).args;
    if (guarded.contains('--vanilla')) return true;
    return version.loaderVanillaMode ??
        globalVanillaMode ??
        BridgeRuntimeOptions.load().copperLoaderVanillaMode;
  }

  /// 从 `loaderArgs` 文本中移除独立的 `--vanilla` 标志（供模组页一键关闭原版模式时联动清理）
  @visibleForTesting
  static String? stripVanillaFlagFromLoaderArgs(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final cleaned = raw
        .replaceAll(RegExp(r'(?:^|\s+)--vanilla(?=\s|\$)'), ' ')
        .trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  /// 解析版本最终传给 Copper Loader 的参数：
  /// 先合并「单版本覆写 > 全局默认」的原版模式（开启时注入 `--vanilla`，已手写则不重复），
  /// 再追加版本里手填的 `loaderArgs`（使用 [LaunchArgGuard] 做引号解析与错误格式容错）。
  @visibleForTesting
  static List<String> resolveLoaderArgs(
    Mindustry version, {
    bool? globalVanillaMode,
  }) {
    final guarded = LaunchArgGuard.guardLoaderArgs(version.loaderArgs).args;
    final vanillaEnabled =
        version.loaderVanillaMode ??
        globalVanillaMode ??
        BridgeRuntimeOptions.load().copperLoaderVanillaMode;
    if (!vanillaEnabled || guarded.contains('--vanilla')) return guarded;
    return ['--vanilla', ...guarded];
  }

  static List<String> _loaderArgsOf(Mindustry version) =>
      resolveLoaderArgs(version);

  static List<String> _buildMindustryArgs({
    WindowSize? windowSize,
    bool? maximize,
  }) {
    final args = <String>[];

    if (windowSize != null) {
      args.add('-width');
      args.add('${windowSize.width}');
      args.add('-height');
      args.add('${windowSize.height}');
    }
    if (maximize != null) {
      args.add('-maximized');
      args.add(maximize.toString());
    } else if (windowSize != null) {
      args.add('-maximized');
      args.add('false');
    }

    return args;
  }

  void dispose() {
    _bridgeExitWatcher?.stop();
    _bridgeExitWatcher = null;
    _logController?.close();
    _logController = null;
    if (_jarProcess != null) {
      _stoppedByLauncher = true; // 应用关闭强制终止：退出后清理残留哨兵
      _jarProcess?.kill();
    }
  }

  /// 删除残留的 Mindustry 启动哨兵文件 launchid.dat
  /// 游戏自身崩溃退出时不清理，保留原生的崩溃保护机制
  Future<void> _removeLaunchSentinelIfAny() async {
    final dataPath = _dataPath;
    if (dataPath == null) return;
    final sentinel = File(p.join(dataPath, 'launchid.dat'));
    try {
      if (await sentinel.exists()) {
        await sentinel.delete();
        addLogAndPrint(.info, '启动被中断：已删除残留的 launchid.dat', tag: 'Launch');
      }
    } catch (e) {
      addLogAndPrint(
        .info,
        '删除 launchid.dat 失败：${removeNewlines('$e')}',
        tag: 'Launch',
      );
    }
  }
}

/// 桥那条路的游戏退出判据（Android）
///
/// 桥在自己的进程里跑游戏，Dart 侧没有进程句柄；可用的只有 Activity 生命周期 ——
/// 游戏 Activity 与启动器同在一个 task，它起来后启动器退到后台，它结束（正常退出或
/// 崩掉）后启动器回到前台 ⇒ 只认「离开过前台、又回到前台」这一条。
///
/// 回到前台不一定就是游戏结束了（用户从最近任务切回来、游戏还在跑），所以有
/// [isGameProcessRunning] 时先问一句；它返回 null 表示判不了，先按间隔有限重问，
/// 仍是判不了才按已退出兜底 —— 判不了不等于已退出，不能直接上报
///
/// **一次桥运行只报一次**：重复报会让任务侧把退出收尾（含退出后云存档上传）做两遍
class BridgeGameExitWatcher {
  BridgeGameExitWatcher({
    required void Function() onGameExit,
    this.isGameProcessRunning,
    this.undecidedRetryCount = 3,
    this.undecidedRetryInterval = const Duration(seconds: 1),
  }) : _onGameExit = onGameExit;

  final void Function() _onGameExit;

  /// 问宿主游戏进程还在不在；null = 这个平台上判不了
  final Future<bool?> Function()? isGameProcessRunning;

  /// 判不了时最多再问几次
  final int undecidedRetryCount;

  /// 判不了时两次询问之间的间隔
  final Duration undecidedRetryInterval;

  AppLifecycleListener? _listener;

  bool _leftForeground = false;

  /// 有一次询问还在进行，避免前后台来回切时叠出多条重试链
  bool _checking = false;

  /// 报过就收手（`start()` 会重置；一次桥运行一份 watcher）
  bool _reported = false;

  /// 把参数交给桥之后调用：游戏 Activity 这时才刚要起来
  void start() {
    stop();
    _reported = false;
    _listener = AppLifecycleListener(onStateChange: handleLifecycleState);
  }

  /// 不再监听：启动失败、任务收尾、启动器关闭
  void stop() {
    _listener?.dispose();
    _listener = null;
    _leftForeground = false;
    _checking = false;
  }

  /// 判据本体，用例直接喂状态
  @visibleForTesting
  void handleLifecycleState(AppLifecycleState state) {
    if (_reported) return;
    if (state != AppLifecycleState.resumed) {
      _leftForeground = true;
      return;
    }
    if (!_leftForeground) return;
    _leftForeground = false;

    final check = isGameProcessRunning;
    if (check == null) {
      _report();
      return;
    }
    unawaited(_reportAfterCheck(check));
  }

  /// 回到前台先问宿主：游戏进程还在就只是切了应用，继续等下一次
  ///
  /// 判不了时按间隔重问有限次，期间一律不报退出；最后一次仍判不了才走旧兜底
  Future<void> _reportAfterCheck(Future<bool?> Function() check) async {
    if (_checking) return;
    _checking = true;
    try {
      for (var attempt = 0; attempt <= undecidedRetryCount; attempt++) {
        if (_reported || _listener == null) return;
        final running = await _askRunning(check);
        if (running == true) return;
        if (running == false) {
          _report();
          return;
        }
        if (attempt < undecidedRetryCount) {
          await Future<void>.delayed(undecidedRetryInterval);
        }
      }
      addLog(.warning, '多次查不到游戏进程状态，按已退出处理', tag: 'Launch');
      _report();
    } finally {
      _checking = false;
    }
  }

  /// 问一次宿主；异常按判不了处理
  Future<bool?> _askRunning(Future<bool?> Function() check) async {
    try {
      return await check();
    } on Object catch (error) {
      addLog(.warning, '查询游戏进程失败：${removeNewlines('$error')}', tag: 'Launch');
      return null;
    }
  }

  void _report() {
    if (_reported || _listener == null) return;
    _reported = true;
    stop();
    _onGameExit();
  }
}
