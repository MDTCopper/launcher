import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_locale.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/domain/game_session.dart';
import 'package:copper_launcher/domain/sync_proxy.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// 代理窗口的固定尺寸：标题 36 + 阶段/说明/进度，取消按钮放在标题栏左侧
const Size syncProxyWindowSize = Size(420, 180);

/// 临时云同步代理窗口：启动前同步超过 3 秒时由服务拉起，同步收尾就自己关
///
/// 进程里只有这一棵树：不建 shell、托盘、在线服务（见 `main` 的 `--sync-proxy` 分流）
class SyncProxyApp extends StatefulWidget {
  const SyncProxyApp({super.key, this.versionId});

  /// 拉起时带的版本 id；状态文件还没写出来时先用它显示
  final String? versionId;

  @override
  State<SyncProxyApp> createState() => _SyncProxyAppState();
}

class _SyncProxyAppState extends State<SyncProxyApp> {
  /// 状态文件的轮询间隔
  static const pollInterval = Duration(milliseconds: 300);

  /// 状态这么久没刷新就认为服务进程已经没了，窗口自己关
  static const statusStaleAfter = Duration(seconds: 20);

  /// 状态文件读不到时空转几次再关窗（服务可能正在写临时文件）
  static const missingTolerance = 3;

  SyncProxyStatus? _status;
  bool _cancelRequested = false;
  bool _quitting = false;
  int _missingTicks = 0;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
    _pollTimer = Timer.periodic(pollInterval, (_) => unawaited(_refresh()));
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_quitting) return;
    // UI 已经起来：代理窗口没必要继续压在界面上，服务端的同步会继续
    if (await GameSessionStore.isUiRunning()) {
      await _quit();
      return;
    }
    final status = await SyncProxyStore.readStatus();
    if (!mounted || _quitting) return;
    if (status == null) {
      _missingTicks++;
      if (_missingTicks >= missingTolerance) await _quit();
      return;
    }
    _missingTicks = 0;
    setState(() {
      _status = status;
      _cancelRequested = _cancelRequested || status.cancelRequested;
    });
    // 服务卡死 / 崩溃时别让这个窗口一直挂着
    if (!status.phase.isTerminal &&
        DateTime.now().difference(status.updatedAt) > statusStaleAfter) {
      await _quit();
      return;
    }
    if (status.phase.isTerminal) {
      // 让「正在启动游戏」这一句闪一下再关
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await _quit();
    }
  }

  Future<void> _requestCancel() async {
    if (_cancelRequested) return;
    setState(() => _cancelRequested = true);
    await SyncProxyStore.requestCancel();
  }

  /// 关窗退进程：服务已经不需要这个窗口了
  Future<void> _quit() async {
    if (_quitting) return;
    _quitting = true;
    _pollTimer?.cancel();
    await SyncProxyStore.clearProxyPid();
    // 与主窗口一致：Windows 上 destroy() 可能卡引擎 teardown，代理短命进程直接结束
    if (Process.killPid(pid)) return;
    exit(0);
  }

  Future<void> _startDragging() async {
    try {
      await windowManager.startDragging();
    } catch (_) {}
  }

  ThemeColor get _themeColor {
    try {
      return config.setting.personalizationOptions.themeColor;
    } catch (_) {
      // 配置还没就绪也不该让代理窗口起不来
      return ThemeColor.copper;
    }
  }

  ThemeMode get _themeMode {
    try {
      return config.setting.personalizationOptions.themeMode;
    } catch (_) {
      return ThemeMode.system;
    }
  }

  Locale get _resolvedLocale {
    try {
      final code = config.setting.personalizationOptions.localeCode;
      return AppLocalePolicy.resolveDisplayLocale(
        storedLocaleCode: code,
        systemLocales: AppLocalePolicy.currentSystemLocales(),
      );
    } catch (_) {
      return AppLocalePolicy.defaultLocale;
    }
  }

  String _phaseLabel(AppLocalizations l10n, SyncProxyPhase phase) {
    return switch (phase) {
      SyncProxyPhase.checking => l10n.syncProxyPhaseChecking,
      SyncProxyPhase.downloading => l10n.syncProxyPhaseDownloading,
      SyncProxyPhase.restoring => l10n.syncProxyPhaseRestoring,
      SyncProxyPhase.finishing => l10n.syncProxyPhaseFinishing,
      SyncProxyPhase.launching => l10n.syncProxyPhaseLaunching,
      SyncProxyPhase.needsUi => l10n.syncProxyPhaseNeedsUi,
      SyncProxyPhase.finished => l10n.syncProxyPhaseFinished,
    };
  }

  /// 版本名：优先查配置里的 tag，查不到就退回 id 前几位
  String _versionLabel(AppLocalizations l10n, SyncProxyStatus? status) {
    final versionId = status?.versionId ?? widget.versionId;
    if (versionId == null || versionId.isEmpty) {
      return l10n.syncProxyDefaultVersion;
    }
    try {
      final version = config.versionOptions.findVersionById(versionId);
      if (version != null) return version.tag;
    } catch (_) {}
    return versionId.length > 8 ? versionId.substring(0, 8) : versionId;
  }

  String _elapsedLabel(AppLocalizations l10n, SyncProxyStatus? status) {
    final elapsed = status?.elapsed ?? const Duration(seconds: 0);
    final seconds = elapsed.inSeconds;
    final minutes = seconds ~/ 60;
    final rest = seconds % 60;
    return minutes == 0
        ? l10n.syncProxyElapsedSec(rest)
        : l10n.syncProxyElapsedMinSec(minutes, rest);
  }

  String _messageLabel(AppLocalizations l10n, SyncProxyStatus? status) {
    final message = status?.message;
    return message == null || message.isEmpty
        ? l10n.syncProxyPreparing
        : message;
  }

  String _cancelLabel(AppLocalizations l10n, SyncProxyStatus? status) {
    if (!_cancelRequested) return l10n.syncProxyCancel;
    if (status?.phase == SyncProxyPhase.finishing) {
      return l10n.syncProxyFinishing;
    }
    return l10n.syncProxyCancelling;
  }

  @override
  Widget build(BuildContext context) {
    final locale = _resolvedLocale;
    // 启动器本身排除语义树；这里同样处理，避免 Windows UIA 客户端触发引擎问题
    return ExcludeSemantics(
      child: MaterialApp(
        title: AppL10n.current.syncProxyWindowTitle,
        debugShowCheckedModeBanner: false,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTheme(Brightness.light, _themeColor),
        darkTheme: buildTheme(Brightness.dark, _themeColor),
        themeMode: _themeMode,
        // 必须用 MaterialApp 下面的 Builder context：直接用外层 context 取
        // Theme.of(context).extension<AppColors>() 会拿到 null（MaterialApp 之上没有主题）
        home: Builder(
          builder: (context) => Scaffold(body: _buildPanel(context)),
        ),
      ),
    );
  }

  Widget _buildPanel(BuildContext context) {
    final colors = AppColors.of(context);
    return ColoredBox(
      color: colors.pageBackground,
      child: Column(
        children: [
          _buildTitleBar(context),
          Expanded(child: _buildBody(context)),
        ],
      ),
    );
  }

  /// 无边框窗口的自绘标题栏：整条都能拖动
  Widget _buildTitleBar(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: (_) => unawaited(_startDragging()),
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: colors.cardBackground,
          border: Border(bottom: BorderSide(color: colors.border)),
        ),
        child: Row(
          children: [
            Icon(
              CuIcons.cloudSync,
              size: 16,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                l10n.syncProxyHeaderTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            // 取消按钮放标题栏左侧：不依赖右对齐，窗口再窄也不会被裁掉
            CuPressable(
              enabled: !_cancelRequested,
              onTap: _cancelRequested
                  ? null
                  : () => unawaited(_requestCancel()),
              borderRadius: BorderRadius.circular(6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text(_cancelLabel(l10n, _status)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final phase = _status?.phase ?? SyncProxyPhase.checking;
    final progress = _status?.progress;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  _phaseLabel(l10n, phase),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                l10n.syncProxyElapsedPrefix(_elapsedLabel(l10n, _status)),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${_versionLabel(l10n, _status)} · ${_messageLabel(l10n, _status)}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: progress, minHeight: 4),
        ],
      ),
    );
  }
}

/// 代理窗口进程（`--sync-proxy`）的入口：由 `main` 分流调用
///
/// 调用前基础层要就绪（`AppPaths.init` / `Log.init` / `initAppConfig`）；这里只建
/// 一个固定大小的小窗口，**不建 shell / 托盘 / 在线服务**
Future<void> runSyncProxy({String? versionId}) async {
  WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();
  final proxyLocale = AppLocalePolicy.resolveDisplayLocale(
    storedLocaleCode: config.setting.personalizationOptions.localeCode,
    systemLocales: AppLocalePolicy.currentSystemLocales(),
  );
  AppL10n.sync(lookupAppLocalizations(proxyLocale));
  final options = WindowOptions(
    size: syncProxyWindowSize,
    minimumSize: syncProxyWindowSize,
    maximumSize: syncProxyWindowSize,
    center: true,
    alwaysOnTop: true,
    title: AppL10n.current.syncProxyWindowTitle,
    titleBarStyle: TitleBarStyle.hidden,
  );
  // 这里不显示窗口：先 show 会露出窗口默认底色，要等首帧画完再显示；
  // 代理进程带 --launch-version，Windows runner 已压制首次自动显示，只能由这里补
  await windowManager.waitUntilReadyToShow(options, null);
  // WindowOptions 的 size 在 Windows 上按物理像素落，而 Flutter 布局用的是
  // 逻辑像素；125% 缩放下 420x180 会变成 336x144，底部/右侧内容被裁。
  // 按 DPR 反算一次物理尺寸，保证逻辑区域仍是 420x180。
  final dpr = WidgetsBinding
      .instance
      .platformDispatcher
      .views
      .first
      .devicePixelRatio;
  final logicalSize = syncProxyWindowSize;
  final physicalSize = Size(
    (logicalSize.width * dpr).roundToDouble(),
    (logicalSize.height * dpr).roundToDouble(),
  );
  try {
    await windowManager.setMinimumSize(physicalSize);
    await windowManager.setMaximumSize(physicalSize);
    await windowManager.setSize(physicalSize);
    await windowManager.center();
  } catch (_) {}
  addLog(
    .info,
    '云同步代理：窗口就绪${versionId == null ? '' : '（$versionId）'}'
        ' dpr=$dpr 物理=${physicalSize.width.toInt()}x${physicalSize.height.toInt()}',
    tag: 'CloudService',
  );
  await SyncProxyStore.writeProxyPid();
  runApp(SyncProxyApp(versionId: versionId));
  // 与主窗口同一口径：首帧渲染完再显示，避免先露出一块空白小窗
  await WidgetsBinding.instance.endOfFrame;
  await windowManager.show();
  await windowManager.focus();
}
