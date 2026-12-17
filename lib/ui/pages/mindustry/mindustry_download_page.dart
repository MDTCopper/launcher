import 'dart:async';
import 'dart:convert';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/mindustry/mindustry_release_list_snapshot.dart';
import 'package:copper_launcher/data/net/mindustry/mindustry_release_manifest.dart';
import 'package:copper_launcher/domain/loader_library.dart';
import 'package:copper_launcher/domain/mindustry_body.dart';
import 'package:copper_launcher/ui/components/animation/section_stage.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/collection/cu_collection_view.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_bottom_sheet_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/scroll/lazy_column.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/tile/navigation_tile.dart';
import 'package:copper_launcher/ui/components/version/version_action_tile.dart';
import 'package:copper_launcher/ui/components/version/version_section_header.dart';
import 'package:copper_launcher/ui/dialog/loader_picker_dialog.dart';
import 'package:copper_launcher/ui/feature/images.dart';
import 'package:copper_launcher/ui/page_framework/list_view_page.dart';
import 'package:copper_launcher/ui/page_framework/page_navigation_rail.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/page_view_mode.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:copper_launcher/util/io/remote_data.dart';
import 'package:copper_launcher/util/mindustry_major_version.dart';
import 'package:copper_launcher/util/validate/windows_file_name_validator.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:flutter/services.dart';

import '../../../core/app_config.dart';
import '../../../core/app_constant.dart';
import '../../../domain/task_manager.dart';
import '../../../domain/tasks/mindustry_download_task.dart';

import '../../vars.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

part 'actions.dart';
part 'dialogs.dart';
part 'views.dart';

/// 版本列表排序方式
enum _ReleaseSortMode {
  latest('最新发布'),
  buildAsc('版本号'),
  name('名称');

  const _ReleaseSortMode(this.label);

  final String label;

  String localizedLabel(BuildContext context) {
    final l10n = context.maybeL10n ?? AppL10n.current;
    return switch (this) {
      _ReleaseSortMode.latest => l10n.mindustrySortLatest,
      _ReleaseSortMode.buildAsc => l10n.mindustrySortBuildAsc,
      _ReleaseSortMode.name => l10n.mindustrySortName,
    };
  }
}

/// 一个大版本的筛选项：标签、条数与版本区间（随列表数据重算并缓存）
typedef _MajorFilter = ({
  MindustryMajorVersion major,
  int count,
  String range,
});

/// Mindustry 游戏本体下载页：按「集合浏览 / 管理页」模板排布
///
/// 页面只负责头部块（身份卡 / 最新版快捷下载 / 统计 / 工具栏）与一个
/// **惰性版本列表**：外层全量滚动 + 内部 `CuLazyColumn` 按需懒加载，卡片与列表两种视图都
/// 只构建首屏；筛选结果、分类计数与统计文案缓存在字段里，切分类 / 排序 /
/// 搜索只重算缓存，不重播整页入场，也不重建全部条目
class MindustryDownloadPage extends StatefulWidget {
  const MindustryDownloadPage({super.key});

  /// 仅供测试：让列表停在载入态，用于渲染骨架样张
  @visibleForTesting
  static bool debugForceLoading = false;

  /// 仅供测试：版本列表的真实加载次数（resize / 切分类不应增加）
  @visibleForTesting
  static int debugFetchCount = 0;

  /// 仅供测试：版本条目（卡片 / 行）的构建次数（证明惰性构建生效）
  @visibleForTesting
  static int debugEntryBuildCount = 0;

  /// 仅供测试：载入骨架的键（resize 探针据此断言没有骨架闪现）
  static const Key skeletonKey = ValueKey('mindustry-skeleton');

  /// 仅供测试：塞入版本列表并标记来源，避免用例发起真实网络请求
  @visibleForTesting
  static void debugSeed({
    required List<MindustryRelease> versions,
    MindustryRelease? latestBeta,
  }) {
    _MindustryDownloadPageState._versionList
      ..clear()
      ..addAll(versions);
    _MindustryDownloadPageState._latestBeta = latestBeta;
    _MindustryDownloadPageState._versionListSource =
        config.setting.downloadOptions.bodySource;
  }

  /// 仅供测试：清空静态缓存、计数器与强制载入标记
  @visibleForTesting
  static void debugReset() {
    _MindustryDownloadPageState._versionList.clear();
    _MindustryDownloadPageState._latestBeta = null;
    _MindustryDownloadPageState._versionListSource = null;
    debugForceLoading = false;
    debugFetchCount = 0;
    debugEntryBuildCount = 0;
  }

  @override
  State<StatefulWidget> createState() => _MindustryDownloadPageState();
}

class _MindustryDownloadPageState extends State<MindustryDownloadPage> {
  static final List<MindustryRelease> _versionList = [];

  /// 最新 be；拿不到（网络 / 限流）时为 null，页面不显示该入口
  static MindustryRelease? _latestBeta;

  /// 当前这份列表是按哪个来源策略拉的：设置里改了策略就得重拉
  static BodySourceStrategy? _versionListSource;

  /// 视图模式的持久化键（沿用 `customSetting`，不新增 schema）
  static const String _viewModeKey = 'mindustry_download';

  /// 宽屏分类侧栏宽度
  static const double _wideRailWidth = 204;

  /// 工具栏控件统一高度：与 CuSegment / CuSearchField 默认 40 对齐
  static const double _toolbarControlHeight = 40.0;

  /// 卡片模式单卡高度：与骨架同高，载入完成不跳动
  static const double _cardHeight = 124;

  /// 列表模式单行高度估值（骨架与真实行同高）
  static const double _listRowHeight = 60;

  /// 集合内容区挂接外层路由舞台的起始槽位
  static const int _firstEntrySlot = 4;

  /// 是否还在拉版本列表：统计行据此显示载入文案（与骨架态同一判定）
  bool _loading = true;

  /// 列表是否拉取失败（失败态给重试；空态由筛选结果判定）
  bool _failed = false;

  /// 载入代号：连续刷新时只认最后一次回包
  int _loadGeneration = 0;

  final TextEditingController _searchController = TextEditingController();

  /// 分类：0 全部 / 1..n 对应 [_categories] 的下标
  int _category = 0;

  _ReleaseSortMode _sortMode = _ReleaseSortMode.latest;
  CuCollectionViewMode _viewMode = CuCollectionViewMode.cards;
  String _searchQuery = '';

  /// 分类筛选缓存（条数与区间）：只在数据 / 分类变化时重算
  List<_MajorFilter> _categories = const [];

  /// 当前筛选 + 排序后的可见版本：只在数据 / 分类 / 排序 / 搜索变化时重算
  List<MindustryRelease> _visible = const [];

  /// 统计行文案（含当前分类的区间）：与 [_visible] 同一次重算
  String _statsLine = '';

  /// 数据域切换代号；分类 / 排序 / 清空筛选时自增以驱动中层舞台过渡
  int _dataEpoch = 0;

  /// 中层数据舞台的空间大方向指挥
  StageDirection _dataDirection = StageDirection.none;

  @override
  void initState() {
    super.initState();
    _viewMode = PageViewModeStore.read(
      _viewModeKey,
      defaultMode: CuCollectionViewMode.cards,
    );
    _searchController.addListener(_onSearchChanged);
    unawaited(_loadVersionAssets());
  }

  @override
  void dispose() {
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    super.dispose();
  }


  /// 异常信息里的响应预览：压成一行并截断，别把整页 HTML 打进日志
  static String _preview(String raw) {
    final text = removeNewlines(raw);
    return text.length <= 120 ? text : '${text.substring(0, 120)}…';
  }


  void _setState(VoidCallback fn) => setState(fn);

  /// 该版本是否已在本机本体库下载过（可直接复用本地 jar 创建新版本）
  bool _isReleaseDownloaded(MindustryRelease release) =>
      MindustryBody.findUsableLibraryBody(
        isBe: release.isBe,
        release: release.tag,
      ) !=
      null;

  @override
  Widget build(BuildContext context) {
    //设置里改了来源策略就重拉列表：页面可能还留在路由栈里，不会重跑 initState
    if (_versionListSource != config.setting.downloadOptions.bodySource) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshVersions();
      });
    }

    return MainPageLayout(
      usePageSwitcher: false,
      railSide: MainRailSide.left,
      pageBuilder: (context, tier) => _buildPageBody(tier),
    );
  }

}
