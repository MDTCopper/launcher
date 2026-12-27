import 'dart:async';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/data_index/data_index_client.dart';
import 'package:copper_launcher/domain/mindustry_body.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/game_version_convert_task.dart';
import 'package:copper_launcher/domain/update/version_conversion_lock.dart';
import 'package:copper_launcher/domain/update/version_convert_plan.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_checkbox.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/feature/version_icon.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:flutter/material.dart';

const versionConvertPageRouteKey = '/version_convert';

/// 独立页面：更新或转换游戏版本
///
/// 完整展示将当前实例原地切换至任意目标版本（正式版 / BE）的条件、限制与风险：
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
  String? _releasesError;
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
  bool _showModDetails = true;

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
      _releasesError = null;
    });
    final list = await DataIndexClient.loadMindustryVersions(refresh: refresh);
    if (!mounted) return;
    if (list == null || list.isEmpty) {
      setState(() {
        _loadingReleases = false;
        _releasesError = '未能拉取远端游戏版本列表，请检查网络后重试。';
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

    final task = GameVersionConvertTask(
      version: source,
      plan: plan,
      options: _options,
    );
    addTask(task);
    showToast(
      context: context,
      text: plan.direction == VersionConvertDirection.upgrade
          ? '已开始更新 ${source.tag} → ${plan.target.tag}，完成前实例已锁定'
          : '已开始转换 ${source.tag} → ${plan.target.tag}，完成前实例已锁定',
      icon: CuIcons.refresh,
      tone: CuNoticeTone.info,
    );
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final source = _source;

    if (source == null) {
      return Center(
        child: Text(
          '未指定需要转换的游戏实例',
          style: TextStyle(color: colors.itemSecondary),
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

    return CuSingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.page,
        vertical: AppSpacing.section,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 顶部建议提示：明确一般只推荐更新
              const CuNotice(
                tone: CuNoticeTone.info,
                title: '一般仅推荐向上更新游戏版本',
                text:
                    '向更高版本更新通常兼容性最好；往低版本降级或跨分支（正式版 ↔ BE）转换存在存档损坏与模组失效风险。如需同时保留旧版本，请改用快捷与诊断中的「新建变体」。',
              ),
              if (isLocked) ...[
                const SizedBox(height: AppSpacing.group),
                const CuNotice(
                  tone: CuNoticeTone.warning,
                  title: '该实例正在更新或转换中',
                  text: '当前已有转换任务在后台执行，实例处于只读锁定状态，完成后自动解锁。',
                ),
              ],
              const SizedBox(height: AppSpacing.section),

              // 1. 当前实例与目标版本选择卡片
              _buildTargetSelectionCard(context, source, colors),
              const SizedBox(height: AppSpacing.section),

              // 2. 条件与限制体检清单
              _buildChecksCard(context, source, colors),
              const SizedBox(height: AppSpacing.section),

              // 3. 转换选项与执行确认
              if (plan != null && !_analyzing) ...[
                _buildOptionsCard(context, plan, colors),
                const SizedBox(height: AppSpacing.section),
                _buildFooterCard(context, plan, canStart, colors),
              ],
              const SizedBox(height: AppSpacing.section),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTargetSelectionCard(
    BuildContext context,
    Mindustry source,
    AppColors colors,
  ) {
    final filtered = _filteredReleases;
    return CuFrostedPanel(
      padding: const EdgeInsets.all(AppSpacing.group),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              VersionIcon(
                version: source,
                height: 44,
                width: 44,
                borderRadius: BorderRadius.circular(AppRadius.panel),
              ),
              const SizedBox(width: AppSpacing.group),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      source.tag,
                      style: TextStyle(
                        fontSize: 16.0,
                        fontWeight: FontWeight.w600,
                        color: colors.itemPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: AppSpacing.tight,
                      runSpacing: AppSpacing.tight,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '当前版本：${source.displayRelease}',
                          style: TextStyle(
                            fontSize: 12.0,
                            color: colors.itemSecondary,
                          ),
                        ),
                        CuBadge(
                          label: source.isBe ? 'BE 预览版' : '正式版',
                          tone: source.isBe
                              ? CuBadgeTone.danger
                              : CuBadgeTone.neutral,
                        ),
                        if (source.isViaLoader)
                          const CuBadge(
                            label: 'Copper Loader',
                            tone: CuBadgeTone.accent,
                          ),
                        if (_selectedTarget != null) ...[
                          Icon(
                            CuIcons.arrowForward,
                            size: 14,
                            color: colors.itemSecondary,
                          ),
                          CuBadge(
                            label: '目标：${_selectedTarget!.tag}',
                            tone: CuBadgeTone.accent,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              CuButton(
                kind: CuButtonKind.plain,
                label: '刷新列表',
                icon: CuIcons.refresh,
                onTap: _loadingReleases
                    ? null
                    : () => _loadReleases(refresh: true),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.group),
          Wrap(
            spacing: AppSpacing.group,
            runSpacing: AppSpacing.related,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              CuSegment(
                value: _targetIsBe ? 1 : 0,
                options: const ['正式版', 'BE 预览版'],
                onChanged: (idx) {
                  final isBe = idx == 1;
                  if (isBe == _targetIsBe) return;
                  setState(() => _targetIsBe = isBe);
                },
              ),
              SizedBox(
                width: 240,
                child: CuTextField(
                  controller: _searchController,
                  hint: '搜索目标版本号（如 v159、146）',
                  prefix: Icon(
                    CuIcons.search,
                    size: 16,
                    color: colors.itemSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.related),
          if (_loadingReleases)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.section),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DotMatrixLoading(size: 20, accentColor: colors.interactive),
                    const SizedBox(width: AppSpacing.related),
                    Text(
                      '正在拉取可用游戏版本列表…',
                      style: TextStyle(color: colors.itemSecondary),
                    ),
                  ],
                ),
              ),
            )
          else if (_releasesError != null)
            CuNotice(
              tone: CuNoticeTone.danger,
              title: '无法加载版本列表',
              text: _releasesError!,
            )
          else if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.group),
              child: Text(
                '没有匹配的目标版本',
                style: TextStyle(color: colors.itemSecondary),
              ),
            )
          else
            Container(
              height: 220,
              decoration: BoxDecoration(
                color: colors.highBackgroundOnCard.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(AppRadius.panel),
                border: Border.all(color: colors.border),
              ),
              child: ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.tight),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 2),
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

                  return CuPressable(
                    onTap: () => _selectTarget(rel),
                    borderRadius: BorderRadius.circular(AppRadius.item),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.related,
                        vertical: AppSpacing.tight,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? colors.interactive.withValues(alpha: 0.14)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppRadius.item),
                        border: selected
                            ? Border.all(
                                color: colors.interactive.withValues(
                                  alpha: 0.55,
                                ),
                              )
                            : null,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  rel.tag,
                                  style: TextStyle(
                                    fontSize: 14.0,
                                    fontWeight: selected
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                    color: colors.itemPrimary,
                                  ),
                                ),
                                if (rel.name.isNotEmpty && rel.name != rel.tag)
                                  Text(
                                    rel.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.0,
                                      color: colors.itemSecondary,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Wrap(
                            spacing: AppSpacing.tight,
                            children: [
                              if (cached)
                                const CuBadge(
                                  label: '已缓存',
                                  tone: CuBadgeTone.accent,
                                ),
                              switch (dir) {
                                VersionConvertDirection.upgrade =>
                                  const CuBadge(
                                    label: '推荐更新',
                                    tone: CuBadgeTone.success,
                                  ),
                                VersionConvertDirection.downgrade =>
                                  const CuBadge(
                                    label: '降级',
                                    tone: CuBadgeTone.danger,
                                  ),
                                VersionConvertDirection.crossFamily =>
                                  const CuBadge(
                                    label: '跨分支',
                                    tone: CuBadgeTone.warning,
                                  ),
                                VersionConvertDirection.same => const CuBadge(
                                  label: '当前',
                                  tone: CuBadgeTone.neutral,
                                ),
                              },
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildChecksCard(
    BuildContext context,
    Mindustry source,
    AppColors colors,
  ) {
    final plan = _plan;
    return CuFrostedPanel(
      padding: const EdgeInsets.all(AppSpacing.group),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '转换条件与限制体检',
                  style: TextStyle(
                    fontSize: 16.0,
                    fontWeight: FontWeight.w600,
                    color: colors.itemPrimary,
                  ),
                ),
              ),
              if (plan != null && !_analyzing)
                Wrap(
                  spacing: AppSpacing.tight,
                  children: [
                    if (plan.blockerCount > 0)
                      CuBadge(
                        label: '${plan.blockerCount} 项阻断',
                        tone: CuBadgeTone.danger,
                      ),
                    if (plan.dangerCount > 0)
                      CuBadge(
                        label: '${plan.dangerCount} 项高危',
                        tone: CuBadgeTone.danger,
                      ),
                    if (plan.warningCount > 0)
                      CuBadge(
                        label: '${plan.warningCount} 项警告',
                        tone: CuBadgeTone.warning,
                      ),
                    if (plan.autoActionCount > 0)
                      CuBadge(
                        label: '${plan.autoActionCount} 项自动处理',
                        tone: CuBadgeTone.accent,
                      ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.related),
          if (_selectedTarget == null)
            Text(
              '请先在上方选择一个目标游戏版本，以完整检查 Loader、模组与存档兼容限制。',
              style: TextStyle(color: colors.itemSecondary),
            )
          else if (_analyzing)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.section),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DotMatrixLoading(size: 20, accentColor: colors.interactive),
                    const SizedBox(width: AppSpacing.related),
                    Text(
                      '正在检查加载器适配表、模组索引与存档兼容性…',
                      style: TextStyle(color: colors.itemSecondary),
                    ),
                  ],
                ),
              ),
            )
          else if (plan != null) ...[
            for (final check in plan.checks) ...[
              _buildCheckRow(check, colors),
              const SizedBox(height: AppSpacing.tight),
            ],

            // 当 Loader 不支持目标版本或找不到适配 Loader 时，给出切回原版启动开关
            if (source.isViaLoader && plan.loaderPlan.isIncompatible) ...[
              const SizedBox(height: AppSpacing.tight),
              Container(
                padding: const EdgeInsets.all(AppSpacing.related),
                decoration: BoxDecoration(
                  color: colors.highBackgroundOnCard.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(AppRadius.panel),
                  border: Border.all(color: colors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '切回原版启动（移除 Copper Loader）',
                            style: TextStyle(
                              fontSize: 14.0,
                              fontWeight: FontWeight.w500,
                              color: colors.itemPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            plan.loaderPlan.status ==
                                    LoaderConvertStatus.unsupportedTarget
                                ? '目标版本不支持 Copper Loader，必须开启此项才能继续转换。'
                                : '未找到适配 Loader，建议开启此项以原版方式启动；关闭则保留原 Loader 强行转换。',
                            style: TextStyle(
                              fontSize: 12.0,
                              color: colors.itemSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.related),
                    CuSwitch(
                      value: _options.dropLoaderToVanilla,
                      onChanged: _toggleDropLoader,
                    ),
                  ],
                ),
              ),
            ],

            // 模组逐条兼容明细
            if (plan.modItems.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.group),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '已装模组兼容明细（${plan.modItems.length}）',
                      style: TextStyle(
                        fontSize: 14.0,
                        fontWeight: FontWeight.w600,
                        color: colors.itemPrimary,
                      ),
                    ),
                  ),
                  CuButton(
                    kind: CuButtonKind.plain,
                    label: _showModDetails ? '收起' : '展开',
                    onTap: () =>
                        setState(() => _showModDetails = !_showModDetails),
                  ),
                ],
              ),
              if (_showModDetails) ...[
                const SizedBox(height: AppSpacing.tight),
                for (final mod in plan.modItems) ...[
                  _buildModRow(mod, colors),
                  const SizedBox(height: 4),
                ],
              ],
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildCheckRow(ConvertCheckItem item, AppColors colors) {
    final (CuBadgeTone tone, String tagLabel, Color accent) =
        switch (item.severity) {
          ConvertCheckSeverity.blocker => (
            CuBadgeTone.danger,
            '阻断',
            colors.error,
          ),
          ConvertCheckSeverity.danger => (
            CuBadgeTone.danger,
            '高危',
            colors.error,
          ),
          ConvertCheckSeverity.warning => (
            CuBadgeTone.warning,
            '警告',
            colors.warning,
          ),
          ConvertCheckSeverity.autoAction => (
            CuBadgeTone.accent,
            '自动处理',
            colors.interactive,
          ),
          ConvertCheckSeverity.ok => (
            CuBadgeTone.success,
            '通过',
            colors.success,
          ),
          ConvertCheckSeverity.info => (
            CuBadgeTone.neutral,
            '说明',
            colors.itemSecondary,
          ),
        };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.related,
        vertical: AppSpacing.tight,
      ),
      decoration: BoxDecoration(
        color: colors.highBackgroundOnCard.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AppRadius.panel),
        border: Border.all(
          color: item.severity == ConvertCheckSeverity.blocker ||
                  item.severity == ConvertCheckSeverity.danger
              ? accent.withValues(alpha: 0.45)
              : colors.border,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: CuBadge(label: tagLabel, tone: tone),
          ),
          const SizedBox(width: AppSpacing.related),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: TextStyle(
                    fontSize: 14.0,
                    fontWeight: FontWeight.w600,
                    color: colors.itemPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.detail,
                  style: TextStyle(
                    fontSize: 12.0,
                    color: colors.itemSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModRow(ModConvertItem item, AppColors colors) {
    final (CuBadgeTone tone, String statusText) = switch (item.status) {
      ModConvertStatus.compatible => (CuBadgeTone.success, '兼容'),
      ModConvertStatus.autoReplace => (CuBadgeTone.accent, '可自动替换'),
      ModConvertStatus.noCompatibleRelease => (CuBadgeTone.warning, '无适配版本'),
      ModConvertStatus.localIncompatible => (CuBadgeTone.warning, '本地版不兼容'),
      ModConvertStatus.localUnknown => (CuBadgeTone.neutral, '无法核对'),
      ModConvertStatus.copperDropped => (CuBadgeTone.warning, '原版不加载'),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.related,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: colors.highBackgroundOnCard.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(AppRadius.item),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.0,
                    fontWeight: FontWeight.w500,
                    color: colors.itemPrimary,
                  ),
                ),
                if (item.reason != null && item.reason!.isNotEmpty)
                  Text(
                    item.reason!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.0,
                      color: colors.itemSecondary,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.tight),
          if (item.installed.copper) ...[
            const CuBadge(label: 'Copper', tone: CuBadgeTone.accent),
            const SizedBox(width: 4),
          ],
          CuBadge(label: statusText, tone: tone),
        ],
      ),
    );
  }

  Widget _buildOptionsCard(
    BuildContext context,
    VersionConvertPlan plan,
    AppColors colors,
  ) {
    return CuFrostedPanel(
      padding: const EdgeInsets.all(AppSpacing.group),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '转换与保护选项',
            style: TextStyle(
              fontSize: 16.0,
              fontWeight: FontWeight.w600,
              color: colors.itemPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.related),
          _buildOptionSwitchRow(
            title: '自动替换为适配目标版本的模组（${plan.replaceableMods.length} 个）',
            description: '先在临时目录下载并校验全部适配模组，全部就绪后再统一落盘替换。',
            value: _options.autoReplaceMods,
            onChanged: plan.replaceableMods.isEmpty
                ? null
                : (v) => setState(
                    () => _options = _options.copyWith(autoReplaceMods: v),
                  ),
            colors: colors,
          ),
          const SizedBox(height: AppSpacing.tight),
          _buildOptionSwitchRow(
            title: '自动禁用无适配版本的模组（${plan.incompatibleMods.length} 个）',
            description: '为不兼容模组添加 .disable 后缀，防止转换后启动游戏崩溃。',
            value: _options.disableIncompatibleMods,
            onChanged: plan.incompatibleMods.isEmpty
                ? null
                : (v) => setState(
                    () => _options = _options.copyWith(
                      disableIncompatibleMods: v,
                    ),
                  ),
            colors: colors,
          ),
          const SizedBox(height: AppSpacing.tight),
          _buildOptionSwitchRow(
            title: '落盘更换前自动备份存档与设置',
            description: '将当前 saves/ 与 settings.bin 备份到实例目录下；降级或跨分支时强烈建议开启。',
            value: _options.backupDataBeforeApply,
            onChanged: (v) => setState(
              () => _options = _options.copyWith(backupDataBeforeApply: v),
            ),
            colors: colors,
          ),
          const SizedBox(height: AppSpacing.related),
          Text(
            '任务执行期间，该实例会保持正常显示但进入只读锁定状态（不可游玩、图标覆盖「更新中」）。在所有本体、加载器与模组下载校验完成前不会改动实例内任何文件。',
            style: TextStyle(
              fontSize: 12.0,
              color: colors.itemSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOptionSwitchRow({
    required String title,
    required String description,
    required bool value,
    required ValueChanged<bool>? onChanged,
    required AppColors colors,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14.0,
                  fontWeight: FontWeight.w500,
                  color: onChanged == null
                      ? colors.itemSecondary
                      : colors.itemPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: TextStyle(
                  fontSize: 12.0,
                  color: colors.itemSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.related),
        CuSwitch(value: value, onChanged: onChanged),
      ],
    );
  }

  Widget _buildFooterCard(
    BuildContext context,
    VersionConvertPlan plan,
    bool canStart,
    AppColors colors,
  ) {
    final isUpgrade = plan.direction == VersionConvertDirection.upgrade;
    return CuFrostedPanel(
      padding: const EdgeInsets.all(AppSpacing.group),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (plan.hasDanger) ...[
            CuCheckbox(
              value: _riskConfirmed,
              label: '我已知晓上述限制与存档损坏风险，确认原地转换该实例',
              onChanged: (v) => setState(() => _riskConfirmed = v),
            ),
            const SizedBox(height: AppSpacing.related),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              CuButton(
                kind: CuButtonKind.plain,
                label: '取消',
                onTap: () => Navigator.of(context).maybePop(),
              ),
              const SizedBox(width: AppSpacing.related),
              CuButton(
                kind: CuButtonKind.solid,
                label: isUpgrade
                    ? '开始更新至 ${plan.target.tag}'
                    : '开始转换至 ${plan.target.tag}',
                icon: CuIcons.refresh,
                onTap: canStart ? _startConversion : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
