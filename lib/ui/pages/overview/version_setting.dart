import 'dart:async';

import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/desktop_shortcut.dart';
import 'package:copper_launcher/domain/game_instance.dart';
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
import 'package:copper_launcher/ui/components/core/cu_menu.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_progress.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/input/tag_input_dialog.dart';
import 'package:copper_launcher/ui/components/overlay_layer/action_slide_layer.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/components/panel/content_panel_module.dart';
import 'package:copper_launcher/ui/components/panel/list_content_panel.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/selection/drag_select_list.dart';
import 'package:copper_launcher/ui/components/tile/rebound_list_tile.dart';
import 'package:copper_launcher/ui/components/version/version_action_tile.dart';
import 'package:copper_launcher/ui/components/version/version_row.dart';
import 'package:copper_launcher/ui/components/version/version_section_header.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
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
import 'package:copper_launcher/util/format/path_format.dart';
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

  /// 探针钩子：内存滑条观感 0 双轨量尺（默认）/ 1 阶梯刻度 / 2 胶囊读数
  @visibleForTesting
  static int memorySliderStyle = 0;

  /// 探针钩子：模组目录扫描次数（换段退场快照不应增加）
  @visibleForTesting
  static int modScanCount = 0;

  @visibleForTesting
  static void resetTestingHooks() {
    firstEnterFinished = false;
    sectionSwitches = 0;
    memorySliderStyle = 0;
    modScanCount = 0;
  }

  @override
  State<StatefulWidget> createState() => _VersionSettingState();
}

/// 版本设置页外壳：三态骨架 + 版本身份卡 + 三段内容
///
/// - 分段选择在简介卡片正下方，窄 / 标准 / 宽三档同一位置
/// - 启动入口：标准 / 窄屏在页顶栏，宽屏在页内侧栏底部
/// - 三段互斥：启动设置 / 模组 / 快捷与诊断；段内内容仍由原来的 [_Setting] /
///   [_Mods] / [_About] 绘制，本页只负责骨架、换段动画与估计式滚动条
class _VersionSettingState extends State<VersionSettingPage>
    with SingleTickerProviderStateMixin, _VersionFolderActions {
  /// 三段的名字：分段控件、顶栏与宽屏侧栏共用
  static const List<String> _sectionLabels = ['启动设置', '模组', '快捷与诊断'];
  static const List<String> _sectionShortLabels = ['启动', '模组', '诊断'];
  static const List<IconData> _sectionIcons = [
    Icons.tune_rounded,
    Icons.extension_outlined,
    Icons.construction_outlined,
  ];
  static const List<String> _sectionHints = [
    '启动参数、内存与高级选项',
    '模组筛选与启停',
    '快捷方式、变体与导入导出',
  ];

  /// 页面分区错峰入场：基准 24ms、逐块 +42ms（与版本选择页同一套）
  static const int _enterBaseDelayMs = VersionSettingCard.enterBaseDelayMs;
  static const int _enterStepDelayMs = VersionSettingCard.enterStepDelayMs;
  static const Duration _sectionEnterDuration = Duration(milliseconds: 300);
  static const Offset _sectionEnterOffset = Offset(0, 0.06);

  /// 旧段退场 120ms：只做淡出 + 轻上移，新段自己按卡错峰入场
  static const Duration _contentExitDuration = Duration(milliseconds: 120);

  /// 宽屏页内侧栏宽（与版本选择页侧栏同宽）
  static const double _wideRailWidth = 204;

  /// 0 启动设置 / 1 模组 / 2 快捷与诊断
  int _section = 0;

  /// 模组段读到的条数；null 表示还没读到
  int? _modCount;

  /// 模组段最后一次读到的条目：换段退场快照直接复用它，不再重扫目录
  List<_ModEntry> _modEntriesSnapshot = const [];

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
      narrowTopBar: _buildSectionTopBar(compact: true),
      standardTopBar: _buildSectionTopBar(compact: false),
      pageBuilder: (context, tier) => _buildPageBody(tier),
    );
  }

  /// 页面正文：两槽 Row，第 0 槽宽屏放分段侧栏、其它档放零宽占位；第 1 槽
  /// 永远是同一个主滚动区
  ///
  /// 槽位的数量 / 类型都不随档位变化，标准 ↔ 宽屏切换时正文的 Element 不重建，
  /// 正在聚焦的输入框（JVM / 加载器参数、模组搜索）与滚动位置都能保住；
  /// 之前非宽屏直接返回 mainPane、宽屏才包 Row，切档会换掉整棵正文
  Widget _buildPageBody(MainLayoutTier tier) {
    final wide = tier == MainLayoutTier.wide;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide) _buildWideSectionRail() else const SizedBox.shrink(),
        Expanded(child: _buildMainScrollPane(tier)),
      ],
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

  /// 顶栏：标准 / 窄屏没有页内侧栏，启动入口放这里
  ///
  /// 分段选择已移到简介卡片正下方（它切换的就是下方内容），顶栏只留启动这一件
  /// 与其它页一致的主行动；左侧是当前段的说明
  Widget _buildSectionTopBar({required bool compact}) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final bar = Container(
      key: const ValueKey('version-setting-topbar'),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.group : AppSpacing.section,
        vertical: AppSpacing.tight,
      ),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: colors.border,
            width: AppBorderWidth.hairline,
          ),
        ),
      ),
      child: Row(
        spacing: AppSpacing.related,
        children: [
          Expanded(
            child: Text(
              _sectionHints[_section],
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
            ),
          ),
          _buildLaunchButton(
            key: const ValueKey('version-setting-topbar-launch'),
          ),
        ],
      ),
    );
    return _sectionEnter('topbar', 0, bar);
  }

  /// 宽屏页内侧栏：版本操作面板（分段选择统一放在简介卡片下方，侧栏不再承载）
  ///
  /// 卡片只保留左 / 上 / 下三边描边（右侧靠卡面与页面底色差收边，不加全高
  /// 分割线）；标题行 + 底部平铺操作，矮窗口里操作区跟着卡内滚动区走
  Widget _buildWideSectionRail() {
    final colors = AppColors.of(context);
    final rail = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.related,
        AppSpacing.section,
        0,
        AppSpacing.related,
      ),
      child: Container(
        key: const ValueKey('version-setting-rail-card'),
        // Row 里的非 flex 子项按无界宽排，这里显式定宽给侧栏条目 / 标题行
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
              title: '版本操作',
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
                items: const [],
                itemsAtBottom: _buildRailActions(),
              ),
            ),
          ],
        ),
      ),
    );
    return _sectionEnter('rail', 0, rail);
  }

  /// 宽屏侧栏底部平铺操作：启动 / 打开目录 / 云存档，分段导航不在这里
  List<Widget> _buildRailActions() {
    return [
      VersionActionTile(
        key: const ValueKey('version-setting-rail-launch'),
        icon: Icons.play_arrow_rounded,
        label: '启动游戏',
        onTap: () => GameInstance.launch(_mindustry),
      ),
      VersionActionTile(
        key: const ValueKey('version-setting-rail-folder'),
        icon: Icons.folder_open_outlined,
        label: '打开版本目录',
        onTap: _openVersionFolder,
      ),
      VersionActionTile(
        key: const ValueKey('version-setting-rail-cloud'),
        icon: Icons.cloud_outlined,
        label: '云存档',
        onTap: _openCloudSave,
      ),
    ];
  }

  /// 主滚动区：滚动条由 [CuListView] 内建绘制
  ///
  /// 传 [estimatedMaxScrollExtent]（估计式）：thumb 长度按页面已知的固定高度预算
  /// 算，不等惰性列表精确量完，列表刚打开时缩略长度不会先长后短地跳
  Widget _buildMainScrollPane(MainLayoutTier tier) {
    final isPortrait = tier == MainLayoutTier.narrow;
    final pagePadding = isPortrait ? AppSpacing.group : AppSpacing.section;

    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth = (constraints.maxWidth - pagePadding * 2).clamp(
          200.0,
          double.infinity,
        );
        final estimatedMax = _estimateMaxScrollExtent(
          tier: tier,
          contentWidth: contentWidth,
          viewportHeight: constraints.maxHeight,
        );

        return CuListView(
          // 档位切换会重建 / 重挂滚动区，用 PageStorage 找回原滚动位置
          key: const PageStorageKey<String>('version-setting-main-scroll'),
          controller: _scrollController,
          showScrollbar: true,
          estimatedMaxScrollExtent: estimatedMax,
          padding: EdgeInsets.fromLTRB(
            pagePadding,
            pagePadding,
            pagePadding,
            AppSpacing.section,
          ),
          children: [
            _sectionEnter('identity', 0, _buildIdentityCard(isPortrait)),
            // 身份卡与分段控件之间 16，分段控件与内容卡之间 24（卡与卡同距）
            const SizedBox(height: AppSpacing.section),
            _buildSectionSwitcher(isPortrait),
            const SizedBox(height: AppSpacing.block),
            _buildSectionArea(),
            const ShellBottomNavSpacer(),
          ],
        );
      },
    );
  }

  /// 分段选择：放在简介卡片正下方，切换的就是下方内容
  ///
  /// 三档布局位置一致（卡片下、内容上）；标签带图标，模组段读到条数后补计数
  Widget _buildSectionSwitcher(bool compact) {
    final colors = AppColors.of(context);
    final switcher = Container(
      key: const ValueKey('version-setting-section-switcher'),
      padding: const EdgeInsets.all(AppSpacing.tight),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: AppRadius.panelShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: CuSegment(
        options: _sectionSegmentLabels(compact),
        icons: _sectionIcons,
        value: _section,
        onChanged: _selectSection,
      ),
    );
    return _sectionEnter('switch', 1, switcher);
  }

  /// 分段标签：窄屏用短名字；模组段读到条数后在标签上补计数
  List<String> _sectionSegmentLabels(bool compact) {
    final modCount = _modCount;
    final modLabel = modCount == null
        ? _sectionLabels[1]
        : '${_sectionLabels[1]} $modCount';
    final modShort = modCount == null
        ? _sectionShortLabels[1]
        : '${_sectionShortLabels[1]} $modCount';
    return compact
        ? [_sectionShortLabels[0], modShort, _sectionShortLabels[2]]
        : [_sectionLabels[0], modLabel, _sectionLabels[2]];
  }

  /// 身份卡高度预算（横屏一行、竖屏身份行 + 操作行各一行）
  static const double _identityCardHeightInline = 80;
  static const double _identityCardHeightStacked = 116;

  /// 分段选择行高度预算（卡内 4×2 内衬 + 44 高分段 + 2 描边）
  static const double _sectionSwitcherHeight = 62;

  /// 估计整页内容总高 → 估计最大滚动偏移，仅用于滚动条 thumb 长度
  ///
  /// 全部用页面已知的固定高度预算（行高常量 / 卡内衬 / 标题行 / 行数），
  /// 不读真实布局，所以首帧就能给出稳定值；误差只影响 thumb 长度、不影响滚动能力
  double _estimateMaxScrollExtent({
    required MainLayoutTier tier,
    required double contentWidth,
    required double viewportHeight,
  }) {
    final isPortrait = tier == MainLayoutTier.narrow;
    final pagePadding = isPortrait ? AppSpacing.group : AppSpacing.section;
    // 行是否上下布局看实际可用宽：窄屏里宽控件行占多数，取两档均值做预算
    final rowHeight = isPortrait
        ? (VersionSettingRow.stackedHeight + VersionSettingRow.height) / 2
        : VersionSettingRow.height;

    // 一张分组卡：卡底外距 + 卡外标题行 + 卡内上下衬 + 行高 × 行数 + 分隔线占位
    double panel(int rows, {double extra = 0}) =>
        VersionSettingCard.cardSpacing +
        20 +
        AppSpacing.related +
        AppSpacing.group * 2 +
        rows * rowHeight +
        (rows - 1).clamp(0, 999) * VersionSettingCard.dividerOccupiedHeight +
        extra;

    final double sectionHeight;
    switch (_section) {
      case 1:
        final modRows = (_modCount ?? 0).clamp(0, 6);
        sectionHeight =
            panel(3) + // 模组列表：状态筛选 / Copper / 搜索
            panel(modRows == 0 ? 1 : modRows) + // 已安装（空态按一行估）
            panel(1); // 批量操作
      case 2:
        sectionHeight =
            panel(6) + // 快捷方式
            panel(6) + // 资源导入导出
            panel(1) + // 云存档
            panel(2) + // 版本图标
            panel(2) + // 新建变体
            panel(2) + // 诊断
            panel(5); // 版本信息
      default:
        sectionHeight =
            panel(2) + // 性能：内存分配 / 显卡
            (_mindustry.autoMemory == false ? 110 : 0) + // 自定义内存滑条块
            110 + // 内存占用信息块
            panel(_mindustry.isViaLoader ? 4 : 3); // 启动选项：隔离 / Java / JVM / 加载器
    }

    final identityHeight = isPortrait
        ? _identityCardHeightStacked
        : _identityCardHeightInline;
    // 竖屏底部浮岛占位（ShellBottomNavSpacer 展开态）
    final bottomReserve = isPortrait ? 96.0 : 0.0;
    final contentHeight =
        pagePadding +
        identityHeight +
        AppSpacing.section +
        _sectionSwitcherHeight +
        AppSpacing.block +
        sectionHeight +
        AppSpacing.section;
    return (contentHeight + bottomReserve - viewportHeight).clamp(
      0.0,
      double.infinity,
    );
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
                _buildMoreButton(stacked),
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
                _buildMoreButton(stacked),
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

  /// 启动入口：标准 / 窄屏顶栏用；宽屏在侧栏底部（[VersionActionTile]）
  Widget _buildLaunchButton({bool expanded = false, Key? key}) {
    return CuButton(
      key: key,
      label: '启动游戏',
      icon: Icons.play_arrow_rounded,
      expanded: expanded,
      onTap: () => GameInstance.launch(_mindustry),
    );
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

  /// 「更多」：铜菜单；云存档与资源打包（`kDebugMode`）两个入口
  Widget _buildMoreButton(bool isPortrait) {
    return CuMenuButton(
      key: const ValueKey('version-setting-more'),
      icon: Icons.more_horiz_rounded,
      size: AppControlHeight.standard,
      hint: isPortrait ? null : '版本操作',
      items: [
        CuMenuItem(
          icon: Icons.cloud_outlined,
          label: '云存档',
          onSelected: _openCloudSave,
        ),
        if (kDebugMode)
          CuMenuItem(
            icon: Icons.outbox_outlined,
            label: '资源打包',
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
        animate: animate,
        enterEpoch: _sectionEpoch,
        live: animate,
        snapshotEntries: _modEntriesSnapshot,
        onLoaded: _onModsLoaded,
        onEntries: (entries) => _modEntriesSnapshot = entries,
      ),
      2 => _About(
        animate: animate,
        enterEpoch: _sectionEpoch,
        onOpenCloudSave: _openCloudSave,
      ),
      _ => _Setting(animate: animate, enterEpoch: _sectionEpoch, live: animate),
    };
    return KeyedSubtree(
      key: ValueKey('version-setting-section-$_section'),
      child: content,
    );
  }
}

class _About extends StatefulWidget {
  const _About({
    this.animate = true,
    this.enterEpoch = 0,
    required this.onOpenCloudSave,
  });

  /// 卡片是否播入场动画（退场快照传 false）
  final bool animate;

  /// 换段代号：卡片错峰入场按它重播，窗口换档不重播
  final int enterEpoch;

  /// 诊断段的云存档入口：与身份卡「更多」共用同一处跳转
  final VoidCallback onOpenCloudSave;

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

  /// 设置行：标题 + 一句说明 + 右侧控件；窄屏宽控件折行
  Widget _buildRow({
    required String title,
    required String description,
    required Widget control,
    double? controlWidth,
    double controlMinWidth = 110,
  }) {
    return VersionSettingRow(
      title: title,
      description: description,
      control: control,
      controlWidth: controlWidth,
      controlMinWidth: controlMinWidth,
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
    required String description,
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
        description: '这个版本被加入启动器的时间',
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
        description: '收藏后可以在版本选择页用星标只看收藏的版本',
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

  /// 快捷方式卡：各数据文件夹、桌面快捷方式与本机存档导入
  List<Widget> _buildShortcutRows() {
    final rows = <Widget>[
      _buildActionRow(
        title: '存档文件夹',
        description: '打开这个版本的 saves 目录',
        label: '打开',
        icon: Icons.save_outlined,
        onTap: () => _openFolder(_mindustry.savesPath),
      ),
      _buildActionRow(
        title: '地图文件夹',
        description: '打开这个版本的 maps 目录',
        label: '打开',
        icon: Icons.map_outlined,
        onTap: () => _openFolder(_mindustry.mapsPath),
      ),
      _buildActionRow(
        title: '蓝图文件夹',
        description: '打开这个版本的 schematics 目录',
        label: '打开',
        icon: Icons.paste,
        onTap: () => _openFolder(_mindustry.schematicsPath),
      ),
      _buildRow(
        title: '模组文件夹',
        description: _mindustry.modsPaths.length > 1
            ? '走加载器时有两个模组目录，点开可以选择打开哪一个'
            : '打开这个版本的 mods 目录',
        control: _ModsFolderButton(
          mindustry: _mindustry,
          icon: LineIcons.puzzlePiece,
          label: '打开',
          onPick: (path, _) => _openFolder(path),
        ),
      ),
      if (!isDesktop)
        _buildActionRow(
          title: '创建桌面快捷方式',
          description: '在桌面放一个直达这个版本的图标，点一下直接启动游戏',
          label: '创建',
          icon: Icons.add_to_home_screen,
          onTap: _createDesktopShortcut,
        ),
      if (isDesktop && Platform.isWindows)
        _buildActionRow(
          title: '创建桌面快捷方式',
          description: '在桌面创建一个直达这个版本的 .lnk，图标用版本图标',
          label: '创建',
          icon: Icons.add_to_home_screen,
          onTap: _createWindowsDesktopShortcut,
        ),
      if (LocalSaveImport.canImport(_mindustry))
        _buildActionRow(
          title: '导入本机存档',
          description: '把本机共享数据里的存档 / 地图 / 蓝图 / 模组搬进这个隔离版本，同名覆盖',
          label: '导入',
          icon: Icons.download_for_offline_outlined,
          onTap: _importLocalSaves,
        ),
    ];
    return rows;
  }

  /// 诊断卡：崩溃日志的查看与导出
  List<Widget> _buildCrashLogRows() {
    return [
      _buildActionRow(
        title: '查看崩溃日志',
        description: '崩溃日志在游戏默认数据目录的 crashes 文件夹里',
        label: '打开',
        icon: Icons.broken_image_outlined,
        onTap: _viewCrashLogs,
      ),
      _buildActionRow(
        title: '导出崩溃日志',
        description: '把 crashes 文件夹复制到所选目录下的 crashes 子目录',
        label: '导出',
        icon: Icons.file_copy,
        onTap: _exportCrashLogs,
      ),
    ];
  }

  /// 云存档卡：进云存档页做槽位 / 快照 / 配额这些细项
  List<Widget> _buildCloudRows() {
    return [
      _buildActionRow(
        title: '同步与槽位',
        description: '这一版存档的上传、历史恢复与配额都在云存档页里',
        label: '打开云存档',
        icon: Icons.cloud_upload_outlined,
        onTap: widget.onOpenCloudSave,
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
        description: '回到品牌默认图标；桌面图标在下次创建时生效',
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

  /// 导入资源卡：单文件 / 批量
  List<Widget> _buildImportRows() {
    if (!_mindustry.supportsResourceImport) return const [];
    return [
      _buildActionRow(
        title: '导入资源',
        description: '选一个 jar / zip / msav / msch 文件导入到这个版本',
        label: '选择文件',
        icon: Icons.layers_outlined,
        onTap: () => _importResources(batch: false),
      ),
      _buildActionRow(
        title: '批量导入',
        description: '一次选择多个文件导入，逐个识别类型',
        label: '批量导入',
        icon: Icons.folder_outlined,
        onTap: () => _importResources(batch: true),
      ),
    ];
  }

  /// 导出资源卡：存档 / 地图 / 模组 / 蓝图
  List<Widget> _buildExportRows() {
    return [
      _buildActionRow(
        title: '存档',
        description: '导出到所选目录下的 saves 子目录',
        label: '导出',
        icon: Icons.save,
        onTap: () => _exportFolder(_mindustry.savesPath, 'saves'),
      ),
      _buildActionRow(
        title: '地图',
        description: '导出到所选目录下的 maps 子目录',
        label: '导出',
        icon: Icons.map_outlined,
        onTap: () => _exportFolder(_mindustry.mapsPath, 'maps'),
      ),
      _buildRow(
        title: '模组',
        description: '走加载器时可以选择导出哪个模组目录',
        control: _ModsFolderButton(
          mindustry: _mindustry,
          icon: LineIcons.puzzlePiece,
          label: '导出',
          onPick: (path, name) => _exportFolder(path, name),
        ),
      ),
      _buildActionRow(
        title: '蓝图',
        description: '导出到所选目录下的 schematics 子目录',
        label: '导出',
        icon: Icons.paste,
        onTap: () => _exportFolder(_mindustry.schematicsPath, 'schematics'),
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
          children: _buildShortcutRows(),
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
          children: [..._buildImportRows(), ..._buildExportRows()],
        ),
        VersionSettingCard(
          enterKey: 'about-cloud',
          order: 3,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '云存档',
          subtitle: '把这一版的存档同步到云端；槽位、快照与配额都在云存档页里',
          children: _buildCloudRows(),
        ),
        VersionSettingCard(
          enterKey: 'about-icon',
          order: 4,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '版本图标',
          subtitle: '启动器内与之后创建的桌面图标都用这张图',
          children: _buildIconRows(),
        ),
        VersionSettingCard(
          enterKey: 'about-variant',
          order: 5,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '新建变体',
          subtitle: '游戏本体共用，新版本默认开启存档隔离；继承项在弹窗里勾选',
          children: _buildVariantRows(),
        ),
        VersionSettingCard(
          enterKey: 'about-diagnostics',
          order: 6,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '诊断',
          subtitle: '崩溃日志的查看与导出；日志落在游戏默认数据目录的 crashes 里',
          children: _buildCrashLogRows(),
        ),
        VersionSettingCard(
          enterKey: 'about-info',
          order: 7,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '版本信息',
          subtitle: '名称、加载器与收藏状态；删除版本作为危险动作放在最后',
          children: _buildVersionInfoRows(),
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

  /// 设置行：标题 + 一句说明 + 右侧控件；窄屏宽控件折行
  Widget _buildRow({
    required String title,
    required String description,
    required Widget control,
    double? controlWidth,
    double controlMinWidth = 110,
  }) {
    return VersionSettingRow(
      title: title,
      description: description,
      control: control,
      controlWidth: controlWidth,
      controlMinWidth: controlMinWidth,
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
    final options = <CuSelectOption<String?>>[
      const CuSelectOption<String?>(value: null, label: '跟随系统'),
      for (final java in sorted)
        if (java.isValid)
          CuSelectOption<String?>(
            value: java.path,
            label: java.version == null
                ? '未知版本（${formatPathForWrap(java.resolvedPath)}）'
                : 'Java ${java.version}（${formatPathForWrap(java.resolvedPath)}）',
          ),
    ];

    return _buildRow(
      title: '游戏 Java',
      description: _mindustry.steam
          ? SteamVersion.loaderNeedsFullJdk
          : '选这个版本启动游戏用的 Java 运行时；默认跟随系统已安装的 Java',
      controlWidth: 240,
      control: CuSelect<String?>(
        value: javaSelect,
        width: double.infinity,
        hint: '跟随系统',
        onChanged: (value) {
          setState(() {
            _mindustry.java = value;
            config.save();
          });
        },
        options: options,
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

  /// 自定义内存上限：新一代滑条块（观感由 [_MemorySlider] 的三档表达驱动）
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
        style: VersionSettingPage.memorySliderStyle,
        title: '自定义内存上限',
        value: memoryValue,
        divisions: divisions,
        minLabel: '${memoryRankList.first} GB',
        maxLabel: '${memoryRankList[divisions]} GB',
        totalGB: totalMemory.inGB,
        usedGB: (totalMemory - freeMemory).inGB,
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

  /// 内存占用信息块：进度条 + 两行说明，跟着内存卡走
  Widget _buildMemoryInfoBlock() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final free = _formatRam(freeMemory.inGB);
    final total = _formatRam(totalMemory.inGB);
    final used = _formatRam((totalMemory - freeMemory).inGB);
    // 单版本 autoMemory 为 null 时跟全局（默认 true）
    final effectiveAuto = autoMemory ?? true;
    // 分配值：自动时用实时估算，手动时用配置值
    final displayedMemory = effectiveAuto ? _autoMemoryEstimate : memory;
    final allocation = '${_formatRam(displayedMemory.inGB)} GB';
    final totalBytes = totalMemory.bytes;
    final occupy = totalBytes <= 0
        ? '0.0'
        : ((1 - freeMemory.bytes / totalBytes) * 100).toStringAsFixed(1);
    final usedRatio = totalBytes <= 0
        ? 0.0
        : (totalBytes - freeMemory.bytes) / totalBytes;
    final allocatedRatio = totalBytes <= 0
        ? 0.0
        : min(displayedMemory.bytes, freeMemory.bytes) / totalBytes;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.related,
        children: [
          Text(
            '内存占用与分配',
            style: textTheme.bodyMedium?.copyWith(color: colors.itemPrimary),
          ),
          CuProgress(
            value: usedRatio.clamp(0.0, 1.0),
            secondary: allocatedRatio.clamp(0.0, 1.0),
            height: 10,
          ),
          Text(
            '当前占用 $used / $total GB（$occupy%）',
            style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
          ),
          Wrap(
            spacing: AppSpacing.related,
            runSpacing: AppSpacing.tight,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '将为游戏分配 $allocation',
                style: textTheme.bodySmall?.copyWith(
                  color: colors.itemSecondary,
                ),
              ),
              AnimatedOpacity(
                opacity: displayedMemory > freeMemory ? 1 : 0,
                curve: Curves.ease,
                duration: const Duration(milliseconds: 200),
                child: Text(
                  '（当前可用内存仅 $free GB）',
                  style: textTheme.bodySmall?.copyWith(color: colors.error),
                ),
              ),
            ],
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

  /// JVM 参数：回车写回配置；不回车离开页面也会在 dispose 里补存
  Widget _buildJvmRow() {
    return _buildRow(
      title: 'JVM 参数',
      description: '额外传给 Java 虚拟机的启动参数，一般留空',
      controlWidth: 320,
      control: CuTextField(
        key: const ValueKey('version-setting-jvm-parameter'),
        controller: jvmParameterController,
        hint: '-Xmx2G 这类参数',
        onSubmitted: (_) => _persistJvmParameter(),
      ),
    );
  }

  /// 加载器参数：只有走 Copper 加载器的版本才有这一项
  Widget _buildLoaderArgsRow() {
    return _buildRow(
      title: '加载器参数',
      description: '传给 Copper Loader 的额外参数，一般保持留空',
      controlWidth: 320,
      control: CuTextField(
        key: const ValueKey('version-setting-loader-args'),
        controller: loaderArgsController,
        hint: '额外参数',
        onSubmitted: (_) => _saveLoaderArgs(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
          children: [
            _buildMemoryModeRow(),
            if (autoMemory == false) _buildMemorySliderBlock(),
            _buildMemoryInfoBlock(),
            _buildGpuRow(),
          ],
        ),
        VersionSettingCard(
          enterKey: 'setting-startup',
          order: 2,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '启动选项',
          subtitle: 'Java 运行时、启动参数与存档隔离；只影响这个版本',
          children: [
            _buildIsolationRow(),
            _buildJavaRow(),
            _buildJvmRow(),
            if (_mindustry.isViaLoader) _buildLoaderArgsRow(),
          ],
        ),
      ],
    );
  }
}

/// 内存滑条（第一代重做）：把「系统已用 / 为本游戏分配 / 上限」放在同一条量尺上
///
/// 三档观感共用同一套数据与同一套拖动吸附逻辑，只换轨道表达与数值位置：
/// - `style 0` 双轨量尺（默认）：上轨系统已用只读、下轨分配可拖，数值在标题行右侧
/// - `style 1` 阶梯刻度：一整条档位刻度轨，已选档位实心；数值在标题行右侧
/// - `style 2` 胶囊读数：大号数值在标题行右侧，轨道两端带步进按钮
class _MemorySlider extends StatelessWidget {
  const _MemorySlider({
    required this.style,
    required this.title,
    required this.value,
    required this.divisions,
    required this.minLabel,
    required this.maxLabel,
    required this.totalGB,
    required this.usedGB,
    required this.onChanged,
  });

  final int style;
  final String title;
  final double value;
  final int divisions;
  final String minLabel;
  final String maxLabel;
  final double totalGB;
  final double usedGB;
  final ValueChanged<double> onChanged;

  static const double _trackHeight = 14;
  static const double _thumbWidth = 4;
  static const double _thumbHeight = 28;

  double get _ratio => value.clamp(0.0, 1.0);

  int get _rank => divisions <= 0 ? 0 : (_ratio * divisions).round();

  double get _selectedGB =>
      memoryRankList[_rank.clamp(0, memoryRankList.length - 1)];

  /// 可选区间：档位表首项到物理内存内最后一档
  double get _minGB => memoryRankList.first;

  double get _maxGB =>
      memoryRankList[divisions.clamp(0, memoryRankList.length - 1)];

  /// 轨道上的显示比例：按 GB 线性，thumb 位置与数值直观对应
  double get _visualRatio {
    final span = _maxGB - _minGB;
    if (span <= 0) return 0;
    return ((_selectedGB - _minGB) / span).clamp(0.0, 1.0);
  }

  String _rankLabel(double gb) => gb % 1 == 0
      ? '${gb.toStringAsFixed(0)} GB'
      : '${gb.toStringAsFixed(1)} GB';

  /// 把点击 / 拖动的横坐标换成档位进度：线性位置吸附到最近的可用档位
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
    final valueLabel = _rankLabel(_selectedGB);
    final valueStyle = style == 2
        ? textTheme.titleSmall?.copyWith(
            color: colors.interactive,
            fontWeight: FontWeight.w700,
          )
        : textTheme.bodySmall?.copyWith(
            color: colors.itemPrimary,
            fontWeight: FontWeight.w600,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        Row(
          spacing: AppSpacing.related,
          children: [
            Expanded(
              child: Text(
                title,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.itemPrimary,
                ),
              ),
            ),
            if (style == 2)
              Text(valueLabel, style: valueStyle)
            else
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.related,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: colors.lowBackgroundOnCard,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                ),
                child: Text(valueLabel, style: valueStyle),
              ),
          ],
        ),
        switch (style) {
          1 => _buildSteppedTrack(context),
          2 => _buildCapsuleTrack(context),
          _ => _buildDualTrack(context),
        },
        _buildLegend(context),
      ],
    );
  }

  /// 0 双轨量尺：上轨系统已用只读，下轨为本游戏分配可拖
  Widget _buildDualTrack(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final usedRatio = totalGB <= 0 ? 0.0 : (usedGB / totalGB).clamp(0.0, 1.0);
    final trackColor = colors.highBackgroundOnCard;
    final usedFill = colors.itemSecondary.withValues(alpha: 0.8);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        Row(
          spacing: AppSpacing.related,
          children: [
            SizedBox(
              width: 56,
              child: Text(
                '系统已用',
                maxLines: 1,
                style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: SizedBox(
                      height: 6,
                      child: Stack(
                        children: [
                          Positioned.fill(child: ColoredBox(color: trackColor)),
                          Positioned(
                            left: 0,
                            top: 0,
                            bottom: 0,
                            width: width * usedRatio,
                            child: ColoredBox(color: usedFill),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Text(
              '${usedGB.toStringAsFixed(1)} GB',
              style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
            ),
          ],
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (detail) =>
                  _handleDrag(detail.localPosition.dx, width),
              onHorizontalDragUpdate: (detail) =>
                  _handleDrag(detail.localPosition.dx, width),
              child: SizedBox(
                height: _thumbHeight,
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: SizedBox(
                        height: _trackHeight,
                        width: width,
                        child: ColoredBox(color: trackColor),
                      ),
                    ),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: SizedBox(
                        height: _trackHeight,
                        width: width * _visualRatio,
                        child: ColoredBox(color: colors.interactive),
                      ),
                    ),
                    Positioned(
                      left: (_visualRatio * width - _thumbWidth / 2).clamp(
                        0.0,
                        (width - _thumbWidth).clamp(0.0, width),
                      ),
                      child: _thumb(colors.interactive),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  /// 1 细分档点：细轨道 + 圆手柄，下面按档位画稀疏刻度点，拖动吸附到档位
  Widget _buildSteppedTrack(BuildContext context) {
    final colors = AppColors.of(context);
    final trackColor = colors.highBackgroundOnCard;
    final tickCount = (divisions + 1).clamp(2, 13);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (detail) => _handleDrag(detail.localPosition.dx, width),
          onHorizontalDragUpdate: (detail) =>
              _handleDrag(detail.localPosition.dx, width),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.tight,
            children: [
              SizedBox(
                height: 24,
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: SizedBox(
                        height: 10,
                        width: width,
                        child: ColoredBox(color: trackColor),
                      ),
                    ),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: SizedBox(
                        height: 10,
                        width: width * _visualRatio,
                        child: ColoredBox(color: colors.interactive),
                      ),
                    ),
                    Positioned(
                      left: (_visualRatio * width - 9).clamp(
                        0.0,
                        (width - 18).clamp(0.0, width),
                      ),
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: colors.interactive,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: colors.cardBackground,
                            width: AppBorderWidth.emphasis,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 6,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < tickCount; i++)
                      Container(
                        width: 2,
                        height: i == 0 || i == tickCount - 1 ? 6 : 4,
                        color: colors.border,
                      ),
                  ],
                ),
              ),
              Row(
                children: [
                  Text(
                    minLabel,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: colors.itemHint),
                  ),
                  const Spacer(),
                  Text(
                    maxLabel,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: colors.itemHint),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// 2 胶囊读数：两端步进按钮 + 可拖轨道，读数用大号强调字
  Widget _buildCapsuleTrack(BuildContext context) {
    final colors = AppColors.of(context);
    final trackColor = colors.highBackgroundOnCard;
    final unit = divisions <= 0 ? 1.0 : 1 / divisions;

    return Row(
      spacing: AppSpacing.related,
      children: [
        _StepButton(
          icon: Icons.remove_rounded,
          enabled: _ratio > 0,
          onTap: () => onChanged((_ratio - unit).clamp(0.0, 1.0)),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (detail) =>
                    _handleDrag(detail.localPosition.dx, width),
                onHorizontalDragUpdate: (detail) =>
                    _handleDrag(detail.localPosition.dx, width),
                child: SizedBox(
                  height: _thumbHeight,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        child: SizedBox(
                          height: 8,
                          width: width,
                          child: ColoredBox(color: trackColor),
                        ),
                      ),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        child: SizedBox(
                          height: 8,
                          width: width * _visualRatio,
                          child: ColoredBox(color: colors.interactive),
                        ),
                      ),
                      Positioned(
                        left: (_visualRatio * width - 8).clamp(
                          0.0,
                          (width - 16).clamp(0.0, width),
                        ),
                        child: Container(
                          width: 16,
                          height: 16,
                          decoration: BoxDecoration(
                            color: colors.interactive,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: colors.cardBackground,
                              width: AppBorderWidth.emphasis,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        _StepButton(
          icon: Icons.add_rounded,
          enabled: _ratio < 1,
          onTap: () => onChanged((_ratio + unit).clamp(0.0, 1.0)),
        ),
      ],
    );
  }

  /// 底部一行关系说明：已用 / 可分配 / 档位范围
  Widget _buildLegend(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final style = textTheme.bodySmall?.copyWith(color: colors.itemHint);

    return Row(
      spacing: AppSpacing.related,
      children: [
        Text('物理内存 ${_rankLabel(totalGB)}', style: style),
        Text('·', style: style),
        Text('系统已用 ${usedGB.toStringAsFixed(1)} GB', style: style),
        const Spacer(),
        Text('$minLabel – $maxLabel', style: style),
      ],
    );
  }

  Widget _thumb(Color accent) {
    return Container(
      width: _thumbWidth,
      height: _thumbHeight,
      decoration: BoxDecoration(
        color: accent,
        borderRadius: BorderRadius.circular(_thumbWidth / 2),
      ),
    );
  }
}

/// 胶囊读数的步进按钮：一档 ±
class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.onTap,
    required this.enabled,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return CuPressable(
      enabled: enabled,
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      backgroundColor: colors.lowBackgroundOnCard,
      child: SizedBox(
        width: 28,
        height: 28,
        child: Icon(
          icon,
          size: AppIconSize.inline,
          color: enabled ? colors.itemSecondary : colors.itemHint,
        ),
      ),
    );
  }
}

/// 模组文件夹按钮：走加载器的版本有两个模组目录（Copper 原生 / 原版），
/// **点击**弹菜单选一个；只有一个目录时直接执行 [onPick]
///
/// 用铜菜单（[ContextMenu.showBelow]）而不是自己拼弹窗：位置策略、点外部关闭、
/// Esc 关闭都由它负责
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
          : () => ContextMenu.showBelow(
              context: context,
              entries: [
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
      onTap: () => ContextMenu.showBelow(
        context: context,
        entries: [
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
    this.animate = true,
    this.enterEpoch = 0,
    this.onLoaded,
    this.live = true,
    this.snapshotEntries = const [],
    this.onEntries,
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
        }
      },
    );
  }

  void _clearSelection() {
    setState(() => _selectedIds.clear());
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

  /// 设置行：标题 + 一句说明 + 右侧控件；窄屏宽控件折行
  Widget _buildRow({
    required String title,
    required String description,
    required Widget control,
    double? controlWidth,
    double controlMinWidth = 110,
  }) {
    return VersionSettingRow(
      title: title,
      description: description,
      control: control,
      controlWidth: controlWidth,
      controlMinWidth: controlMinWidth,
    );
  }

  /// 顶部筛选区：状态分段 + Copper 开关 + 搜索框
  List<Widget> _buildFilterRows() {
    return [
      _buildRow(
        title: '按状态筛选',
        description: '只看已启用或已禁用的模组，和单个模组的启停状态同步',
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
        description: '只显示由 Copper 加载器加载的原生模组',
        control: CuSwitch(
          value: _copperOnly,
          onChanged: (value) => setState(() => _copperOnly = value),
        ),
        controlMinWidth: 52,
      ),
      _buildRow(
        title: '搜索模组',
        description: '按模组名称或作者过滤列表',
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

  /// 批量操作条：启用 / 禁用 / 删除 / 全选 / 取消选择
  Widget _buildActionBar(int selectedCount) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.group,
        vertical: AppSpacing.related,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.related,
        children: [
          Text(
            '已选 $selectedCount 个模组',
            style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
          ),
          Wrap(
            spacing: AppSpacing.related,
            runSpacing: AppSpacing.related,
            children: [
              CuButton(
                kind: CuButtonKind.plain,
                label: '启用',
                icon: Icons.check,
                onTap: () => _batchToggle(true),
              ),
              CuButton(
                kind: CuButtonKind.plain,
                label: '禁用',
                icon: Icons.block,
                onTap: () => _batchToggle(false),
              ),
              CuButton(
                kind: CuButtonKind.plain,
                label: '删除',
                icon: Icons.delete_outline,
                danger: true,
                onTap: _batchDelete,
              ),
              CuButton(
                kind: CuButtonKind.quiet,
                label: '全选',
                icon: Icons.select_all,
                onTap: _toggleSelectAll,
              ),
              CuButton(
                kind: CuButtonKind.quiet,
                label: '取消选择',
                icon: Icons.close,
                onTap: _clearSelection,
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visibleEntries();
    final selectedCount = _selectedIds.length;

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
          children: _buildFilterRows(),
        ),
        VersionSettingCard(
          enterKey: 'mods-installed',
          order: 2,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '已安装 (${visible.length})',
          subtitle: '右键或长按单个模组可以启停 / 删除；核心模组由加载器维护',
          children: [_buildInstalledPanel(visible)],
        ),
        if (selectedCount != 0)
          VersionSettingCard(
            enterKey: 'mods-batch',
            order: 3,
            animate: widget.animate,
            enterEpoch: widget.enterEpoch,
            title: '批量操作',
            subtitle: '选中的模组一起启用 / 禁用 / 删除；危险动作放在这组最后',
            children: [_buildActionBar(selectedCount)],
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
