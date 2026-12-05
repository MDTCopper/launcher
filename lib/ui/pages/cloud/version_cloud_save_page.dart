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
import 'package:copper_launcher/ui/components/core/cu_expand.dart';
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
import 'package:copper_launcher/ui/page_framwork/list_view_page.dart';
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
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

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
          child: const CuEmptyState(
            icon: Icons.cloud_off_outlined,
            title: '还没有选中的版本',
            message: '先在主页选一个游戏版本，再管理这个版本的云存档',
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
                    CuBadge(label: source.label, tone: source.tone),
                  ],
                ),
                Text(
                  '${version.displayRelease} · 版本云存档',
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

  // ── 数据与动作 ──

  /// 拉取当前版本的三方同步状态、槽位、快照历史、上传预算与账号配额
  Future<void> _reload() async {
    if (_seed != null) return;
    VersionCloudSaveContent.reloadCount++;
    final epoch = ++_reloadEpoch;
    final version = _version;
    final expectedProfileKey = _profileKeyFor(version);
    _activeProfileKey = expectedProfileKey;

    bool isStaleRequest() =>
        !mounted ||
        epoch != _reloadEpoch ||
        _profileKeyFor(_version) != expectedProfileKey;

    final fetchOverride = VersionCloudSaveContent.debugFetchOverride;
    if (fetchOverride == null && !_accounts.isConfigured) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = null;
        });
      }
      return;
    }

    // 缓存按「账号 + 同步单元 + 数据目录」隔离，避免串用旧存档视图
    final cacheKey = expectedProfileKey;
    final cached = _cloudPageCache[cacheKey];
    if (cached != null) {
      setState(() {
        _slot = cached.slot;
        _snapshots = cached.snapshots;
        _estimate = cached.estimate;
        _quota = cached.quota;
        _syncOutcome = cached.outcome;
        _loading = false;
        _error = null;
      });
    } else {
      setState(() {
        _loading = true;
        _error = null;
        _slot = null;
        _snapshots = const [];
        _estimate = null;
        _quota = null;
        _syncOutcome = null;
      });
    }

    try {
      if (fetchOverride != null) {
        final fetched = await fetchOverride(version);
        if (isStaleRequest()) return;
        _cloudPageCache[cacheKey] = _CloudPageCacheEntry(
          slot: fetched.slot,
          snapshots: fetched.snapshots,
          estimate: null,
          quota: null,
          outcome: fetched.outcome,
        );
        setState(() {
          _loading = false;
          _slot = fetched.slot;
          _snapshots = fetched.snapshots;
          _estimate = null;
          _quota = null;
          _syncOutcome = fetched.outcome;
        });
        return;
      }

      await _accounts.ensureRestored();
      if (isStaleRequest()) return;
      if (!_accounts.isLoggedIn) {
        setState(() {
          _loading = false;
          _slot = null;
          _snapshots = const [];
          _estimate = null;
          _quota = null;
          _syncOutcome = null;
        });
        return;
      }

      final token = await _accounts.ensureAccessToken();
      if (isStaleRequest()) return;
      if (token == null) {
        throw const MdtbbsException(message: '登录已失效或网络异常，请稍后重试或重新登录');
      }

      // 走热扫同步状态（约 0.67s），同时拿到槽位与本机/云端两侧摘要
      final outcome = await CloudSaveService.syncStatus(
        accessToken: token,
        version: version,
      );
      if (isStaleRequest()) return;
      final slot = outcome.slot;
      final snapshots = slot == null
          ? const <CloudSaveSnapshot>[]
          : (await CloudSaveService.snapshots(
              accessToken: token,
              slotId: slot.id,
            )).snapshots;
      if (isStaleRequest()) return;

      // 预算与配额拉取失败不影响主流程，仅记录日志
      CloudUploadEstimate? estimate;
      Set<String> officialKeys = const {};
      try {
        officialKeys = await officialModKeys();
      } on Object catch (error) {
        addLog(
          .warning,
          '读官方列表失败，预算按不带模组字节算：${removeNewlines('$error')}',
          tag: 'Cloud',
        );
      }
      if (isStaleRequest()) return;
      try {
        estimate = await CloudSaveService.estimateUpload(
          version,
          includeBytesWhen: officialKeys.isEmpty
              ? null
              : (mod) => !_isOfficialMod(mod, officialKeys),
        );
      } catch (error) {
        addLog(.warning, '算本机清单体积失败：${removeNewlines('$error')}', tag: 'Cloud');
      }
      if (isStaleRequest()) return;

      CloudSaveQuota? quota;
      try {
        quota = await CloudSaveService.quota(accessToken: token);
      } catch (error) {
        addLog(.warning, '读云端配额失败：${removeNewlines('$error')}', tag: 'Cloud');
      }

      if (isStaleRequest()) return;
      _cloudPageCache[cacheKey] = _CloudPageCacheEntry(
        slot: slot,
        snapshots: snapshots,
        estimate: estimate,
        quota: quota,
        outcome: outcome,
      );
      setState(() {
        _loading = false;
        _slot = slot;
        _snapshots = snapshots;
        _estimate = estimate;
        _quota = quota;
        _syncOutcome = outcome;
      });
    } on MdtbbsException catch (error) {
      if (isStaleRequest()) return;
      if (cached != null) {
        addLog(.warning, '刷新云存档状态失败：$error', tag: 'Cloud');
        setState(() => _loading = false);
        return;
      }
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    } catch (error) {
      if (isStaleRequest()) return;
      if (cached != null) {
        addLog(.warning, '刷新云存档状态失败：$error', tag: 'Cloud');
        setState(() => _loading = false);
        return;
      }
      setState(() {
        _loading = false;
        _error = removeNewlines('$error');
      });
    }
  }

  /// 切换当前版本的云存档自动同步开关；全局总开关关闭时自动连带打开
  Future<void> _toggleVersionEnabled(bool value) async {
    final version = _version;
    var openedGlobal = false;
    if (value && !CloudSaveService.globallyEnabled) {
      await CloudSaveService.setGlobalEnabled(true);
      openedGlobal = true;
    }
    final ok = await CloudSaveService.setEnabled(version, value);
    if (!ok || !mounted) return;
    setState(() {});
    showToast(
      context: context,
      icon: Icons.check_rounded,
      tone: CuNoticeTone.success,
      text: openedGlobal
          ? '已开启「${version.tag}」云存档，并同步打开全局总开关'
          : (value
                ? '已开启「${version.tag}」云存档'
                : '已关闭「${version.tag}」云存档'),
    );
    addLog(
      .info,
      '[${version.tag}] 云存档${value ? '开启' : '关闭'}，数据目录：${version.dataPath}',
      tag: 'Cloud',
    );
  }

  /// 在默认存档视图下快速开启本版本的存档隔离，并立即刷新云存档状态
  Future<void> _enableIsolation() async {
    final version = _version;
    if (version.steam || version.isolation) return;
    version.isolation = true;
    await config.save();
    addLog(
      .info,
      '[${version.tag}] 存档隔离开启，数据目录：${version.dataPath}',
      tag: 'Version',
    );
    if (!mounted) return;
    showToast(
      context: context,
      icon: Icons.folder_copy_outlined,
      tone: CuNoticeTone.success,
      text: '已开启「${version.tag}」的存档隔离',
    );
    _reloadEpoch++;
    setState(() {
      _syncOutcome = null;
      _slot = null;
      _snapshots = const [];
      _estimate = null;
      _quota = null;
      _cloudSlots = null;
      _error = null;
      _loading =
          _seed == null &&
          (VersionCloudSaveContent.debugFetchOverride != null ||
              (_accounts.isConfigured && _isLoggedIn));
      _activeProfileKey = _profileKeyFor(version);
    });
    await _reload();
  }

  /// 失效关联后重新新建并上传：先清掉失效绑定再走上传流程
  Future<void> _recreateFromStale() async {
    final version = _version;
    final profile = CloudSaveService.profileIdOf(version);
    if (profile == 'default') {
      await CloudSaveService.discardProfileBinding('default');
    } else {
      await CloudSaveService.unbind(version);
    }
    if (!mounted) return;
    await _runUpload(version: version);
  }

  /// 覆盖数据目录归属到当前登录账号
  Future<void> _takeover() async {
    try {
      await CloudSaveService.takeover(_version);
      addNotice(icon: Icons.swap_horiz, title: '已接管归属到当前账号');
      unawaited(_reload());
    } catch (error) {
      addNotice(
        icon: Icons.error_outline,
        title: '接管归属失败',
        content: describeMdtbbsError(error),
      );
    }
  }

  /// 上传当前版本的数据目录；冲突后强制覆盖需传服务端确认的 head id
  void _upload({String? confirmCurrentSnapshotId}) {
    final version = _version;
    unawaited(
      CuDialog.show(
        context,
        kind: CuDialogKind.confirm,
        title: '上传到云端？',
        message:
            '把「${version.tag}」的数据目录打包传到云端，会新建一个快照；\n'
            '只读本机文件，不会改动它们',
        actions: [
          const CuDialogAction(label: '取消'),
          CuDialogAction(
            label: '上传',
            style: CuDialogActionStyle.primary,
            onTap: () => _runUpload(
              version: version,
              confirmCurrentSnapshotId: confirmCurrentSnapshotId,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _runUpload({
    required Mindustry version,
    String? confirmCurrentSnapshotId,
  }) async {
    setState(() => _busy = '准备上传…');

    try {
      final token = await _accounts.ensureAccessToken();
      if (token == null) {
        throw const MdtbbsException(message: '登录已失效或网络异常，请稍后重试或重新登录');
      }

      CloudSaveUploadResult? uploaded;
      final task = CloudSyncTask(
        direction: CloudSyncDirection.upload,
        versionTag: version.tag,
        idOverride: 'cloud_sync_manual_upload_${version.tag}',
        onRun: (task) async {
          // 官方列表里没有的模组恢复时装不回来，上传时把字节一起带上
          var officialKeys = const <String>{};
          try {
            task.setPhase('检查官方列表');
            officialKeys = await officialModKeys();
          } on Object catch (error) {
            addLog(
              .warning,
              '读官方列表失败，私有模组这次不带字节：${removeNewlines('$error')}',
              tag: 'Cloud',
            );
          }
          uploaded = await CloudSaveService.upload(
            accessToken: token,
            version: version,
            conflictPolicy: confirmCurrentSnapshotId == null
                ? CloudSaveConflictPolicy.normal
                : CloudSaveConflictPolicy.forceReplaceHead,
            confirmCurrentSnapshotId: confirmCurrentSnapshotId,
            includeBytesWhen: officialKeys.isEmpty
                ? null
                : (mod) => !_isOfficialMod(mod, officialKeys),
            onStatus: task.setPhase,
            onSendProgress: task.acceptBytes,
            cancelToken: task.cancelToken,
          );
          return '云包 ${formatBytes(uploaded!.archiveBytes)}';
        },
      );
      task.cancelWhenLoggedOut();
      addTask(task);
      if (mounted) setState(() => _busy = '上传中（任务列表可取消）');
      await task.done;

      if (!mounted) return;
      if (task.status == TaskStatus.cancel) {
        addNotice(icon: Icons.close, title: '已取消上传');
        return;
      }
      if (task.error != null) {
        final error = task.error;
        if (error is MdtbbsException && error.isConflict) {
          final headId =
              error.conflictCurrentSnapshotId ??
              (error is CloudSaveConflictException
                  ? error.outcome.remote?.snapshotId
                  : null);
          if (headId == null) {
            addNotice(
              icon: Icons.error_outline,
              title: '云端已有更新的版本',
              content: '没读到云端当前版本号，刷新后再试一次',
            );
            return;
          }
          _askForceReplace(headId);
        } else {
          addNotice(
            icon: Icons.error_outline,
            title: '上传失败',
            content: describeMdtbbsError(error ?? ''),
          );
        }
        return;
      }

      final result = uploaded!;
      final dropped = result.dropped;
      final guard = result.quotaGuard;
      final parts = <String>[
        '云包 ${formatBytes(result.archiveBytes)}',
        if (dropped.isNotEmpty) '有 ${dropped.length} 个文件在打包时被改动过，没进包',
        if (guard.cleaned)
          '云端空间不够，已清理 ${guard.deletedSnapshots} 个旧快照、腾出 ${formatBytes(guard.freedBytes)}',
        if (guard.remainingBytes != null)
          '云端还剩 ${formatBytes(guard.remainingBytes!)}',
      ];
      addNotice(
        icon: Icons.cloud_upload_outlined,
        title: '已上传到云端',
        content: parts.join('；'),
      );
      await _reload();
    } on MdtbbsException catch (error) {
      if (!mounted) return;
      if (error.isConflict) {
        _askForceReplace(error.conflictCurrentSnapshotId);
      } else {
        addNotice(
          icon: Icons.error_outline,
          title: '上传失败',
          content: describeMdtbbsError(error),
        );
      }
    } catch (error) {
      if (!mounted) return;
      addNotice(
        icon: Icons.error_outline,
        title: '上传失败',
        content: describeMdtbbsError(error),
      );
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  /// 云端 head 比本机新时询问是否强制覆盖
  void _askForceReplace(String? currentSnapshotId) {
    unawaited(
      CuDialog.show(
        context,
        kind: CuDialogKind.warning,
        title: '云端已有更新的版本',
        message:
            '云端这份不是本机上次传的那份（可能是另一台设备传的）；\n'
            '继续会用本机这份覆盖云端当前版本，云端旧版本仍留在历史里',
        actions: [
          const CuDialogAction(label: '取消'),
          CuDialogAction(
            label: '覆盖',
            style: CuDialogActionStyle.danger,
            onTap: () => _runUpload(
              version: _version,
              confirmCurrentSnapshotId: currentSnapshotId,
            ),
          ),
        ],
      ),
    );
  }

  /// 检查是否有运行中的游戏正在使用这份数据目录
  bool _gameRunningWith(Mindustry version) {
    for (final task in taskManager.currentTasks) {
      if (task is! LaunchMindustryTask) continue;
      if (task.status != TaskStatus.process) continue;
      final pid = task.gamePid;
      if (pid == null || !GameProcessWatch.isAlive(pid)) continue;
      if (p.equals(task.mindustry.dataPath, version.dataPath)) return true;
    }
    return false;
  }

  /// 确认并用指定快照覆盖本机数据目录
  void _restore(CloudSaveSnapshot snapshot) {
    final version = _version;
    if (_gameRunningWith(version)) {
      addNotice(
        icon: Icons.block,
        title: '游戏正在运行',
        content: CloudNotes.gameRunningHint,
      );
      return;
    }

    unawaited(
      CuDialog.show(
        context,
        kind: CuDialogKind.warning,
        title: '用云端这份覆盖本机？',
        message: snapshot.isManifest
            ? '把云端第 ${snapshot.revision ?? '?'} 版按文件清单覆盖到本机数据目录：'
                  '只覆盖清单里的文件，其它本机文件不动；覆盖前会先自备份；\n'
                  'settings.bin、键位、UI 在清单内时按云端落地，游戏内身份启动时恢复\n\n'
                  '${CloudNotes.gameRunningHint}'
            : '把云端第 ${snapshot.revision ?? '?'} 版整份覆盖到本机数据目录；'
                  '覆盖前会先自备份，出问题可随时还原；\n'
                  'settings.bin、键位、UI、身份按云端落地，游戏内身份启动时恢复\n\n'
                  '${CloudNotes.gameRunningHint}',
        actions: [
          const CuDialogAction(label: '取消'),
          CuDialogAction(
            label: '覆盖',
            style: CuDialogActionStyle.danger,
            onTap: () => _runRestore(version: version, snapshot: snapshot),
          ),
        ],
      ),
    );
  }

  Future<void> _runRestore({
    required Mindustry version,
    required CloudSaveSnapshot snapshot,
  }) async {
    setState(() => _busy = '准备恢复…');
    _restoreMissingMods = [];
    try {
      final token = await _accounts.ensureAccessToken();
      if (token == null) {
        throw const MdtbbsException(message: '登录已失效或网络异常，请稍后重试或重新登录');
      }

      CloudImportReport? restored;
      final task = CloudSyncTask(
        direction: CloudSyncDirection.download,
        versionTag: version.tag,
        idOverride: 'cloud_sync_manual_download_${version.tag}',
        onRun: (task) async {
          final restoreItem = CloudTaskItem(title: '恢复云端存档');
          task.setQueue([restoreItem]);
          task.setPhase('下载云端快照');
          final result = await CloudSaveService.restore(
            accessToken: token,
            version: version,
            slotId: snapshot.slotId ?? _slot!.id,
            snapshotId: snapshot.id,
            onStatus: task.setPhase,
            onProgress: (state) =>
                task.updateQueueItem(restoreItem, progress: state.progress),
            cancelToken: task.cancelToken,
          );
          restored = result.report;
          task.updateQueueItem(restoreItem, done: true);
          final report = restored!;
          final extra = await _handleRestoreGapInsideTask(
            report: report,
            version: version,
            task: task,
          );
          await applyModEnabledStates(
            dataPath: version.dataPath,
            manifest: report.manifest,
          );
          final summary = _restoreSummary(report);
          return extra.isEmpty ? summary : '$summary；$extra';
        },
      );
      addTask(task);
      if (mounted) setState(() => _busy = '恢复中（任务列表可取消）');
      await task.done;

      if (!mounted) return;
      if (task.status == TaskStatus.cancel) {
        addNotice(icon: Icons.close, title: '已取消恢复');
        return;
      }
      if (task.error != null) {
        addNotice(
          icon: Icons.error_outline,
          title: '恢复失败',
          content: describeMdtbbsError(task.error!),
        );
        return;
      }
      addNotice(
        icon: Icons.cloud_download_outlined,
        title: '已从云端恢复',
        content: task.result ?? '',
      );
      if (_restoreMissingMods.isNotEmpty) {
        await showMissingModsDialog(context, _restoreMissingMods);
      }
    } catch (error) {
      if (!mounted) return;
      addNotice(
        icon: Icons.error_outline,
        title: '恢复失败',
        content: describeMdtbbsError(error),
      );
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  /// 一键补全：按云端当前版清单计算本机缺口并下载缺失模组
  Future<void> _fillLocalGap() async {
    final version = _version;
    final slot = _slot;
    final head = slot?.currentSnapshot;
    if (slot == null || head == null) return;

    setState(() => _busy = '读取云端清单…');
    try {
      final token = await _accounts.ensureAccessToken();
      if (token == null) {
        throw const MdtbbsException(message: '登录已失效或网络异常，请稍后重试或重新登录');
      }
      final manifest = await CloudSaveService.manifestOfSnapshot(
        accessToken: token,
        slotId: slot.id,
        snapshotId: head.id,
      );
      if (!mounted) return;
      if (manifest == null) {
        addNotice(
          icon: Icons.info_outline,
          title: head.isManifest ? '读不到这份快照的清单' : '这份快照是整包',
          content: head.isManifest
              ? '快照可能已被删除，刷新后重试'
              : '整包快照的缺口会在「恢复」时自动补，直接点恢复即可',
        );
        return;
      }

      final gap = computeRestoreGap(
        dataPath: version.dataPath,
        manifest: manifest,
        installedGameTags: installedGameIdentifiers(),
        installedModInternalNames: await installedModInternalNamesAt(
          version.dataPath,
        ),
      );
      if (gap.isEmpty) {
        addNotice(icon: Icons.check, title: '本机什么都不缺');
        return;
      }

      final task = CloudGapFillTask(
        version: version,
        gap: gap,
        idSuffix: 'version_page_${version.tag}',
      );
      addTask(task);
      if (mounted) setState(() => _busy = '补全模组中（任务列表可取消）');
      await task.done;
      if (!mounted) return;
      if (task.status == TaskStatus.cancel) {
        addNotice(icon: Icons.close, title: '已取消补全');
        return;
      }
      if (task.error != null) {
        addNotice(
          icon: Icons.error_outline,
          title: '补全失败',
          content: describeMdtbbsError(task.error!),
        );
        return;
      }
      addNotice(
        icon: Icons.extension_outlined,
        title: '补全完成',
        content: task.result ?? '',
      );
      if (task.missingMods.isNotEmpty) {
        await showMissingModsDialog(context, task.missingMods);
      }
    } catch (error) {
      if (!mounted) return;
      addNotice(
        icon: Icons.error_outline,
        title: '补全失败',
        content: describeMdtbbsError(error),
      );
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  /// 判断模组是否在官方列表里
  bool _isOfficialMod(CloudModEntry mod, Set<String> keys) {
    final internal = (mod.internalName ?? '').trim().toLowerCase();
    final source = (mod.source ?? '').trim().toLowerCase();
    return (internal.isNotEmpty && keys.contains(internal)) ||
        (source.isNotEmpty && keys.contains(source));
  }

  /// 恢复完在同一张任务卡内静默补模组，仅询问是否安装缺失游戏版本
  Future<String> _handleRestoreGapInsideTask({
    required CloudImportReport report,
    required Mindustry version,
    required CloudSyncTask task,
  }) async {
    final gap = computeRestoreGap(
      dataPath: version.dataPath,
      manifest: report.manifest,
      installedGameTags: installedGameIdentifiers(),
      installedModInternalNames: await installedModInternalNamesAt(
        version.dataPath,
      ),
    );
    if (gap.isEmpty) return '';

    final notes = <String>[];
    await _fillModsSilently(gap: gap, version: version, task: task);

    final missingGame = gap.missingGame;
    if (missingGame != null && mounted) {
      final placeholder = CloudTaskItem(
        title: '游戏本体 ${missingGame.release}',
        weight: 5,
      );
      task.addQueueItem(placeholder);
      task.setPhase('等待选择要不要装游戏版本');
      final choice = await showRestoreGapPrompt(
        gap: gap,
        version: version,
        versionTag: version.tag,
        offerModFill: false,
        offerGameInstall: true,
      );
      if (choice == CloudRestoreGapChoice.installGame) {
        task.setPhase('查找游戏版本');
        final prep = await prepareGameVersion(game: missingGame);
        final installTask = prep.task;
        if (installTask == null) {
          task.removeQueueItem(placeholder);
          notes.add(prep.failure ?? '装游戏版本失败');
        } else {
          task.setPhase('下载游戏版本 ${missingGame.release}');
          task.bindQueueSubTask(placeholder, installTask);
          await installTask.startAsync();
          if (installTask.status != TaskStatus.completed) {
            notes.add(
              '游戏版本没装上：'
              '${installTask.statusLabel ?? installTask.status.name}',
            );
          } else {
            task.updateQueueItem(placeholder, done: true);
            notes.add('已装游戏版本 ${missingGame.release}');
          }
        }
      } else {
        task.removeQueueItem(placeholder);
      }
    }
    return notes.join('；');
  }

  /// 静默补全存档缺失模组，补不回来的记入缺失表
  Future<void> _fillModsSilently({
    required CloudRestoreGap gap,
    required Mindustry version,
    required CloudSyncTask task,
  }) async {
    if (gap.missingMods.isEmpty) return;

    final placeholder = CloudTaskItem(
      title: '补全模组（读取列表…）',
      weight: gap.downloadableMods.isEmpty
          ? 1
          : gap.downloadableMods.length.toDouble(),
    );
    task.addQueueItem(placeholder);
    task.setPhase('补全模组…');
    var placeholderRemoved = false;
    final missing = await fillGapMods(
      gap: gap,
      version: version,
      onStatus: task.setPhase,
      isCancelled: () => task.cancelToken.isCancelled,
      enqueue: (outcome) async {
        if (!placeholderRemoved) {
          placeholderRemoved = true;
          task.removeQueueItem(placeholder);
        }
        final item = CloudTaskItem(title: outcome.displayName);
        task.addQueueItem(item);
        final subtask = buildFillTask(outcome.plan!, version);
        task.bindQueueSubTask(item, subtask);
        await subtask.startAsync();
        return subtask.status == TaskStatus.completed;
      },
    );
    if (!placeholderRemoved) task.removeQueueItem(placeholder);
    _restoreMissingMods.addAll(missing);
  }

  String _restoreSummary(CloudImportReport report) {
    final parts = <String>['写入 ${report.written.length} 份'];
    if (report.unchanged.isNotEmpty) {
      parts.add('内容相同跳过 ${report.unchanged.length} 份');
    }
    if (report.rejected.isNotEmpty) {
      parts.add('没进来 ${report.rejected.length} 份');
    }
    return parts.join('，');
  }

  /// 用指定本机自备份回档（覆盖前先确认并再留一份自备份）
  void _restoreBackupFile(CloudBackupFile backup) {
    final version = _version;
    if (_gameRunningWith(version)) {
      addNotice(
        icon: Icons.block,
        title: '游戏正在运行',
        content: CloudNotes.gameRunningHint,
      );
      return;
    }

    final when = backup.createdAt != null
        ? timeSince(backup.createdAt!.toLocal())
        : backup.name;
    unawaited(
      CuDialog.show(
        context,
        kind: CuDialogKind.warning,
        title: '回档到这版自备份？',
        message:
            '用 $when 的本机自备份覆盖当前存档；覆盖前会自动再留一份最新自备份，出问题随时能退回\n\n'
            '${CloudNotes.gameRunningHint}',
        actions: [
          const CuDialogAction(label: '取消'),
          CuDialogAction(
            label: '回档',
            style: CuDialogActionStyle.danger,
            onTap: () => _runRestoreBackup(version: version, backup: backup),
          ),
        ],
      ),
    );
  }

  Future<void> _runRestoreBackup({
    required Mindustry version,
    required CloudBackupFile backup,
  }) async {
    setState(() => _busy = '正在用自备份回档…');
    try {
      final result = await CloudSaveService.restoreBackup(
        version: version,
        backupPath: backup.path,
      );
      if (!mounted) return;
      addNotice(
        icon: Icons.settings_backup_restore,
        title: '已回档到本机自备份',
        content:
            '${_restoreSummary(result.report)}；覆盖前那份留在 ${result.backupPath.split(RegExp(r'[\\/]')).last}',
      );
      await _reload();
    } catch (error) {
      if (!mounted) return;
      addNotice(
        icon: Icons.error_outline,
        title: '回档失败',
        content: describeMdtbbsError(error),
      );
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _deleteSnapshot(CloudSaveSnapshot snapshot) async {
    try {
      final token = await _accounts.ensureAccessToken();
      if (token == null) return;
      await MdtbbsCloudSaveApi.deleteSnapshot(
        accessToken: token,
        slotId: _slot!.id,
        snapshotId: snapshot.id,
      );
      if (!mounted) return;
      addNotice(icon: Icons.delete_outline, title: '已删除云端快照');
      await _reload();
    } catch (error) {
      if (!mounted) return;
      addNotice(
        icon: Icons.error_outline,
        title: '删除失败',
        content: describeMdtbbsError(error),
      );
    }
  }

  /// 窄屏菜单里删除单条快照的确认框
  void _confirmDeleteSnapshotNarrow(CloudSaveSnapshot snapshot) {
    unawaited(
      CuDialog.show(
        context,
        kind: CuDialogKind.warning,
        title: '确认删除这份快照？',
        message: '只删云端第 ${snapshot.revision ?? '?'} 版这一份历史快照，本机存档与其它快照不动；删了不可恢复',
        actions: [
          const CuDialogAction(label: '取消'),
          CuDialogAction(
            label: '删除',
            style: CuDialogActionStyle.danger,
            onTap: () => unawaited(_deleteSnapshot(snapshot)),
          ),
        ],
      ),
    );
  }

  /// 固定或取消固定快照：固定的快照不会被配额清理删除
  Future<void> _togglePin(CloudSaveSnapshot snapshot) async {
    final slot = _slot;
    if (slot == null) return;
    final token = await _accounts.ensureAccessToken();
    if (token == null) {
      addNotice(
        icon: Icons.info_outline,
        title: '先登录 BBS',
        content: '固定快照需要登录',
      );
      return;
    }
    try {
      await CloudSaveService.setSnapshotPinned(
        accessToken: token,
        slotId: slot.id,
        snapshotId: snapshot.id,
        pinned: !snapshot.pinned,
      );
      await _reload();
    } on Object catch (error) {
      if (!mounted) return;
      addNotice(
        icon: Icons.error_outline,
        title: '固定状态没改成功',
        content: describeMdtbbsError(error),
      );
    }
  }

  void _deleteSlot() {
    final slot = _slot;
    if (slot == null) return;

    unawaited(
      CuDialog.show(
        context,
        kind: CuDialogKind.warning,
        title: '删除整个云端存档？',
        message: '会删掉云端「${slot.name}」这个槽位与它的全部历史快照；本机存档不受影响',
        actions: [
          const CuDialogAction(label: '取消'),
          CuDialogAction(
            label: '删除',
            style: CuDialogActionStyle.danger,
            onTap: () async {
              try {
                final token = await _accounts.ensureAccessToken();
                if (token == null) return;
                await CloudSaveService.deleteSlot(
                  accessToken: token,
                  slotId: slot.id,
                );
                if (!mounted) return;
                addNotice(icon: Icons.delete_forever, title: '已删除云端存档');
                await _reload();
              } catch (error) {
                if (!mounted) return;
                addNotice(
                  icon: Icons.error_outline,
                  title: '删除失败',
                  content: describeMdtbbsError(error),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _unbind() async {
    try {
      await CloudSaveService.unbind(_version);
      addNotice(icon: Icons.link_off, title: '已解绑云存档');
      unawaited(_reload());
    } catch (error) {
      addNotice(
        icon: Icons.error_outline,
        title: '解绑失败',
        content: describeMdtbbsError(error),
      );
    }
  }

  String _shortSlotLabel(CloudSaveSlot slot) {
    if (CloudSaveService.isDefaultSlotName(slot.name)) return '默认存档';
    final tag =
        CloudSaveService.boundTagOfSlotName(slot.name) ??
        CloudSaveService.releaseFromSlotName(slot.name);
    return tag.length <= 28 ? tag : '${tag.substring(0, 27)}…';
  }

  /// 一站式「关联已有云端存档 / 更换关联」三步向导弹窗
  Future<void> _showBindWizardDialog() async {
    final version = _version;
    if (CloudSaveService.profileIdOf(version) == 'default') return;
    if (!_isLoggedIn) {
      addNotice(
        icon: Icons.info_outline,
        title: '先登录 BBS',
        content: '关联云端存档需要先登录 BBS 账号',
      );
      return;
    }

    final controller = _BindWizardController(
      initialSlots: _seed?.cloudSlots ?? _cloudSlots,
      version: version,
      loadSlots: () async {
        final token = await _accounts.ensureAccessToken();
        if (token == null) {
          throw const MdtbbsException(message: '登录已失效或网络异常，请稍后重试或重新登录');
        }
        final slots = await CloudSaveService.allSlots(accessToken: token);
        if (mounted) _cloudSlots = slots;
        return slots;
      },
    );

    final result = await CuDialog.showPanel<_BindWizardResult>(
      context,
      title: '关联云端存档到「${version.tag}」',
      icon: Icons.link_rounded,
      message: '选一份云端存档并决定首次同步方向；覆盖前会自动备份本机',
      maxWidth: 620,
      builder: (dialogContext) => _BindWizardBody(
        controller: controller,
        version: version,
      ),
      footerBuilder: (dialogContext) => _BindWizardFooter(
        controller: controller,
        onPick: (direction) {
          final slot = controller.selectedSlot;
          if (slot == null) return;
          Navigator.of(dialogContext).pop(
            _BindWizardResult(
              slot: slot,
              adoptCloudTag: controller.tagChoice == 0,
              direction: direction,
            ),
          );
        },
      ),
    );
    controller.dispose();

    if (result == null || !mounted) return;
    await _applyBindWizardResult(version: version, result: result);
  }

  Future<void> _applyBindWizardResult({
    required Mindustry version,
    required _BindWizardResult result,
  }) async {
    final slot = result.slot;
    final cloudTag =
        CloudSaveService.boundTagOfSlotName(slot.name) ??
        CloudSaveService.releaseFromSlotName(slot.name);
    final tagDiffers =
        cloudTag.isNotEmpty && cloudTag.trim() != version.tag.trim();

    setState(() => _busy = '正在关联云端存档…');
    try {
      final token = await _accounts.ensureAccessToken();
      if (token == null) {
        throw const MdtbbsException(message: '登录已失效或网络异常，请稍后重试或重新登录');
      }

      if (tagDiffers) {
        if (result.adoptCloudTag) {
          await CloudSaveService.adoptCloudTag(version, cloudTag);
        } else {
          await CloudSaveService.renameCloudSlotToLocalTag(
            accessToken: token,
            slotId: slot.id,
            version: version,
          );
        }
      }

      await CloudSaveService.bindSlot(version, slot.id, slotName: slot.name);
      if (!mounted) return;

      switch (result.direction) {
        case _BindSyncDirection.download:
          final head = slot.currentSnapshot;
          if (head != null) {
            await _runRestore(version: version, snapshot: head);
          } else {
            addNotice(
              icon: Icons.link_rounded,
              title: '已关联云端存档',
              content: '该槽位还没有快照，可直接上传本机存档',
            );
          }
          await _reload();
        case _BindSyncDirection.upload:
          await _runUpload(version: version);
        case _BindSyncDirection.later:
          addNotice(
            icon: Icons.link_rounded,
            title: '已关联云端存档「${_shortSlotLabel(slot)}」',
            content: '之后可随时点击下载覆盖本机或上传到云端',
          );
          await _reload();
      }
    } catch (error) {
      if (!mounted) return;
      addNotice(
        icon: Icons.error_outline,
        title: '关联失败',
        content: describeMdtbbsError(error),
      );
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  /// 当前数据目录的归属、绑定、休眠隔离与自备份快照
  _LocalCloudContext _resolveLocalContext() {
    final version = _version;
    final seed = _seed;
    final isDefaultProfile = CloudSaveService.profileIdOf(version) == 'default';
    if (seed != null) {
      final backups = seed.backups ?? const <CloudBackupFile>[];
      return _LocalCloudContext(
        isDefaultProfile: isDefaultProfile,
        lockedOwner: seed.lockedOwner,
        locked: seed.lockedOwner != null,
        staleBound: seed.staleBound,
        boundWithoutBaseline: seed.boundWithoutBaseline,
        sharedOthers: seed.sharedDefaultCount,
        dormantIsolatedSlot: seed.dormantIsolatedSlot,
        backups: backups,
        backupCount: backups.isNotEmpty ? backups.length : seed.backupCount,
      );
    }
    final boundState = CloudSaveService.localState(version);
    final shared =
        CloudSaveService.versionsSharingDataPath(
          version,
          config.versionOptions.versionFolds.expand((fold) => fold.versions),
        ) -
        1;
    final backups = CloudSaveService.backups(version);
    return _LocalCloudContext(
      isDefaultProfile: isDefaultProfile,
      lockedOwner: CloudSaveService.ownerOf(version),
      locked: CloudSaveService.isLocked(version),
      staleBound: !_loading && _error == null && _slot == null && boundState != null,
      boundWithoutBaseline: boundState != null && !boundState.hasBaseline,
      sharedOthers: shared > 0 ? shared : 0,
      dormantIsolatedSlot: isDefaultProfile
          ? CloudSaveService.isolatedStateOf(version)
          : null,
      backups: backups,
      backupCount: backups.length,
    );
  }

  _WorkbenchStatus _resolveWorkbenchStatus(_LocalCloudContext local) {
    if (local.locked) return _WorkbenchStatus.locked;
    if (local.staleBound) return _WorkbenchStatus.stale;
    final outcome = _syncOutcome;
    if (outcome != null) {
      return switch (outcome.status) {
        CloudSyncStatus.upToDate => _WorkbenchStatus.upToDate,
        CloudSyncStatus.pendingUpload => _WorkbenchStatus.pendingUpload,
        CloudSyncStatus.pendingDownload => _WorkbenchStatus.pendingDownload,
        CloudSyncStatus.conflicted => _WorkbenchStatus.conflicted,
        CloudSyncStatus.boundUnsynced => _WorkbenchStatus.boundUnsynced,
        CloudSyncStatus.noSlot => _WorkbenchStatus.noSlot,
      };
    }
    if (local.boundWithoutBaseline) return _WorkbenchStatus.boundUnsynced;
    if (_slot == null) return _WorkbenchStatus.noSlot;
    return _WorkbenchStatus.upToDate;
  }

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
        const CuNotice(
          tone: CuNoticeTone.info,
          title: '需要 BBS 账号',
          text: '云存档按账号存；点顶栏账户入口登录 BBS 后即可上传与恢复',
        ),
      if (_error != null)
        CuNotice(
          tone: CuNoticeTone.danger,
          title: '读取云端状态失败',
          text: _error!,
          action: CuButton(
            kind: CuButtonKind.quiet,
            label: '重试',
            icon: Icons.refresh_rounded,
            onTap: _reload,
          ),
        ),
      if (_busy != null)
        CuNotice(tone: CuNoticeTone.info, title: '同步进行中', text: _busy!),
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

  /// 卡片 1：自动同步开关 + 默认存档快速隔离 + 8 态主控卡 + 配额占比条 + 轻量关联条
  Widget _buildSyncAndSlotCard(_LocalCloudContext local) {
    final enabled = _versionEnabled;
    final globalOn = _globalEnabled;
    final slot = _slot;
    final canManageAssociation =
        !local.isDefaultProfile && (slot != null || local.staleBound);
    final showDefaultIsolationCard =
        !_version.isolation && !_version.steam && !_version.hasExternalDataDir;

    final switchDescription = !globalOn
        ? '全局总开关当前关闭；开启此开关时将同时打开全局云同步'
        : (!_version.isolation && local.sharedOthers > 0)
        ? '与另 ${local.sharedOthers} 个未隔离版本共用默认存档，同时只启一个游戏'
        : (enabled ? '启动前拉取云端，退出后自动上传' : '不参与自动同步，仍可手动上传或回档');

    final rows = <Widget>[
      _buildRow(
        title: '自动云同步',
        description: switchDescription,
        controlMinWidth: 52,
        control: CuSwitch(
          value: enabled,
          onChanged: _busy == null
              ? (val) => unawaited(_toggleVersionEnabled(val))
              : null,
        ),
      ),
      if (!globalOn)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.tight),
          child: CuNotice(
            tone: CuNoticeTone.note,
            title: '全局云存档总开关已关闭',
            text: '直接开启本版本开关或点右侧按钮即可同步打开全局云同步',
            action: CuButton(
              kind: CuButtonKind.plain,
              icon: Icons.cloud_done_outlined,
              label: '开启云存档（同时打开全局开关）',
              enabled: _busy == null,
              onTap: _busy == null
                  ? () => unawaited(_toggleVersionEnabled(true))
                  : null,
            ),
          ),
        ),
      if (showDefaultIsolationCard) _buildDefaultIsolationBanner(local),
    ];

    final dividerAfter = <int>{rows.length - 1};
    rows.add(_buildMasterStatusCard(local));

    final quotaWidget = _buildQuotaMeter();
    if (quotaWidget != null) {
      rows.add(quotaWidget);
    }

    if (canManageAssociation) {
      dividerAfter.add(rows.length - 1);
      rows.add(_buildAssociationBar(local));
    }

    return VersionSettingCard(
      enterKey: 'cloud-sync',
      order: 1,
      animate: widget.animate,
      enterEpoch: widget.enterEpoch,
      title: '云同步状态',
      subtitle: '自动同步已开启时，启动游戏前拉取云端、退出后自动上传',
      dividerAfter: dividerAfter,
      children: rows,
    );
  }

  /// 默认存档状态说明 + 一键开启存档隔离（含休眠独立绑定安抚提示）
  Widget _buildDefaultIsolationBanner(_LocalCloudContext local) {
    final dormant = local.dormantIsolatedSlot;
    final sharedText = local.sharedOthers > 0
        ? '与另 ${local.sharedOthers} 个未隔离版本共用一份云存档；'
        : '所有未隔离版本共用默认数据目录；';
    final message = dormant != null
        ? '$sharedText你之前为该版本保留的独立云存档'
              '${dormant.boundTag != null ? '「${dormant.boundTag}」' : ''}仍在，开启隔离即可自动切回'
        : '$sharedText如需为「${_version.tag}」单独保存进度与云存档，可直接开启存档隔离';

    final actionButton = CuButton(
      kind: CuButtonKind.plain,
      icon: Icons.folder_copy_outlined,
      label: '开启存档隔离',
      enabled: _busy == null,
      onTap: _busy == null ? () => unawaited(_enableIsolation()) : null,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.tight),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = _isCompactWidth(
            context,
            constraints.maxWidth,
            threshold: 560,
          );
          if (!compact) {
            return CuNotice(
              tone: CuNoticeTone.info,
              title: '当前正在使用「默认存档」（未开启存档隔离）',
              text: message,
              action: actionButton,
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.tight,
            children: [
              CuNotice(
                tone: CuNoticeTone.info,
                title: '当前正在使用「默认存档」（未开启存档隔离）',
                text: message,
              ),
              Align(alignment: Alignment.centerRight, child: actionButton),
            ],
          );
        },
      ),
    );
  }

  /// 8 态同步主控卡；无有效缓存且正在加载时先展示清晰载入态，避免闪现旧存档或误判未关联
  Widget _buildMasterStatusCard(_LocalCloudContext local) {
    if (_loading &&
        _syncOutcome == null &&
        _slot == null &&
        _error == null &&
        !local.locked) {
      return _buildLoadingStatusCard();
    }
    final status = _resolveWorkbenchStatus(local);
    return switch (status) {
      _WorkbenchStatus.upToDate => _buildSimpleStatusCard(
        local: local,
        icon: Icons.cloud_done_outlined,
        badgeLabel: '已同步',
        badgeTone: CuBadgeTone.success,
        title: '本机与云端已同步',
        subtitle: _buildSyncedSubtitle(),
        primaryAction: CuButton(
          kind: CuButtonKind.plain,
          icon: Icons.cloud_upload_outlined,
          label: '立即上传',
          enabled: _canOperate,
          onTap: _canOperate ? () => _upload() : null,
        ),
      ),
      _WorkbenchStatus.pendingUpload => _buildPendingUploadCard(),
      _WorkbenchStatus.pendingDownload => _buildPendingDownloadCard(),
      _WorkbenchStatus.conflicted => _buildConflictCompareCard(),
      _WorkbenchStatus.boundUnsynced => _buildBoundUnsyncedCard(local),
      _WorkbenchStatus.noSlot => _buildNoSlotGuideCard(local),
      _WorkbenchStatus.locked => _buildLockedCard(local),
      _WorkbenchStatus.stale => _buildStaleCard(local),
    };
  }

  /// 尊重 `MediaQuery.disableAnimationsOf(context)` 的柔和载入态
  Widget _buildCloudLoadingBox({required String message}) {
    if (!MediaQuery.disableAnimationsOf(context)) {
      return CuLoadingState(message: message);
    }
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.section),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.group,
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                value: 0.72,
                strokeWidth: 2.5,
                color: colors.interactive,
              ),
            ),
            Text(
              message,
              style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingStatusCard() {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.section),
        decoration: BoxDecoration(
          color: colors.lowBackgroundOnCard,
          borderRadius: AppRadius.itemShape,
          border: Border.all(
            color: colors.border,
            width: AppBorderWidth.hairline,
          ),
        ),
        child: _buildCloudLoadingBox(message: '正在检查云端与本机存档状态…'),
      ),
    );
  }

  bool get _canOperate => _busy == null && _isLoggedIn && !_loading;

  String _buildSyncedSubtitle() {
    final head = _slot?.currentSnapshot;
    final remote = _syncOutcome?.remote;
    final rev = remote?.revision ?? head?.revision;
    final time = remote?.createdAt ?? head?.createdAt;
    final device = remote?.deviceName ?? head?.deviceId;
    final parts = <String>[
      if (rev != null) '第 $rev 版',
      if (time != null) timeSince(time.toLocal()),
      if (device != null && device.isNotEmpty) device,
    ];
    return parts.isEmpty ? '当前版本已完成云端同步' : parts.join(' · ');
  }

  Widget _buildSimpleStatusCard({
    required _LocalCloudContext local,
    required IconData icon,
    required String badgeLabel,
    required CuBadgeTone badgeTone,
    required String title,
    required String subtitle,
    required Widget primaryAction,
    Widget? secondaryAction,
    bool highlightBorder = false,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    final refreshButton = CuIconButton(
      icon: Icons.refresh_rounded,
      size: AppControlHeight.standard,
      iconSize: AppIconSize.item,
      hint: '刷新检查',
      enabled: !_loading && _busy == null && _isLoggedIn,
      onTap: (!_loading && _busy == null && _isLoggedIn)
          ? () => unawaited(_reload())
          : null,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = _isCompactWidth(
            context,
            constraints.maxWidth,
            threshold: secondaryAction != null ? 620 : 540,
          );
          return Container(
            padding: const EdgeInsets.all(AppSpacing.section),
            decoration: BoxDecoration(
              color: colors.lowBackgroundOnCard,
              borderRadius: AppRadius.itemShape,
              border: Border.all(
                color: highlightBorder
                    ? colors.interactiveLow.withAlpha(110)
                    : colors.border,
                width: AppBorderWidth.hairline,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.group,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.group,
                  children: [
                    Container(
                      width: AppControlHeight.standard,
                      height: AppControlHeight.standard,
                      decoration: BoxDecoration(
                        color: highlightBorder
                            ? colors.selectedBackground
                            : colors.cardBackground,
                        borderRadius: AppRadius.itemShape,
                        border: Border.all(
                          color: colors.border,
                          width: AppBorderWidth.hairline,
                        ),
                      ),
                      child: Icon(
                        icon,
                        color: highlightBorder
                            ? colors.interactive
                            : colors.itemSecondary,
                        size: AppIconSize.item,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: AppSpacing.tight,
                        children: [
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: AppSpacing.related,
                            runSpacing: AppSpacing.tight,
                            children: [
                              Text(
                                title,
                                style: textTheme.titleSmall?.copyWith(
                                  color: colors.itemPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              CuBadge(label: badgeLabel, tone: badgeTone),
                              if (_loading)
                                const CuBadge(
                                  label: '检查中…',
                                  tone: CuBadgeTone.neutral,
                                ),
                            ],
                          ),
                          Text(
                            subtitle,
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.itemSecondary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!narrow)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: AppSpacing.related,
                        children: [
                          refreshButton,
                          ?secondaryAction,
                          primaryAction,
                        ],
                      ),
                  ],
                ),
                if (narrow)
                  Wrap(
                    spacing: AppSpacing.related,
                    runSpacing: AppSpacing.tight,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      primaryAction,
                      ?secondaryAction,
                      refreshButton,
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildPendingUploadCard() {
    final outcome = _syncOutcome;
    final changedCount = outcome?.changedFiles.length ?? 0;
    final localSide = outcome?.local;
    final remoteSide = outcome?.remote;
    final head = _slot?.currentSnapshot;

    final localParts = <String>[
      if (localSide?.mapName != null) localSide!.mapName!,
      if (localSide?.wave != null) '波次 ${localSide!.wave}',
      if (localSide?.savedAt != null) timeSince(localSide!.savedAt!.toLocal()),
    ];
    final remoteParts = <String>[
      if ((remoteSide?.revision ?? head?.revision) != null)
        '第 ${remoteSide?.revision ?? head?.revision} 版',
      if ((remoteSide?.createdAt ?? head?.createdAt) != null)
        timeSince((remoteSide?.createdAt ?? head?.createdAt)!.toLocal()),
    ];
    final subtitleParts = <String>[
      if (localParts.isNotEmpty) '本机最新：${localParts.join(' · ')}',
      if (remoteParts.isNotEmpty) '云端停留：${remoteParts.join(' · ')}',
    ];

    return _buildSimpleStatusCard(
      local: _resolveLocalContext(),
      icon: Icons.cloud_upload_outlined,
      badgeLabel: '待上传',
      badgeTone: CuBadgeTone.accent,
      title: changedCount > 0 ? '本机有 $changedCount 处新进度待上传' : '本机有新进度待上传',
      subtitle: subtitleParts.isEmpty
          ? '本机存档已更新，上传即可同步到云端'
          : subtitleParts.join(' · '),
      highlightBorder: true,
      primaryAction: CuButton(
        kind: CuButtonKind.solid,
        icon: Icons.cloud_upload_outlined,
        label: '上传到云端',
        enabled: _canOperate,
        onTap: _canOperate ? () => _upload() : null,
      ),
    );
  }

  Widget _buildPendingDownloadCard() {
    final outcome = _syncOutcome;
    final remoteSide = outcome?.remote;
    final head = _slot?.currentSnapshot;
    final rev = remoteSide?.revision ?? head?.revision;
    final device = remoteSide?.deviceName ?? head?.deviceId;
    final time = remoteSide?.createdAt ?? head?.createdAt;

    final titleParts = <String>[
      if (rev != null) '第 $rev 版',
      if (device != null && device.isNotEmpty) '来自 $device',
    ];
    final subtitleParts = <String>[
      if (remoteSide?.mapName != null) remoteSide!.mapName!,
      if (remoteSide?.wave != null) '波次 ${remoteSide!.wave}',
      if (time != null) timeSince(time.toLocal()),
      '下载前会自动留一份本机自备份',
    ];

    return _buildSimpleStatusCard(
      local: _resolveLocalContext(),
      icon: Icons.cloud_download_outlined,
      badgeLabel: '云端有更新',
      badgeTone: CuBadgeTone.note,
      title: titleParts.isEmpty
          ? '云端有更新进度'
          : '云端有更新进度（${titleParts.join(' · ')}）',
      subtitle: subtitleParts.join(' · '),
      highlightBorder: true,
      primaryAction: CuButton(
        kind: CuButtonKind.solid,
        icon: Icons.cloud_download_outlined,
        label: '下载覆盖本机',
        enabled: _canOperate && head != null,
        onTap: (_canOperate && head != null) ? () => _restore(head) : null,
      ),
      secondaryAction: CuButton(
        kind: CuButtonKind.plain,
        label: '用本机覆盖云端',
        enabled: _canOperate,
        onTap: _canOperate
            ? () => _upload(confirmCurrentSnapshotId: head?.id)
            : null,
      ),
    );
  }

  /// 冲突态：左右对比卡（窄屏自动上下堆叠防溢出）
  Widget _buildConflictCompareCard() {
    final outcome = _syncOutcome;
    final localSide = outcome?.local;
    final remoteSide = outcome?.remote;
    final head = _slot?.currentSnapshot;
    final changedCount = outcome?.changedFiles.length ?? 0;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.group,
        children: [
          const CuNotice(
            tone: CuNoticeTone.warning,
            title: '本机与云端均有新进度（存在冲突）',
            text: '自动同步已暂停，不会覆盖你的数据；覆盖前会自动留一份本机自备份',
          ),
          _buildSideComparePair(
            localBadge: changedCount > 0 ? '$changedCount 个文件变动' : '本机有改动',
            localSide: localSide,
            remoteBadge:
                '第 ${remoteSide?.revision ?? head?.revision ?? '?'} 版',
            remoteSide: remoteSide,
            head: head,
            localAction: CuButton(
              kind: CuButtonKind.plain,
              icon: Icons.cloud_upload_outlined,
              label: '保留本机',
              expanded: true,
              enabled: _canOperate,
              onTap: _canOperate
                  ? () => _upload(confirmCurrentSnapshotId: head?.id)
                  : null,
            ),
            remoteAction: CuButton(
              kind: CuButtonKind.plain,
              icon: Icons.cloud_download_outlined,
              label: '采用云端',
              expanded: true,
              enabled: _canOperate && head != null,
              onTap: (_canOperate && head != null)
                  ? () => _restore(head)
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  /// 仅关联未同步态：引导选首次同步方向
  Widget _buildBoundUnsyncedCard(_LocalCloudContext local) {
    final outcome = _syncOutcome;
    final slot = _slot;
    final head = slot?.currentSnapshot;
    final slotLabel = slot != null ? _shortSlotLabel(slot) : '云端存档';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.group,
        children: [
          CuNotice(
            tone: CuNoticeTone.info,
            title: '已关联云端「$slotLabel」，请选择首次同步方向',
            text: '选定方向后将建立同步基线；覆盖本机前会自动留一份本机自备份',
            action: !local.isDefaultProfile
                ? CuButton(
                    kind: CuButtonKind.quiet,
                    icon: Icons.link_off_rounded,
                    label: '取消关联',
                    enabled: _busy == null,
                    onTap: _busy == null ? () => unawaited(_unbind()) : null,
                  )
                : null,
          ),
          _buildSideComparePair(
            localBadge: '本机',
            localSide: outcome?.local,
            remoteBadge:
                '第 ${outcome?.remote?.revision ?? head?.revision ?? '?'} 版',
            remoteSide: outcome?.remote,
            head: head,
            localAction: CuButton(
              kind: CuButtonKind.plain,
              icon: Icons.cloud_upload_outlined,
              label: '上传本机',
              expanded: true,
              enabled: _canOperate,
              onTap: _canOperate ? () => _upload() : null,
            ),
            remoteAction: CuButton(
              kind: CuButtonKind.solid,
              icon: Icons.cloud_download_outlined,
              label: '下载云端',
              expanded: true,
              enabled: _canOperate && head != null,
              onTap: (_canOperate && head != null)
                  ? () => _restore(head)
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  /// 左右对比卡布局（宽屏并排，窄屏自动上下堆叠）
  Widget _buildSideComparePair({
    required String localBadge,
    required CloudSyncSide? localSide,
    required String remoteBadge,
    required CloudSyncSide? remoteSide,
    required CloudSaveSnapshot? head,
    required Widget localAction,
    required Widget remoteAction,
  }) {
    final localMap = localSide?.mapName != null
        ? '${localSide!.mapName}${localSide.wave != null ? ' · 波次 ${localSide.wave}' : ''}'
        : '暂无地图记录';
    final localTime = localSide?.savedAt != null
        ? timeSince(localSide!.savedAt!.toLocal())
        : '未知';
    final localSize = localSide != null
        ? '${formatBytes(localSide.totalBytes)} · ${localSide.fileCount} 份文件'
        : '未知';

    final remoteMap = remoteSide?.mapName != null
        ? '${remoteSide!.mapName}${remoteSide.wave != null ? ' · 波次 ${remoteSide.wave}' : ''}'
        : '暂无地图记录';
    final remoteTime = (remoteSide?.createdAt ?? head?.createdAt) != null
        ? timeSince((remoteSide?.createdAt ?? head?.createdAt)!.toLocal())
        : '未知';
    final remoteDevice = remoteSide?.deviceName ?? head?.deviceId ?? '未知设备';
    final remoteBytes = (remoteSide?.totalBytes ?? 0) > 0
        ? remoteSide!.totalBytes
        : (head?.size ?? 0);

    final leftCard = _buildCompareSideCard(
      icon: Icons.computer_rounded,
      title: '本机存档',
      badge: localBadge,
      badgeTone: CuBadgeTone.accent,
      rows: [
        ('最近地图', localMap),
        ('保存时间', localTime),
        ('数据大小', localSize),
      ],
      action: localAction,
    );

    final rightCard = _buildCompareSideCard(
      icon: Icons.cloud_outlined,
      title: '云端存档',
      badge: remoteBadge,
      badgeTone: CuBadgeTone.note,
      rows: [
        ('最近地图', remoteMap),
        ('上传来源', '$remoteDevice · $remoteTime'),
        ('数据大小', remoteBytes > 0 ? formatBytes(remoteBytes) : '未知'),
      ],
      action: remoteAction,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (_isCompactWidth(context, constraints.maxWidth, threshold: 540)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.group,
            children: [leftCard, rightCard],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.group,
          children: [
            Expanded(child: leftCard),
            Expanded(child: rightCard),
          ],
        );
      },
    );
  }

  Widget _buildCompareSideCard({
    required IconData icon,
    required String title,
    required String badge,
    required CuBadgeTone badgeTone,
    required List<(String, String)> rows,
    required Widget action,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.group),
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.related,
        children: [
          Row(
            spacing: AppSpacing.related,
            children: [
              Icon(icon, size: AppIconSize.item, color: colors.interactive),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.itemPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              CuBadge(label: badge, tone: badgeTone),
            ],
          ),
          for (final (k, v) in rows)
            Row(
              spacing: AppSpacing.related,
              children: [
                Text(
                  k,
                  style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
                ),
                Expanded(
                  child: Text(
                    v,
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.itemPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          const SizedBox(height: AppSpacing.tight),
          action,
        ],
      ),
    );
  }

  /// 未关联引导态：新建 vs 关联二选一（默认存档不走槽位绑定）
  Widget _buildNoSlotGuideCard(_LocalCloudContext local) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    Widget optionBox({
      required IconData icon,
      required Color iconColor,
      required Color borderColor,
      required String title,
      required String description,
      required Widget button,
    }) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.section),
        decoration: BoxDecoration(
          color: colors.lowBackgroundOnCard,
          borderRadius: AppRadius.itemShape,
          border: Border.all(
            color: borderColor,
            width: AppBorderWidth.hairline,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.related,
          children: [
            Row(
              spacing: AppSpacing.related,
              children: [
                Icon(icon, color: iconColor, size: AppIconSize.item),
                Expanded(
                  child: Text(
                    title,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.itemPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            Text(
              description,
              style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
            ),
            button,
          ],
        ),
      );
    }

    final createBox = optionBox(
      icon: Icons.cloud_upload_outlined,
      iconColor: colors.interactive,
      borderColor: colors.interactiveLow.withAlpha(110),
      title: '新建云端存档',
      description: '把这台电脑上的当前存档上传为一份新的云端存档，后续自动同步',
      button: CuButton(
        kind: CuButtonKind.solid,
        icon: Icons.cloud_upload_outlined,
        label: '立即新建并上传',
        expanded: true,
        enabled: _canOperate,
        onTap: _canOperate ? () => _upload() : null,
      ),
    );

    if (local.isDefaultProfile) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
        child: createBox,
      );
    }

    final bindBox = optionBox(
      icon: Icons.link_rounded,
      iconColor: colors.itemSecondary,
      borderColor: colors.border,
      title: '关联已有云端存档',
      description: '换了新电脑或重装后，直接把云端已有的一份存档接到这个版本上',
      button: CuButton(
        kind: CuButtonKind.plain,
        icon: Icons.folder_shared_outlined,
        label: '选择云端存档…',
        expanded: true,
        enabled: _busy == null && _isLoggedIn,
        onTap: (_busy == null && _isLoggedIn)
            ? () => unawaited(_showBindWizardDialog())
            : null,
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (_isCompactWidth(context, constraints.maxWidth, threshold: 540)) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.group,
              children: [createBox, bindBox],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.group,
            children: [
              Expanded(child: createBox),
              Expanded(child: bindBox),
            ],
          );
        },
      ),
    );
  }

  /// 归属锁定态
  Widget _buildLockedCard(_LocalCloudContext local) {
    return _buildSimpleStatusCard(
      local: local,
      icon: Icons.lock_outline_rounded,
      badgeLabel: '归属锁定',
      badgeTone: CuBadgeTone.warning,
      title: '此数据目录当前归属账号 ${local.lockedOwner ?? '其他账号'}',
      subtitle: '本地仍可正常游玩；接管归属后即可用当前账号同步，不会删除对方云端数据',
      primaryAction: CuButton(
        kind: CuButtonKind.solid,
        icon: Icons.swap_horiz_rounded,
        label: '接管归属到当前账号',
        enabled: _busy == null && _isLoggedIn,
        onTap: (_busy == null && _isLoggedIn)
            ? () => unawaited(_takeover())
            : null,
      ),
    );
  }

  /// 绑定失效态（404 / 403）
  Widget _buildStaleCard(_LocalCloudContext local) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.section),
        decoration: BoxDecoration(
          color: colors.lowBackgroundOnCard,
          borderRadius: AppRadius.itemShape,
          border: Border.all(
            color: colors.error.withAlpha(110),
            width: AppBorderWidth.hairline,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.group,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.group,
              children: [
                Icon(
                  Icons.link_off_rounded,
                  color: colors.error,
                  size: AppIconSize.item,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.tight,
                    children: [
                      Wrap(
                        spacing: AppSpacing.related,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '关联的云端存档已不存在',
                            style: textTheme.titleSmall?.copyWith(
                              color: colors.itemPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const CuBadge(
                            label: '关联失效',
                            tone: CuBadgeTone.danger,
                          ),
                        ],
                      ),
                      Text(
                        '云端槽位可能已被删除或无权访问；可重新新建一份云端存档，或改绑其他槽位',
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.itemSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: AppSpacing.related,
              runSpacing: AppSpacing.tight,
              children: [
                CuButton(
                  kind: CuButtonKind.solid,
                  icon: Icons.cloud_upload_outlined,
                  label: '重新新建并上传',
                  enabled: _busy == null && _isLoggedIn,
                  onTap: (_busy == null && _isLoggedIn)
                      ? () => unawaited(_recreateFromStale())
                      : null,
                ),
                if (!local.isDefaultProfile)
                  CuButton(
                    kind: CuButtonKind.plain,
                    icon: Icons.folder_shared_outlined,
                    label: '关联其他云端存档…',
                    enabled: _busy == null && _isLoggedIn,
                    onTap: (_busy == null && _isLoggedIn)
                        ? () => unawaited(_showBindWizardDialog())
                        : null,
                  ),
                CuButton(
                  kind: CuButtonKind.quiet,
                  icon: Icons.link_off_rounded,
                  label: '解除失效关联',
                  enabled: _busy == null,
                  onTap: _busy == null
                      ? () async {
                          if (local.isDefaultProfile) {
                            await CloudSaveService.discardProfileBinding(
                              'default',
                            );
                            await _reload();
                          } else {
                            await _unbind();
                          }
                        }
                      : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 云端配额与本次上传预算条：沿用启动设置内存条的 [CuPercentBar] 色阶与双侧读数
  Widget? _buildQuotaMeter() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final estimate = _estimate;
    final quota = _quota;
    final used = quota?.usedBytes;
    final limit = quota?.limitBytes;
    final remaining = (used == null || limit == null) ? null : limit - used;

    if (estimate == null && remaining == null) return null;

    final secondaryStyle = textTheme.bodySmall?.copyWith(
      color: colors.itemSecondary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final estimateText = estimate == null
        ? (remaining == null ? '' : '云端还剩 ${formatBytes(remaining)}')
        : '本次约 ${formatBytes(estimate.bytes)}（${estimate.fileCount} 份'
              '${estimate.modCount == 0 ? '' : ' · ${estimate.modCount} 模组'}）';

    // 有完整配额上限时画双段占比条，仅有本地预算时退化为单行摘要
    if (used == null || limit == null || limit <= 0) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.related),
        child: Text(estimateText, style: secondaryStyle),
      );
    }

    final estBytes = (estimate?.bytes ?? 0).toDouble();
    final usedValue = used.toDouble();
    final limitValue = limit.toDouble();
    final scale = usedValue + estBytes > limitValue
        ? usedValue + estBytes
        : limitValue;
    final usedPercent = (usedValue / limitValue * 100).clamp(0.0, 100.0);
    final leftText =
        '云端已用 ${formatBytes(used)} / ${formatBytes(limit)}'
        '（${usedPercent.toStringAsFixed(1)}%）';
    final tooBig =
        estimate != null && remaining != null && estimate.bytes > remaining;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.related),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.tight,
        children: [
          CuPercentBar(
            key: VersionCloudSaveContent.quotaBarTrackKey,
            total: scale,
            height: 10,
            trackColor: colors.lowBackgroundOnCard,
            baseColor: colors.interactive,
            segments: [
              CuPercentBarSegment(
                value: usedValue,
                label: '云端已用',
                key: VersionCloudSaveContent.quotaUsedFillKey,
              ),
              if (estBytes > 0)
                CuPercentBarSegment(
                  value: estBytes,
                  label: '本次约传',
                  key: VersionCloudSaveContent.quotaEstimateFillKey,
                ),
            ],
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = _isCompactWidth(
                context,
                constraints.maxWidth,
                threshold: 520,
              );
              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.inline,
                  children: [
                    Text(leftText, style: secondaryStyle),
                    if (estimateText.isNotEmpty)
                      Text(estimateText, style: secondaryStyle),
                  ],
                );
              }
              return Row(
                spacing: AppSpacing.related,
                children: [
                  Expanded(child: Text(leftText, style: secondaryStyle)),
                  if (estimateText.isNotEmpty)
                    Text(estimateText, style: secondaryStyle),
                ],
              );
            },
          ),
          if (tooBig)
            Text(
              '按未压缩估算超出剩余 ${formatBytes(remaining)}；上传前会自动清理最旧未固定快照',
              style: textTheme.bodySmall?.copyWith(color: colors.error),
            ),
        ],
      ),
    );
  }

  /// 轻量关联信息条：替代晦涩的「槽位管理」，站在此页直接更换关联或解绑
  Widget _buildAssociationBar(_LocalCloudContext local) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final slot = _slot;
    final label = slot != null
        ? '已关联云端存档「${_shortSlotLabel(slot)}」'
        : '当前关联已失效';

    final actions = Wrap(
      spacing: AppSpacing.related,
      runSpacing: AppSpacing.tight,
      children: [
        CuButton(
          kind: CuButtonKind.quiet,
          icon: Icons.swap_horiz_rounded,
          label: '更换关联',
          enabled: _busy == null && _isLoggedIn,
          onTap: (_busy == null && _isLoggedIn)
              ? () => unawaited(_showBindWizardDialog())
              : null,
        ),
        if (_busy == null)
          CuInlineConfirm(
            hint: '只删本机绑定，云端槽位与本机存档都不动；之后可重新关联',
            confirmLabel: '确认解绑',
            onConfirm: () => unawaited(_unbind()),
            child: CuButton(
              kind: CuButtonKind.quiet,
              icon: Icons.link_off_rounded,
              label: '解绑',
              onTap: () {},
            ),
          )
        else
          const CuButton(
            kind: CuButtonKind.quiet,
            icon: Icons.link_off_rounded,
            label: '解绑',
            enabled: false,
          ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.tight),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final info = Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.related,
            children: [
              Icon(
                Icons.link_rounded,
                size: AppIconSize.inline,
                color: colors.itemHint,
              ),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.itemSecondary,
                  ),
                ),
              ),
            ],
          );
          if (_isCompactWidth(context, constraints.maxWidth, threshold: 500)) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.tight,
              children: [info, actions],
            );
          }
          return Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(child: info),
              actions,
            ],
          );
        },
      ),
    );
  }

  /// 卡片 2：历史版本与回档（云端历史 + 本机自备份同卡 CuSegment 切换）
  Widget _buildHistoryCard(_LocalCloudContext local) {
    final canFillGap =
        _busy == null &&
        _isLoggedIn &&
        !_loading &&
        _slot?.currentSnapshot != null;
    final backups = local.backups;

    final fillGapButton = CuButton(
      kind: CuButtonKind.plain,
      icon: Icons.extension_outlined,
      label: '补全缺失模组',
      enabled: canFillGap,
      onTap: canFillGap ? () => unawaited(_fillLocalGap()) : null,
    );

    final headerRow = LayoutBuilder(
      builder: (context, constraints) {
        final narrow = _isCompactWidth(
          context,
          constraints.maxWidth,
          threshold: 540,
        );
        final segment = SizedBox(
          width: narrow ? 240 : 272,
          child: CuSegment(
            options: [
              '云端历史 (${_snapshots.length})',
              '本机自备份 (${local.backupCount})',
            ],
            value: _historyTab,
            onChanged: (index) => setState(() => _historyTab = index),
          ),
        );
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.tight),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.group,
            runSpacing: AppSpacing.related,
            children: [
              segment,
              if (_historyTab == 0 && _snapshots.isNotEmpty) fillGapButton,
            ],
          ),
        );
      },
    );

    final Widget body;
    if (_historyTab == 0) {
      if (_loading && _snapshots.isEmpty) {
        body = Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.section),
          child: _buildCloudLoadingBox(message: '正在读取云端历史…'),
        );
      } else if (_snapshots.isEmpty) {
        body = Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.group),
          child: CuEmptyState(
            icon: Icons.cloud_queue_outlined,
            title: _slot == null ? '还没有云端存档' : '这个槽位还没有历史版本',
            message: _slot == null
                ? '在上方上传一次存档后，历史版本会按时间显示在这里'
                : '上传一次存档后，历史版本会按时间顺序显示在这里',
          ),
        );
      } else {
        body = LayoutBuilder(
          builder: (context, constraints) => _buildSnapshotList(
            narrow: _isCompactWidth(
              context,
              constraints.maxWidth,
              threshold: 540,
            ),
          ),
        );
      }
    } else {
      if (backups.isEmpty) {
        body = const Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.group),
          child: CuEmptyState(
            icon: Icons.history_rounded,
            title: '还没有本机自备份',
            message: '每次从云端下载覆盖本机前，都会自动留一份自备份在这里（最多保留 5 份）',
          ),
        );
      } else {
        body = LayoutBuilder(
          builder: (context, constraints) {
            final narrow = _isCompactWidth(
              context,
              constraints.maxWidth,
              threshold: 540,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < backups.length; i++)
                  _BackupRow(
                    backup: backups[i],
                    narrow: narrow,
                    showDivider: i < backups.length - 1,
                    onRestore: _busy == null
                        ? () => _restoreBackupFile(backups[i])
                        : null,
                  ),
              ],
            );
          },
        );
      }
    }

    return VersionSettingCard(
      enterKey: 'cloud-history',
      order: 2,
      animate: widget.animate,
      enterEpoch: widget.enterEpoch,
      title: '历史版本与回档',
      subtitle: '回档覆盖本机前都会自动留一份本机自备份，出问题随时能退回',
      dividerAfter: const {0},
      children: [headerRow, body],
    );
  }

  Widget _buildSnapshotList({required bool narrow}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _snapshots.length; i++)
          _SnapshotRow(
            snapshot: _snapshots[i],
            isHead: _snapshots[i].id == _slot?.currentSnapshotId,
            narrow: narrow,
            showDivider: i < _snapshots.length - 1,
            onRestore: _busy == null ? () => _restore(_snapshots[i]) : null,
            onDelete: _busy == null
                ? () => unawaited(_deleteSnapshot(_snapshots[i]))
                : null,
            onDeleteNarrow: _busy == null
                ? () => _confirmDeleteSnapshotNarrow(_snapshots[i])
                : null,
            onTogglePin: _busy == null
                ? () => unawaited(_togglePin(_snapshots[i]))
                : null,
          ),
      ],
    );
  }

  /// 卡片 3（底部轻量折叠区）：数据目录、删除云端存档与同步规则说明
  Widget _buildMoreCard(_LocalCloudContext local) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final slot = _slot;
    final isSteam = _version.steam;

    return VersionSettingCard(
      enterKey: 'cloud-more',
      order: 3,
      animate: widget.animate,
      enterEpoch: widget.enterEpoch,
      title: '更多与高级选项',
      subtitle: '查看数据目录、删除云端存档或阅读保留规则',
      children: [
        CuPressable(
          borderRadius: AppRadius.itemShape,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.tight,
            vertical: AppSpacing.related,
          ),
          onTap: () => setState(() => _moreExpanded = !_moreExpanded),
          child: Row(
            spacing: AppSpacing.related,
            children: [
              Icon(
                Icons.tune_rounded,
                size: AppIconSize.inline + 2,
                color: colors.itemSecondary,
              ),
              Expanded(
                child: Text(
                  _moreExpanded ? '收起高级选项与规则说明' : '展开数据目录、删除槽位与规则说明',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.itemPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              AnimatedRotation(
                turns: _moreExpanded ? 0.5 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: Icon(
                  Icons.expand_more_rounded,
                  size: AppIconSize.item,
                  color: colors.itemHint,
                ),
              ),
            ],
          ),
        ),
        CuExpand(
          expanded: _moreExpanded,
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.related),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = _isCompactWidth(
                  context,
                  constraints.maxWidth,
                  threshold: 540,
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.group,
                  children: [
                    VersionSettingRow(
                      title: '数据目录',
                      description: _version.dataPath,
                      stacked: compact,
                      narrow: compact,
                      control: slot != null
                          ? CuButton(
                              kind: CuButtonKind.plain,
                              danger: true,
                              icon: Icons.delete_forever_outlined,
                              label: '删除云端存档',
                              enabled: _busy == null,
                              onTap: _busy == null ? _deleteSlot : null,
                            )
                          : const SizedBox.shrink(),
                    ),
                    if (isSteam)
                      const CuNotice(
                        tone: CuNoticeTone.warning,
                        title: 'Steam 云同步提醒',
                        text: CloudNotes.steamCloudHint,
                      ),
                    _buildRuleItem(
                      Icons.history_rounded,
                      CloudNotes.retentionHint,
                    ),
                    _buildRuleItem(
                      Icons.shield_outlined,
                      CloudNotes.overwriteBackupHint,
                    ),
                    _buildRuleItem(
                      Icons.sports_esports_outlined,
                      CloudNotes.gameRunningHint,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRuleItem(IconData icon, String text) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.related,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.inline),
          child: Icon(icon, size: AppIconSize.inline, color: colors.itemHint),
        ),
        Expanded(
          child: Text(
            text,
            style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
          ),
        ),
      ],
    );
  }

  /// 卡片 4（仅 debug）：模拟存档变动、自动同步与制造冲突
  Widget _buildDebugCard() {
    final version = _version;
    return VersionSettingCard(
      enterKey: 'cloud-debug',
      order: 4,
      animate: widget.animate,
      enterEpoch: widget.enterEpoch,
      title: '调试工具',
      subtitle: '仅 debug 模式可见；模拟上传、启动前拉取与冲突，请勿在游戏运行时点击',
      children: [
        _buildRow(
          title: '同步调试动作',
          description: '向数据目录写入假存档或手动触发同步检查',
          controlKind: 'group',
          control: Wrap(
            spacing: AppSpacing.related,
            runSpacing: AppSpacing.tight,
            children: [
              CuButton(
                kind: CuButtonKind.plain,
                icon: Icons.science_outlined,
                label: '伪造假存档',
                enabled: _busy == null,
                onTap: _busy == null
                    ? () {
                        _writeDebugSave(version.dataPath);
                        addNotice(
                          icon: Icons.check,
                          title: '已写入假存档',
                          content: 'saves/copper-debug.msav',
                        );
                        unawaited(_reload());
                      }
                    : null,
              ),
              CuButton(
                kind: CuButtonKind.plain,
                icon: Icons.cloud_download_outlined,
                label: '启动前检查',
                enabled: _busy == null,
                onTap: _busy == null
                    ? () async {
                        await CloudAutoSync.beforeLaunch(version);
                        await _reload();
                      }
                    : null,
              ),
              CuButton(
                kind: CuButtonKind.plain,
                icon: Icons.cloud_upload_outlined,
                label: '退出后上传',
                enabled: _busy == null,
                onTap: _busy == null
                    ? () async {
                        await CloudAutoSync.afterGameExit(version);
                        await _reload();
                      }
                    : null,
              ),
              CuButton(
                kind: CuButtonKind.plain,
                icon: Icons.link_off,
                label: '清同步记录',
                enabled: _busy == null,
                onTap: _busy == null
                    ? () {
                        final file = File(CloudSaveService.bindingPath);
                        if (file.existsSync()) file.deleteSync();
                        addNotice(
                          icon: Icons.check,
                          title: '已清掉本机同步记录',
                          content: '再改一次本机存档，就会出现「两边都改过」的冲突',
                        );
                        unawaited(_reload());
                      }
                    : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

enum _WorkbenchStatus {
  upToDate,
  pendingUpload,
  pendingDownload,
  conflicted,
  boundUnsynced,
  noSlot,
  locked,
  stale,
}

class _LocalCloudContext {
  const _LocalCloudContext({
    required this.isDefaultProfile,
    required this.lockedOwner,
    required this.locked,
    required this.staleBound,
    required this.boundWithoutBaseline,
    required this.sharedOthers,
    required this.dormantIsolatedSlot,
    required this.backups,
    required this.backupCount,
  });

  final bool isDefaultProfile;
  final String? lockedOwner;
  final bool locked;
  final bool staleBound;
  final bool boundWithoutBaseline;
  final int sharedOthers;
  final CloudSyncState? dormantIsolatedSlot;
  final List<CloudBackupFile> backups;
  final int backupCount;
}

enum _BindSyncDirection { download, upload, later }

class _BindWizardResult {
  const _BindWizardResult({
    required this.slot,
    required this.adoptCloudTag,
    required this.direction,
  });

  final CloudSaveSlot slot;
  final bool adoptCloudTag;
  final _BindSyncDirection direction;
}

class _BindWizardController extends ChangeNotifier {
  _BindWizardController({
    required List<CloudSaveSlot>? initialSlots,
    required this.version,
    required this.loadSlots,
  }) {
    if (initialSlots != null) {
      _setSlots(initialSlots);
    } else {
      unawaited(reload());
    }
  }

  final Mindustry version;
  final Future<List<CloudSaveSlot>> Function() loadSlots;

  List<CloudSaveSlot> slots = const [];
  CloudSaveSlot? selectedSlot;
  int tagChoice = 0; // 0 = 跟随云端改名，1 = 同步为本机名
  bool loading = false;
  String? error;

  void _setSlots(List<CloudSaveSlot> raw) {
    slots = raw
        .where((s) => !CloudSaveService.isDefaultSlotName(s.name))
        .toList();
    if (slots.isNotEmpty &&
        (selectedSlot == null ||
            !slots.any((s) => s.id == selectedSlot!.id))) {
      selectedSlot = slots.first;
    }
  }

  Future<void> reload() async {
    if (loading) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final raw = await loadSlots();
      _setSlots(raw);
    } on Object catch (e) {
      error = removeNewlines('$e');
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  void selectSlot(CloudSaveSlot slot) {
    selectedSlot = slot;
    tagChoice = 0;
    notifyListeners();
  }

  void setTagChoice(int value) {
    tagChoice = value;
    notifyListeners();
  }
}

class _BindWizardBody extends StatelessWidget {
  const _BindWizardBody({required this.controller, required this.version});

  final _BindWizardController controller;
  final Mindustry version;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (controller.loading && controller.slots.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.section),
            child: CuLoadingState(message: '正在读取账号下的云端存档…'),
          );
        }
        if (controller.error != null && controller.slots.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.group),
            child: CuNotice(
              tone: CuNoticeTone.danger,
              title: '读取云端存档失败',
              text: controller.error!,
              action: CuButton(
                kind: CuButtonKind.quiet,
                icon: Icons.refresh_rounded,
                label: '重试',
                onTap: () => unawaited(controller.reload()),
              ),
            ),
          );
        }
        if (controller.slots.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.group),
            child: CuEmptyState(
              icon: Icons.cloud_off_outlined,
              title: '没有可关联的云端存档',
              message: '账号下还没有独立云端槽位；可直接点击「立即新建并上传」创建第一份',
            ),
          );
        }

        final selected = controller.selectedSlot;
        final selectedCloudTag = selected == null
            ? ''
            : (CloudSaveService.boundTagOfSlotName(selected.name) ??
                  CloudSaveService.releaseFromSlotName(selected.name));
        final showTagDiff =
            selected != null &&
            selectedCloudTag.isNotEmpty &&
            selectedCloudTag.trim() != version.tag.trim();

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.related,
          children: [
            for (final slot in controller.slots)
              _buildSlotOption(context, slot, selected?.id == slot.id),
            if (showTagDiff)
              Container(
                padding: const EdgeInsets.all(AppSpacing.group),
                decoration: BoxDecoration(
                  color: colors.lowBackgroundOnCard,
                  borderRadius: AppRadius.itemShape,
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.related,
                  children: [
                    Text(
                      '名称不同：本机「${version.tag}」vs 云端「$selectedCloudTag」',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.itemPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    CuSegment(
                      options: const ['跟随云端改名（推荐）', '同步为本机名（改云端）'],
                      value: controller.tagChoice,
                      onChanged: controller.setTagChoice,
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildSlotOption(
    BuildContext context,
    CloudSaveSlot slot,
    bool selected,
  ) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final tag =
        CloudSaveService.boundTagOfSlotName(slot.name) ??
        CloudSaveService.releaseFromSlotName(slot.name);
    final release = CloudSaveService.releaseFromSlotName(slot.name);
    final head = slot.currentSnapshot;
    final boundProfile = CloudSaveService.profileIdBoundToSlot(slot.id);
    final boundVersion = boundProfile == null
        ? null
        : CloudSaveService.versionOfProfile(boundProfile);
    final currentProfile = CloudSaveService.profileIdOf(version);

    final String statusLabel;
    final CuBadgeTone statusTone;
    if (boundProfile == currentProfile) {
      statusLabel = '当前已关联';
      statusTone = CuBadgeTone.accent;
    } else if (boundVersion != null) {
      statusLabel = '已关联「${boundVersion.tag}」';
      statusTone = CuBadgeTone.warning;
    } else if (boundProfile != null) {
      statusLabel = '已关联其他目录';
      statusTone = CuBadgeTone.warning;
    } else {
      statusLabel = '未关联本机';
      statusTone = CuBadgeTone.success;
    }

    final metaParts = <String>[
      if (head?.revision != null) '第 ${head!.revision} 版',
      if (head?.createdAt != null) timeSince(head!.createdAt!.toLocal()),
      if (head?.size != null) formatBytes(head!.size!),
      if (head?.deviceId != null && head!.deviceId!.isNotEmpty) head.deviceId!,
    ];

    return CuPressable(
      borderRadius: AppRadius.itemShape,
      onTap: () => controller.selectSlot(slot),
      decoration: BoxDecoration(
        color: selected
            ? colors.selectedBackground
            : colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: selected ? colors.interactive : colors.border,
          width: selected ? 1.5 : AppBorderWidth.hairline,
        ),
      ),
      padding: const EdgeInsets.all(AppSpacing.group),
      child: Row(
        spacing: AppSpacing.group,
        children: [
          Icon(
            selected
                ? Icons.radio_button_checked_rounded
                : Icons.radio_button_off_rounded,
            size: AppIconSize.item,
            color: selected ? colors.interactive : colors.itemHint,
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
                      tag.isNotEmpty ? tag : slot.name,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.itemPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (release.isNotEmpty)
                      CuBadge(
                        label: release != version.release
                            ? '$release · 版本不同'
                            : release,
                        tone: release != version.release
                            ? CuBadgeTone.warning
                            : CuBadgeTone.neutral,
                      ),
                    CuBadge(label: statusLabel, tone: statusTone),
                  ],
                ),
                if (metaParts.isNotEmpty)
                  Text(
                    metaParts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.itemHint,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BindWizardFooter extends StatelessWidget {
  const _BindWizardFooter({required this.controller, required this.onPick});

  final _BindWizardController controller;
  final void Function(_BindSyncDirection direction) onPick;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final slot = controller.selectedSlot;
        final hasSelected = slot != null;
        final canDownload = hasSelected && slot.currentSnapshot != null;
        return Wrap(
          alignment: WrapAlignment.end,
          spacing: AppSpacing.related,
          runSpacing: AppSpacing.tight,
          children: [
            CuButton(
              kind: CuButtonKind.quiet,
              icon: Icons.schedule_rounded,
              label: '仅关联，稍后同步',
              enabled: hasSelected,
              onTap: hasSelected ? () => onPick(_BindSyncDirection.later) : null,
            ),
            CuButton(
              kind: CuButtonKind.plain,
              icon: Icons.cloud_upload_outlined,
              label: '关联并上传本机',
              enabled: hasSelected,
              onTap: hasSelected
                  ? () => onPick(_BindSyncDirection.upload)
                  : null,
            ),
            CuButton(
              kind: CuButtonKind.solid,
              icon: Icons.cloud_download_outlined,
              label: '关联并下载云端',
              enabled: canDownload,
              onTap: canDownload
                  ? () => onPick(_BindSyncDirection.download)
                  : null,
            ),
          ],
        );
      },
    );
  }
}

/// 一条云端快照行：图标 + 版本号与徽标 + 相对时间元信息 + 固定 / 回档 / 删除操作
class _SnapshotRow extends StatelessWidget {
  const _SnapshotRow({
    required this.snapshot,
    required this.isHead,
    required this.narrow,
    required this.showDivider,
    this.onRestore,
    this.onDelete,
    this.onDeleteNarrow,
    this.onTogglePin,
  });

  final CloudSaveSnapshot snapshot;
  final bool isHead;
  final bool narrow;
  final bool showDivider;
  final VoidCallback? onRestore;
  final VoidCallback? onDelete;
  final VoidCallback? onDeleteNarrow;
  final VoidCallback? onTogglePin;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final device = snapshot.deviceId;
    final save = snapshot.save;

    final meta = [
      if (snapshot.createdAt != null)
        timeSince(snapshot.createdAt!.toLocal()),
      if (save?.mapName != null)
        '${save!.mapName}${save.wave != null ? ' 波次 ${save.wave}' : ''}',
      if (snapshot.size != null) formatBytes(snapshot.size!),
      if (device != null && device.isNotEmpty) device,
    ].join(' · ');

    final leadingIcon = Container(
      width: AppIconSize.large,
      height: AppIconSize.large,
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: isHead ? colors.interactiveLow : colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: Icon(
        isHead ? Icons.cloud_done_outlined : Icons.history_rounded,
        size: AppIconSize.inline + 2,
        color: isHead ? colors.interactive : colors.itemHint,
      ),
    );

    final titleBadges = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.tight + 2,
      runSpacing: AppSpacing.tight,
      children: [
        Text(
          '第 ${snapshot.revision ?? '?'} 版',
          style: textTheme.bodyMedium?.copyWith(
            color: colors.itemPrimary,
            fontWeight: isHead ? FontWeight.w600 : FontWeight.w500,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        if (isHead) const CuBadge(label: '云端最新', tone: CuBadgeTone.accent),
        if (snapshot.pinned)
          const CuBadge(
            label: '已固定',
            tone: CuBadgeTone.note,
            icon: Icons.push_pin_rounded,
          ),
      ],
    );

    final metaWidget = meta.isEmpty
        ? null
        : Text(
            meta,
            maxLines: narrow ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              color: colors.itemHint,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          );

    final cardDecoration = BoxDecoration(
      color: isHead ? colors.selectedBackground : Colors.transparent,
      borderRadius: isHead ? AppRadius.itemShape : BorderRadius.zero,
      border: isHead
          ? Border.all(
              color: colors.interactiveLow.withAlpha(110),
              width: AppBorderWidth.hairline,
            )
          : (showDivider
                ? Border(
                    bottom: BorderSide(
                      color: colors.border,
                      width: AppBorderWidth.hairline,
                    ),
                  )
                : null),
    );

    final content = narrow
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.group,
                children: [
                  leadingIcon,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: AppSpacing.tight,
                      children: [titleBadges, ?metaWidget],
                    ),
                  ),
                  _buildNarrowMenuButton(),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  CuButton(
                    kind: CuButtonKind.plain,
                    icon: Icons.settings_backup_restore,
                    label: '回档',
                    enabled: onRestore != null,
                    onTap: onRestore,
                  ),
                ],
              ),
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            spacing: AppSpacing.group,
            children: [
              leadingIcon,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.tight,
                  children: [titleBadges, ?metaWidget],
                ),
              ),
              _buildDesktopActions(),
            ],
          );

    return Padding(
      padding: EdgeInsets.only(bottom: isHead && showDivider ? AppSpacing.tight : 0),
      child: DecoratedBox(
        decoration: cardDecoration,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isHead ? AppSpacing.group : AppSpacing.tight,
            vertical: AppSpacing.group,
          ),
          child: content,
        ),
      ),
    );
  }

  Widget _buildNarrowMenuButton() {
    return CuMenuButton(
      size: AppControlHeight.compact,
      enabled: onTogglePin != null || onDeleteNarrow != null,
      items: [
        if (onTogglePin != null)
          CuMenuItem(
            icon: snapshot.pinned ? Icons.push_pin : Icons.push_pin_outlined,
            label: snapshot.pinned ? '取消固定' : '固定快照',
            onSelected: onTogglePin!,
          ),
        if (onDeleteNarrow != null)
          CuMenuItem(
            icon: Icons.delete_outline,
            label: '删除快照',
            danger: true,
            onSelected: onDeleteNarrow!,
          ),
      ],
    );
  }

  Widget _buildDesktopActions() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.tight,
      children: [
        CuIconButton(
          icon: snapshot.pinned ? Icons.push_pin : Icons.push_pin_outlined,
          selected: snapshot.pinned,
          size: AppControlHeight.compact,
          iconSize: AppIconSize.inline + 2,
          hint: snapshot.pinned ? '取消固定' : '固定快照',
          enabled: onTogglePin != null,
          onTap: onTogglePin,
        ),
        CuButton(
          kind: CuButtonKind.plain,
          icon: Icons.settings_backup_restore,
          label: '回档',
          enabled: onRestore != null,
          onTap: onRestore,
        ),
        // 单份快照删除影响较小，桌面端走悬停 / 点击气泡二次确认
        if (onDelete == null)
          const CuIconButton(
            icon: Icons.delete_outline,
            size: AppControlHeight.compact,
            iconSize: AppIconSize.inline + 2,
            hint: '删除快照',
            enabled: false,
          )
        else
          CuInlineConfirm(
            hint: '只删云端这一份历史快照，本机存档与其它快照不动；删了不可恢复',
            confirmLabel: '确认删除',
            onConfirm: onDelete!,
            child: CuIconButton(
              icon: Icons.delete_outline,
              size: AppControlHeight.compact,
              iconSize: AppIconSize.inline + 2,
              onTap: () {},
            ),
          ),
      ],
    );
  }
}

/// 一条本机自备份行：相对时间 + 大小 + 回档按钮
class _BackupRow extends StatelessWidget {
  const _BackupRow({
    required this.backup,
    required this.narrow,
    required this.showDivider,
    this.onRestore,
  });

  final CloudBackupFile backup;
  final bool narrow;
  final bool showDivider;
  final VoidCallback? onRestore;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final created = backup.createdAt?.toLocal();
    final title = created != null ? '${timeSince(created)}的自备份' : backup.name;
    final meta = [
      if (created != null) created.format('yyyy-MM-dd HH:mm'),
      formatBytes(backup.bytes),
    ].join(' · ');

    return DecoratedBox(
      decoration: showDivider
          ? BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: colors.border,
                  width: AppBorderWidth.hairline,
                ),
              ),
            )
          : const BoxDecoration(),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.tight,
          vertical: AppSpacing.group,
        ),
        child: Row(
          spacing: AppSpacing.group,
          children: [
            Container(
              width: AppIconSize.large,
              height: AppIconSize.large,
              decoration: BoxDecoration(
                color: colors.lowBackgroundOnCard,
                borderRadius: AppRadius.itemShape,
                border: Border.all(
                  color: colors.border,
                  width: AppBorderWidth.hairline,
                ),
              ),
              child: Icon(
                Icons.inventory_2_outlined,
                size: AppIconSize.inline + 2,
                color: colors.itemSecondary,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.tight,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.itemPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.itemHint,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            CuButton(
              kind: CuButtonKind.plain,
              icon: Icons.settings_backup_restore,
              label: '回档',
              enabled: onRestore != null,
              onTap: onRestore,
            ),
          ],
        ),
      ),
    );
  }
}

/// 调试用：往数据目录写一份游戏可识别的假存档（zlib + MSAV + meta）
void _writeDebugSave(String dataPath) {
  final metaBytes = BytesBuilder();
  void u16(BytesBuilder builder, int value) =>
      builder.add([(value >> 8) & 0xFF, value & 0xFF]);
  void utf(BytesBuilder builder, String text) {
    final bytes = utf8.encode(text);
    u16(builder, bytes.length);
    builder.add(bytes);
  }

  final meta = {
    'mapname': '调试存档',
    'wave': '${DateTime.now().millisecondsSinceEpoch % 1000}',
    'build': '160',
    'saved': '${DateTime.now().millisecondsSinceEpoch}',
    'playtime': '7993185',
  };
  u16(metaBytes, meta.length);
  meta.forEach((key, value) {
    utf(metaBytes, key);
    utf(metaBytes, value);
  });

  final raw = BytesBuilder();
  void i32(BytesBuilder builder, int value) => builder.add([
    (value >> 24) & 0xFF,
    (value >> 16) & 0xFF,
    (value >> 8) & 0xFF,
    value & 0xFF,
  ]);
  raw.add(utf8.encode('MSAV'));
  i32(raw, 13);
  i32(raw, metaBytes.length);
  raw.add(metaBytes.takeBytes());

  final file = File(p.join(dataPath, 'saves', 'copper-debug.msav'))
    ..createSync(recursive: true);
  file.writeAsBytesSync(ZLibEncoder().encodeBytes(raw.takeBytes()));
}
