/// 版本设置页壳：身份卡 + 分项切换 + 滚动/路由
library;

import 'dart:async';
import 'dart:convert';

import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/bridge_launcher.dart';
import 'package:copper_launcher/domain/desktop_shortcut.dart';
import 'package:copper_launcher/domain/loader_library.dart';
import 'package:copper_launcher/domain/local_save_import.dart';
import 'package:copper_launcher/domain/shortcut_launch.dart';
import 'package:copper_launcher/domain/steam_version.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/loader_download_task.dart';
import 'package:copper_launcher/domain/version_icon.dart';
import 'package:copper_launcher/domain/version_variant.dart';
import 'package:copper_launcher/ui/components/animation/appear_item.dart';
import 'package:copper_launcher/ui/components/button/icon_text_button.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_expand.dart';
import 'package:copper_launcher/ui/components/core/cu_memory_usage.dart';
import 'package:copper_launcher/ui/components/core/cu_menu.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/input/tag_input_dialog.dart';
import 'package:copper_launcher/ui/components/overlay_layer/action_slide_layer.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/popup_overlay.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_bottom_sheet_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/components/panel/content_panel_module.dart';
import 'package:copper_launcher/ui/components/panel/list_content_panel.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/tile/navigation_tile.dart';
import 'package:copper_launcher/ui/components/selection/drag_select_list.dart';
import 'package:copper_launcher/ui/components/tile/rebound_list_tile.dart';
import 'package:copper_launcher/ui/components/version/version_row.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/components/version/version_section_header.dart';
import 'package:copper_launcher/ui/dialog/custom_animated_dialog.dart';
import 'package:copper_launcher/ui/dialog/loader_picker_dialog.dart';
import 'package:copper_launcher/ui/dialog/resource_importer.dart';
import 'package:copper_launcher/ui/feature/version_icon.dart';
import 'package:copper_launcher/ui/page_framwork/list_view_page.dart';
import 'package:copper_launcher/ui/page_framwork/page_navigation_rail.dart';
import 'package:copper_launcher/ui/pages/cloud/version_cloud_save_page.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/file_reader.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/io/os.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:copper_launcher/util/validate/windows_file_name_validator.dart';
import 'package:copper_launcher/util/version_filter.dart';
import 'package:file_selector/file_selector.dart' show XTypeGroup;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:line_icons/line_icons.dart';
import 'package:path/path.dart' as p;

import '../../../util/auto_memory.dart';
import '../../../util/format/byte_unit.dart';
import '../../../util/format/ram_rank_list.dart';
import '../../../util/system_info.dart';

part 'version_setting/cloud_section.dart';
part 'version_setting/diagnostics_section.dart';
part 'version_setting/mods_section.dart';
part 'version_setting/startup_java.dart';
part 'version_setting/startup_performance.dart';
part 'version_setting/startup_section.dart';

late Mindustry _mindustry;

////version_setting
const versionSettingPageRouteKey = '/version_setting';

/// 版本目录的打开 / 导出：身份卡与「快捷与诊断」段共用一份实现
///
/// 改造前 `_About` 里的 data→fold 回退、以及「导出到所选目录下的同名子目录」
/// 原样收在这里；两处入口都调它，不各写一套
mixin _VersionFolderActions<T extends StatefulWidget> on State<T> {
  /// 打开版本目录：指定目录不在了就退回数据目录，再退回版本目录
  Future<void> _openFolder(String folderPath) async {
    if (!(await Directory(folderPath).exists())) {
      folderPath = _mindustry.dataPath;
      if (!(await Directory(folderPath).exists())) {
        folderPath = _mindustry.foldPath;
      }
    }
    PathSelector.openFolder(folderPath);
  }

  /// 导出资源目录：将某类资源（存档 / 地图 / 模组 / 蓝图）复制到用户选择的位置，
  /// 目标为所选目录下的同名子目录，避免与目标内已有文件混淆
  Future<void> _exportFolder(String sourcePath, String folderName) async {
    final source = Directory(sourcePath);
    if (!(await source.exists())) {
      addNotice(
        icon: Icons.info_outline,
        title: '暂无$folderName',
        content: '该版本还没有$folderName目录',
      );
      return;
    }
    final target = await PathSelector.selectDirectory(confirmButtonText: '导出');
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
      addNotice(
        icon: Icons.check_circle_outline,
        title: '导出成功',
        content: '已导出到 $target',
      );
    } catch (e) {
      addNotice(icon: Icons.close, title: '导出失败', content: '复制$folderName时出错');
      debugPrint('导出$folderName失败：$e');
    }
  }
}

class VersionSettingPage extends StatefulWidget {
  const VersionSettingPage({super.key});

  /// 探针钩子：首轮分区入场是否已走完；走完之后新建的分区（如宽屏侧栏）直接硬切
  @visibleForTesting
  static bool firstEnterFinished = false;

  /// 探针钩子：分段切换次数
  @visibleForTesting
  static int sectionSwitches = 0;

  /// 探针钩子：模组目录扫描次数（换段退场快照不应增加）
  @visibleForTesting
  static int modScanCount = 0;

  /// 探针钩子：进模组分项时预置的选中模组内部名（测试批量浮窗用）
  @visibleForTesting
  static List<String> debugInitialSelectedModIds = const [];

  @visibleForTesting
  static void resetTestingHooks() {
    firstEnterFinished = false;
    sectionSwitches = 0;
    modScanCount = 0;
    debugInitialSelectedModIds = const [];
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
    with SingleTickerProviderStateMixin, _VersionFolderActions {
  /// 四个分项的名字：分项选卡与宽屏侧栏共用
  static const List<String> _sectionLabels = ['启动设置', '模组', '云存档', '快捷与诊断'];
  static const List<String> _sectionShortLabels = ['启动', '模组', '云存档', '诊断'];

  /// 页面分区错峰入场：基准 24ms、逐块 +42ms（与版本选择页同一套）
  static const int _enterBaseDelayMs = VersionSettingCard.enterBaseDelayMs;
  static const int _enterStepDelayMs = VersionSettingCard.enterStepDelayMs;
  static const Duration _sectionEnterDuration = Duration(milliseconds: 300);
  static const Offset _sectionEnterOffset = Offset(0, 0.06);

  /// 旧段退场 120ms：只做淡出 + 轻上移，新段自己按卡错峰入场
  static const Duration _contentExitDuration = Duration(milliseconds: 120);

  /// 宽屏页内侧栏宽（与版本选择页侧栏同宽）
  static const double _wideRailWidth = 204;

  /// 0 启动设置 / 1 模组 / 2 云存档 / 3 快捷与诊断
  int _section = 0;

  /// 模组段读到的条数；null 表示还没读到
  int? _modCount;

  /// 模组段最后一次读到的条目：换段退场快照直接复用它，不再重扫目录
  List<_ModEntry> _modEntriesSnapshot = const [];

  /// 模组段的活 State：批量浮窗的动作按钮直接调它
  final GlobalKey<_ModsState> _modsKey = GlobalKey<_ModsState>();

  /// 模组段当前选中的数量：>0 时页面上浮出批量操作条
  int _modSelectedCount = 0;

  /// 段内容代号：换段时自增，卡片错峰入场随之重播；窗口换档不自增（硬切不重播）
  int _sectionEpoch = 0;

  /// 首轮分区入场是否走完（620ms 后置位）
  bool _firstEnterDone = false;
  Timer? _firstEnterTimer;

  final ScrollController _scrollController = ScrollController();

  /// 旧内容的退场层：换段前把旧段拍一张静态快照，播完即清空
  late final AnimationController _exitFade;
  late final CurvedAnimation _exitCurve;
  late final Animation<double> _exitOpacity;
  late final Animation<Offset> _exitSlide;
  Widget? _exitingContent;

  @override
  void initState() {
    super.initState();
    _exitFade = AnimationController(vsync: this, duration: _contentExitDuration)
      ..addStatusListener(_onExitStatus);
    // 旧段用 easeOutCubic 淡出：前 40% 就掉到两成多，避免和新内容叠成一团
    _exitCurve = CurvedAnimation(parent: _exitFade, curve: Curves.easeOutCubic);
    _exitOpacity = ReverseAnimation(_exitCurve);
    // 同时往上让 3%（自身高度比例）：旧段「往上退」，与从下方进来的新段分开
    _exitSlide = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0, -0.03),
    ).animate(_exitCurve);
    // 首轮入场总时长：末卡延迟（24 + 6×42）+ 260 ≈ 536ms，留余量后置位
    _firstEnterTimer = Timer(const Duration(milliseconds: 620), () {
      _firstEnterTimer = null;
      _firstEnterDone = true;
      VersionSettingPage.firstEnterFinished = true;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments as Map?;
    _mindustry = args?['version'];
    _reportTopBar();
  }

  @override
  void dispose() {
    _exitingContent = null;
    _firstEnterTimer?.cancel();
    _firstEnterTimer = null;
    _scrollController.dispose();
    _exitFade
      ..removeStatusListener(_onExitStatus)
      ..dispose();
    _exitCurve.dispose();
    super.dispose();
  }

  /// 退场播完就把快照摘掉，旧段不再留在树上
  void _onExitStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || _exitingContent == null) return;
    if (!mounted) return;
    setState(() => _exitingContent = null);
  }

  /// 顶栏面包屑：页名后缀是版本名，页内分项是当前段
  void _reportTopBar() {
    if (!mounted) return;
    PageTopBar.of(context).setSuffix(_mindustry.tag);
    PageTopBar.of(context).setSections([_sectionLabels[_section]]);
  }

  /// 换段前先拍下旧段：退场层淡出它，新段自己按卡错峰入场
  ///
  /// 快照是**静态**的（卡片不带入场动画），退场期间不会再有别的动画在跑
  void _beginExit() {
    _exitingContent = _buildSection(animate: false);
    // 不在 build 期间启动控制器：等这一帧画完再播
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _exitFade.forward(from: 0);
    });
  }

  void _selectSection(int index) {
    if (index < 0 || index >= _sectionLabels.length || index == _section) {
      return;
    }
    VersionSettingPage.sectionSwitches++;
    setState(() {
      _beginExit();
      _section = index;
      _sectionEpoch++;
    });
    _reportTopBar();
    // 换段后回到新段顶部：两段内容结构不同，沿用旧滚动位置会停在半截
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.jumpTo(0);
    });
  }

  void _onModsLoaded(int count) {
    if (!mounted || _modCount == count) return;
    setState(() => _modCount = count);
  }

  /// 模组选中数量变化：页面据此显示 / 收起批量操作浮窗
  void _onModSelectionChanged(int count) {
    if (!mounted || _modSelectedCount == count) return;
    setState(() => _modSelectedCount = count);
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

  /// 云存档页：带当前版本过去，页面自己读路由参数
  void _openCloudSave() {
    Navigator.of(context).pushNamed(
      versionCloudSavePageRouteKey,
      arguments: {'version': _mindustry},
    );
  }

  /// 资源打包（`kDebugMode` 才有）：它本身是一整页，放进有边界的弹层里展示，
  /// 不硬塞进三段内容
  void _openPackageTool() {
    final size = MediaQuery.sizeOf(context);
    showAnimatedDialog<void>(
      context: context,
      pageBuilder: (dialogContext, _, _) => Center(
        child: Material(
          color: Colors.transparent,
          child: SizedBox(
            width: min(size.width - 48, 560),
            height: min(size.height - 96, 360),
            child: const _Package(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MainPageLayout(
      usePageSwitcher: false,
      railSide: MainRailSide.left,
      pageBuilder: (context, tier) => _buildPageBody(tier),
    );
  }

  /// 页面正文：两槽 Row，第 0 槽宽屏放分项侧栏、其它档放零宽占位；第 1 槽
  /// 永远是同一个主滚动区
  ///
  /// 槽位的数量 / 类型都不随档位变化，标准 ↔ 宽屏切换时正文的 Element 不重建，
  /// 正在聚焦的输入框（JVM / 加载器参数、模组搜索）与滚动位置都能保住
  Widget _buildPageBody(MainLayoutTier tier) {
    final wide = tier == MainLayoutTier.wide;
    final body = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide) _buildWideSectionRail() else const SizedBox.shrink(),
        Expanded(child: _buildMainScrollPane(tier)),
      ],
    );
    if (_section != 1 || _modSelectedCount == 0) return body;
    // 批量操作浮窗：固定在正文右下角，不随模组列表滚走
    return Stack(
      children: [
        body,
        Positioned(
          right: AppSpacing.block,
          bottom: tier == MainLayoutTier.narrow
              ? AppSpacing.block + 96
              : AppSpacing.block,
          child: _buildModBatchBar(),
        ),
      ],
    );
  }

  /// 模组批量操作浮窗：启用 / 禁用 / 删除 / 全选 / 取消选择；删除为危险色
  Widget _buildModBatchBar() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final state = _modsKey.currentState;
    Widget action({
      required String label,
      required IconData icon,
      required VoidCallback onTap,
      bool danger = false,
      bool quiet = false,
      Key? key,
    }) {
      return CuButton(
        key: key,
        kind: quiet ? CuButtonKind.quiet : CuButtonKind.plain,
        label: label,
        icon: icon,
        danger: danger,
        onTap: onTap,
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 460),
      child: Container(
        key: const ValueKey('version-setting-mod-batch-bar'),
        padding: const EdgeInsets.all(AppSpacing.related),
        decoration: BoxDecoration(
          color: colors.cardBackground,
          borderRadius: AppRadius.panelShape,
          border: Border.all(
            color: colors.border,
            width: AppBorderWidth.hairline,
          ),
          boxShadow: [
            BoxShadow(
              color: colors.shadow,
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.tight,
          children: [
            Text(
              '已选 $_modSelectedCount 个模组',
              style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
            ),
            Wrap(
              spacing: AppSpacing.related,
              runSpacing: AppSpacing.tight,
              children: [
                action(
                  key: const ValueKey('version-setting-mod-batch-enable'),
                  label: '启用',
                  icon: Icons.check,
                  onTap: () => state?._batchToggle(true),
                ),
                action(
                  key: const ValueKey('version-setting-mod-batch-disable'),
                  label: '禁用',
                  icon: Icons.block,
                  onTap: () => state?._batchToggle(false),
                ),
                action(
                  key: const ValueKey('version-setting-mod-batch-delete'),
                  label: '删除',
                  icon: Icons.delete_outline,
                  danger: true,
                  onTap: () => state?._batchDelete(),
                ),
                action(
                  key: const ValueKey('version-setting-mod-batch-select-all'),
                  label: '全选',
                  icon: Icons.select_all,
                  quiet: true,
                  onTap: () => state?._toggleSelectAll(),
                ),
                action(
                  key: const ValueKey('version-setting-mod-batch-clear'),
                  label: '取消选择',
                  icon: Icons.close,
                  quiet: true,
                  onTap: () => state?._clearSelection(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 页内整块组件的错峰入场：淡入 + 轻微上移，延迟沿 24 / 42 的基准递增
  ///
  /// [onceKey] 记在路由的 PageStorage 里：窄 / 标准 / 宽档位切换重建子树时
  /// 直接硬切显示，不会重播入场；首轮入场走完之后才第一次出现的组件
  /// （如宽屏侧栏）也直接硬切，不把窗口换档当成一次入场
  Widget _sectionEnter(String id, int order, Widget child) {
    return AppearItem(
      key: ValueKey('version-setting-enter-$id'),
      onceKey: 'version-setting-enter-$id',
      animate: !_firstEnterDone,
      duration: _sectionEnterDuration,
      delayMs: _enterBaseDelayMs + order * _enterStepDelayMs,
      offset: _sectionEnterOffset,
      curve: Curves.easeOutCubic,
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
      // 左边距 8、上边距 16：卡片顶部与内容区第一张卡同一条线
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.related,
        AppSpacing.section,
        0,
        AppSpacing.related,
      ),
      child: Container(
        key: const ValueKey('version-setting-rail-card'),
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
              key: const ValueKey('version-setting-rail-header'),
              title: '设置分段',
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.related,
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
    return _sectionEnter('rail', 0, rail);
  }

  /// 侧栏竖排条目：图标 + 分项名；模组分项在右侧补条数提示
  List<Widget> _buildRailTiles() {
    final modCount = _modCount;
    const icons = <IconData>[
      Icons.tune_rounded,
      Icons.extension_outlined,
      Icons.cloud_outlined,
      Icons.construction_outlined,
    ];
    return [
      for (var i = 0; i < _sectionLabels.length; i++)
        NavigationTile(
          key: ValueKey('version-setting-rail-tile-$i'),
          icon: Icon(icons[i], size: AppIconSize.item),
          content: _sectionLabels[i],
          lable: i == 1 && modCount != null ? '$modCount 个模组' : null,
          selected: i == _section,
          onTap: () => _selectSection(i),
        ),
    ];
  }

  /// 主滚动区：全量渲染（所有内容挂在同一个 Column 里，一次布局完）
  ///
  /// 滚动条直接读实际 maxScrollExtent，不做估计预算；之前按分段 / 行数逐块
  /// 估算，误差会把 thumb 长度拉偏，现在首帧就是实际值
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
            _sectionEnter('identity', 0, _buildIdentityCard(isPortrait)),
            // 分项切换的槽位三档固定：宽屏由页内侧栏承载，正文里只留 24 间距；
            // 标准 / 窄屏在身份卡下方用内容区内嵌 CuSegment（不拉顶栏条）。
            // 槽位数量不变，切档时 AppearItem 走 onceKey 硬切、不重播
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
      // 探针量「分项条 rect」用：SizedBox 有实际 RenderBox，rect 即内容卡左右缘
      key: const ValueKey('version-setting-section-switcher'),
      child: CuSegment(
        key: const ValueKey('version-setting-section-segment'),
        options: _sectionTabLabels(compact: compact),
        value: _section,
        onChanged: _selectSection,
      ),
    );
    return _sectionEnter('switch', 1, switcher);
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

  Widget _buildIdentityCard(bool stacked) {
    return CuFrostedPanel(
      key: const ValueKey('version-setting-identity-card'),
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.panelShape,
      padding: EdgeInsets.all(stacked ? AppSpacing.group : AppSpacing.section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.related,
        children: [
          Row(
            spacing: AppSpacing.group,
            children: [
              _buildVersionIcon(stacked),
              Expanded(child: _buildIdentityText(stacked)),
              if (!stacked) ...[
                _buildFolderButton(stacked),
                _buildExportButton(stacked),
                _buildLikeButton(stacked),
                if (kDebugMode) _buildMoreButton(stacked),
              ],
            ],
          ),
          if (stacked)
            Row(
              spacing: AppSpacing.related,
              children: [
                _buildFolderButton(stacked),
                _buildExportButton(stacked),
                _buildLikeButton(stacked),
                if (kDebugMode) _buildMoreButton(stacked),
              ],
            ),
        ],
      ),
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
            CuBadge(label: source.label, tone: source.tone),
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
          ? '$release · 已玩 $played · 还没启动过'
          : '$release · 已玩 $played · ${_formatLastLaunch(lastLaunch)}启动';
    }
    return '$release · 已玩 $played · 最近启动 ${_formatLastLaunch(lastLaunch)}';
  }

  String _formatPlayTime(Duration? playTime) {
    if (playTime == null) return '还没玩过';
    final minutes = playTime.inMinutes;
    if (minutes < 1) return '不到 1 分钟';
    if (minutes < 60) return '$minutes 分钟';
    return '${(minutes / 60).toStringAsFixed(1)} 小时';
  }

  String _formatLastLaunch(DateTime? time) {
    if (time == null) return '还没有启动记录';
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return '刚刚';
    if (diff.inMinutes < 60) return '${diff.inMinutes} 分钟前';
    if (diff.inHours < 24) return '${diff.inHours} 小时前';
    return '${diff.inDays} 天前';
  }

  Widget _buildFolderButton(bool isPortrait) {
    return _buildIconAction(
      isPortrait: isPortrait,
      icon: Icons.folder_open_outlined,
      hint: '在当前目录打开',
      onTap: _openVersionFolder,
    );
  }

  Widget _buildExportButton(bool isPortrait) {
    return _buildIconAction(
      isPortrait: isPortrait,
      icon: Icons.ios_share_rounded,
      hint: '导出资源目录',
      onTap: _exportVersionFolder,
    );
  }

  Widget _buildLikeButton(bool isPortrait) {
    final liked = _mindustry.like;
    return _buildIconAction(
      isPortrait: isPortrait,
      icon: liked ? Icons.star_rounded : Icons.star_outline_rounded,
      hint: liked ? '取消收藏' : '收藏这个版本',
      selected: liked,
      onTap: _toggleLike,
    );
  }

  /// 「更多」：铜菜单；资源打包只在调试期保留（打包功能本轮暂不做）
  Widget _buildMoreButton(bool isPortrait) {
    return CuMenuButton(
      key: const ValueKey('version-setting-more'),
      icon: Icons.more_horiz_rounded,
      size: AppControlHeight.standard,
      hint: isPortrait ? null : '版本操作',
      items: [
        if (kDebugMode)
          CuMenuItem(
            icon: Icons.outbox_outlined,
            label: '资源打包（调试期）',
            onSelected: _openPackageTool,
          ),
      ],
    );
  }

  /// 次级动作：横屏带 [HintLayer] 悬停提示，竖屏只留图标位
  Widget _buildIconAction({
    required bool isPortrait,
    required IconData icon,
    required String hint,
    VoidCallback? onTap,
    bool selected = false,
  }) {
    final button = CuIconButton(
      icon: icon,
      selected: selected,
      size: AppControlHeight.standard,
      iconSize: AppIconSize.item,
      onTap: onTap,
    );
    if (isPortrait) return button;
    return HintLayer(hint: hint, child: button);
  }

  // ── 段内容与换段动画 ──

  /// 段内容外壳：新内容在上、旧段的静态快照压在下面淡出
  Widget _buildSectionArea() {
    final exiting = _exitingContent;

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          _buildSection(animate: true),
          if (exiting != null)
            IgnorePointer(
              child: SlideTransition(
                position: _exitSlide,
                child: FadeTransition(opacity: _exitOpacity, child: exiting),
              ),
            ),
        ],
      ),
    );
  }

  /// [animate] 为 false 时是给退场层拍的静态快照：卡片不播入场动画
  ///
  /// 模组段的快照传 [ _Mods.live] = false + 当前已读条目：退场只为淡出，不再
  /// 重扫目录 / 起 isolate，旧内容也保持离开时的样子
  Widget _buildSection({required bool animate}) {
    final content = switch (_section) {
      1 => _Mods(
        key: animate ? _modsKey : null,
        animate: animate,
        enterEpoch: _sectionEpoch,
        live: animate,
        snapshotEntries: _modEntriesSnapshot,
        initialSelectedIds: VersionSettingPage.debugInitialSelectedModIds,
        onLoaded: _onModsLoaded,
        onEntries: (entries) => _modEntriesSnapshot = entries,
        onSelectionChanged: _onModSelectionChanged,
      ),
      2 => _Cloud(
        animate: animate,
        enterEpoch: _sectionEpoch,
        onOpenCloudSave: _openCloudSave,
      ),
      3 => _About(animate: animate, enterEpoch: _sectionEpoch),
      _ => _Setting(animate: animate, enterEpoch: _sectionEpoch, live: animate),
    };
    return KeyedSubtree(
      key: ValueKey('version-setting-section-$_section'),
      child: content,
    );
  }
}

/// 资源打包（改造前的独立分项，`kDebugMode` 才有）
///
/// 功能还没做：按项目「废弃代码只报告不删除」的规矩原样保留，入口收在身份卡
/// 「更多」菜单里；它仍是完整一页，所以由 `_openPackageTool` 放进弹层展示
class _Package extends StatefulWidget {
  const _Package();

  @override
  State<StatefulWidget> createState() => _PackageState();
}

class _PackageState extends State<_Package> {
  @override
  Widget build(BuildContext context) {
    return ListContentPanel(
      items: [
        ContentPanelModule(title: '打包游戏为整合包', child: Text('todo 打包游戏为整合包')),
      ],
    );
  }
}
