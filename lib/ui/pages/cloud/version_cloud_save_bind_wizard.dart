part of 'version_cloud_save_page.dart';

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
                icon: CuIcons.refresh,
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
              icon: CuIcons.cloudOff,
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
              icon: CuIcons.cloudUpload,
              label: '关联并上传本机',
              enabled: hasSelected,
              onTap: hasSelected
                  ? () => onPick(_BindSyncDirection.upload)
                  : null,
            ),
            CuButton(
              kind: CuButtonKind.solid,
              icon: CuIcons.cloudDownload,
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

