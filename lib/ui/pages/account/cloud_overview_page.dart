import 'dart:async';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_models.dart';
import 'package:copper_launcher/domain/account/account_manager.dart';
import 'package:copper_launcher/domain/cloud/cloud_save_service.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_error_text.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/cloud_pull_task.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_menu.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_percent_bar.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_setting_row.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/dialog/cloud_tag_conflict_dialog.dart';
import 'package:copper_launcher/ui/pages/overview/version_setting.dart';
import 'package:copper_launcher/ui/shell/app_navigation.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/format/time_since.dart';
import 'package:flutter/material.dart';

/// 账户抽屉里的「云存档总览」：账号云盘总控台
///
/// 按 360px~620px 窄抽屉设计：
/// - 顶部展示全局总开关与账号云盘配额
/// - 进页自动加载云端槽位列表，首行常驻「默认存档」
/// - 每个槽位用紧凑两行卡片明确展示本机关联关系，不再隐式绑到主页选中版本
class CloudOverviewPage extends StatefulWidget {
  const CloudOverviewPage({
    super.key,
    this.embeddedInDrawer = false,
    @visibleForTesting this.initialQuotaForTest,
    @visibleForTesting this.initialSlotsForTest,
  });

  /// 是否内嵌在左抽屉中：内嵌时不自带滚动容器与大外边距，由抽屉统一滚动
  final bool embeddedInDrawer;
  final CloudSaveQuota? initialQuotaForTest;
  final List<CloudSaveSlot>? initialSlotsForTest;

  @override
  State<CloudOverviewPage> createState() => _CloudOverviewPageState();
}

class _CloudOverviewPageState extends State<CloudOverviewPage> {
  CloudSaveQuota? _quota;
  List<CloudSaveSlot>? _cloudSlots;
  bool _loadingQuota = false;
  bool _loadingSlots = false;
  String? _slotsError;

  AccountManager get _accounts => AccountManager.instance;
  bool get _hasTestFixtures =>
      widget.initialQuotaForTest != null || widget.initialSlotsForTest != null;

  @override
  void initState() {
    super.initState();
    _quota = widget.initialQuotaForTest;
    _cloudSlots = widget.initialSlotsForTest;
    _accounts.snapshot.addListener(_onAccountChanged);
    if (!_hasTestFixtures) {
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_loadAll()));
    }
  }

  @override
  void dispose() {
    _accounts.snapshot.removeListener(_onAccountChanged);
    super.dispose();
  }

  void _onAccountChanged() {
    if (!mounted) return;
    if (_accounts.isLoggedIn) {
      unawaited(_loadAll());
      return;
    }
    setState(() {
      _quota = null;
      _cloudSlots = null;
      _slotsError = null;
    });
  }

  Future<void> _loadAll() async {
    await _accounts.ensureRestored();
    if (!mounted) return;
    if (!_accounts.isLoggedIn) {
      setState(() {
        _quota = null;
        _cloudSlots = null;
        _slotsError = null;
      });
      return;
    }
    await Future.wait([_loadQuota(), _loadSlots()]);
  }

  Future<void> _loadQuota() async {
    setState(() => _loadingQuota = true);
    try {
      final token = await _accounts.ensureAccessToken();
      if (token == null || !mounted) return;
      final quota = await CloudSaveService.quota(accessToken: token);
      if (mounted) setState(() => _quota = quota);
    } on Object {
      // 容量读取失败不影响槽位列表与开关操作
    } finally {
      if (mounted) setState(() => _loadingQuota = false);
    }
  }

  Future<void> _loadSlots() async {
    setState(() {
      _loadingSlots = true;
      _slotsError = null;
    });
    try {
      final token = await _accounts.ensureAccessToken();
      if (token == null) {
        if (mounted) {
          setState(() => _slotsError = '请先登录或检查网络连接');
        }
        return;
      }
      final slots = await CloudSaveService.allSlots(accessToken: token);
      if (!mounted) return;
      setState(() => _cloudSlots = slots);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _slotsError = describeMdtbbsError(error));
    } finally {
      if (mounted) setState(() => _loadingSlots = false);
    }
  }

  List<Mindustry> get _allLocalVersions => [
    for (final fold in config.versionOptions.versionFolds) ...fold.versions,
  ];

  Mindustry? _firstNonIsolatedVersion() {
    final selected = config.versionOptions.selectedVersion;
    if (selected != null && CloudSaveService.profileIdOf(selected) == 'default') {
      return selected;
    }
    for (final version in _allLocalVersions) {
      if (CloudSaveService.profileIdOf(version) == 'default') {
        return version;
      }
    }
    return null;
  }

  String? _boundProfileOfSlot(CloudSaveSlot slot) =>
      CloudSaveService.profileIdBoundToSlot(slot.id);

  Mindustry? _boundVersionOfSlot(CloudSaveSlot slot) {
    final profile = _boundProfileOfSlot(slot);
    if (profile == null || profile == 'default') return null;
    return CloudSaveService.versionOfProfile(profile);
  }

  bool _isDefaultSlot(CloudSaveSlot slot) =>
      CloudSaveService.isDefaultSlotName(slot.name) ||
      _boundProfileOfSlot(slot) == 'default';

  String _cloudSlotLabel(CloudSaveSlot slot) {
    if (_isDefaultSlot(slot)) return '默认存档';
    final tag =
        CloudSaveService.boundTagOfSlotName(slot.name) ??
        CloudSaveService.releaseFromSlotName(slot.name);
    return tag.isEmpty ? slot.name : tag;
  }

  void _openVersionCloudSetting(Mindustry version) {
    AppNavigation.push(
      versionSettingPageRouteKey,
      arguments: {'version': version, 'initialSection': 2},
    );
  }

  Future<void> _pullSlot(CloudSaveSlot slot) async {
    final token = await _accounts.ensureAccessToken();
    if (token == null) {
      if (mounted) {
        showToast(
          context: context,
          text: '请先登录社区账号',
          icon: Icons.info_outline,
          tone: CuNoticeTone.info,
        );
      }
      return;
    }
    final task = CloudPullTask(accessToken: token, slot: slot);
    task.cancelWhenLoggedOut();
    addTask(task);
    await task.done;
    if (!mounted) return;
    if (task.error == null) {
      showFeedbackNotice(
        context: context,
        icon: Icons.cloud_download_outlined,
        title: '从云端下载完成',
        content: task.result ?? '',
        tone: CuNoticeTone.success,
      );
      setState(() {});
    } else {
      showFeedbackNotice(
        context: context,
        icon: Icons.error_outline,
        title: '从云端下载失败',
        content: removeNewlines('${task.error}'),
        tone: CuNoticeTone.danger,
      );
    }
  }

  Future<Mindustry?> _pickTargetVersionDialog(CloudSaveSlot slot) async {
    final versions = _allLocalVersions;
    if (versions.isEmpty) {
      showToast(
        context: context,
        text: '本机还没有已安装的游戏版本',
        icon: Icons.info_outline,
        tone: CuNoticeTone.info,
      );
      return null;
    }
    final currentBoundId = _boundVersionOfSlot(slot)?.id;
    return CuDialog.showPanel<Mindustry>(
      context,
      title: '关联到已有版本',
      icon: Icons.link,
      maxWidth: 400,
      contentMaxHeight: 360,
      actions: const [CuDialogAction<Mindustry>(label: '取消')],
      builder: (dialogContext) {
        final colors = AppColors.of(dialogContext);
        final textTheme = Theme.of(dialogContext).textTheme;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.tight,
          children: [
            Text(
              '选择要与「${_cloudSlotLabel(slot)}」关联的本机版本：',
              style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
            ),
            const SizedBox(height: AppSpacing.inline),
            for (final version in versions)
              _VersionPickRow(
                version: version,
                isCurrent: version.id == currentBoundId,
                onTap: () => Navigator.pop(dialogContext, version),
              ),
          ],
        );
      },
    );
  }

  Future<bool> _prepareTagBinding({
    required Mindustry version,
    required CloudSaveSlot slot,
    required String token,
  }) async {
    final cloudTag = CloudSaveService.boundTagOfSlotName(slot.name);
    if (!version.isolation || cloudTag == null || cloudTag == version.tag) {
      return true;
    }
    final choice = await showCloudTagConflictPrompt(
      localTag: version.tag,
      cloudTag: cloudTag,
    );
    if (!mounted || choice == CloudTagChoice.cancel) return false;
    try {
      if (choice == CloudTagChoice.useCloud) {
        await CloudSaveService.adoptCloudTag(version, cloudTag);
        if (!mounted) return false;
        setState(() {});
      } else {
        await CloudSaveService.renameCloudSlotToLocalTag(
          accessToken: token,
          slotId: slot.id,
          version: version,
        );
      }
      return true;
    } catch (error) {
      if (!mounted) return false;
      showFeedbackNotice(
        context: context,
        icon: Icons.error_outline,
        title: '处理版本标签失败',
        content: describeMdtbbsError(error),
        tone: CuNoticeTone.danger,
      );
      return false;
    }
  }

  Future<void> _bindSlotToPickedVersion(CloudSaveSlot slot) async {
    final token = await _accounts.ensureAccessToken();
    if (token == null) {
      if (mounted) {
        showToast(
          context: context,
          text: '请先登录社区账号',
          icon: Icons.info_outline,
          tone: CuNoticeTone.info,
        );
      }
      return;
    }
    final picked = await _pickTargetVersionDialog(slot);
    if (picked == null || !mounted) return;

    if (!picked.isolation &&
        CloudSaveService.boundTagOfSlotName(slot.name) != null) {
      showFeedbackNotice(
        context: context,
        icon: Icons.info_outline,
        title: '该版本未开启数据目录隔离',
        content: '未隔离版本共用默认目录，关联后不会按独立实例区分；如需独立存档请先开启隔离。',
        tone: CuNoticeTone.info,
      );
    }

    if (!await _prepareTagBinding(version: picked, slot: slot, token: token)) {
      return;
    }

    final profile = CloudSaveService.profileIdOf(picked);
    final current = CloudSaveService.localState(picked);
    final slotProfile = CloudSaveService.profileIdBoundToSlot(slot.id);
    final conflicts = <String>[
      if (current != null && current.slotId != slot.id)
        '「${picked.tag}」当前已关联「${current.slotName ?? current.slotId}」',
      if (slotProfile != null && slotProfile != profile)
        '这份云端存档当前已关联 ${slotProfile == 'default' ? '默认存档' : slotProfile}',
    ];

    if (conflicts.isNotEmpty) {
      if (!mounted) return;
      final confirmed = await CuDialog.show(
        context,
        kind: CuDialogKind.warning,
        title: '覆盖现有关联？',
        message:
            '${conflicts.join('；')}。\n'
            '继续将建立新的关联，原关联仅解除绑定，不会删除云端或本机存档。',
        actions: const [
          CuDialogAction(label: '取消'),
          CuDialogAction(label: '确认覆盖', style: CuDialogActionStyle.danger),
        ],
      );
      if (!confirmed || !mounted) return;
    }

    try {
      if (slotProfile != null && slotProfile != profile) {
        await CloudSaveService.discardProfileBinding(slotProfile);
      }
      await CloudSaveService.bindSlot(picked, slot.id, slotName: slot.name);
      if (!mounted) return;
      showToast(
        context: context,
        text: '已关联「${picked.tag}」',
        icon: Icons.link,
        tone: CuNoticeTone.success,
      );
      setState(() {});
    } catch (error) {
      if (!mounted) return;
      showFeedbackNotice(
        context: context,
        icon: Icons.error_outline,
        title: '关联失败',
        content: describeMdtbbsError(error),
        tone: CuNoticeTone.danger,
      );
    }
  }

  Future<void> _unbindSlot(CloudSaveSlot slot) async {
    final profile = _boundProfileOfSlot(slot);
    if (profile == null) return;
    final version = CloudSaveService.versionOfProfile(profile);
    final confirmed = await CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: '解除本机关联？',
      message: '仅解除当前账号下的本机绑定关系，云端槽位与本机存档文件均会保留。',
      actions: const [
        CuDialogAction(label: '取消'),
        CuDialogAction(label: '解除关联', style: CuDialogActionStyle.danger),
      ],
    );
    if (!confirmed || !mounted) return;
    try {
      if (version != null) {
        await CloudSaveService.unbind(version);
      } else {
        await CloudSaveService.discardProfileBinding(profile);
      }
      if (!mounted) return;
      showToast(
        context: context,
        text: '已解除关联',
        icon: Icons.link_off,
        tone: CuNoticeTone.info,
      );
      setState(() {});
    } catch (error) {
      if (!mounted) return;
      showFeedbackNotice(
        context: context,
        icon: Icons.error_outline,
        title: '解除关联失败',
        content: describeMdtbbsError(error),
        tone: CuNoticeTone.danger,
      );
    }
  }

  Future<void> _deleteSlot(CloudSaveSlot slot) async {
    final confirmed = await CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: '删除云端存档？',
      message: '将永久删除「${_cloudSlotLabel(slot)}」及其全部历史快照，本机存档不受影响。',
      actions: const [
        CuDialogAction(label: '取消'),
        CuDialogAction(label: '删除', style: CuDialogActionStyle.danger),
      ],
    );
    if (!confirmed || !mounted) return;
    try {
      final token = await _accounts.ensureAccessToken();
      if (token == null) return;
      await CloudSaveService.deleteSlot(accessToken: token, slotId: slot.id);
      if (!mounted) return;
      setState(() {
        _cloudSlots = [
          for (final item in _cloudSlots ?? const <CloudSaveSlot>[])
            if (item.id != slot.id) item,
        ];
      });
      showToast(
        context: context,
        text: '已删除云端存档',
        icon: Icons.delete_outline,
        tone: CuNoticeTone.info,
      );
    } catch (error) {
      if (!mounted) return;
      showFeedbackNotice(
        context: context,
        icon: Icons.error_outline,
        title: '删除失败',
        content: describeMdtbbsError(error),
        tone: CuNoticeTone.danger,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = _accounts.isLoggedIn || _hasTestFixtures;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.group,
      children: [
        _buildSwitchPanel(),
        _buildQuotaPanel(loggedIn: loggedIn),
        _buildSlotsPanel(loggedIn: loggedIn),
        // 独立页（非抽屉内嵌）在竖屏滚到底时给底部浮岛让位
        if (!widget.embeddedInDrawer) const ShellBottomNavSpacer(),
      ],
    );
    if (widget.embeddedInDrawer) {
      return content;
    }
    return CuSingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.group),
        child: content,
      ),
    );
  }

  Widget _buildSwitchPanel() {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final enabled = CloudSaveService.globallyEnabled;
    return CuContentPanel(
      title: '云存档总控',
      padding: const EdgeInsets.all(AppSpacing.group),
      margin: EdgeInsets.zero,
      children: [
        CuSettingRow(
          title: '启用云存档',
          titleWide: 100,
          controlMinWidth: 48,
          control: Align(
            alignment: Alignment.centerRight,
            child: CuSwitch(
              value: enabled,
              onChanged: (value) {
                unawaited(CloudSaveService.setGlobalEnabled(value));
                setState(() {});
              },
            ),
          ),
        ),
        Text(
          enabled
              ? '已开启：各版本按各自云存档开关在启动前拉取、退出后自动上传'
              : '总开关已关闭：所有版本暂时都不参与云同步',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.itemSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildQuotaPanel({required bool loggedIn}) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final quota = _quota;
    final used = (quota?.usedBytes ?? 0).toDouble();
    final limit = (quota?.limitBytes ?? 1).toDouble();
    final logicalBytes = quota?.logicalBytes;

    return CuContentPanel(
      title: '账号云盘配额',
      padding: const EdgeInsets.all(AppSpacing.group),
      margin: EdgeInsets.zero,
      child: !loggedIn
          ? Text(
              '登录后查看云端容量与槽位上限',
              style: theme.textTheme.bodySmall?.copyWith(color: colors.itemHint),
            )
          : quota == null
          ? Text(
              _loadingQuota ? '正在读取云端容量…' : '暂未读取到容量信息',
              style: theme.textTheme.bodySmall?.copyWith(color: colors.itemHint),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.related,
              children: [
                CuPercentBar(
                  total: limit <= 0 ? 1 : limit,
                  segments: [CuPercentBarSegment(value: used)],
                ),
                Text(
                  '已用 ${formatBytes(quota.usedBytes ?? 0)} / '
                  '${formatBytes(quota.limitBytes ?? 0)}'
                  '${logicalBytes == null ? '' : ' · 快照合计 ${formatBytes(logicalBytes)}'}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.itemSecondary,
                  ),
                ),
                Text(
                  '槽位 ${quota.slotsUsed ?? 0}/${quota.slotsLimit ?? 0}'
                  ' · 单包上限 ${formatBytes(quota.maxFileSizeBytes ?? 0)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.itemHint,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildSlotsPanel({required bool loggedIn}) {
    final slots = _cloudSlots;
    final defaultSlot = slots?.cast<CloudSaveSlot?>().firstWhere(
      (s) => s != null && _isDefaultSlot(s),
      orElse: () => null,
    );
    final otherSlots = [
      for (final slot in slots ?? const <CloudSaveSlot>[])
        if (!_isDefaultSlot(slot)) slot,
    ];

    return CuContentPanel(
      title: '云端存档',
      subtitle: '显式管理账号下每份云端存档与本机版本的关联',
      padding: const EdgeInsets.all(AppSpacing.group),
      margin: EdgeInsets.zero,
      trailing: loggedIn
          ? CuIconButton(
              icon: Icons.refresh_rounded,
              hint: '刷新云端存档',
              enabled: !_loadingSlots,
              onTap: () => unawaited(_loadAll()),
            )
          : null,
      children: [
        _buildDefaultSlotCard(defaultSlot),
        if (!loggedIn)
          const CuEmptyState(
            icon: Icons.cloud_off_outlined,
            title: '未登录社区账号',
            message: '登录后自动加载云端槽位列表',
          )
        else if (_loadingSlots && slots == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.group),
            child: CuLoadingState(message: '正在加载云端存档…'),
          )
        else if (_slotsError != null && slots == null)
          CuErrorState(
            title: '读取云端存档失败',
            message: _slotsError,
            action: CuButton(
              label: '重试',
              icon: Icons.refresh_rounded,
              kind: CuButtonKind.plain,
              onTap: () => unawaited(_loadSlots()),
            ),
          )
        else if (otherSlots.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.tight),
            child: Text(
              '账号下暂无其他独立云端存档',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.of(context).itemHint,
              ),
            ),
          )
        else
          for (final slot in otherSlots) _buildSlotCard(slot),
      ],
    );
  }

  /// 常驻首行：默认存档（紧凑两行卡）
  Widget _buildDefaultSlotCard(CloudSaveSlot? defaultSlot) {
    final defaultVersion = _firstNonIsolatedVersion();
    final updatedAt =
        defaultSlot?.currentSnapshot?.createdAt ?? defaultSlot?.updatedAt;
    final timeText = updatedAt == null ? null : timeSince(updatedAt.toLocal());

    final badgeLabel = defaultSlot != null
        ? '云端已有'
        : (defaultVersion != null &&
                  CloudSaveService.localState(defaultVersion) != null)
              ? '已记录'
              : '未上传';
    final badgeTone = defaultSlot != null
        ? CuBadgeTone.success
        : CuBadgeTone.neutral;

    final relationText = defaultVersion != null
        ? '已关联未隔离「${defaultVersion.tag}」'
        : '未隔离目录共用唯一默认存档';

    final menuItems = <CuMenuItem>[
      if (defaultSlot != null)
        CuMenuItem(
          label: '拉取到默认存档',
          icon: Icons.download_outlined,
          onSelected: () => unawaited(_pullSlot(defaultSlot)),
        ),
      if (defaultVersion != null)
        CuMenuItem(
          label: '打开云存档设置',
          icon: Icons.tune_rounded,
          onSelected: () => _openVersionCloudSetting(defaultVersion),
        ),
      if (defaultSlot != null)
        CuMenuItem(
          label: '删除云端存档',
          icon: Icons.delete_forever_outlined,
          danger: true,
          onSelected: () => unawaited(_deleteSlot(defaultSlot)),
        ),
    ];

    return _SlotCompactCard(
      title: '默认存档',
      badgeLabel: badgeLabel,
      badgeTone: badgeTone,
      timeText: timeText,
      relationText: relationText,
      action: defaultVersion != null
          ? CuButton(
              label: '打开设置',
              icon: Icons.tune_rounded,
              kind: CuButtonKind.plain,
              onTap: () => _openVersionCloudSetting(defaultVersion),
            )
          : (defaultSlot != null
                ? CuButton(
                    label: '拉取存档',
                    icon: Icons.download_outlined,
                    kind: CuButtonKind.solid,
                    onTap: () => unawaited(_pullSlot(defaultSlot)),
                  )
                : null),
      menuItems: menuItems,
    );
  }

  /// 独立云端槽位：紧凑两行卡（适配 360px~620px）
  Widget _buildSlotCard(CloudSaveSlot slot) {
    final boundVersion = _boundVersionOfSlot(slot);
    final boundProfile = _boundProfileOfSlot(slot);
    final updatedAt = slot.currentSnapshot?.createdAt ?? slot.updatedAt;
    final timeText = updatedAt == null ? null : timeSince(updatedAt.toLocal());

    final String badgeLabel;
    final CuBadgeTone badgeTone;
    final String relationText;
    if (boundVersion != null) {
      badgeLabel = '已关联';
      badgeTone = CuBadgeTone.success;
      relationText = '已关联「${boundVersion.tag}」';
    } else if (boundProfile != null) {
      badgeLabel = '本机缺失';
      badgeTone = CuBadgeTone.warning;
      relationText = '原关联版本已不在本机';
    } else {
      badgeLabel = '未关联';
      badgeTone = CuBadgeTone.neutral;
      relationText = '未关联本机任何版本';
    }

    final action = boundVersion != null
        ? CuButton(
            label: '打开设置',
            icon: Icons.tune_rounded,
            kind: CuButtonKind.plain,
            onTap: () => _openVersionCloudSetting(boundVersion),
          )
        : CuButton(
            label: '下载为新版本',
            icon: Icons.download_outlined,
            kind: CuButtonKind.solid,
            onTap: () => unawaited(_pullSlot(slot)),
          );

    final menuItems = <CuMenuItem>[
      if (boundVersion == null)
        CuMenuItem(
          label: '关联到已有版本…',
          icon: Icons.link_rounded,
          onSelected: () => unawaited(_bindSlotToPickedVersion(slot)),
        )
      else ...[
        CuMenuItem(
          label: '更换关联版本…',
          icon: Icons.swap_horiz_rounded,
          onSelected: () => unawaited(_bindSlotToPickedVersion(slot)),
        ),
        CuMenuItem(
          label: '解除关联',
          icon: Icons.link_off_rounded,
          onSelected: () => unawaited(_unbindSlot(slot)),
        ),
      ],
      if (boundVersion != null)
        CuMenuItem(
          label: '下载覆盖到「${boundVersion.tag}」',
          icon: Icons.download_outlined,
          onSelected: () => unawaited(_pullSlot(slot)),
        ),
      CuMenuItem(
        label: '删除云端存档',
        icon: Icons.delete_forever_outlined,
        danger: true,
        onSelected: () => unawaited(_deleteSlot(slot)),
      ),
    ];

    return _SlotCompactCard(
      title: _cloudSlotLabel(slot),
      badgeLabel: badgeLabel,
      badgeTone: badgeTone,
      timeText: timeText,
      relationText: relationText,
      action: action,
      menuItems: menuItems,
    );
  }
}

/// 紧凑槽位卡：首行标题 + 状态徽标；次行关联说明 + 相对时间；末行紧凑操作按钮与更多菜单
class _SlotCompactCard extends StatelessWidget {
  const _SlotCompactCard({
    required this.title,
    required this.badgeLabel,
    required this.badgeTone,
    required this.relationText,
    this.timeText,
    this.action,
    this.menuItems = const [],
  });

  final String title;
  final String badgeLabel;
  final CuBadgeTone badgeTone;
  final String? timeText;
  final String relationText;
  final Widget? action;
  final List<CuMenuItem> menuItems;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final hasActions = action != null || menuItems.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(color: colors.border.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.tight + 2,
        children: [
          Row(
            spacing: AppSpacing.tight,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colors.itemPrimary,
                  ),
                ),
              ),
              CuBadge(label: badgeLabel, tone: badgeTone),
            ],
          ),
          Row(
            spacing: AppSpacing.tight,
            children: [
              Expanded(
                child: Text(
                  relationText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.itemSecondary,
                  ),
                ),
              ),
              if (timeText != null)
                Text(
                  timeText!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.itemHint,
                  ),
                ),
            ],
          ),
          if (hasActions)
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: AppSpacing.tight,
              children: [
                if (action != null) Flexible(child: action!),
                if (menuItems.isNotEmpty)
                  CuMenuButton(
                    items: menuItems,
                    size: 28,
                    hint: '更多操作',
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _VersionPickRow extends StatelessWidget {
  const _VersionPickRow({
    required this.version,
    required this.isCurrent,
    required this.onTap,
  });

  final Mindustry version;
  final bool isCurrent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    return CuPressable(
      onTap: onTap,
      borderRadius: AppRadius.itemShape,
      backgroundColor: colors.lowBackgroundOnCard,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.group,
        vertical: AppSpacing.related,
      ),
      child: Row(
        spacing: AppSpacing.related,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  version.tag,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colors.itemPrimary,
                  ),
                ),
                Text(
                  '${version.release} · ${version.isolation ? '独立目录' : '默认目录'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.itemHint,
                  ),
                ),
              ],
            ),
          ),
          if (isCurrent)
            const CuBadge(label: '当前', tone: CuBadgeTone.accent),
        ],
      ),
    );
  }
}
