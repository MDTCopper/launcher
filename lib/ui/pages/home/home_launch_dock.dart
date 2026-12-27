import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_bottom_sheet_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_inline_confirm.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/feature/version_icon.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/util/io/os.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// 主页底部启动区布局样式（默认底部悬浮岛）
enum HomeDockStyle {
  island('island', '底部悬浮岛', CuIcons.dockIsland),
  cornerPod('corner_pod', '右下启动舱', CuIcons.dockCornerPod),
  splitAnchors('split_anchors', '左右双锚点', CuIcons.swapHoriz);

  const HomeDockStyle(this.storageKey, this.label, this.icon);

  final String storageKey;
  final String label;
  final IconData icon;

  String localizedLabel(BuildContext context) {
    final l10n = context.maybeL10n ?? AppL10n.current;
    return switch (this) {
      HomeDockStyle.island => l10n.homeDockStyleIsland,
      HomeDockStyle.cornerPod => l10n.homeDockStyleCornerPod,
      HomeDockStyle.splitAnchors => l10n.homeDockStyleSplitAnchors,
    };
  }

  static HomeDockStyle fromStorageKey(Object? raw) {
    if (raw is String) {
      for (final value in values) {
        if (value.storageKey == raw) return value;
      }
    }
    return HomeDockStyle.island;
  }
}

enum _DockPart { shellBackground, versionCluster, launchButton }

class _DockPose {
  const _DockPose({
    required this.alignX,
    required this.islandT,
    required this.splitT,
  });

  /// 外壳水平对齐：-1.0 贴左，0.0 居中，1.0 贴右
  final double alignX;

  /// 浮岛舒展系数：1.0 为较宽浮岛，0.0 为紧凑胶囊 / 版本卡
  final double islandT;

  /// 启动按钮脱离系数：0.0 嵌在磨砂外壳内，1.0 独立停靠右下角
  final double splitT;

  static _DockPose of(HomeDockStyle style) => switch (style) {
    HomeDockStyle.island => const _DockPose(
      alignX: 0.0,
      islandT: 1.0,
      splitT: 0.0,
    ),
    HomeDockStyle.cornerPod => const _DockPose(
      alignX: 1.0,
      islandT: 0.0,
      splitT: 0.0,
    ),
    HomeDockStyle.splitAnchors => const _DockPose(
      alignX: -1.0,
      islandT: 0.0,
      splitT: 1.0,
    ),
  };

  static _DockPose lerp(_DockPose a, _DockPose b, double t) {
    return _DockPose(
      alignX: lerpDouble(a.alignX, b.alignX, t)!,
      islandT: lerpDouble(a.islandT, b.islandT, t)!,
      splitT: lerpDouble(a.splitT, b.splitT, t)!,
    );
  }
}

/// 主页启动按钮 6 态状态机
enum HomeLaunchButtonState {
  /// 空闲：显示「启动游戏」实心主钮
  idle,

  /// 云存档同步中：中性色闪动点阵 +「同步中...」，点击弹气泡确认强制启动
  syncing,

  /// 启动中（未进主菜单）：中性色闪动点阵 +「启动中...」
  launching,

  /// 已启动成功（进入主菜单后停留约 2.5s）：亮色点阵 +「已启动成功」
  launchedSuccess,

  /// 运行中：亮绿灯闪动点阵（绿色主题切中性高对比）+「运行中...」，点击弹气泡确认中断
  running,

  /// 出了点问题：红灯全亮静止点阵 +「出了点问题」，点击打开诊断详情
  error,

  /// 版本更新 / 转换中：中性色闪动点阵 +「更新中...」，不可游玩
  updating,
}

/// 主页底部可切换样式的启动区
///
/// 三套布局共享同一套磨砂外壳、版本 tile 与启动按钮实例，由单一姿态动画连续驱动：
/// - 版本 tile 始终处于磨砂外壳内，三套布局的图标、字号、副标题与设置按钮完全一致
/// - 启动按钮脱离到左右双锚点右下角时，高度 / 位置 / 轻弧线连续插值，外壳同步平滑收窄
/// - 浮岛拥有更宽裕的展示宽度，版本名变化时 tile 宽度通过 AnimatedSize 平滑适配
///
/// [compact] 打开时走竖屏紧凑启动舱：上方一行版本信息，下方通栏启动键
class HomeLaunchDock extends StatefulWidget {
  const HomeLaunchDock({
    super.key,
    required this.style,
    required this.selectedVersion,
    required this.hasAnyVersion,
    required this.recentVersionMenuBuilder,
    required this.onSelectVersionTap,
    required this.onVersionSettingTap,
    required this.onLaunchTap,
    this.launchState = HomeLaunchButtonState.idle,
    this.onSyncingForceLaunch,
    this.onStopRunningConfirm,
    this.onErrorTap,
    this.launching = false,
    this.compact = false,
  });

  static const Key launchButtonKey = ValueKey('homeLaunchDockButton');
  static const Key launchSurfaceKey = ValueKey('homeLaunchDockSurface');

  final HomeDockStyle style;
  final Mindustry? selectedVersion;
  final bool hasAnyVersion;
  final List<ContextMenuEntry> Function(BuildContext context)
  recentVersionMenuBuilder;
  final VoidCallback onSelectVersionTap;
  final VoidCallback onVersionSettingTap;
  final VoidCallback onLaunchTap;
  final HomeLaunchButtonState launchState;
  final VoidCallback? onSyncingForceLaunch;
  final VoidCallback? onStopRunningConfirm;
  final VoidCallback? onErrorTap;

  /// 向后兼容参数：当 [launchState] 为 [HomeLaunchButtonState.idle] 且为 true 时视为启动中
  final bool launching;

  /// 竖屏紧凑舱：不受 [style] 影响
  final bool compact;

  @override
  State<HomeLaunchDock> createState() => _HomeLaunchDockState();
}

class _HomeLaunchDockState extends State<HomeLaunchDock>
    with TickerProviderStateMixin {
  static const _poseDuration = Duration(milliseconds: 360);
  static const _tileResizeDuration = Duration(milliseconds: 240);
  static const _versionSwitchDuration = Duration(milliseconds: 220);

  static const _stageHeight = 72.0;
  static const _shellPadding = AppSpacing.related;
  static const _dockedButtonGap = AppSpacing.related;
  static const _splitMinGap = AppSpacing.group;

  /// 浮岛与空态最大宽，避免超宽屏下拉散
  static const _islandMaxWidth = 560.0;
  static const _emptyDockMaxWidth = 460.0;

  /// 版本 tile 宽度范围：浮岛舒展、其余布局紧凑自适应
  static const _islandMinTileWidth = 288.0;
  static const _islandMaxTileWidth = 368.0;
  static const _compactMinTileWidth = 148.0;
  static const _compactMaxTileWidth = 252.0;

  /// 启动按钮合体态与独立态尺寸：随 splitT 连续插值（36 → 44，严格对齐三档标准）
  static const _dockedLaunchHeight = AppControlHeight.standard;
  static const _splitLaunchHeight = AppControlHeight.large;
  static const _dockedLaunchPaddingH = AppSpacing.section;
  static const _splitLaunchPaddingH = AppSpacing.block;

  static const _versionIconSize = AppControlHeight.standard;
  static const _settingButtonSize = AppControlHeight.standard;
  static const _settingIcon = CuIcons.settings;
  static const _switchHintIcon = CuIcons.swapVert;
  static const _menuPositionDelegate = _AboveMousePositionDelegate(
    gap: AppSpacing.tight,
  );

  late final AnimationController _poseController = AnimationController(
    vsync: this,
    duration: _poseDuration,
    value: 1.0,
  );
  late final AnimationController _launchSweepController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final CurvedAnimation _poseCurve = CurvedAnimation(
    parent: _poseController,
    curve: Curves.easeInOutCubic,
  );

  late _DockPose _fromPose = _DockPose.of(widget.style);
  late _DockPose _toPose = _fromPose;
  final CuInlineConfirmController _actionConfirmController =
      CuInlineConfirmController();

  HomeLaunchButtonState get _effectiveLaunchState =>
      widget.launchState != HomeLaunchButtonState.idle
          ? widget.launchState
          : (widget.launching
                ? HomeLaunchButtonState.launching
                : HomeLaunchButtonState.idle);

  bool get _shouldAnimateSweep =>
      _effectiveLaunchState == HomeLaunchButtonState.syncing ||
      _effectiveLaunchState == HomeLaunchButtonState.launching ||
      _effectiveLaunchState == HomeLaunchButtonState.updating;

  _DockPose get _currentPose =>
      _DockPose.lerp(_fromPose, _toPose, _poseCurve.value);

  String _versionBadgeText(BuildContext context, Mindustry version) {
    if (version.steam) return 'Steam ${version.release}';
    if (version.isBe) return 'BE ${version.release}';
    final l10n = context.maybeL10n ?? AppL10n.current;
    return version.release.isEmpty ? l10n.homeDockUnknownVersion : version.release;
  }

  String _versionStorageLabel(BuildContext context, Mindustry version) {
    if (version.launcher == LauncherType.copper) return 'Copper';
    final l10n = context.maybeL10n ?? AppL10n.current;
    if (version.isolation) return l10n.homeDockIsolatedDir;
    return l10n.homeDockOfficialCore;
  }

  @override
  void initState() {
    super.initState();
    if (_shouldAnimateSweep) {
      _launchSweepController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant HomeLaunchDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.style != widget.style) {
      // 从当前实时姿态衔接新目标，连续快速切换也不会瞬移
      _fromPose = _currentPose;
      _toPose = _DockPose.of(widget.style);
      _poseController.forward(from: 0.0);
    }
    final oldShouldAnimate =
        oldWidget.launchState == HomeLaunchButtonState.syncing ||
        oldWidget.launchState == HomeLaunchButtonState.launching ||
        oldWidget.launchState == HomeLaunchButtonState.updating ||
        (oldWidget.launchState == HomeLaunchButtonState.idle &&
            oldWidget.launching);
    if (oldShouldAnimate != _shouldAnimateSweep) {
      if (_shouldAnimateSweep) {
        _launchSweepController.repeat();
      } else {
        _launchSweepController.stop();
        _launchSweepController.reset();
      }
    }
    if (oldWidget.launchState != widget.launchState) {
      _actionConfirmController.dismiss();
    }
  }

  @override
  void dispose() {
    _actionConfirmController.dismiss();
    _poseCurve.dispose();
    _poseController.dispose();
    _launchSweepController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final version = widget.selectedVersion;

    if (widget.compact) return _buildCompactDock(version);

    if (version == null) {
      final emptyAlignment = switch (widget.style) {
        HomeDockStyle.island => Alignment.bottomCenter,
        HomeDockStyle.cornerPod => Alignment.bottomRight,
        HomeDockStyle.splitAnchors => Alignment.bottomLeft,
      };
      return AnimatedAlign(
        alignment: emptyAlignment,
        duration: _poseDuration,
        curve: Curves.easeInOutCubic,
        child: _buildEmptyDock(),
      );
    }

    return SizedBox(
      height: _stageHeight,
      child: AnimatedBuilder(
        animation: _poseController,
        builder: (context, _) {
          final pose = _currentPose;
          final launchHeight = lerpDouble(
            _dockedLaunchHeight,
            _splitLaunchHeight,
            pose.splitT,
          )!;
          final launchPaddingH = lerpDouble(
            _dockedLaunchPaddingH,
            _splitLaunchPaddingH,
            pose.splitT,
          )!;

          return LayoutBuilder(
            builder: (context, constraints) {
              return CustomMultiChildLayout(
                delegate: _HomeDockLayoutDelegate(
                  pose: pose,
                  shellPadding: _shellPadding,
                  dockedButtonGap: _dockedButtonGap,
                  splitMinGap: _splitMinGap,
                  islandMaxWidth: _islandMaxWidth,
                  dockedLaunchHeight: _dockedLaunchHeight,
                ),
                children: [
                  LayoutId(
                    id: _DockPart.shellBackground,
                    child: const CuFrostedPanel(
                      style: CuFrostedStyle.standard,
                      borderRadius: AppRadius.panelShape,
                      child: SizedBox.expand(),
                    ),
                  ),
                  LayoutId(
                    id: _DockPart.versionCluster,
                    child: _buildVersionCluster(
                      version: version,
                      pose: pose,
                      stageWidth: constraints.maxWidth,
                    ),
                  ),
                  LayoutId(
                    id: _DockPart.launchButton,
                    child: _buildLaunchButton(
                      height: launchHeight,
                      horizontalPadding: launchPaddingH,
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  /// 竖屏紧凑舱：版本行 + 通栏启动键，不随 [HomeDockStyle] 变
  Widget _buildCompactDock(Mindustry? version) {
    if (version == null) return _buildEmptyDock();

    return CuFrostedPanel(
      style: CuFrostedStyle.standard,
      borderRadius: AppRadius.panelShape,
      padding: const EdgeInsets.all(AppSpacing.related),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.related,
        children: [
          Row(
            children: [
              _buildFilledVersionIcon(version: version),
              const SizedBox(width: AppSpacing.group),
              Expanded(child: _buildCompactVersionTile(version)),
              const SizedBox(width: AppSpacing.related),
              _buildSettingButton(),
            ],
          ),
          _buildLaunchButton(
            height: AppControlHeight.item,
            horizontalPadding: AppSpacing.section,
            stretch: true,
          ),
        ],
      ),
    );
  }

  /// 紧凑舱的版本名与徽标：点按换版本，长按或右键快切最近版本
  Widget _buildCompactVersionTile(Mindustry version) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return _wrapRecentContextMenu(
      child: CuPressable(
        onTap: widget.onSelectVersionTap,
        borderRadius: AppRadius.itemShape,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.tight,
          vertical: AppSpacing.inline,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    version.tag,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium?.copyWith(
                      color: colors.itemPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.tight),
                Icon(
                  _switchHintIcon,
                  size: AppIconSize.inline,
                  color: colors.itemHint,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.inline),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.related,
              children: [
                _buildVersionBadge(_versionBadgeText(context, version)),
                Flexible(
                  child: Text(
                    _versionStorageLabel(context, version),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.itemHint,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVersionCluster({
    required Mindustry version,
    required _DockPose pose,
    required double stageWidth,
  }) {
    final colors = AppColors.of(context);
    final rawMinWidth = lerpDouble(
      _compactMinTileWidth,
      _islandMinTileWidth,
      pose.islandT,
    )!;
    final rawMaxWidth = lerpDouble(
      _compactMaxTileWidth,
      _islandMaxTileWidth,
      pose.islandT,
    )!;
    // 窄屏时按实际可用宽缩减 minWidth，防止刚性宽度挤爆 Row
    final safeTileBudget = math.max(
      0.0,
      stageWidth - _settingButtonSize - 180.0,
    );
    final tileMinWidth = math.min(rawMinWidth, safeTileBudget);
    final tileMaxWidth = math.max(tileMinWidth, rawMaxWidth);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: _buildVersionTile(
            version: version,
            minWidth: tileMinWidth,
            maxWidth: tileMaxWidth,
          ),
        ),
        Container(
          width: AppBorderWidth.hairline,
          height: AppControlHeight.iconButton,
          margin: const EdgeInsets.symmetric(horizontal: AppSpacing.related),
          color: colors.border,
        ),
        _buildSettingButton(),
      ],
    );
  }

  /// 三套布局完全统一的版本 tile：不改文案与字号，版本切换时平滑适配宽度
  Widget _buildVersionTile({
    required Mindustry version,
    required double minWidth,
    required double maxWidth,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.maybeL10n ?? AppL10n.current;
    final badgeLabel = _versionBadgeText(context, version);
    final storageLabel = _versionStorageLabel(context, version);
    final tooltip = isDesktop
        ? l10n.homeDockSwitchHintDesktop
        : l10n.homeDockSwitchHintTouch;

    return HintLayer(
      hint: tooltip,
      child: _wrapRecentContextMenu(
        child: CuPressable(
          onTap: widget.onSelectVersionTap,
          borderRadius: AppRadius.itemShape,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.related,
            vertical: AppSpacing.tight,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: minWidth, maxWidth: maxWidth),
            child: AnimatedSize(
              duration: _tileResizeDuration,
              curve: Curves.easeOutCubic,
              alignment: Alignment.centerLeft,
              child: AnimatedSwitcher(
                duration: _versionSwitchDuration,
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                layoutBuilder: (currentChild, previousChildren) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    for (final prev in previousChildren)
                      Positioned.fill(
                        child: ClipRect(
                          child: OverflowBox(
                            alignment: Alignment.centerLeft,
                            minWidth: 0,
                            maxWidth: maxWidth,
                            child: prev,
                          ),
                        ),
                      ),
                    ?currentChild,
                  ],
                ),
                child: Row(
                  key: ValueKey(version.id),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildFilledVersionIcon(version: version),
                    const SizedBox(width: AppSpacing.group),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  version.tag,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.titleMedium?.copyWith(
                                    color: colors.itemPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.tight),
                              Icon(
                                _switchHintIcon,
                                size: AppIconSize.inline,
                                color: colors.itemHint,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.inline),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: AppSpacing.related,
                            children: [
                              _buildVersionBadge(badgeLabel),
                              Flexible(
                                child: Text(
                                  storageLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: colors.itemHint,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.tight),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 圆角铺满的版本图标
  Widget _buildFilledVersionIcon({required Mindustry version}) {
    final colors = AppColors.of(context);
    return Container(
      width: _versionIconSize,
      height: _versionIconSize,
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: VersionIcon(
        version: version,
        height: _versionIconSize,
        fallbackScale: 1.0,
        fit: BoxFit.cover,
        borderRadius: AppRadius.itemShape,
      ),
    );
  }

  Widget _buildVersionBadge(String text) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.related,
        vertical: AppSpacing.inline,
      ),
      decoration: BoxDecoration(
        color: colors.indicatorBackground,
        borderRadius: AppRadius.controlShape,
      ),
      child: Text(
        text,
        style: textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: colors.onAccentTint,
        ),
      ),
    );
  }

  /// 三套布局完全统一的设置按钮
  Widget _buildSettingButton() {
    final colors = AppColors.of(context);
    final l10n = context.maybeL10n ?? AppL10n.current;
    return HintLayer(
      hint: l10n.homeDockVersionSettingsHint,
      child: CuPressable(
        onTap: widget.onVersionSettingTap,
        backgroundColor: colors.highBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        decoration: BoxDecoration(
          border: Border.all(
            color: colors.border,
            width: AppBorderWidth.hairline,
          ),
        ),
        child: SizedBox(
          width: _settingButtonSize,
          height: _settingButtonSize,
          child: Icon(
            _settingIcon,
            size: AppIconSize.item,
            color: colors.itemSecondary,
          ),
        ),
      ),
    );
  }

  bool _isGreenInteractive(AppColors colors) {
    final hsv = HSVColor.fromColor(colors.interactive);
    return hsv.saturation > 0.15 && hsv.hue >= 85 && hsv.hue <= 165;
  }

  Widget _buildLaunchButton({
    required double height,
    required double horizontalPadding,
    bool stretch = false,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final state = _effectiveLaunchState;
    final isSweeping = _shouldAnimateSweep;
    final greenTheme = _isGreenInteractive(colors);
    final transitionDuration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 220);

    final isIdle = state == HomeLaunchButtonState.idle;
    final Color bgColor = isIdle
        ? colors.interactive
        : colors.highBackgroundOnCard;
    final Color fgColor = isIdle
        ? colors.itemOnInteractive
        : colors.itemPrimary;
    final Color? borderColor = isIdle ? null : colors.border;

    final (
      Color hoverColor,
      Color pressedColor,
      String label,
      Widget leading,
      VoidCallback? onTap,
    ) = switch (state) {
      HomeLaunchButtonState.idle => (
        colors.solidHoverOn(colors.interactive),
        colors.solidPressedOn(colors.interactive),
        (context.maybeL10n ?? AppL10n.current).homeLaunchIdle,
        Icon(
          CuIcons.play,
          size: AppIconSize.item,
          color: fgColor,
        ),
        widget.onLaunchTap,
      ),
      HomeLaunchButtonState.syncing => (
        colors.hoverOn(colors.highBackgroundOnCard),
        colors.pressedOn(colors.highBackgroundOnCard),
        (context.maybeL10n ?? AppL10n.current).homeLaunchSyncing,
        DotMatrixLoading(
          size: 22,
          accentColor: colors.itemPrimary,
        ),
        _actionConfirmController.toggle,
      ),
      HomeLaunchButtonState.launching => (
        Colors.transparent,
        Colors.transparent,
        (context.maybeL10n ?? AppL10n.current).homeLaunchLaunching,
        DotMatrixLoading(
          size: 22,
          accentColor: colors.itemPrimary,
        ),
        null,
      ),
      HomeLaunchButtonState.launchedSuccess => (
        Colors.transparent,
        Colors.transparent,
        (context.maybeL10n ?? AppL10n.current).homeLaunchSuccess,
        DotMatrixLoading(
          size: 22,
          accentColor: greenTheme ? colors.itemPrimary : colors.success,
        ),
        null,
      ),
      HomeLaunchButtonState.running => (
        colors.hoverOn(colors.highBackgroundOnCard),
        colors.pressedOn(colors.highBackgroundOnCard),
        (context.maybeL10n ?? AppL10n.current).homeLaunchRunning,
        DotMatrixLoading(
          size: 22,
          accentColor: greenTheme ? colors.itemPrimary : colors.success,
        ),
        _actionConfirmController.toggle,
      ),
      HomeLaunchButtonState.error => (
        colors.hoverOn(colors.highBackgroundOnCard),
        colors.pressedOn(colors.highBackgroundOnCard),
        (context.maybeL10n ?? AppL10n.current).homeLaunchError,
        DotMatrixLoading(
          size: 22,
          accentColor: colors.error,
        ),
        widget.onErrorTap,
      ),
      HomeLaunchButtonState.updating => (
        Colors.transparent,
        Colors.transparent,
        (context.maybeL10n ?? AppL10n.current).homeLaunchUpdating,
        DotMatrixLoading(
          size: 22,
          accentColor: colors.itemPrimary,
        ),
        null,
      ),
    };

    final switcher = AnimatedSwitcher(
      duration: transitionDuration,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: stretch ? Alignment.center : Alignment.centerLeft,
        children: [
          for (final prev in previousChildren)
            Positioned.fill(
              child: stretch
                  ? prev
                  : ClipRect(
                      child: OverflowBox(
                        alignment: Alignment.centerLeft,
                        minWidth: 0,
                        maxWidth: double.infinity,
                        child: prev,
                      ),
                    ),
            ),
          ?currentChild,
        ],
      ),
      transitionBuilder: (child, animation) =>
          FadeTransition(opacity: animation, child: child),
      child: Row(
        key: ValueKey(state),
        mainAxisSize: stretch ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: stretch
            ? MainAxisAlignment.center
            : MainAxisAlignment.start,
        spacing: AppSpacing.related,
        children: [
          leading,
          if (stretch)
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleMedium?.copyWith(color: fgColor),
              ),
            )
          else
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleMedium?.copyWith(color: fgColor),
            ),
        ],
      ),
    );

    final buttonCore = CuPressable(
      onTap: onTap,
      backgroundColor: Colors.transparent,
      hoverBase: bgColor,
      hoverColor: hoverColor,
      pressedColor: pressedColor,
      borderRadius: AppRadius.controlShape,
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: SizedBox(
        height: height,
        width: stretch ? double.infinity : null,
        child: disableAnimations
            ? switcher
            : AnimatedSize(
                duration: transitionDuration,
                curve: Curves.easeOutCubic,
                alignment: Alignment.center,
                child: switcher,
              ),
      ),
    );

    final isSyncing = state == HomeLaunchButtonState.syncing;
    final interactiveButton = KeyedSubtree(
      key: HomeLaunchDock.launchButtonKey,
      child: CuInlineConfirm(
        controller: _actionConfirmController,
        hint: isSyncing
            ? (context.maybeL10n ?? AppL10n.current).homeDockConfirmForceLaunch
            : (context.maybeL10n ?? AppL10n.current).homeDockConfirmStopGame,
        confirmLabel: isSyncing
            ? (context.maybeL10n ?? AppL10n.current).homeDockActionForceLaunch
            : (context.maybeL10n ?? AppL10n.current).homeDockActionStopGame,
        onConfirm: () => (isSyncing
                ? widget.onSyncingForceLaunch
                : widget.onStopRunningConfirm)
            ?.call(),
        child: buttonCore,
      ),
    );

    return AnimatedBuilder(
      animation: _launchSweepController,
      builder: (context, child) {
        final sweep = disableAnimations ? 0.5 : _launchSweepController.value;
        final pulse = isSweeping && !disableAnimations
            ? (0.5 - (sweep - 0.5).abs()) * 2.0
            : 0.0;

        return DecoratedBox(
          key: HomeLaunchDock.launchSurfaceKey,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: AppRadius.controlShape,
            border: borderColor == null
                ? null
                : Border.all(
                    color: borderColor,
                    width: AppBorderWidth.hairline,
                  ),
            boxShadow: [
              BoxShadow(
                color: isSweeping
                    ? colors.interactive.withValues(alpha: 0.24 + 0.20 * pulse)
                    : colors.shadow,
                blurRadius: isSweeping ? 16 + 8 * pulse : AppBlur.panel,
                offset: const Offset(0, AppSpacing.tight),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: AppRadius.controlShape,
            child: Stack(
              children: [
                child!,
                if (isSweeping && !disableAnimations)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: FractionalTranslation(
                        translation: Offset(-1.2 + 2.4 * sweep, 0),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.white.withValues(alpha: 0.0),
                                Colors.white.withValues(alpha: 0.22),
                                Colors.white.withValues(alpha: 0.0),
                              ],
                              stops: const [0.0, 0.5, 1.0],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
      child: interactiveButton,
    );
  }

  /// 未选择版本空态
  Widget _buildEmptyDock() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.maybeL10n ?? AppL10n.current;
    final emptySubtitle = !widget.hasAnyVersion
        ? l10n.homeDockEmptySubtitle
        : isDesktop
        ? l10n.homeDockEmptySubtitleDesktop
        : l10n.homeDockEmptySubtitleTouch;

    final iconBox = Container(
      width: _versionIconSize,
      height: _versionIconSize,
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: Icon(
        CuIcons.deployedCode,
        size: AppIconSize.item,
        color: colors.itemHint,
      ),
    );
    final infoColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.homeDockEmptyTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.titleMedium?.copyWith(
            color: colors.itemPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.inline),
        Text(
          emptySubtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodySmall?.copyWith(
            color: colors.itemHint,
          ),
        ),
      ],
    );
    final selectBtn = CuPressable(
      onTap: widget.onSelectVersionTap,
      backgroundColor: colors.interactive,
      hoverColor: colors.solidHoverOn(colors.interactive),
      pressedColor: colors.solidPressedOn(colors.interactive),
      borderRadius: AppRadius.itemShape,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.section,
      ),
      child: SizedBox(
        height: widget.compact
            ? AppControlHeight.item
            : AppControlHeight.standard,
        width: widget.compact ? double.infinity : null,
        child: Row(
          mainAxisSize: widget.compact ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: AppSpacing.tight,
          children: [
            Icon(
              CuIcons.add,
              size: AppIconSize.inline,
              color: colors.itemOnInteractive,
            ),
            Text(
              l10n.homeMenuSelectVersion,
              style: textTheme.titleMedium?.copyWith(
                color: colors.itemOnInteractive,
              ),
            ),
          ],
        ),
      ),
    );

    if (widget.compact) {
      return _wrapRecentContextMenu(
        child: CuFrostedPanel(
          style: CuFrostedStyle.standard,
          borderRadius: AppRadius.panelShape,
          padding: const EdgeInsets.all(AppSpacing.related),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              Row(
                children: [
                  iconBox,
                  const SizedBox(width: AppSpacing.group),
                  Expanded(child: infoColumn),
                ],
              ),
              selectBtn,
            ],
          ),
        ),
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _emptyDockMaxWidth),
      child: _wrapRecentContextMenu(
        child: CuFrostedPanel(
          style: CuFrostedStyle.standard,
          borderRadius: AppRadius.panelShape,
          padding: const EdgeInsets.all(AppSpacing.related),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              iconBox,
              const SizedBox(width: AppSpacing.group),
              Flexible(child: infoColumn),
              const SizedBox(width: AppSpacing.section),
              selectBtn,
            ],
          ),
        ),
      ),
    );
  }

  Widget _wrapRecentContextMenu({required Widget child}) {
    // 窄屏长按出底部菜单，桌面宽屏仍用右键 / 长按 ContextMenu
    return CuContextMenuOrSheet(
      positionDelegate: _menuPositionDelegate,
      style: const ContextMenuStyle(iconSize: AppIconSize.large),
      menuBuilder: widget.recentVersionMenuBuilder,
      child: child,
    );
  }
}

/// 同一帧内联排外壳、版本组与启动按钮：
/// 外壳始终包住版本组，并按 (1 - splitT) 预留启动按钮槽位实现脱离时的自适应收窄；
/// 启动按钮沿平滑弧线从壳内滑出到右下角，零跳变
class _HomeDockLayoutDelegate extends MultiChildLayoutDelegate {
  _HomeDockLayoutDelegate({
    required this.pose,
    required this.shellPadding,
    required this.dockedButtonGap,
    required this.splitMinGap,
    required this.islandMaxWidth,
    required this.dockedLaunchHeight,
  });

  final _DockPose pose;
  final double shellPadding;
  final double dockedButtonGap;
  final double splitMinGap;
  final double islandMaxWidth;
  final double dockedLaunchHeight;

  static const _arcLiftHeight = 6.0;

  @override
  void performLayout(Size size) {
    final btnSize = layoutChild(
      _DockPart.launchButton,
      BoxConstraints.loose(size),
    );

    // 启动按钮还在壳内时占壳内槽位，完全脱离后槽位归零
    final reservedSlotWidth =
        (btnSize.width + dockedButtonGap) * (1.0 - pose.splitT);
    final maxShellWidth = lerpDouble(
      math.max(
        0.0,
        size.width - (pose.splitT > 0 ? btnSize.width + splitMinGap : 0.0),
      ),
      math.min(size.width, islandMaxWidth),
      pose.islandT,
    )!;
    final maxClusterWidth = math.max(
      0.0,
      maxShellWidth - shellPadding * 2 - reservedSlotWidth,
    );

    final clusterSize = layoutChild(
      _DockPart.versionCluster,
      BoxConstraints(maxWidth: maxClusterWidth, maxHeight: size.height),
    );

    final shellWidth = math.min(
      size.width,
      clusterSize.width + reservedSlotWidth + shellPadding * 2,
    );
    final shellHeight =
        math.max(clusterSize.height, dockedLaunchHeight) + shellPadding * 2;

    layoutChild(
      _DockPart.shellBackground,
      BoxConstraints.tight(Size(shellWidth, shellHeight)),
    );

    final shellX = (size.width - shellWidth) * ((pose.alignX + 1.0) / 2.0);
    final shellY = size.height - shellHeight;
    positionChild(_DockPart.shellBackground, Offset(shellX, shellY));

    final clusterX = shellX + shellPadding;
    final clusterY = shellY + (shellHeight - clusterSize.height) / 2.0;
    positionChild(_DockPart.versionCluster, Offset(clusterX, clusterY));

    // 启动按钮：从壳内右侧精准出发，带轻盈上浮弧线滑停到右下角
    final dockedBtnX = shellX + shellWidth - shellPadding - btnSize.width;
    final dockedBtnY = shellY + (shellHeight - btnSize.height) / 2.0;
    final splitBtnX = size.width - btnSize.width;
    final splitBtnY = size.height - btnSize.height;
    final arcLift = -_arcLiftHeight * math.sin(pose.splitT * math.pi);

    final btnX = lerpDouble(dockedBtnX, splitBtnX, pose.splitT)!;
    final btnY = lerpDouble(dockedBtnY, splitBtnY, pose.splitT)! + arcLift;
    positionChild(_DockPart.launchButton, Offset(btnX, btnY));
  }

  @override
  bool shouldRelayout(covariant _HomeDockLayoutDelegate oldDelegate) =>
      oldDelegate.pose.alignX != pose.alignX ||
      oldDelegate.pose.islandT != pose.islandT ||
      oldDelegate.pose.splitT != pose.splitT ||
      oldDelegate.shellPadding != shellPadding ||
      oldDelegate.dockedButtonGap != dockedButtonGap ||
      oldDelegate.splitMinGap != splitMinGap ||
      oldDelegate.islandMaxWidth != islandMaxWidth ||
      oldDelegate.dockedLaunchHeight != dockedLaunchHeight;
}

/// 位置策略：菜单显示在鼠标上方（上方放不下才翻到下方）
class _AboveMousePositionDelegate extends ContextMenuPositionDelegate {
  const _AboveMousePositionDelegate({this.gap = AppSpacing.tight});

  final double gap;

  @override
  ContextMenuPlacement place({
    required ContextMenuAnchor anchor,
    required Size panelSize,
    required Size overlaySize,
    required EdgeInsets safeArea,
    required bool isSubmenu,
  }) {
    final mouse = anchor.bounds.topLeft;
    final left = mouse.dx - panelSize.width / 2;
    var top = mouse.dy - panelSize.height - gap;
    if (top < safeArea.top) top = mouse.dy + gap;
    final offset = ContextMenuPositionDelegate.clampToSafeArea(
      offset: Offset(left, top),
      panelSize: panelSize,
      overlaySize: overlaySize,
      safeArea: safeArea,
    );
    return ContextMenuPlacement(
      offset: offset,
      growFrom: ContextMenuPositionDelegate.growAlignment(
        offset: offset,
        panelSize: panelSize,
        anchorPoint: mouse,
      ),
    );
  }
}
