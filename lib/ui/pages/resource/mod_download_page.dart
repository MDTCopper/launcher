import 'dart:io';
import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/mod_version_gate.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/data_index/data_index_client.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/mod_download_task.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/animation/section_stage.dart';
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
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/pager.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_bottom_sheet_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/feature/images.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/format/time_since.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:copper_launcher/util/io/print_on_debug.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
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
  static const int _perPage = 24;

  late ModOfficialListEntry modListMeta;
  final selectedVersion = config.versionOptions.selectedVersion;

  int index = 1;
  int _dataEpoch = 0;
  StageDirection _stageDirection = StageDirection.none;

  static final Map<String, List<ModRelease>> modMetasMapCache = {};

  List<ModRelease> get metas => modMetasMapCache[modListMeta.repo] ?? [];

  /// 版本文件路径为空：说明索引里这个模组没有版本数据
  bool get _hasReleasesPath =>
      (modListMeta.releasesPath ?? '').isNotEmpty;

  /// 最近一次版本列表拉取的结果（详情弹窗据此区分「没发布」与「获取失败」）
  ModMetaFetchStatus _lastFetchStatus = ModMetaFetchStatus.ok;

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
      PageTopBar.maybeOf(
        context,
      )?.setSuffix(removeColorTags((args['mod'] as ModOfficialListEntry).name));
    }
  }

  Future<ModMetaFetchStatus> get _fetchFutureOfCurrentPage =>
      _fetchFuture ??= _fetchReleases();

  /// 重试版本列表拉取（强制刷新索引缓存）
  void _retryFetch() => setState(() {
    _dataEpoch++;
    _stageDirection = StageDirection.vertical;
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

  void _move(int to) {
    if (to == index) return;
    setState(() {
      _stageDirection = StageDirection.horizontal(forward: to > index);
      index = to;
    });
  }

  void _goToUrl(String url) async {
    final uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.inAppWebView);
  }

  String get _cleanModName => removeColorTags(modListMeta.name);

  /// 模组详情
  void _showDetail() => CuDialog.showPanel<void>(
    context,
    title: _cleanModName,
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
    title: '$_cleanModName README',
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
            _sectionEnter(1, _buildWarningBar()),
            const SizedBox(height: AppSpacing.group),
            _buildVersionStage(
              compact: compact,
              portrait: narrow,
              availableWidth: availableWidth,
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

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.tight,
        AppSpacing.tight,
        AppSpacing.tight,
        0,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.inline,
        children: [
          Expanded(
            child: Builder(
              builder: (anchorContext) => CuPressable(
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
                          Wrap(
                            spacing: AppSpacing.tight,
                            runSpacing: AppSpacing.inline,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                _cleanModName,
                                maxLines: compact ? 2 : 1,
                                overflow: TextOverflow.ellipsis,
                                style: (compact ? textTheme.titleMedium : textTheme.titleLarge)
                                    ?.copyWith(
                                      color: colors.itemPrimary,
                                      fontWeight: FontWeight.w600,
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
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.inline),
                      child: Icon(
                        CuIcons.chevronDown,
                        size: AppIconSize.item,
                        color: colors.itemSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.related,
              right: AppSpacing.inline,
            ),
            child: CuIconButton(
              icon: CuIcons.refresh,
              hint: AppLocalizations.of(context).commonRefresh,
              onTap: _retryFetch,
            ),
          ),
        ],
      ),
    );

    final latest = metas.firstOrNull;
    final l10n = AppLocalizations.of(context);
    final rangeSummary = _versionRangeLabel(
      ranges: modListMeta.gameVersionRanges,
      minGameVersion: modListMeta.minGameVersion,
      maxSegments: 2,
    );
    final downloads = modListMeta.totalDownloads;
    final incompatible = _metaVersionSupport() == false;
    final statItems = <Widget>[
      if (rangeSummary.isNotEmpty)
        _buildAlignedInfoCell(
          icon: CuIcons.versionRange,
          text: rangeSummary,
          color: incompatible ? colors.error : colors.itemPrimary,
        ),
      _buildAlignedInfoCell(
        icon: CuIcons.tag,
        text: latest == null
            ? l10n.modDlNoVersion
            : l10n.modDlLatestTag(latest.tag),
        color: colors.itemPrimary,
      ),
      if (downloads != null && downloads > 0)
        _buildAlignedInfoCell(
          icon: CuIcons.arrowDown,
          text: formatDownloadCount(downloads),
          color: colors.itemSecondary,
        ),
      _buildAlignedInfoCell(
        icon: CuIcons.history,
        text: l10n.commonUpdatedAgo(timeSince(modListMeta.lastUpdated)),
        color: colors.itemSecondary,
      ),
    ];
    final stats = _buildAlignedInfoRows(statItems, columns: 2);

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
                      icon: CuIcons.info,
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
        icon: CuIcons.fileOpen,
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

  /// 版本集合：加载 / 失败 / 空 / 卡片网格 + 本地翻页，统一挂入 SectionStage 驱动状态与翻页动画
  Widget _buildVersionStage({
    required bool compact,
    required bool portrait,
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
        final failed =
            cached == null && status != null && status != ModMetaFetchStatus.ok;
        final empty = !loading && !failed && metas.isEmpty;

        final stateKind = loading
            ? 'loading'
            : failed
            ? 'failed'
            : empty
            ? 'empty'
            : 'ready';

        Widget wrapState(Widget child) => StageItem(
          slot: 0,
          transitionBuilder: StageTransitions.depthSlide(
            enterBegin: 0.98,
            exitEnd: 0.985,
          ),
          child: child,
        );

        Widget body;
        if (loading) {
          body = wrapState(_buildLoadingState());
        } else if (failed) {
          body = wrapState(_buildFetchFailedState(status));
        } else if (empty) {
          body = wrapState(_buildNoReleaseState());
        } else {
          // data-index 版本文件一次最多 200 条，这里按 25/页本地翻页
          final totalPages = (metas.length + _perPage - 1) ~/ _perPage;
          final begin = (index - 1) * _perPage;
          final end = metas.length < index * _perPage
              ? metas.length
              : index * _perPage;
          final pageRows = begin >= metas.length
              ? const <ModRelease>[]
              : metas.sublist(begin, end);

          body = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              CuCollectionView<ModRelease>(
                items: pageRows,
                mode: CuCollectionViewMode.list,
                stageKey: const ValueKey('mod-releases-list'),
                stageDirection: StageDirection.none,
                parentSlotOffset: 0,
                header: _buildCollectionHeader(
                  compact: compact,
                  availableWidth: availableWidth,
                  totalPages: totalPages,
                ),
                rowBuilder: (context, mod, rowIndex) => KeyedSubtree(
                  key: ValueKey('mod-release-${modListMeta.repo}-${mod.tag}'),
                  child: _buildVersionRow(
                    mod: mod,
                    compact: compact,
                    portrait: portrait,
                  ),
                ),
                cardBuilder: (context, mod, cardIndex) => KeyedSubtree(
                  key: ValueKey('mod-release-${modListMeta.repo}-${mod.tag}'),
                  child: _buildVersionRow(
                    mod: mod,
                    compact: compact,
                    portrait: portrait,
                  ),
                ),
              ),
              if (totalPages > 1)
                _sectionEnter(
                  pageRows.length + 1,
                  _buildPager(
                    totalPages: totalPages,
                    showEdgeButtons: true,
                    mainAxisSize: MainAxisSize.max,
                  ),
                ),
            ],
          );
        }

        final warningVisible =
            config.setting.getCustomSetting(_kWarningSettingKey, true) != false;
        return SectionStage.section(
          stageId:
              'mod-releases-${modListMeta.repo}-$_dataEpoch-$stateKind-p$index',
          direction: _stageDirection,
          parentSlotOffset: warningVisible ? 2 : 1,
          child: body,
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
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.related,
          children: [
            const DotMatrixLoading(size: 64),
            Text(
              AppLocalizations.of(context).versionSelectLoadingList,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.itemHint,
              ),
            ),
          ],
        ),
      ),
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
        icon: CuIcons.archive,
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

  /// 集合顶栏：版本数量统计 + 右上角换页器
  Widget _buildCollectionHeader({
    required bool compact,
    required double availableWidth,
    required int totalPages,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final showPager = totalPages > 1;
    // 无换页器且宽屏时显示说明行；有换页器时右上角留给换页器避免挤压
    final showHint = !showPager && !compact && availableWidth >= 900;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.section,
        vertical: showPager ? AppSpacing.related : AppSpacing.group,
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
              AppLocalizations.of(context).modListSectionStats(metas.length),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
            ),
          ),
          if (showPager)
            _buildPager(
              totalPages: totalPages,
              showEdgeButtons: false,
              mainAxisSize: MainAxisSize.min,
              layout: CuPagerLayout.leadingIndicator,
            )
          else if (showHint)
            Flexible(
              child: Text(
                (Platform.isAndroid || Platform.isIOS)
                    ? AppLocalizations.of(context).modDlReleasesHintTouch
                    : AppLocalizations.of(context).modDlReleasesHintDesktop,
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

  /// 版本列表行：名称 + 版本适配徽标 + 按横标对齐的 tag / 发布日期 / 下载量；
  /// 横屏行尾下载按钮，竖屏移除下载按钮改由长按底栏菜单操作
  Widget _buildVersionRow({
    required ModRelease mod,
    required bool compact,
    required bool portrait,
  }) {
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
          Expanded(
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
      subtitle: compact
          ? Wrap(
              spacing: AppSpacing.related,
              runSpacing: AppSpacing.inline,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _buildInlineInfoChip(icon: CuIcons.tag, text: mod.tag),
                _buildInlineInfoChip(
                  icon: CuIcons.history,
                  text: mod.releaseDate.split('T').first,
                ),
                if (mod.downloadCount case final count? when count > 0)
                  _buildInlineInfoChip(
                    icon: CuIcons.arrowDown,
                    text: AppLocalizations.of(context).modDlDownloadCount(count),
                  ),
              ],
            )
          : Row(
              spacing: AppSpacing.related,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 116,
                  child: _buildAlignedInfoCell(
                    icon: CuIcons.tag,
                    text: mod.tag,
                  ),
                ),
                SizedBox(
                  width: 112,
                  child: _buildAlignedInfoCell(
                    icon: CuIcons.history,
                    text: mod.releaseDate.split('T').first,
                  ),
                ),
                // 新 index 版本文件不再给 downloadCount：缺失时整段省略，不显示 0
                if (mod.downloadCount case final count? when count > 0)
                  Expanded(
                    child: _buildAlignedInfoCell(
                      icon: CuIcons.arrowDown,
                      text: AppLocalizations.of(context).modDlDownloadCount(count),
                    ),
                  ),
              ],
            ),
      trailing: compact
          ? null
          : CuButton(
              label: AppLocalizations.of(context).commonDownload,
              icon: CuIcons.download,
              kind: CuButtonKind.plain,
              size: CuButtonSize.standard,
              onTap: () => _buildDownloadPopup(mod),
            ),
      onTap: () => _buildDownloadPopup(mod),
      onLongPress: (portrait || compact) ? () => _showReleaseBottomSheet(mod) : null,
    );

    // 窄屏 / 竖屏长按改走底栏菜单，宽屏保留右键 / 长按铜菜单
    return ContextMenuActionField(
      menuBuilder: (context) => _buildMenuItems(mod),
      longPressTrigger: !(portrait || compact),
      child: tile,
    );
  }

  /// 竖屏长按版本瓦片弹出的底栏菜单：下载 / 下载源码 / 版本详情
  void _showReleaseBottomSheet(ModRelease mod) {
    final l10n = AppLocalizations.of(context);
    CuBottomSheetMenu.showFromContextEntries(
      context,
      entries: [
        ContextMenuHeader(mod.name),
        const ContextMenuDivider(),
        ContextMenuAction(
          icon: CuIcons.download,
          label: l10n.commonDownload,
          onSelected: () => _buildDownloadPopup(mod),
        ),
        ..._buildMenuItems(mod),
      ],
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

  /// 紧凑行内元信息（供窄屏 Wrap 自适应换行，避免固定列宽挤压下载量）
  Widget _buildInlineInfoChip({
    required IconData icon,
    required String text,
    Color? color,
  }) {
    final colors = AppColors.of(context);
    final effectiveColor = color ?? colors.itemHint;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: AppSpacing.inline,
      children: [
        Icon(icon, size: AppIconSize.inline, color: effectiveColor),
        Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: effectiveColor),
        ),
      ],
    );
  }

  /// 对齐的单项信息格：固定图标 + 单行省略文案，每类信息按统一横标对齐
  Widget _buildAlignedInfoCell({
    required IconData icon,
    required String text,
    Color? color,
  }) {
    final colors = AppColors.of(context);
    final effectiveColor = color ?? colors.itemHint;
    return Row(
      mainAxisSize: MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: AppSpacing.inline,
      children: [
        Icon(icon, size: AppIconSize.inline, color: effectiveColor),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: effectiveColor),
          ),
        ),
      ],
    );
  }

  /// 多项信息按固定列数排成对齐横行，避免竖屏单行拼接溢出
  Widget _buildAlignedInfoRows(List<Widget> items, {int columns = 2}) {
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += columns) {
      final slice = items.sublist(
        i,
        i + columns > items.length ? items.length : i + columns,
      );
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: AppSpacing.group,
          children: [
            for (final cell in slice) Expanded(child: cell),
            for (var pad = slice.length; pad < columns; pad++)
              const Expanded(child: SizedBox.shrink()),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.tight,
      children: rows,
    );
  }

  /// 翻页条：顶部精简版不含首末页按钮，底部完整版含首末页按钮
  Widget _buildPager({
    required int totalPages,
    bool showEdgeButtons = false,
    MainAxisSize mainAxisSize = MainAxisSize.min,
    CuPagerLayout layout = CuPagerLayout.centered,
  }) {
    return CuPager(
      page: index,
      totalPages: totalPages,
      showEdgeButtons: showEdgeButtons,
      mainAxisSize: mainAxisSize,
      layout: layout,
      onPageChanged: _move,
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
        icon: CuIcons.openInNew,
        label: AppLocalizations.of(context).modDlReleaseDetails,
        // 版本详情 = 跳转到 GitHub 该 tag 的详情页
        onSelected: () => _goToUrl(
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
    final l10n = AppLocalizations.of(dialogContext);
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
        if (modListMeta.hasScripts) l10n.modDlTagScripts,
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
      spacing: AppSpacing.group,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildModIcon(size: 56),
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
                            color: colors.accentText,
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
                            color: colors.accentText,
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
                      const Icon(CuIcons.star, size: 16),
                      Text(
                        '${modListMeta.stars}',
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        l10n.commonUpdatedAgo(timeSince(modListMeta.lastUpdated)),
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
              l10n.modDlMetaVersionRange,
              Text(
                rangeText.isEmpty ? '—' : rangeText,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: incompatible ? colors.error : colors.itemPrimary,
                ),
              ),
            ),
            if (modListMeta.totalDownloads case final downloads?
                when downloads > 0)
              buildDetailRow(
                theme,
                colors,
                l10n.modDlMetaTotalDownloads,
                Text(
                  formatDownloadCount(downloads),
                  style: theme.textTheme.bodyLarge,
                ),
              ),
            if (typesOfMeta() case final type?)
              buildDetailRow(
                theme,
                colors,
                l10n.modDlMetaType,
                Text(type, style: theme.textTheme.bodyLarge),
              ),
            buildDetailRow(
              theme,
              colors,
              l10n.modDlMetaLatest,
              Text(
                latest == null
                    ? (!_hasReleasesPath
                          ? l10n.modDlMetaNotIndexed
                          : (_lastFetchStatus == ModMetaFetchStatus.ok
                                ? l10n.modDlMetaNoRelease
                                : l10n.modDlMetaFetchErr))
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
            Text(l10n.modDlDescription, style: theme.textTheme.titleMedium),
            Text(
              removeColorTags(generalizeText(modListMeta.description)),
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
            : downloadSource ? AppLocalizations.of(context).modDlSheetTitleSource(_cleanModName, mod?.tag ?? '') : AppLocalizations.of(context).modDlSheetTitle(_cleanModName, mod?.tag ?? ''),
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

  /// 版本详情下载的同类型候选（.jar 对齐原版顺序且 dexed 优先；.zip 按体积从大到小）；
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
          savePath: otherSavePath ?? version!.modsPath,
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
          savePath: otherSavePath ?? version!.modsPath,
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
          savePath: otherSavePath ?? version!.modsPath,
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
          otherSavePath ?? version!.modsPath,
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

  static bool get _isMobile => Platform.isAndroid || Platform.isIOS;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final assetWidget = _buildAssetSelection(context, theme, colors);
        final targetWidget = _buildTargetSection(context, theme, colors);
        final showPickOther =
            !state.javaDownloadBan && (!_isMobile || state.version == null);
        return Column(
          spacing: AppSpacing.group,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?assetWidget,
            ?targetWidget,
            if (showPickOther)
              Align(
                alignment: Alignment.centerLeft,
                child: CuButton(
                  size: CuButtonSize.compact,
                  icon: CuIcons.folderMove,
                  label: l10n.modDlPickOtherPath,
                  kind: CuButtonKind.plain,
                  onTap: () => state.chooseOtherSavePath(),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildSurfaceCard({
    required AppColors colors,
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.group,
      vertical: AppSpacing.related + 2,
    ),
  }) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: child,
    );
  }

  Widget? _buildAssetSelection(
    BuildContext context,
    ThemeData theme,
    AppColors colors,
  ) {
    final l10n = AppLocalizations.of(context);
    final fileIcon = state.modListMeta.hasJava ? CuIcons.java : CuIcons.archive;

    if (state.downloadSource) {
      return state.modListMeta.hasJava
          ? CuNotice(
              text: l10n.modDlJavaSourceWarn,
              tone: CuNoticeTone.danger,
            )
          : null;
    }

    final candidates = state.assetCandidates;
    if (candidates.isEmpty) {
      if (state.modListMeta.hasJava) {
        return CuNotice(
          text: l10n.modDlNoAssetWarn,
          tone: CuNoticeTone.danger,
        );
      }
      return CuNotice(
        text: l10n.modDlNoAssetAutoSource,
        tone: CuNoticeTone.info,
      );
    }

    if (candidates.length == 1) {
      final asset = candidates.first;
      return _buildSurfaceCard(
        colors: colors,
        child: Row(
          spacing: AppSpacing.related,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: colors.cardBackground,
                borderRadius: AppRadius.itemShape,
                border: Border.all(
                  color: colors.border,
                  width: AppBorderWidth.hairline,
                ),
              ),
              child: Icon(
                fileIcon,
                size: 16,
                color: colors.accentText,
              ),
            ),
            Expanded(
              child: Text(
                asset.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.itemPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            CuBadge(
              label: _formatAssetSize(asset.size),
              tone: CuBadgeTone.neutral,
            ),
          ],
        ),
      );
    }

    final value = state.selectedAssetIndex.clamp(0, candidates.length - 1);
    return Column(
      spacing: AppSpacing.tight,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.modDlPickFileHint,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
        ),
        CuSelect<int>(
          expanded: true,
          value: value,
          onChanged: state.selectAsset,
          options: [
            for (var i = 0; i < candidates.length; i++)
              CuSelectOption<int>(
                value: i,
                icon: fileIcon,
                label: candidates[i].name,
                labelTrailing: CuBadge(
                  label: _formatAssetSize(candidates[i].size),
                  tone: CuBadgeTone.neutral,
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

  Widget? _buildTargetSection(
    BuildContext context,
    ThemeData theme,
    AppColors colors,
  ) {
    if (state.javaDownloadBan) return null;
    final l10n = AppLocalizations.of(context);
    final version = state.version;
    final savePath = state.otherSavePath ?? version?.modsPath;

    if (state.otherSavePath != null || version == null) {
      if (savePath == null) {
        return CuNotice(
          text: l10n.modDlNoVersionSelected,
          tone: CuNoticeTone.warning,
        );
      }
      final displayPath = _isMobile ? p.basename(savePath) : savePath;
      return Column(
        spacing: AppSpacing.tight,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.modDlSavePath,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
          ),
          _buildSurfaceCard(
            colors: colors,
            child: Row(
              spacing: AppSpacing.related,
              children: [
                Icon(
                  CuIcons.folder,
                  size: 18,
                  color: colors.accentText,
                ),
                Expanded(
                  child: Text(
                    displayPath,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.itemPrimary,
                      fontFamily: _isMobile ? null : 'Consolas',
                      fontFamilyFallback: _isMobile
                          ? null
                          : const ['Courier New', 'monospace'],
                    ),
                  ),
                ),
                if (state.otherSavePath != null)
                  CuButton(
                    size: CuButtonSize.compact,
                    label: l10n.commonClear,
                    icon: CuIcons.close,
                    kind: CuButtonKind.quiet,
                    onTap: state.clearOtherSavePath,
                  ),
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      spacing: AppSpacing.related,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.canDownload) ...[
          Text(
            l10n.modDlTargetCurrentVersion,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
          ),
          _buildSurfaceCard(
            colors: colors,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.tight + 2,
              children: [
                Row(
                  spacing: AppSpacing.related,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: colors.cardBackground,
                        borderRadius: AppRadius.itemShape,
                        border: Border.all(
                          color: colors.border,
                          width: AppBorderWidth.hairline,
                        ),
                      ),
                      child: Image.asset(
                        version.launcher == LauncherType.copper
                            ? Images.copper
                            : Images.mindustry,
                        fit: BoxFit.contain,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            version.tag,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: colors.itemPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            version.release,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.itemSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (!_isMobile && savePath != null)
                  Text(
                    savePath,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.itemHint,
                      fontFamily: 'Consolas',
                      fontFamilyFallback: const ['Courier New', 'monospace'],
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (!version.isolation)
          CuNotice(
            text: l10n.modDlUnisolatedWarn,
            tone: CuNoticeTone.info,
          ),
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
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.related,
            runSpacing: AppSpacing.related,
            children: [
              CuButton(
                label: l10n.commonCancel,
                icon: CuIcons.close,
                kind: CuButtonKind.plain,
                onTap: () => Navigator.of(dialogContext).pop(),
              ),
              if (state.canDownload)
                CuButton(
                  label: l10n.mindustryDlStart,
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
