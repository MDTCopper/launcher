import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/mod_version_gate.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/mod_download_task.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_collection_view.dart';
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
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:copper_launcher/util/io/print_on_debug.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:hjson_dart/hjson_dart.dart';
import 'package:line_icons/line_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/app_constant.dart';
import '../../vars.dart';
import '../setting/setting.dart';

/// 版本列表拉取结果
///
/// 用于区分「网络 / 接口失败」与「模组确实没有发布版本」——前者不能说成
/// 模组的问题（[ModMetaFetchStatus.networkError] 尤其常见于代理刚变动时）
enum ModMetaFetchStatus { ok, networkError, apiError }

/// 模组下载 / 版本详情页：单个模组的身份卡 + 版本集合（列表 / 卡片）
class ModDownloadPage extends StatefulWidget {
  const ModDownloadPage({super.key});

  /// 测试注入：预填版本缓存与最低游戏版本，避免用例里发真实网络请求
  @visibleForTesting
  static void debugSeedForTesting({
    required ModOfficialListEntry mod,
    required List<ModRelease> releases,
    Map<String, String?> minGameVersions = const {},
  }) {
    _ModDownloadPageState.modMetasMapCache
      ..clear()
      ..[mod.repo] = releases;
    _ModDownloadPageState.minGameVersionsCache.clear();
    for (final entry in minGameVersions.entries) {
      _ModDownloadPageState.minGameVersionsCache[entry.key] =
          Future<String?>.value(entry.value);
    }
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

  bool endPage = false;

  /// 最近一次版本列表拉取的结果（详情弹窗据此区分「没发布」与「获取失败」）
  ModMetaFetchStatus _lastFetchStatus = ModMetaFetchStatus.ok;

  CuCollectionViewMode _viewMode = CuCollectionViewMode.list;

  ModMetaFetchStatus _status(ModMetaFetchStatus status) =>
      _lastFetchStatus = status;

  /// 当前页的加载 Future，按页缓存
  ///
  /// 若在 build 里直接 `_fetchModMetas(page: index)`，每次重建都会新建 Future，
  /// FutureBuilder 会退回 waiting 再完成——列表闪烁、动画重复触发
  Future<ModMetaFetchStatus>? _fetchFuture;
  int _fetchFuturePage = -1;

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

  Future<ModMetaFetchStatus> get _fetchFutureOfCurrentPage {
    if (_fetchFuture == null || _fetchFuturePage != index) {
      _fetchFuturePage = index;
      _fetchFuture = _fetchModMetas(page: index);
    }
    return _fetchFuture!;
  }

  /// 重试当前页的版本列表拉取
  void _retryFetch() => setState(() {
    _fetchFuture = null;
  });

  Future<ModMetaFetchStatus> _fetchModMetas({int page = 1}) async {
    final length = modMetasMapCache[modListMeta.repo]?.length ?? 0;
    if (length >= page * 25) return _status(ModMetaFetchStatus.ok);
    if (length % 100 != 0) endPage = true;
    if (endPage) return _status(ModMetaFetchStatus.ok);

    var repo = 'https://api.github.com/repos/${modListMeta.repo}/releases';
    try {
      final res = await cio.get<List>(
        '$repo?page=${page ~/ 4 + 1}&per_page=100',
        headers: modDownloadHeaders,
      );
      final modMetas = res.data!
          .map<ModRelease>((it) => ModRelease.fromJson(it))
          .toList();
      if (modMetas.length < 100) endPage = true;
      if (modMetas.isEmpty && index > 1) index--; //发现没有新的内容添加就直接减1
      if (modMetasMapCache[modListMeta.repo] == null) {
        modMetasMapCache[modListMeta.repo] = modMetas;
      } else {
        modMetasMapCache[modListMeta.repo]!.addAll(modMetas);
      }
      if (mounted) setState(() {});
      return _status(ModMetaFetchStatus.ok);
    } on DioException catch (e) {
      printOnDebug(e);
      //连接类失败（断网 / 代理不可用）与接口失败（限流、5xx）分开，
      //前者会随 cio 的系统代理保鲜期自愈，后者要看 API 配额
      return _status(
        isNetworkFailure(e)
            ? ModMetaFetchStatus.networkError
            : ModMetaFetchStatus.apiError,
      );
    } catch (e) {
      printOnDebug(e);
      return _status(ModMetaFetchStatus.apiError);
    }
  }

  //https://raw.githubusercontent.com/ {Yuria-Shikibe/NewHorizonMod} / {main/tag_name} / {mod.hjson/.json}
  //用这个可以访问不同版本的json文件，这样就可以统计各个版本最小游戏版本了，然后可以本地存储一下

  static final Map<String, Future<String?>> minGameVersionsCache = {};

  Future<String?> _getMinGameVersion(ModRelease mod) async {
    final url = '$githubRAW/${modListMeta.repo}/${mod.tag}';
    List<String> jsons;
    if (modListMeta.hasJava) {
      jsons = ['hjson', 'json'];
    } else {
      jsons = ['json', 'hjson'];
    }
    Map<String, dynamic> map = {};
    for (final json in jsons) {
      try {
        final res = await cio.get('$url/mod.$json');
        if (res.statusCode != 200) continue;
        final content = res.data as String;
        map.addAll(hjsonDecode(content, strict: false) as Map<String, dynamic>);
        if (map.isNotEmpty) break;
      } catch (e) {
        printOnDebug(e);
        continue;
      }
    }

    if (map.isEmpty) {
      for (final json in jsons) {
        try {
          printOnDebug('$url/assets/mod.$json');
          final res = await cio.get('$url/assets/mod.$json');

          if (res.statusCode != 200) continue;
          final content = res.data as String;
          map.addAll(
            hjsonDecode(content, strict: false) as Map<String, dynamic>,
          );
          if (map.isNotEmpty) break;
        } catch (e) {
          printOnDebug(e);
          continue;
        }
      }
    }

    final min = map['minGameVersion'];
    return min == null ? null : 'v$min';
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
    icon: Icons.extension_outlined,
    maxWidth: 640,
    contentMaxHeight: 480,
    builder: (dialogContext) => buildModDetailPanel(dialogContext),
    actions: const [
      CuDialogAction<void>(label: '关闭', style: CuDialogActionStyle.primary),
    ],
  );

  void _showReadme() => CuDialog.showPanel<void>(
    context,
    title: '${modListMeta.name} README',
    icon: Icons.description_outlined,
    maxWidth: 720,
    contentMaxHeight: 540,
    builder: (_) => ModNetReadmeLoader(mod: modListMeta),
    actions: const [
      CuDialogAction<void>(label: '关闭', style: CuDialogActionStyle.primary),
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
      return const Center(
        child: CuEmptyState(
          icon: Icons.link_off_rounded,
          title: '缺少模组信息',
          message: '请从模组列表重新进入该页面',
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
                          const CuBadge(
                            label: '脚本',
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
                          Icons.star_border_rounded,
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
                Icons.keyboard_arrow_down_rounded,
                size: AppIconSize.item,
                color: colors.itemSecondary,
              ),
            ],
          ),
        ),
      ),
    );

    final latest = metas.firstOrNull;
    final stats = Text(
      '最低 ${modListMeta.minGameVersion} · '
      '${latest == null ? '未获取版本' : '最新 ${latest.tag}'} · '
      '更新于 ${timeSince(modListMeta.lastUpdated)}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: textTheme.bodyMedium?.copyWith(color: colors.itemPrimary),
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
                          ? '下载源码'
                          : '下载最新版本',
                      icon: Icons.download_rounded,
                      kind: CuButtonKind.solid,
                      size: compact ? CuButtonSize.compact : CuButtonSize.standard,
                      onTap: _downloadLatest,
                    ),
                    CuButton(
                      label: '模组详情',
                      icon: Icons.info_outline_rounded,
                      kind: CuButtonKind.plain,
                      size: compact
                          ? CuButtonSize.compact
                          : CuButtonSize.standard,
                      onTap: _showDetail,
                    ),
                    CuButton(
                      label: 'README',
                      icon: LineIcons.readme,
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
          Icons.extension_outlined,
          size: size * 0.5,
          color: colors.itemHint,
        ),
        onNetworkError: Icon(
          Icons.extension_outlined,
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
      const ContextMenuHeader('模组链接'),
      const ContextMenuDivider(),
      ContextMenuAction(
        icon: Icons.file_open_outlined,
        label: '源码仓库',
        onSelected: () => _goToUrl('https://github.com/$repo'),
      ),
      ContextMenuAction(
        icon: FontAwesomeIcons.github.data,
        label: '作者主页',
        onSelected: () => _goToUrl('https://github.com/${repo.split('/').first}'),
      ),
      ContextMenuAction(
        icon: Icons.rocket_launch_outlined,
        label: '在 GitHub 查看发布',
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

  /// GitHub API 匿名限额提示条（可关闭并持久化）
  Widget _buildWarningBar() {
    final visible =
        config.setting.getCustomSetting(_kWarningSettingKey, true) != false;
    return CuExpand(
      expanded: visible,
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.related),
        child: CuNotice(
          tone: CuNoticeTone.note,
          text:
              '由于githubAPI对匿名访问有 60次/小时 的限制，请不要短时间访问多个模组，访问过的模组已经缓存；'
              '如有条件，可以到设置中添加github访问token',
          action: CuButton(
            label: '前往设置',
            icon: Icons.arrow_outward_outlined,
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
          label: '刷新',
          icon: Icons.refresh_rounded,
          kind: CuButtonKind.plain,
          size: CuButtonSize.compact,
          onTap: _retryFetch,
        ),
        CuViewModeSwitch(mode: _viewMode, onChanged: _setViewMode),
      ],
    );
  }

  /// 版本集合：加载 / 失败 / 空 / 列表与卡片 + 翻页
  Widget _buildVersionStage({
    required bool compact,
    required double availableWidth,
  }) {
    return FutureBuilder<ModMetaFetchStatus>(
      future: _fetchFutureOfCurrentPage,
      builder: (context, snapshot) {
        final loading = snapshot.connectionState == ConnectionState.waiting;
        final status = snapshot.data;

        if (loading) {
          return _buildLoadingState();
        }
        if (metas.isEmpty && status != null && status != ModMetaFetchStatus.ok) {
          return _buildFetchFailedState(status);
        }
        if (metas.isEmpty) {
          return _buildNoReleaseState();
        }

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
              rowBuilder: (context, mod, rowIndex) =>
                  _buildVersionRow(mod: mod, compact: compact),
              cardBuilder: (context, mod, cardIndex) =>
                  _buildVersionCard(mod: mod, compact: compact),
            ),
            if (metas.length > _perPage || index > 1) _buildPager(),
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
    final network = status == ModMetaFetchStatus.networkError;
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
        title: network ? '网络连接失败' : 'GitHub 接口请求失败',
        message: network
            ? '没能获取版本列表；如果是刚关闭 / 开启代理，等几秒后点「重试」'
            : '可能触发了访问频率限制（匿名 60 次/小时），稍后重试或到设置添加 token',
        action: CuButton(
          label: '重试',
          icon: Icons.refresh_rounded,
          onTap: _retryFetch,
        ),
      ),
    );
  }

  Widget _buildNoReleaseState() {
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
      child: CuEmptyState(
        icon: Icons.inventory_2_outlined,
        title: '该模组没有发布任何版本',
        message: modListMeta.hasJava
            ? '请等待作者正式发布版本；Java 模组需要编译后的 jar 才能载入'
            : '可以点「下载最新版本」获取仓库源码；开发中的模组可能无法正常载入',
        action: CuButton(
          label: '下载源码',
          icon: Icons.download_rounded,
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
            '发布版本',
            style: textTheme.titleSmall?.copyWith(
              color: colors.itemPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          Expanded(
            child: Text(
              '共 ${metas.length} 个 · 第 $index 页',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
            ),
          ),
          if (showHint)
            Flexible(
              child: Text(
                '单击选择下载文件 · 右键更多操作',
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
          _buildMetaText(Icons.sell_outlined, mod.tag),
          _buildMetaText(Icons.update_rounded, mod.releaseDate.split('T').first),
          if (mod.assets.firstOrNull != null)
            _buildMetaText(
              Icons.arrow_downward_rounded,
              '${mod.assets.first.downloadCount} 次',
            ),
        ],
      ),
      trailing: CuButton(
        label: '下载',
        icon: Icons.download_rounded,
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
                  if (mod.assets.firstOrNull != null)
                    _buildMetaText(
                      Icons.arrow_downward_rounded,
                      '${mod.assets.first.downloadCount} 次',
                    ),
                  const Spacer(),
                  CuButton(
                    label: '下载',
                    icon: Icons.download_rounded,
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

  /// 版本兼容性徽标：最低游戏版本能否在当前选中版本上跑（异步取最低版本）
  Widget _buildSupportBadge(ModRelease mod) {
    final minGameVersion = minGameVersionsCache[mod.tag] ??= _getMinGameVersion(
      mod,
    );
    return FutureBuilder<String?>(
      future: minGameVersion,
      builder: (_, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const CuBadge(label: '检查中', tone: CuBadgeTone.neutral);
        }
        final raw = snapshot.data;
        if (raw == null) {
          return const CuBadge(label: '版本未知', tone: CuBadgeTone.neutral);
        }

        final version = selectedVersion;
        if (version == null) {
          return CuBadge(label: raw, tone: CuBadgeTone.note);
        }

        // 读不出数字的版本号一律按「未知」处理：官方 mod.json 里真出现过 `157.1，`
        final modMin = double.tryParse(raw.substring(1));
        if (modMin == null) {
          return CuBadge(label: raw, tone: CuBadgeTone.warning);
        }

        final bool support;
        if (modListMeta.hasJava) {
          final minGameVersion = ModVersionGate.instance.java.resultOf(
            version.releaseDouble,
          );
          support = modMin >= minGameVersion && modMin <= version.releaseDouble;
        } else {
          final minGameVersion = ModVersionGate.instance.mod.resultOf(
            version.releaseDouble,
          );
          support = modMin >= minGameVersion && modMin <= version.releaseDouble;
        }

        return support
            ? CuBadge(label: '支持 $raw', tone: CuBadgeTone.success)
            : CuBadge(label: '可能不支持', tone: CuBadgeTone.danger);
      },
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
  Widget _buildPager() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: AppSpacing.tight,
      children: [
        CuIconButton(
          icon: Icons.keyboard_arrow_left_rounded,
          size: AppControlHeight.compact,
          iconSize: AppIconSize.inline,
          hint: '上一页',
          enabled: index > 1,
          onTap: index > 1 ? () => _move(index - 1) : null,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.related),
          child: Text(
            '第 $index 页',
            style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
          ),
        ),
        CuIconButton(
          icon: Icons.keyboard_arrow_right_rounded,
          size: AppControlHeight.compact,
          iconSize: AppIconSize.inline,
          hint: '下一页',
          enabled: !endPage,
          onTap: !endPage ? () => _move(index + 1) : null,
        ),
      ],
    );
  }

  /// 右键 / 长按菜单内容
  List<ContextMenuEntry> _buildMenuItems(ModRelease mod) {
    return [
      ContextMenuAction(
        icon: Icons.folder_outlined,
        label: '下载源码',
        onSelected: () => _buildDownloadPopup(mod, downloadSource: true),
      ),
      ContextMenuAction(
        icon: Icons.outbond_outlined,
        label: '版本详情',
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
        icon: const Icon(Icons.folder_outlined),
        label: '下载源码',
        onTap: () => _buildDownloadPopup(mod, downloadSource: true),
      ),
      const SizedBox(width: 4),
      SlideActionButton(
        icon: const Icon(Icons.outbond_outlined),
        label: '版本详情',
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

    /// 类型文本：只用官方列表声明的 hasScripts / hasJava
    ///
    /// 不回看历史 release 去猜类型——模组自己不维护发布（最新版本没附件等）
    /// 是模组的问题；官方列表也没声明时返回 null
    String? typesOfMeta() {
      final types = [
        if (modListMeta.hasScripts) '脚本',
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

    /// 该模组在当前选中版本下是否可用；未选版本 / 版本号无法解析时返回 null
    ///
    /// 判定与版本列表一致：Java 模组用 java 门槛，其余用脚本门槛
    bool? compatForSelectedVersion() {
      final version = selectedVersion;
      if (version == null) return null;
      final modMin = double.tryParse(modListMeta.minGameVersion);
      if (modMin == null) return null;

      final threshold = modListMeta.hasJava
          ? ModVersionGate.instance.java.resultOf(version.releaseDouble)
          : ModVersionGate.instance.mod.resultOf(version.releaseDouble);
      return modMin >= threshold && modMin <= version.releaseDouble;
    }

    /// 兼容性徽标：该模组声明的最低游戏版本能否在当前选中版本上跑
    Widget buildCompatBadge(ThemeData theme) {
      final support = compatForSelectedVersion();
      final version = selectedVersion;
      return Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.tight,
        children: [
          switch (support) {
            true => const CuBadge(label: '支持', tone: CuBadgeTone.success),
            false => const CuBadge(label: '不支持', tone: CuBadgeTone.danger),
            null => const CuBadge(label: '未选择版本', tone: CuBadgeTone.neutral),
          },
          if (support != null && version != null)
            Text('当前版本 ${version.release}', style: theme.textTheme.labelMedium),
        ],
      );
    }

    /// release 中最大附件的体积（一般为模组本体）
    int largestAssetSize(ModRelease meta) => meta.assets.fold(
      0,
      (max, asset) => asset.size > max ? asset.size : max,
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
                        '更新于 ${timeSince(modListMeta.lastUpdated)}',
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

        //最低游戏版本 + 兼容性、类型、最新版本
        Column(
          spacing: 8,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildDetailRow(
              theme,
              colors,
              '最低游戏版本',
              Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    modListMeta.minGameVersion,
                    style: theme.textTheme.titleMedium,
                  ),
                  buildCompatBadge(theme),
                ],
              ),
            ),
            if (typesOfMeta() case final type?)
              buildDetailRow(
                theme,
                colors,
                '类型',
                Text(type, style: theme.textTheme.bodyLarge),
              ),
            buildDetailRow(
              theme,
              colors,
              '最新版本',
              Text(
                latest == null
                    ? (_lastFetchStatus == ModMetaFetchStatus.ok
                          ? '未发布任何版本'
                          : '获取失败（网络或接口问题）')
                    : [
                        latest.tag,
                        //没有附件的版本不显示体积
                        if (largestAssetSize(latest) > 0)
                          sizeText(largestAssetSize(latest)),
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
            Text('描述', style: theme.textTheme.titleMedium),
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
            ? '警告！'
            : '下载${downloadSource ? '源码' : ''} : ${modListMeta.name} ${mod?.tag ?? ''}',
        icon: state.javaDownloadBan
            ? Icons.warning_amber_rounded
            : Icons.file_download_outlined,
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
        Icons.sell_outlined,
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
                  label: '选择其他路径',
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
          ? const CuNotice(
              text: '注意：未经编译的 java 源码无法直接载入',
              tone: CuNoticeTone.danger,
            )
          : const SizedBox.shrink();
    }

    final candidates = state.assetCandidates;
    if (candidates.isEmpty) {
      if (state.modListMeta.hasJava) {
        return const CuNotice(
          text: '该版本未发布资源，请尝试下载其他版本',
          tone: CuNoticeTone.danger,
        );
      }
      return const CuNotice(
        text: '该版本未发布资源，将自动下载该版本的源码',
        tone: CuNoticeTone.info,
      );
    }

    if (candidates.length == 1) {
      return Row(
        spacing: 4,
        children: [
          Icon(Icons.description_outlined, color: colors.itemSecondary),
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
        Text('选择要下载的文件，体积最大一般为 mod 本体', style: theme.textTheme.bodySmall),
        DropdownLayer<int>(
          initialValue: value,
          onSelect: state.selectAsset,
          options: [
            for (var i = 0; i < candidates.length; i++)
              DropdownOption(
                value: i,
                leading: Icon(
                  Icons.description_outlined,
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
        return const Text('未选中任何版本，请先选择版本或自定义存储路径');
      }
      return Column(
        spacing: 4,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('存储路径', style: theme.textTheme.bodyMedium),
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
                  label: '清除',
                  icon: Icons.delete_outline,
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
          Text('将下载到当前选中的版本', style: theme.textTheme.bodyMedium),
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
            '当前版本未隔离，将下载至默认路径，建议到设置中开启隔离模式',
            style: theme.textTheme.labelMedium,
          ),
        if (savePath != null) ...[
          Text('存储路径', style: theme.textTheme.bodyMedium),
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
                label: '取消',
                icon: Icons.close_rounded,
                kind: CuButtonKind.plain,
                onTap: () => Navigator.of(dialogContext).pop(),
              ),
              if (state.canDownload)
                CuButton(
                  label: '开始下载',
                  icon: Icons.file_download_outlined,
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
