import 'dart:async';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/domain/bridge_installer.dart';
import 'package:copper_launcher/domain/bridge_runtime_options.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_expand.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_percent_bar.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/feature/images.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/shell/parts/dynamic_background.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 跟随最新占位值（下拉选项中表示不钉住具体版本）
const _followLatestValue = '';

/// 安装页阶段：先确认（可展开高级选项调整 Java / 桥 / 网络），再开始准备
enum BridgeInstallPhase { confirm, installing, failed }

/// 首次运行 / 启动前补充：装桥的运行环境（Android 上跑桌面版本体要的那份真 JVM + 桥）
///
/// - **确认后才开始**：默认先展示将要安装的计划，并支持展开「高级选项」自定义
///   Java 大版本、Copper Bridge 版本以及镜像/代理网络设置
/// - **允许跳过（不建议）**：玩家可先进入启动器浏览，但在启动游戏前会被拦截并要求回到此处补充
/// - **背景动画**：直接复用启动器全局 [DynamicBackground]，准备与切换阶段保持呼吸感与推进反馈
class BridgeInstallPage extends StatefulWidget {
  const BridgeInstallPage({
    super.key,
    required this.onReady,
    this.onSkip,
    this.requiredForLaunch = false,
    this.revealReady = true,
  }) : debugState = null;

  /// 仅样张 / 用例用的注入口：直接渲染指定视觉态，不跑真实安装流程
  @visibleForTesting
  const BridgeInstallPage.debugState({
    super.key,
    required this.onReady,
    this.onSkip,
    this.requiredForLaunch = false,
    this.revealReady = true,
    this.debugState = const BridgeInstallDebugState(),
  });

  /// 仅供测试：替换可选版本列表拉取来源，避免发起真实网络请求
  @visibleForTesting
  static Future<({List<String> jreVersions, List<String> bridgeTags})>
  Function()?
  debugVersionsLoader;

  /// 装好了：让上层切到主页（或放行挂起的游戏启动）
  final VoidCallback onReady;

  /// 跳过（不建议）或暂不启动返回主页；为 null 时不展示跳过入口
  final VoidCallback? onSkip;

  /// 是否因启动游戏时检测到运行环境缺失而被拉起
  final bool requiredForLaunch;

  /// 上层启动遮罩是否已开始退场：false 时先停在首帧等待，避免入场动画在遮罩后白白播完
  final bool revealReady;

  /// 测试注入的视觉态；生产路径为 null
  @visibleForTesting
  final BridgeInstallDebugState? debugState;

  @override
  State<BridgeInstallPage> createState() => _BridgeInstallPageState();
}

/// 只测试用的视觉态快照
@visibleForTesting
class BridgeInstallDebugState {
  const BridgeInstallDebugState({
    this.phase = BridgeInstallPhase.confirm,
    this.advancedExpanded = false,
    this.abi,
    this.activeStep = 0,
    this.status,
    this.download,
    this.error,
    this.jreVersions = const [],
    this.bridgeTags = const [],
  });

  final BridgeInstallPhase phase;
  final bool advancedExpanded;
  final String? abi;
  final int activeStep;
  final String? status;
  final HttpDownloadState? download;
  final String? error;
  final List<String> jreVersions;
  final List<String> bridgeTags;
}

class _BridgeInstallPageState extends State<BridgeInstallPage>
    with SingleTickerProviderStateMixin {
  BridgeInstallPhase _phase = BridgeInstallPhase.confirm;
  bool _advancedExpanded = false;
  bool _isLoadingVersions = false;
  bool _versionsLoaded = false;
  bool _isStarting = false;

  /// 0 = 识别设备, 1 = Java 运行环境, 2 = Copper Bridge, 3 = 校验完成
  int _activeStep = 0;
  String? _detectedAbi;
  String _status = AppL10n.current.bridgeInstChecking;
  HttpDownloadState? _download;
  String? _error;

  BridgeRuntimeOptions _options = BridgeRuntimeOptions();
  List<String> _jreVersions = const [];
  List<String> _bridgeVersions = const [];

  CancelToken? _cancelToken;

  late final TextEditingController _proxyHostController;
  late final TextEditingController _proxyPortController;

  /// 整页入场时钟：本页挂在 `AppShell` 之前，自持路由节拍交给 [StageScope] / [StageItem]
  late final AnimationController _entrance;
  bool _entranceStarted = false;

  Setting get _setting => config.setting;
  MirrorOptions get _mirrorOptions => _setting.mirrorOptions;
  ProxyOptions get _proxyOptions => _setting.proxyOptions;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 610),
    );
    _options = BridgeRuntimeOptions.load();
    _proxyHostController = TextEditingController(text: _proxyOptions.host);
    _proxyPortController = TextEditingController(
      text: _proxyOptions.port <= 0 ? '' : '${_proxyOptions.port}',
    );

    final injected = widget.debugState;
    if (injected != null) {
      _phase = injected.phase;
      _advancedExpanded = injected.advancedExpanded;
      _detectedAbi = injected.abi;
      _activeStep = injected.activeStep;
      _status = injected.status ?? AppL10n.current.bridgeInstChecking;
      _download = injected.download;
      _jreVersions = injected.jreVersions;
      _bridgeVersions = injected.bridgeTags;
      _versionsLoaded =
          injected.jreVersions.isNotEmpty || injected.bridgeTags.isNotEmpty;
      final error = injected.error;
      if (error != null) {
        _phase = BridgeInstallPhase.failed;
        _error = removeNewlines(error);
      }
      return;
    }

    // 首帧后仅检查本地是否已就绪；未就绪则停留在确认态等待玩家确认或配置高级选项
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (BridgeInstaller.isRuntimeReady()) {
        widget.onReady();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybeStartEntrance();
  }

  @override
  void didUpdateWidget(covariant BridgeInstallPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.revealReady && widget.revealReady) {
      _maybeStartEntrance();
    }
  }

  void _maybeStartEntrance() {
    if (_entranceStarted) return;
    if (!cuStageMotionEnabled(context)) {
      _entranceStarted = true;
      _entrance.value = 1;
      return;
    }
    if (!widget.revealReady) return;
    _entranceStarted = true;
    _entrance.forward();
  }

  @override
  void dispose() {
    _cancelToken?.cancel('disposed');
    _persistProxyFields(syncNow: false);
    _proxyHostController.dispose();
    _proxyPortController.dispose();
    _entrance.dispose();
    super.dispose();
  }

  Future<void> _loadVersions() async {
    if (_isLoadingVersions) return;
    setState(() => _isLoadingVersions = true);
    try {
      final versions =
          await (BridgeInstallPage.debugVersionsLoader?.call() ??
              BridgeInstaller.fetchAvailableVersions());
      if (!mounted) return;
      setState(() {
        _jreVersions = versions.jreVersions;
        _bridgeVersions = versions.bridgeTags;
        _versionsLoaded = true;
      });
    } on Object {
      // 拉取失败保留「跟随最新」与已钉版本，不打断流程
    } finally {
      if (mounted) {
        setState(() => _isLoadingVersions = false);
      }
    }
  }

  void _toggleAdvanced() {
    final next = !_advancedExpanded;
    setState(() => _advancedExpanded = next);
    if (next && !_versionsLoaded && widget.debugState == null) {
      unawaited(_loadVersions());
    }
  }

  void _persistProxyFields({bool syncNow = true}) {
    if (_proxyOptions.mode != ProxyMode.custom) return;
    final host = _proxyHostController.text.trim();
    final port = int.tryParse(_proxyPortController.text.trim()) ?? 0;
    final changed = _proxyOptions.host != host || _proxyOptions.port != port;
    if (!changed) return;
    _proxyOptions.host = host;
    _proxyOptions.port = port.clamp(0, 65535);
    config.save();
    if (syncNow) {
      cio.applySettings(_setting);
    }
  }

  void _saveNetworkSettings() {
    _persistProxyFields(syncNow: false);
    config.save();
    cio.applySettings(_setting);
  }

  Future<void> _saveRuntimeOptions() async {
    await _options.save();
  }

  Future<void> _start() async {
    if (_isStarting) return;
    _isStarting = true;
    _saveNetworkSettings();
    await _saveRuntimeOptions();
    if (!mounted) {
      _isStarting = false;
      return;
    }

    if (BridgeInstaller.isRuntimeReady()) {
      _isStarting = false;
      widget.onReady();
      return;
    }

    final l10n = AppL10n.current;
    final token = CancelToken();
    _cancelToken = token;
    DynamicBackground.triggerRouteBoost();

    setState(() {
      _phase = BridgeInstallPhase.installing;
      _activeStep = 0;
      _status = l10n.bridgeInstDetecting;
      _error = null;
      _download = null;
    });

    try {
      final abi = await BridgeInstaller.detectDeviceAbi();
      if (token.isCancelled || !mounted) return;
      if (abi == null) {
        throw StateError(l10n.bridgeInstUnknownAbi);
      }
      setState(() {
        _detectedAbi = abi;
        _activeStep = 1;
      });

      await BridgeInstaller.installRuntime(
        abi: abi,
        runtimeOptions: _options,
        cancelToken: token,
        onStep: (step) {
          if (!mounted || token.isCancelled) return;
          setState(() {
            _activeStep = step == BridgeInstallStep.jre ? 1 : 2;
            // 切换阶段时清空上一阶段的进度，避免残留 100% 与旧字节数
            _download = null;
          });
        },
        onStatus: (status) {
          if (!mounted || token.isCancelled) return;
          setState(() {
            _status = status;
            // 进入非下载阶段（如解压 / 校验）时清掉旧进度条
            if (!status.contains('下载') &&
                !status.toLowerCase().contains('download')) {
              _download = null;
            }
          });
        },
        onProgress: (state) {
          if (!mounted || token.isCancelled) return;
          setState(() => _download = state);
        },
      );

      if (token.isCancelled || !mounted) return;
      setState(() => _activeStep = 3);
      if (!BridgeInstaller.isRuntimeReady()) {
        throw StateError(l10n.bridgeInstIncomplete);
      }
      widget.onReady();
    } catch (error) {
      if (token.isCancelled || !mounted) return;
      DynamicBackground.triggerRouteBoost();
      setState(() {
        _phase = BridgeInstallPhase.failed;
        _download = null;
        _error = removeNewlines('$error');
      });
    } finally {
      if (identical(_cancelToken, token)) {
        _cancelToken = null;
      }
      _isStarting = false;
    }
  }

  void _cancelInstall() {
    _cancelToken?.cancel('user_cancelled');
    _cancelToken = null;
    DynamicBackground.triggerRouteBoost();
    setState(() {
      _phase = BridgeInstallPhase.confirm;
      _download = null;
      _error = null;
    });
  }

  void _backToAdvancedOptions() {
    DynamicBackground.triggerRouteBoost();
    setState(() {
      _phase = BridgeInstallPhase.confirm;
      _advancedExpanded = true;
      _download = null;
    });
    if (!_versionsLoaded && widget.debugState == null) {
      unawaited(_loadVersions());
    }
  }

  Future<void> _copyError() async {
    final text = _error;
    if (text == null || text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    showToast(
      context: context,
      text: AppL10n.current.bridgeInstErrorCopied,
      icon: CuIcons.copy,
      tone: CuNoticeTone.success,
    );
  }

  void _handleSkipTap() {
    final onSkip = widget.onSkip;
    if (onSkip == null) return;
    // 因启动游戏被拦进来时，直接允许返回主页（游戏本身不会启动）
    if (widget.requiredForLaunch) {
      onSkip();
      return;
    }
    final l10n = AppLocalizations.of(context);
    CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: l10n.bridgeInstSkipDialogTitle,
      message: l10n.bridgeInstSkipDialogMsg,
      actions: [
        CuDialogAction(label: l10n.bridgeInstContinueSetup),
        CuDialogAction(
          label: l10n.bridgeInstSkipConfirm,
          style: CuDialogActionStyle.danger,
          onTap: onSkip,
        ),
      ],
    );
  }

  String _progressText(HttpDownloadState state) {
    final downloaded = formatBytes(state.downloaded);
    final speed = state.speedText;
    if (state.total <= 0) return '$downloaded · $speed';
    return '$downloaded / ${formatBytes(state.total)} · $speed';
  }

  List<String> _jreChoices() {
    final versions =
        <String>{
          ..._jreVersions,
          if (_options.jreVersion != null) _options.jreVersion!,
        }.where((v) => int.tryParse(v) != null).toList()..sort(
          (a, b) => int.parse(b).compareTo(int.parse(a)),
        );
    return versions;
  }

  List<String> _bridgeChoices() {
    return <String>{
      ..._bridgeVersions,
      if (_options.bridgeTag != null) _options.bridgeTag!,
    }.toList();
  }

  String _javaSummaryText(AppLocalizations l10n) => _options.jreVersion == null
      ? l10n.mrFollowLatest
      : 'Java ${_options.jreVersion}';

  String _bridgeSummaryText(AppLocalizations l10n) =>
      _options.bridgeTag ?? l10n.mrFollowLatest;

  String _mirrorStrategyLabel(AppLocalizations l10n, MirrorStrategy strategy) {
    return switch (strategy) {
      MirrorStrategy.githubFirst => l10n.downloadSettingSourceOfficialFirst,
      MirrorStrategy.mirrorFirst => l10n.downloadSettingMirrorFirst,
      MirrorStrategy.githubOnly => l10n.downloadSettingSourceOfficialOnly,
    };
  }

  String _proxyModeLabel(AppLocalizations l10n, ProxyMode mode) {
    return switch (mode) {
      ProxyMode.system => l10n.downloadSettingProxySystem,
      ProxyMode.custom => l10n.downloadSettingProxyCustom,
      ProxyMode.off => l10n.downloadSettingProxyOff,
    };
  }

  String _networkSummaryText(AppLocalizations l10n) {
    final mirrorLabel = _mirrorOptions.enabled
        ? _mirrorStrategyLabel(l10n, _mirrorOptions.strategy)
        : l10n.downloadSettingSourceOfficialOnly;
    if (_proxyOptions.mode == ProxyMode.custom &&
        _proxyOptions.host.isNotEmpty) {
      final portPart = _proxyOptions.port > 0 ? ':${_proxyOptions.port}' : '';
      return '$mirrorLabel · ${_proxyOptions.host}$portPart';
    }
    if (_proxyOptions.mode == ProxyMode.off) {
      return '$mirrorLabel · ${l10n.downloadSettingProxyOff}';
    }
    return mirrorLabel;
  }

  @override
  Widget build(BuildContext context) {
    final configuredStyle = DynamicBackground.styleNotifier.value;
    final bgStyle = configuredStyle == DynamicBackgroundStyle.none
        ? DynamicBackgroundStyle.driftingGrid
        : configuredStyle;

    return DynamicBackground(
      style: bgStyle,
      motion: DynamicBackgroundMotion.continuous,
      animate: cuStageMotionEnabled(context),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 600;
              const pagePadding = AppSpacing.block;
              final horizontalPadding = narrow ? 20.0 : pagePadding;
              final minContentHeight = (constraints.maxHeight - pagePadding * 2)
                  .clamp(0.0, double.infinity);

              return CuSingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPadding,
                  vertical: pagePadding,
                ),
                fadeMask: false,
                showScrollbar: false,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: minContentHeight),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: StageScope.route(
                        animation: _entrance,
                        secondaryAnimation: kAlwaysDismissedAnimation,
                        transitionKind: CuTransitionKind.rootSwitch,
                        child: _buildContent(narrow: narrow),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildContent({required bool narrow}) {
    final l10n = AppLocalizations.of(context);
    final motionEnabled = cuStageMotionEnabled(context);

    final phaseBody = KeyedSubtree(
      key: ValueKey<BridgeInstallPhase>(_phase),
      child: switch (_phase) {
        BridgeInstallPhase.confirm => _buildConfirmSection(
          l10n,
          narrow: narrow,
        ),
        BridgeInstallPhase.installing => _buildInstallingSection(l10n),
        BridgeInstallPhase.failed => _buildFailedSection(l10n),
      },
    );

    return _stagedCard(
      CuContentPanel(
        margin: EdgeInsets.zero,
        padding: EdgeInsets.all(narrow ? AppSpacing.block : 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _stagedBlock(1, _buildBrandLogo()),
            const SizedBox(height: AppSpacing.section),
            _stagedBlock(2, _buildBrandTitle(l10n)),
            SizedBox(height: narrow ? AppSpacing.section : AppSpacing.block),
            _stagedBlock(
              3,
              AnimatedSwitcher(
                duration: motionEnabled
                    ? const Duration(milliseconds: 280)
                    : Duration.zero,
                reverseDuration: motionEnabled
                    ? const Duration(milliseconds: 200)
                    : Duration.zero,
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                layoutBuilder: (currentChild, previousChildren) => Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    ...previousChildren,
                    ?currentChild,
                  ],
                ),
                transitionBuilder: (child, animation) {
                  final offset = Tween<Offset>(
                    begin: const Offset(0, 0.04),
                    end: Offset.zero,
                  ).animate(animation);
                  return SizeTransition(
                    sizeFactor: animation,
                    alignment: Alignment.topCenter,
                    child: FadeTransition(
                      opacity: animation,
                      child: SlideTransition(position: offset, child: child),
                    ),
                  );
                },
                child: phaseBody,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBrandLogo() {
    final colors = AppColors.of(context);

    return Center(
      child: Container(
        width: 52,
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.lowBackgroundOnCard,
          borderRadius: AppRadius.containerShape,
          border: Border.all(color: colors.border),
        ),
        child: Image.asset(Images.copper, width: 40, height: 40),
      ),
    );
  }

  Widget _buildBrandTitle(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);

    return Column(
      children: [
        Text(
          l10n.bridgeInstTitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            color: colors.itemPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: AppSpacing.related),
        Text(
          l10n.bridgeInstDesc,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.itemSecondary,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  /// 确认阶段：计划概览 + 可展开高级选项 + 确认开始 + 跳过（不建议）
  Widget _buildConfirmSection(AppLocalizations l10n, {required bool narrow}) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.requiredForLaunch) ...[
          CuNotice(
            text: l10n.bridgeInstRequiredForLaunch,
            tone: CuNoticeTone.warning,
          ),
          const SizedBox(height: AppSpacing.section),
        ],
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.section,
            vertical: AppSpacing.group,
          ),
          decoration: BoxDecoration(
            color: colors.lowBackgroundOnCard,
            borderRadius: AppRadius.panelShape,
            border: Border.all(color: colors.border),
          ),
          child: Column(
            children: [
              _buildSummaryRow(
                label: l10n.mrJavaTitle,
                value: _javaSummaryText(l10n),
                theme: theme,
                colors: colors,
              ),
              Divider(height: 16, thickness: 1, color: colors.border),
              _buildSummaryRow(
                label: l10n.mrBridgeTitle,
                value: _bridgeSummaryText(l10n),
                theme: theme,
                colors: colors,
              ),
              Divider(height: 16, thickness: 1, color: colors.border),
              _buildSummaryRow(
                label: l10n.bridgeInstNetworkSummary,
                value: _networkSummaryText(l10n),
                theme: theme,
                colors: colors,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.group),
        _buildAdvancedOptionsBox(l10n, narrow: narrow),
        const SizedBox(height: AppSpacing.section),
        CuButton(
          label: l10n.bridgeInstConfirmStart,
          icon: CuIcons.download,
          size: CuButtonSize.large,
          expanded: true,
          onTap: _start,
        ),
        if (widget.onSkip != null) ...[
          const SizedBox(height: AppSpacing.related),
          Center(
            child: CuButton(
              label: widget.requiredForLaunch
                  ? l10n.bridgeInstSkipBack
                  : l10n.bridgeInstSkip,
              kind: CuButtonKind.quiet,
              size: CuButtonSize.compact,
              onTap: _handleSkipTap,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSummaryRow({
    required String label,
    required String value,
    required ThemeData theme,
    required AppColors colors,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          flex: 2,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.itemSecondary,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.group),
        Flexible(
          flex: 3,
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.itemPrimary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  /// 可折叠的高级选项：自定义 Java 版本、Copper Bridge 版本、镜像策略与 HTTP 代理
  Widget _buildAdvancedOptionsBox(
    AppLocalizations l10n, {
    required bool narrow,
  }) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);

    final jreChoices = _jreChoices();
    final selectedJre = _options.jreVersion ?? _followLatestValue;
    final bridgeChoices = _bridgeChoices();
    final selectedBridge = _options.bridgeTag ?? _followLatestValue;
    final activeMirrorStrategy = _mirrorOptions.enabled
        ? _mirrorOptions.strategy
        : MirrorStrategy.githubOnly;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.panelShape,
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _toggleAdvanced,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.section,
                  vertical: AppSpacing.group,
                ),
                child: Row(
                  children: [
                    Icon(
                      CuIcons.tune,
                      size: 18,
                      color: _advancedExpanded
                          ? colors.interactive
                          : colors.itemSecondary,
                    ),
                    const SizedBox(width: AppSpacing.related),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.bridgeInstAdvancedOptions,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.itemPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.bridgeInstAdvancedHint,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.itemHint,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.related),
                    AnimatedRotation(
                      turns: _advancedExpanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        CuIcons.chevronDown,
                        size: 18,
                        color: colors.itemSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          CuExpand(
            expanded: _advancedExpanded,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Divider(height: 1, thickness: 1, color: colors.border),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.section),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.group,
                    children: [
                      // Java 版本 + 刷新按钮
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: AppSpacing.inline,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  l10n.mrJavaTitle,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: colors.itemSecondary,
                                  ),
                                ),
                              ),
                              CuButton(
                                label: l10n.bridgeInstRefreshVersions,
                                icon: CuIcons.refresh,
                                kind: CuButtonKind.quiet,
                                size: CuButtonSize.compact,
                                enabled: !_isLoadingVersions,
                                onTap: _loadVersions,
                              ),
                            ],
                          ),
                          CuSelect<String>(
                            value: selectedJre,
                            expanded: true,
                            options: [
                              CuSelectOption(
                                value: _followLatestValue,
                                label: l10n.mrFollowLatest,
                              ),
                              for (final ver in jreChoices)
                                CuSelectOption(
                                  value: ver,
                                  label: 'Java $ver',
                                ),
                            ],
                            onChanged: (value) {
                              setState(() {
                                _options.jreVersion =
                                    value == _followLatestValue ? null : value;
                              });
                              unawaited(_saveRuntimeOptions());
                            },
                          ),
                        ],
                      ),
                      // Copper Bridge 版本
                      _buildFieldGroup(
                        label: l10n.mrBridgeTitle,
                        child: CuSelect<String>(
                          value: selectedBridge,
                          expanded: true,
                          options: [
                            CuSelectOption(
                              value: _followLatestValue,
                              label: l10n.mrFollowLatest,
                            ),
                            for (final tag in bridgeChoices)
                              CuSelectOption(value: tag, label: tag),
                          ],
                          onChanged: (value) {
                            setState(() {
                              _options.bridgeTag = value == _followLatestValue
                                  ? null
                                  : value;
                            });
                            unawaited(_saveRuntimeOptions());
                          },
                        ),
                      ),
                      // GitHub 镜像策略
                      _buildFieldGroup(
                        label: l10n.downloadSettingMirrorStrategyTitle,
                        child: CuSelect<MirrorStrategy>(
                          value: activeMirrorStrategy,
                          expanded: true,
                          options: [
                            for (final strategy in MirrorStrategy.values)
                              CuSelectOption(
                                value: strategy,
                                label: _mirrorStrategyLabel(l10n, strategy),
                              ),
                          ],
                          onChanged: (strategy) {
                            setState(() {
                              _mirrorOptions.strategy = strategy;
                              _mirrorOptions.enabled =
                                  strategy != MirrorStrategy.githubOnly;
                            });
                            _saveNetworkSettings();
                          },
                        ),
                      ),
                      // HTTP 代理方式
                      _buildFieldGroup(
                        label: l10n.downloadSettingProxyModeTitle,
                        child: CuSelect<ProxyMode>(
                          value: _proxyOptions.mode,
                          expanded: true,
                          options: [
                            for (final mode in ProxyMode.values)
                              CuSelectOption(
                                value: mode,
                                label: _proxyModeLabel(l10n, mode),
                              ),
                          ],
                          onChanged: (mode) {
                            setState(() {
                              _proxyOptions.mode = mode;
                              if (mode == ProxyMode.custom) {
                                if (_proxyOptions.host.isEmpty) {
                                  _proxyOptions.host = '127.0.0.1';
                                  _proxyHostController.text =
                                      _proxyOptions.host;
                                }
                                if (_proxyOptions.port <= 0) {
                                  _proxyOptions.port = 7890;
                                  _proxyPortController.text =
                                      '${_proxyOptions.port}';
                                }
                              }
                            });
                            _saveNetworkSettings();
                          },
                        ),
                      ),
                      // 自定义代理地址与端口
                      CuExpand(
                        expanded: _proxyOptions.mode == ProxyMode.custom,
                        child: Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.tight),
                          child: narrow
                              ? Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  spacing: AppSpacing.related,
                                  children: [
                                    _buildFieldGroup(
                                      label: l10n.downloadSettingProxyHostTitle,
                                      child: CuTextField(
                                        controller: _proxyHostController,
                                        hint: '127.0.0.1',
                                        onSubmitted: (_) =>
                                            _persistProxyFields(),
                                      ),
                                    ),
                                    _buildFieldGroup(
                                      label: l10n.downloadSettingProxyPortTitle,
                                      child: CuTextField(
                                        controller: _proxyPortController,
                                        hint: '7890',
                                        keyboardType: TextInputType.number,
                                        onSubmitted: (_) =>
                                            _persistProxyFields(),
                                      ),
                                    ),
                                  ],
                                )
                              : Row(
                                  spacing: AppSpacing.related,
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: _buildFieldGroup(
                                        label:
                                            l10n.downloadSettingProxyHostTitle,
                                        child: CuTextField(
                                          controller: _proxyHostController,
                                          hint: '127.0.0.1',
                                          onSubmitted: (_) =>
                                              _persistProxyFields(),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: _buildFieldGroup(
                                        label:
                                            l10n.downloadSettingProxyPortTitle,
                                        child: CuTextField(
                                          controller: _proxyPortController,
                                          hint: '7890',
                                          keyboardType: TextInputType.number,
                                          onSubmitted: (_) =>
                                              _persistProxyFields(),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFieldGroup({required String label, required Widget child}) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.inline,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: colors.itemSecondary,
          ),
        ),
        child,
      ],
    );
  }

  /// 进行中：步骤清单 + 垂直居中的点阵/状态行 + 有总量才显示的进度条 + 取消返回配置
  Widget _buildInstallingSection(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final download = _download;
    final hasKnownTotal = download != null && download.total > 0;
    final detail = download != null && (download.downloaded > 0 || hasKnownTotal)
        ? _progressText(download)
        : null;
    final percent = hasKnownTotal ? download.progress.clamp(0.0, 1.0) : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.section),
          decoration: BoxDecoration(
            color: colors.lowBackgroundOnCard,
            borderRadius: AppRadius.panelShape,
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 顶部 3 步状态行，直观反映当前走到哪一步
              _buildStepChecklist(l10n, theme: theme, colors: colors),
              Divider(
                height: AppSpacing.section * 1.5,
                thickness: 1,
                color: colors.border,
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                spacing: AppSpacing.group,
                children: [
                  const DotMatrixLoading(size: 52, seed: 7),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      spacing: AppSpacing.inline,
                      children: [
                        Text(
                          _status,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.itemPrimary,
                            fontWeight: FontWeight.w500,
                            height: 1.4,
                          ),
                        ),
                        if (detail != null)
                          Text(
                            detail,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colors.itemHint,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              CuExpand(
                expanded: percent != null,
                slideOffset: 4,
                child: percent == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.section),
                        child: Row(
                          spacing: AppSpacing.related,
                          children: [
                            Expanded(
                              child: CuPercentBar(
                                total: 1,
                                height: 10,
                                trackColor: colors.highBackgroundOnCard,
                                backdropColor: colors.lowBackgroundOnCard,
                                baseColor: colors.interactive,
                                segments: [CuPercentBarSegment(value: percent)],
                              ),
                            ),
                            SizedBox(
                              width: 38,
                              child: Text(
                                '${(percent * 100).round()}%',
                                textAlign: TextAlign.right,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colors.itemSecondary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.related),
        Center(
          child: CuButton(
            label: l10n.bridgeInstCancelInstall,
            kind: CuButtonKind.quiet,
            size: CuButtonSize.compact,
            onTap: _cancelInstall,
          ),
        ),
      ],
    );
  }

  Widget _buildStepChecklist(
    AppLocalizations l10n, {
    required ThemeData theme,
    required AppColors colors,
  }) {
    final steps = [
      (label: l10n.bridgeInstStepDevice, detail: _detectedAbi),
      (label: l10n.bridgeInstStepJava, detail: _javaSummaryText(l10n)),
      (label: l10n.bridgeInstStepBridge, detail: _bridgeSummaryText(l10n)),
    ];

    return Column(
      spacing: AppSpacing.related,
      children: [
        for (var i = 0; i < steps.length; i++)
          _buildStepItem(
            index: i,
            label: steps[i].label,
            detail: steps[i].detail,
            theme: theme,
            colors: colors,
          ),
      ],
    );
  }

  Widget _buildStepItem({
    required int index,
    required String label,
    required String? detail,
    required ThemeData theme,
    required AppColors colors,
  }) {
    final done = _activeStep > index;
    final active = _activeStep == index;

    final Widget indicator;
    if (done) {
      indicator = Icon(
        CuIcons.checkCircle,
        key: const ValueKey('done'),
        size: 16,
        color: colors.success,
      );
    } else if (active) {
      indicator = Container(
        key: const ValueKey('active'),
        width: 10,
        height: 10,
        margin: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: colors.interactive,
          shape: BoxShape.circle,
        ),
      );
    } else {
      indicator = Container(
        key: const ValueKey('pending'),
        width: 8,
        height: 8,
        margin: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: colors.itemHint.withAlpha(110),
          shape: BoxShape.circle,
        ),
      );
    }

    return Row(
      children: [
        AnimatedSwitcher(
          duration: cuStageMotionEnabled(context)
              ? const Duration(milliseconds: 200)
              : Duration.zero,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(scale: animation, child: child),
          ),
          child: indicator,
        ),
        const SizedBox(width: AppSpacing.related),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                flex: 3,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: done || active ? colors.itemPrimary : colors.itemHint,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              if (detail != null && detail.isNotEmpty) ...[
                const SizedBox(width: AppSpacing.related),
                Flexible(
                  flex: 2,
                  child: Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.itemHint,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// 失败态：错误信息 + 重试 + 调整配置 / 复制错误 + 跳过（不建议）
  Widget _buildFailedSection(AppLocalizations l10n) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    final errorMessage = _error ?? l10n.bridgeInstFailed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.lowBackgroundOnCard,
            borderRadius: AppRadius.panelShape,
            border: Border(
              left: BorderSide(color: colors.error, width: 3),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.section,
              vertical: AppSpacing.group,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.group,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(CuIcons.error, size: 18, color: colors.error),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: AppSpacing.inline,
                    children: [
                      Text(
                        l10n.bridgeInstFailed,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.itemPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 120),
                        child: CuSingleChildScrollView(
                          fadeMask: true,
                          showScrollbar: false,
                          child: Text(
                            errorMessage,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.itemSecondary,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.section),
        CuButton(
          label: l10n.commonRetry,
          icon: CuIcons.refresh,
          size: CuButtonSize.large,
          expanded: true,
          onTap: _start,
        ),
        const SizedBox(height: AppSpacing.related),
        LayoutBuilder(
          builder: (context, constraints) {
            final stack = constraints.maxWidth < 260;
            final adjustBtn = CuButton(
              label: l10n.bridgeInstAdjustOptions,
              icon: CuIcons.tune,
              kind: CuButtonKind.plain,
              expanded: true,
              onTap: _backToAdvancedOptions,
            );
            final copyBtn = CuButton(
              label: l10n.commonCopy,
              icon: CuIcons.copy,
              kind: CuButtonKind.plain,
              expanded: true,
              onTap: _copyError,
            );
            if (stack) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.related,
                children: [adjustBtn, copyBtn],
              );
            }
            return Row(
              spacing: AppSpacing.related,
              children: [
                Expanded(child: adjustBtn),
                Expanded(child: copyBtn),
              ],
            );
          },
        ),
        if (widget.onSkip != null) ...[
          const SizedBox(height: AppSpacing.related),
          Center(
            child: CuButton(
              label: widget.requiredForLaunch
                  ? l10n.bridgeInstSkipBack
                  : l10n.bridgeInstSkip,
              kind: CuButtonKind.quiet,
              size: CuButtonSize.compact,
              onTap: _handleSkipTap,
            ),
          ),
        ],
      ],
    );
  }

  Widget _stagedCard(Widget child) {
    return StageItem(
      slot: 0,
      mode: StageItemMode.staged,
      transitionBuilder: StageTransitions.fadeScale(begin: 0.985),
      child: child,
    );
  }

  Widget _stagedBlock(int slot, Widget child) {
    return StageItem(
      slot: slot,
      mode: StageItemMode.staged,
      transitionBuilder: StageTransitions.fadeSlide(
        distance: 28,
        enterBegin: 0.97,
        exitEnd: 0.985,
      ),
      child: child,
    );
  }
}
