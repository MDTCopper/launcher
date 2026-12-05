// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:io';
import 'dart:math' as math;

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_models.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/dialog/cloud_conflict_prompt.dart';
import 'package:copper_launcher/ui/pages/account/account_page.dart';
import 'package:copper_launcher/ui/pages/account/cloud_overview_page.dart';
import 'package:copper_launcher/ui/pages/account/friends_page.dart';
import 'package:copper_launcher/ui/pages/account/notifications_page.dart';
import 'package:copper_launcher/ui/pages/cloud/version_cloud_save_page.dart';
import 'package:copper_launcher/ui/pages/overview/launch.dart';
import 'package:copper_launcher/ui/pages/overview/version_select.dart';
import 'package:copper_launcher/ui/pages/overview/version_setting.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/shell/drawer/info_drawer.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/app_theme.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

/// 窗口尺寸预设（4 档）
enum PreviewViewportPreset {
  portrait('竖屏 360×720', Size(360, 720)),
  narrowDesktop('极窄桌面 360×450', Size(360, 450)),
  standard('标准 880×495', Size(880, 495)),
  widescreen('宽屏 1280×720', Size(1280, 720));

  const PreviewViewportPreset(this.label, this.size);
  final String label;
  final Size size;
}

/// 预览目标页面
enum PreviewPageKind {
  launch('主页'),
  versionSelect('版本选择'),
  versionSetting('版本设置'),
  cloudSave('云存档(状态切换)'),
  leftDrawer('左抽屉·账户'),
  rightDrawer('右抽屉·任务日志');

  const PreviewPageKind(this.label);
  final String label;
}

/// 云存档 5 个关键演示状态
enum PreviewCloudStatePreset {
  upToDate('已同步'),
  pendingUpload('待上传'),
  conflicted('双边冲突'),
  dormantIsolated('默认存档+快速开隔离'),
  noSlot('未关联');

  const PreviewCloudStatePreset(this.label);
  final String label;
}

/// 多窗口页面响应式预览实验室
///
/// 在隔离的虚拟窗口壳内渲染真实业务页面，支持切换窗口尺寸、明暗主题、
/// 桌面/移动平台模拟、缩放模式以及弹窗/通知快测。
class PageViewportPreview extends StatefulWidget {
  const PageViewportPreview({super.key});

  @override
  State<PageViewportPreview> createState() => _PageViewportPreviewState();
}

class _PageViewportPreviewState extends State<PageViewportPreview> {
  PreviewViewportPreset _viewport = PreviewViewportPreset.standard;
  PreviewPageKind _page = PreviewPageKind.launch;
  PreviewCloudStatePreset _cloudPreset = PreviewCloudStatePreset.upToDate;
  int _accountTab = 0;
  StageDirection _accountTabDirection = StageDirection.fromRight.scaled(0.75);

  void _selectAccountTab(int nextIndex) {
    if (_accountTab == nextIndex) return;
    final forward = nextIndex > _accountTab;
    setState(() {
      _accountTabDirection = StageDirection.horizontal(
        forward: forward,
      ).scaled(0.75);
      _accountTab = nextIndex;
    });
  }

  bool _isDark = true;
  bool _initializedThemeFromHost = false;
  bool _isWindows = true;
  bool _fitToCard = true;

  final ShellBottomNavController _bottomNavController =
      ShellBottomNavController();
  final PageTopBarController _topBarController = PageTopBarController();
  BuildContext? _previewInnerContext;

  @override
  void initState() {
    super.initState();
    _syncBottomNavState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedThemeFromHost) {
      _initializedThemeFromHost = true;
      _isDark = Theme.of(context).brightness == Brightness.dark;
    }
  }

  @override
  void dispose() {
    VersionCloudSaveContent.debugSeedOverride = null;
    _bottomNavController.dispose();
    _topBarController.dispose();
    super.dispose();
  }

  void _syncBottomNavState() {
    final size = _viewport.size;
    final isPortrait = size.width < 600;
    _bottomNavController.update(
      isPortrait
          ? const ShellBottomNavState(
              active: true,
              docked: false,
              dockSide: null,
              bottomReserve: 84,
              leftObstacle: 0,
              rightObstacle: 0,
            )
          : ShellBottomNavState.none,
    );
  }

  String _resolvePreviewRootPath() {
    try {
      return AppPaths.versions;
    } catch (_) {
      return Directory.systemTemp.path;
    }
  }

  Mindustry _syntheticVersion({bool isolation = true}) {
    final rootPath = _resolvePreviewRootPath();
    return Mindustry(
      id: 'preview-v160',
      tag: 'v8 Build 160.5 (示例)',
      release: 'v160.5',
      path: rootPath,
      jarPath: p.join(rootPath, 'mindustry-v160.5.jar'),
      launcher: LauncherType.mindustry,
      isBe: false,
      isolation: isolation,
      addTime: DateTime(2026, 10, 1),
      versionNumber: 8,
    );
  }

  Mindustry _resolveTargetVersion({bool forceNonIsolated = false}) {
    if (forceNonIsolated) {
      return _syntheticVersion(isolation: false);
    }
    try {
      final selected = config.versionOptions.selectedVersion;
      if (selected != null) return selected;
    } catch (_) {}
    return _syntheticVersion(isolation: true);
  }

  CloudSaveSlot _sampleCloudSlot({int revision = 12}) {
    final now = DateTime.now().subtract(const Duration(hours: 2));
    return CloudSaveSlot(
      id: 'preview-slot-1',
      name: 'DESKTOP · v160.5 · Mindustry v160 #a1b2c3d4',
      currentSnapshot: CloudSaveSnapshot(
        id: 'snap-$revision',
        slotId: 'preview-slot-1',
        revision: revision,
        createdAt: now,
        size: 12 * 1024 * 1024,
        source: const CloudSaveSource(deviceId: 'LAPTOP-DEV'),
        save: const CloudSaveDisplayInfo(
          mapName: '荒芜焦土',
          wave: 42,
          playtimeSeconds: 3600,
        ),
      ),
    );
  }

  CloudSyncOutcome _buildConflictOutcome() {
    final slot = _sampleCloudSlot(revision: 13);
    return CloudSyncOutcome(
      status: CloudSyncStatus.conflicted,
      local: CloudSyncSide(
        mapName: '荒芜焦土',
        wave: 42,
        savedAt: DateTime.now().subtract(const Duration(minutes: 15)),
        fileCount: 18,
        totalBytes: 12 * 1024 * 1024,
      ),
      slot: slot,
      remote: CloudSyncSide(
        revision: 13,
        deviceName: 'LAPTOP-DEV',
        mapName: '盐碱荒滩',
        wave: 55,
        createdAt: DateTime.now().subtract(const Duration(hours: 1)),
        totalBytes: 13 * 1024 * 1024,
      ),
      changedFiles: const ['saves/0.msav', 'saves/1.msav', 'settings.bin'],
      hasBaseline: true,
    );
  }

  void _applyCloudSeedForSelection() {
    if (_page != PreviewPageKind.cloudSave) {
      VersionCloudSaveContent.debugSeedOverride = null;
      return;
    }
    const quota = CloudSaveQuota(
      usedBytes: 42 * 1024 * 1024,
      limitBytes: 200 * 1024 * 1024,
      slotsUsed: 3,
      slotsLimit: 20,
    );
    const estimate = CloudUploadEstimate(
      bytes: 12 * 1024 * 1024,
      fileCount: 18,
      modCount: 3,
    );
    switch (_cloudPreset) {
      case PreviewCloudStatePreset.upToDate:
        final slot = _sampleCloudSlot(revision: 12);
        VersionCloudSaveContent.debugSeedOverride = VersionCloudSavePreviewSeed(
          slot: slot,
          quota: quota,
          estimate: estimate,
          syncOutcome: CloudSyncOutcome(
            status: CloudSyncStatus.upToDate,
            local: const CloudSyncSide(
              fileCount: 10,
              totalBytes: 12 * 1024 * 1024,
            ),
            slot: slot,
            remote: CloudSyncSide(
              revision: 12,
              deviceName: 'LAPTOP-DEV',
              createdAt: DateTime.now().subtract(const Duration(hours: 1)),
            ),
          ),
        );
      case PreviewCloudStatePreset.pendingUpload:
        final slot = _sampleCloudSlot(revision: 12);
        VersionCloudSaveContent.debugSeedOverride = VersionCloudSavePreviewSeed(
          slot: slot,
          quota: quota,
          estimate: estimate,
          syncOutcome: CloudSyncOutcome(
            status: CloudSyncStatus.pendingUpload,
            local: CloudSyncSide(
              mapName: '盐碱荒滩',
              wave: 55,
              savedAt: DateTime.now().subtract(const Duration(minutes: 10)),
              fileCount: 18,
              totalBytes: 12 * 1024 * 1024,
            ),
            slot: slot,
            remote: CloudSyncSide(
              revision: 12,
              createdAt: DateTime.now().subtract(const Duration(hours: 3)),
            ),
            changedFiles: const ['saves/0.msav', 'settings.bin'],
            hasBaseline: true,
          ),
        );
      case PreviewCloudStatePreset.conflicted:
        final outcome = _buildConflictOutcome();
        VersionCloudSaveContent.debugSeedOverride = VersionCloudSavePreviewSeed(
          slot: outcome.slot,
          quota: quota,
          estimate: estimate,
          syncOutcome: outcome,
        );
      case PreviewCloudStatePreset.dormantIsolated:
        VersionCloudSaveContent.debugSeedOverride =
            const VersionCloudSavePreviewSeed(
              quota: quota,
              estimate: estimate,
              sharedDefaultCount: 2,
              dormantIsolatedSlot: CloudSyncState(
                slotId: 'slot-iso',
                boundTag: 'v8 Build 160.5',
                profileKind: 'instance',
              ),
            );
      case PreviewCloudStatePreset.noSlot:
        VersionCloudSaveContent.debugSeedOverride =
            const VersionCloudSavePreviewSeed(quota: quota, estimate: estimate);
    }
  }

  void _selectViewport(PreviewViewportPreset preset) {
    if (_viewport == preset) return;
    setState(() {
      _viewport = preset;
      _syncBottomNavState();
    });
  }

  void _selectPage(PreviewPageKind page) {
    if (_page == page) return;
    setState(() {
      _page = page;
      _applyCloudSeedForSelection();
    });
  }

  void _selectCloudPreset(PreviewCloudStatePreset preset) {
    setState(() {
      _cloudPreset = preset;
      _applyCloudSeedForSelection();
    });
  }

  double? _currentDrawerWidth() {
    final w = _viewport.size.width;
    return switch (_page) {
      PreviewPageKind.leftDrawer =>
        w < 420 ? w : (w * 0.36).clamp(360.0, 620.0).toDouble(),
      PreviewPageKind.rightDrawer =>
        w < 420 ? w : (w * 0.42).clamp(360.0, 620.0).toDouble(),
      _ => null,
    };
  }

  BuildContext get _dialogTargetContext => _previewInnerContext ?? context;

  Future<void> _openDangerDialog() async {
    await CuDialog.show(
      _dialogTargetContext,
      kind: CuDialogKind.warning,
      title: '危险操作确认（预览测试）',
      message: '此操作将清理所选版本的本地缓存与临时快照，是否继续？',
      actions: const [
        CuDialogAction<dynamic>(label: '取消', style: CuDialogActionStyle.secondary),
        CuDialogAction<dynamic>(
          label: '确认清理',
          icon: Icons.delete_outline,
          style: CuDialogActionStyle.danger,
        ),
      ],
    );
  }

  Future<void> _openFormDialog() async {
    final controller = TextEditingController(text: 'v8 Build 160.5');
    await CuDialog.show(
      _dialogTargetContext,
      kind: CuDialogKind.content,
      title: '新建版本标签（表单预览）',
      icon: Icons.edit_outlined,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CuTextField(
            controller: controller,
            label: '版本名称',
            hint: '输入要预览的版本标签',
          ),
        ],
      ),
      actions: const [
        CuDialogAction<dynamic>(label: '取消'),
        CuDialogAction<dynamic>(
          label: '保存',
          icon: Icons.check,
          style: CuDialogActionStyle.primary,
        ),
      ],
    );
    controller.dispose();
  }

  Future<void> _openConflictDialog() async {
    await showCloudConflictPrompt(
      context: _dialogTargetContext,
      outcome: _buildConflictOutcome(),
      versionTag: 'v8 Build 160.5',
    );
  }

  void _triggerToast() {
    showToast(
      text: '已同步云端快照（${_viewport.size.width.toInt()}×${_viewport.size.height.toInt()}）',
      icon: Icons.check_circle_outline,
      tone: CuNoticeTone.success,
      context: _dialogTargetContext,
    );
  }

  void _triggerFeedbackNotice() {
    showFeedbackNotice(
      title: '发现新版本资源包',
      content: '点击右侧动作按钮可直接定位到更新队列。',
      tone: CuNoticeTone.info,
      icon: Icons.system_update_alt_rounded,
      action: CuNoticeAction(
        label: '查看详情',
        onTap: () => showToast(
          text: '已触发通知动作回调',
          icon: Icons.bolt,
          context: _dialogTargetContext,
        ),
      ),
      context: _dialogTargetContext,
    );
  }

  Widget _buildControlsBar(BuildContext context) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.related,
      children: [
        // 1. 窗口尺寸预设（CuSegment 需要有界宽度，窄屏时以足够宽度的横向滚动容器防格内溢出）
        LayoutBuilder(
          builder: (context, constraints) {
            const minSegmentWidth = 640.0;
            final segment = CuSegment(
              key: const ValueKey('preview-viewport-segment'),
              options: [for (final p in PreviewViewportPreset.values) p.label],
              value: _viewport.index,
              onChanged: (i) =>
                  _selectViewport(PreviewViewportPreset.values[i]),
            );
            if (constraints.maxWidth >= minSegmentWidth) {
              return segment;
            }
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(width: minSegmentWidth, child: segment),
            );
          },
        ),
        // 2. 主题 / 平台 / 缩放模式
        LayoutBuilder(
          builder: (context, constraints) {
            final maxW = constraints.maxWidth;
            final showIcons = maxW >= 440;
            final platformWidth = math.min(maxW, showIcons ? 400.0 : 220.0);
            final zoomWidth = math.min(maxW, showIcons ? 340.0 : 200.0);
            return Wrap(
              spacing: AppSpacing.group,
              runSpacing: AppSpacing.related,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.tight,
                  children: [
                    Text(
                      '暗色',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.itemSecondary,
                      ),
                    ),
                    CuSwitch(
                      key: const ValueKey('preview-theme-switch'),
                      value: _isDark,
                      onChanged: (v) => setState(() => _isDark = v),
                    ),
                  ],
                ),
                SizedBox(
                  width: platformWidth,
                  child: CuSegment(
                    key: const ValueKey('preview-platform-segment'),
                    options: showIcons
                        ? const ['Windows 桌面', 'Android 移动']
                        : const ['Windows', 'Android'],
                    icons: showIcons
                        ? const [
                            Icons.desktop_windows_outlined,
                            Icons.phone_android,
                          ]
                        : null,
                    value: _isWindows ? 0 : 1,
                    onChanged: (i) => setState(() => _isWindows = i == 0),
                  ),
                ),
                SizedBox(
                  width: zoomWidth,
                  child: CuSegment(
                    key: const ValueKey('preview-zoom-segment'),
                    options: showIcons
                        ? const ['自适应缩放', '1:1 原尺寸']
                        : const ['自适应', '1:1'],
                    icons: showIcons
                        ? const [
                            Icons.fit_screen_outlined,
                            Icons.zoom_in_outlined,
                          ]
                        : null,
                    value: _fitToCard ? 0 : 1,
                    onChanged: (i) => setState(() => _fitToCard = i == 0),
                  ),
                ),
              ],
            );
          },
        ),
        // 3. 页面切换（CuChip 行）
        Wrap(
          spacing: AppSpacing.tight,
          runSpacing: AppSpacing.tight,
          children: [
            for (final kind in PreviewPageKind.values)
              CuChip(
                key: ValueKey('preview-page-${kind.name}'),
                label: kind.label,
                selected: _page == kind,
                onTap: () => _selectPage(kind),
              ),
          ],
        ),
        // 4. 云存档 5 态子切换条
        if (_page == PreviewPageKind.cloudSave)
          Container(
            padding: const EdgeInsets.all(AppSpacing.related),
            decoration: BoxDecoration(
              color: colors.cardBackground,
              borderRadius: BorderRadius.circular(AppRadius.item),
              border: Border.all(color: colors.border),
            ),
            child: Wrap(
              spacing: AppSpacing.tight,
              runSpacing: AppSpacing.tight,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '云存档状态：',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.itemSecondary,
                  ),
                ),
                for (final preset in PreviewCloudStatePreset.values)
                  CuChip(
                    key: ValueKey('preview-cloud-${preset.name}'),
                    label: preset.label,
                    selected: _cloudPreset == preset,
                    onTap: () => _selectCloudPreset(preset),
                  ),
              ],
            ),
          ),
        // 5. 新弹窗 & 新通知快测条
        Wrap(
          spacing: AppSpacing.tight,
          runSpacing: AppSpacing.tight,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '弹窗与通知快测：',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.itemSecondary,
              ),
            ),
            CuButton(
              key: const ValueKey('preview-btn-danger-dialog'),
              label: '危险确认',
              icon: Icons.warning_amber_rounded,
              kind: CuButtonKind.plain,
              danger: true,
              onTap: _openDangerDialog,
            ),
            CuButton(
              key: const ValueKey('preview-btn-form-dialog'),
              label: '表单输入',
              icon: Icons.edit_note_rounded,
              kind: CuButtonKind.plain,
              onTap: _openFormDialog,
            ),
            CuButton(
              key: const ValueKey('preview-btn-conflict-dialog'),
              label: '云冲突对比',
              icon: Icons.compare_arrows_rounded,
              kind: CuButtonKind.plain,
              onTap: _openConflictDialog,
            ),
            CuButton(
              key: const ValueKey('preview-btn-toast'),
              label: '轻提示',
              icon: Icons.chat_bubble_outline,
              kind: CuButtonKind.quiet,
              onTap: _triggerToast,
            ),
            CuButton(
              key: const ValueKey('preview-btn-notice'),
              label: '壳层通知',
              icon: Icons.notifications_active_outlined,
              kind: CuButtonKind.quiet,
              onTap: _triggerFeedbackNotice,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPreviewPageContent(BuildContext innerContext) {
    final previewColors = AppColors.of(innerContext);
    final previewTheme = Theme.of(innerContext);
    final w = _viewport.size.width;

    switch (_page) {
      case PreviewPageKind.launch:
        return const LaunchPage();
      case PreviewPageKind.versionSelect:
        return const VersionSelectPage();
      case PreviewPageKind.versionSetting:
        return const VersionSettingPage();
      case PreviewPageKind.cloudSave:
        final version = _resolveTargetVersion(
          forceNonIsolated:
              _cloudPreset == PreviewCloudStatePreset.dormantIsolated,
        );
        return CuSingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.block),
          child: KeyedSubtree(
            key: ValueKey('cloud-preview-${_cloudPreset.name}'),
            child: VersionCloudSaveContent(
              version: version,
              animate: false,
              live: true,
            ),
          ),
        );
      case PreviewPageKind.leftDrawer:
        final isNarrow = w < 420;
        final drawerWidth =
            isNarrow ? w : (w * 0.36).clamp(360.0, 620.0).toDouble();
        final showIcons = drawerWidth >= 460;
        return Stack(
          fit: StackFit.expand,
          children: [
            Container(color: Colors.black.withValues(alpha: 0.38)),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: drawerWidth,
                decoration: BoxDecoration(
                  color: previewColors.pageBackground,
                  border: drawerWidth < w
                      ? Border(right: BorderSide(color: previewColors.border))
                      : null,
                ),
                child: CuSingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.group,
                    AppSpacing.group,
                    AppSpacing.group,
                    AppSpacing.section,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        spacing: AppSpacing.tight,
                        children: [
                          if (isNarrow)
                            CuIconButton(
                              icon: Icons.arrow_back,
                              hint: '关闭抽屉 / 返回',
                              onTap: () {},
                            ),
                          Expanded(
                            child: Text(
                              '账户与社区',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: previewTheme.textTheme.titleMedium
                                  ?.copyWith(
                                    color: previewColors.itemPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.group),
                      CuSegment(
                        key: const ValueKey('preview-left-drawer-nav'),
                        options: const ['账户', '好友', '云存档', '通知'],
                        icons: showIcons
                            ? const [
                                Icons.person_outline,
                                Icons.people_outline,
                                Icons.cloud_outlined,
                                Icons.notifications_none,
                              ]
                            : null,
                        value: _accountTab,
                        onChanged: _selectAccountTab,
                      ),
                      const SizedBox(height: AppSpacing.section),
                      SectionStage.section(
                        stageId: _accountTab,
                        direction: _accountTabDirection,
                        clipContent: true,
                        child: StageItem(
                          key: ValueKey('preview-account-tab-$_accountTab'),
                          slot: 0,
                          transitionBuilder: StageTransitions.depthSlide(
                            distance: 20,
                          ),
                          child: switch (_accountTab) {
                            0 => const AccountPage(embeddedInDrawer: true),
                            1 => FriendsPage(
                              embeddedInDrawer: true,
                              onGoToAccount: () => _selectAccountTab(0),
                            ),
                            2 => const CloudOverviewPage(
                              embeddedInDrawer: true,
                            ),
                            _ => const NotificationsPage(
                              embeddedInDrawer: true,
                            ),
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      case PreviewPageKind.rightDrawer:
        final drawerWidth =
            w < 420 ? w : (w * 0.42).clamp(360.0, 620.0).toDouble();
        return Stack(
          fit: StackFit.expand,
          children: [
            Container(color: Colors.black.withValues(alpha: 0.38)),
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                width: drawerWidth,
                decoration: BoxDecoration(
                  color: previewColors.pageBackground,
                  border: drawerWidth < w
                      ? Border(left: BorderSide(color: previewColors.border))
                      : null,
                ),
                child: const InfoList(),
              ),
            ),
          ],
        );
    }
  }

  Widget _buildVirtualWindow() {
    final targetSize = _viewport.size;
    final brightness = _isDark ? Brightness.dark : Brightness.light;
    final platform =
        _isWindows ? TargetPlatform.windows : TargetPlatform.android;
    ThemeColor themeColor = ThemeColor.copper;
    try {
      themeColor = config.setting.personalizationOptions.themeColor;
    } catch (_) {}
    final previewTheme = buildTheme(
      brightness,
      themeColor,
    ).copyWith(platform: platform);
    final previewColors = previewTheme.extension<AppColors>()!;

    final versionArg = _resolveTargetVersion();

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        size: targetSize,
        padding: EdgeInsets.zero,
        viewPadding: EdgeInsets.zero,
        viewInsets: EdgeInsets.zero,
      ),
      child: Theme(
        data: previewTheme,
        child: ShellBottomNavScope(
          controller: _bottomNavController,
          child: ClipRect(
            child: Navigator(
              key: ValueKey('preview-nav-${_page.name}'),
              onGenerateRoute: (settings) {
                if (settings.name == '/' || settings.name == null) {
                  return MaterialPageRoute<void>(
                    settings: RouteSettings(
                      name: '/${_page.name}',
                      arguments: versionArg,
                    ),
                    builder: (routeContext) => PageTopBarScope(
                      controller: _topBarController,
                      child: Builder(
                        builder: (innerContext) {
                          _previewInnerContext = innerContext;
                          return Scaffold(
                            backgroundColor: previewColors.pageBackground,
                            body: _buildPreviewPageContent(innerContext),
                          );
                        },
                      ),
                    ),
                  );
                }
                return MaterialPageRoute<void>(
                  settings: settings,
                  builder: (subContext) => Scaffold(
                    backgroundColor: previewColors.pageBackground,
                    body: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        spacing: AppSpacing.group,
                        children: [
                          Text(
                            '虚拟窗口拦截到路由跳转：${settings.name}',
                            style: TextStyle(color: previewColors.itemPrimary),
                          ),
                          CuButton(
                            label: '返回预览页',
                            icon: Icons.arrow_back,
                            onTap: () => Navigator.of(subContext).pop(),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDeviceFrame(BuildContext context) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    final targetSize = _viewport.size;
    final drawerWidth = _currentDrawerWidth();

    return LayoutBuilder(
      builder: (context, constraints) {
        const framePadding = 12.0;
        final innerMaxWidth = math.max(
          120.0,
          constraints.maxWidth - framePadding * 2,
        );
        final scale = _fitToCard
            ? math.min(1.0, innerMaxWidth / targetSize.width)
            : 1.0;
        final scalePct = (scale * 100).round();
        final platformLabel = _isWindows ? 'Windows' : 'Android';
        final themeLabel = _isDark ? 'Dark' : 'Light';
        final statusText = [
          '${targetSize.width.toInt()} × ${targetSize.height.toInt()}',
          platformLabel,
          themeLabel,
          '$scalePct%',
          if (drawerWidth != null) '抽屉宽 ${drawerWidth.round()}px',
        ].join(' · ');

        final virtualWindow = SizedBox(
          width: targetSize.width,
          height: targetSize.height,
          child: _buildVirtualWindow(),
        );

        final Widget viewportBody;
        if (_fitToCard) {
          viewportBody = Center(
            child: SizedBox(
              width: targetSize.width * scale,
              height: targetSize.height * scale,
              child: FittedBox(
                fit: BoxFit.contain,
                alignment: Alignment.topCenter,
                child: virtualWindow,
              ),
            ),
          );
        } else {
          final maxBoxHeight = math.min(targetSize.height, 680.0);
          viewportBody = SizedBox(
            width: innerMaxWidth,
            height: maxBoxHeight,
            child: Scrollbar(
              child: SingleChildScrollView(
                scrollDirection: Axis.vertical,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: virtualWindow,
                ),
              ),
            ),
          );
        }

        return Container(
          decoration: BoxDecoration(
            color: colors.pageBackground,
            borderRadius: BorderRadius.circular(AppRadius.panel),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 虚拟窗口标题栏
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.group,
                  vertical: AppSpacing.related,
                ),
                decoration: BoxDecoration(
                  color: colors.cardBackground,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(11),
                  ),
                  border: Border(bottom: BorderSide(color: colors.border)),
                ),
                child: Row(
                  spacing: AppSpacing.related,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 6,
                      children: [
                        _dot(const Color(0xFFE06C75)),
                        _dot(const Color(0xFFE5C07B)),
                        _dot(const Color(0xFF98C379)),
                      ],
                    ),
                    Expanded(
                      child: Text(
                        statusText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.itemSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    CuBadge(
                      label: _page.label,
                      tone: CuBadgeTone.accent,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(framePadding),
                child: viewportBody,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _dot(Color color) => Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.group,
      children: [
        _buildControlsBar(context),
        _buildDeviceFrame(context),
      ],
    );
  }
}
