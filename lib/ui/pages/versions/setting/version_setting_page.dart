/// 版本设置页壳：身份卡 + 分项切换 + 滚动/路由
library;

import 'dart:async';

import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/data_index/data_index_client.dart';
import 'package:copper_launcher/domain/android_local_game_import.dart';
import 'package:copper_launcher/domain/angle_library.dart';
import 'package:copper_launcher/domain/bridge_launch_params.dart';
import 'package:copper_launcher/domain/bridge_runtime_options.dart';
import 'package:copper_launcher/domain/jre_library.dart';
import 'package:copper_launcher/domain/wrapper_launcher.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/cloud/game_version_fill.dart';
import 'package:copper_launcher/domain/desktop_shortcut.dart';
import 'package:copper_launcher/domain/bridge_library.dart';
import 'package:copper_launcher/domain/loader_library.dart';
import 'package:copper_launcher/domain/wrapper_library.dart';
import 'package:copper_launcher/domain/local_save_import.dart';
import 'package:copper_launcher/domain/mindustry_body.dart';
import 'package:copper_launcher/domain/mindustry_launcher.dart';
import 'package:copper_launcher/domain/mod_directory_cache.dart';
import 'package:copper_launcher/domain/mod_install.dart';
import 'package:copper_launcher/domain/shortcut_launch.dart';
import 'package:copper_launcher/domain/steam_version.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/loader_download_task.dart';
import 'package:copper_launcher/domain/tasks/mod_update_task.dart';
import 'package:copper_launcher/domain/update/mod_update.dart';
import 'package:copper_launcher/domain/update/update_models.dart';
import 'package:copper_launcher/domain/version_body_converter.dart';
import 'package:copper_launcher/domain/update/version_conversion_lock.dart';
import 'package:copper_launcher/ui/pages/versions/convert/version_convert_page.dart';
import 'package:copper_launcher/domain/version_icon.dart';
import 'package:copper_launcher/ui/dialog/version_variant_dialog.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_entry_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_checkbox.dart';
import 'package:copper_launcher/ui/components/collection/cu_collection_view.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_help_link_button.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_expand.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_tab_bar.dart';
import 'package:copper_launcher/ui/components/version/memory_usage.dart';
import 'package:copper_launcher/ui/components/core/cu_slider.dart';
import 'package:copper_launcher/ui/components/core/cu_menu.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/input/tag_input_dialog.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_bottom_sheet_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/tile/navigation_tile.dart';
import 'package:copper_launcher/ui/components/version/version_row.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/components/version/version_section_header.dart';
import 'package:copper_launcher/ui/dialog/custom_animated_dialog.dart';
import 'package:copper_launcher/ui/dialog/game_log_dialog.dart';
import 'package:copper_launcher/ui/dialog/loader_picker_dialog.dart';
import 'package:copper_launcher/ui/dialog/resource_importer.dart';
import 'package:copper_launcher/ui/feature/images.dart';
import 'package:copper_launcher/ui/feature/version_icon.dart';
import 'package:copper_launcher/ui/page_framework/list_view_page.dart';
import 'package:copper_launcher/ui/page_framework/page_navigation_rail.dart';
import 'package:copper_launcher/ui/pages/cloud/version_cloud_save_page.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/page_view_mode.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/file_drag_out.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/explorer_helper.dart';
import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/io/os.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:copper_launcher/util/share_out.dart';
import 'package:copper_launcher/util/validate/windows_file_name_validator.dart';
import 'package:copper_launcher/util/version_filter.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:copper_launcher/ui/components/file_drag_out_detector.dart';
import 'package:copper_launcher/util/log_share.dart';
import 'package:file_selector/file_selector.dart' show XTypeGroup, getSaveLocation;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kPrimaryButton;
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:path/path.dart' as p;

import '../../../../util/auto_memory.dart';
import '../../../../util/format/byte_unit.dart';
import '../../../../util/format/ram_rank_list.dart';
import '../../../../util/system_info.dart';

part 'cloud_section.dart';
part 'diagnostics_section.dart';
part 'mods/mods_actions.dart';
part 'mods/mods_section.dart';
part 'mods/mods_views.dart';
part 'mods/mods_widgets.dart';
part 'startup_java.dart';
part 'startup_section.dart';

late Mindustry _mindustry;

////version_setting
const versionSettingPageRouteKey = '/version_setting';

/// 版本目录的打开 / 导出：身份卡与「快捷与诊断」段共用一份实现
///
/// data→fold 回退与「导出到所选目录下的同名子目录」都收在这里；
/// 两处入口都调它，不各写一套
mixin _VersionFolderActions<T extends StatefulWidget> on State<T> {
  /// 打开版本目录：指定目录不在了就退回数据目录，再退回版本目录
  Future<void> _openFolder(String folderPath) async {
    if (!(await Directory(folderPath).exists())) {
      folderPath = _mindustry.dataPath;
      if (!(await Directory(folderPath).exists())) {
        folderPath = _mindustry.foldPath;
      }
    }
    try {
      await PathSelector.openFolder(folderPath);
    } catch (e) {
      addLog(.warning, '打开目录失败 [$folderPath]：$e', tag: 'Version');
      if (mounted) {
        showToast(
          context: context,
          text: AppL10n.current.vsNoFolderToast(p.basename(folderPath)),
          icon: CuIcons.info,
          tone: CuNoticeTone.warning,
        );
      }
    }
  }

  /// 导出资源目录：将某类资源（存档 / 地图 / 模组 / 蓝图）复制到用户选择的位置，
  /// 目标为所选目录下的同名子目录，避免与目标内已有文件混淆
  Future<void> _exportFolder(String sourcePath, String folderName) async {
    final source = Directory(sourcePath);
    if (!(await source.exists())) {
      showToast(
        context: mounted ? context : null,
        text: AppL10n.current.vsNoFolderToast(folderName),
        icon: CuIcons.info,
        tone: CuNoticeTone.info,
      );
      return;
    }
    final target = await PathSelector.selectDirectory(confirmButtonText: AppL10n.current.vsExportBtn);
    if (target == null || !mounted) return;
    try {
      final targetFolder = Directory(p.join(target, folderName));
      if (!(await targetFolder.exists())) {
        await targetFolder.create(recursive: true);
      }
      await for (final entity in source.list()) {
        if (entity is File) {
          await entity.copy(p.join(targetFolder.path, p.basename(entity.path)));
        }
      }
      if (!mounted) return;
      showFeedbackNotice(
        context: context,
        title: AppL10n.current.vsExportSuccessTitle,
        content: AppL10n.current.vsExportSuccessContent(target),
        tone: CuNoticeTone.success,
      );
    } catch (e) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: AppL10n.current.vsExportFailedTitle,
        content: AppL10n.current.vsExportFolderError(folderName),
        tone: CuNoticeTone.danger,
      );
      debugPrint('导出$folderName失败：$e');
    }
  }
}

class VersionSettingPage extends StatefulWidget {
  const VersionSettingPage({super.key});

  /// 测试钩子：首轮分区入场是否已走完；走完之后新建的分区（如宽屏侧栏）直接硬切
  @visibleForTesting
  static bool firstEnterFinished = false;

  /// 测试钩子：分段切换次数
  @visibleForTesting
  static int sectionSwitches = 0;

  /// 测试钩子：模组目录扫描次数（换段退场快照不应增加）
  @visibleForTesting
  static int modScanCount = 0;

  /// 测试钩子：进模组分项时预置的选中模组内部名（测试批量浮窗用）
  @visibleForTesting
  static List<String> debugInitialSelectedModIds = const [];

  /// 测试钩子：覆盖模组后台静默更新检查（避免单测发真实网络请求）
  @visibleForTesting
  static Future<ModUpdateCheck> Function(
    Mindustry gameVersion,
    List<InstalledModFile> installedMods,
  )?
  debugModUpdateChecker;

  /// 测试钩子：拦截提交的 [ModUpdateTask]（避免单测触发 TaskManager 窗口/网络副作用）
  @visibleForTesting
  static void Function(ModUpdateTask task)? debugOnModUpdateTaskSubmitted;

  @visibleForTesting
  static void resetTestingHooks() {
    firstEnterFinished = false;
    sectionSwitches = 0;
    modScanCount = 0;
    debugInitialSelectedModIds = const [];
    debugModUpdateChecker = null;
    debugOnModUpdateTaskSubmitted = null;
    ModDirectoryCache.resetForTesting();
  }

  @override
  State<StatefulWidget> createState() => _VersionSettingState();
}

/// 版本设置页外壳：三态骨架 + 版本身份卡 + 四个分项内容
///
/// - 分项选择是「横线分栏 + 下划线滑块」：宽屏在页内侧栏，标准 / 窄屏在身份卡下方
/// - 页面不放启动入口：启动操作不归这一页，宽屏侧栏也只保留分项选择
/// - 四个分项互斥：启动设置 / 模组 / 云存档 / 快捷与诊断；分项内容由 [_Setting] /
///   [_Mods] / [_Cloud] / [_About] 绘制，本页只负责骨架、换项动画与全量渲染滚动
class _VersionSettingState extends State<VersionSettingPage>
    with TickerProviderStateMixin, _VersionFolderActions {
  /// 四个分项的名字：分项选卡与宽屏侧栏共用
  static List<String> get _sectionLabels => [
        AppL10n.current.vsSecStartup,
        AppL10n.current.vsSecMods,
        AppL10n.current.vsSecCloud,
        AppL10n.current.vsSecDiag,
      ];
  static List<String> get _sectionShortLabels => [
        AppL10n.current.vsSecStartupShort,
        AppL10n.current.vsSecModsShort,
        AppL10n.current.vsSecCloudShort,
        AppL10n.current.vsSecDiagShort,
      ];

  /// 模组批量浮岛出入场时长（滚动区底部占位同步对齐同一曲线）
  static const Duration _modBatchDockEnterDuration = Duration(
    milliseconds: 240,
  );
  static const Duration _modBatchDockExitDuration = Duration(milliseconds: 180);

  /// 宽屏页内侧栏宽（与版本选择页侧栏同宽）
  static const double _wideRailWidth = 204;

  /// 0 启动设置 / 1 模组 / 2 云存档 / 3 快捷与诊断
  int _section = 0;

  /// 是否已应用外部路由传入的初始分项，避免后续依赖重建覆盖用户手动切换
  bool _appliedInitialSection = false;

  /// 模组段读到的条数；null 表示还没读到
  int? _modCount;

  /// 模组段控制句柄：替代 GlobalKey，支持快速连切时旧段与新段短暂共存而不冲突
  final _ModsController _modsController = _ModsController();

  /// 模组段当前选中的数量：>0 时页面上浮出批量操作条
  int _modSelectedCount = 0;

  /// 浮岛退场期间保留上一次非零计数，避免下滑淡出时文字闪烁成 0
  int _displayModSelectedCount = 0;

  /// 段内容代号：换段时自增
  int _sectionEpoch = 0;

  /// 页内分项舞台的空间大方向指挥：宽屏随竖排侧栏上下推进，标准 / 窄屏随顶部分段左右滑动
  StageDirection _sectionDirection = StageDirection.vertical;

  /// 本页路由动画：监听它把「首轮入场走完」的测试钩子置位
  Animation<double>? _routeAnimation;

  final ScrollController _scrollController = ScrollController();

  /// 模组批量浮岛从底部浮上 / 下滑收起控制器
  late final AnimationController _modBatchDockController;
  late final CurvedAnimation _modBatchDockCurve;
  late final Animation<Offset> _modBatchDockSlide;

  @override
  void initState() {
    super.initState();
    _modBatchDockController = AnimationController(
      vsync: this,
      duration: _modBatchDockEnterDuration,
      reverseDuration: _modBatchDockExitDuration,
    )..addStatusListener(_onModBatchDockStatus);
    _modBatchDockCurve = CurvedAnimation(
      parent: _modBatchDockController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeOutCubic,
    );
    _modBatchDockSlide = Tween<Offset>(
      begin: const Offset(0, 1.15),
      end: Offset.zero,
    ).animate(_modBatchDockCurve);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rawArgs = ModalRoute.of(context)?.settings.arguments;
    if (rawArgs is Mindustry) {
      _mindustry = rawArgs;
    } else if (rawArgs is Map) {
      _mindustry = rawArgs['version'];
      if (!_appliedInitialSection) {
        _appliedInitialSection = true;
        final rawSection = rawArgs['initialSection'] ?? rawArgs['section'];
        if (rawSection is int &&
            rawSection >= 0 &&
            rawSection < _sectionLabels.length) {
          _section = rawSection;
        }
      }
    }
    _reportTopBar();
    if (_routeAnimation == null) {
      final animation = ModalRoute.of(context)?.animation;
      if (animation != null) {
        _routeAnimation = animation..addStatusListener(_onRouteAnimation);
        if (animation.status == AnimationStatus.completed) {
          VersionSettingPage.firstEnterFinished = true;
        }
      }
    }
  }

  /// 路由入场完成 = 页内块与整页转场一起收尾；测试钩子按这个时间点置位
  void _onRouteAnimation(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      VersionSettingPage.firstEnterFinished = true;
    }
  }

  @override
  void dispose() {
    _routeAnimation?.removeStatusListener(_onRouteAnimation);
    _routeAnimation = null;
    _scrollController.dispose();
    _modBatchDockCurve.dispose();
    _modBatchDockController
      ..removeStatusListener(_onModBatchDockStatus)
      ..dispose();
    super.dispose();
  }

  /// 批量浮岛完全收起后刷新一次，把离场节点从树上卸掉
  void _onModBatchDockStatus(AnimationStatus status) {
    if (status != AnimationStatus.dismissed || !mounted) return;
    setState(() {});
  }

  /// 同步模组批量浮岛的显隐动画方向
  void _syncModBatchDock() {
    final shouldShow = _section == 1 && _modSelectedCount > 0;
    if (shouldShow) {
      _displayModSelectedCount = _modSelectedCount;
      _modBatchDockController.forward();
    } else {
      _modBatchDockController.reverse();
    }
  }

  /// 顶栏面包屑：页名后缀是版本名，页内分项是当前段
  void _reportTopBar() {
    if (!mounted) return;
    PageTopBar.of(context).setSuffix(_mindustry.tag);
    PageTopBar.of(context).setSections([_sectionLabels[_section]]);
  }

  void _selectSection(int index, {bool horizontal = false}) {
    if (index < 0 || index >= _sectionLabels.length || index == _section) {
      return;
    }
    VersionSettingPage.sectionSwitches++;
    final forward = index > _section;
    setState(() {
      _sectionDirection = StageDirection.step(
        forward: forward,
        horizontal: horizontal,
      );
      _section = index;
      _sectionEpoch++;
      _syncModBatchDock();
    });
    _reportTopBar();
    // 换段后回到新段顶部：两段内容结构不同，沿用旧滚动位置会停在半截
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      if (_scrollController.offset > 0) _scrollController.jumpTo(0);
    });
  }

  void _onModsLoaded(int count) {
    if (!mounted || _modCount == count) return;
    setState(() => _modCount = count);
  }

  /// 模组选中数量变化：页面据此驱动批量浮岛从底部浮上 / 收起
  void _onModSelectionChanged(int count) {
    if (!mounted || _modSelectedCount == count) return;
    setState(() {
      _modSelectedCount = count;
      _syncModBatchDock();
    });
  }

  /// 收藏 / 取消收藏当前版本（身份卡星标）
  void _toggleLike() {
    setState(() {
      _mindustry.like = !_mindustry.like;
      config.save();
    });
  }

  /// 打开这个版本自己的目录：沿用 [_openFolder] 的 data→fold 回退
  Future<void> _openVersionFolder() => _openFolder(_mindustry.dataPath);

  /// 导出这个版本的存档：同一套复制逻辑
  Future<void> _exportVersionFolder() =>
      _exportFolder(_mindustry.savesPath, 'saves');

  @override
  Widget build(BuildContext context) {
    return MainPageLayout(
      usePageSwitcher: false,
      railSide: MainRailSide.left,
      pageBuilder: (context, tier) => _buildPageBody(tier),
    );
  }

  /// 页面正文：两槽 Row，第 0 槽宽屏放分项侧栏、其它档放零宽占位；第 1 槽
  /// 永远是同一个主滚动区，外包常量 Stack 承载模组批量操作浮舱
  ///
  /// 槽位的数量 / 类型都不随档位与选中态变化，切换时正文的 Element 不重建，
  /// 正在聚焦的输入框（JVM / 加载器参数、模组搜索）与滚动位置都能保住
  Widget _buildPageBody(MainLayoutTier tier) {
    final wide = tier == MainLayoutTier.wide;
    final showModBatchDock = _section == 1 && _modSelectedCount > 0;
    final mountModBatchDock =
        showModBatchDock ||
        _modBatchDockController.status != AnimationStatus.dismissed;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide) _buildWideSectionRail() else const SizedBox.shrink(),
        Expanded(
          child: Stack(
            children: [
              _buildMainScrollPane(tier),
              if (mountModBatchDock)
                Positioned(
                  left: tier == MainLayoutTier.narrow
                      ? AppSpacing.group
                      : AppSpacing.section,
                  right: tier == MainLayoutTier.narrow
                      ? AppSpacing.group
                      : AppSpacing.section,
                  bottom: tier == MainLayoutTier.narrow
                      ? AppSpacing.group
                      : AppSpacing.block,
                  child: IgnorePointer(
                    ignoring: !showModBatchDock,
                    child: FadeTransition(
                      opacity: _modBatchDockCurve,
                      child: SlideTransition(
                        position: _modBatchDockSlide,
                        child: ShellBottomNavAvoidance(
                          child: _buildModBatchBar(
                            tier,
                            selectedCount: _displayModSelectedCount,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// 模组批量操作磨砂浮舱：桌面居中单行，窄屏自动切为两行紧凑布局
  Widget _buildModBatchBar(MainLayoutTier tier, {required int selectedCount}) {
    final modState = _modsController._state;
    final allSelected = modState?._isAllVisibleSelected() ?? false;
    final useShare = Platform.isAndroid;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            tier == MainLayoutTier.narrow || constraints.maxWidth < 620;
        if (compact) {
          return _buildCompactModBatchBar(
            modState: modState,
            selectedCount: selectedCount,
            allSelected: allSelected,
            useShare: useShare,
          );
        }
        return Align(
          alignment: Alignment.bottomCenter,
          child: _buildWideModBatchBar(
            modState: modState,
            selectedCount: selectedCount,
            allSelected: allSelected,
            useShare: useShare,
          ),
        );
      },
    );
  }

  /// 桌面单行磨砂浮舱：计数徽标 | 启用 / 禁用 / 导出(或分享) / 删除 | 全选 / 关闭
  Widget _buildWideModBatchBar({
    required _ModsState? modState,
    required int selectedCount,
    required bool allSelected,
    required bool useShare,
  }) {
    final colors = AppColors.of(context);
    final divider = Container(
      width: AppBorderWidth.hairline,
      height: 18,
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.inline),
      color: colors.border,
    );

    return CuFrostedPanel(
      style: CuFrostedStyle.standard,
      borderRadius: AppRadius.panelShape,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.group,
        vertical: AppSpacing.related,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.tight,
        children: [
          CuBadge(label: AppLocalizations.of(context).vsSelectedCountBadge(selectedCount), tone: CuBadgeTone.accent),
          divider,
          _buildWideDockAction(
            label: AppLocalizations.of(context).vsActionUpdate,
            icon: CuIcons.arrowUp,
            onTap: () => modState?._batchUpdate(),
          ),
          _buildWideDockAction(
            label: AppLocalizations.of(context).vsActionEnable,
            icon: CuIcons.check,
            onTap: () => modState?._batchToggle(true),
          ),
          _buildWideDockAction(
            label: AppLocalizations.of(context).vsActionDisable,
            icon: CuIcons.block,
            onTap: () => modState?._batchToggle(false),
          ),
          _buildWideDockAction(
            label: useShare ? AppLocalizations.of(context).vsActionShare : AppLocalizations.of(context).vsExportBtn,
            icon: useShare
                ? CuIcons.share
                : CuIcons.folderMove,
            onTap: () =>
                useShare ? modState?._batchShare() : modState?._batchExport(),
          ),
          _buildWideDockAction(
            label: AppLocalizations.of(context).commonDelete,
            icon: CuIcons.trash,
            danger: true,
            onTap: () => modState?._batchDelete(),
          ),
          divider,
          _buildWideDockAction(
            label: allSelected ? AppLocalizations.of(context).vsActionDeselectAll : AppLocalizations.of(context).vsActionSelectAll,
            icon: CuIcons.selectAll,
            quiet: true,
            onTap: () => modState?._toggleSelectAll(),
          ),
          CuIconButton(
            icon: CuIcons.close,
            size: AppControlHeight.compact,
            iconSize: 18,
            onTap: () => modState?._exitSelectionMode(),
          ),
        ],
      ),
    );
  }

  /// 单行磨砂浮舱紧凑操作按钮：控制水平内衬与字号，确保 520px+ 标准横屏单行不溢出
  Widget _buildWideDockAction({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    bool danger = false,
    bool quiet = false,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final foreground = danger
        ? colors.error
        : (quiet ? colors.itemSecondary : colors.itemPrimary);
    final background = quiet
        ? Colors.transparent
        : (danger
              ? colors.error.withValues(alpha: 0.12)
              : colors.highBackgroundOnCard);

    return SizedBox(
      height: AppControlHeight.compact,
      child: CuPressable(
        onTap: onTap,
        borderRadius: AppRadius.controlShape,
        backgroundColor: background,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.related),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.tight,
          children: [
            Icon(icon, size: 15, color: foreground),
            Text(
              label,
              maxLines: 1,
              style: textTheme.labelMedium?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 窄屏两行磨砂浮舱：上行计数 + 全选 + 关闭，下行四枚等宽操作块
  Widget _buildCompactModBatchBar({
    required _ModsState? modState,
    required int selectedCount,
    required bool allSelected,
    required bool useShare,
  }) {
    return CuFrostedPanel(
      style: CuFrostedStyle.standard,
      borderRadius: AppRadius.panelShape,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.group,
        vertical: AppSpacing.related,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.related,
        children: [
          Row(
            spacing: AppSpacing.tight,
            children: [
              CuBadge(label: AppLocalizations.of(context).vsSelectedCountBadge(selectedCount), tone: CuBadgeTone.accent),
              const Spacer(),
              CuButton(
                kind: CuButtonKind.quiet,
                label: allSelected ? AppLocalizations.of(context).vsActionDeselectAll : AppLocalizations.of(context).vsActionSelectAll,
                icon: CuIcons.selectAll,
                onTap: () => modState?._toggleSelectAll(),
              ),
              CuIconButton(
                icon: CuIcons.close,
                size: 32,
                iconSize: 16,
                onTap: () => modState?._exitSelectionMode(),
              ),
            ],
          ),
          Row(
            spacing: AppSpacing.tight,
            children: [
              Expanded(
                child: _buildCompactDockAction(
                  label: AppLocalizations.of(context).vsActionUpdate,
                  icon: CuIcons.arrowUp,
                  onTap: () => modState?._batchUpdate(),
                ),
              ),
              Expanded(
                child: _buildCompactDockAction(
                  label: AppLocalizations.of(context).vsActionEnable,
                  icon: CuIcons.check,
                  onTap: () => modState?._batchToggle(true),
                ),
              ),
              Expanded(
                child: _buildCompactDockAction(
                  label: AppLocalizations.of(context).vsActionDisable,
                  icon: CuIcons.block,
                  onTap: () => modState?._batchToggle(false),
                ),
              ),
              Expanded(
                child: _buildCompactDockAction(
                  label: useShare ? AppLocalizations.of(context).vsActionShare : AppLocalizations.of(context).vsExportBtn,
                  icon: useShare
                      ? CuIcons.share
                      : CuIcons.folderMove,
                  onTap: () => useShare
                      ? modState?._batchShare()
                      : modState?._batchExport(),
                ),
              ),
              Expanded(
                child: _buildCompactDockAction(
                  label: AppLocalizations.of(context).commonDelete,
                  icon: CuIcons.trash,
                  danger: true,
                  onTap: () => modState?._batchDelete(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 窄屏浮舱里的紧凑操作按钮：图标上置+标签居中，保证 360px 竖屏五列并排不截断
  Widget _buildCompactDockAction({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    bool danger = false,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final foreground = danger ? colors.error : colors.itemPrimary;
    final background = danger
        ? colors.error.withValues(alpha: 0.12)
        : colors.highBackgroundOnCard;
    final borderColor = danger
        ? colors.error.withValues(alpha: 0.35)
        : colors.border;

    return CuPressable(
      onTap: onTap,
      borderRadius: AppRadius.itemShape,
      backgroundColor: background,
      decoration: BoxDecoration(
        border: Border.all(color: borderColor, width: AppBorderWidth.hairline),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.inline,
        vertical: AppSpacing.tight,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 2,
        children: [
          Icon(icon, size: 16, color: foreground),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  /// 页内整块组件的入场：直接挂路由舞台时间轴（slot 0~2），与整页转场共享同一根时钟；
  /// 不再自持 Timer / PageStorage 去重：切档重建时路由动画已完成，元素天然 op = 1
  Widget _sectionEnter(
    int order,
    Widget child, {
    StageTransitionBuilder? transitionBuilder,
  }) {
    return StageItem(
      slot: order,
      transitionBuilder: transitionBuilder ?? StageTransitions.fadeSlide(),
      child: child,
    );
  }

  /// 宽屏页内侧栏：照版本选择页的宽屏侧栏 —— 一张卡片包住整列
  ///
  /// 结构固定为「卡片 + [VersionSectionHeader] 标题行 + [PageNavigationRail]
  /// 竖排 [NavigationTile] 条目」，卡片高度铺满整列；本页没有侧栏可用工具，
  /// 所以不复刻版本页的沉底操作与分割线
  Widget _buildWideSectionRail() {
    final colors = AppColors.of(context);
    final rail = Padding(
      // 与版本选择页宽屏侧栏同一套外边距：左 / 上 / 下 8，右侧间距交给
      // 主滚动区的左内衬；上边距必须是 8（不是 16），否则卡片顶比版本
      // 选择页侧栏低 8px，两页并排看第一条刻度线对不上
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.related,
        AppSpacing.related,
        0,
        AppSpacing.related,
      ),
      child: Container(
        // Row 给非 flex 子项松约束：卡片显式定宽，Column 里的 Expanded 才有确定宽度
        width: _wideRailWidth - AppSpacing.related,
        decoration: BoxDecoration(
          color: colors.cardBackground,
          borderRadius: AppRadius.panelShape,
          border: Border(
            left: BorderSide(
              color: colors.border,
              width: AppBorderWidth.hairline,
            ),
            top: BorderSide(
              color: colors.border,
              width: AppBorderWidth.hairline,
            ),
            bottom: BorderSide(
              color: colors.border,
              width: AppBorderWidth.hairline,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: colors.shadow,
              blurRadius: 12,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            VersionSectionHeader(
              title: AppLocalizations.of(context).vsSectionsTitle,
              // 与版本选择页侧栏一致：左内衬取 section，让标题左缘正好对齐
              // 条目图标列（PageNavigationRail 的 8 + NavigationTile 的 8）
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.section,
                AppSpacing.related,
                AppSpacing.related,
                AppSpacing.tight,
              ),
            ),
            Expanded(
              child: PageNavigationRail(
                collapse: false,
                width: _wideRailWidth - AppSpacing.related,
                items: _buildRailTiles(),
              ),
            ),
          ],
        ),
      ),
    );
    return _sectionEnter(
      0,
      rail,
      transitionBuilder: StageTransitions.depthSlide(
        enterBegin: 0.985,
        exitEnd: 0.985,
      ),
    );
  }

  /// 侧栏竖排条目：图标 + 分项名；模组分项在右侧补条数提示
  List<Widget> _buildRailTiles() {
    final modCount = _modCount;
    const icons = <IconData>[
      CuIcons.tune,
      CuIcons.mod,
      CuIcons.cloud,
      CuIcons.toolbox,
    ];
    return [
      for (var i = 0; i < _sectionLabels.length; i++)
        NavigationTile(
          key: ValueKey('version-setting-rail-tile-$i'),
          icon: Icon(icons[i], size: AppIconSize.item),
          content: _sectionLabels[i],
          lable: i == 1 && modCount != null ? AppLocalizations.of(context).vsModCountLabel(modCount) : null,
          selected: i == _section,
          onTap: () => _selectSection(i, horizontal: false),
        ),
    ];
  }

  /// 主滚动区：全量渲染（所有内容挂在同一个 Column 里，一次布局完）
  ///
  /// 滚动条直接读实际 maxScrollExtent，不做估计预算；按分段 / 行数逐块估算的
  /// 误差会把 thumb 长度拉偏，首帧取实际值才稳
  Widget _buildMainScrollPane(MainLayoutTier tier) {
    final isPortrait = tier == MainLayoutTier.narrow;
    final pagePadding = isPortrait ? AppSpacing.group : AppSpacing.section;
    // 宽屏：侧栏与内容卡的间距由内容区左内衬给（12），与版本选择页一致
    final leftPadding = tier == MainLayoutTier.wide
        ? AppSpacing.group
        : pagePadding;

    return CuListView(
      // 档位切换不重建子树：同一个 key + 同一棵结构，滚动位置与输入框焦点都能保住
      key: const PageStorageKey<String>('version-setting-main-scroll'),
      controller: _scrollController,
      showScrollbar: true,
      padding: EdgeInsets.fromLTRB(
        leftPadding,
        pagePadding,
        pagePadding,
        AppSpacing.section,
      ),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _sectionEnter(
              1,
              _buildIdentityCard(isPortrait),
              transitionBuilder: StageTransitions.depthSlide(
                enterBegin: 0.985,
                exitEnd: 0.985,
              ),
            ),
            // 分项切换的槽位三档固定：宽屏由页内侧栏承载，正文里只留 24 间距；
            // 标准 / 窄屏在身份卡下方用内容区内嵌 CuSegment（不拉顶栏条）。
            if (tier == MainLayoutTier.wide)
              const SizedBox(height: AppSpacing.block)
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: AppSpacing.section),
                  _buildSectionSwitcher(compact: isPortrait),
                  const SizedBox(height: AppSpacing.block),
                ],
              ),
            _buildSectionArea(),
            const ShellBottomNavSpacer(),
            // 随模组批量浮岛同一条时间轴伸缩底部占位，避免末行被浮岛遮挡或突变跳动
            AnimatedBuilder(
              animation: _modBatchDockCurve,
              builder: (context, _) {
                final reserve =
                    (isPortrait ? 124.0 : 92.0) * _modBatchDockCurve.value;
                return SizedBox(height: reserve);
              },
            ),
          ],
        ),
      ],
    );
  }

  /// 分项切换（页内导航规范 · 手段 2）：内容区内嵌分段
  ///
  /// 用 [CuSegment]：2~4 项同对象轻量分段，选中块 300ms 过渡；宽度贴合内容卡，
  /// 不拉贯穿窗口的通栏分割线。窄屏用短标签（模组分项会带条数）
  Widget _buildSectionSwitcher({bool compact = false}) {
    final switcher = SizedBox(
      // 测试量「分项条 rect」用：SizedBox 有实际 RenderBox，rect 即内容卡左右缘
      child: CuSegment(
        options: _sectionTabLabels(compact: compact),
        value: _section,
        onChanged: (index) => _selectSection(index, horizontal: true),
      ),
    );
    return _sectionEnter(2, switcher);
  }

  /// 分项标签：窄屏 / 侧栏用短名字；模组分项读到条数后在标签上补计数
  List<String> _sectionTabLabels({required bool compact}) {
    final modCount = _modCount;
    final modLabel = compact
        ? (modCount == null
              ? _sectionShortLabels[1]
              : '${_sectionShortLabels[1]} $modCount')
        : (modCount == null
              ? _sectionLabels[1]
              : '${_sectionLabels[1]} $modCount');
    final labels = compact ? _sectionShortLabels : _sectionLabels;
    return [labels[0], modLabel, labels[2], labels[3]];
  }

  // ── 身份卡 ──

  Widget _buildIdentityCard(bool forceStacked) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = forceStacked || constraints.maxWidth < 460;
        final actions = <Widget>[
          if (isDesktop) _buildFolderButton(stacked),
          _buildExportButton(stacked),
          _buildLikeButton(stacked),
        ];
        return CuFrostedPanel(
          style: CuFrostedStyle.subtle,
          borderRadius: AppRadius.panelShape,
          padding: EdgeInsets.all(
            stacked ? AppSpacing.group : AppSpacing.section,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              Row(
                spacing: AppSpacing.group,
                children: [
                  _buildVersionIcon(stacked),
                  Expanded(child: _buildIdentityText(stacked)),
                  if (!stacked) ...actions,
                ],
              ),
              if (stacked)
                Wrap(
                  spacing: AppSpacing.related,
                  runSpacing: AppSpacing.tight,
                  children: actions,
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildVersionIcon(bool stacked) {
    final colors = AppColors.of(context);
    final size = stacked ? AppControlHeight.standard : AppIconSize.hero;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: VersionIcon(
        version: _mindustry,
        height: size,
        fallbackScale: 0.78,
        borderRadius: AppRadius.itemShape,
      ),
    );
  }

  /// 名字 + 来源徽标 + 「版本号 · 已玩 · 最近启动」一行
  Widget _buildIdentityText(bool stacked) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final source = versionSourceOf(_mindustry);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.inline,
      children: [
        Row(
          spacing: AppSpacing.related,
          children: [
            Flexible(
              child: Text(
                _mindustry.tag,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleLarge?.copyWith(
                  color: colors.itemPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            CuBadge(label: source.localizedLabel(context), tone: source.tone),
            if (isMobileJarBadgeVisible(_mindustry))
              buildBodyFormatBadge(GameBodyFormat.jar),
          ],
        ),
        Text(
          _identityMetaText(stacked),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
        ),
      ],
    );
  }

  /// 元信息：版本号 · 已玩 · 最近启动；这些数据版本记录里本来就有
  String _identityMetaText(bool stacked) {
    final release = _mindustry.displayRelease;
    final played = _formatPlayTime(_mindustry.playTime);
    final lastLaunch = _mindustry.lastLaunchTime;
    if (stacked) {
      return lastLaunch == null
          ? AppL10n.current.vsSummaryNeverLaunched(release, played)
          : AppL10n.current.vsSummaryLastLaunchShort(release, played, _formatLastLaunch(lastLaunch));
    }
    return AppL10n.current.vsSummaryLastLaunch(release, played, _formatLastLaunch(lastLaunch));
  }

  String _formatPlayTime(Duration? playTime) {
    if (playTime == null) return AppL10n.current.vsPlayedNever;
    final minutes = playTime.inMinutes;
    if (minutes < 1) return AppL10n.current.vsPlayedLessThanMin;
    if (minutes < 60) return AppL10n.current.vsPlayedMinutes(minutes);
    return AppL10n.current.vsPlayedHours((minutes / 60).toStringAsFixed(1));
  }

  String _formatLastLaunch(DateTime? time) {
    if (time == null) return AppL10n.current.vsLastLaunchNone;
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return AppL10n.current.vsLastLaunchJustNow;
    if (diff.inMinutes < 60) return AppL10n.current.vsLastLaunchMinutesAgo(diff.inMinutes);
    if (diff.inHours < 24) return AppL10n.current.vsLastLaunchHoursAgo(diff.inHours);
    return AppL10n.current.vsLastLaunchDaysAgo(diff.inDays);
  }

  Widget _buildFolderButton(bool isPortrait) {
    return _buildIconAction(
      isPortrait: isPortrait,
      icon: CuIcons.folder,
      hint: AppLocalizations.of(context).vsHintOpenCurrentDir,
      onTap: _openVersionFolder,
    );
  }

  Widget _buildExportButton(bool isPortrait) {
    return _buildIconAction(
      isPortrait: isPortrait,
      icon: CuIcons.share,
      hint: AppLocalizations.of(context).vsHintExportResourceDir,
      onTap: _exportVersionFolder,
    );
  }

  Widget _buildLikeButton(bool isPortrait) {
    final liked = _mindustry.like;
    return _buildIconAction(
      isPortrait: isPortrait,
      icon: liked ? CuIcons.starFilled : CuIcons.star,
      hint: liked ? AppLocalizations.of(context).vsHintUnfavorite : AppLocalizations.of(context).vsHintFavorite,
      selected: liked,
      onTap: _toggleLike,
    );
  }

  /// 次级动作：统一补充可读底色与描边，保证浅磨砂卡面上窄屏/宽屏均有清晰对比度
  Widget _buildIconAction({
    required bool isPortrait,
    required IconData icon,
    required String hint,
    VoidCallback? onTap,
    bool selected = false,
  }) {
    final colors = AppColors.of(context);
    final button = DecoratedBox(
      decoration: BoxDecoration(
        color: selected ? null : colors.lowBackgroundOnCard,
        borderRadius: AppRadius.controlShape,
        border: Border.all(
          color: selected
              ? colors.interactive.withValues(alpha: 0.45)
              : colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: CuIconButton(
        icon: icon,
        selected: selected,
        size: AppControlHeight.standard,
        iconSize: AppIconSize.item,
        onTap: onTap,
      ),
    );
    if (isPortrait) return button;
    return HintLayer(hint: hint, child: button);
  }

  // ── 段内容与换段舞台 ──

  /// 段内容外壳：交给 [SectionStage.section] 统一驱动页内分项进出、槽位错峰与快切退场队列；
  /// 宽屏随侧栏上下方向推进，标准 / 窄屏随顶部分段左右推进，外层路由顺延排在身份卡与分段条之后
  Widget _buildSectionArea() {
    return ListenableBuilder(
      listenable: VersionConversionLock.instance,
      builder: (context, _) {
        final isLocked = VersionConversionLock.instance.isLocked(_mindustry.id);
        final section = SectionStage.section(
          stageId: _section,
          direction: _sectionDirection,
          parentSlotOffset: 3,
          child: _buildSection(),
        );
        if (!isLocked) return section;
        final l10n = AppLocalizations.of(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CuNotice(
              tone: CuNoticeTone.warning,
              title: l10n.vsLockedBannerTitle,
              text: l10n.vsLockedBannerBody,
            ),
            const SizedBox(height: AppSpacing.group),
            AbsorbPointer(
              absorbing: true,
              child: Opacity(opacity: 0.62, child: section),
            ),
          ],
        );
      },
    );
  }

  /// 当前分项内容：所有卡片统一走 [StageItem]，由外层路由舞台与 [SectionStage] 自动接管
  Widget _buildSection() {
    return switch (_section) {
      1 => _Mods(
        controller: _modsController,
        animate: true,
        enterEpoch: _sectionEpoch,
        initialSelectedIds: VersionSettingPage.debugInitialSelectedModIds,
        onLoaded: _onModsLoaded,
        onSelectionChanged: _onModSelectionChanged,
      ),
      2 => _Cloud(
        version: _mindustry,
        animate: true,
        enterEpoch: _sectionEpoch,
        live: true,
      ),
      3 => _About(animate: true, enterEpoch: _sectionEpoch),
      _ => _Setting(
        animate: true,
        enterEpoch: _sectionEpoch,
        live: true,
        onVersionChanged: () {
          if (mounted) setState(() {});
        },
      ),
    };
  }
}
