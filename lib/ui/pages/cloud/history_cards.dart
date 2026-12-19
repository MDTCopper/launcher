part of 'version_cloud_save_page.dart';

extension _VersionCloudSaveHistoryCards on _VersionCloudSaveContentState {
  /// 轻量关联信息条：替代晦涩的「槽位管理」，站在此页直接更换关联或解绑
  Widget _buildAssociationBar(_LocalCloudContext local) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final slot = _slot;
    final slotFormat = slot == null ? null : CloudSaveService.bodyFormatOfSlot(slot);
    final slotCopper = slot != null && CloudSaveService.usesCopperLoaderOfSlot(slot);
    final label = slot != null
        ? AppLocalizations.of(context).cloudAssocLinkedTo(_shortSlotLabel(slot))
        : AppLocalizations.of(context).cloudAssocBroken;

    final actions = Wrap(
      spacing: AppSpacing.related,
      runSpacing: AppSpacing.tight,
      children: [
        CuButton(
          kind: CuButtonKind.quiet,
          icon: CuIcons.swapHoriz,
          label: AppLocalizations.of(context).cloudChangeBindBtn,
          enabled: _busy == null && _isLoggedIn,
          onTap: (_busy == null && _isLoggedIn)
              ? () => unawaited(_showBindWizardDialog())
              : null,
        ),
        if (_busy == null)
          CuInlineConfirm(
            hint: AppLocalizations.of(context).cloudUnbindHint,
            confirmLabel: AppLocalizations.of(context).cloudConfirmUnbindBtn,
            onConfirm: () => unawaited(_unbind()),
            child: CuButton(
              kind: CuButtonKind.quiet,
              icon: CuIcons.linkOff,
              label: AppLocalizations.of(context).cloudUnbindShortBtn,
              onTap: () {},
            ),
          )
        else
          CuButton(
            kind: CuButtonKind.quiet,
            icon: CuIcons.linkOff,
            label: AppLocalizations.of(context).cloudUnbindShortBtn,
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
                CuIcons.link,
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
              if (slotFormat != null) buildBodyFormatBadge(slotFormat),
              if (slotCopper)
                const CuBadge(label: 'Copper', tone: CuBadgeTone.accent),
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
      icon: CuIcons.mod,
      label: AppLocalizations.of(context).cloudFillMissingModsBtn,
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
              AppLocalizations.of(context).cloudTabHistory(_snapshots.length),
              AppLocalizations.of(context).cloudTabBackups(local.backupCount),
            ],
            value: _historyTab,
            onChanged: (index) => _setState(() => _historyTab = index),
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
          child: _buildCloudLoadingBox(message: AppLocalizations.of(context).cloudLoadingHistory),
        );
      } else if (_snapshots.isEmpty) {
        body = Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.group),
          child: CuEmptyState(
            icon: CuIcons.cloud,
            title: _slot == null ? AppLocalizations.of(context).cloudNoSlotYetTitle : AppLocalizations.of(context).cloudNoSnapshotsTitle,
            message: _slot == null
                ? AppLocalizations.of(context).cloudNoSlotYetMsg
                : AppLocalizations.of(context).cloudNoSnapshotsMsg,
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
        body = Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.group),
          child: CuEmptyState(
            icon: CuIcons.history,
            title: AppLocalizations.of(context).cloudNoBackupsTitle,
            message: AppLocalizations.of(context).cloudNoBackupsMsg,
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

    final historyStateKey = _historyTab == 0
        ? ((_loading && _snapshots.isEmpty)
            ? 'hist_loading'
            : _snapshots.isEmpty
            ? 'hist_empty'
            : 'hist_ready')
        : (backups.isEmpty ? 'bk_empty' : 'bk_ready');
    final animatedBody = SectionStage.section(
      stageId: 'cloud_history_$historyStateKey',
      animateHeight: true,
      clipContent: true,
      child: StageItem(
        slot: 0,
        transitionBuilder: StageTransitions.depthSlide(
          enterBegin: 0.98,
          exitEnd: 0.985,
        ),
        child: body,
      ),
    );

    return VersionSettingCard(
      enterKey: 'cloud-history',
      order: 2,
      animate: widget.animate,
      enterEpoch: widget.enterEpoch,
      title: AppLocalizations.of(context).cloudHistorySectionTitle,
      subtitle: AppLocalizations.of(context).cloudHistorySectionSub,
      dividerAfter: const {0},
      children: [headerRow, animatedBody],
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
    final l10n = AppLocalizations.of(context);
    final slot = _slot;
    final isSteam = _version.steam;

    return VersionSettingCard(
      enterKey: 'cloud-more',
      order: 3,
      animate: widget.animate,
      enterEpoch: widget.enterEpoch,
      title: l10n.cloudMoreSectionTitle,
      subtitle: l10n.cloudMoreSectionSub,
      children: [
        ExpandableSection(
          icon: CuIcons.tune,
          title: l10n.cloudMoreExpand,
          expandedTitle: l10n.cloudMoreCollapse,
          expanded: _moreExpanded,
          onChanged: (next) => _setState(() => _moreExpanded = next),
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
                      title: AppLocalizations.of(context).cloudDataDirTitle,
                      description: (Platform.isAndroid || Platform.isIOS) ? _version.tag : _version.dataPath,
                      stacked: compact,
                      narrow: compact,
                      control: slot != null
                          ? CuButton(
                              kind: CuButtonKind.plain,
                              danger: true,
                              icon: CuIcons.trash,
                              label: AppLocalizations.of(context).cloudDeleteSlotBtn,
                              enabled: _busy == null,
                              onTap: _busy == null ? _deleteSlot : null,
                            )
                          : const SizedBox.shrink(),
                    ),
                    if (isSteam)
                      CuNotice(
                        tone: CuNoticeTone.warning,
                        title: AppLocalizations.of(context).cloudSteamNoticeTitle,
                        text: CloudNotes.steamCloudHint,
                      ),
                    _buildRuleItem(
                      CuIcons.history,
                      CloudNotes.retentionHint,
                    ),
                    _buildRuleItem(
                      CuIcons.shield,
                      CloudNotes.overwriteBackupHint,
                    ),
                    _buildRuleItem(
                      CuIcons.gamepad,
                      CloudNotes.gameRunningHint,
                    ),
                  ],
                );
              },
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
      title: AppLocalizations.of(context).cloudDebugTitle,
      subtitle: AppLocalizations.of(context).cloudDebugSub,
      children: [
        _buildRow(
          title: AppLocalizations.of(context).cloudDebugActionsTitle,
          description: AppLocalizations.of(context).cloudDebugActionsDesc,
          controlKind: 'group',
          control: Wrap(
            spacing: AppSpacing.related,
            runSpacing: AppSpacing.tight,
            children: [
              CuButton(
                kind: CuButtonKind.plain,
                icon: CuIcons.science,
                label: AppLocalizations.of(context).cloudDebugFakeSaveBtn,
                enabled: _busy == null,
                onTap: _busy == null
                    ? () {
                        _writeDebugSave(version.dataPath);
                        addNotice(
                          icon: CuIcons.check,
                          title: AppL10n.current.cloudDebugFakeSaveDone,
                          content: 'saves/copper-debug.msav',
                        );
                        unawaited(_reload());
                      }
                    : null,
              ),
              CuButton(
                kind: CuButtonKind.plain,
                icon: CuIcons.cloudDownload,
                label: AppLocalizations.of(context).cloudDebugPreLaunchBtn,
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
                icon: CuIcons.cloudUpload,
                label: AppLocalizations.of(context).cloudDebugPostExitBtn,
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
                icon: CuIcons.linkOff,
                label: AppLocalizations.of(context).cloudDebugClearStateBtn,
                enabled: _busy == null,
                onTap: _busy == null
                    ? () {
                        final file = File(CloudSaveService.bindingPath);
                        if (file.existsSync()) file.deleteSync();
                        addNotice(
                          icon: CuIcons.check,
                          title: AppL10n.current.cloudDebugClearedTitle,
                          content: AppL10n.current.cloudDebugClearedMsg,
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
        save!.wave != null ? AppLocalizations.of(context).cloudMapWaveSpace(save.mapName!, save.wave!) : save.mapName!,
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
        isHead ? CuIcons.cloudDone : CuIcons.history,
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
          AppLocalizations.of(context).cloudRevisionLabel('${snapshot.revision ?? '?'}'),
          style: textTheme.bodyMedium?.copyWith(
            color: colors.itemPrimary,
            fontWeight: isHead ? FontWeight.w600 : FontWeight.w500,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        if (isHead) CuBadge(label: AppLocalizations.of(context).cloudBadgeHead, tone: CuBadgeTone.accent),
        if (snapshot.pinned)
          CuBadge(
            label: AppLocalizations.of(context).cloudBadgePinned,
            tone: CuBadgeTone.note,
            icon: CuIcons.pin,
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
                  _buildNarrowMenuButton(context),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  CuButton(
                    kind: CuButtonKind.plain,
                    icon: CuIcons.history,
                    label: AppLocalizations.of(context).cloudRollbackBtn,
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
              _buildDesktopActions(context),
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

  Widget _buildNarrowMenuButton(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return CuMenuButton(
      size: AppControlHeight.compact,
      enabled: onTogglePin != null || onDeleteNarrow != null,
      items: [
        if (onTogglePin != null)
          CuMenuItem(
            icon: snapshot.pinned ? CuIcons.pinFilled : CuIcons.pin,
            label: snapshot.pinned ? l10n.cloudUnpinSnapshot : l10n.cloudPinSnapshot,
            onSelected: onTogglePin!,
          ),
        if (onDeleteNarrow != null)
          CuMenuItem(
            icon: CuIcons.trash,
            label: l10n.cloudDeleteSnapshot,
            danger: true,
            onSelected: onDeleteNarrow!,
          ),
      ],
    );
  }

  Widget _buildDesktopActions(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.tight,
      children: [
        CuIconButton(
          icon: snapshot.pinned ? CuIcons.pinFilled : CuIcons.pin,
          selected: snapshot.pinned,
          size: AppControlHeight.compact,
          iconSize: AppIconSize.inline + 2,
          hint: snapshot.pinned ? l10n.cloudUnpinSnapshot : l10n.cloudPinSnapshot,
          enabled: onTogglePin != null,
          onTap: onTogglePin,
        ),
        CuButton(
          kind: CuButtonKind.plain,
          icon: CuIcons.history,
          label: l10n.cloudRollbackBtn,
          enabled: onRestore != null,
          onTap: onRestore,
        ),
        // 单份快照删除影响较小，桌面端走悬停 / 点击气泡二次确认
        if (onDelete == null)
          CuIconButton(
            icon: CuIcons.trash,
            size: AppControlHeight.compact,
            iconSize: AppIconSize.inline + 2,
            hint: l10n.cloudDeleteSnapshot,
            enabled: false,
          )
        else
          CuInlineConfirm(
            hint: l10n.cloudDeleteSnapshotHint,
            confirmLabel: l10n.cloudConfirmDeleteBtn,
            onConfirm: onDelete!,
            child: CuIconButton(
              icon: CuIcons.trash,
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
    final title = created != null ? AppLocalizations.of(context).cloudBackupAtTitle(timeSince(created)) : backup.name;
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
                CuIcons.archive,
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
              icon: CuIcons.history,
              label: AppLocalizations.of(context).cloudRollbackBtn,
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
