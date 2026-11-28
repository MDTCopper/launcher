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

/// 云存档分项：把原来散在宽屏侧栏 / 身份卡「更多」里的入口收成一个分项
class _Cloud extends StatelessWidget {
  const _Cloud({
    this.animate = true,
    this.enterEpoch = 0,
    required this.onOpenCloudSave,
  });

  /// 卡片是否播入场动画（退场快照传 false）
  final bool animate;

  /// 换项代号：卡片错峰入场按它重播，窗口换档不重播
  final int enterEpoch;

  /// 进云存档页
  final VoidCallback onOpenCloudSave;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VersionSettingCard(
          enterKey: 'cloud-main',
          order: 1,
          animate: animate,
          enterEpoch: enterEpoch,
          title: '云存档',
          subtitle: '把这一版的存档同步到云端；槽位、快照与配额都在云存档页里',
          children: [
            VersionSettingRow(
              title: '同步与槽位',
              description: '这一版存档的上传、历史恢复与配额都在云存档页里',
              narrow: VersionSettingRow.isNarrowLayout(context),
              control: CuButton(
                kind: CuButtonKind.plain,
                label: '打开云存档',
                icon: Icons.cloud_upload_outlined,
                onTap: onOpenCloudSave,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _About extends StatefulWidget {
  const _About({this.animate = true, this.enterEpoch = 0});

  /// 卡片是否播入场动画（退场快照传 false）
  final bool animate;

  /// 换项代号：卡片错峰入场按它重播，窗口换档不重播
  final int enterEpoch;

  @override
  State<StatefulWidget> createState() => _AboutState();
}

class _AboutState extends State<_About> with _VersionFolderActions {
  /// 崩溃日志目录（游戏侧 默认数据目录/crashes）
  String get _crashesPath => _mindustry.crashesPath;

  /// 生成启动脚本：把当前版本的完整启动命令写成 .bat / .sh
  ///
  /// 加载器信息：原版 / Copper Loader（带版本号，loader 文件不在时标出来）
  String get _loaderInfoText {
    if (!_mindustry.isViaLoader) return '原版';
    final loaderPath = LoaderLibrary.usablePath(
      _mindustry.resolvedLauncherPath,
    );
    if (loaderPath == null) return 'Copper Loader（加载器缺失）';
    final version = LoaderLibrary.versionOf(File(loaderPath));
    return version == null ? 'Copper Loader' : 'Copper Loader $version';
  }

  /// 这个版本是不是走加载器、但一个可用的 loader 都找不到
  ///
  /// （库是空的，或记录里那个 loader 文件被删/数据根搬过）
  bool get _isLoaderMissing =>
      _mindustry.isViaLoader &&
      LoaderLibrary.usablePath(_mindustry.resolvedLauncherPath) == null;

  /// 补齐加载器：给已经转成 Copper 的版本重新指一个 loader
  ///
  /// 与「换启动器新建」不是一回事 —— 启动方式不变，只是把缺的文件补上
  Future<void> _repairLoader() async {
    final choice = await pickLoaderChoice(
      context,
      currentLoaderPath: _mindustry.resolvedLauncherPath,
      gameVersion: _mindustry.gameVersionString,
    );
    if (choice == null || !mounted) return;

    // 远程版本：下载进任务抽屉（带进度），下完再指给这个版本
    if (choice.remote case final remote?) {
      addTask(
        LoaderDownloadTask(
          tag: remote.tag,
          url: remote.url,
          afterDownload: _applyLoaderPath,
        ),
      );
      return;
    }

    final loaderPath = await resolveLoaderChoiceLocally(choice);
    if (loaderPath == null) return;
    await _applyLoaderPath(loaderPath);
  }

  /// 把 loader 指给当前版本（补齐加载器与「下完再指」共用）
  Future<void> _applyLoaderPath(String loaderPath) async {
    _mindustry.launcherPath = AppPaths.toStoredPath(loaderPath);
    await config.save();

    final version = LoaderLibrary.versionOf(File(loaderPath));
    addNotice(
      icon: Icons.check,
      title: '加载器已补齐',
      content: version == null
          ? p.basename(loaderPath)
          : 'Copper Loader $version',
    );
    if (mounted) setState(() {});
  }

  /// 给这个版本在桌面建一个「点一下直接进游戏」的快捷方式
  ///
  /// 图标用玩家给版本换的那张（没换过用 jar 里的 logo）
  Future<void> _createDesktopShortcut() async {
    final requested = await ShortcutLaunch.requestPinShortcut(_mindustry);
    if (!mounted) return;
    if (requested) {
      addNotice(
        icon: Icons.check_circle_outline,
        title: '已请求添加到桌面',
        content: '桌面出现「${_mindustry.tag}」后，点它直接启动游戏',
      );
      return;
    }
    addNotice(
      icon: Icons.info_outline,
      title: '这台桌面不支持创建快捷方式',
      content: '可以在桌面编辑里手动添加快捷方式，或换一个桌面试试',
      duration: const Duration(seconds: 10),
    );
  }

  /// Windows：在桌面建一个直达这个版本的 .lnk（图标优先用版本图标）
  Future<void> _createWindowsDesktopShortcut() async {
    try {
      final result = await DesktopShortcut.create(_mindustry);
      if (!mounted) return;
      addNotice(
        icon: Icons.check_circle_outline,
        title: '已创建桌面快捷方式',
        content: result.shortcutPath,
      );
    } catch (error) {
      if (!mounted) return;
      addNotice(
        icon: Icons.close,
        title: '创建快捷方式失败',
        content: removeNewlines('$error'),
      );
    }
  }

  /// 换版本图标：复制进数据根，启动器内显示与之后创建的桌面图标都用它
  Future<void> _changeVersionIcon() async {
    final path = await PathSelector.selectFile(
      confirmButtonText: '使用这张图',
      acceptedTypeGroups: const [
        XTypeGroup(label: '图片', extensions: ['png', 'jpg', 'jpeg', 'webp']),
      ],
    );
    if (path == null || !mounted) return;
    try {
      await VersionIconStorage.save(_mindustry, path);
      await config.save();
    } catch (e) {
      addNotice(icon: Icons.close, title: '更换图标失败', content: '读不了这张图片，换一张试试');
      debugPrint('更换版本图标失败：$e');
      return;
    }
    if (!mounted) return;
    setState(() {});
    addNotice(
      icon: Icons.check,
      title: '版本图标已更新',
      content: '启动器里会立刻用这张图；桌面图标在下次创建时使用',
    );
  }

  /// 恢复默认图标（品牌图）
  Future<void> _resetVersionIcon() async {
    await VersionIconStorage.clear(_mindustry);
    await config.save();
    if (!mounted) return;
    setState(() {});
    addNotice(icon: Icons.check, title: '已恢复默认图标', content: '版本图标回到品牌图');
  }

  /// 以当前版本为模板新建变体（流程见 createVersionVariant）
  ///
  /// 当前页只认 [_mindustry]，新版本会出现在版本列表里，所以这里不用刷新
  Future<void> _createVariant() async {
    await createVersionVariant(source: _mindustry, context: context);
  }

  /// 换一种启动方式，以当前版本为模板新建一个版本
  ///
  /// 启动器与 loader 的选择在 [_LauncherVariantButton] 的菜单里完成，这里只负责建版本；
  /// [pendingLoader] 是选了远程 loader 时那个还在后台下载的任务（弹窗先开、点创建时等它）
  Future<void> _createVariantWithLauncher({
    required LauncherType launcher,
    String? loaderPath,
    LoaderDownloadTask? pendingLoader,
  }) async {
    if (!mounted) return;
    await createVersionVariant(
      source: _mindustry,
      context: context,
      launcher: launcher,
      launcherPath: loaderPath == null
          ? null
          : AppPaths.toStoredPath(loaderPath),
      pendingLoader: pendingLoader,
      tagSuffix: launcher == LauncherType.copper ? 'Copper' : '原版',
      dialogTitle: '换启动器新建',
    );
  }

  /// 导入资源：逐个识别 jar/mod/地图/蓝图 文件并导入
  Future<void> _importResources({required bool batch}) async {
    const typeGroups = [
      XTypeGroup(label: '支持的文件', extensions: ['jar', 'zip', 'msav', 'msch']),
    ];
    final paths = batch
        ? await PathSelector.selectFiles(acceptedTypeGroups: typeGroups)
        : [
            await PathSelector.selectFile(acceptedTypeGroups: typeGroups),
          ].whereType<String>().toList();
    if (paths.isEmpty) return;
    if (!mounted) return;
    showResourceImporter(paths, mindustry: _mindustry);
  }

  /// 收藏 / 取消收藏当前版本
  void _toggleLike() {
    setState(() {
      _mindustry.like = !_mindustry.like;
      config.save();
    });
  }

  /// 删除当前版本：统一走 [VersionOptions.deleteVersion]（含共享 jar 检查）
  void _deleteVersion() {
    final tag = _mindustry.tag;
    showConfirmationPopup(
      context: context,
      type: ConfirmationType.warning,
      title: '确定删除 [$tag]？',
      content: '[$tag] 的游戏文件与它的存档 / mod / 整合包 / 蓝图 / 地图都会被删除',
      action: () async {
        final deleted = await config.versionOptions.deleteVersion(_mindustry);
        if (!deleted) {
          addNotice(icon: Icons.close, title: '删除失败', content: '无法删除游戏文件');
          return;
        }
        await config.save();
        if (mounted) Navigator.pop(context); // 版本设置页关闭，回到版本列表
      },
    );
  }

  /// 查看崩溃日志：打开崩溃日志所在文件夹
  Future<void> _viewCrashLogs() async {
    if (!(await Directory(_crashesPath).exists())) {
      addNotice(
        icon: Icons.info_outline,
        title: '暂无崩溃日志',
        content: '崩溃日志目录尚不存在',
      );
      return;
    }
    PathSelector.openFolder(_crashesPath);
  }

  /// 导出崩溃日志：将崩溃日志目录复制到用户选择的位置
  Future<void> _exportCrashLogs() async {
    final source = Directory(_crashesPath);
    if (!(await source.exists())) {
      addNotice(
        icon: Icons.info_outline,
        title: '暂无崩溃日志',
        content: '崩溃日志目录尚不存在',
      );
      return;
    }
    final target = await PathSelector.selectDirectory(
      confirmButtonText: '导出到此',
    );
    if (target == null || !mounted) return;
    try {
      // 复制到目标下的 crashes 子目录，避免与目标目录内已有文件混在一起
      final targetCrashes = Directory(p.join(target, 'crashes'));
      if (!(await targetCrashes.exists())) {
        await targetCrashes.create(recursive: true);
      }
      await for (final entity in source.list()) {
        if (entity is File) {
          await entity.copy(
            p.join(targetCrashes.path, p.basename(entity.path)),
          );
        }
      }
      addNotice(
        icon: Icons.check_circle_outline,
        title: '导出成功',
        content: '已导出到 $target',
      );
    } catch (e) {
      addNotice(icon: Icons.close, title: '导出失败', content: '复制崩溃日志时出错');
      debugPrint('导出崩溃日志失败：$e');
    }
  }

  /// 设置行：标题 + 最多两行说明 + 右侧控件；窄布局一律上下
  Widget _buildRow({
    required String title,
    String description = '',
    required Widget control,
    double? controlWidth,
    double controlMinWidth = 110,
    bool stacked = false,
    String? controlKind,
    bool? stretchControl,
  }) {
    return VersionSettingRow(
      title: title,
      description: description,
      control: control,
      controlWidth: controlWidth,
      controlMinWidth: controlMinWidth,
      stacked: stacked ? true : null,
      narrow: VersionSettingRow.isNarrowLayout(context),
      controlKind: controlKind,
      stretchControl: stretchControl,
    );
  }

  /// 只读值：右对齐的单行文本（路径 / 时间这类不承载操作的字段）
  Widget _buildReadOnlyText(String value) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Align(
      alignment: Alignment.centerRight,
      child: Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.right,
        style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
      ),
    );
  }

  /// 动作行：右侧一个铜按钮，按钮宽度按内容走
  Widget _buildActionRow({
    required String title,
    String description = '',
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    bool danger = false,
    bool enabled = true,
  }) {
    return _buildRow(
      title: title,
      description: description,
      control: CuButton(
        kind: CuButtonKind.plain,
        label: label,
        icon: icon,
        danger: danger,
        enabled: enabled,
        onTap: onTap,
      ),
    );
  }

  /// 版本信息卡的设置行：名称 / 添加时间 / 加载器 / 收藏 / 删除
  List<Widget> _buildVersionInfoRows() {
    final loaderMissing = _isLoaderMissing;
    return [
      _buildActionRow(
        title: '版本名称',
        description: '改的是这个版本在启动器里的显示名，版本文件夹会一起重命名',
        label: '重命名',
        icon: Icons.drive_file_rename_outline,
        onTap: _changeVersionTag,
      ),
      _buildRow(
        title: '添加时间',
        control: _buildReadOnlyText(
          _mindustry.addTime.toString().split('.').first,
        ),
      ),
      _buildRow(
        title: '模组加载器',
        description: loaderMissing
            ? '加载器文件缺失，这个版本暂时起不来；点右侧补齐一个可用版本'
            : '启动时加载 Copper Loader；原版版本不经过加载器',
        control: loaderMissing
            ? CuButton(
                kind: CuButtonKind.plain,
                label: '补齐加载器',
                icon: Icons.build_circle_outlined,
                onTap: _repairLoader,
              )
            : _buildReadOnlyText(_loaderInfoText),
      ),
      _buildRow(
        title: '收藏',
        control: CuSwitch(
          value: _mindustry.like,
          onChanged: (_) => _toggleLike(),
        ),
        controlMinWidth: 52,
      ),
      _buildActionRow(
        title: '删除版本',
        description: '删除游戏文件与它的存档 / 模组 / 整合包 / 蓝图 / 地图，不可恢复',
        label: '删除',
        icon: Icons.delete_outline,
        danger: true,
        onTap: _deleteVersion,
      ),
    ];
  }

  /// 快捷方式卡：数据文件夹合并成一行（行内多个文字按钮），再加快捷方式 / 存档导入
  List<Widget> _buildShortcutRows() {
    Widget folderButton(String label, IconData icon, String path) {
      return CuButton(
        kind: CuButtonKind.plain,
        label: label,
        icon: icon,
        onTap: () => _openFolder(path),
      );
    }

    final rows = <Widget>[
      _buildRow(
        title: '数据文件夹',
        description: '存档 / 地图 / 蓝图 / 模组，点按钮直接打开对应目录',
        controlMinWidth: 350,
        control: Wrap(
          spacing: AppSpacing.related,
          runSpacing: AppSpacing.tight,
          children: [
            folderButton('存档', Icons.save_outlined, _mindustry.savesPath),
            folderButton('地图', Icons.map_outlined, _mindustry.mapsPath),
            folderButton('蓝图', Icons.paste, _mindustry.schematicsPath),
            _ModsFolderButton(
              mindustry: _mindustry,
              icon: LineIcons.puzzlePiece,
              label: '模组',
              onPick: (path, _) => _openFolder(path),
            ),
          ],
        ),
      ),
      if (!isDesktop)
        _buildActionRow(
          title: '创建桌面快捷方式',
          label: '创建',
          icon: Icons.add_to_home_screen,
          onTap: _createDesktopShortcut,
        ),
      if (isDesktop && Platform.isWindows)
        _buildActionRow(
          title: '创建桌面快捷方式',
          label: '创建',
          icon: Icons.add_to_home_screen,
          onTap: _createWindowsDesktopShortcut,
        ),
      if (LocalSaveImport.canImport(_mindustry))
        _buildActionRow(
          title: '导入本机存档',
          description: '把本机共享数据里的存档 / 地图 / 蓝图 / 模组搬进隔离版本，同名覆盖',
          label: '导入',
          icon: Icons.download_for_offline_outlined,
          onTap: _importLocalSaves,
        ),
    ];
    return rows;
  }

  /// 诊断卡：崩溃日志的查看与导出合并成一行
  List<Widget> _buildCrashLogRows() {
    return [
      _buildRow(
        title: '崩溃日志',
        description: '日志在游戏默认数据目录的 crashes 文件夹里',
        controlMinWidth: 230,
        control: Wrap(
          spacing: AppSpacing.related,
          runSpacing: AppSpacing.tight,
          children: [
            CuButton(
              kind: CuButtonKind.plain,
              label: '查看',
              icon: Icons.broken_image_outlined,
              onTap: _viewCrashLogs,
            ),
            CuButton(
              kind: CuButtonKind.plain,
              label: '导出',
              icon: Icons.file_copy,
              onTap: _exportCrashLogs,
            ),
          ],
        ),
      ),
    ];
  }

  /// 版本图标卡：换图 / 回默认
  List<Widget> _buildIconRows() {
    return [
      _buildActionRow(
        title: '自定义图标',
        description: '选择一张图片作为这个版本在启动器里的图标',
        label: '更换图标',
        icon: Icons.image_outlined,
        onTap: _changeVersionIcon,
      ),
      _buildActionRow(
        title: '恢复默认',
        label: '默认图标',
        icon: Icons.settings_backup_restore,
        enabled: _mindustry.iconPath != null,
        onTap: _resetVersionIcon,
      ),
    ];
  }

  /// 变体卡：复制记录新建 / 换启动器新建
  List<Widget> _buildVariantRows() {
    return [
      _buildActionRow(
        title: '新建变体',
        description: '复制版本记录新建一个版本，可分别勾选继承模组 / 存档 / 地图 / 蓝图 / 游戏设置',
        label: '新建变体',
        icon: Icons.copy_all,
        onTap: _createVariant,
      ),
      _buildRow(
        title: '换启动器新建',
        description: '以另一种启动方式（原版 / Copper）新建版本，当前版本不变',
        control: _LauncherVariantButton(
          mindustry: _mindustry,
          onPick: (launcher, loaderPath, pendingLoader) =>
              _createVariantWithLauncher(
                launcher: launcher,
                loaderPath: loaderPath,
                pendingLoader: pendingLoader,
              ),
        ),
      ),
    ];
  }

  /// 导入资源：单文件 / 批量合并成一行
  List<Widget> _buildImportRows() {
    if (!_mindustry.supportsResourceImport) return const [];
    return [
      _buildRow(
        title: '导入资源',
        description: '选单个文件，或一次批量导入；支持 jar / zip / msav / msch',
        controlMinWidth: 250,
        control: Wrap(
          spacing: AppSpacing.related,
          runSpacing: AppSpacing.tight,
          children: [
            CuButton(
              kind: CuButtonKind.plain,
              label: '选择文件',
              icon: Icons.layers_outlined,
              onTap: () => _importResources(batch: false),
            ),
            CuButton(
              kind: CuButtonKind.plain,
              label: '批量导入',
              icon: Icons.folder_outlined,
              onTap: () => _importResources(batch: true),
            ),
          ],
        ),
      ),
    ];
  }

  /// 导出资源：存档 / 地图 / 模组 / 蓝图合并成一行
  List<Widget> _buildExportRows() {
    Widget exportButton(String label, IconData icon, String path, String sub) {
      return CuButton(
        kind: CuButtonKind.plain,
        label: label,
        icon: icon,
        onTap: () => _exportFolder(path, sub),
      );
    }

    return [
      _buildRow(
        title: '导出资源',
        description: '复制到所选目录下的同名子目录，不会和目标里已有文件混淆',
        controlMinWidth: 350,
        control: Wrap(
          spacing: AppSpacing.related,
          runSpacing: AppSpacing.tight,
          children: [
            exportButton('存档', Icons.save, _mindustry.savesPath, 'saves'),
            exportButton('地图', Icons.map_outlined, _mindustry.mapsPath, 'maps'),
            exportButton(
              '蓝图',
              Icons.paste,
              _mindustry.schematicsPath,
              'schematics',
            ),
            exportButton(
              '模组',
              Icons.extension_outlined,
              _mindustry.modsPaths.first,
              'mods',
            ),
          ],
        ),
      ),
    ];
  }

  /// 把本机共享数据目录里的存档 / 地图 / 蓝图一键导进这个隔离版本（**覆盖同名**）
  ///
  /// 破坏性动作：先让用户确认（弹窗里写清源、目标、覆盖范围），跑完给一条带条数的通知
  Future<void> _importLocalSaves() async {
    final source = LocalSaveImport.sourcePath();
    if (source == null || source.trim().isEmpty) {
      addNotice(icon: Icons.close, title: '导入失败', content: '拿不到本机共享数据目录');
      return;
    }

    final kinds = LocalSaveImport.defaultKinds
        .map((kind) => kind.label)
        .join('、');
    showConfirmationPopup(
      context: context,
      type: ConfirmationType.warning,
      title: '把本机存档导入 [${_mindustry.tag}] ？',
      content:
          '从：$source\n'
          '到：${_mindustry.dataPath}\n\n'
          '会导入$kinds，同名文件直接覆盖；'
          '这个版本里不同名的旧文件会留着。游戏设置不在其中（按设备各留）。',
      action: () async {
        final report = await LocalSaveImport.run(version: _mindustry);
        if (report == null) {
          addNotice(icon: Icons.close, title: '导入失败', content: '这个版本不能导入本机存档');
          return;
        }
        addNotice(
          icon: Icons.download_done,
          title: report.total == 0 ? '没找到可导入的内容' : '已导入本机存档',
          content: report.summary,
        );
        if (mounted) setState(() {});
      },
    );
  }

  void _changeVersionTag() async {
    final tag = await showAnimatedDialog<String>(
      context: context,
      pageBuilder: (_, _, _) => TagInputDialog(
        title: '修改版本名称',
        label: '版本标签',
        defaultText: _mindustry.tag,
        validate: (tag) {
          final e = WindowsFileNameValidator.tagValidate(tag);
          if (e != null) return e;
          if (tag == _mindustry.tag) return null; // 原名不判重
          final fold = config.versionOptions.versionFolds.firstWhere(
            (fold) => fold.versions.contains(_mindustry),
            orElse: () => VersionFold(tag: '', path: '', versions: []),
          );
          if (fold.versions.any((v) => v != _mindustry && v.tag == tag)) {
            return '该版本名称已存在';
          }
          return null;
        },
      ),
    );
    if (tag == null || tag == _mindustry.tag || !mounted) return;

    final oldFolder = _mindustry.foldPath;
    // fold 目录算新路径用解析形态；记录里的 [Mindustry.path] 保持记录形态不动
    final newFolder = p.join(_mindustry.resolvedPath, tag);
    final folderExists = await Directory(oldFolder).exists();
    if (folderExists && oldFolder != newFolder) {
      final newFolderExists = await Directory(newFolder).exists();
      if (newFolderExists) {
        addNotice(icon: Icons.close, title: '重命名失败', content: '目标文件夹已存在');
        return;
      }
      try {
        await Directory(oldFolder).rename(newFolder);
      } catch (e) {
        addNotice(icon: Icons.close, title: '重命名失败', content: '无法重命名版本文件夹');
        debugPrint('重命名版本文件夹失败：$e');
        return;
      }
      // 本体在旧文件夹内时，记录跟着挪到新位置（比较与计算都用绝对路径，
      // 存回去仍走记录形态）
      final bodyPath = _mindustry.resolvedJarPath;
      if (p.isWithin(oldFolder, bodyPath)) {
        _mindustry.jarPath = AppPaths.toStoredPath(
          p.join(newFolder, p.relative(bodyPath, from: oldFolder)),
        );
      }
    }

    setState(() => _mindustry.tag = tag);
    PageTopBar.of(context).setSuffix(tag);
    await config.save();
  }

  @override
  Widget build(BuildContext context) {
    final importable = _mindustry.supportsResourceImport;
    final shortcutRows = _buildShortcutRows();
    final resourceRows = [..._buildImportRows(), ..._buildExportRows()];
    final infoRows = _buildVersionInfoRows();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VersionSettingCard(
          enterKey: 'about-shortcuts',
          order: 1,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '快捷方式',
          subtitle: '一键打开这个版本的各个数据文件夹；隔离版本还能把本机存档搬进来',
          // 数据文件夹一行一组，桌面快捷方式 / 导入本机存档一组
          dividerAfter: const {0},
          children: shortcutRows,
        ),
        VersionSettingCard(
          enterKey: 'about-resources',
          order: 2,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '资源导入导出',
          subtitle: importable
              ? '支持导入游戏地图、蓝图和模组；桌面端也可以把文件直接拖进窗口'
              : '该版本不支持导入资源：v126 之前的版本无法指定游戏数据目录，资源游戏目前未适配',
          // 导入一行、导出一行
          dividerAfter: importable ? const {0} : const {},
          children: resourceRows,
        ),
        VersionSettingCard(
          enterKey: 'about-icon',
          order: 3,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '版本图标',
          subtitle: '启动器内与之后创建的桌面图标都用这张图',
          children: _buildIconRows(),
        ),
        VersionSettingCard(
          enterKey: 'about-variant',
          order: 4,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '新建变体',
          subtitle: '游戏本体共用，新版本默认开启存档隔离；继承项在弹窗里勾选',
          children: _buildVariantRows(),
        ),
        VersionSettingCard(
          enterKey: 'about-diagnostics',
          order: 5,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '诊断',
          subtitle: '崩溃日志的查看与导出；日志落在游戏默认数据目录的 crashes 里',
          children: _buildCrashLogRows(),
        ),
        VersionSettingCard(
          enterKey: 'about-info',
          order: 6,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '版本信息',
          subtitle: '名称、加载器与收藏状态；删除版本作为危险动作放在最后',
          // 四条信息一组，删除单独一组
          dividerAfter: const {3},
          children: infoRows,
        ),
      ],
    );
  }
}

class _Setting extends StatefulWidget {
  const _Setting({this.animate = true, this.enterEpoch = 0, this.live = true});

  /// 卡片是否播入场动画（退场快照传 false）
  final bool animate;

  /// 换段代号：卡片错峰入场按它重播
  final int enterEpoch;

  /// 是否是真正在用的那一段：退场快照传 false，不读内存、不在 dispose 补存参数
  final bool live;

  @override
  State<StatefulWidget> createState() => _SettingState();
}

class _SettingState extends State<_Setting> {
  LaunchOptions get launchOptions => config.setting.launchOptions;

  bool get isolation => _mindustry.isolation;

  JavaOptions get javaOptions => launchOptions.javaOptions;

  String? get javaSelect {
    final java = _mindustry.java;
    //比较用解析后的路径：记录里可能是相对、也可能是老的绝对路径
    final javaPath = java == null ? null : AppPaths.resolveStoredPath(java);
    final exist = javas.any((it) => it.resolvedPath == javaPath);
    if (exist) {
      return java;
    } else {
      _mindustry.java = null;
      return null;
    }
  }

  List<JavaInfo> get javas => javaOptions.javas;

  Memory get memory {
    if (autoMemory == null) return launchOptions.memory;
    return _mindustry.memory ??= launchOptions.memory;
  }

  bool? get autoMemory => _mindustry.autoMemory;

  bool? get useBetterGPU => _mindustry.useBetterGPU;

  String? get jvmParameter => _mindustry.jvmParameter;

  /// 安卓桥入口只在 Android 语义下出现；测试可用 debugDefaultTargetPlatformOverride 覆盖
  bool get _isAndroidBridge =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Memory freeMemory = Memory(gb: 12);
  static Memory totalMemory = Memory(gb: 16);

  /// 自动分配内存：该版本启用 mod 体积之和（缓存，避免每 5 秒重扫目录）
  int _autoModTotalBytes = 0;

  /// 自动分配内存：当前估算出的分配值（随可用内存刷新）
  Memory _autoMemoryEstimate = const Memory(gb: 1);

  Timer? _getMemoryTimer;
  void _getRam() async {
    final free = await SysInfo.getFreePhysicalMemory();
    freeMemory = Memory(bytes: free);
    final total = await SysInfo.getTotalPhysicalMemory();
    totalMemory = Memory(bytes: total);
    await _loadAutoModTotal();
    await _refreshAutoMemoryEstimate();
    // 页面可能在读内存期间就被换下（换段快照 / 直接关页）：别在 dispose 后再起周期定时器
    if (!mounted) return;
    setState(() {});
    _getMemoryTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      final free = await SysInfo.getFreePhysicalMemory();
      freeMemory = Memory(bytes: free);
      await _refreshAutoMemoryEstimate();
      if (mounted) setState(() {});
    });
  }

  /// 加载该版本启用 mod 的体积之和（自动分配的 mod 依据）
  Future<void> _loadAutoModTotal() async {
    _autoModTotalBytes = await sumEnabledModSizesIn(
      _mindustry.modsPaths,
      settingsPath: _mindustry.settingPath,
    );
  }

  /// 用当前可用内存 + 已缓存的 mod 体积刷新自动分配估算值
  Future<void> _refreshAutoMemoryEstimate() async {
    final available = await SysInfo.getUsablePhysicalMemory();
    _autoMemoryEstimate = AutoMemory.estimate(
      availableBytes: available,
      enabledModTotalBytes: _autoModTotalBytes,
    );
  }

  /// jvm 参数输入框 controller：进入页面时以当前值为初值
  late final TextEditingController jvmParameterController =
      TextEditingController(text: _mindustry.jvmParameter ?? '');

  /// 加载器参数输入框 controller：进入页面时以当前值为初值
  late final TextEditingController loaderArgsController = TextEditingController(
    text: _mindustry.loaderArgs ?? '',
  );

  String _formatRam(double ram) {
    return (ram).toStringAsFixed(1);
  }

  /// JVM 参数写回配置：与加载器参数同款「内容没变就不写」
  ///
  /// 回车与离开页面（dispose）共用这一份；dispose 里不能再 setState
  void _persistJvmParameter() {
    final text = jvmParameterController.text;
    if ((_mindustry.jvmParameter ?? '') == text) return;
    _mindustry.jvmParameter = text;
    config.save();
  }

  /// 加载器参数输入完成后写回配置：空串存 null，免得配置里留个空字段
  void _saveLoaderArgs() {
    final text = loaderArgsController.text.trim();
    _mindustry.loaderArgs = text.isEmpty ? null : text;
    config.save();
  }

  @override
  void initState() {
    super.initState();
    // 退场快照不读内存：只为淡出，不该再起定时器 / 异步读
    if (widget.live) _getRam();
  }

  @override
  void dispose() {
    _getMemoryTimer?.cancel();
    // 内存滑条拖动后的 1s 防抖保存：离开页面时清掉定时器并立刻补一次落盘，
    // 否则切页/关窗前的最后一次拖动会丢（也会给测试留下 pending timer）
    if (saveTimer != null) {
      saveTimer!.cancel();
      saveTimer = null;
      if (widget.live) unawaited(config.save());
    }
    // 填了没回车就离开页面：JVM / 加载器参数都按「与配置不同才补存」处理；
    // 退场快照不留存（它的输入框是旧快照，回写会覆盖用户刚输入的值）
    if (widget.live) {
      _persistJvmParameter();
      if (loaderArgsController.text.trim() != (_mindustry.loaderArgs ?? '')) {
        _saveLoaderArgs();
      }
    }
    jvmParameterController.dispose();
    loaderArgsController.dispose();
    super.dispose();
  }

  /// 设置行：标题 + 最多两行说明 + 右侧控件；窄布局一律上下
  Widget _buildRow({
    required String title,
    String description = '',
    required Widget control,
    double? controlWidth,
    double controlMinWidth = 110,
    bool stacked = false,
    String? controlKind,
    bool? stretchControl,
  }) {
    return VersionSettingRow(
      title: title,
      description: description,
      control: control,
      controlWidth: controlWidth,
      controlMinWidth: controlMinWidth,
      stacked: stacked ? true : null,
      narrow: VersionSettingRow.isNarrowLayout(context),
      controlKind: controlKind,
      stretchControl: stretchControl,
    );
  }

  /// 只读值：右对齐的单行文本
  Widget _buildReadOnlyText(String value) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Align(
      alignment: Alignment.centerRight,
      child: Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.right,
        style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
      ),
    );
  }

  /// 存档隔离：二值开关；Steam 版由 Steam 管，固定只读
  Widget _buildIsolationRow() {
    if (_mindustry.steam) {
      return _buildRow(
        title: '游戏存档隔离',
        description: 'Steam 版的存档位置由 Steam 管理，不能在启动器里改',
        control: _buildReadOnlyText('由 Steam 管理（固定）'),
        controlMinWidth: 140,
      );
    }
    return _buildRow(
      title: '游戏存档隔离',
      description: '给这个版本单独放存档 / 模组 / 地图，和别的版本互不影响',
      control: CuSwitch(
        value: isolation,
        onChanged: (value) {
          setState(() {
            _mindustry.isolation = value;
            config.save();
          });
          // 数据目录跟着开关走，记一条免得事后翻 config 才知道改动何时发生
          addLog(
            .info,
            '[${_mindustry.tag}] 存档隔离${value ? '开启' : '关闭'}，数据目录：${_mindustry.dataPath}',
            tag: 'Version',
          );
        },
      ),
      controlMinWidth: 52,
    );
  }

  /// 游戏 Java：动态运行时列表用下拉，固定枚举才用分段
  Widget _buildJavaRow() {
    if (_mindustry.steam && !_mindustry.isViaLoader) {
      return _buildRow(
        title: '游戏 Java',
        description: 'Steam 版原版固定用 Steam 自带的 Java，不能改',
        control: _buildReadOnlyText('Steam 自带（固定）'),
        controlMinWidth: 140,
      );
    }

    final sorted = javas.toList()
      ..sort((a, b) {
        if (a.version == null || b.version == null) return 0;
        return (b.version ?? 0) - (a.version ?? 0);
      });
    final choices = <_JavaChoice>[
      const _JavaChoice.followSystem(),
      for (final java in sorted)
        if (java.isValid) _JavaChoice.of(java),
    ];

    return _buildRow(
      title: '游戏 Java',
      description: _mindustry.steam
          ? SteamVersion.loaderNeedsFullJdk
          : '选这个版本启动游戏用的 Java 运行时；默认跟随系统已安装的 Java',
      controlWidth: 300,
      // 自定义组合控件：显式声明类别与「可拉伸」，窄屏仍按可拉伸控件上下布局
      controlKind: 'select',
      stretchControl: true,
      control: _JavaSelectField(
        key: const ValueKey('version-setting-java-select'),
        choices: choices,
        value: javaSelect,
        onChanged: (value) {
          setState(() {
            _mindustry.java = value;
            config.save();
          });
        },
      ),
    );
  }

  /// 内存分配：跟随全局 / 自动分配 / 自定义，三态互斥用分项
  Widget _buildMemoryModeRow() {
    final selected = autoMemory == null ? 0 : (autoMemory! ? 1 : 2);
    return _buildRow(
      title: '内存分配',
      description: '跟随全局用启动器设置里的内存；自动分配按可用内存和已启用模组体积估算',
      controlWidth: VersionSettingRow.controlWidthWide,
      control: CuSegment(
        options: const ['跟随全局', '自动分配', '自定义'],
        value: selected,
        onChanged: (index) {
          setState(() {
            _mindustry.autoMemory = switch (index) {
              0 => null,
              1 => true,
              _ => false,
            };
            config.save();
          });
        },
      ),
    );
  }

  Timer? saveTimer;

  /// 自定义内存上限：第二代滑条（两套自绘设计，见 [_MemorySlider]）
  Widget _buildMemorySliderBlock() {
    final divisions = _memoryDivisions();
    final memoryRank = memoryRankList.indexWhere(
      (element) => element >= memory.inGB,
    );
    final memoryValue = (memoryRank / divisions).clamp(0.0, 1.0);

    return Padding(
      key: const ValueKey('version-setting-memory-slider'),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
      child: _MemorySlider(
        value: memoryValue,
        divisions: divisions,
        minLabel: '${memoryRankList.first} GB',
        maxLabel: '${memoryRankList[divisions]} GB',
        onChanged: (value) {
          setState(() {
            final rank = (value * divisions).round().clamp(0, divisions);
            _mindustry.memory = Memory(
              bytes: (memoryRankList[rank] * GB).toInt(),
            );
            saveTimer?.cancel();
            saveTimer = Timer(const Duration(seconds: 1), () {
              config.save();
            });
          });
        },
      ),
    );
  }

  /// 档位数：内存档位表里不超过物理内存的一档
  int _memoryDivisions() {
    var divisions =
        memoryRankList.indexWhere((element) => element >= totalMemory.inGB) - 1;
    if (divisions < 1) divisions = memoryRankList.length - 1;
    return divisions;
  }

  /// 内存占用与分配：一条轨道（复用组件 [CuMemoryUsage]），不再画第二条「系统已用」轨
  Widget _buildMemoryUsage() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    // 单版本 autoMemory 为 null 时跟全局（默认 true）
    final effectiveAuto = autoMemory ?? true;
    // 分配值：自动时用实时估算，手动时用配置值
    final displayedMemory = effectiveAuto ? _autoMemoryEstimate : memory;
    final overLimit = displayedMemory > freeMemory;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.tight,
        children: [
          CuMemoryUsage(
            key: const ValueKey('version-setting-memory-usage'),
            totalGB: totalMemory.inGB,
            usedGB: (totalMemory - freeMemory).inGB,
            allocatedGB: displayedMemory.inGB,
          ),
          if (overLimit)
            Text(
              '当前可用内存仅 ${_formatRam(freeMemory.inGB)} GB',
              style: textTheme.bodySmall?.copyWith(color: colors.error),
            ),
        ],
      ),
    );
  }

  /// 高性能显卡：跟随全局 / 关闭 / 开启，三态互斥用分项
  Widget _buildGpuRow() {
    final selected = useBetterGPU == null ? 0 : (useBetterGPU! ? 2 : 1);
    return _buildRow(
      title: '使用高性能显卡',
      description: '让系统用独立显卡跑游戏；跟随全局沿用启动器里的选择',
      controlWidth: VersionSettingRow.controlWidthWide,
      control: CuSegment(
        options: const ['跟随全局', '关闭', '开启'],
        value: selected,
        onChanged: (index) {
          setState(() {
            _mindustry.useBetterGPU = switch (index) {
              0 => null,
              1 => false,
              _ => true,
            };
            config.save();
          });
        },
      ),
    );
  }

  /// JVM 参数：固定上下布局 + 多行；回车写回，不回车离开页面也会在 dispose 补存
  Widget _buildJvmRow() {
    return _buildRow(
      title: 'JVM 参数',
      description: '额外传给 Java 虚拟机的启动参数；空着就是默认',
      stacked: true,
      control: CuTextField(
        key: const ValueKey('version-setting-jvm-parameter'),
        controller: jvmParameterController,
        hint: '-Xmx2G 这类参数',
        maxLines: 3,
        minLines: 3,
        onSubmitted: (_) => _persistJvmParameter(),
      ),
    );
  }

  /// Copper Loader 参数：就是原来的「加载器参数」（数据键 `loaderArgs` 不变）
  ///
  /// 只有走 Copper 加载器的版本才有这一项；固定上下布局 + 多行
  Widget _buildLoaderArgsRow() {
    return _buildRow(
      title: 'Copper Loader 参数',
      description: '传给 Copper Loader 的额外参数；桌面与安卓桥都会透传',
      stacked: true,
      control: CuTextField(
        key: const ValueKey('version-setting-loader-args'),
        controller: loaderArgsController,
        hint: '额外参数',
        maxLines: 3,
        minLines: 3,
        onSubmitted: (_) => _saveLoaderArgs(),
      ),
    );
  }

  /// 打开安卓桥参数二级页（对话框系统由其它线统一维护，这里只做一个编辑页）
  void _openBridgeParams() {
    showAnimatedDialog<void>(
      context: context,
      pageBuilder: (_, _, _) => Center(
        child: Material(
          color: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520, maxHeight: 600),
            child: _BridgeParamsDialog(version: _mindustry),
          ),
        ),
      ),
    );
  }

  /// 安卓桥参数入口：只在 Android 语义下出现，点开是二级页（对话框）
  Widget _buildAndroidBridgeRow() {
    return _buildRow(
      title: '安卓桥参数',
      description: '仅 Android：桥的渲染后端、logcat 与附加参数',
      controlMinWidth: 110,
      control: CuButton(
        kind: CuButtonKind.plain,
        label: '打开',
        icon: Icons.open_in_new_rounded,
        onTap: _openBridgeParams,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final performanceRows = <Widget>[
      _buildMemoryModeRow(),
      // 只在「自定义」时展开滑条区域；收起后完全不占位
      SizedBox(
        // 单独一层量高度：展开中是过渡高度，收起后是 0
        key: const ValueKey('version-setting-memory-expand-size'),
        child: CuExpand(
          key: const ValueKey('version-setting-memory-expand'),
          expanded: autoMemory == false,
          child: _buildMemorySliderBlock(),
        ),
      ),
      _buildMemoryUsage(),
      _buildGpuRow(),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VersionSettingCard(
          enterKey: 'setting-performance',
          order: 1,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '性能',
          subtitle: '启动时申请多少内存、用哪块显卡，是最高频的两个选择',
          // 内存一组、显卡单独一组
          dividerAfter: {performanceRows.length - 2},
          children: performanceRows,
        ),
        VersionSettingCard(
          enterKey: 'setting-startup',
          order: 2,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '启动选项',
          subtitle: '存档隔离与 Java 运行时；只影响这个版本',
          children: [_buildIsolationRow(), _buildJavaRow()],
        ),
        VersionSettingCard(
          enterKey: 'setting-advanced',
          order: 3,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '高级选项',
          subtitle: '参数类输入集中在这里：JVM、Copper Loader 与安卓桥',
          children: [
            _buildJvmRow(),
            if (_mindustry.isViaLoader) _buildLoaderArgsRow(),
            if (_isAndroidBridge) _buildAndroidBridgeRow(),
          ],
        ),
      ],
    );
  }
}

/// 内存滑条（第二代）：自绘轨道，明确已填充段 + 圆手柄，拖动按内存档位吸附
///
/// 两套设计（[VersionSettingPage.memorySliderStyle] 切换）：
/// - `style 1`（默认）：细轨道 + 已填充段 + 圆手柄，数值放在标题行右侧
/// - `style 2`：手柄上浮数值气泡，标题行右侧不放数值
///
/// 位置按 GB 线性显示；拖动 / 点击横坐标先换成 GB，再吸附到最近的可用档位
/// 自定义内存上限：简单轨道 + 已填充段 + 圆手柄 + 数值
///
/// 回归收敛版：只保留一条轨道、一段填充、一个手柄和右侧数值；
/// 不做第二轨 / 不做气泡 / 不做刻度点。按 GB 线性映射并吸附 [memoryRankList] 档位。
class _MemorySlider extends StatelessWidget {
  const _MemorySlider({
    required this.value,
    required this.divisions,
    required this.minLabel,
    required this.maxLabel,
    required this.onChanged,
  });

  final double value;
  final int divisions;
  final String minLabel;
  final String maxLabel;
  final ValueChanged<double> onChanged;

  static const double trackHeight = 6;
  static const double handleSize = 16;

  double get _ratio => value.clamp(0.0, 1.0);

  int get _rank => divisions <= 0 ? 0 : (_ratio * divisions).round();

  double get _selectedGB =>
      memoryRankList[_rank.clamp(0, memoryRankList.length - 1)];

  double get _minGB => memoryRankList.first;

  double get _maxGB =>
      memoryRankList[divisions.clamp(0, memoryRankList.length - 1)];

  /// 轨道上的显示比例：按 GB 线性，手柄位置与数值直观对应
  double get _visualRatio {
    final span = _maxGB - _minGB;
    if (span <= 0) return 0;
    return ((_selectedGB - _minGB) / span).clamp(0.0, 1.0);
  }

  String get _valueLabel => _selectedGB % 1 == 0
      ? '${_selectedGB.toStringAsFixed(0)} GB'
      : '${_selectedGB.toStringAsFixed(1)} GB';

  /// 点击 / 拖动：横坐标 → GB → 最近的可用档位（吸附）
  void _handleDrag(double dx, double width) {
    if (width <= 0) return;
    final raw = (dx / width).clamp(0.0, 1.0);
    final gb = _minGB + raw * (_maxGB - _minGB);
    var rank = memoryRankList.indexWhere((element) => element >= gb);
    if (rank < 0) rank = memoryRankList.length - 1;
    final clampedRank = rank.clamp(0, divisions);
    onChanged(divisions <= 0 ? 0.0 : clampedRank / divisions);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Column(
      key: const ValueKey('version-setting-memory-slider-design'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        Row(
          spacing: AppSpacing.related,
          children: [
            Expanded(
              child: Text(
                '自定义内存上限',
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.itemPrimary,
                ),
              ),
            ),
            Text(
              _valueLabel,
              key: const ValueKey('version-setting-memory-slider-value'),
              style: textTheme.bodySmall?.copyWith(
                color: colors.itemPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        SizedBox(
          height: 28,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final handleLeft = (_visualRatio * width - handleSize / 2).clamp(
                0.0,
                (width - handleSize).clamp(0.0, width),
              );
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (detail) =>
                    _handleDrag(detail.localPosition.dx, width),
                onHorizontalDragUpdate: (detail) =>
                    _handleDrag(detail.localPosition.dx, width),
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: SizedBox(
                        key: const ValueKey(
                          'version-setting-memory-slider-track',
                        ),
                        height: trackHeight,
                        width: width,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: ColoredBox(
                                color: colors.highBackgroundOnCard,
                              ),
                            ),
                            Positioned(
                              left: 0,
                              top: 0,
                              bottom: 0,
                              width: width * _visualRatio,
                              child: ColoredBox(
                                key: const ValueKey(
                                  'version-setting-memory-slider-fill',
                                ),
                                color: colors.interactive,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: handleLeft,
                      top: (28 - handleSize) / 2,
                      child: Container(
                        key: const ValueKey(
                          'version-setting-memory-slider-handle',
                        ),
                        width: handleSize,
                        height: handleSize,
                        decoration: BoxDecoration(
                          color: colors.interactive,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: colors.cardBackground,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        Row(
          children: [
            Text(
              minLabel,
              style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
            ),
            const Spacer(),
            Text(
              maxLabel,
              style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
            ),
          ],
        ),
      ],
    );
  }
}

/// Java 下拉的一个选项：跟随系统 / 具体一份 Java
class _JavaChoice {
  const _JavaChoice({
    required this.path,
    required this.title,
    required this.type,
    required this.fullPath,
  });

  /// 记录形态路径（与 `_mindustry.java` 同形态）；空串 = 跟随系统
  final String path;

  /// 第一行：`Java 21.0.2` / `跟随系统` / `未知版本`
  final String title;

  /// 类型标签：JDK / JRE / 跟随系统；判断不了为 null
  final String? type;

  /// 完整可执行文件路径（悬停 / 下拉条目第二行展示）
  final String fullPath;

  bool get isFollowSystem => path.isEmpty;

  const _JavaChoice.followSystem()
    : path = '',
      title = '跟随系统',
      type = null,
      fullPath = '';

  factory _JavaChoice.of(JavaInfo java) {
    final full = java.resolvedPath;
    return _JavaChoice(
      path: java.path,
      title: _javaVersionText(full, java.version),
      type: _javaTypeLabel(full),
      fullPath: full,
    );
  }
}

/// 移动端：只显示第一行（版本号 + 类型），不显示路径行、悬停也不出现
bool get _javaShowPathRow {
  if (kIsWeb) return false;
  return defaultTargetPlatform != TargetPlatform.android &&
      defaultTargetPlatform != TargetPlatform.iOS;
}

String _javaVersionText(String resolvedPath, int? major) {
  // 路径里常带完整版本（temurin-21.0.2+13 / jdk-21.0.2 / jre1.8.0_402）；
  // 拿不到就回落到主版本号。补丁号 `_402` 也保留，避免 8u 系列丢信息
  final match = RegExp(r'(\d+\.\d+(?:\.\d+)?(?:_\d+)?)').firstMatch(resolvedPath);
  if (match != null) return 'Java ${match.group(1)}';
  if (major != null) return 'Java $major';
  return '未知版本';
}

/// 类型判断：只按路径能确定的信息判断，判断不了返回 null（只显示版本号）
String? _javaTypeLabel(String resolvedPath) {
  final lower = resolvedPath.toLowerCase().replaceAll(r'\', '/');
  final segments = lower.split('/');
  final hasJre = segments.any(
    (s) => s == 'jre' || s.startsWith('jre-') || RegExp(r'^jre\d').hasMatch(s),
  );
  final hasJdk =
      lower.contains('jdk') ||
      segments.any((s) => s.startsWith('jdk')) ||
      lower.contains('temurin') ||
      lower.contains('adoptium') ||
      lower.contains('zulu') ||
      lower.contains('corretto') ||
      lower.contains('liberica') ||
      lower.contains('graalvm');
  if (hasJre && !hasJdk) return 'JRE';
  if (hasJdk) return 'JDK';
  return null;
}

/// 头尾省略：保留开头与结尾（文件名 / 盘符都在），中间用单个省略号
String _middleEllipsis(
  String text,
  TextStyle style,
  double maxWidth,
  TextScaler textScaler,
) {
  if (text.isEmpty) return text;
  double widthOf(String value) {
    final painter = TextPainter(
      text: TextSpan(text: value, style: style),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  if (maxWidth <= 0 || widthOf(text) <= maxWidth) return text;
  const ellipsis = '…';

  // 尾部优先保住文件名；放得下就连上一级目录（bin\\java.exe）一起保留
  final separators = <int>[
    for (var i = 0; i < text.length; i++)
      if (text[i] == r'\' || text[i] == '/') i,
  ];
  final basenameIndex = separators.isEmpty ? -1 : separators.last;
  var tail = basenameIndex >= 0 ? text.substring(basenameIndex + 1) : text;
  if (separators.length >= 2) {
    final withParent = text.substring(separators[separators.length - 2] + 1);
    if (widthOf('$ellipsis$withParent') <= maxWidth * 0.65) {
      tail = withParent;
    }
  }
  if (tail.isEmpty) tail = text.substring(text.length - 1);

  var best = '$ellipsis$tail';
  var lo = 1;
  var hi = text.length - tail.length - 1;
  while (lo <= hi) {
    final head = (lo + hi) ~/ 2;
    final candidate = '${text.substring(0, head)}$ellipsis$tail';
    if (widthOf(candidate) <= maxWidth) {
      best = candidate;
      lo = head + 1;
    } else {
      hi = head - 1;
    }
  }
  return best;
}

/// 单行头尾省略文本（宽度由 LayoutBuilder 量）
class _MiddleEllipsisText extends StatelessWidget {
  const _MiddleEllipsisText(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveStyle = style ?? DefaultTextStyle.of(context).style;
        final content = _middleEllipsis(
          text,
          effectiveStyle,
          constraints.maxWidth,
          MediaQuery.textScalerOf(context),
        );
        return Text(
          content,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.clip,
          style: effectiveStyle,
        );
      },
    );
  }
}

/// 类型标签（JDK / JRE）：小胶囊，不抢第一行版本号
class _JavaTypeChip extends StatelessWidget {
  const _JavaTypeChip(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: textTheme.labelSmall?.copyWith(color: colors.itemSecondary),
      ),
    );
  }
}

/// 游戏 Java 下拉：头部两行（版本号 + 类型 / 路径），移动端只第一行
///
/// 菜单是锚在头部下方的 [PopupOverlay] 浮层：不参与正文布局，打开不会撑高
/// 所在行 / 卡片；点外部、Esc、鼠标滚轮或页面滚动（锚点位移）会自动收起；
/// 条目也是两行：第一行版本号 + 类型标签，第二行路径（桌面）+ 悬停完整路径
class _JavaSelectField extends StatefulWidget {
  const _JavaSelectField({
    super.key,
    required this.choices,
    required this.value,
    required this.onChanged,
  });

  final List<_JavaChoice> choices;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  State<_JavaSelectField> createState() => _JavaSelectFieldState();
}

class _JavaSelectFieldState extends State<_JavaSelectField> {
  @override
  void dispose() {
    super.dispose();
  }
  final PopupOverlayController _controller = PopupOverlayController();
  bool _open = false;

  _JavaChoice get _selected => widget.choices.firstWhere(
    (choice) => choice.path == (widget.value ?? ''),
    orElse: () => widget.choices.first,
  );

  void _toggle() {
    if (_open) {
      _close();
    } else {
      _openMenu();
    }
  }

  void _openMenu() {
    if (_open) return;
    setState(() => _open = true);
    _controller.open();
  }

  void _close() {
    if (!_open) return;
    setState(() => _open = false);
    _controller.dismiss();
  }

  void _pick(_JavaChoice choice) {
    _close();
    widget.onChanged(choice.isFollowSystem ? null : choice.path);
  }

  Widget _buildMenu(BuildContext context, double anchorWidth) {
    final colors = AppColors.of(context);
    return Material(
      type: MaterialType.transparency,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 320),
        child: Container(
          key: const ValueKey('version-setting-java-menu'),
          width: anchorWidth,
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
                offset: const Offset(0, 6),
              ),
            ],
          ),
          padding: const EdgeInsets.all(AppSpacing.tight),
          child: CuSingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 2,
              children: [
                for (var i = 0; i < widget.choices.length; i++)
                  _buildOption(i),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOption(int index) {
    final colors = AppColors.of(context);
    final choice = widget.choices[index];
    final selected = choice.path == _selected.path;
    return CuPressable(
      key: ValueKey('version-setting-java-option-$index'),
      backgroundColor: selected
          ? colors.interactive.withAlpha(28)
          : Colors.transparent,
      hoverColor: colors.highBackgroundOnCard,
      borderRadius: BorderRadius.circular(AppRadius.control),
      onTap: () => _pick(choice),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.related,
        vertical: AppSpacing.tight,
      ),
      child: _JavaOptionItem(
        choice: choice,
        showPath: _javaShowPathRow,
        selected: selected,
      ),
    );
  }

  Widget _menuAnimation(
    BuildContext context,
    Animation<double> animation,
    Widget child,
    PopupOverlayPlacement? placement,
  ) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final t = Curves.easeOutCubic.transform(animation.value.clamp(0.0, 1.0));
        return Opacity(
          opacity: t,
          child: Transform.scale(
            scaleY: t,
            alignment: Alignment.topCenter,
            child: child,
          ),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopupOverlay(
      controller: _controller,
      animation: _menuAnimation,
      positionDelegate: const _JavaMenuPositionDelegate(gap: 4),
      animationDuration: const Duration(milliseconds: 160),
      dismissOnScrollOutside: true,
      onDismissStart: () {
        if (mounted && _open) setState(() => _open = false);
      },
      onClose: () {
        if (mounted && _open) setState(() => _open = false);
      },
      overlayChildBuilder: (context, anchorRect) =>
          _buildMenu(context, anchorRect.width),
      child: _JavaSelectHead(
        choice: _selected,
        expanded: _open,
        showPath: _javaShowPathRow,
        onTap: _toggle,
      ),
    );
  }
}

/// Java 菜单定位：优先在头部下方展开，放不下翻到上方；宽度对齐头部
class _JavaMenuPositionDelegate extends PopupOverlayPositionDelegate {
  const _JavaMenuPositionDelegate({required this.gap});

  final double gap;

  @override
  Offset getPosition({
    required Rect anchorRect,
    required Offset? position,
    required Size overlaySize,
    required Size childSize,
    required EdgeInsets padding,
  }) {
    var top = anchorRect.bottom + gap;
    if (top + childSize.height > overlaySize.height - padding.bottom) {
      final above = anchorRect.top - gap - childSize.height;
      if (above >= padding.top) top = above;
    }
    top = top
        .clamp(
          padding.top,
          max(
            padding.top,
            overlaySize.height - padding.bottom - childSize.height,
          ),
        )
        .toDouble();
    final left = anchorRect.left
        .clamp(
          padding.left,
          max(
            padding.left,
            overlaySize.width - padding.right - childSize.width,
          ),
        )
        .toDouble();
    return Offset(left, top);
  }

  @override
  bool shouldReposition(PopupOverlayPositionDelegate oldDelegate) =>
      oldDelegate is! _JavaMenuPositionDelegate || oldDelegate.gap != gap;
}
class _JavaSelectHead extends StatefulWidget {
  const _JavaSelectHead({
    required this.choice,
    required this.expanded,
    required this.showPath,
    required this.onTap,
  });

  final _JavaChoice choice;
  final bool expanded;
  final bool showPath;
  final VoidCallback onTap;

  @override
  State<_JavaSelectHead> createState() => _JavaSelectHeadState();
}

class _JavaSelectHeadState extends State<_JavaSelectHead> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final showPath = widget.showPath && widget.choice.fullPath.isNotEmpty;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          key: const ValueKey('version-setting-java-head'),
          duration: const Duration(milliseconds: 140),
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.group,
            vertical: showPath ? 6 : 7,
          ),
          decoration: BoxDecoration(
            color: widget.expanded
                ? colors.lowBackgroundOnCard
                : _hover
                ? colors.highBackgroundOnCard
                : colors.lowBackgroundOnCard,
            borderRadius: BorderRadius.circular(AppRadius.control),
            border: Border.all(
              color: widget.expanded ? colors.interactive : colors.border,
              width: AppBorderWidth.hairline,
            ),
          ),
          child: Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Row(
                      spacing: AppSpacing.tight,
                      children: [
                        Flexible(
                          child: Text(
                            widget.choice.title,
                            key: const ValueKey('version-setting-java-title'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium?.copyWith(
                              color: colors.itemPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (widget.choice.type != null)
                          _JavaTypeChip(
                            widget.choice.type!,
                            key: const ValueKey('version-setting-java-type'),
                          ),
                      ],
                    ),
                    if (showPath)
                      HintLayer(
                        hint: widget.choice.fullPath,
                        child: _MiddleEllipsisText(
                          widget.choice.fullPath,
                          key: const ValueKey('version-setting-java-path'),
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.itemHint,
                          ),
                        ),
                      )
                    else
                      const SizedBox.shrink(),
                  ],
                ),
              ),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: AppIconSize.inline,
                color: colors.itemHint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 下拉菜单条目：两行（版本号 + 类型 / 路径），路径只在桌面显示
class _JavaOptionItem extends StatelessWidget {
  const _JavaOptionItem({
    required this.choice,
    required this.showPath,
    this.selected = false,
  });

  final _JavaChoice choice;
  final bool showPath;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final showPath = this.showPath && choice.fullPath.isNotEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 1,
      children: [
        Row(
          spacing: AppSpacing.tight,
          children: [
            Flexible(
              child: Text(
                choice.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium?.copyWith(
                  color: selected ? colors.interactive : colors.itemPrimary,
                  fontWeight: selected ? FontWeight.w600 : null,
                ),
              ),
            ),
            if (choice.type != null) _JavaTypeChip(choice.type!),
          ],
        ),
        if (showPath)
          HintLayer(
            hint: choice.fullPath,
            child: _MiddleEllipsisText(
              choice.fullPath,
              style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
            ),
          )
        else
          const SizedBox.shrink(),
      ],
    );
  }
}

class _ModsFolderButton extends StatefulWidget {
  const _ModsFolderButton({
    required this.mindustry,
    required this.icon,
    required this.label,
    required this.onPick,
  });

  final Mindustry mindustry;
  final IconData icon;
  final String label;

  /// 选中目录后回调：`(目录绝对路径, 建议的导出名)`
  final void Function(String path, String name) onPick;

  @override
  State<_ModsFolderButton> createState() => _ModsFolderButtonState();
}

class _ModsFolderButtonState extends State<_ModsFolderButton> {
  @override
  Widget build(BuildContext context) {
    final modsPaths = widget.mindustry.modsPaths;

    return IconTextButton(
      icon: widget.icon,
      content: widget.label,
      onTap: modsPaths.length <= 1
          ? () => widget.onPick(modsPaths.first, 'mods')
          : () => _showAdaptiveMenuBelow(
              context,
              [
                ContextMenuAction(
                  icon: Icons.extension_outlined,
                  label: 'Copper',
                  onSelected: () => widget.onPick(modsPaths[0], 'copper-mods'),
                ),
                ContextMenuAction(
                  icon: Icons.widgets_outlined,
                  label: '原版',
                  onSelected: () => widget.onPick(modsPaths[1], 'mods'),
                ),
              ],
            ),
    );
  }
}

/// 「换启动器新建」按钮：点击弹菜单选启动器（原版 / Copper）
///
/// 选 Copper 后弹**加载器选择页**（库内已有的直接复用、远程的下载进库、
/// 也可以选本地 jar）；选完 loader 就进新建变体的弹窗 —— **远程 loader 的下载
/// 不在这里等**（任务在后台跑，用户可以先填名字与继承，点「创建」时创建流程会等它）；
/// loader 最低兼容 Mindustry v146（[Mindustry.loaderMinRelease]），版本不够只提示不往下走
class _LauncherVariantButton extends StatefulWidget {
  const _LauncherVariantButton({required this.mindustry, required this.onPick});

  final Mindustry mindustry;

  /// 选好了：`(启动器, 库内路径, 还在下载的 loader 任务)`
  ///
  /// 选了远程 loader 时前两个是 `(copper, null)`，路径要等任务下完才知道
  final void Function(
    LauncherType launcher,
    String? loaderPath,
    LoaderDownloadTask? pendingLoader,
  )
  onPick;

  @override
  State<_LauncherVariantButton> createState() => _LauncherVariantButtonState();
}

class _LauncherVariantButtonState extends State<_LauncherVariantButton> {
  @override
  Widget build(BuildContext context) {
    return IconTextButton(
      icon: Icons.extension_outlined,
      content: '换启动器新建',
      onTap: () => _showAdaptiveMenuBelow(
        context,
        [
          ContextMenuAction(
            icon: Icons.rocket_launch_outlined,
            label: '原版',
            onSelected: () => widget.onPick(LauncherType.mindustry, null, null),
          ),
          ContextMenuAction(
            icon: Icons.extension_outlined,
            label: 'Copper',
            onSelected: () => _chooseLoaderAndPick(),
          ),
        ],
      ),
    );
  }

  /// 走 Copper：先提醒版本可能不兼容（不拦，选择页里会按适配表逐项标注），再弹加载器选择页
  Future<void> _chooseLoaderAndPick() async {
    if (!widget.mindustry.supportsLoader) {
      addNotice(
        icon: Icons.warning_amber_outlined,
        title: '版本可能不兼容',
        content:
            'Copper 加载器最低兼容 Mindustry v${Mindustry.loaderMinRelease}，'
            '这个版本是 ${widget.mindustry.release}',
      );
    }

    final choice = await pickLoaderChoice(
      context,
      currentLoaderPath: widget.mindustry.resolvedLauncherPath,
      gameVersion: widget.mindustry.gameVersionString,
    );
    if (choice == null || !mounted) return;

    // 远程版本：**不在这里等** —— 任务在后台下（进抽屉、带进度），立刻进新建变体
    // 弹窗让用户先填名字与继承；点「创建」时创建流程会等它（见 createVersionVariant）
    if (choice.remote case final remote?) {
      final task = LoaderDownloadTask(tag: remote.tag, url: remote.url);
      addTask(task);
      widget.onPick(LauncherType.copper, null, task);
      return;
    }

    final loaderPath = await resolveLoaderChoiceLocally(choice);
    if (loaderPath == null) return;
    widget.onPick(LauncherType.copper, loaderPath, null);
  }
}

class _Mods extends StatefulWidget {
  const _Mods({
    super.key,
    this.animate = true,
    this.enterEpoch = 0,
    this.onLoaded,
    this.live = true,
    this.snapshotEntries = const [],
    this.initialSelectedIds = const [],
    this.onEntries,
    this.onSelectionChanged,
  });

  /// 卡片是否播入场动画（退场快照传 false）
  final bool animate;

  /// 换段代号：卡片错峰入场按它重播
  final int enterEpoch;

  /// 读完模组后回报条数：身份卡的分段标签用
  final ValueChanged<int>? onLoaded;

  /// 是否真的去扫模组目录：退场快照传 false，只做静态展示
  final bool live;

  /// [live] 为 false 时直接展示的条目（调用方手里的最后一份）
  final List<_ModEntry> snapshotEntries;

  /// 进段时预置的选中模组内部名（探针用）
  final List<String> initialSelectedIds;

  /// 选中数量变化：页面据此显示 / 收起批量浮窗
  final ValueChanged<int>? onSelectionChanged;

  /// 读完 / 删除后把最新条目交给页面，供之后的退场快照复用
  final ValueChanged<List<_ModEntry>>? onEntries;

  @override
  State<StatefulWidget> createState() => _ModsState();
}

/// 单个已安装模组条目
class _ModEntry {
  /// 模组文件实际路径（启用态为 mods/xx.jar，禁用态为 mods/xx.jar.disable）
  String filePath;

  /// 模组元数据（从 jar/zip 内 mod.json / mod.hjson / copper.mod.json 解析，含图标）
  final Mod mod;

  /// 是否启用（settings `mod-<name>-enabled`，缺省 true）
  bool enabled;

  /// 是不是加载器的核心模组（`copper-core.jar`）：不能禁用、不能删
  final bool isCoreMod;

  _ModEntry({
    required this.filePath,
    required this.mod,
    required this.enabled,
    this.isCoreMod = false,
  });
}

/// 读取候选模组（`Isolate.run` 入口）：只吃路径，不碰 `config` / 版本对象
///
/// `Isolate.run` 的闭包里不能调实例方法（会捕获 `this`），所以这里是顶层函数；
/// 读 jar/zip 与解析元数据沿用改造前的 [FileReader]，启用状态取 settings.bin
/// 的 `mod-<internalName>-enabled`（缺省 true，`.disable` 文件名兜底）
Future<List<_ModEntry>> _scanMods(
  List<String> candidatePaths,
  String settingsPath,
) async {
  // settings.bin 里的启用状态；读不出来时按全部缺省处理（默认启用）
  var settingsStates = <String, bool>{};
  try {
    settingsStates = MindustrySettings.fromFile(settingsPath).modStates;
  } catch (e) {
    debugPrint('读取模组启用状态失败：$e');
  }

  final entries = <_ModEntry>[];
  for (final filePath in candidatePaths) {
    final fileName = p.basename(filePath);
    final disabled = fileName.endsWith('.disable');
    final baseName = disabled
        ? fileName.substring(0, fileName.length - '.disable'.length)
        : fileName;

    final reader = await FileReader.fromPath(filePath);
    final mod = reader.mod;
    if (mod == null) continue;

    entries.add(
      _ModEntry(
        filePath: filePath,
        mod: mod,
        enabled: settingsStates[mod.internalName] ?? !disabled,
        isCoreMod: baseName.startsWith('copper-core'),
      ),
    );
  }
  return entries;
}

/// 模组分类
enum _ModCategory { all, enabled, disabled }

class _ModsState extends State<_Mods> with SingleTickerProviderStateMixin {
  /// 骨架让位：读完只留 100ms（比换段快，避免真实行被骨架盖住）
  static const Duration _skeletonExitDuration = Duration(milliseconds: 100);

  /// 行入场：240ms，首行延迟 40ms、逐行再错开 32ms
  static const Duration _rowEnterDuration = Duration(milliseconds: 240);
  static const int _rowEnterBaseDelayMs = 40;
  static const int _rowEnterStepDelayMs = 32;

  List<_ModEntry> _entries = [];
  bool _loading = true;

  /// 骨架行数：列完目录就按 `min(候选数, 6)` 定下来，读完前后不跳
  int _skeletonCount = 6;

  /// 读取代数：拆树 / 重读时让上一轮结果作废
  int _readGeneration = 0;

  /// 搜索关键字
  String _searchText = '';

  /// 分类过滤
  _ModCategory _category = _ModCategory.all;

  /// Copper 独立筛选（与 [\_category] 叠加）
  bool _copperOnly = false;

  /// 选中模组的内部名集合（多选）
  final Set<String> _selectedIds = {};

  /// 搜索框 controller
  final TextEditingController _searchController = TextEditingController();

  /// 骨架退场：读完把静态骨架快照压在真实行下面淡出，播完即摘
  late final AnimationController _skeletonExit;
  late final CurvedAnimation _skeletonExitCurve;
  late final Animation<double> _skeletonOpacity;
  Widget? _skeletonSnapshot;

  @override
  void initState() {
    super.initState();
    _skeletonExit = AnimationController(
      vsync: this,
      duration: _skeletonExitDuration,
    )..addStatusListener(_onSkeletonExitStatus);
    _skeletonExitCurve = CurvedAnimation(
      parent: _skeletonExit,
      curve: Curves.easeOutCubic,
    );
    _skeletonOpacity = ReverseAnimation(_skeletonExitCurve);
    if (!widget.live) {
      // 退场快照：不重扫目录 / 不起 isolate，直接用调用方手里的最后一份条目
      _entries = List<_ModEntry>.of(widget.snapshotEntries);
      _loading = false;
      return;
    }
    _selectedIds.addAll(widget.initialSelectedIds);
    if (_selectedIds.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _notifySelection());
    }
    _loadMods();
  }

  @override
  void dispose() {
    _readGeneration++;
    _skeletonSnapshot = null;
    _skeletonExit
      ..removeStatusListener(_onSkeletonExitStatus)
      ..dispose();
    _skeletonExitCurve.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// 选中集合变化后通知页面（批量浮窗显隐）
  void _notifySelection() {
    if (!mounted) return;
    widget.onSelectionChanged?.call(_selectedIds.length);
  }

  /// 骨架播完就把快照摘掉，读取中的循环呼吸也随骨架换下而停
  void _onSkeletonExitStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    if (_skeletonSnapshot == null) return;
    if (!mounted) return;
    setState(() => _skeletonSnapshot = null);
  }

  /// 模组目录：走加载器时 Copper 原生模组在 `<数据目录>/copper/mods`，
  /// 原版模组仍在 `<数据目录>/mods`（加载器两个目录都扫）
  List<String> get _modsPaths => _mindustry.modsPaths;

  /// 扫描模组目录：先列候选文件（异步 I/O）定骨架行数，再把读 jar / 解压 /
  /// 解析元数据整段放到 isolate；失败退回主线程，页面不会停在骨架
  Future<void> _loadMods() async {
    VersionSettingPage.modScanCount++;
    final generation = ++_readGeneration;
    final candidates = await _listModCandidates();
    if (!mounted || generation != _readGeneration) return;

    // 骨架行数按真实候选数取 min(…, 6)：读完时前几行原地换成真实行
    setState(() => _skeletonCount = min(candidates.length, 6));

    final entries = await _scanModsOffThread(candidates);
    if (!mounted || generation != _readGeneration) return;

    setState(() {
      // 先拍静态骨架快照：真实行进来的同一帧它开始 100ms 让位
      _skeletonSnapshot = _buildStaticSkeleton();
      _entries = entries;
      _loading = false;
    });
    widget.onLoaded?.call(entries.length);
    widget.onEntries?.call(List<_ModEntry>.unmodifiable(entries));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _skeletonExit.forward(from: 0);
    });
  }

  /// 只列目录拿候选路径（纯异步 I/O，几毫秒）：`config` 与版本对象都不进来
  Future<List<String>> _listModCandidates() async {
    final paths = <String>[];
    final seenPaths = <String>{};
    for (final modsPath in _modsPaths) {
      final dir = Directory(modsPath);
      if (!await dir.exists()) continue;

      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        final disabled = name.endsWith('.disable');
        final baseName = disabled
            ? name.substring(0, name.length - '.disable'.length)
            : name;
        if (!baseName.endsWith('.jar') && !baseName.endsWith('.zip')) continue;
        if (!seenPaths.add(p.normalize(entity.path).toLowerCase())) continue;
        paths.add(entity.path);
      }
    }
    return paths;
  }

  /// 读 jar / 解压 / 解析放 UI 线程外：只传路径与 settings 路径两个纯值
  ///
  /// 实测 12 个 1.5MB 模组在主线程解析约 18~21ms（会掉一帧），isolate 约
  /// 13~19ms；失败时退回主线程同一份 `_scanMods`，结果一致
  Future<List<_ModEntry>> _scanModsOffThread(List<String> candidates) async {
    final settingsPath = _mindustry.settingPath;
    try {
      return await Isolate.run(() => _scanMods(candidates, settingsPath));
    } catch (error) {
      addLog(
        .warning,
        '模组扫描离线读取失败，改在主线程整理：${removeNewlines('$error')}',
        tag: 'Version',
      );
      return await _scanMods(candidates, settingsPath);
    }
  }

  /// 骨架快照：固定相位、不呼吸，退场那 100ms 里不驱动任何循环动画
  Widget _buildStaticSkeleton() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _skeletonCount; i++)
          _ModRowSkeleton(pulse: 0.5, showDivider: i < _skeletonCount - 1),
      ],
    );
  }

  /// 读取中的骨架：一整个呼吸列表，换下即 dispose 停掉 ticker
  Widget _buildSkeleton({required bool animate}) {
    if (animate) return _ModSkeletonList(count: _skeletonCount);
    return _buildStaticSkeleton();
  }

  /// 已安装区：读取中显示骨架；读完骨架快照在下面 100ms 淡出，真实行错峰进
  Widget _buildInstalledPanel(List<_ModEntry> visible) {
    final current = _loading
        ? _buildSkeleton(animate: true)
        : visible.isEmpty
        ? const Text('没有匹配的模组')
        : _buildModRows(visible);
    final skeleton = _skeletonSnapshot;
    if (skeleton == null) return current;

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        current,
        IgnorePointer(
          child: FadeTransition(opacity: _skeletonOpacity, child: skeleton),
        ),
      ],
    );
  }

  /// 真实行列表：按行序错峰入场（首行 40ms、逐行 +32ms），接上骨架退场；
  /// DragSelectList 保留原来的拖选
  Widget _buildModRows(List<_ModEntry> visible) {
    final visibleSelected = <int>{
      for (var i = 0; i < visible.length; i++)
        if (_selectedIds.contains(visible[i].mod.internalName)) i,
    };

    return DragSelectList(
      itemCount: visible.length,
      selected: visibleSelected,
      itemSpacing: AppSpacing.tight,
      onToggle: (index, selected) {
        final entry = visible[index];
        setState(() {
          if (selected) {
            _selectedIds.add(entry.mod.internalName);
          } else {
            _selectedIds.remove(entry.mod.internalName);
          }
        });
      },
      itemBuilder: (context, i, _) => AppearItem(
        key: ValueKey('version-setting-mod-row-${visible[i].mod.internalName}'),
        delayMs: _rowEnterBaseDelayMs + _rowEnterStepDelayMs * i,
        duration: _rowEnterDuration,
        curve: Curves.easeOutCubic,
        offset: const Offset(0, 0.12),
        animate: widget.animate,
        child: _buildModTile(visible[i]),
      ),
    );
  }

  /// 切换模组启停：写 settings + 重命名文件（禁用 → 追加 .disable；启用 → 还原）
  ///
  /// 双保险：settings 控制游戏内状态；`.disable` 后缀让游戏 load() 直接
  /// 跳过该文件（官方 load 只扫 jar/zip，不识别 .disable）
  Future<void> _toggleMod(_ModEntry entry, bool enabled) async {
    if (entry.isCoreMod) {
      addNotice(
        icon: Icons.info_outline,
        title: '核心模组',
        content: 'copper-core 由加载器维护，不能禁用',
      );
      return;
    }

    final file = File(entry.filePath);
    // 模组可能在两个目录里（copper/mods 与 mods），按它自己所在的目录改名
    final modsDirPath = p.dirname(entry.filePath);
    final baseName = p.basename(entry.filePath);

    final rawName = baseName.endsWith('.disable')
        ? baseName.substring(0, baseName.length - '.disable'.length)
        : baseName;

    // 目标文件名：启用 = 原始名；禁用 = 原始名 + .disable
    final targetName = enabled ? rawName : '$rawName.disable';
    final targetPath = p.join(modsDirPath, targetName);

    if (entry.filePath != targetPath && await file.exists()) {
      try {
        await file.rename(targetPath);
        entry.filePath = targetPath;
      } catch (e) {
        addNotice(icon: Icons.close, title: '切换失败', content: '无法重命名模组文件');
        debugPrint('重命名模组失败：$e');
        return;
      }
    }

    // 写 settings.bin 启用状态并保存
    try {
      final settings = MindustrySettings.fromFile(_mindustry.settingPath);
      settings.setModEnabled(entry.mod.internalName, enabled);
      settings.saveAsync();
    } catch (e) {
      addLog(
        .error,
        '写入模组启用状态失败 [${_mindustry.tag}]：${entry.mod.internalName}，${removeNewlines('$e')}',
        tag: 'Version',
      );
      debugPrint('写入模组启用状态失败：$e');
    }

    //启停是"重命名文件 + 写 settings"两件事，出问题时日志能看出做到哪一步
    addLog(
      .info,
      '[${_mindustry.tag}] 模组 ${entry.mod.internalName} 已${enabled ? '启用' : '禁用'}，文件：$targetPath',
      tag: 'Version',
    );
    setState(() => entry.enabled = enabled);
  }

  /// 删除模组：确认后删文件 + 移除 settings 记录
  void _deleteMod(_ModEntry entry) {
    if (entry.isCoreMod) {
      addNotice(
        icon: Icons.info_outline,
        title: '核心模组',
        content: 'copper-core 由加载器维护，不能删除',
      );
      return;
    }
    showConfirmationPopup(
      context: context,
      type: ConfirmationType.warning,
      title: '确定要删除模组 [${entry.mod.name}] ？',
      content: '将删除模组文件及其启用状态记录',
      action: () async {
        final file = File(entry.filePath);
        try {
          if (await file.exists()) await file.delete();
          try {
            final settings = MindustrySettings.fromFile(_mindustry.settingPath);
            settings.setModEnabled(entry.mod.internalName, null);
            settings.saveAsync();
          } catch (e) {
            debugPrint('移除模组启用状态失败：$e');
          }
          if (mounted) {
            setState(() {
              _entries.remove(entry);
              _selectedIds.remove(entry.mod.internalName);
            });
            widget.onLoaded?.call(_entries.length);
            widget.onEntries?.call(List<_ModEntry>.unmodifiable(_entries));
            _notifySelection();
          }
        } catch (e) {
          addNotice(icon: Icons.close, title: '删除失败', content: '无法删除模组文件');
          debugPrint('删除模组失败：$e');
        }
      },
    );
  }

  /// 全选 / 取消全选当前列表（核心模组不参与选择）
  void _toggleSelectAll() {
    final visible = _visibleEntries().where((e) => !e.isCoreMod).toList();
    if (visible.every((e) => _selectedIds.contains(e.mod.internalName))) {
      _selectedIds.removeAll(visible.map((e) => e.mod.internalName));
    } else {
      _selectedIds.addAll(visible.map((e) => e.mod.internalName));
    }
    setState(() {});
    _notifySelection();
  }

  /// 批量启停选中模组（核心模组会被 [_toggleMod] 自己挡掉）
  void _batchToggle(bool enabled) {
    final targets = _entries
        .where((e) => _selectedIds.contains(e.mod.internalName))
        .toList();
    for (final entry in targets) {
      _toggleMod(entry, enabled);
    }
    _clearSelection();
  }

  /// 批量删除选中模组（核心模组不删）
  void _batchDelete() {
    final targets = _entries
        .where((e) => _selectedIds.contains(e.mod.internalName) && !e.isCoreMod)
        .toList();
    showConfirmationPopup(
      context: context,
      type: ConfirmationType.warning,
      title: '确定要删除选中的 ${targets.length} 个模组？',
      content: '将删除这些模组文件及其启用状态记录',
      action: () async {
        for (final entry in targets) {
          final file = File(entry.filePath);
          try {
            if (await file.exists()) await file.delete();
            final settings = MindustrySettings.fromFile(_mindustry.settingPath);
            settings.setModEnabled(entry.mod.internalName, null);
            settings.saveAsync();
          } catch (e) {
            debugPrint('删除模组 $e');
          }
        }
        if (mounted) {
          setState(() {
            _entries.removeWhere(
              (e) => _selectedIds.contains(e.mod.internalName),
            );
            _selectedIds.clear();
          });
          widget.onLoaded?.call(_entries.length);
          widget.onEntries?.call(List<_ModEntry>.unmodifiable(_entries));
          _notifySelection();
        }
      },
    );
  }

  void _clearSelection() {
    setState(() => _selectedIds.clear());
    _notifySelection();
  }

  /// 搜索 + 分类过滤后的可见列表
  List<_ModEntry> _visibleEntries() {
    return _entries.where((entry) {
      final matchSearch =
          _searchText.isEmpty ||
          entry.mod.name.toLowerCase().contains(_searchText.toLowerCase()) ||
          entry.mod.author.toLowerCase().contains(_searchText.toLowerCase());
      if (!matchSearch) return false;
      // Copper 独立筛选（叠加）：按元数据类型判断（`copper.mod.json`），
      // 不靠模组名里有没有 "copper"
      if (_copperOnly && !entry.mod.copper) return false;
      switch (_category) {
        case _ModCategory.all:
          return true;
        case _ModCategory.enabled:
          return entry.enabled;
        case _ModCategory.disabled:
          return !entry.enabled;
      }
    }).toList();
  }

  /// 模组副标题：作者与版本一行，下面附上标签行（插件 / 版本不兼容 / 依赖 / 冲突）
  Widget _buildModSubtitle(_ModEntry entry) {
    final authorLine = Text(
      '作者：${removeColorTags(entry.mod.author)}     版本：${generalizeText(entry.mod.version)}',
    );
    final tags = _buildModTags(entry.mod);
    if (tags.isEmpty) return authorLine;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        authorLine,
        const SizedBox(height: 2),
        Wrap(spacing: 8, runSpacing: 2, children: tags),
      ],
    );
  }

  /// 模组标签：隐藏模组（Copper 的插件）、游戏版本不兼容、依赖、冲突；
  /// 一个都没有时返回空列表（不占位）
  List<Widget> _buildModTags(Mod mod) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final labelStyle = theme.textTheme.labelSmall;
    final tags = <Widget>[];

    if (mod.copper) {
      tags.add(
        Text('Copper', style: labelStyle?.copyWith(color: colors.interactive)),
      );
    }
    if (mod.hidden ?? false) {
      tags.add(Text('插件', style: labelStyle?.copyWith(color: colors.itemHint)));
    }
    if (!_satisfiesGameVersion(mod)) {
      tags.add(
        Text('不兼容当前游戏版本', style: labelStyle?.copyWith(color: colors.error)),
      );
    }
    if (mod.dependencies.isNotEmpty) {
      tags.add(
        Text(
          '依赖：${mod.dependencies.join('、')}',
          style: labelStyle?.copyWith(color: colors.itemHint),
        ),
      );
    }
    if (mod.conflicts.isNotEmpty) {
      tags.add(
        Text(
          '冲突：${mod.conflicts.join('、')}',
          style: labelStyle?.copyWith(color: colors.warning),
        ),
      );
    }
    return tags;
  }

  /// 模组声明的游戏版本要求（Copper 的 `dependencies.mindustry`）是否满足当前版本；
  /// 没声明要求、或版本号读不出来时都按满足处理（不判断）
  bool _satisfiesGameVersion(Mod mod) {
    final requirement = mod.gameVersionFilter;
    final gameVersion = _mindustry.gameVersionString;
    if (requirement == null || gameVersion == null) return true;
    return VersionFilter.parse(requirement).matches(gameVersion);
  }

  /// 构建单个模组 tile（含选中动画 / 禁用态样式 / 右键与滑动菜单）
  Widget _buildModTile(_ModEntry entry) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final selected = _selectedIds.contains(entry.mod.internalName);
    final icon = entry.mod.icon;
    final leading = icon != null
        ? ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: entry.enabled
                ? Image.memory(
                    icon,
                    width: 48,
                    height: 48,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        Icon(Icons.extension_outlined, size: 48),
                  )
                // 禁用态：图标变灰
                : ColorFiltered(
                    colorFilter: const ColorFilter.matrix(<double>[
                      0.2126, 0.7152, 0.0722, 0, 0, //
                      0.2126, 0.7152, 0.0722, 0, 0, //
                      0.2126, 0.7152, 0.0722, 0, 0, //
                      0, 0, 0, 1, 0,
                    ]),
                    child: Image.memory(
                      icon,
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          Icon(Icons.extension_outlined, size: 48),
                    ),
                  ),
          )
        : Icon(
            Icons.extension_outlined,
            size: 48,
            color: entry.enabled ? colors.itemPrimary : colors.itemHint,
          );

    final tile = ReboundListTile(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      borderRadius: BorderRadius.circular(6),
      elevation: selected ? 1 : 0,
      hoverElevation: 2,
      selected: selected,
      leading: leading,
      title: Text(
        entry.mod.name,
        // 禁用态：名称划删除线
        style: entry.enabled
            ? null
            : TextStyle(
                decoration: TextDecoration.lineThrough,
                color: theme.textTheme.bodyMedium?.color?.withAlpha(150),
              ),
      ),
      subtitle: _buildModSubtitle(entry),
      onTap: () {
        setState(() {
          if (_selectedIds.contains(entry.mod.internalName)) {
            _selectedIds.remove(entry.mod.internalName);
          } else {
            _selectedIds.add(entry.mod.internalName);
          }
        });
        _notifySelection();
      },
    );

    // 右键 / 长按 / 左滑菜单：禁用⇄启用 / 删除
    return ContextMenuActionField(
      enableSwipe: isMobile || kDebugMode,
      menuBuilder: (context) => [
        ContextMenuAction(
          icon: entry.enabled ? Icons.block : Icons.check,
          label: entry.enabled ? '禁用' : '启用',
          onSelected: () => _toggleMod(entry, !entry.enabled),
        ),
        ContextMenuAction(
          icon: Icons.delete_outline,
          label: '删除',
          danger: true,
          onSelected: () => _deleteMod(entry),
        ),
      ],
      actions: [
        const SizedBox(width: 2),
        SlideActionButton(
          icon: Icon(entry.enabled ? Icons.block : Icons.check),
          label: entry.enabled ? '禁用' : '启用',
          backgroundColor: Colors.transparent,
          onTap: () => _toggleMod(entry, !entry.enabled),
        ),
        const SizedBox(width: 2),
        SlideActionButton(
          icon: Icon(Icons.delete_outline),
          label: '删除',
          backgroundColor: Colors.transparent,
          onTap: () => _deleteMod(entry),
        ),
      ],
      child: tile,
    );
  }

  /// 设置行：标题 + 最多两行说明 + 右侧控件；窄布局一律上下
  Widget _buildRow({
    required String title,
    String description = '',
    required Widget control,
    double? controlWidth,
    double controlMinWidth = 110,
    bool stacked = false,
    String? controlKind,
    bool? stretchControl,
  }) {
    return VersionSettingRow(
      title: title,
      description: description,
      control: control,
      controlWidth: controlWidth,
      controlMinWidth: controlMinWidth,
      stacked: stacked ? true : null,
      narrow: VersionSettingRow.isNarrowLayout(context),
      controlKind: controlKind,
      stretchControl: stretchControl,
    );
  }

  /// 顶部筛选区：状态分段 + Copper 开关 + 搜索框
  List<Widget> _buildFilterRows() {
    return [
      _buildRow(
        title: '按状态筛选',
        controlWidth: VersionSettingRow.controlWidthWide,
        control: CuSegment(
          options: const ['全部', '已启用', '已禁用'],
          value: _category.index,
          onChanged: (index) => setState(() {
            _category = _ModCategory.values[index];
          }),
        ),
      ),
      _buildRow(
        title: '只看 Copper 模组',
        control: CuSwitch(
          value: _copperOnly,
          onChanged: (value) => setState(() => _copperOnly = value),
        ),
        controlMinWidth: 52,
      ),
      _buildRow(
        title: '搜索模组',
        controlWidth: VersionSettingRow.controlWidthWide,
        control: CuTextField(
          controller: _searchController,
          hint: '输入名称或作者',
          onChanged: (value) => setState(() => _searchText = value.trim()),
          onSubmitted: (value) => setState(() => _searchText = value.trim()),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visibleEntries();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VersionSettingCard(
          enterKey: 'mods-filter',
          order: 1,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '模组列表 (${_entries.length})',
          trailing: '${visible.length} 条匹配',
          subtitle: '筛选只影响列表显示，不改模组本身的启停状态',
          // 状态筛选 + Copper 开关一组，搜索一组
          dividerAfter: const {1},
          children: _buildFilterRows(),
        ),
        VersionSettingCard(
          enterKey: 'mods-installed',
          order: 2,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '已安装 (${visible.length})',
          // 列表行高与设置行不同：一行一个模组（图标 / 名称 / 元数据）
          subtitle:
              '一行一个模组，行高比设置行小；点行选中，'
              '右键或长按单个模组可以启停 / 删除，核心模组由加载器维护',
          children: [_buildInstalledPanel(visible)],
        ),
      ],
    );
  }
}

/// 模组行的图标边长与内衬：与 `_buildModTile` 的 48 图标 / 10×6 内衬一致，
/// 骨架按同一行高排版，读完前后面板不跳
const double _modIconSize = AppControlHeight.item;
const EdgeInsets _modRowPadding = EdgeInsets.symmetric(
  horizontal: 10,
  vertical: 6,
);
const double _modRowHeight = _modIconSize + AppSpacing.group;

/// 骨架行：与 `_buildModTile` 同高同内衬（48 图标 + 上下各 6），
/// 块位对齐真实行（图标 / 标题条 / 副标题条），块色随 [pulse] 呼吸
class _ModRowSkeleton extends StatelessWidget {
  const _ModRowSkeleton({required this.pulse, this.showDivider = true});

  /// 0~1 呼吸相位
  final double pulse;

  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final block = colors.highBackgroundOnCard.withValues(
      alpha: 0.45 + 0.45 * pulse,
    );

    return SizedBox(
      height: _modRowHeight,
      child: Container(
        padding: _modRowPadding,
        decoration: showDivider
            ? BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: colors.border,
                    width: AppBorderWidth.hairline,
                  ),
                ),
              )
            : null,
        child: Row(
          spacing: AppSpacing.related,
          children: [
            _bar(block, width: _modIconSize, height: _modIconSize, radius: 4),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: 0.42,
                    child: _bar(block, height: 10),
                  ),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: 0.26,
                    child: _bar(block, height: 8),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bar(
    Color color, {
    double? width,
    required double height,
    double radius = AppRadius.item,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// 骨架列表：一整个读取阶段的占位，1100ms 呼吸由自己的一条控制器驱动
///
/// 循环动画跟着组件走：读完时整个骨架被换下，[AnimationController.dispose]
/// 在 dispose 里把 ticker 一起收掉，不会留在读完之后的页面上空转出帧
class _ModSkeletonList extends StatefulWidget {
  const _ModSkeletonList({required this.count});

  final int count;

  @override
  State<_ModSkeletonList> createState() => _ModSkeletonListState();
}

class _ModSkeletonListState extends State<_ModSkeletonList>
    with SingleTickerProviderStateMixin {
  static const Duration _pulseDuration = Duration(milliseconds: 1100);

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: _pulseDuration,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final pulse = Curves.easeInOut.transform(_pulse.value);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < widget.count; i++)
              _ModRowSkeleton(pulse: pulse, showDivider: i < widget.count - 1),
          ],
        );
      },
    );
  }
}

/// 安卓桥的启动参数（二级页编辑、按版本存文件）
///
/// 落点：`<版本 fold>/bridge/launch-params.json`。桥参数目前只给用户编辑与留档，
/// 启动器侧真正消费它需要桥线接一下（不在本页文件范围，见回信遗留）
class _BridgeParams {
  _BridgeParams({this.gl3 = true, this.logcat = true, this.extraArgs = ''});

  bool gl3;
  bool logcat;
  String extraArgs;

  static String filePathFor(Mindustry version) =>
      p.join(BridgeLauncher.bridgeDirPathFor(version), 'launch-params.json');

  static _BridgeParams loadFor(Mindustry version) {
    try {
      final file = File(filePathFor(version));
      if (!file.existsSync()) return _BridgeParams();
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map) return _BridgeParams();
      return _BridgeParams(
        gl3: decoded['gl3'] is bool ? decoded['gl3'] as bool : true,
        logcat: decoded['logcat'] is bool ? decoded['logcat'] as bool : true,
        extraArgs: decoded['extraArgs'] is String
            ? decoded['extraArgs'] as String
            : '',
      );
    } catch (_) {
      return _BridgeParams();
    }
  }

  Future<void> saveFor(Mindustry version) async {
    final file = File(filePathFor(version));
    await file.parent.create(recursive: true);
    await file.writeAsString(
      jsonEncode({'gl3': gl3, 'logcat': logcat, 'extraArgs': extraArgs}),
    );
  }
}

/// 安卓桥参数二级页：渲染后端 / logcat / 附加参数
class _BridgeParamsDialog extends StatefulWidget {
  const _BridgeParamsDialog({required this.version});

  final Mindustry version;

  @override
  State<StatefulWidget> createState() => _BridgeParamsDialogState();
}

class _BridgeParamsDialogState extends State<_BridgeParamsDialog> {
  late final _BridgeParams _params = _BridgeParams.loadFor(widget.version);
  late final TextEditingController _extraController = TextEditingController(
    text: _params.extraArgs,
  );

  @override
  void dispose() {
    _extraController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    _params.extraArgs = _extraController.text.trim();
    await _params.saveFor(widget.version);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Container(
      key: const ValueKey('android-bridge-params-dialog'),
      padding: const EdgeInsets.all(AppSpacing.block),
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
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.section,
        children: [
          Text(
            '安卓桥参数',
            style: textTheme.titleMedium?.copyWith(
              color: colors.itemPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            '只有 Android 启动走桥时生效；参数按版本保存在桥目录里',
            style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
          ),
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(
                child: Text(
                  '渲染后端',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.itemPrimary,
                  ),
                ),
              ),
              SizedBox(
                width: 160,
                child: CuSegment(
                  options: const ['GL3', 'GL2'],
                  value: _params.gl3 ? 0 : 1,
                  onChanged: (index) =>
                      setState(() => _params.gl3 = index == 0),
                ),
              ),
            ],
          ),
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(
                child: Text(
                  'logcat 日志',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.itemPrimary,
                  ),
                ),
              ),
              CuSwitch(
                value: _params.logcat,
                onChanged: (value) => setState(() => _params.logcat = value),
              ),
            ],
          ),
          CuTextField(
            key: const ValueKey('android-bridge-extra-args'),
            controller: _extraController,
            label: '附加参数',
            hint: '空格分隔的额外桥参数',
            maxLines: 3,
            minLines: 3,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: AppSpacing.related,
            children: [
              CuButton(
                kind: CuButtonKind.quiet,
                label: '取消',
                onTap: () => Navigator.of(context).pop(),
              ),
              CuButton(label: '保存', icon: Icons.check, onTap: _save),
            ],
          ),
        ],
      ),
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

/// 二级选择菜单：窄屏（竖屏 / 紧凑）走底部菜单，桌面宽屏仍用锚点菜单
void _showAdaptiveMenuBelow(
  BuildContext context,
  List<ContextMenuEntry> entries,
) {
  if (AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(context))) {
    unawaited(
      CuBottomSheetMenu.showFromContextEntries(context, entries: entries),
    );
    return;
  }
  ContextMenu.showBelow(context: context, entries: entries);
}