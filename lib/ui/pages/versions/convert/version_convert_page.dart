import 'dart:async';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/data_index/data_index_client.dart';
import 'package:copper_launcher/domain/mindustry_body.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/game_version_convert_task.dart';
import 'package:copper_launcher/domain/update/version_conversion_lock.dart';
import 'package:copper_launcher/domain/update/version_convert_plan.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_checkbox.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/panel/expandable_section.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/version/version_row.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/feature/version_icon.dart';
import 'package:copper_launcher/ui/page_framework/list_view_page.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:flutter/material.dart';

const versionConvertPageRouteKey = '/version_convert';

/// 独立页面：更新或转换游戏版本
///
/// 完整展示将当前实例原地切换至任意目标版本（正式版 / BE）的条件、限制与风险：
/// - 沿用 [MainPageLayout] + [CuListView] + 磨砂身份卡 + [CuContentPanel] /
///   [VersionSettingCard] / [VersionSettingRow] / [CuListTile] / [ExpandableSection]
///   的 Copper Launcher 原生 UI 体系；
/// - 明确强调一般仅推荐向上更新；
/// - 逐项预检前置阻断、降级/跨分支存档损坏风险、Copper Loader 适配、已装模组适配、
///   隔离目录与云存档影响；
/// - 确认后以只读锁定后台任务执行（实例图标覆盖「更新中」且不可游玩，全部下载就绪后才落盘）。
class VersionConvertPage extends StatefulWidget {
  const VersionConvertPage({
    super.key,
    this.version,
    @visibleForTesting this.initialReleases,
    @visibleForTesting this.initialPlan,
  });

  /// 可通过构造或路由参数传入目标实例
  final Mindustry? version;

  /// 仅供测试 / 预览注入远端版本列表，避免网络请求
  @visibleForTesting
  final List<MindustryRelease>? initialReleases;

  /// 仅供测试 / 预览注入预检结果
  @visibleForTesting
  final VersionConvertPlan? initialPlan;

  @override
  State<VersionConvertPage> createState() => _VersionConvertPageState();
}

class _VersionConvertPageState extends State<VersionConvertPage> {
  Mindustry? _source;
  bool _initialized = false;

  bool _loadingReleases = true;
  bool _releasesLoadFailed = false;
  List<MindustryRelease> _allReleases = const [];

  bool _targetIsBe = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  MindustryRelease? _selectedTarget;
  bool _analyzing = false;
  int _analyzeSeq = 0;
  VersionConvertPlan? _plan;

  VersionConvertOptions _options = const VersionConvertOptions();
  bool _riskConfirmed = false;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    VersionConversionLock.instance.addListener(_onLockChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final rawArgs = ModalRoute.of(context)?.settings.arguments;
    Mindustry? resolved = widget.version;
    if (resolved == null) {
      if (rawArgs is Mindustry) {
        resolved = rawArgs;
      } else if (rawArgs is Map && rawArgs['version'] is Mindustry) {
        resolved = rawArgs['version'] as Mindustry;
      }
    }
    _source = resolved;
    _targetIsBe = resolved?.isBe ?? false;
    if (widget.initialReleases != null) {
      _allReleases = widget.initialReleases!;
      _loadingReleases = false;
      if (widget.initialPlan != null) {
        _plan = widget.initialPlan;
        _selectedTarget = widget.initialPlan!.target;
        _options = _options.copyWith(
          backupDataBeforeApply: widget.initialPlan!.recommendsBackup,
        );
      }
    } else {
      unawaited(_loadReleases());
    }
  }

  @override
  void dispose() {
    VersionConversionLock.instance.removeListener(_onLockChanged);
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onLockChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _onSearchChanged() {
    final next = _searchController.text.trim().toLowerCase();
    if (next == _searchQuery) return;
    setState(() => _searchQuery = next);
  }

  Future<void> _loadReleases({bool refresh = false}) async {
    setState(() {
      _loadingReleases = true;
      _releasesLoadFailed = false;
    });
    final list = await DataIndexClient.loadMindustryVersions(refresh: refresh);
    if (!mounted) return;
    if (list == null || list.isEmpty) {
      setState(() {
        _loadingReleases = false;
        _releasesLoadFailed = true;
      });
      return;
    }

    final sorted = List<MindustryRelease>.from(list)
      ..sort((a, b) => (b.buildNumber ?? 0).compareTo(a.buildNumber ?? 0));

    setState(() {
      _allReleases = sorted;
      _loadingReleases = false;
    });

    // 默认优先选中同分支下比当前版本更高的最新版本（若已是最新则不强选同版本）
    final source = _source;
    if (source != null && _selectedTarget == null) {
      final sameFamily = sorted
          .where((r) => r.isBe == source.isBe && r.desktopJarAsset != null)
          .toList();
      MindustryRelease? defaultPick;
      for (final rel in sameFamily) {
        if (VersionConvertPlanner.classifyDirection(
              source: source,
              target: rel,
            ) ==
            VersionConvertDirection.upgrade) {
          defaultPick = rel;
          break;
        }
      }
      if (defaultPick != null) {
        await _selectTarget(defaultPick);
      }
    }
  }

  List<MindustryRelease> get _filteredReleases {
    return [
      for (final rel in _allReleases)
        if (rel.isBe == _targetIsBe &&
            (_searchQuery.isEmpty ||
                rel.tag.toLowerCase().contains(_searchQuery) ||
                rel.name.toLowerCase().contains(_searchQuery)))
          rel,
    ];
  }

  Future<void> _selectTarget(
    MindustryRelease target, {
    bool keepOptions = false,
  }) async {
    final source = _source;
    if (source == null) return;
    final seq = ++_analyzeSeq;
    setState(() {
      _selectedTarget = target;
      _analyzing = true;
      _riskConfirmed = false;
      if (!keepOptions) {
        _options = const VersionConvertOptions();
      }
    });

    final plan = await VersionConvertPlanner.analyze(
      source: source,
      target: target,
      dropLoaderToVanilla: _options.dropLoaderToVanilla,
    );
    if (!mounted || seq != _analyzeSeq) return;

    setState(() {
      _plan = plan;
      _analyzing = false;
      if (!keepOptions) {
        _options = _options.copyWith(
          backupDataBeforeApply: plan.recommendsBackup,
          dropLoaderToVanilla:
              plan.loaderPlan.status == LoaderConvertStatus.unsupportedTarget,
        );
      }
    });
  }

  Future<void> _toggleDropLoader(bool value) async {
    setState(() {
      _options = _options.copyWith(dropLoaderToVanilla: value);
    });
    final target = _selectedTarget;
    if (target != null) {
      await _selectTarget(target, keepOptions: true);
    }
  }

  void _startConversion() {
    final source = _source;
    final plan = _plan;
    if (source == null || plan == null) return;
    if (plan.hasBlocker) return;
    if (plan.hasDanger && !_riskConfirmed) return;
    if (VersionConversionLock.instance.isLocked(source.id)) return;

    final l10n = AppLocalizations.of(context);
    final task = GameVersionConvertTask(
      version: source,
      plan: plan,
      options: _options,
    );
    addTask(task);
    showToast(
      context: context,
      text: plan.direction == VersionConvertDirection.upgrade
          ? l10n.vcToastUpgradeStarted(source.tag, plan.target.tag)
          : l10n.vcToastConvertStarted(source.tag, plan.target.tag),
      icon: CuIcons.refresh,
      tone: CuNoticeTone.info,
    );
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    return MainPageLayout(
      usePageSwitcher: false,
      pageBuilder: (context, tier) => _buildBody(context, tier),
    );
  }

  Widget _buildBody(BuildContext context, MainLayoutTier tier) {
    final l10n = AppLocalizations.of(context);
    final isNarrow = tier == MainLayoutTier.narrow;
    final pagePadding = isNarrow ? AppSpacing.group : AppSpacing.section;
    final source = _source;

    if (source == null) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(pagePadding),
          child: CuEmptyState(
            icon: CuIcons.warning,
            title: l10n.vcNoVersionTitle,
            message: l10n.vcNoVersionMsg,
          ),
        ),
      );
    }

    final isLocked = VersionConversionLock.instance.isLocked(source.id);
    final plan = _plan;
    final canStart =
        !isLocked &&
        !_analyzing &&
        plan != null &&
        !plan.hasBlocker &&
        (!plan.hasDanger || _riskConfirmed);

    return CuListView(
      showScrollbar: true,
      padding: EdgeInsets.fromLTRB(
        pagePadding,
        pagePadding,
        pagePadding,
        AppSpacing.section,
      ),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 0. 顶部身份卡：沿用版本设置页 / 云存档独立页的磨砂材质与信息层级
            StageItem(
              key: const ValueKey('convert-standalone-identity'),
              slot: 0,
              transitionBuilder: StageTransitions.depthSlide(
                enterBegin: 0.98,
                exitEnd: 0.985,
              ),
              child: _buildVersionHeader(context, source, isNarrow),
            ),
            const SizedBox(height: AppSpacing.section),

            // 1. 顶部建议提示（明确一般仅推荐向上更新）+ 锁定态横幅
            StageItem(
              key: const ValueKey('convert-notices'),
              slot: 1,
              transitionBuilder: StageTransitions.depthSlide(
                enterBegin: 0.98,
                exitEnd: 0.985,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.group,
                children: [
                  CuNotice(
                    tone: CuNoticeTone.info,
                    title: l10n.vcUpgradeRecommendedTitle,
                    text: l10n.vcUpgradeRecommendedBody,
                  ),
                  if (isLocked)
                    CuNotice(
                      tone: CuNoticeTone.warning,
                      title: l10n.vcLockedTitle,
                      text: l10n.vcLockedBody,
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.block),

            // 2. 选择目标游戏版本（标准 CuContentPanel，标题在卡外）
            StageItem(
              key: const ValueKey('convert-target-selector'),
              slot: 2,
              transitionBuilder: StageTransitions.depthSlide(
                enterBegin: 0.98,
                exitEnd: 0.985,
              ),
              child: _buildTargetSelectionCard(context, source, isNarrow),
            ),
            const SizedBox(height: AppSpacing.block),

            // 3. 条件与限制体检清单（标准 CuContentPanel，标题在卡外）
            StageItem(
              key: const ValueKey('convert-checks'),
              slot: 3,
              transitionBuilder: StageTransitions.depthSlide(
                enterBegin: 0.98,
                exitEnd: 0.985,
              ),
              child: _buildChecksCard(context, source, isNarrow),
            ),
            const SizedBox(height: AppSpacing.block),

            // 4. 转换与保护选项（标准 VersionSettingCard + VersionSettingRow）
            if (plan != null && !_analyzing) ...[
              _buildOptionsCard(context, plan, isNarrow),

              // 5. 风险确认与开始转换动作卡
              StageItem(
                key: const ValueKey('convert-footer'),
                slot: 5,
                transitionBuilder: StageTransitions.depthSlide(
                  enterBegin: 0.98,
                  exitEnd: 0.985,
                ),
                child: _buildFooterCard(context, plan, canStart, isNarrow),
              ),
            ],
            const ShellBottomNavSpacer(),
          ],
        ),
      ],
    );
  }

  /// 独立页顶部的版本摘要卡：沿用版本设置页与云存档独立页的磨砂身份卡规范
  Widget _buildVersionHeader(
    BuildContext context,
    Mindustry source,
    bool compact,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final sourceKind = versionSourceOf(source);
    final iconSize = compact ? AppControlHeight.standard : AppIconSize.hero;

    return CuFrostedPanel(
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.panelShape,
      padding: EdgeInsets.all(compact ? AppSpacing.group : AppSpacing.section),
      child: Row(
        spacing: AppSpacing.group,
        children: [
          Container(
            width: iconSize,
            height: iconSize,
            decoration: BoxDecoration(
              color: colors.lowBackgroundOnCard,
              borderRadius: AppRadius.itemShape,
              border: Border.all(
                color: colors.border,
                width: AppBorderWidth.hairline,
              ),
            ),
            child: VersionIcon(
              version: source,
              height: iconSize,
              fallbackScale: 0.78,
              borderRadius: AppRadius.itemShape,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.tight,
              children: [
                Wrap(
                  spacing: AppSpacing.related,
                  runSpacing: AppSpacing.tight,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      source.tag,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleLarge?.copyWith(
                        color: colors.itemPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    CuBadge(
                      label: sourceKind.localizedLabel(context),
                      tone: sourceKind.tone,
                    ),
                    if (source.isViaLoader)
                      const CuBadge(
                        label: 'Copper Loader',
                        tone: CuBadgeTone.accent,
                      ),
                  ],
                ),
                Wrap(
                  spacing: AppSpacing.related,
                  runSpacing: AppSpacing.tight,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      l10n.vcCurrentReleaseLabel(source.displayRelease),
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.itemHint,
                      ),
                    ),
                    if (_selectedTarget != null) ...[
                      Icon(
                        CuIcons.arrowForward,
                        size: AppIconSize.inline,
                        color: colors.itemHint,
                      ),
                      CuBadge(
                        label: l10n.vcTargetReleaseBadge(_selectedTarget!.tag),
                        tone: CuBadgeTone.accent,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTargetSelectionCard(
    BuildContext context,
    Mindustry source,
    bool isNarrow,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final skin = cuSkinOf(context);
    final filtered = _filteredReleases;

    final branchSegment = CuSegment(
      value: _targetIsBe ? 1 : 0,
      options: [l10n.vcBranchRelease, l10n.vcBranchBe],
      onChanged: (idx) {
        final isBe = idx == 1;
        if (isBe == _targetIsBe) return;
        setState(() => _targetIsBe = isBe);
      },
    );

    final searchField = CuTextField(
      controller: _searchController,
      hint: l10n.vcSearchHint,
      prefix: Icon(
        CuIcons.search,
        size: AppIconSize.inline,
        color: colors.itemHint,
      ),
    );

    return CuContentPanel(
      title: l10n.vcSelectTargetTitle,
      subtitle: l10n.vcSelectTargetSubtitle,
      trailing: CuButton(
        kind: CuButtonKind.plain,
        label: l10n.vcRefreshList,
        icon: CuIcons.refresh,
        onTap: _loadingReleases ? null : () => _loadReleases(refresh: true),
      ),
      margin: EdgeInsets.zero,
      spacing: AppSpacing.group,
      children: [
        if (isNarrow)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [branchSegment, searchField],
          )
        else
          Row(
            spacing: AppSpacing.group,
            children: [
              SizedBox(width: 220, child: branchSegment),
              Expanded(child: searchField),
            ],
          ),
        if (_loadingReleases)
          CuLoadingState(message: l10n.vcLoadingReleases)
        else if (_releasesLoadFailed)
          CuErrorState(
            title: l10n.vcLoadReleasesFailedTitle,
            message: l10n.vcLoadReleasesFailedMsg,
            action: CuButton(
              kind: CuButtonKind.plain,
              label: l10n.vcRefreshList,
              icon: CuIcons.refresh,
              onTap: () => _loadReleases(refresh: true),
            ),
          )
        else if (filtered.isEmpty)
          CuEmptyState(
            icon: CuIcons.searchOff,
            title: l10n.vcEmptyReleasesTitle,
            message: l10n.vcEmptyReleasesMsg,
          )
        else
          DecoratedBox(
            decoration: BoxDecoration(
              color: skin.sunken,
              borderRadius: AppRadius.itemShape,
              border: Border.all(
                color: colors.border,
                width: AppBorderWidth.hairline,
              ),
            ),
            child: ClipRRect(
              borderRadius: AppRadius.itemShape,
              child: SizedBox(
                height: 240,
                child: CuListTileStyle(
                  borderRadius: BorderRadius.zero,
                  child: ListView.separated(
                    padding: EdgeInsets.zero,
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => Divider(
                      height: AppBorderWidth.hairline,
                      thickness: AppBorderWidth.hairline,
                      color: colors.border,
                    ),
                    itemBuilder: (context, index) {
                      final rel = filtered[index];
                      final selected =
                          _selectedTarget?.tag == rel.tag &&
                          _selectedTarget?.isBe == rel.isBe;
                      final dir = VersionConvertPlanner.classifyDirection(
                        source: source,
                        target: rel,
                      );
                      final cached =
                          MindustryBody.findUsableLibraryBody(
                            isBe: rel.isBe,
                            release: rel.tag,
                            bodyFormat: GameBodyFormat.jar,
                          ) !=
                          null;

                      return CuListTile(
                        selected: selected,
                        onTap: () => _selectTarget(rel),
                        title: Text(rel.tag),
                        subtitle: rel.name.isNotEmpty && rel.name != rel.tag
                            ? Text(
                                rel.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              )
                            : null,
                        trailing: Wrap(
                          spacing: AppSpacing.tight,
                          runSpacing: AppSpacing.tight,
                          children: [
                            if (cached)
                              CuBadge(
                                label: l10n.vcBadgeCached,
                                tone: CuBadgeTone.accent,
                              ),
                            switch (dir) {
                              VersionConvertDirection.upgrade => CuBadge(
                                label: l10n.vcBadgeUpgrade,
                                tone: CuBadgeTone.success,
                              ),
                              VersionConvertDirection.downgrade => CuBadge(
                                label: l10n.vcBadgeDowngrade,
                                tone: CuBadgeTone.danger,
                              ),
                              VersionConvertDirection.crossFamily => CuBadge(
                                label: l10n.vcBadgeCrossFamily,
                                tone: CuBadgeTone.warning,
                              ),
                              VersionConvertDirection.same => CuBadge(
                                label: l10n.vcBadgeCurrent,
                                tone: CuBadgeTone.neutral,
                              ),
                            },
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildChecksCard(
    BuildContext context,
    Mindustry source,
    bool isNarrow,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final skin = cuSkinOf(context);
    final plan = _plan;

    final Widget? summaryBadges =
        (plan != null && !_analyzing && _hasAnySummaryCount(plan))
        ? Wrap(
            spacing: AppSpacing.tight,
            runSpacing: AppSpacing.tight,
            children: [
              if (plan.blockerCount > 0)
                CuBadge(
                  label: l10n.vcSummaryBlockers(plan.blockerCount),
                  tone: CuBadgeTone.danger,
                ),
              if (plan.dangerCount > 0)
                CuBadge(
                  label: l10n.vcSummaryDangers(plan.dangerCount),
                  tone: CuBadgeTone.danger,
                ),
              if (plan.warningCount > 0)
                CuBadge(
                  label: l10n.vcSummaryWarnings(plan.warningCount),
                  tone: CuBadgeTone.warning,
                ),
              if (plan.autoActionCount > 0)
                CuBadge(
                  label: l10n.vcSummaryAutoActions(plan.autoActionCount),
                  tone: CuBadgeTone.accent,
                ),
            ],
          )
        : null;

    return CuContentPanel(
      title: l10n.vcChecksTitle,
      subtitle: l10n.vcChecksSubtitle,
      trailing: isNarrow ? null : summaryBadges,
      margin: EdgeInsets.zero,
      spacing: AppSpacing.group,
      children: [
        if (isNarrow && summaryBadges != null) summaryBadges,
        if (_selectedTarget == null)
          CuEmptyState(
            icon: CuIcons.checklist,
            title: l10n.vcSelectTargetFirstTitle,
            message: l10n.vcSelectTargetFirstMsg,
          )
        else if (_analyzing)
          CuLoadingState(message: l10n.vcAnalyzing)
        else if (plan != null) ...[
          // 体检清单项：沉底列表容器 + 细分割线，避免卡中套多重描边卡
          DecoratedBox(
            decoration: BoxDecoration(
              color: skin.sunken,
              borderRadius: AppRadius.itemShape,
              border: Border.all(
                color: colors.border,
                width: AppBorderWidth.hairline,
              ),
            ),
            child: ClipRRect(
              borderRadius: AppRadius.itemShape,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < plan.checks.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: AppBorderWidth.hairline,
                        thickness: AppBorderWidth.hairline,
                        color: colors.border,
                      ),
                    _buildCheckRow(context, plan.checks[i]),
                  ],
                ],
              ),
            ),
          ),

          // 当 Loader 不支持目标版本或找不到适配 Loader 时，给出切回原版启动开关
          if (source.isViaLoader && plan.loaderPlan.isIncompatible) ...[
            Divider(
              height: AppBorderWidth.hairline,
              thickness: AppBorderWidth.hairline,
              color: colors.border,
            ),
            VersionSettingRow(
              narrow: isNarrow,
              title: l10n.vcDropLoaderTitle,
              description:
                  plan.loaderPlan.status ==
                      LoaderConvertStatus.unsupportedTarget
                  ? l10n.vcDropLoaderDescRequired
                  : l10n.vcDropLoaderDescSuggested,
              control: CuSwitch(
                value: _options.dropLoaderToVanilla,
                onChanged: _toggleDropLoader,
              ),
            ),
          ],

          // 模组逐条兼容明细（使用标准 ExpandableSection）
          if (plan.modItems.isNotEmpty) ...[
            Divider(
              height: AppBorderWidth.hairline,
              thickness: AppBorderWidth.hairline,
              color: colors.border,
            ),
            ExpandableSection(
              icon: CuIcons.mod,
              title: l10n.vcModDetailsTitle(plan.modItems.length),
              subtitle: l10n.vcModDetailsSubtitle,
              initiallyExpanded: true,
              headerPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.tight,
                vertical: AppSpacing.related,
              ),
              contentPadding: const EdgeInsets.only(top: AppSpacing.related),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: skin.sunken,
                  borderRadius: AppRadius.itemShape,
                  border: Border.all(
                    color: colors.border,
                    width: AppBorderWidth.hairline,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: AppRadius.itemShape,
                  child: CuListTileStyle(
                    borderRadius: BorderRadius.zero,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < plan.modItems.length; i++) ...[
                          if (i > 0)
                            Divider(
                              height: AppBorderWidth.hairline,
                              thickness: AppBorderWidth.hairline,
                              color: colors.border,
                            ),
                          _buildModRow(context, plan.modItems[i]),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }

  bool _hasAnySummaryCount(VersionConvertPlan plan) =>
      plan.blockerCount > 0 ||
      plan.dangerCount > 0 ||
      plan.warningCount > 0 ||
      plan.autoActionCount > 0;

  Widget _buildCheckRow(BuildContext context, ConvertCheckItem item) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    final (CuBadgeTone tone, String tagLabel) = switch (item.severity) {
      ConvertCheckSeverity.blocker => (
        CuBadgeTone.danger,
        l10n.vcSeverityBlocker,
      ),
      ConvertCheckSeverity.danger => (
        CuBadgeTone.danger,
        l10n.vcSeverityDanger,
      ),
      ConvertCheckSeverity.warning => (
        CuBadgeTone.warning,
        l10n.vcSeverityWarning,
      ),
      ConvertCheckSeverity.autoAction => (
        CuBadgeTone.accent,
        l10n.vcSeverityAutoAction,
      ),
      ConvertCheckSeverity.ok => (CuBadgeTone.success, l10n.vcSeverityOk),
      ConvertCheckSeverity.info => (CuBadgeTone.neutral, l10n.vcSeverityInfo),
    };

    final bool isHighSeverity =
        item.severity == ConvertCheckSeverity.blocker ||
        item.severity == ConvertCheckSeverity.danger;

    return ColoredBox(
      color: isHighSeverity
          ? colors.error.withValues(alpha: 0.06)
          : Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.group,
          vertical: AppSpacing.related + 2,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.related,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.inline),
              child: CuBadge(label: tagLabel, tone: tone),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.inline,
                children: [
                  Text(
                    item.title,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.itemPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    item.detail,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.itemSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModRow(BuildContext context, ModConvertItem item) {
    final l10n = AppLocalizations.of(context);
    final (CuBadgeTone tone, String statusText) = switch (item.status) {
      ModConvertStatus.compatible => (
        CuBadgeTone.success,
        l10n.vcModStatusCompatible,
      ),
      ModConvertStatus.autoReplace => (
        CuBadgeTone.accent,
        l10n.vcModStatusAutoReplace,
      ),
      ModConvertStatus.noCompatibleRelease => (
        CuBadgeTone.warning,
        l10n.vcModStatusNoRelease,
      ),
      ModConvertStatus.localIncompatible => (
        CuBadgeTone.warning,
        l10n.vcModStatusLocalIncompatible,
      ),
      ModConvertStatus.localUnknown => (
        CuBadgeTone.neutral,
        l10n.vcModStatusLocalUnknown,
      ),
      ModConvertStatus.copperDropped => (
        CuBadgeTone.warning,
        l10n.vcModStatusCopperDropped,
      ),
    };

    return CuListTile(
      title: Text(
        item.displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: item.reason != null && item.reason!.isNotEmpty
          ? Text(item.reason!, maxLines: 2, overflow: TextOverflow.ellipsis)
          : null,
      trailing: Wrap(
        spacing: AppSpacing.tight,
        runSpacing: AppSpacing.tight,
        children: [
          if (item.installed.copper)
            const CuBadge(label: 'Copper', tone: CuBadgeTone.accent),
          CuBadge(label: statusText, tone: tone),
        ],
      ),
    );
  }

  Widget _buildOptionsCard(
    BuildContext context,
    VersionConvertPlan plan,
    bool isNarrow,
  ) {
    final l10n = AppLocalizations.of(context);

    return VersionSettingCard(
      enterKey: 'convert-options',
      order: 4,
      title: l10n.vcOptionsTitle,
      subtitle: l10n.vcOptionsSubtitle,
      children: [
        VersionSettingRow(
          narrow: isNarrow,
          title: l10n.vcOptAutoReplaceTitle(plan.replaceableMods.length),
          description: l10n.vcOptAutoReplaceDesc,
          control: CuSwitch(
            value: _options.autoReplaceMods,
            onChanged: plan.replaceableMods.isEmpty
                ? null
                : (v) => setState(
                    () => _options = _options.copyWith(autoReplaceMods: v),
                  ),
          ),
        ),
        VersionSettingRow(
          narrow: isNarrow,
          title: l10n.vcOptDisableIncompatTitle(plan.incompatibleMods.length),
          description: l10n.vcOptDisableIncompatDesc,
          control: CuSwitch(
            value: _options.disableIncompatibleMods,
            onChanged: plan.incompatibleMods.isEmpty
                ? null
                : (v) => setState(
                    () => _options = _options.copyWith(
                      disableIncompatibleMods: v,
                    ),
                  ),
          ),
        ),
        VersionSettingRow(
          narrow: isNarrow,
          title: l10n.vcOptBackupTitle,
          description: l10n.vcOptBackupDesc,
          control: CuSwitch(
            value: _options.backupDataBeforeApply,
            onChanged: (v) => setState(
              () => _options = _options.copyWith(backupDataBeforeApply: v),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFooterCard(
    BuildContext context,
    VersionConvertPlan plan,
    bool canStart,
    bool isNarrow,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final isUpgrade = plan.direction == VersionConvertDirection.upgrade;
    final startLabel = isUpgrade
        ? l10n.vcStartUpgradeBtn(plan.target.tag)
        : l10n.vcStartConvertBtn(plan.target.tag);

    return CuContentPanel(
      margin: EdgeInsets.zero,
      spacing: AppSpacing.group,
      children: [
        if (plan.hasDanger) ...[
          CuPressable(
            borderRadius: AppRadius.itemShape,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.tight,
              vertical: AppSpacing.tight,
            ),
            onTap: () => setState(() => _riskConfirmed = !_riskConfirmed),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: AppSpacing.related,
              children: [
                CuCheckbox(
                  value: _riskConfirmed,
                  onChanged: (v) => setState(() => _riskConfirmed = v),
                ),
                Expanded(
                  child: Text(
                    l10n.vcConfirmRiskCheckbox,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.itemPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: AppBorderWidth.hairline,
            thickness: AppBorderWidth.hairline,
            color: colors.border,
          ),
        ],
        if (isNarrow)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              CuButton(
                kind: CuButtonKind.solid,
                expanded: true,
                label: startLabel,
                icon: CuIcons.refresh,
                onTap: canStart ? _startConversion : null,
              ),
              CuButton(
                kind: CuButtonKind.plain,
                expanded: true,
                label: l10n.commonCancel,
                onTap: () => Navigator.of(context).maybePop(),
              ),
            ],
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: AppSpacing.related,
            children: [
              CuButton(
                kind: CuButtonKind.plain,
                label: l10n.commonCancel,
                onTap: () => Navigator.of(context).maybePop(),
              ),
              CuButton(
                kind: CuButtonKind.solid,
                label: startLabel,
                icon: CuIcons.refresh,
                onTap: canStart ? _startConversion : null,
              ),
            ],
          ),
      ],
    );
  }
}
