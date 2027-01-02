import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_locale.dart';
import 'package:copper_launcher/data/mindustry/mindustry.dart';
import 'package:copper_launcher/domain/bridge_installer.dart';
import 'package:copper_launcher/domain/game_instance.dart';
import 'package:copper_launcher/domain/shared_data_dir_guard.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu_host.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/l10n/locale_switch_blackout.dart';
import 'package:copper_launcher/ui/pages/onboarding/bridge_install_page.dart';
import 'package:copper_launcher/ui/shell/app_shell.dart';
import 'package:copper_launcher/ui/shell/parts/auxiliary_input_bar.dart';
import 'package:copper_launcher/ui/startup/startup_page.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/system_theme_color.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:flutter/material.dart';

void runCopperLauncher() {
  runApp(CopperLauncher(key: PageKeyProvider.themeKey));
}

class CopperLauncher extends StatefulWidget {
  const CopperLauncher({super.key});

  @override
  State<StatefulWidget> createState() => CopperLauncherState();
}

class CopperLauncherState extends State<CopperLauncher>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  /// 桥的运行环境装好了没：桌面端不需要这份载荷，Android 上未就绪时先走安装页
  bool isRuntimeReady = !Platform.isAndroid;

  /// 用户是否在本次会话跳过了首次运行环境准备（允许先进启动器，但启动游戏前必须补充）
  bool _skippedRuntimeSetup = false;

  /// 是否因启动游戏被拦截而打开运行环境准备页
  bool _runtimeRequiredForLaunch = false;

  /// 等待用户补齐运行环境后再放行启动的异步通知器
  Completer<bool>? _pendingRuntimeCompleter;

  /// Android 启动页：先铺跟系统深浅色一致的空白底，初始化完再淡入主界面
  late final AnimationController _fadeController;
  /// 语言切换黑屏转场宿主键（转场期间全屏黑幕并拦截一切交互）
  final GlobalKey<LocaleSwitchBlackoutHostState> _localeBlackoutKey =
      GlobalKey<LocaleSwitchBlackoutHostState>();
  String? _lastResolvedLanguageCode;
  bool _showStartup = Platform.isAndroid;
  bool _splashRevealing = !Platform.isAndroid;

  /// 当前是否正处于语言切换黑屏转场期间
  bool get isLocaleTransitioning =>
      _localeBlackoutKey.currentState?.isTransitioning ?? false;

  /// 通过全屏黑屏转场执行语言切换；转场期间屏蔽所有交互
  Future<void> runLocaleSwitchTransition(VoidCallback onApply) async {
    final blackout = _localeBlackoutKey.currentState;
    if (blackout == null) {
      onApply();
      return;
    }
    await blackout.runTransition(onApply);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _lastResolvedLanguageCode = _resolvedLocale().languageCode;
    if (Platform.isAndroid) {
      unawaited(_refreshSystemThemeColor());
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_startup());
      });
    } else {
      _fadeController.value = 1;
    }
    // 菜单的默认行为接到设置项上；设置页改了立刻生效，这里不用再监听
    ContextMenuHost.relocateOnReopenOf = () =>
        config.setting.personalizationOptions.menuRelocate;
    GameInstance.onMobileRuntimeRequired = _requireMobileRuntime;
    GameInstance.onSharedDataDirPrompt = _confirmSharedDataDirPrompt;
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    // 跟随系统时系统语言变化需重算显示语言与字体；若语言变更同样走黑屏转场
    if (localeCode.isEmpty && mounted) {
      final nextLang = _resolvedLocale().languageCode;
      if (_lastResolvedLanguageCode != null &&
          _lastResolvedLanguageCode != nextLang) {
        unawaited(
          runLocaleSwitchTransition(() {
            if (!mounted) return;
            setState(() => _lastResolvedLanguageCode = nextLang);
          }),
        );
      } else {
        setState(() => _lastResolvedLanguageCode = nextLang);
      }
    }
  }

  @override
  Future<bool> didPopRoute() async {
    // 黑屏转场期间拦截系统返回键
    if (isLocaleTransitioning) return true;
    return super.didPopRoute();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && Platform.isAndroid) {
      unawaited(_refreshSystemThemeColor());
    }
  }

  Future<void> _refreshSystemThemeColor() async {
    final changed = await SystemThemeColor.refresh();
    if (changed && mounted && themeColor == ThemeColor.system) {
      setState(() {});
    }
  }

  Future<void> _startup() async {
    final started = DateTime.now();
    var ready = false;
    try {
      ready = await Future<bool>.microtask(BridgeInstaller.isRuntimeReady);
    } catch (_) {
      // 读失败按没装好处理，交给安装页
    }
    const minimum = Duration(milliseconds: 500);
    final elapsed = DateTime.now().difference(started);
    if (elapsed < minimum) {
      await Future<void>.delayed(minimum - elapsed);
    }
    if (!mounted) return;
    setState(() {
      isRuntimeReady = ready;
      _splashRevealing = true;
    });
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    await _fadeController.forward();
    if (!mounted) return;
    setState(() => _showStartup = false);
  }

  Future<bool> _requireMobileRuntime(Mindustry version) {
    if (BridgeInstaller.isRuntimeReady()) {
      if (mounted && !isRuntimeReady) {
        setState(() {
          isRuntimeReady = true;
          _skippedRuntimeSetup = false;
          _runtimeRequiredForLaunch = false;
        });
      }
      return Future<bool>.value(true);
    }
    final existing = _pendingRuntimeCompleter;
    if (existing != null && !existing.isCompleted) {
      return existing.future;
    }
    final completer = Completer<bool>();
    _pendingRuntimeCompleter = completer;
    if (mounted) {
      setState(() {
        isRuntimeReady = false;
        _skippedRuntimeSetup = false;
        _runtimeRequiredForLaunch = true;
      });
    } else {
      completer.complete(false);
    }
    return completer.future;
  }

  void _onRuntimeReady() {
    final pending = _pendingRuntimeCompleter;
    _pendingRuntimeCompleter = null;
    if (mounted) {
      setState(() {
        isRuntimeReady = true;
        _skippedRuntimeSetup = false;
        _runtimeRequiredForLaunch = false;
      });
    }
    if (pending != null && !pending.isCompleted) {
      pending.complete(true);
    }
  }

  Future<SharedDataDirPromptResult> _confirmSharedDataDirPrompt(
    Mindustry version,
    SharedDataDirDecision decision,
  ) async {
    final l10n = AppL10n.current;
    final recorded = decision.recordedMajor?.label ?? '';
    final current = decision.currentMajor?.label ?? version.displayRelease;
    final (title, message, actions) = switch (decision.kind) {
      SharedDataDirPromptKind.upgradeSharedDir => (
        l10n.launchSharedUpgradeTitle,
        l10n.launchSharedUpgradeContent(recorded, version.tag, current),
        [
          CuDialogAction<SharedDataDirPromptResult>(
            label: l10n.commonCancel,
            style: CuDialogActionStyle.secondary,
            value: SharedDataDirPromptResult.cancel,
          ),
          CuDialogAction<SharedDataDirPromptResult>(
            label: l10n.launchSharedUpgradeContinue,
            style: CuDialogActionStyle.secondary,
            value: SharedDataDirPromptResult.launchAsIs,
          ),
          CuDialogAction<SharedDataDirPromptResult>(
            label: l10n.launchSharedIsolateAndLaunch,
            style: CuDialogActionStyle.primary,
            value: SharedDataDirPromptResult.isolateAndLaunch,
          ),
        ],
      ),
      SharedDataDirPromptKind.downgradeOrLegacySharedSaves => (
        l10n.launchLegacySharedSavesTitle,
        decision.recordedMajor != null
            ? l10n.launchLegacySharedSavesWithMaxContent(recorded, version.tag)
            : l10n.launchLegacySharedSavesContent(version.tag),
        [
          CuDialogAction<SharedDataDirPromptResult>(
            label: l10n.commonCancel,
            style: CuDialogActionStyle.secondary,
            value: SharedDataDirPromptResult.cancel,
          ),
          CuDialogAction<SharedDataDirPromptResult>(
            label: l10n.launchLegacyUnisolatedConfirm,
            style: CuDialogActionStyle.danger,
            value: SharedDataDirPromptResult.launchAsIs,
          ),
          CuDialogAction<SharedDataDirPromptResult>(
            label: l10n.launchSharedIsolateAndLaunch,
            style: CuDialogActionStyle.primary,
            value: SharedDataDirPromptResult.isolateAndLaunch,
          ),
        ],
      ),
      SharedDataDirPromptKind.cannotIsolate => (
        l10n.launchLegacyUnisolatedTitle,
        l10n.launchLegacyUnisolatedContent(version.tag),
        [
          CuDialogAction<SharedDataDirPromptResult>(
            label: l10n.commonCancel,
            style: CuDialogActionStyle.secondary,
            value: SharedDataDirPromptResult.cancel,
          ),
          CuDialogAction<SharedDataDirPromptResult>(
            label: l10n.launchLegacyUnisolatedConfirm,
            style: CuDialogActionStyle.danger,
            value: SharedDataDirPromptResult.launchAsIs,
          ),
        ],
      ),
    };

    final result = await showCuDialogValue<SharedDataDirPromptResult>(
      kind: CuDialogKind.warning,
      title: title,
      icon: CuIcons.warning,
      message: message,
      actions: actions,
    );
    return result ?? SharedDataDirPromptResult.cancel;
  }

  void _onRuntimeSkipped() {
    final pending = _pendingRuntimeCompleter;
    _pendingRuntimeCompleter = null;
    if (mounted) {
      setState(() {
        _skippedRuntimeSetup = true;
        _runtimeRequiredForLaunch = false;
      });
    }
    if (pending != null && !pending.isCompleted) {
      pending.complete(false);
    }
  }

  @override
  void dispose() {
    if (GameInstance.onMobileRuntimeRequired == _requireMobileRuntime) {
      GameInstance.onMobileRuntimeRequired = null;
    }
    if (GameInstance.onSharedDataDirPrompt == _confirmSharedDataDirPrompt) {
      GameInstance.onSharedDataDirPrompt = null;
    }
    final pending = _pendingRuntimeCompleter;
    _pendingRuntimeCompleter = null;
    if (pending != null && !pending.isCompleted) {
      pending.complete(false);
    }
    WidgetsBinding.instance.removeObserver(this);
    _fadeController.dispose();
    super.dispose();
  }

  void updateTheme() => setState(() {
    final setting = config.setting.personalizationOptions;
    themeMode = setting.themeMode;
    themeColor = setting.themeColor;
  });

  void updateLocale() => setState(() {
    localeCode = config.setting.personalizationOptions.localeCode;
    _lastResolvedLanguageCode = _resolvedLocale().languageCode;
  });

  ThemeMode themeMode = config.setting.personalizationOptions.themeMode;
  ThemeColor themeColor = config.setting.personalizationOptions.themeColor;
  String localeCode = config.setting.personalizationOptions.localeCode;

  Locale _resolvedLocale() => AppLocalePolicy.resolveDisplayLocale(
    storedLocaleCode: localeCode,
    systemLocales: AppLocalePolicy.currentSystemLocales(),
  );

  @override
  Widget build(BuildContext context) {
    final effectiveLocale = _resolvedLocale();
    final disableAnimations = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final currentPage = (isRuntimeReady || _skippedRuntimeSetup)
        ? AppShell(key: PageKeyProvider.shellKey)
        : BridgeInstallPage(
            key: const ValueKey('bridge_install_page'),
            requiredForLaunch: _runtimeRequiredForLaunch,
            revealReady: _splashRevealing,
            onReady: _onRuntimeReady,
            onSkip: _onRuntimeSkipped,
          );
    final home = AnimatedSwitcher(
      duration: disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 320),
      reverseDuration: disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        final scale = Tween<double>(begin: 0.975, end: 1.0).animate(animation);
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(scale: scale, child: child),
        );
      },
      child: currentPage,
    );

    // 启动器不需要无障碍：整棵语义树排除，规避 Windows UIA 客户端在线时
    // engine 序列化 AXTree 的框架级 bug
    return ExcludeSemantics(
      child: MaterialApp(
        title: 'Copper',
        locale: effectiveLocale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: buildTheme(
          Brightness.light,
          themeColor,
          locale: effectiveLocale,
        ),
        //由MaterialApp控制亮暗
        darkTheme: buildTheme(
          Brightness.dark,
          themeColor,
          locale: effectiveLocale,
        ),
        themeMode: themeMode,
        debugShowCheckedModeBanner: false,
        builder: _buildPlatformOverlay,
        home: Platform.isAndroid
            ? _StartupGate(
                showSplash: _showStartup,
                fade: _fadeController,
                child: home,
              )
            : home,
      ),
    );
  }

  /// 同步全局本地化只读桥接；移动端输入法不改启动器尺寸，改由辅助输入条承接
  Widget _buildPlatformOverlay(BuildContext context, Widget? child) {
    final localizations = context.maybeL10n;
    if (localizations != null) {
      AppL10n.sync(localizations);
    }
    if (child == null) return const SizedBox.shrink();
    Widget wrapped = child;
    if (Platform.isAndroid) {
      // 底部输入法内边距从整棵应用子树摘掉：键盘弹起时页面不缩、不被顶起
      final content = MediaQuery(
        data: MediaQuery.of(context).removeViewInsets(removeBottom: true),
        child: wrapped,
      );
      // 条挂在 navigator 之上，弹窗里的输入框聚焦时也接管得到
      wrapped = AuxiliaryInputBar(child: content);
    }
    return LocaleSwitchBlackoutHost(key: _localeBlackoutKey, child: wrapped);
  }
}

/// 初始化页 → 主界面的淡出：初始化页盖在上面，淡掉后露出主界面
class _StartupGate extends StatelessWidget {
  const _StartupGate({
    required this.showSplash,
    required this.fade,
    required this.child,
  });

  final bool showSplash;
  final Animation<double> fade;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (showSplash)
          AnimatedBuilder(
            animation: fade,
            builder: (context, _) => IgnorePointer(
              child: Opacity(
                opacity: (1 - fade.value).clamp(0.0, 1.0),
                child: const StartupPage(),
              ),
            ),
          ),
      ],
    );
  }
}

