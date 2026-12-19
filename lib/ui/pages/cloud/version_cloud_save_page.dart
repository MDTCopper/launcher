import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_client.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_cloud_save_api.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_models.dart';
import 'package:copper_launcher/domain/account/account_manager.dart';
import 'package:copper_launcher/domain/cloud/cloud_archive.dart';
import 'package:copper_launcher/domain/cloud/cloud_auto_sync.dart';
import 'package:copper_launcher/domain/cloud/cloud_gap_fill.dart';
import 'package:copper_launcher/domain/cloud/cloud_manifest.dart';
import 'package:copper_launcher/domain/cloud/cloud_mod_state.dart';
import 'package:copper_launcher/domain/cloud/cloud_notes.dart';
import 'package:copper_launcher/domain/cloud/cloud_restore_gap.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/domain/cloud/game_version_fill.dart';
import 'package:copper_launcher/domain/cloud/mod_fill_runner.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_error_text.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/cloud_sync_task.dart';
import 'package:copper_launcher/domain/tasks/launch_mindustry_task.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/panel/expandable_section.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_menu.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_percent_bar.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_inline_confirm.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/version/version_row.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/dialog/cloud_restore_gap_prompt.dart';
import 'package:copper_launcher/ui/dialog/missing_mods_dialog.dart';
import 'package:copper_launcher/ui/feature/version_icon.dart';
import 'package:copper_launcher/ui/page_framework/list_view_page.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/format/date_time_format.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/format/time_since.dart';
import 'package:copper_launcher/util/game_process_watch.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:flutter/foundation.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';
import 'package:copper_launcher/ui/components/animation/section_stage.dart';

part 'actions.dart';
part 'status_cards.dart';
part 'history_cards.dart';
part 'bind_wizard.dart';

const versionCloudSavePageRouteKey = '/cloud_save/version';

/// 测试 / 样张注入数据：离线覆盖登录态、槽位、快照、配额、三方同步结果与异常状态
@visibleForTesting
class VersionCloudSavePreviewSeed {
  const VersionCloudSavePreviewSeed({
    this.loggedIn = true,
    this.globalEnabled = true,
    this.versionEnabled = true,
    this.slot,
    this.snapshots = const [],
    this.estimate,
    this.quota,
    this.cloudSlots,
    this.syncOutcome,
    this.dormantIsolatedSlot,
    this.backups,
    this.backupCount = 0,
    this.lockedOwner,
    this.staleBound = false,
    this.boundWithoutBaseline = false,
    this.loading = false,
    this.error,
    this.busy,
    this.sharedDefaultCount = 0,
  });

  final bool loggedIn;
  final bool globalEnabled;
  final bool versionEnabled;
  final CloudSaveSlot? slot;
  final List<CloudSaveSnapshot> snapshots;
  final CloudUploadEstimate? estimate;
  final CloudSaveQuota? quota;
  final List<CloudSaveSlot>? cloudSlots;
  final CloudSyncOutcome? syncOutcome;
  final CloudSyncState? dormantIsolatedSlot;
  final List<CloudBackupFile>? backups;
  final int backupCount;
  final String? lockedOwner;
  final bool staleBound;
  final bool boundWithoutBaseline;
  final bool loading;
  final String? error;
  final String? busy;
  final int sharedDefaultCount;
}

/// 这份数据目录上次拉到的状态：再进页面先用它渲染，再后台刷新
class _CloudPageCacheEntry {
  _CloudPageCacheEntry({
    required this.slot,
    required this.snapshots,
    required this.estimate,
    required this.quota,
    required this.outcome,
  });

  final CloudSaveSlot? slot;
  final List<CloudSaveSnapshot> snapshots;
  final CloudUploadEstimate? estimate;
  final CloudSaveQuota? quota;
  final CloudSyncOutcome? outcome;
}

final Map<String, _CloudPageCacheEntry> _cloudPageCache = {};

/// 独立路由「版本云存档」页：复用 [VersionCloudSaveContent]
///
/// 同步单元是数据目录不是版本：优先认路由参数里的版本，没带参数则退回当前选中版本；
/// 加载时不创建槽位，只在用户点击上传时建槽
class VersionCloudSavePage extends StatefulWidget {
  const VersionCloudSavePage({super.key});

  @override
  State<VersionCloudSavePage> createState() => _VersionCloudSavePageState();
}

class _VersionCloudSavePageState extends State<VersionCloudSavePage> {
  Mindustry? get _selectedVersion =>
      (ModalRoute.of(context)?.settings.arguments as Map?)?['version']
          as Mindustry? ??
      config.versionOptions.selectedVersion;

  @override
  Widget build(BuildContext context) {
    return MainPageLayout(
      usePageSwitcher: false,
      pageBuilder: (context, tier) => _buildBody(tier),
    );
  }

  Widget _buildBody(MainLayoutTier tier) {
    final version = _selectedVersion;
    final isPortrait = tier == MainLayoutTier.narrow;
    final pagePadding = isPortrait ? AppSpacing.group : AppSpacing.section;

    if (version == null) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(pagePadding),
          child: CuEmptyState(
            icon: CuIcons.cloudOff,
            title: AppLocalizations.of(context).cloudNoSelectedVersionTitle,
            message: AppLocalizations.of(context).cloudNoSelectedVersionMsg,
          ),
        ),
      );
    }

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
            StageItem(
              key: const ValueKey('cloud-standalone-identity'),
              slot: 0,
              transitionBuilder: StageTransitions.depthSlide(
                enterBegin: 0.98,
                exitEnd: 0.985,
              ),
              child: _buildVersionHeader(version, isPortrait),
            ),
            const SizedBox(height: AppSpacing.block),
            VersionCloudSaveContent(
              version: version,
              animate: true,
              enterEpoch: 0,
              live: true,
            ),
            const ShellBottomNavSpacer(),
          ],
        ),
      ],
    );
  }

  /// 独立页顶部的版本摘要卡：沿用版本设置页身份卡的磨砂材质与信息层级
  Widget _buildVersionHeader(Mindustry version, bool compact) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final source = versionSourceOf(version);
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
              version: version,
              height: iconSize,
              fallbackScale: 0.78,
              borderRadius: AppRadius.itemShape,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.inline,
              children: [
                Row(
                  spacing: AppSpacing.related,
                  children: [
                    Flexible(
                      child: Text(
                        version.tag,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleLarge?.copyWith(
                          color: colors.itemPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    CuBadge(label: source.localizedLabel(context), tone: source.tone),
                  ],
                ),
                Text(
                  AppLocalizations.of(context).cloudVersionPageTitle(version.displayRelease),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 版本云存档内容区：同时供版本设置页「云存档」分项与独立页复用
///
/// 采用与启动设置分项一致的 [VersionSettingCard] + [VersionSettingRow] + [CuPercentBar]
/// 视觉体系；[live] 为 false 时是换段退场快照，不触发网络请求与监听
class VersionCloudSaveContent extends StatefulWidget {
  const VersionCloudSaveContent({
    super.key,
    required this.version,
    this.animate = true,
    this.enterEpoch = 0,
    this.live = true,
  });

  final Mindustry version;

  /// 卡片是否播入场动画（退场快照传 false）
  final bool animate;

  /// 换段代号：卡片错峰入场按它重播，窗口换档不重播
  final int enterEpoch;

  /// 是否为活体分段：退场快照传 false，避免触发刷新与账号监听
  final bool live;

  /// 测试 / 样张注入的静态状态；非空时跳过真实网络请求
  @visibleForTesting
  static VersionCloudSavePreviewSeed? debugSeedOverride;

  /// 测试钩子：真实刷新次数（验证退场快照不会触发额外拉取）
  @visibleForTesting
  static int reloadCount = 0;

  /// 测试钩子：替代网络拉取以验证异步竞态与加载态
  @visibleForTesting
  static Future<
    ({
      CloudSaveSlot? slot,
      List<CloudSaveSnapshot> snapshots,
      CloudSyncOutcome outcome,
    })
  >
  Function(Mindustry version)?
  debugFetchOverride;

  /// 测试钩子：为指定版本/隔离态预填页面缓存
  @visibleForTesting
  static void debugSeedCacheFor(
    Mindustry version, {
    CloudSaveSlot? slot,
    List<CloudSaveSnapshot> snapshots = const [],
    CloudSyncOutcome? outcome,
  }) {
    final account =
        CloudSaveService.currentAccountId ?? AccountManager.instance.subject ?? '';
    final key =
        '$account|${CloudSaveService.profileIdOf(version)}|${version.dataPath}';
    _cloudPageCache[key] = _CloudPageCacheEntry(
      slot: slot,
      snapshots: snapshots,
      estimate: null,
      quota: null,
      outcome: outcome,
    );
  }

  @visibleForTesting
  static void resetTestingHooks() {
    debugSeedOverride = null;
    debugFetchOverride = null;
    reloadCount = 0;
    _cloudPageCache.clear();
  }

  static const Key quotaBarTrackKey = ValueKey('cloud-quota-bar-track');
  static const Key quotaUsedFillKey = ValueKey('cloud-quota-used-fill');
  static const Key quotaEstimateFillKey = ValueKey('cloud-quota-estimate-fill');

  @override
  State<VersionCloudSaveContent> createState() =>
      _VersionCloudSaveContentState();
}

class _VersionCloudSaveContentState extends State<VersionCloudSaveContent> {
  CloudSaveSlot? _slot;
  List<CloudSaveSnapshot> _snapshots = const [];
  CloudSyncOutcome? _syncOutcome;

  bool _loading = false;
  String? _error;

  /// 正在进行的动作文案；null 表示空闲
  String? _busy;

  /// 上传前的预算与账号配额
  CloudUploadEstimate? _estimate;
  CloudSaveQuota? _quota;

  /// 账号下所有云端槽位（供关联向导缓存）
  List<CloudSaveSlot>? _cloudSlots;

  /// 历史版本与回档卡片的分段下标：0 = 云端历史，1 = 本机自备份
  int _historyTab = 0;

  /// 底部高级与规则说明折叠区展开态
  bool _moreExpanded = false;

  /// 本次恢复里没补回来的模组
  List<({String name, String reason})> _restoreMissingMods = [];

  /// 防止异步 `_reload()` 切版本/切隔离/换号后回写旧存档状态
  int _reloadEpoch = 0;
  String _activeProfileKey = '';

  AccountManager get _accounts => AccountManager.instance;
  VersionCloudSavePreviewSeed? get _seed =>
      VersionCloudSaveContent.debugSeedOverride;
  Mindustry get _version => widget.version;

  bool get _isLoggedIn => _seed?.loggedIn ?? _accounts.isLoggedIn;
  bool get _globalEnabled =>
      _seed?.globalEnabled ?? CloudSaveService.globallyEnabled;
  bool get _versionEnabled =>
      _seed?.versionEnabled ?? CloudSaveService.isEnabled(_version);

  String get _accountCacheKey =>
      CloudSaveService.currentAccountId ?? _accounts.subject ?? '';

  /// 按「账号 + 同步单元（`default` / `instance:<id>` / `external`）+ 数据目录」隔离缓存
  String _profileKeyFor(Mindustry version) =>
      '$_accountCacheKey|${CloudSaveService.profileIdOf(version)}|${version.dataPath}';

  String _cacheKeyFor(Mindustry version) => _profileKeyFor(version);

  @override
  void initState() {
    super.initState();
    _hydrateFromSeedOrCache();
    if (!widget.live) return;
    _accounts.snapshot.addListener(_onAccountChanged);
    if (_seed == null) {
      // 首帧之后再拉：登录态与网络都是异步的，不在 build 里发起
      WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
    }
  }

  @override
  void didUpdateWidget(covariant VersionCloudSaveContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextProfileKey = _profileKeyFor(widget.version);
    if (oldWidget.version.id != widget.version.id ||
        oldWidget.version.dataPath != widget.version.dataPath ||
        nextProfileKey != _activeProfileKey) {
      _reloadEpoch++;
      _cloudSlots = null;
      _restoreMissingMods = [];
      _hydrateFromSeedOrCache();
      if (widget.live && _seed == null) {
        unawaited(_reload());
      }
    }
  }

  @override
  void dispose() {
    if (widget.live) {
      _accounts.snapshot.removeListener(_onAccountChanged);
    }
    super.dispose();
  }

  /// 初始化或切换版本时先用测试注入或内存缓存填好首帧；无缓存时彻底清空旧存档视图
  void _hydrateFromSeedOrCache() {
    _activeProfileKey = _profileKeyFor(_version);
    final seed = _seed;
    if (seed != null) {
      _slot = seed.slot ?? seed.syncOutcome?.slot;
      _snapshots = seed.snapshots;
      _estimate = seed.estimate;
      _quota = seed.quota;
      _cloudSlots = seed.cloudSlots;
      _syncOutcome = seed.syncOutcome;
      _loading = seed.loading;
      _error = seed.error;
      _busy = seed.busy;
      return;
    }
    final cached = _cloudPageCache[_cacheKeyFor(_version)];
    if (cached != null) {
      _slot = cached.slot;
      _snapshots = cached.snapshots;
      _estimate = cached.estimate;
      _quota = cached.quota;
      _syncOutcome = cached.outcome;
      _loading = false;
      _error = null;
    } else {
      _slot = null;
      _snapshots = const [];
      _estimate = null;
      _quota = null;
      _syncOutcome = null;
      _error = null;
      _loading =
          widget.live &&
          (VersionCloudSaveContent.debugFetchOverride != null ||
              (_accounts.isConfigured && _isLoggedIn));
    }
  }

  /// 登出或换号时清掉上一个账号的槽位、配额与快照
  void _onAccountChanged() {
    if (!mounted || _seed != null) return;
    _reloadEpoch++;
    _cloudSlots = null;
    _restoreMissingMods = [];
    setState(_hydrateFromSeedOrCache);
    if (_accounts.isLoggedIn) {
      unawaited(_reload());
    }
  }

  void _setState(VoidCallback fn) => setState(fn);

  // ── 界面 ──

  @override
  Widget build(BuildContext context) {
    final local = _resolveLocalContext();
    final topNotices = _buildTopNotices();

    Widget? noticesWidget;
    if (topNotices.isNotEmpty) {
      final content = Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.section),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.related,
          children: topNotices,
        ),
      );
      noticesWidget = widget.animate
          ? StageItem(
              key: ValueKey('cloud-top-notices-${widget.enterEpoch}'),
              slot: 0,
              transitionBuilder: StageTransitions.depthSlide(
                enterBegin: 0.98,
                exitEnd: 0.985,
              ),
              child: content,
            )
          : content;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?noticesWidget,
        _buildSyncAndSlotCard(local),
        _buildHistoryCard(local),
        _buildMoreCard(local),
        if (kDebugMode && _seed == null) _buildDebugCard(),
      ],
    );
  }

  /// 顶部的阻断 / 状态提示条（未登录、读取失败、进行中）
  List<Widget> _buildTopNotices() {
    return [
      if (!_isLoggedIn)
        CuNotice(
          tone: CuNoticeTone.info,
          title: AppLocalizations.of(context).cloudNeedBbsTitle,
          text: AppLocalizations.of(context).cloudNeedBbsText,
        ),
      if (_error != null)
        CuNotice(
          tone: CuNoticeTone.danger,
          title: AppLocalizations.of(context).cloudLoadStateFailedTitle,
          text: _error!,
          action: CuButton(
            kind: CuButtonKind.quiet,
            label: AppLocalizations.of(context).commonRetry,
            icon: CuIcons.refresh,
            onTap: _reload,
          ),
        ),
      if (_busy != null)
        CuNotice(tone: CuNoticeTone.info, title: AppLocalizations.of(context).cloudSyncingTitle, text: _busy!),
    ];
  }

  /// 项目级窄布局判据：窄屏（竖屏）一定用窄布局，可用宽度不足时也自动切窄布局
  bool _isCompactWidth(
    BuildContext context,
    double availableWidth, {
    double threshold = 540,
  }) => VersionSettingRow.isNarrowLayout(context) || availableWidth < threshold;

  /// 设置行封装：按真实可用宽度与屏幕档位自适应窄布局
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = _isCompactWidth(
          context,
          constraints.maxWidth,
          threshold: 500,
        );
        return VersionSettingRow(
          title: title,
          description: description,
          control: control,
          controlWidth: controlWidth,
          controlMinWidth: controlMinWidth,
          stacked: (stacked || (compact && controlMinWidth > 64)) ? true : null,
          narrow: compact,
          controlKind: controlKind,
          stretchControl: stretchControl,
        );
      },
    );
  }

}
