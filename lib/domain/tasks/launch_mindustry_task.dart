import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_runtime.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/be_version.dart';
import 'package:copper_launcher/domain/bridge_installer.dart';
import 'package:copper_launcher/domain/bridge_launch_params.dart';
import 'package:copper_launcher/domain/bridge_runtime_options.dart';
import 'package:copper_launcher/domain/bridge_launcher.dart';
import 'package:copper_launcher/domain/cloud/cloud_auto_sync.dart';
import 'package:copper_launcher/domain/crash/crash_diagnosis.dart';
import 'package:copper_launcher/domain/crash/crash_diagnoser.dart';
import 'package:copper_launcher/domain/crash/crash_evidence.dart';
import 'package:copper_launcher/domain/crash/launch_evidence.dart';
import 'package:copper_launcher/domain/launch_arg_guard.dart';
import 'package:copper_launcher/domain/launch_exit.dart';
import 'package:copper_launcher/domain/launch_record.dart';
import 'package:copper_launcher/domain/launch_settings_override.dart';
import 'package:copper_launcher/domain/loader_library.dart';
import 'package:copper_launcher/domain/mindustry_launcher.dart';
import 'package:copper_launcher/domain/wrapper_library.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_multiplayer_service.dart';
import 'package:copper_launcher/domain/shortcut_session.dart';
import 'package:copper_launcher/domain/shared_data_dir_guard.dart';
import 'package:copper_launcher/domain/shortcut_launch.dart';
import 'package:copper_launcher/domain/steam_version.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/generated/android_call.g.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/util/auto_memory.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/game_process_watch.dart';
import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:copper_launcher/util/io/java/java_compat.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/launcher_tray.dart';

import 'package:copper_launcher/util/system_info.dart';
import 'package:path/path.dart' as p;

import 'package:copper_launcher/domain/task_log.dart';
import 'package:copper_launcher/domain/app_feedback.dart';

class LaunchMindustryTask extends Task {
  static void Function({required int releaseInt})? javaMissingPromptHandler;

  @override
  TaskIcon get displayIcon => TaskIcon.rocket;

  @override
  String get displayTitle => '启动';

  final Mindustry mindustry;

  final launcher = MindustryLauncher();

  /// 本次启动时刻；游戏退出成功时用于计算本次游玩时长
  DateTime? _launchStartTime;

  /// `exit` 只收尾一次：自更新接管与手动结束都可能走到这里
  bool _exitHandled = false;
  bool _finished = false;
  bool _cancelled = false;

  /// 这一局的所有权已移交给 UI：退出时不再由本任务上传 / 写 config / 走快捷启动收尾
  bool _ownershipTransferred = false;

  /// 这一局正在退出/已被接管：交接时不要再写 session，交给本任务或新 owner 收尾
  bool get isExiting => _exitHandled || _finished || _ownershipTransferred;

  /// 交接进行中：退出收尾要等所有权结果，避免 UI 和服务同时上传
  Completer<bool>? _handoffDecision;

  /// 交接前先挂起收尾；等服务拉起成功/失败后再决定谁收尾
  void prepareHandoff() {
    _handoffDecision ??= Completer<bool>();
  }

  /// 服务已确认接手（transferred=true）或拉起失败（false）
  void completeHandoff({required bool transferred}) {
    _ownershipTransferred = transferred;
    final decision = _handoffDecision;
    _handoffDecision = null;
    if (decision != null && !decision.isCompleted) {
      decision.complete(transferred);
    }
  }

  Future<bool> waitHandoffDecision() async {
    final decision = _handoffDecision;
    if (decision == null) return _ownershipTransferred;
    return decision.future;
  }

  /// 服务把运行中的游戏完全交给 UI 时调用（游戏进程不动）
  void transferOwnership() {
    _ownershipTransferred = true;
  }

  /// 本次游玩时长；无界面服务用它写会话，不写 config
  Duration? _playedDuration;
  Duration? get playedDuration => _playedDuration;

  /// 正在跑的游戏进程 pid（服务进程用它写会话）
  int? get gamePid => launcher.processId;

  /// 桥侧「取消启动」收尾；和手动结束进程区分开
  bool _launchCanceled = false;

  /// 本次启动真正生效的 Java 与堆，退出诊断按这份事实判
  String? _launchJavaPath;
  int? _launchMemoryMb;

  /// 游戏 stdout 尾部，只留最近若干行给诊断
  final _stdoutTail = StdoutTailBuffer();

  /// 这次启动到过主菜单（日志里出现过 `Total time to load`，或 Android 桥已成功拉起）
  bool _reachedMainMenu = false;
  bool get reachedMainMenu => _reachedMainMenu;

  /// 最近一次退出后的崩溃诊断结论
  CrashDiagnosis? _lastDiagnosis;
  CrashDiagnosis? get lastDiagnosis => _lastDiagnosis;

  /// 启动失败或异常退出时的兜底可读错误信息
  String? _lastErrorMessage;
  String? get lastErrorMessage => _lastErrorMessage;

  /// 自更新重启后接管的新进程 PID（null 表示没接管）
  int? _adoptedPid;
  String? get adoptedBuild => _adoptedBuild;
  String? _adoptedBuild;

  LaunchMindustryTask(this.mindustry);

  bool _cancelling = false;
  Future<void>? _finishRunFuture;

  @override
  void cancel() async {
    if (_cancelling) return;
    _cancelling = true;
    _cancelled = true;
    _restoreShortcutOverlay();
    final adopted = _adoptedPid;
    _adoptedPid = null;
    _adoptedBuild = null;
    if (adopted != null) {
      GameProcessWatch.kill(adopted);
      _removeLaunchSentinel();
      addLog(.info, '结束自更新后重启的游戏进程 $adopted', tag: 'BE');
    }
    await launcher.stopMindustryJar();
    // 让刚触发的 _handleExit -> _finishRun 有机会先挂上 CloudAutoSync.afterGameExit 任务，
    // 避免 status 变为 cancel 后出现 running -> idle -> syncing 的瞬变闪烁
    await Future<void>.delayed(Duration.zero);
    final finishFuture = _finishRunFuture;
    if (finishFuture != null) {
      try {
        await finishFuture.timeout(const Duration(seconds: 1));
      } catch (_) {}
    }
    super.cancel();
    launcher.dispose();
  }

  @override
  void pause() => cancel();

  Future<void> _launch() async {
    try {
      await _launchGame();
    } catch (e) {
      _restoreShortcutOverlay();
      _lastErrorMessage = '启动失败：${removeNewlines('$e')}';
      recordTaskLog(LogEntry(LogType.error, _lastErrorMessage!));
      addLog(.error, _lastErrorMessage!, tag: 'Launch');
      if (AppRuntime.headless) {
        AppRuntime.markNeedsUi('launch_error');
        status = TaskStatus.failed;
        updateDisplay();
        return;
      }
      AppFeedback.notify(
        tone: FeedbackTone.danger,
        icon: FeedbackIcon.error,
        title: '启动失败',
        content: '详见运行日志',
        groupKey: 'launch_error',
        action: FeedbackAction(label: '查看日志', onTap: AppFeedback.openTaskDrawer),
      );
      status = TaskStatus.failed;
      updateDisplay();
    }
  }

  Future<void> _launchGame() async {
    // 上次桥侧取消可能留下标记；新一局先清掉，避免误判
    _clearLaunchCanceledMarker();

    TaskLogManager.addLog(LogEntry(LogType.info, '正在启动游戏 [${mindustry.tag}]'));

    final launchOption = config.setting.launchOptions;

    // Steam 版特化：Steam 更新会把本体 jar 就地换掉（还是同一个路径），
    // 启动前核一次版本，变了就更新记录（数据目录绑定也顺手补齐）
    if (mindustry.steam) {
      try {
        final change = await SteamVersion.refresh(mindustry);
        if (change != null) {
          recordTaskLog(
            LogEntry(
              LogType.info,
              'Steam 版已更新：${mindustry.tag}（${change.description}）',
            ),
          );
        }
      } catch (e) {
        addLog(.warning, 'Steam 版本检查失败：${removeNewlines('$e')}', tag: 'Steam');
      }
    }

    // BE 版同理：游戏自更新会先下载到 be_builds 再原地覆盖本体，
    // 启动前核一次，记录里的 release 才跟得上
    if (mindustry.isBe && !mindustry.steam) {
      try {
        final change = await BeVersion.refresh(mindustry);
        if (change != null) {
          recordTaskLog(
            LogEntry(
              LogType.info,
              '游戏本体已更新：${mindustry.tag}（${change.description}）',
            ),
          );
        }
      } catch (e) {
        addLog(.warning, 'BE 版本检查失败：${removeNewlines('$e')}', tag: 'BE');
      }
    }

    // 老配置可能没存大版本号（下载前），启动时从 jar 的 version.properties 补读一次并回写；
    // 新下载的版本已有 versionNumber，跳过此 IO
    if (mindustry.versionNumber == null) {
      try {
        final major = int.tryParse(
          (await FileReader.fromPath(
                mindustry.resolvedJarPath,
              )).mindustry?.version ??
              '',
        );
        if (major != null) {
          mindustry.versionNumber = major;
          if (!AppRuntime.headless) config.save();
        }
      } catch (_) {
        // 读取失败仅影响后续降级判定，不阻塞启动
      }
    }

    // settings.bin 覆写支持：仅 v7+（build ≥ 136，大版本 ≥ 7；数据目录才在版本内）
    // 低版本（io.anuke 时代）数据固定在 %APPDATA%，写入无效且无意义，整体跳过覆写
    final supportsSettingsOverride =
        (mindustry.versionNumber ?? mindustry.releaseInt) >= 7;

    //窗口大小和最大化在jvm的启动参数（fullscreen 写 settings.bin 需版本支持，老版本无相关参数，无法支持）
    WindowSize? winSize;
    bool? maximize;
    var fullscreen = false;
    switch (launchOption.gameWindowSizeSet) {
      case GameWindowSizeSet.fullScreen:
        fullscreen = true;
        break;
      case GameWindowSizeSet.gameDefault:
        break;
      case GameWindowSizeSet.maximize:
        maximize = true;
        break;
      case GameWindowSizeSet.custom:
        winSize = launchOption.customWindowSize;
        break;
    }

    Memory? maxMemory;
    final versionAuto = mindustry.autoMemory;

    if (versionAuto != null) {
      maxMemory = versionAuto ? null : mindustry.memory;
    } else {
      maxMemory = launchOption.autoMemory ? null : launchOption.memory;
    }

    // 自动分配内存：可用内存 + 启用 mod 体积估算合适的最大堆
    maxMemory ??= await _autoAllocateMemory(mindustry);

    // 大版本来自 jar 的 version.properties（已在启动开头补读/下载时存好）；
    // 走模组加载器时要抬到加载器要求的 Java 下限（Mixin 引擎要 17+）
    final releaseInt = mindustry.versionNumber ?? mindustry.releaseInt;
    final targetJavaMajor = mindustry.isViaLoader
        ? JavaCompat.recommendedForLoader(releaseInt)
        : JavaCompat.recommendedFor(releaseInt);

    String? javaPath = mindustry.java ?? launchOption.javaOptions.selectedJava;

    // Android 上没有「桌面 JDK」这回事：Java 用桥载荷里的 JRE，这整段选择与校验
    // 都不该走 —— 否则设备上一份 Java 都没有，任务会先在这里收尾成「未找到可用 Java」
    if (!Platform.isAndroid) {
      // Steam 版原版启动固定用 Steam 自带的 JRE；走加载器时要换完整 JDK
      // （那份 JRE 只含 java.base + jdk.unsupported，带不了 Guava/Mixin）
      final steamJava = mindustry.steam && !mindustry.isViaLoader
          ? SteamVersion.javaFor(mindustry)
          : null;

      if (steamJava != null) {
        javaPath = steamJava;
        recordTaskLog(LogEntry(LogType.info, 'Steam 版：固定用 Steam 自带的 JRE'));
      } else if (javaPath == 'auto') {
        javaPath = _autoPickJava(
          launchOption.javaOptions.javas,
          targetJavaMajor,
        );
      } else {
        //记录形态（数据根内的相对路径）要还原成可用路径才能起进程
        javaPath = AppPaths.resolveStoredPath(javaPath);
      }

      // 启动前兜底：选中路径已失效（被删/移动）则回退自动选择；仍无则中止并提示
      if (javaPath != null && !File(javaPath).existsSync()) {
        recordTaskLog(LogEntry(LogType.warning, 'Java 路径失效：$javaPath，回退自动选择'));
        javaPath = _autoPickJava(
          launchOption.javaOptions.javas,
          targetJavaMajor,
        );
      }
      if (javaPath == null) {
        _lastErrorMessage = '未找到可用 Java：无法启动';
        recordTaskLog(LogEntry(LogType.error, _lastErrorMessage!));
        addLog(.error, _lastErrorMessage!, tag: 'Launch');
        if (AppRuntime.headless) {
          // 无界面服务：交给 UI 处理，自己收尾
          AppRuntime.markNeedsUi('java');
          status = TaskStatus.failed;
          updateDisplay();
          return;
        }
        // 快捷启动时窗口是隐藏的，先把界面叫出来再弹提示
        await LauncherTray.instance.ensureVisibleForPrompt();
        javaMissingPromptHandler?.call(releaseInt: releaseInt);
        status = TaskStatus.failed;
        updateDisplay();
        return;
      }
    }

    final rawJvmParameter =
        mindustry.jvmParameter ?? launchOption.javaOptions.jvmParameter;

    // 云存档：启动前按需把云端那份拉下来；**冲突要玩家选，没选就不启动**
    var cloudReady = true;
    final fromShortcut = ShortcutSession.isLaunchedFromShortcut;
    final quickCloudSync =
        !fromShortcut ||
        config.setting.personalizationOptions.quickLaunchCloudSync;
    if (!quickCloudSync) {
      addLog(.info, '快捷启动：设置关闭了云同步，跳过启动前检查 [${mindustry.tag}]', tag: 'Cloud');
    } else if (AppRuntime.headless && Platform.isAndroid) {
      // 安卓无界面快捷启动：断网时不要等云同步超时，先把游戏拉起来
      final online = await AndroidCall.isNetworkAvailable();
      if (online) {
        cloudReady = await CloudAutoSync.beforeLaunch(
          mindustry,
          onNeedsUi: () async => false,
        );
      } else {
        addLog(.info, '无网络：跳过启动前云同步，先启动 [${mindustry.tag}]', tag: 'Cloud');
      }
    } else {
      cloudReady = await CloudAutoSync.beforeLaunch(
        mindustry,
        onNeedsUi: AppRuntime.headless
            ? () async => false
            : () async {
                await LauncherTray.instance.ensureVisibleForPrompt();
                return true;
              },
      );
    }
    if (!cloudReady) {
      if (AppRuntime.headless) {
        // 无界面服务弹不了冲突窗：标成需要 UI，任务收尾后服务拉起界面
        AppRuntime.markNeedsUi('cloud');
        recordTaskLog(LogEntry(LogType.info, '云存档冲突需要界面处理，交给启动器'));
        addLog(.info, '无界面服务：云存档冲突需要界面处理 [${mindustry.tag}]', tag: 'Cloud');
        status = TaskStatus.cancel;
        updateDisplay();
        return;
      }
      recordTaskLog(LogEntry(LogType.info, '云存档冲突没处理，已停止启动'));
      addLog(.info, '云存档冲突没处理，停止启动 [${mindustry.tag}]', tag: 'Cloud');
      status = TaskStatus.cancel;
      updateDisplay();
      return;
    }

    // 设置覆写必须放在启动前云同步**之后**读文件：云恢复会把 settings.bin 整份换掉，
    // 先读再写会拿旧快照判断「有没有变化」（恢复出来的差异被跳过 = 覆写偶发不生效），
    // 或者把刚恢复的云端内容用旧快照盖回去
    final user = config.setting.currentGameUser;
    final overrideIdentity =
        config.setting.getCustomSetting('game_user_override', true) == true;
    final multiplayer = MdtbbsMultiplayerService.instance.state.value;
    final overrideRequested =
        config.setting.mindustrySettingsOverride ||
        (overrideIdentity && user != null);
    final overrideResult = await applyLaunchSettingsOverride(
      settingPath: mindustry.settingPath,
      supportsOverride: supportsSettingsOverride,
      overrideEnabled: config.setting.mindustrySettingsOverride,
      settingsPatch: config.setting.mindustrySettings,
      fullscreen: fullscreen,
      identityName: overrideIdentity ? user?.name : null,
      identityColor: overrideIdentity ? user?.color : null,
      forceBackgroundPauseOff: multiplayer.inSession,
    );
    _reportSettingsOverride(overrideResult, requested: overrideRequested);
    if (supportsSettingsOverride &&
        multiplayer.inSession &&
        overrideResult.readable) {
      addLog(.info, '联机：关闭游戏失焦暂停（backgroundpause=false）', tag: 'Multiplayer');
    }

    //启动前的决策（Java / 内存 / 数据目录 / 覆写）是"改了没生效"的第一现场，记一条
    addLog(
      .info,
      '启动决策 [${mindustry.tag}]：Java：$javaPath；内存：$maxMemory；'
      '数据目录：${mindustry.dataPath}；隔离：${mindustry.isolation ? '开' : '关'}；'
      'settings 覆写：${config.setting.mindustrySettingsOverride ? '开' : '关'}'
      '（${supportsSettingsOverride ? '支持' : '该版本不支持'}）；'
      '身份覆写：${overrideIdentity && user != null ? '是' : '否'}；'
      'settings 结果：${overrideResult.summary}',
      tag: 'Launch',
    );

    // 记录本次启动时刻，游戏退出时回写 lastLaunchTime 与 playTime
    _launchStartTime = DateTime.now();

    // 诊断要用这次真正生效的 Java 与堆，取值点定在起进程之前
    _launchJavaPath = javaPath;
    _launchMemoryMb = maxMemory.mb;

    // Android：版本设置页「安卓桥参数」在启动时消费（渲染后端 / logcat / 附加参数）。
    // 文件没配置 / 读坏了都用默认值，不拦启动；任务日志写明这次实际用了什么
    // （读取失败的原文由 launcher 记到运行日志，不往用户可见层塞路径）
    // Android：仅 bridge（.jar）消费「安卓桥参数」；wrapper（.apk）路径跳过 bridge 专属参数
    final useAndroidWrapper = Platform.isAndroid && mindustry.usesAndroidWrapper;
    if (useAndroidWrapper && mindustry.isViaLoader) {
      _lastErrorMessage =
          'APK 版本不支持 Copper 模组加载器：请切回原版启动，或改用桌面版 .jar 走 Android 桥';
      recordTaskLog(LogEntry(LogType.error, _lastErrorMessage!));
      addLog(.warning, _lastErrorMessage!, tag: 'Wrapper');
      _restoreShortcutOverlay();
      if (AppRuntime.headless) {
        AppRuntime.markNeedsUi('launch_failed');
        status = TaskStatus.failed;
        updateDisplay();
        return;
      }
      AppFeedback.notify(
        tone: FeedbackTone.danger,
        icon: FeedbackIcon.error,
        title: '启动失败',
        content: _lastErrorMessage!,
        groupKey: 'launch_error',
      );
      status = TaskStatus.failed;
      updateDisplay();
      return;
    }

    BridgeLaunchParams? bridgeParams;
    String? effectiveBridgeExtraArgs;
    if (Platform.isAndroid && !useAndroidWrapper) {
      final runtimeOptions = BridgeRuntimeOptions.load();
      bridgeParams = BridgeLaunchParams.loadFor(mindustry);
      final bridgeGlMode = bridgeParams.resolveGlMode(
        globalDefault: runtimeOptions.bridgeGlMode,
      );
      final bridgeAngle = bridgeParams.resolveAngle(
        globalDefault: runtimeOptions.bridgeAngle,
      );
      final bridgeAnglePath = bridgeParams.resolveAnglePath(
        globalDefault: runtimeOptions.bridgeAnglePath,
      );
      final bridgeNoJvmArgs = bridgeParams.resolveNoJvmArgs(
        globalDefault: runtimeOptions.bridgeNoJvmArgs,
      );
      final bridgeLogLevel = bridgeParams.resolveLogLevel(
        globalDefault: runtimeOptions.bridgeLogLevel,
      );
      final bridgeLogcat = bridgeParams.resolveLogcat(
        globalDefault: runtimeOptions.bridgeLogcat,
      );
      effectiveBridgeExtraArgs = bridgeParams.resolveExtraArgs(
        globalDefault: runtimeOptions.bridgeExtraArgs,
      );
      recordTaskLog(
        LogEntry(
          LogType.info,
          bridgeParams.describeForLaunch(
            glMode: bridgeGlMode,
            angle: bridgeAngle,
            anglePath: bridgeAnglePath,
            noJvmArgs: bridgeNoJvmArgs,
            logLevel: bridgeLogLevel,
            logcatEnabled: bridgeLogcat,
            extraText: effectiveBridgeExtraArgs,
          ),
        ),
      );
    }

    // 启动参数清洗、错误格式容错与高危参数风控拦截
    final argInspection = LaunchArgGuard.inspectAll(
      jvmParameter: useAndroidWrapper ? null : rawJvmParameter,
      loaderArgs: !useAndroidWrapper && mindustry.isViaLoader
          ? mindustry.loaderArgs
          : null,
      bridgeExtraArgs: effectiveBridgeExtraArgs,
    );
    if (argInspection.hasIgnored) {
      final ignoredSummary = argInspection.formatIgnoredSummary();
      recordTaskLog(LogEntry(LogType.warning, ignoredSummary));
      addLog(.warning, '$ignoredSummary [${mindustry.tag}]', tag: 'Launch');
    }
    if (argInspection.hasRisks) {
      final riskAllowed = await _confirmRiskyLaunchArgs(argInspection);
      if (!riskAllowed) return;
    }

    if (_cancelled) {
      _restoreShortcutOverlay();
      status = TaskStatus.cancel;
      updateDisplay();
      return;
    }

    // Android 启动前先清掉上一局可能残留的崩溃标记，避免旧崩溃被误判为本局
    if (Platform.isAndroid) {
      try {
        await AndroidCall.consumeLastGameCrashReportPath();
      } catch (_) {}
    }

    final isLaunchStarted = await launcher.start(
      mindustry,
      maximize: maximize,
      windowSize: winSize,
      maxMemory: maxMemory,
      javaExecutable: javaPath,
      extraArgs: argInspection.jvm.args,
      bridgeParams: bridgeParams,
      onStatus: (statusText) => recordTaskLog(LogEntry(LogType.info, statusText)),
    );

    if (!isLaunchStarted) {
      _restoreShortcutOverlay();
      //走加载器时常见原因是 loader jar 不在了
      final isLoaderMissing =
          !useAndroidWrapper &&
          mindustry.isViaLoader &&
          MindustryLauncher.usableLoaderPath(mindustry) == null;
      final reason = useAndroidWrapper
          ? 'android-wrapper 缓存准备或启动失败'
          : isLoaderMissing
          ? '缺少 Copper 加载器'
          : 'Java 环境或游戏本体不可用';
      final suggestion = isLoaderMissing ? '到版本设置的模组加载器处补齐' : '详见运行日志';
      _lastErrorMessage = '$reason：$suggestion';
      recordTaskLog(LogEntry(LogType.error, '启动失败：$reason'));
      addLog(.error, '启动失败：$reason', tag: 'Launch');
      if (AppRuntime.headless) {
        AppRuntime.markNeedsUi('launch_failed');
        status = TaskStatus.failed;
        updateDisplay();
        return;
      }
      // 快捷启动的隐藏会话：失败原因要让人看见
      await LauncherTray.instance.ensureVisibleForPrompt();
      AppFeedback.notify(
        tone: FeedbackTone.danger,
        icon: FeedbackIcon.error,
        title: '启动失败',
        content: '$reason：$suggestion',
        groupKey: 'launch_error',
        action: FeedbackAction(label: '查看日志', onTap: AppFeedback.openTaskDrawer),
      );
      status = TaskStatus.failed;
      updateDisplay();
      return;
    }

    // 启动成功先落一份开始记录：退出码要留到事后诊断
    unawaited(
      LaunchRecordStore.recordLaunchStart(
        versionId: mindustry.id,
        tag: mindustry.tag,
        startedAt: _launchStartTime!,
        gamePid: launcher.processId,
        fromShortcut: fromShortcut,
        viaLoader: mindustry.isViaLoader,
      ),
    );

    // 起进程后两秒再核一次覆写值还在不在：写完到游戏读到之间还有空档，Steam 云
    // 可能在游戏启动时把旧的 settings.bin 下回来；只读不改，发现被改回就记一条
    // 用户可见日志（下次再出问题能直接定位是谁盖的）
    if (overrideResult.wrote) {
      final settingPath = mindustry.settingPath;
      unawaited(
        Future<void>.delayed(const Duration(seconds: 2), () {
          final lostKeys = settingsOverrideKeysLostAfterStart(
            overrideResult,
            settingPath,
          );
          if (lostKeys.isEmpty) return;
          final keys = lostKeys.join(',');
          recordTaskLog(
            LogEntry(
              LogType.error,
              '设置覆写写入后又被改回：$keys（可能被 Steam 云 / 游戏自身写回），本次覆写可能没生效',
            ),
          );
          addLog(.error, '设置覆写写入后被改回 [${mindustry.tag}]：$keys', tag: 'Launch');
        }),
      );
    }

    //监听游戏状态
    addLog(.info, '时间线：游戏进程已创建 +${AppRuntime.elapsedMs}ms', tag: 'Timeline');
    // 仅在游戏进程实际创建成功后记入共享数据目录版本，避免取消或启动失败污染记录
    SharedDataDirGuard.recordSharedLaunch(mindustry);
    // Android 桥跑在独立进程 (:mdt_process)，只写 logcat 与 last_log.txt，不回传 stdout；
    // 交给桥拉起成功后即视为已进入游戏运行态。
    if (Platform.isAndroid && !_reachedMainMenu) {
      _reachedMainMenu = true;
      updateDisplay();
    }
    launcher.logStream!.listen((log) {
      // 尾部只给退出诊断用；现有通知与日志照旧
      _stdoutTail.add(log);
      if (log.contains('Total time to load')) {
        final changed = !_reachedMainMenu;
        _reachedMainMenu = true;
        addLog(.info, '时间线：游戏可交互 +${AppRuntime.elapsedMs}ms', tag: 'Timeline');
        final index = log.indexOf(':');
        final time = log.substring(index);
        TaskLogManager.addLog(LogEntry(LogType.success, '游戏启动成功，耗时$time'));
        if (changed) updateDisplay();
        //托盘模式下收进系统托盘
        LauncherTray.instance.hideIfTrayMode();
      }
      // 只认锚定的退出行，游戏 stdout 里带 exit 的普通日志不算退出
      if (parseExitCodeLine(log) != null) {
        unawaited(_handleExit(log.trim()));
      }
    });
  }

  /// 检出高危启动参数时的启动前风控确认：
  /// - 无界面模式（快捷启动/后台服务）：默认拒绝执行危险参数并提示用户在主界面确认；
  /// - 有界面模式：调用全局 [showCuDialog] 警告弹窗，仅用户显式点击「仍然启动」才放行。
  Future<bool> _confirmRiskyLaunchArgs(LaunchArgInspection inspection) async {
    final riskDetails = inspection.formatRisksSummary();
    if (AppRuntime.headless) {
      _lastErrorMessage = '检测到高危启动参数，无界面模式下已拦截启动';
      recordTaskLog(
        LogEntry(
          LogType.error,
          '检测到高危启动参数，无界面模式下已拦截启动；请在启动器主界面手动启动并确认：\n$riskDetails',
        ),
      );
      addLog(
        .warning,
        '无界面模式拦截高危启动参数 [${mindustry.tag}]：\n$riskDetails',
        tag: 'Launch',
      );
      AppRuntime.markNeedsUi('launch_risk');
      status = TaskStatus.failed;
      updateDisplay();
      return false;
    }

    await LauncherTray.instance.ensureVisibleForPrompt();
    final confirmed = await AppFeedback.confirmWarning(
      title: '检测到高危启动参数',
      message:
          '以下启动参数存在安全风险，可能加载外部代码或执行系统命令：\n\n'
          '$riskDetails\n\n'
          '确认仍然继续启动吗？',
      cancelLabel: '取消',
      confirmLabel: '仍然启动',
      dangerConfirm: true,
    );
    if (confirmed == null) {
      _lastErrorMessage = '检测到高危启动参数，当前无可用界面上下文，已安全中止启动';
      recordTaskLog(
        LogEntry(
          LogType.error,
          '检测到高危启动参数，当前无可用界面上下文，已安全中止启动：\n$riskDetails',
        ),
      );
      addLog(.warning, '无可用界面上下文，拦截高危启动参数 [${mindustry.tag}]', tag: 'Launch');
      status = TaskStatus.failed;
      updateDisplay();
      return false;
    }

    if (!confirmed) {
      _restoreShortcutOverlay();
      recordTaskLog(LogEntry(LogType.info, '已取消启动：未确认高危启动参数'));
      addLog(.info, '用户取消高危启动参数确认，中止启动 [${mindustry.tag}]', tag: 'Launch');
      status = TaskStatus.cancel;
      updateDisplay();
      return false;
    }

    recordTaskLog(LogEntry(LogType.warning, '用户已确认安全风险，继续启动'));
    addLog(.warning, '用户确认放行高危启动参数 [${mindustry.tag}]', tag: 'Launch');
    return true;
  }

  /// 设置覆写结果写进**任务日志**（用户可见）并提示失败
  ///
  /// 用户再遇到「覆盖没生效」时，这里能直接回答"这次到底写没写、写进了哪些键、
  /// 为什么没写"；不可读 / 写失败再发一条通知，不再只有运行日志里一条 warning
  ///
  /// 分支判断用 [launchSettingsOverrideIssue]：`wrote=false`（盘上已一致）只是
  /// 「无需写入」，不能当校验失败报错；通知里不放异常原文（可能带路径 / 用户名）
  void _reportSettingsOverride(
    LaunchSettingsOverrideResult result, {
    required bool requested,
  }) {
    switch (launchSettingsOverrideIssue(result, requested: requested)) {
      case LaunchSettingsOverrideIssue.none:
        if (result.wrote) {
          recordTaskLog(
            LogEntry(
              LogType.info,
              '设置覆写：已写入 ${result.changedKeys.length} 个键'
              '（${result.changedKeys.join(',')}），${result.writeMillis} ms，校验通过',
            ),
          );
        } else if (requested) {
          recordTaskLog(LogEntry(LogType.info, '设置覆写：与现有 settings.bin 一致，无需写入'));
        }
        if (result.fidelityDiffKeys.isNotEmpty) {
          addLog(
            .warning,
            'settings.bin 编解码保真差异（非本次覆写键发生了变化）：'
            '${result.fidelityDiffKeys.join(',')}',
            tag: 'Launch',
          );
        }
        return;
      case LaunchSettingsOverrideIssue.unsupported:
        recordTaskLog(LogEntry(LogType.info, '设置覆写：该版本不支持（需要 v7 及以上），本次跳过'));
        return;
      case LaunchSettingsOverrideIssue.unreadable:
        final hint = settingsReadFailureHint(result.unreadableReason);
        recordTaskLog(
          LogEntry(
            LogType.warning,
            '设置覆写未生效：settings.bin 读不出来（$hint），本次没有覆盖游戏设置；详情见运行日志',
          ),
        );
        addLog(
          .warning,
          'settings.bin 读不出来，跳过这次设置覆写 [${mindustry.tag}]：'
          '${result.unreadableReason ?? '未知原因'}',
          tag: 'Launch',
        );
        if (requested) {
          AppFeedback.notify(
            tone: FeedbackTone.warning,
            icon: FeedbackIcon.warning,
            title: '游戏设置覆盖没生效',
            content: '${mindustry.tag} 的 settings.bin 读不出来（$hint），本次启动没有覆盖设置',
            groupKey: 'launch_settings_override',
          );
        }
        return;
      case LaunchSettingsOverrideIssue.writeFailed:
        recordTaskLog(
          LogEntry(LogType.error, '设置覆写失败：settings.bin 写不进去，游戏按原设置启动；详情见运行日志'),
        );
        addLog(
          .error,
          '设置覆写写盘失败 [${mindustry.tag}]：'
          '${removeNewlines(result.writeError ?? '未知原因')}',
          tag: 'Launch',
        );
        if (requested) {
          AppFeedback.notify(
            tone: FeedbackTone.danger,
            icon: FeedbackIcon.error,
            title: '游戏设置覆盖失败',
            content: '${mindustry.tag} 的 settings.bin 写不进去，本次按原设置启动',
            groupKey: 'launch_settings_override',
            action: FeedbackAction(label: '查看日志', onTap: AppFeedback.openTaskDrawer),
          );
        }
        return;
      case LaunchSettingsOverrideIssue.verifyMismatch:
        final failedKeys = result.verifyFailedKeys.isEmpty
            ? '整份文件'
            : result.verifyFailedKeys.join(',');
        final retried = result.writeAttempts > 1;
        recordTaskLog(
          LogEntry(
            LogType.error,
            '设置覆写写入后校验不一致：$failedKeys'
            '${retried ? '（已重试一次）' : ''}，游戏可能仍用旧设置',
          ),
        );
        addLog(
          .error,
          '设置覆写写入后校验不一致 [${mindustry.tag}]：$failedKeys'
          '${retried ? '（已重试一次）' : ''}',
          tag: 'Launch',
        );
        if (requested) {
          AppFeedback.notify(
            tone: FeedbackTone.danger,
            icon: FeedbackIcon.error,
            title: '游戏设置覆盖可能没生效',
            content: '${mindustry.tag} 的 settings.bin 写入后校验不一致：$failedKeys',
            groupKey: 'launch_settings_override',
            action: FeedbackAction(label: '查看日志', onTap: AppFeedback.openTaskDrawer),
          );
        }
        return;
    }
  }

  /// 游戏退出：BE 自更新重启的话把新进程接回来，否则按正常结束收尾
  File _launchCanceledMarkerFile() =>
      File('${BridgeLauncher.cacheDirPathFor(mindustry)}/launch-canceled');

  /// 桥侧「取消启动」的标记；读到就删掉，按取消收尾
  bool _takeLaunchCanceledMarker() {
    try {
      final file = _launchCanceledMarkerFile();
      if (!file.existsSync()) return false;
      file.deleteSync();
      return true;
    } catch (_) {
      return false;
    }
  }

  void _clearLaunchCanceledMarker() {
    try {
      final file = _launchCanceledMarkerFile();
      if (file.existsSync()) file.deleteSync();
    } catch (_) {
      // 没有就算了
    }
  }

  Future<void> _handleExit(String exitLog) async {
    if (_exitHandled) return;
    _exitHandled = true;

    // 桥侧点「取消启动」会留这个标记：按取消收尾，不报正常退出
    if (_takeLaunchCanceledMarker()) {
      _launchCanceled = true;
      TaskLogManager.addLog(LogEntry(LogType.info, '已取消启动'));
      progress = 1.0;
      status = TaskStatus.cancel;
      updateDisplay();
      return;
    }

    if (!_cancelled &&
        mindustry.isBe &&
        !mindustry.steam &&
        !Platform.isAndroid) {
      if (await _tryAdoptRestartedGame()) return;
    }
    final finish = _finishRun(exitLog);
    _finishRunFuture = finish;
    unawaited(finish);
  }

  /// 返回 false 表示不是自更新重启、或者没接上新进程
  Future<bool> _tryAdoptRestartedGame() async {
    final pending = BeVersion.pendingBuild(mindustry, since: _launchStartTime);
    if (pending == null || _cancelled) return false;

    final pid = await GameProcessWatch.findRestartedGame(
      mindustry.resolvedJarPath,
    );
    if (pid == null) {
      if (!_cancelled) {
        addLog(.warning, '游戏自更新后没找到新进程，按退出收尾', tag: 'BE');
      }
      return false;
    }
    if (_cancelled) {
      GameProcessWatch.kill(pid);
      _removeLaunchSentinel();
      return false;
    }

    _adoptedPid = pid;
    _adoptedBuild = pending;
    status = TaskStatus.process;
    updateDisplay();
    addLog(.info, '自更新重启：接管新进程 $pid（Build $pending）', tag: 'BE');
    recordTaskLog(
      LogEntry(LogType.info, '游戏自更新到 Build $pending，继续运行'),
    );
    // 本体复制可能还没完成，记录交给后台对账
    unawaited(BeVersion.watchAfterExit(mindustry, since: _launchStartTime));
    unawaited(_watchAdopted(pid));
    return true;
  }

  /// 等接管的那个进程结束；它结束才算这一局真的退出
  Future<void> _watchAdopted(int pid) async {
    while (!_cancelled && GameProcessWatch.isAlive(pid)) {
      await Future<void>.delayed(const Duration(seconds: 2));
    }

    final stopped = _cancelled;
    _adoptedPid = null;
    _adoptedBuild = null;
    // 被启动器停掉时不会再有 exit 事件，收尾只能在这儿做
    final finish = _finishRun(stopped ? 'exit -1' : 'exit 0');
    _finishRunFuture = finish;
    unawaited(finish);
  }

  /// 接管的进程不归 [MindustryLauncher] 管，强杀后要自己清启动哨兵
  ///
  /// 哨兵留着，下次启动会被游戏当成「mod 加载崩溃」，把启用中的 mod 全禁掉
  void _removeLaunchSentinel() {
    try {
      final sentinel = File(p.join(mindustry.dataPath, 'launchid.dat'));
      if (sentinel.existsSync()) sentinel.deleteSync();
    } catch (_) {
      // 删不掉只影响下一次启动的 mod 判定，不挡收尾
    }
  }

  /// 一局真正结束：结算时长、恢复托盘、云存档上传、报退出
  Future<void> _finishRun(String exitLog) async {
    if (_finished) return;
    _finished = true;

    // 退出码与诊断结论一起落盘：通知几秒就没了，事后诊断靠这份记录
    final rawExitCode = parseExitCodeLine(exitLog);
    final diagnosisResult = await _diagnoseRun(exitLog);
    final diagnosis = diagnosisResult.diagnosis;
    final evidence = diagnosisResult.evidence;
    // Android 桥/wrapper 的 exitLog 永远是合成的 `exit 0`（除非主动停止为 -1），
    // 优先采用从 `last_log.txt` 解析出的真实 JVM 退出码
    final effectiveExitCode = Platform.isAndroid && rawExitCode != -1
        ? (evidence?.exitCode ?? rawExitCode)
        : (rawExitCode ?? evidence?.exitCode);
    final exitKind = _cancelled
        ? LaunchExitKind.stopped
        : classifyExitCode(effectiveExitCode);
    _lastDiagnosis = diagnosis;
    if (diagnosis != null && diagnosis.fatal) {
      _lastErrorMessage = diagnosis.title;
    } else if (exitKind != LaunchExitKind.normal &&
        exitKind != LaunchExitKind.stopped) {
      _lastErrorMessage = '游戏异常退出（退出码：${effectiveExitCode ?? exitLog}）';
    }
    unawaited(
      LaunchRecordStore.recordLaunchEnd(
        exitCode: effectiveExitCode,
        diagnosis: diagnosis?.code,
      ),
    );

    // 交接中：等服务拉起结果；服务接手就跳过，拉起失败则自己收尾
    if (await waitHandoffDecision()) {
      addLog(.info, '启动任务：服务已接手，跳过 UI 侧收尾', tag: 'Launch');
      return;
    }

    // 所有权已经交给 UI：退出上传 / 游玩时长 / 快捷启动行为都由 UI 的接管任务做
    if (_ownershipTransferred) {
      addLog(.info, '启动任务：所有权已移交 UI，跳过服务侧收尾', tag: 'Launch');
      return;
    }

    // 回写最近启动时间与累计游玩时长（无界面服务不写 config，由会话记录交给 UI 导入）
    final launchStart = _launchStartTime;
    if (launchStart != null) {
      final now = DateTime.now();
      final duration = now.difference(launchStart);
      _playedDuration = duration;
      if (!AppRuntime.headless) {
        mindustry.lastLaunchTime = now;
        mindustry.playTime = (mindustry.playTime ?? Duration.zero) + duration;
        // 退出回调非异步上下文，fire-and-forget 保存
        config.save();
      }
      _launchStartTime = null;
    }
    //托盘模式下按恢复窗口选项决定是否弹出主窗口
    if (!AppRuntime.headless) {
      LauncherTray.instance.showIfRestoreOnExit();
    }
    // 云存档：游戏退出后自动上传（只对启用了云存档的目录；失败只提示）
    final quickCloudSync =
        !ShortcutSession.isLaunchedFromShortcut ||
        config.setting.personalizationOptions.quickLaunchCloudSync;
    if (quickCloudSync) {
      unawaited(CloudAutoSync.afterGameExit(mindustry));
    } else {
      addLog(.info, '快捷启动：设置关闭了云同步，退出后不上传 [${mindustry.tag}]', tag: 'Cloud');
    }
    // 快捷方式启动的局：无界面模式后台收尾后退出；有界面模式按设置撤黑幕 / 回桌面
    if (AppRuntime.headless && Platform.isAndroid) {
      unawaited(ShortcutLaunch.finishHeadlessExit());
    } else if (!AppRuntime.headless) {
      _handleShortcutExit();
    }
    if (exitKind == LaunchExitKind.normal &&
        (diagnosis == null || !diagnosis.fatal)) {
      TaskLogManager.addLog(LogEntry(LogType.info, '正常游戏退出'));
    } else if (exitKind == LaunchExitKind.stopped) {
      TaskLogManager.addLog(LogEntry(LogType.info, '已停止游戏'));
    } else {
      final exitLabel = effectiveExitCode != null
          ? 'exit $effectiveExitCode'
          : exitLog;
      // 已有明确的致命崩溃诊断时，由 _reportDiagnosis 发一条带排查建议的常驻通知，避免弹出两条重复红框
      if (diagnosis == null || !diagnosis.fatal) {
        AppFeedback.notify(
          tone: FeedbackTone.danger,
          icon: FeedbackIcon.error,
          title: '游戏异常退出',
          content: '退出码 ($exitLabel)',
          groupKey: 'launch_error',
          action: FeedbackAction(
            label: '查看日志',
            onTap: AppFeedback.openTaskDrawer,
          ),
        );
      }
      TaskLogManager.addLog(
        LogEntry(
          LogType.error,
          diagnosis != null && diagnosis.fatal && exitKind == LaunchExitKind.normal
              ? '游戏异常退出（${diagnosis.title}）'
              : '游戏异常退出，退出码 ($exitLabel)',
        ),
      );
    }
    _reportDiagnosis(diagnosis, evidence: evidence);
    progress = 1.0;
    status = _cancelled ? TaskStatus.cancel : TaskStatus.completed;
    updateDisplay();
  }

  /// 退出时组装证据并诊断；读盘或判定的异常都不挡收尾
  Future<({CrashDiagnosis? diagnosis, CrashEvidence? evidence})> _diagnoseRun(
    String exitLog,
  ) async {
    try {
      final evidence = await _buildCrashEvidence(exitLog);
      return (diagnosis: diagnose(evidence), evidence: evidence);
    } catch (error) {
      addLog(.warning, '崩溃诊断失败：${removeNewlines('$error')}', tag: 'Crash');
      return (diagnosis: null, evidence: null);
    }
  }

  /// 采集本局事实，再补上崩溃报告与 `last_log`
  Future<CrashEvidence> _buildCrashEvidence(String exitLog) async {
    final isAndroid = Platform.isAndroid;
    final viaLoader = mindustry.isViaLoader;
    final loaderPath = viaLoader
        ? MindustryLauncher.usableLoaderPath(mindustry)
        : null;
    final javaPath = _launchJavaPath;
    String? recordedCrashReportPath;
    final extraCrashesPaths = <String>[];
    if (isAndroid) {
      try {
        recordedCrashReportPath =
            await AndroidCall.consumeLastGameCrashReportPath();
      } catch (_) {}
      try {
        extraCrashesPaths.add(p.join(AppPaths.copperLauncher, 'crashes'));
        final defaultGameData = AppPaths.defaultGameData;
        if (defaultGameData != null) {
          extraCrashesPaths.add(p.join(defaultGameData, 'crashes'));
        }
      } catch (_) {}
    }
    return assembleCrashEvidence(
      LaunchEvidenceInput(
        exitLog: exitLog,
        // 桥侧只补 `exit 0`，拿不到真实退出码
        exitCodeUnavailable: isAndroid,
        canceledByUser: _cancelled || _launchCanceled,
        reachedMainMenu: _reachedMainMenu,
        logTail: _stdoutTail.text,
        dataDirPath: mindustry.dataPath,
        defaultCrashesPath: mindustry.crashesPath,
        extraCrashesPaths: extraCrashesPaths,
        recordedCrashReportPath: recordedCrashReportPath,
        versionTag: mindustry.tag,
        versionRelease: mindustry.release,
        isBleedingEdge: mindustry.isBe,
        steam: mindustry.steam,
        fromShortcut: ShortcutSession.isLaunchedFromShortcut,
        viaLoader: viaLoader,
        loaderReady: !viaLoader || loaderPath != null,
        loaderVersion: loaderPath == null
            ? null
            : LoaderLibrary.versionOf(File(loaderPath)),
        bridgeReady: isAndroid
            ? (mindustry.usesAndroidWrapper
                  ? WrapperLibrary.isWrapperReady()
                  : BridgeInstaller.isRuntimeReady())
            : true,
        bridgeAbi: isAndroid ? await BridgeInstaller.detectDeviceAbi() : null,
        // Android 上的 Java 由桥载荷里的 JRE 提供，可用性归 bridgeReady 判
        javaReady:
            isAndroid || (javaPath != null && File(javaPath).existsSync()),
        javaPath: javaPath,
        memoryMb: _launchMemoryMb,
        launchSentinelLeft: _launchSentinelLeft(),
        launchStartedAt: _launchStartTime,
      ),
    );
  }

  /// `launchid.dat` 还留着表示上次没正常退出；只看不删，清理行为不变
  bool _launchSentinelLeft() {
    try {
      return File(p.join(mindustry.dataPath, 'launchid.dat')).existsSync();
    } catch (_) {
      return false;
    }
  }

  /// 致命结论发一条通知，非致命只进日志；点击动作可查看完整崩溃诊断与原始日志
  void _reportDiagnosis(
    CrashDiagnosis? diagnosis, {
    CrashEvidence? evidence,
  }) {
    if (diagnosis == null) return;
    final summary = '${diagnosis.code} ${diagnosis.title}';
    if (!diagnosis.fatal) {
      addLog(.info, '崩溃诊断：$summary', tag: 'Crash');
      return;
    }
    addLog(
      .error,
      '崩溃诊断：$summary；${removeNewlines(diagnosis.detail)}',
      tag: 'Crash',
    );
    final suggestion = diagnosis.suggestions.isEmpty
        ? null
        : diagnosis.suggestions.first;
    final crashReportPath = evidence?.crashReportPath;
    final dataDirPath = mindustry.dataPath;
    AppFeedback.notify(
      tone: FeedbackTone.danger,
      icon: FeedbackIcon.warning,
      title: diagnosis.title,
      // 诊断正文是给日志看的多行文本，通知里压成一行再补一句建议
      content: [
        diagnosis.detail.replaceAll('\n', '；'),
        if (suggestion != null) '可以先试：$suggestion',
      ].join('\r\n'),
      sticky: true,
      groupKey: 'launch_crash_diagnosis',
      action: FeedbackAction(
        label: '查看详情',
        onTap: () => AppFeedback.openCrashDiagnosis(
          diagnosis: diagnosis,
          dataDirPath: dataDirPath,
          crashReportPath: crashReportPath,
        ),
      ),
    );
  }

  /// 快捷方式启动失败 / 被取消时把静默启动的界面还回来
  void _restoreShortcutOverlay() {
    if (AppRuntime.headless) return;
    if (!ShortcutSession.takeLaunchedFromShortcut()) return;
    if (Platform.isAndroid) {
      unawaited(ShortcutLaunch.showLauncher());
    } else {
      unawaited(LauncherTray.instance.showMainWindow());
    }
  }

  /// 快捷方式启动的局退出后：按平台与设置决定去哪
  void _handleShortcutExit() {
    if (!ShortcutSession.takeLaunchedFromShortcut()) return;
    final action = config.setting.personalizationOptions.shortcutExitAction;
    if (Platform.isAndroid) {
      // 安卓：先撤黑幕，再按设置决定是否直接回桌面
      unawaited(ShortcutLaunch.showLauncher());
      if (action == ShortcutExitAction.backToHome) unawaited(_backToHome());
      return;
    }
    // 桌面：直接退出（等云存档传完）或唤起启动器
    if (action == ShortcutExitAction.backToHome) {
      unawaited(_quitAfterShortcutLaunch());
    } else {
      unawaited(LauncherTray.instance.showMainWindow());
    }
  }

  /// 快捷启动的桌面会话：等云存档上传完再退出启动器
  Future<void> _quitAfterShortcutLaunch() async {
    // 先让任务收尾和自动上传把请求发出去，再等 pending
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await CloudAutoSync.waitForPending();
    await LauncherTray.instance.quitApp();
  }

  /// 把启动器整个退到后台：露出桌面，进程留着收尾（云存档上传等）
  Future<void> _backToHome() async {
    // 云存档上传是后台任务，先给它两秒把请求发出去，再把窗口退到后台
    await Future<void>.delayed(const Duration(seconds: 2));
    try {
      await AndroidCall.moveTaskToBack();
    } on Object catch (error) {
      addLog(.warning, '退到后台失败：$error', tag: 'Launch');
    }
  }

  /// 自动选择 Java：按 [target]（游戏版本推荐值，走加载器时会抬到 17+）
  /// 优先主版本精确匹配，没有则取「高于目标的最低可用」，再兜底任意已发现 JVM。
  ///
  ///返回的是**可用路径**（把记录形态解析过），直接可以起进程
  String? _autoPickJava(List<JavaInfo> javas, int target) {
    JavaInfo? exact;
    var bestHigherVersion = -1;
    JavaInfo? higherPick;
    JavaInfo? anyPick;

    for (final it in javas) {
      if (!it.isValid) continue; //失效项不参与选择
      final version = it.version ?? 0;
      if (version == target && exact == null) exact = it;
      if (version > target &&
          (bestHigherVersion == -1 || version < bestHigherVersion)) {
        bestHigherVersion = version;
        higherPick = it;
      }
      if (anyPick == null && it.version != null) anyPick = it;
    }

    return (exact ?? higherPick ?? anyPick)?.resolvedPath;
  }

  /// 自动分配内存：可用内存 + 启用 mod 体积估算合适的最大堆。
  Future<Memory> _autoAllocateMemory(Mindustry mindustry) async {
    final available = await SysInfo.getUsablePhysicalMemory();
    final modTotal = await sumEnabledModSizesIn(
      mindustry.modsPaths,
      settingsPath: mindustry.settingPath,
    );
    return AutoMemory.estimate(
      availableBytes: available,
      enabledModTotalBytes: modTotal,
    );
  }

  @override
  Future<void> runTask() async => _launch();
}
