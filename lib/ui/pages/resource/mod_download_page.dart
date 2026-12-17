import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/mod_version_gate.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/data_index/data_index_client.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/mod_download_task.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/collection/cu_collection_view.dart';
import 'package:copper_launcher/ui/components/core/cu_expand.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/future/mod_icon_loader.dart';
import 'package:copper_launcher/ui/components/future/readme_loader.dart';
import 'package:copper_launcher/ui/components/overlay_layer/action_slide_layer.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_bottom_sheet_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/overlay_layer/dropdown_layer.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/feature/images.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/page_view_mode.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/format/time_since.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:copper_launcher/util/io/print_on_debug.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../setting/setting_page.dart';

/// 版本列表拉取结果
///
/// 用于区分「网络 / 接口失败」与「模组确实没有发布版本」——前者不能说成
/// 模组的问题（[ModMetaFetchStatus.networkError] 尤其常见于代理刚变动时）
enum ModMetaFetchStatus { ok, networkError, apiError }

/// 模组下载 / 版本详情页：单个模组的身份卡 + 版本集合（列表 / 卡片）
class ModDownloadPage extends StatefulWidget {
  const ModDownloadPage({super.key});

  /// 测试注入：模拟当前选中游戏版本（没有真实版本配置时用于验证不兼容红色）
  @visibleForTesting
  static String? debugSelectedVersionOverride;

  /// 版本列表拉取入口调用次数（探针用）
  @visibleForTesting
  static int debugReleasesFetchCalls = 0;

  /// 版本行 / 卡片构建次数（探针用）
  @visibleForTesting
  static int debugRowBuilds = 0;

  @visibleForTesting
  static void debugResetCounters() {
    debugReleasesFetchCalls = 0;
    debugRowBuilds = 0;
  }

  /// 测试注入：预填版本缓存，避免用例里发真实网络请求
  @visibleForTesting
  static void debugSeedForTesting({
    required ModOfficialListEntry mod,
    required List<ModRelease> releases,
  }) {
    _ModDownloadPageState.modMetasMapCache
      ..clear()
      ..[mod.repo] = releases;
  }

  @override
  State<StatefulWidget> createState() => _ModDownloadPageState();
}

class _ModDownloadPageState extends State<ModDownloadPage> {
  /// 视图模式（卡片 / 列表）持久化键
  static const String _viewModePageKey = 'resource_mod_releases';

  static const int _perPage = 25;

  late ModOfficialListEntry modListMeta;
  final selectedVersion = config.versionOptions.selectedVersion;

  int index = 1;

  static final Map<String, List<ModRelease>> modMetasMapCache = {};

  List<ModRelease> get metas => modMetasMapCache[modListMeta.repo] ?? [];

  /// 版本文件路径为空：说明索引里这个模组没有版本数据
  bool get _hasReleasesPath =>
      (modListMeta.releasesPath ?? '').isNotEmpty;

  /// 最近一次版本列表拉取的结果（详情弹窗据此区分「没发布」与「获取失败」）
  ModMetaFetchStatus _lastFetchStatus = ModMetaFetchStatus.ok;

  CuCollectionViewMode _viewMode = CuCollectionViewMode.list;

  ModMetaFetchStatus _status(ModMetaFetchStatus status) =>
      _lastFetchStatus = status;

  /// 版本列表 Future：字段化，只在重试时替换（build 里新建会闪加载态）
  Future<ModMetaFetchStatus>? _fetchFuture;

  /// 本页路由段后缀是模组名
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map && args['mod'] is ModOfficialListEntry) {
      PageTopBar.of(
        context,
      ).setSuffix((args['mod'] as ModOfficialListEntry).name);
    }
  }

  @override
  void initState() {
    super.initState();
    _viewMode = PageViewModeStore.read(
      _viewModePageKey,
      defaultMode: CuCollectionViewMode.list,
    );
  }

  Future<ModMetaFetchStatus> get _fetchFutureOfCurrentPage =>
      _fetchFuture ??= _fetchReleases();

  /// 重试版本列表拉取（强制刷新索引缓存）
  void _retryFetch() => setState(() {
    _fetchFuture = _fetchReleases(refresh: true);
  });

  /// 拉该模组的版本文件：走公共数据索引（自带 TTL 缓存与镜像 / 离线回退），
  /// 不再逐版本请求 GitHub release / raw 元数据文件
  Future<ModMetaFetchStatus> _fetchReleases({bool refresh = false}) async {
    ModDownloadPage.debugReleasesFetchCalls++;
    final cached = modMetasMapCache[modListMeta.repo];
    // 已有缓存（刚进过这页 / 测试注入）：不重复拉，返回上一份结果
    if (!refresh && cached != null && cached.isNotEmpty) {
      return _status(ModMetaFetchStatus.ok);
    }
    final releasesPath = modListMeta.releasesPath ?? '';
    if (releasesPath.trim().isEmpty) {
      modMetasMapCache[modListMeta.repo] = const [];
      return _status(ModMetaFetchStatus.ok);
    }

    try {
      final releases = await DataIndexClient.loadModReleases(
        releasesPath,
        refresh: refresh,
      );
      if (releases == null) {
        return _status(ModMetaFetchStatus.networkError);
      }
      final list = ModRelease.listFromDataIndexVersions(
        releases.versions,
        isJava: modListMeta.hasJava,
      );
      modMetasMapCache[modListMeta.repo] = list;
      if (mounted) setState(() {});
      return _status(ModMetaFetchStatus.ok);
    } catch (error) {
      printOnDebug(error);
      return _status(ModMetaFetchStatus.networkError);
    }
  }

  void _move(int to) => setState(() {
    index = to;
  });

  void _setViewMode(CuCollectionViewMode mode) {
    if (mode == _viewMode) return;
    setState(() => _viewMode = mode);
  }

  void _goToUrl(String url) async {
    final uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.inAppWebView);
  }

  /// 模组详情
  void _showDetail() => CuDialog.showPanel<void>(
    context,
    title: modListMeta.name,
    icon: CuIcons.mod,
    maxWidth: 640,
    contentMaxHeight: 480,
    builder: (dialogContext) => buildModDetailPanel(dialogContext),
    actions: [
      CuDialogAction<void>(label: AppLocalizations.of(context).commonClose, style: CuDialogActionStyle.primary),
    ],
  );

  void _showReadme() => CuDialog.showPanel<void>(
    context,
    title: '${modListMeta.name} README',
    icon: CuIcons.article,
    maxWidth: 720,
    contentMaxHeight: 540,
    builder: (_) => ModNetReadmeLoader(mod: modListMeta),
    actions: [
      CuDialogAction<void>(label: AppLocalizations.of(context).commonClose, style: CuDialogActionStyle.primary),
    ],
  );

  /// 下载最新版本：Java 有 release → 选 asset；否则下载最新源码
  void _downloadLatest() {
    final latest = metas.firstOrNull;
    if (modListMeta.hasJava && latest != null) {
      _buildDownloadPopup(latest);
    } else {
      _buildDownloadPopup(null, downloadSource: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is! Map || args['mod'] is! ModOfficialListEntry) {
      return Center(
        child: CuEmptyState(
          icon: CuIcons.linkOff,
          title: AppLocalizations.of(context).modDlMissingTitle,
          message: AppLocalizations.of(context).modDlMissingMsg,
        ),
      );
    }
    modListMeta = args['mod'] as ModOfficialListEntry;

    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = AppBreakpoints.isPortraitLayout(
          MediaQuery.sizeOf(context),
        );
        final compact = narrow || constraints.maxWidth < 640;
        final pagePadding = narrow ? AppSpacing.group : AppSpacing.section;
        final availableWidth = constraints.maxWidth - pagePadding * 2;

        return CuListView(
          key: const PageStorageKey<String>('mod-download-scroll'),
          padding: EdgeInsets.fromLTRB(
            pagePadding,
            pagePadding,
            pagePadding,
            AppSpacing.section,
          ),
          children: [
            _sectionEnter(0, _buildIdentityCard(compact: compact)),
            _buildWarningBar(),
            const SizedBox(height: AppSpacing.group),
            _sectionEnter(1, _buildToolbar()),
            const SizedBox(height: AppSpacing.group),
            _sectionEnter(
              2,
              _buildVersionStage(
                compact: compact,
                availableWidth: availableWidth,
              ),
            ),
            const ShellBottomNavSpacer(),
          ],
        );
      },
    );
  }

  /// 页内块级入场：身份卡 / 工具栏 / 版本集合各自的舞台槽位
  Widget _sectionEnter(int slot, Widget child) => StageItem(
    slot: slot,
    transitionBuilder: StageTransitions.fadeSlide(),
    child: child,
  );

  /// 顶部身份卡：图标 + 名称 / 类型 / 作者 / 简介 + 链接菜单 + 底部统计与主行动
  Widget _buildIdentityCard({required bool compact}) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final description = removeColorTags(
      removeNewlines(generalizeText(modListMeta.description)),
    ).trim();

    final header = Builder(
      builder: (anchorContext) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.tight,
          AppSpacing.tight,
          AppSpacing.tight,
          0,
        ),
        child: CuPressable(
          onTap: () => _openLinksMenu(anchorContext),
          borderRadius: AppRadius.itemShape,
          padding: const EdgeInsets.all(AppSpacing.related),
          child: Row(
            spacing: AppSpacing.group,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildModIcon(size: compact ? 44 : 52),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.tight,
                  children: [
                    Row(
                      spacing: AppSpacing.related,
                      children: [
                        Flexible(
                          child: Text(
                            modListMeta.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleLarge?.copyWith(
                              color: colors.itemPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (modListMeta.hasJava)
                          const CuBadge(
                            label: 'Java',
                            tone: CuBadgeTone.accent,
                          ),
                        if (modListMeta.hasScripts)
                          CuBadge(
                            label: AppLocalizations.of(context).modDlTagScripts,
                            tone: CuBadgeTone.note,
                          ),
                      ],
                    ),
                    Row(
                      spacing: AppSpacing.related,
                      children: [
                        Flexible(
                          child: Text(
                            generalizeText(modListMeta.author),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.itemSecondary,
                            ),
                          ),
                        ),
                        Icon(
                          CuIcons.star,
                          size: AppIconSize.inline,
                          color: colors.itemHint,
                        ),
                        Text(
                          '${modListMeta.stars}',
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.itemHint,
                          ),
                        ),
                      ],
                    ),
                    if (description.isNotEmpty)
                      Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.itemHint,
                        ),
                      ),
                  ],
                ),
              ),
              Icon(
                CuIcons.chevronDown,
                size: AppIconSize.item,
                color: colors.itemSecondary,
              ),
            ],
          ),
        ),
      ),
    );

    final latest = metas.firstOrNull;
    final rangeSummary = _versionRangeLabel(
      ranges: modListMeta.gameVersionRanges,
      minGameVersion: modListMeta.minGameVersion,
      maxSegments: 2,
    );
    final downloads = modListMeta.totalDownloads;
    final downloadsText = downloads == null
        ? ''
        : ' · ↓ ${formatDownloadCount(downloads)}';
    final incompatible = _metaVersionSupport() == false;
    final stats = Text(
      '${rangeSummary.isEmpty ? '' : '$rangeSummary · '}'
      '${latest == null ? AppLocalizations.of(context).modDlNoVersion : AppLocalizations.of(context).modDlLatestTag(latest.tag)}'
      '$downloadsText · ${AppLocalizations.of(context).commonUpdatedAgo(timeSince(modListMeta.lastUpdated))}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: textTheme.bodyMedium?.copyWith(
        color: incompatible ? colors.error : colors.itemPrimary,
      ),
    );

    return CuFrostedPanel(
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.panelShape,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.group,
              AppSpacing.tight,
              AppSpacing.group,
              AppSpacing.group,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.related,
              children: [
                stats,
                Wrap(
                  spacing: AppSpacing.tight,
                  runSpacing: AppSpacing.tight,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    CuButton(
                      label: (modListMeta.hasJava && latest == null)
                          ? AppLocalizations.of(context).modDlDownloadSource
                          : AppLocalizations.of(context).modDlDownloadLatest,
                      icon: CuIcons.download,
                      kind: CuButtonKind.solid,
                      size: compact ? CuButtonSize.compact : CuButtonSize.standard,
                      onTap: _downloadLatest,
                    ),
                    CuButton(
                      label: AppLocalizations.of(context).modDlDetails,
                      icon: Icons.info_outline_rounded,
                      kind: CuButtonKind.plain,
                      size: compact
                          ? CuButtonSize.compact
                          : CuButtonSize.standard,
                      onTap: _showDetail,
                    ),
                    CuButton(
                      label: 'README',
                      icon: CuIcons.readme,
                      kind: CuButtonKind.plain,
                      size: compact
                          ? CuButtonSize.compact
                          : CuButtonSize.standard,
                      onTap: _showReadme,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModIcon({required double size}) {
    final colors = AppColors.of(context);
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: ModNetworkIcon(
        modMeta: modListMeta,
        size: size,
        onMissing: Icon(
          CuIcons.mod,
          size: size * 0.5,
          color: colors.itemHint,
        ),
        onNetworkError: Icon(
          CuIcons.mod,
          size: size * 0.5,
          color: colors.itemHint,
        ),
      ),
    );
  }

  /// 打开模组外链菜单：窄屏走底部菜单，桌面走正下方上下文菜单
  void _openLinksMenu(BuildContext anchorContext) {
    final repo = modListMeta.repo;
    final entries = <ContextMenuEntry>[
      ContextMenuHeader(AppLocalizations.of(context).modDlLinksHeader),
      const ContextMenuDivider(),
      ContextMenuAction(
        icon: Icons.file_open_outlined,
        label: AppLocalizations.of(context).modDlRepoLink,
        onSelected: () => _goToUrl('https://github.com/$repo'),
      ),
      ContextMenuAction(
        icon: CuIcons.github,
        label: AppLocalizations.of(context).modDlAuthorLink,
        onSelected: () => _goToUrl('https://github.com/${repo.split('/').first}'),
      ),
      ContextMenuAction(
        icon: CuIcons.rocket,
        label: AppLocalizations.of(context).modDlGithubReleases,
        onSelected: () => _goToUrl('https://github.com/$repo/releases'),
      ),
    ];
    if (AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(context))) {
      CuBottomSheetMenu.showFromContextEntries(context, entries: entries);
      return;
    }
    ContextMenu.showBelow(
      context: anchorContext,
      entries: entries,
      relocateOnReopen: true,
    );
  }

  static const _kWarningSettingKey = 'warning bar of mod download page enable';

  /// 数据索引访问提示条（可关闭并持久化）
  Widget _buildWarningBar() {
    final visible =
        config.setting.getCustomSetting(_kWarningSettingKey, true) != false;
    return CuExpand(
      expanded: visible,
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.related),
        child: CuNotice(
          tone: CuNoticeTone.note,
          text: AppLocalizations.of(context).modDlIndexNotice,
          action: CuButton(
            label: AppLocalizations.of(context).commonOpenSettings,
            icon: CuIcons.openInNew,
            kind: CuButtonKind.quiet,
            size: CuButtonSize.compact,
            onTap: () => Navigator.pushNamed(context, otherSettingPageRouteKey),
          ),
          onClose: () {
            config.setting.customSetting[_kWarningSettingKey] = false;
            config.save();
            setState(() {});
          },
        ),
      ),
    );
  }

  /// 版本集合工具栏：视图切换 + 刷新版本列表（标题与统计在集合卡头里，避免重复）
  Widget _buildToolbar() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      spacing: AppSpacing.related,
      children: [
        CuButton(
          label: AppLocalizations.of(context).commonRefresh,
          icon: CuIcons.refresh,
          kind: CuButtonKind.plain,
          size: CuButtonSize.compact,
          onTap: _retryFetch,
        ),
        CuViewModeSwitch(mode: _viewMode, onChanged: _setViewMode),
      ],
    );
  }

  /// 版本集合：加载 / 失败 / 空 / 列表与卡片 + 本地翻页
  Widget _buildVersionStage({
    required bool compact,
    required double availableWidth,
  }) {
    final cached = modMetasMapCache[modListMeta.repo];
    return FutureBuilder<ModMetaFetchStatus>(
      future: _fetchFutureOfCurrentPage,
      builder: (context, snapshot) {
        final status = snapshot.data;
        final loading =
            snapshot.connectionState == ConnectionState.waiting &&
            cached == null;

        if (loading) {
          return _buildLoadingState();
        }
        if (cached == null && status != null && status != ModMetaFetchStatus.ok) {
          return _buildFetchFailedState(status);
        }
        if (metas.isEmpty) {
          return _buildNoReleaseState();
        }

        // data-index 版本文件一次最多 200 条，这里按 25/页本地翻页
        final totalPages = (metas.length + _perPage - 1) ~/ _perPage;
        final begin = (index - 1) * _perPage;
        final end = metas.length < index * _perPage
            ? metas.length
            : index * _perPage;
        final pageRows = begin >= metas.length
            ? const <ModRelease>[]
            : metas.sublist(begin, end);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.related,
          children: [
            CuCollectionView<ModRelease>(
              items: pageRows,
              mode: _viewMode,
              cardMinWidth: 300,
              maxColumns: 3,
              stageKey: ValueKey('mod-releases-${_viewMode.name}'),
              stageDirection: StageDirection.vertical,
              parentSlotOffset: 2,
              header: _buildCollectionHeader(
                compact: compact,
                availableWidth: availableWidth,
              ),
              rowBuilder: (context, mod, rowIndex) => KeyedSubtree(
                key: ValueKey('mod-release-${modListMeta.repo}-${mod.tag}'),
                child: _buildVersionRow(mod: mod, compact: compact),
              ),
              cardBuilder: (context, mod, cardIndex) => KeyedSubtree(
                key: ValueKey('mod-release-card-${modListMeta.repo}-${mod.tag}'),
                child: _buildVersionCard(mod: mod, compact: compact),
              ),
            ),
            if (totalPages > 1) _buildPager(totalPages: totalPages),
          ],
        );
      },
    );
  }

  Widget _buildLoadingState() {
    final colors = AppColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: AppRadius.panelShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.page),
      child: const Center(child: DotMatrixLoading(size: 36)),
    );
  }

  Widget _buildFetchFailedState(ModMetaFetchStatus status) {
    final colors = AppColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: AppRadius.panelShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.section,
        vertical: AppSpacing.page,
      ),
      child: CuErrorState(
        title: AppLocalizations.of(context).modDlFetchFailedTitle,
        message: AppLocalizations.of(context).modDlFetchFailedMsg,
        action: CuButton(
          label: AppLocalizations.of(context).commonRetry,
          icon: CuIcons.refresh,
          onTap: _retryFetch,
        ),
      ),
    );
  }

  Widget _buildNoReleaseState() {
    final colors = AppColors.of(context);
    final hasPath = _hasReleasesPath;
    return Container(
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: AppRadius.panelShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.section,
        vertical: AppSpacing.page,
      ),
      child: CuEmptyState(
        icon: Icons.inventory_2_outlined,
        title: hasPath ? AppLocalizations.of(context).modDlNoReleaseTitle : AppLocalizations.of(context).modDlNotIndexedTitle,
        message: !hasPath
            ? AppLocalizations.of(context).modDlNotIndexedMsg
            : modListMeta.hasJava
            ? AppLocalizations.of(context).modDlJavaNoJarMsg
            : AppLocalizations.of(context).modDlSourceFallbackMsg,
        action: CuButton(
          label: AppLocalizations.of(context).modDlDownloadSource,
          icon: CuIcons.download,
          onTap: () => _buildDownloadPopup(null, downloadSource: true),
        ),
      ),
    );
  }

  /// 集合顶栏：版本数量统计 + 交互提示
  Widget _buildCollectionHeader({
    required bool compact,
    required double availableWidth,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final inListCard = _viewMode == CuCollectionViewMode.list;
    // 说明行只在真正宽屏出现，标准 / 窄屏把宽度留给统计文案，避免挤压
    final showHint = !compact && availableWidth >= 900;

    return Padding(
      padding: inListCard
          ? const EdgeInsets.symmetric(
              horizontal: AppSpacing.section,
              vertical: AppSpacing.group,
            )
          : const EdgeInsets.symmetric(
              horizontal: AppSpacing.inline,
              vertical: AppSpacing.inline,
            ),
      child: Row(
        spacing: AppSpacing.related,
        children: [
          Text(
            AppLocalizations.of(context).modDlReleasesTitle,
            style: textTheme.titleSmall?.copyWith(
              color: colors.itemPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          Expanded(
            child: Text(
              AppLocalizations.of(context).modListSectionStats(metas.length, index),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
            ),
          ),
          if (showHint)
            Flexible(
              child: Text(
                AppLocalizations.of(context).modDlReleasesHint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
              ),
            ),
        ],
      ),
    );
  }

  /// 版本列表行：标签 / 版本名 + 支持情况 + 日期与下载量，行尾下载
  Widget _buildVersionRow({required ModRelease mod, required bool compact}) {
    ModDownloadPage.debugRowBuilds++;
    final tile = CuListTile(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.group : AppSpacing.section,
        vertical: AppSpacing.group,
      ),
      leading: const _VersionIcon(size: AppControlHeight.standard),
      title: Row(
        spacing: AppSpacing.tight,
        children: [
          Flexible(
            child: Text(
              mod.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          _buildSupportBadge(mod),
        ],
      ),
      subtitle: Wrap(
        spacing: AppSpacing.related,
        runSpacing: AppSpacing.inline,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _buildMetaText(CuIcons.tag, mod.tag),
          _buildMetaText(Icons.update_rounded, mod.releaseDate.split('T').first),
          // 新 index 版本文件不再给 downloadCount：缺失时整段省略，不显示 0
          if (mod.downloadCount case final count? when count > 0)
            _buildMetaText(CuIcons.arrowDown, AppLocalizations.of(context).modDlDownloadCount(count)),
        ],
      ),
      trailing: CuButton(
        label: AppLocalizations.of(context).commonDownload,
        icon: CuIcons.download,
        kind: CuButtonKind.plain,
        size: compact ? CuButtonSize.compact : CuButtonSize.standard,
        onTap: () => _buildDownloadPopup(mod),
      ),
      onTap: () => _buildDownloadPopup(mod),
    );

    // 组合菜单：右键 / 长按（铜菜单）+ 左滑（ActionSlideLayer）
    return ContextMenuActionField(
      menuBuilder: (context) => _buildMenuItems(mod),
      actions: _buildSwipeActions(mod),
      child: tile,
    );
  }

  /// 版本卡片：标签 / 版本名 + 支持情况 + 日期 / 下载量，底部下载
  Widget _buildVersionCard({required ModRelease mod, required bool compact}) {
    ModDownloadPage.debugRowBuilds++;
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return ContextMenuActionField(
      menuBuilder: (context) => _buildMenuItems(mod),
      child: Container(
        clipBehavior: Clip.antiAlias,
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
              blurRadius: 12,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: CuPressable(
          onTap: () => _buildDownloadPopup(mod),
          borderRadius: AppRadius.panelShape,
          padding: const EdgeInsets.all(AppSpacing.group),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.related,
            children: [
              Row(
                spacing: AppSpacing.related,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _VersionIcon(size: 40),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: AppSpacing.inline,
                      children: [
                        Text(
                          mod.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall?.copyWith(
                            color: colors.itemPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          mod.tag,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.itemHint,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildSupportBadge(mod),
                ],
              ),
              Row(
                spacing: AppSpacing.related,
                children: [
                  _buildMetaText(
                    Icons.update_rounded,
                    mod.releaseDate.split('T').first,
                  ),
                  // 下载量缺失时整段省略（新 index 版本文件不再提供）
                  if (mod.downloadCount case final count? when count > 0)
                    _buildMetaText(CuIcons.arrowDown, AppLocalizations.of(context).modDlDownloadCount(count)),
                  const Spacer(),
                  CuButton(
                    label: AppLocalizations.of(context).commonDownload,
                    icon: CuIcons.download,
                    kind: CuButtonKind.plain,
                    size: CuButtonSize.compact,
                    onTap: () => _buildDownloadPopup(mod),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 版本兼容性徽标：只显示版本区间文本（`146-160.7`，无区间回落 `154+`）；
  /// 不兼容红色、兼容成功色、无法判断中性色；只保留区间与颜色，不输出兼容性文字
  Widget _buildSupportBadge(ModRelease mod) {
    final label = _versionRangeLabel(
      ranges: mod.gameVersionRanges,
      minGameVersion: mod.minGameVersion,
    );
    if (label.isEmpty) return const SizedBox.shrink();

    final target = _targetGameVersion;
    if (target.isEmpty) {
      return CuBadge(label: label, tone: CuBadgeTone.neutral);
    }
    final targetNumber = _targetGameVersionNumber;
    final threshold = modListMeta.hasJava
        ? ModVersionGate.instance.java.resultOf(targetNumber ?? 0)
        : ModVersionGate.instance.mod.resultOf(targetNumber ?? 0);
    final support = resolveGameVersionSupport(
      ranges: mod.gameVersionRanges,
      targetVersion: target,
      targetVersionNumber: targetNumber,
      legacyThreshold: threshold,
      minGameVersion: mod.minGameVersion,
    );
    if (support == null) {
      return CuBadge(label: label, tone: CuBadgeTone.neutral);
    }
    return CuBadge(
      label: label,
      tone: support ? CuBadgeTone.success : CuBadgeTone.danger,
    );
  }

  /// 版本区间文本：有区间用纯区间（多段 ` / `），无区间回落 `154+`；都没有为空
  String _versionRangeLabel({
    required List<GameVersionRange> ranges,
    required String? minGameVersion,
    int maxSegments = 1,
  }) {
    if (ranges.isNotEmpty) {
      return formatGameVersionRanges(ranges, maxSegments: maxSegments);
    }
    return formatFallbackMinGameVersion(minGameVersion);
  }

  /// 当前用于判断兼容性的目标游戏版本（真实版本字符串）；空串表示无法判断
  String get _targetGameVersion {
    final override = ModDownloadPage.debugSelectedVersionOverride;
    final selected = selectedVersion;
    final raw = override ?? selected?.release ?? '';
    return raw.trim();
  }

  /// 当前目标游戏版本数值（旧口径回落用）
  double? get _targetGameVersionNumber =>
      parseGameVersionNumber(_targetGameVersion);

  /// 该模组在当前目标版本下是否兼容；null = 无法判断
  bool? _metaVersionSupport() {
    final target = _targetGameVersion;
    if (target.isEmpty) return null;
    final targetNumber = _targetGameVersionNumber;
    final threshold = modListMeta.hasJava
        ? ModVersionGate.instance.java.resultOf(targetNumber ?? 0)
        : ModVersionGate.instance.mod.resultOf(targetNumber ?? 0);
    return resolveGameVersionSupport(
      ranges: modListMeta.gameVersionRanges,
      targetVersion: target,
      targetVersionNumber: targetNumber,
      legacyThreshold: threshold,
      minGameVersion: modListMeta.minGameVersion,
    );
  }

  Widget _buildMetaText(IconData icon, String text) {
    final colors = AppColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.inline,
      children: [
        Icon(icon, size: AppIconSize.inline, color: colors.itemHint),
        Text(
          text,
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: colors.itemHint),
        ),
      ],
    );
  }

  /// 翻页条：上一页 / 页码 / 下一页，样式统一走 CuIconButton
  Widget _buildPager({required int totalPages}) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: AppSpacing.tight,
      children: [
        CuIconButton(
          icon: CuIcons.chevronLeft,
          size: AppControlHeight.compact,
          iconSize: AppIconSize.inline,
          hint: AppLocalizations.of(context).commonPrevPage,
          enabled: index > 1,
          onTap: index > 1 ? () => _move(index - 1) : null,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.related),
          child: Text(
            AppLocalizations.of(context).commonPageOf(index, totalPages),
            style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
          ),
        ),
        CuIconButton(
          icon: CuIcons.chevronRight,
          size: AppControlHeight.compact,
          iconSize: AppIconSize.inline,
          hint: AppLocalizations.of(context).commonNextPage,
          enabled: index < totalPages,
          onTap: index < totalPages ? () => _move(index + 1) : null,
        ),
      ],
    );
  }

  /// 右键 / 长按菜单内容
  List<ContextMenuEntry> _buildMenuItems(ModRelease mod) {
    return [
      ContextMenuAction(
        icon: CuIcons.folder,
        label: AppLocalizations.of(context).modDlDownloadSource,
        onSelected: () => _buildDownloadPopup(mod, downloadSource: true),
      ),
      ContextMenuAction(
        icon: Icons.outbond_outlined,
        label: AppLocalizations.of(context).modDlReleaseDetails,
        // 版本详情 = 跳转到 GitHub 该 tag 的详情页
        onSelected: () => _goToUrl(
          'https://github.com/${modListMeta.repo}/releases/tag/${mod.tag}',
        ),
      ),
    ];
  }

  /// 滑动菜单动作：下载源码 + 版本详情
  List<Widget> _buildSwipeActions(ModRelease mod) {
    return [
      const SizedBox(width: 4),
      SlideActionButton(
        icon: const Icon(CuIcons.folder),
        label: AppLocalizations.of(context).modDlDownloadSource,
        onTap: () => _buildDownloadPopup(mod, downloadSource: true),
      ),
      const SizedBox(width: 4),
      SlideActionButton(
        icon: const Icon(Icons.outbond_outlined),
        label: AppLocalizations.of(context).modDlReleaseDetails,
        onTap: () => _goToUrl(
          'https://github.com/${modListMeta.repo}/releases/tag/${mod.tag}',
        ),
      ),
    ];
  }

  /// [dialogContext] 必须是弹窗自己的 context：主题 / MediaQuery 依赖要落在
  /// 弹窗元素上——若借用页面的 context，关闭弹窗后页面仍带着 MediaQuery 依赖，
  /// 一调整窗口就会反复重建页面
  Widget buildModDetailPanel(BuildContext dialogContext) {
    final theme = Theme.of(dialogContext);
    final colors = AppColors.of(dialogContext);
    final latest = metas.firstOrNull;
    final rangeText = _versionRangeLabel(
      ranges: modListMeta.gameVersionRanges,
      minGameVersion: modListMeta.minGameVersion,
      maxSegments: 2,
    );
    final incompatible = _metaVersionSupport() == false;

    /// 类型文本：只用官方列表声明的 hasScripts / hasJava
    ///
    /// 不回看历史 release 去猜类型——模组自己不维护发布（最新版本没附件等）
    /// 是模组的问题；官方列表也没声明时返回 null
    String? typesOfMeta() {
      final types = [
        if (modListMeta.hasScripts) AppLocalizations.of(context).modDlTagScripts,
        if (modListMeta.hasJava) 'Java',
      ];
      return types.isEmpty ? null : types.join(' + ');
    }

    Widget buildDetailRow(
      ThemeData theme,
      AppColors colors,
      String label,
      Widget value,
    ) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(color: colors.itemHint),
          ),
        ),
        Expanded(child: value),
      ],
    );

    String sizeText(int bytes) {
      if (bytes >= GB) return '${(bytes / GB).toStringAsFixed(2)} GB';
      if (bytes >= MB) return '${(bytes / MB).toStringAsFixed(1)} MB';
      if (bytes >= KB) return '${(bytes / KB).toStringAsFixed(0)} KB';
      return '$bytes B';
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TemplateSpace.md,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 64,
              width: 64,
              child: ModNetworkIcon(modMeta: modListMeta, size: 64),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  Wrap(
                    spacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      GestureDetector(
                        onTap: () => _goToUrl(
                          'https://github.com/${modListMeta.repo.split('/').first}',
                        ),
                        child: Text(
                          generalizeText(modListMeta.author),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                      Text('·', style: theme.textTheme.bodyMedium),
                      GestureDetector(
                        onTap: () => _goToUrl(
                          'https://github.com/${modListMeta.repo}',
                        ),
                        child: Text(
                          modListMeta.repo,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Icon(Icons.star_border_sharp, size: 16),
                      Text(
                        '${modListMeta.stars}',
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        AppLocalizations.of(context).commonUpdatedAgo(timeSince(modListMeta.lastUpdated)),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.itemHint,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),

        //版本范围 + 下载量、类型、最新版本
        Column(
          spacing: 8,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildDetailRow(
              theme,
              colors,
              AppLocalizations.of(context).modDlMetaVersionRange,
              Text(
                rangeText.isEmpty ? '—' : rangeText,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: incompatible ? colors.error : colors.itemPrimary,
                ),
              ),
            ),
            if (modListMeta.totalDownloads != null)
              buildDetailRow(
                theme,
                colors,
                AppLocalizations.of(context).modDlMetaTotalDownloads,
                Text(
                  formatDownloadCount(modListMeta.totalDownloads),
                  style: theme.textTheme.bodyLarge,
                ),
              ),
            if (typesOfMeta() case final type?)
              buildDetailRow(
                theme,
                colors,
                AppLocalizations.of(context).modDlMetaType,
                Text(type, style: theme.textTheme.bodyLarge),
              ),
            buildDetailRow(
              theme,
              colors,
              AppLocalizations.of(context).modDlMetaLatest,
              Text(
                latest == null
                    ? (!_hasReleasesPath
                          ? AppLocalizations.of(context).modDlMetaNotIndexed
                          : (_lastFetchStatus == ModMetaFetchStatus.ok
                                ? AppLocalizations.of(context).modDlMetaNoRelease
                                : AppLocalizations.of(context).modDlMetaFetchErr))
                    : [
                        latest.tag,
                        // 体积缺失（新 index 版本文件不再提供）时省略，不显示 0 B
                        if (latest.sizeBytes case final size? when size > 0)
                          sizeText(size),
                        latest.releaseDate.split('T').first,
                      ].join('   ·   '),
                style: theme.textTheme.bodyLarge,
              ),
            ),
          ],
        ),

        //描述（列表里截断，这里给完整内容）
        Column(
          spacing: 6,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppLocalizations.of(context).modDlDescription, style: theme.textTheme.titleMedium),
            Text(
              generalizeText(modListMeta.description),
              style: const TextStyle(height: 1.35),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _buildDownloadPopup(
    ModRelease? mod, {
    bool downloadSource = false,
  }) async {
    final state = _ModDownloadState(
      modListMeta: modListMeta,
      modMeta: mod,
      downloadSource: downloadSource,
    );
    try {
      await CuDialog.showPanel<void>(
        context,
        kind: state.javaDownloadBan
            ? CuDialogKind.warning
            : CuDialogKind.content,
        title: state.javaDownloadBan
            ? AppLocalizations.of(context).modDlWarningTitle
            : downloadSource ? AppLocalizations.of(context).modDlSheetTitleSource(modListMeta.name, mod?.tag ?? '') : AppLocalizations.of(context).modDlSheetTitle(modListMeta.name, mod?.tag ?? ''),
        icon: state.javaDownloadBan
            ? CuIcons.warning
            : CuIcons.download,
        maxWidth: 480,
        contentMaxHeight: 460,
        builder: (_) => _ModDownloadBody(state: state),
        footerBuilder: (dialogContext) =>
            _ModDownloadFooter(dialogContext: dialogContext, state: state),
      );
    } finally {
      state.dispose();
    }
  }
}

/// 版本行图标：GitHub release 的版本占位
class _VersionIcon extends StatelessWidget {
  const _VersionIcon({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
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
      child: Icon(
        CuIcons.tag,
        size: size * 0.5,
        color: colors.itemSecondary,
      ),
    );
  }
}

class _ModDownloadState extends ChangeNotifier {
  _ModDownloadState({
    required this.modListMeta,
    required this.modMeta,
    this.downloadSource = false,
  });

  final bool downloadSource;
  final ModOfficialListEntry modListMeta;
  final ModRelease? modMeta;
  final Mindustry? version = config.versionOptions.selectedVersion;
  String? otherSavePath;
  int selectedAssetIndex = 0;
  bool _disposed = false;

  /// 版本详情下载的同类型候选（.jar 或 .zip，按体积从大到小）；
  /// 下载源码时无候选，不展示
  List<GithubApiReleaseAsset> get assetCandidates {
    if (downloadSource) return const <GithubApiReleaseAsset>[];
    final ext = modListMeta.hasJava ? '.jar' : '.zip';
    return modMeta?.assetsOfType(ext) ?? const <GithubApiReleaseAsset>[];
  }

  bool get canDownload {
    if (version == null && otherSavePath == null) return false;
    if (!downloadSource && modListMeta.hasJava && assetCandidates.isEmpty) {
      return false;
    }
    return true;
  }

  bool get javaDownloadBan =>
      modListMeta.hasJava && assetCandidates.isEmpty && !downloadSource;

  void selectAsset(int index) {
    selectedAssetIndex = index;
    notifyListeners();
  }

  void clearOtherSavePath() {
    otherSavePath = null;
    notifyListeners();
  }

  Future<void> chooseOtherSavePath() async {
    final picked = await PathSelector.selectDirectory(
      initialDirectory: version?.modsPath,
    );
    if (_disposed) return;
    otherSavePath = picked;
    notifyListeners();
  }

  void download(BuildContext dialogContext) {
    final modsDirs = otherSavePath == null && version != null
        ? allModsDirPathsIn(version!.dataPath)
        : null;
    final settingsPath = modsDirs == null ? null : version!.settingPath;

    if (downloadSource) {
      addTask(
        SourceModDownloadTask(
          modListMeta: modListMeta,
          modMeta: modMeta,
          savePath: version?.modsPath ?? otherSavePath!,
          modsDirs: modsDirs,
          settingsPath: settingsPath,
        ),
      );
      Navigator.pop(dialogContext);
      return;
    }

    final candidates = assetCandidates;
    if (candidates.isEmpty) {
      addTask(
        SourceModDownloadTask(
          modListMeta: modListMeta,
          modMeta: modMeta,
          savePath: version?.modsPath ?? otherSavePath!,
          modsDirs: modsDirs,
          settingsPath: settingsPath,
        ),
      );
      Navigator.pop(dialogContext);
      return;
    }
    final chosen = selectedAssetIndex.clamp(0, candidates.length - 1);
    final mainAssetIndex = modMeta!.assets.indexOf(candidates[chosen]);

    if (modListMeta.hasJava) {
      addTask(
        JavaModDownloadTask(
          modListMeta: modListMeta,
          modMeta: modMeta!,
          savePath: version?.modsPath ?? otherSavePath!,
          mainAssetIndex: mainAssetIndex,
          modsDirs: modsDirs,
          settingsPath: settingsPath,
        ),
      );
    } else {
      addTask(
        ZipModDownloadTask(
          modListMeta,
          modMeta!,
          version?.modsPath ?? otherSavePath!,
          mainAssetIndex: mainAssetIndex,
          modsDirs: modsDirs,
          settingsPath: settingsPath,
        ),
      );
    }
    Navigator.pop(dialogContext);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class _ModDownloadBody extends StatelessWidget {
  const _ModDownloadBody({required this.state});

  final _ModDownloadState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return Column(
          spacing: TemplateSpace.md,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildAssetSelection(context, theme, colors),
            _buildInfoTile(context, theme),
            if (!state.javaDownloadBan)
              Align(
                alignment: Alignment.centerLeft,
                child: CuButton(
                  icon: Icons.file_open_outlined,
                  label: AppLocalizations.of(context).modDlPickOtherPath,
                  kind: CuButtonKind.plain,
                  onTap: () => state.chooseOtherSavePath(),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildAssetSelection(
    BuildContext context,
    ThemeData theme,
    AppColors colors,
  ) {
    if (state.downloadSource) {
      return state.modListMeta.hasJava
          ? CuNotice(
              text: AppLocalizations.of(context).modDlJavaSourceWarn,
              tone: CuNoticeTone.danger,
            )
          : const SizedBox.shrink();
    }

    final candidates = state.assetCandidates;
    if (candidates.isEmpty) {
      if (state.modListMeta.hasJava) {
        return CuNotice(
          text: AppLocalizations.of(context).modDlNoAssetWarn,
          tone: CuNoticeTone.danger,
        );
      }
      return CuNotice(
        text: AppLocalizations.of(context).modDlNoAssetAutoSource,
        tone: CuNoticeTone.info,
      );
    }

    if (candidates.length == 1) {
      return Row(
        spacing: 4,
        children: [
          Icon(CuIcons.article, color: colors.itemSecondary),
          Expanded(
            child: Text(
              candidates.first.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            _formatAssetSize(candidates.first.size),
            style: theme.textTheme.bodySmall,
          ),
        ],
      );
    }

    final value = state.selectedAssetIndex < candidates.length
        ? state.selectedAssetIndex
        : 0;
    return Column(
      spacing: 4,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppLocalizations.of(context).modDlPickFileHint, style: theme.textTheme.bodySmall),
        DropdownLayer<int>(
          initialValue: value,
          onSelect: state.selectAsset,
          options: [
            for (var i = 0; i < candidates.length; i++)
              DropdownOption(
                value: i,
                leading: Icon(
                  CuIcons.article,
                  size: 18,
                  color: colors.itemSecondary,
                ),
                label: candidates[i].name,
                labelWidget: Row(
                  children: [
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        candidates[i].name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      _formatAssetSize(candidates[i].size),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  String _formatAssetSize(int bytes) {
    // 新 index 版本文件不带 sizeBytes：占位 0 是「未知」，不能显示成 0 B
    if (bytes <= 0) return AppL10n.current.modDlUnknownSize;
    const kb = 1024;
    const mb = kb * 1024;
    const gb = mb * 1024;
    if (bytes < kb) return '$bytes B';
    if (bytes < mb) return '${(bytes / kb).toStringAsFixed(1)} KB';
    if (bytes < gb) return '${(bytes / mb).toStringAsFixed(1)} MB';
    return '${(bytes / gb).toStringAsFixed(1)} GB';
  }

  Widget _buildInfoTile(BuildContext context, ThemeData theme) {
    if (state.javaDownloadBan) return const SizedBox.shrink();
    final version = state.version;
    final savePath = state.otherSavePath ?? version?.modsPath;

    if (state.otherSavePath != null || version == null) {
      if (savePath == null) {
        return Text(AppLocalizations.of(context).modDlNoVersionSelected);
      }
      return Column(
        spacing: 4,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppLocalizations.of(context).modDlSavePath, style: theme.textTheme.bodyMedium),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    savePath,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (state.otherSavePath != null)
                CuButton(
                  label: AppLocalizations.of(context).commonClear,
                  icon: CuIcons.trash,
                  kind: CuButtonKind.quiet,
                  onTap: state.clearOtherSavePath,
                ),
            ],
          ),
        ],
      );
    }

    return Column(
      spacing: 4,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (state.canDownload) ...[
          Text(AppLocalizations.of(context).modDlTargetCurrentVersion, style: theme.textTheme.bodyMedium),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Row(
              spacing: 8,
              children: [
                Image.asset(
                  version.launcher == LauncherType.copper
                      ? Images.copper
                      : Images.mindustry,
                  scale: 1.5,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        version.tag,
                        style: theme.textTheme.bodyLarge,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(version.release, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        if (!version.isolation)
          Text(
            AppLocalizations.of(context).modDlUnisolatedWarn,
            style: theme.textTheme.labelMedium,
          ),
        if (savePath != null) ...[
          Text(AppLocalizations.of(context).modDlSavePath, style: theme.textTheme.bodyMedium),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(savePath, maxLines: 3, overflow: TextOverflow.ellipsis),
          ),
        ],
      ],
    );
  }
}

class _ModDownloadFooter extends StatelessWidget {
  const _ModDownloadFooter({required this.dialogContext, required this.state});

  final BuildContext dialogContext;
  final _ModDownloadState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: TemplateSpace.sm,
            runSpacing: TemplateSpace.sm,
            children: [
              CuButton(
                label: AppLocalizations.of(context).commonCancel,
                icon: CuIcons.close,
                kind: CuButtonKind.plain,
                onTap: () => Navigator.of(dialogContext).pop(),
              ),
              if (state.canDownload)
                CuButton(
                  label: AppLocalizations.of(context).mindustryDlStart,
                  icon: CuIcons.download,
                  kind: CuButtonKind.solid,
                  onTap: () => state.download(dialogContext),
                ),
            ],
          ),
        );
      },
    );
  }
}
