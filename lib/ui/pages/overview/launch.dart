import 'dart:async';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/game_instance.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_bottom_sheet_menu.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/feature/images.dart';
import 'package:copper_launcher/ui/pages/overview/home_board.dart';
import 'package:copper_launcher/ui/pages/overview/home_drifting_grid.dart';
import 'package:copper_launcher/ui/pages/overview/home_launch_dock.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:flutter/material.dart';

/// 主页：漂移网格画布 + 模数栅格看板 + 可切换样式的底部启动区
class LaunchPage extends StatefulWidget {
  const LaunchPage({super.key});

  @override
  State<StatefulWidget> createState() => _LaunchPageState();
}

class _LaunchPageState extends State<LaunchPage> {
  /// 为右上角悬浮工具栏预留的右侧空白，防止看板卡片与之重合
  static const _boardRightReserve = 200.0;

  /// 为底部启动区预留的底部空间
  static const _boardBottomReserve = 88.0;
  static const _defaultDockHeight = 72.0;

  final GlobalKey _desktopDockKey = GlobalKey();
  double _ownedToastReserve = 0;
  double _ownedNoticeReserve = 0;
  bool _avoidanceSyncScheduled = false;

  late HomeDockStyle _dockStyle;
  late List<HomeBoardCardId> _enabledBoardCards;

  /// 选中版本来源：config 持有单一事实
  Mindustry? get _selectedVersion => config.versionOptions.selectedVersion;

  bool get _hasAnyVersion => config.versionOptions.versionFolds.any(
    (fold) => fold.versions.isNotEmpty,
  );

  @override
  void initState() {
    super.initState();
    _dockStyle = HomeDockStyle.fromStorageKey(
      config.setting.personalizationOptions.homeDockStyle,
    );
    _enabledBoardCards = _readBoardCards();
    HomeDriftingGrid.syncFromConfig();
  }

  @override
  void dispose() {
    final toastOwned = _ownedToastReserve;
    final noticeOwned = _ownedNoticeReserve;
    _ownedToastReserve = 0;
    _ownedNoticeReserve = 0;
    if (toastOwned > 0 || noticeOwned > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (toastOwned > 0 &&
            ToastManager.extraBottomReserve.value == toastOwned) {
          ToastManager.extraBottomReserve.value = 0;
        }
        if (noticeOwned > 0 &&
            NotificationManager.extraBottomReserve.value == noticeOwned) {
          NotificationManager.extraBottomReserve.value = 0;
        }
      });
    }
    super.dispose();
  }

  void _scheduleOverlayAvoidanceSync({
    required bool isPortrait,
    required bool isCurrent,
  }) {
    if (_avoidanceSyncScheduled) return;
    _avoidanceSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _avoidanceSyncScheduled = false;
      if (!mounted) return;
      _syncOverlayAvoidance(isPortrait: isPortrait, isCurrent: isCurrent);
    });
  }

  void _syncOverlayAvoidance({
    required bool isPortrait,
    required bool isCurrent,
  }) {
    final shouldAvoid = isCurrent && !isPortrait;
    var dockReserve = 0.0;
    if (shouldAvoid) {
      final renderBox =
          _desktopDockKey.currentContext?.findRenderObject() as RenderBox?;
      final dockHeight = (renderBox != null && renderBox.hasSize)
          ? renderBox.size.height
          : _defaultDockHeight;
      dockReserve = dockHeight + AppSpacing.related;
    }

    final targetToast =
        (shouldAvoid && _dockStyle == HomeDockStyle.island) ? dockReserve : 0.0;
    final targetNotice =
        (shouldAvoid &&
            (_dockStyle == HomeDockStyle.cornerPod ||
                _dockStyle == HomeDockStyle.splitAnchors))
        ? dockReserve
        : 0.0;

    if (targetToast > 0) {
      _ownedToastReserve = targetToast;
      if (ToastManager.extraBottomReserve.value != targetToast) {
        ToastManager.extraBottomReserve.value = targetToast;
      }
    } else if (_ownedToastReserve > 0) {
      if (ToastManager.extraBottomReserve.value == _ownedToastReserve) {
        ToastManager.extraBottomReserve.value = 0;
      }
      _ownedToastReserve = 0;
    }

    if (targetNotice > 0) {
      _ownedNoticeReserve = targetNotice;
      if (NotificationManager.extraBottomReserve.value != targetNotice) {
        NotificationManager.extraBottomReserve.value = targetNotice;
      }
    } else if (_ownedNoticeReserve > 0) {
      if (NotificationManager.extraBottomReserve.value == _ownedNoticeReserve) {
        NotificationManager.extraBottomReserve.value = 0;
      }
      _ownedNoticeReserve = 0;
    }
  }

  List<HomeBoardCardId> _readBoardCards() {
    final parsed = <HomeBoardCardId>[];
    for (final key in config.setting.personalizationOptions.homeBoardCards) {
      final id = HomeBoardCardId.fromStorageKey(key);
      if (id != null && !parsed.contains(id)) parsed.add(id);
    }
    return parsed;
  }

  void _setDockStyle(HomeDockStyle next) {
    if (_dockStyle == next) return;
    setState(() => _dockStyle = next);
    config.setting.personalizationOptions.homeDockStyle = next.storageKey;
    config.save();
  }

  void _toggleBoardCard(HomeBoardCardId id) {
    final next = List<HomeBoardCardId>.of(_enabledBoardCards);
    if (next.contains(id)) {
      next.remove(id);
    } else {
      // 按枚举定义顺序插入，保证栅格排列顺序稳定
      next.add(id);
      next.sort((a, b) => a.index.compareTo(b.index));
    }
    setState(() => _enabledBoardCards = next);
    config.setting.personalizationOptions.homeBoardCards = next
        .map((item) => item.storageKey)
        .toList();
    config.save();
  }

  void _toggleGrid() {
    HomeDriftingGrid.setEnabled(!HomeDriftingGrid.enabledNotifier.value);
  }

  /// 最近游玩过的其他版本（不含当前选中），按最近启动时间倒序，最多 5 个
  List<Mindustry> _recentVersions() {
    final versions = config.versionOptions.versionFolds
        .expand((fold) => fold.versions)
        .where(
          (version) =>
              version.id != _selectedVersion?.id &&
              version.lastLaunchTime != null,
        )
        .toList();
    versions.sort((a, b) => b.lastLaunchTime!.compareTo(a.lastLaunchTime!));
    return versions.take(5).toList();
  }

  void _selectVersion(Mindustry version) {
    config.versionOptions.selectedVersion = version;
    config.save();
  }

  void _openVersionSelect() {
    Navigator.pushNamed(context, '/version_select');
  }

  void _openVersionSetting() {
    final version = _selectedVersion;
    if (version == null) return;
    Navigator.pushNamed(
      context,
      '/version_setting',
      arguments: {'version': version},
    );
  }

  void _launchSelectedVersion() {
    final version = _selectedVersion;
    if (version == null) return;
    GameInstance.launch(version);
  }

  List<ContextMenuEntry> _buildRecentVersionMenu() {
    final recent = _recentVersions();
    return [
      const ContextMenuHeader('选择版本'),
      if (recent.isEmpty)
        const ContextMenuAction(label: '暂无最近游玩的其他版本', enabled: false)
      else
        for (final version in recent)
          ContextMenuAction(
            leading: Image.asset(
              version.launcher == LauncherType.copper
                  ? Images.copper
                  : Images.mindustry,
              fit: BoxFit.fill,
            ),
            label: version.tag,
            onSelected: () => _selectVersion(version),
          ),
    ];
  }

  void _showDockStyleMenu(BuildContext buttonContext) {
    _showMenuBelow(buttonContext, [
      const ContextMenuHeader('启动区布局'),
      for (final style in HomeDockStyle.values)
        ContextMenuAction(
          icon: style.icon,
          label: style.label,
          checked: _dockStyle == style,
          onSelected: () => _setDockStyle(style),
        ),
    ]);
  }

  void _showBoardMenu(BuildContext buttonContext) {
    _showMenuBelow(buttonContext, [
      const ContextMenuHeader('主页看板卡片'),
      for (final card in HomeBoardCardId.values)
        ContextMenuAction(
          icon: card.icon,
          label: card.label,
          checked: _enabledBoardCards.contains(card),
          onSelected: () => _toggleBoardCard(card),
        ),
    ]);
  }

  void _showBackgroundMenu(BuildContext buttonContext) {
    _showMenuBelow(buttonContext, [
      const ContextMenuHeader('主页背景'),
      ContextMenuAction(
        icon: Icons.grid_4x4_rounded,
        label: '动态漂移网格',
        checked: HomeDriftingGrid.enabledNotifier.value,
        onSelected: _toggleGrid,
      ),
      const ContextMenuDivider(),
      const ContextMenuAction(
        icon: Icons.image_outlined,
        label: '自定义图片背景（即将支持）',
        enabled: false,
      ),
    ]);
  }

  /// 二级菜单：窄屏走底部菜单，桌面宽屏仍走锚点菜单
  void _showMenuBelow(
    BuildContext buttonContext,
    List<ContextMenuEntry> entries,
  ) {
    if (AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(buttonContext))) {
      unawaited(
        CuBottomSheetMenu.showFromContextEntries(
          buttonContext,
          entries: entries,
        ),
      );
      return;
    }
    ContextMenu.showBelow(context: buttonContext, entries: entries);
  }

  @override
  Widget build(BuildContext context) {
    final isPortrait = AppBreakpoints.isPortraitLayout(
      MediaQuery.sizeOf(context),
    );
    final isCurrent = ModalRoute.isCurrentOf(context) ?? true;
    _scheduleOverlayAvoidanceSync(isPortrait: isPortrait, isCurrent: isCurrent);

    return Padding(
      padding: EdgeInsets.all(
        isPortrait ? AppSpacing.group : AppSpacing.section,
      ),
      child: ValueListenableBuilder<Mindustry?>(
        valueListenable: config.versionOptions.selectedVersionNotifier,
        builder: (context, selectedVersion, _) {
          if (isPortrait) return _buildPortraitLayout(selectedVersion);
          return Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                right: _boardRightReserve,
                bottom: _boardBottomReserve,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: CuSingleChildScrollView(
                    clipBehavior: Clip.none,
                    showScrollbar: false,
                    fadeMask: false,
                    child: HomeBoard(
                      enabledCards: _enabledBoardCards,
                      selectedVersion: selectedVersion,
                      recentVersions: _recentVersions(),
                      onSelectVersion: _selectVersion,
                      onOpenVersionSelect: _openVersionSelect,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                child: StageItem(
                  slot: 1,
                  offset: const Offset(0, -0.10),
                  exitOffset: const Offset(0, -0.14),
                  child: _buildCornerToolbar(),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: StageItem(
                  slot: 0,
                  offset: const Offset(0, 0.16),
                  exitOffset: const Offset(0, 0.20),
                  scale: 0.98,
                  child: HomeLaunchDock(
                    key: _desktopDockKey,
                    style: _dockStyle,
                    selectedVersion: selectedVersion,
                    hasAnyVersion: _hasAnyVersion,
                    recentVersionMenuBuilder: (_) => _buildRecentVersionMenu(),
                    onSelectVersionTap: _openVersionSelect,
                    onVersionSettingTap: _openVersionSetting,
                    onLaunchTap: _launchSelectedVersion,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// 竖屏：标题行 + 铺满宽度的两列看板 + 底部通栏紧凑启动舱
  Widget _buildPortraitLayout(Mindustry? selectedVersion) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '画布看板',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelMedium?.copyWith(color: colors.itemHint),
              ),
            ),
            _buildCompactToolbar(),
          ],
        ),
        const SizedBox(height: AppSpacing.related),
        Expanded(
          child: CuSingleChildScrollView(
            clipBehavior: Clip.none,
            showScrollbar: false,
            fadeMask: false,
            child: HomeBoard(
              enabledCards: _enabledBoardCards,
              selectedVersion: selectedVersion,
              recentVersions: _recentVersions(),
              onSelectVersion: _selectVersion,
              onOpenVersionSelect: _openVersionSelect,
              fixedColumns: 2,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.group),
        ShellBottomNavAvoidance(
          child: StageItem(
            slot: 0,
            offset: const Offset(0, 0.16),
            exitOffset: const Offset(0, 0.20),
            scale: 0.98,
            child: HomeLaunchDock(
              style: _dockStyle,
              compact: true,
              selectedVersion: selectedVersion,
              hasAnyVersion: _hasAnyVersion,
              recentVersionMenuBuilder: (_) => _buildRecentVersionMenu(),
              onSelectVersionTap: _openVersionSelect,
              onVersionSettingTap: _openVersionSetting,
              onLaunchTap: _launchSelectedVersion,
            ),
          ),
        ),
      ],
    );
  }

  /// 竖屏轻量工具栏：折进标题行右侧，不再绝对定位盖住看板
  Widget _buildCompactToolbar() {
    return CuFrostedPanel(
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.itemShape,
      blur: AppBlur.subtle,
      padding: const EdgeInsets.all(AppSpacing.tight),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Builder(
            builder: (buttonContext) => _buildToolChip(
              icon: Icons.dashboard_customize_outlined,
              label: '看板',
              onTap: () => _showBoardMenu(buttonContext),
            ),
          ),
          _buildToolbarDivider(),
          Builder(
            builder: (buttonContext) => _buildToolChip(
              icon: Icons.wallpaper_outlined,
              label: '背景',
              onTap: () => _showBackgroundMenu(buttonContext),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCornerToolbar() {
    return CuFrostedPanel(
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.itemShape,
      blur: AppBlur.subtle,
      padding: const EdgeInsets.all(AppSpacing.tight),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Builder(
            builder: (buttonContext) => _buildToolChip(
              icon: Icons.dashboard_customize_outlined,
              label: '看板',
              onTap: () => _showBoardMenu(buttonContext),
            ),
          ),
          _buildToolbarDivider(),
          Builder(
            builder: (buttonContext) => _buildToolChip(
              icon: Icons.view_carousel_outlined,
              label: '布局',
              onTap: () => _showDockStyleMenu(buttonContext),
            ),
          ),
          _buildToolbarDivider(),
          Builder(
            builder: (buttonContext) => _buildToolChip(
              icon: Icons.wallpaper_outlined,
              label: '背景',
              onTap: () => _showBackgroundMenu(buttonContext),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbarDivider() {
    final colors = AppColors.of(context);
    return Container(
      width: AppBorderWidth.hairline,
      height: AppSpacing.group,
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.inline),
      color: colors.border,
    );
  }

  Widget _buildToolChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return CuPressable(
      onTap: onTap,
      borderRadius: AppRadius.controlShape,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.related,
        vertical: AppSpacing.tight,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.tight,
        children: [
          Icon(icon, size: AppIconSize.inline, color: colors.itemSecondary),
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
          ),
        ],
      ),
    );
  }
}
