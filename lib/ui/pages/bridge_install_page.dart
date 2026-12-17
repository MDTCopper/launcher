import 'package:copper_launcher/domain/bridge_installer.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_percent_bar.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/feature/images.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:flutter/material.dart';

/// 首次运行：装桥的运行环境（Android 上跑桌面版本体要的那份真 JVM + 桥）
///
/// **装完才让进主页**：没有这份载荷游戏根本起不来，所以这里只给「重试」、
/// 不给跳过；arc 原生库跟着具体游戏版本走，不在这里装
class BridgeInstallPage extends StatefulWidget {
  const BridgeInstallPage({super.key, required this.onReady}) : debugState = null;

  /// 仅样张 / 用例用的注入口：直接渲染指定视觉态，不跑真实安装流程
  ///
  /// 生产路径恒用默认构造（[debugState] 为 null，仍走
  /// `BridgeInstaller.isRuntimeReady / detectDeviceAbi / installRuntime`）
  @visibleForTesting
  const BridgeInstallPage.debugState({
    super.key,
    required this.onReady,
    this.debugState = const BridgeInstallDebugState(),
  });

  /// 装好了：让上层切到主页
  final VoidCallback onReady;

  /// 测试注入的视觉态；生产路径为 null
  @visibleForTesting
  final BridgeInstallDebugState? debugState;

  @override
  State<BridgeInstallPage> createState() => _BridgeInstallPageState();
}

/// 只测试用的视觉态快照：状态文案 + 下载进度 + 错误
@visibleForTesting
class BridgeInstallDebugState {
  const BridgeInstallDebugState({
    this.status,
    this.download,
    this.error,
  });

  final String? status;
  final HttpDownloadState? download;
  final String? error;
}

enum _InstallPhase { installing, failed }

class _BridgeInstallPageState extends State<BridgeInstallPage>
    with SingleTickerProviderStateMixin {
  _InstallPhase _phase = _InstallPhase.installing;
  String _status = AppL10n.current.bridgeInstChecking;
  HttpDownloadState? _download;
  String? _error;

  /// 整页入场时钟：本页挂在 `AppShell` 之前（不在任何路由舞台里），
  /// 所以自持一个只播一次的路由节拍，再交给 [StageScope] / [StageItem] 分发
  late final AnimationController _entrance;
  bool _entranceStarted = false;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 610),
    );

    final injected = widget.debugState;
    if (injected != null) {
      _status = injected.status ?? AppL10n.current.bridgeInstChecking;
      _download = injected.download;
      final error = injected.error;
      if (error != null) {
        _phase = _InstallPhase.failed;
        _error = removeNewlines(error);
      }
      return;
    }

    // 首帧之后再动手：检查与下载都是异步的，别在 build 里起
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entranceStarted) return;
    _entranceStarted = true;
    // 系统关动画：直接到终点，不播入场
    if (!cuStageMotionEnabled(context)) {
      _entrance.value = 1;
    } else {
      _entrance.forward();
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (BridgeInstaller.isRuntimeReady()) {
      widget.onReady();
      return;
    }

    final l10n = AppL10n.current;
    setState(() {
      _phase = _InstallPhase.installing;
      _status = l10n.bridgeInstDetecting;
      _error = null;
      _download = null;
    });

    try {
      final abi = await BridgeInstaller.detectDeviceAbi();
      if (abi == null) {
        throw StateError(l10n.bridgeInstUnknownAbi);
      }

      await BridgeInstaller.installRuntime(
        abi: abi,
        onStatus: (status) {
          if (!mounted) return;
          setState(() => _status = status);
        },
        onProgress: (state) {
          if (!mounted) return;
          setState(() => _download = state);
        },
      );

      if (!mounted) return;
      // 复核一遍：两项都在才算装好（只解了一个 JRE 包的半成品会被拦下）
      if (!BridgeInstaller.isRuntimeReady()) {
        throw StateError(l10n.bridgeInstIncomplete);
      }
      widget.onReady();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _phase = _InstallPhase.failed;
        _error = removeNewlines('$error');
      });
    }
  }

  /// 已下载 / 总量 · 速度（总量还没探到时只报已下载与速度）
  String _progressText(HttpDownloadState state) {
    final downloaded = formatBytes(state.downloaded);
    final speed = state.speedText;
    if (state.total <= 0) return '$downloaded · $speed';
    return '$downloaded / ${formatBytes(state.total)} · $speed';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.of(context).pageBackground,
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
                      // 本页不在路由栈里，不会被别的页覆盖：覆盖次轴恒为 0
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
    );
  }

  Widget _buildContent({required bool narrow}) {
    final l10n = AppLocalizations.of(context);
    final failed = _phase == _InstallPhase.failed;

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
            SizedBox(height: narrow ? AppSpacing.block : 28),
            if (failed) ...[
              _stagedBlock(3, _buildErrorNotice(l10n)),
              const SizedBox(height: AppSpacing.section),
              _stagedBlock(
                4,
                CuButton(
                  label: l10n.commonRetry,
                  icon: CuIcons.refresh,
                  size: CuButtonSize.large,
                  expanded: true,
                  onTap: _start,
                ),
              ),
            ] else
              _stagedBlock(3, _buildStatusPanel()),
          ],
        ),
      ),
    );
  }

  /// 卡头 logo：品牌标记 + 一圈卡内凹槽描边（和「一块内容」的卡面层级分开）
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

  /// 卡头文字：标题 + 副标题，说明「为什么首次启动要装环境」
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

  /// 进行中：载入点阵 + 状态文案 + 下载明细；进度条只在真正开始下载后出现
  ///
  /// 凹槽面板底色 = `lowBackgroundOnCard`，与默认轨道色同色，所以这里显式给
  /// 轨道换成高一档的 `highBackgroundOnCard`，保证「已完成 / 未完成」两段一眼可分
  Widget _buildStatusPanel() {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final download = _download;
    final detail = download != null && download.progress > 0
        ? _progressText(download)
        : null;
    final percent = download?.progress;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.section),
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.panelShape,
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.group,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: AppSpacing.tight),
                child: DotMatrixLoading(size: 28, seed: 7),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
          // 没拿到总量前不画进度条：装环境阶段只转点阵 + 状态文案，
          // 免得静态看像「卡在 0% 的进度条」（用户 2026-12-10 反馈）
          if (percent != null) ...[
            const SizedBox(height: AppSpacing.section),
            Row(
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
                Text(
                  '${(percent * 100).round()}%',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.itemSecondary,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// 失败：清理后的错误（长文本可滚动防溢出）+ 重试
  Widget _buildErrorNotice(AppLocalizations l10n) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 132),
      child: CuSingleChildScrollView(
        fadeMask: false,
        child: CuNotice(
          title: l10n.bridgeInstFailed,
          text: _error ?? l10n.bridgeInstFailed,
          tone: CuNoticeTone.danger,
        ),
      ),
    );
  }

  /// 卡片外壳入场：整张卡先淡淡浮起（微缩放 + 淡入），内容再在卡内错峰落位
  Widget _stagedCard(Widget child) {
    return StageItem(
      slot: 0,
      mode: StageItemMode.staged,
      transitionBuilder: StageTransitions.fadeScale(begin: 0.985),
      child: child,
    );
  }

  /// 块级入场：logo / 标题 / 状态 / 按钮依次淡入 + 微位移，
  /// 槽位跟随路由节拍（[StageTimeline.route]），只由 [_entrance] 播一次
  Widget _stagedBlock(int slot, Widget child) {
    return StageItem(
      slot: slot,
      mode: StageItemMode.staged,
      transitionBuilder: StageTransitions.fadeSlide(
        distance: 24,
        enterBegin: 1,
        exitEnd: 1,
      ),
      child: child,
    );
  }
}
