part of 'version_cloud_save_page.dart';

extension _VersionCloudSaveStatusCards on _VersionCloudSaveContentState {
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
        ? AppLocalizations.of(context).cloudAutoSyncGlobalOffDesc
        : (!_version.isolation && local.sharedOthers > 0)
        ? AppLocalizations.of(context).cloudAutoSyncSharedDesc(local.sharedOthers)
        : (enabled ? AppLocalizations.of(context).cloudAutoSyncOnDesc : AppLocalizations.of(context).cloudAutoSyncOffDesc);

    final rows = <Widget>[
      _buildRow(
        title: AppLocalizations.of(context).cloudAutoSyncTitle,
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
            title: AppLocalizations.of(context).cloudGlobalOffNoticeTitle,
            text: AppLocalizations.of(context).cloudGlobalOffNoticeText,
            action: CuButton(
              kind: CuButtonKind.plain,
              icon: CuIcons.cloudDone,
              label: AppLocalizations.of(context).cloudEnableWithGlobalBtn,
              enabled: _busy == null,
              onTap: _busy == null
                  ? () => unawaited(_toggleVersionEnabled(true))
                  : null,
            ),
          ),
        ),
      if (showDefaultIsolationCard) _buildDefaultIsolationBanner(local),
      if (_version.isApk &&
          slot != null &&
          CloudSaveService.usesCopperLoaderOfSlot(slot))
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.tight),
          child: CuNotice(
            tone: CuNoticeTone.warning,
            title: AppLocalizations.of(context).cloudApkCopperMismatchTitle,
            text: AppLocalizations.of(context).cloudApkCopperMismatchText,
          ),
        ),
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
      title: AppLocalizations.of(context).cloudSyncStatusTitle,
      subtitle: AppLocalizations.of(context).cloudSyncStatusSub,
      dividerAfter: dividerAfter,
      children: rows,
    );
  }

  /// 默认存档状态说明 + 一键开启存档隔离（含休眠独立绑定安抚提示）
  Widget _buildDefaultIsolationBanner(_LocalCloudContext local) {
    final dormant = local.dormantIsolatedSlot;
    final sharedText = local.sharedOthers > 0
        ? AppLocalizations.of(context).cloudSharedWithOthersPrefix(local.sharedOthers)
        : AppLocalizations.of(context).cloudSharedDefaultPrefix;
    final message = dormant != null
        ? AppLocalizations.of(context).cloudDormantSlotRestoreHint(sharedText, dormant.boundTag != null ? '「${dormant.boundTag}」' : '')
        : AppLocalizations.of(context).cloudEnableIsolationHint(sharedText, _version.tag);

    final actionButton = CuButton(
      kind: CuButtonKind.plain,
      icon: CuIcons.folderCopy,
      label: AppLocalizations.of(context).cloudEnableIsolationBtn,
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
              title: AppLocalizations.of(context).cloudUsingDefaultNoticeTitle,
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
                title: AppLocalizations.of(context).cloudUsingDefaultNoticeTitle,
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
    final isLoading =
        _loading &&
        _syncOutcome == null &&
        _slot == null &&
        _error == null &&
        !local.locked;
    final status = _resolveWorkbenchStatus(local);
    final Widget body = isLoading
        ? _buildLoadingStatusCard()
        : switch (status) {
      _WorkbenchStatus.upToDate => _buildSimpleStatusCard(
        local: local,
        icon: CuIcons.cloudDone,
        badgeLabel: AppLocalizations.of(context).cloudStatusSyncedBadge,
        badgeTone: CuBadgeTone.success,
        title: AppLocalizations.of(context).cloudStatusSyncedTitle,
        subtitle: _buildSyncedSubtitle(),
        primaryAction: CuButton(
          kind: CuButtonKind.plain,
          icon: CuIcons.cloudUpload,
          label: AppLocalizations.of(context).cloudUploadNowBtn,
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
    return SectionStage.section(
      stageId: 'cloud_master_${isLoading ? 'loading' : status.name}',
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
            DotMatrixLoading(size: 22, steadyAll: true),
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
        child: _buildCloudLoadingBox(message: AppLocalizations.of(context).cloudCheckingStatus),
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
      if (rev != null) AppL10n.current.cloudRevisionLabel(rev.toString()),
      if (time != null) timeSince(time.toLocal()),
      if (device != null && device.isNotEmpty) device,
    ];
    return parts.isEmpty ? AppL10n.current.cloudSyncedFallbackSub : parts.join(' · ');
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
      icon: CuIcons.refresh,
      size: AppControlHeight.standard,
      iconSize: AppIconSize.item,
      hint: AppLocalizations.of(context).cloudRefreshCheckHint,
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
                                CuBadge(
                                  label: AppLocalizations.of(context).cloudCheckingBtn,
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
      if (localSide?.wave != null) AppLocalizations.of(context).cloudWaveLabel(localSide!.wave!),
      if (localSide?.savedAt != null) timeSince(localSide!.savedAt!.toLocal()),
    ];
    final remoteParts = <String>[
      if ((remoteSide?.revision ?? head?.revision) != null)
        AppLocalizations.of(context).cloudRevisionLabel('${remoteSide?.revision ?? head?.revision}'),
      if ((remoteSide?.createdAt ?? head?.createdAt) != null)
        timeSince((remoteSide?.createdAt ?? head?.createdAt)!.toLocal()),
    ];
    final subtitleParts = <String>[
      if (localParts.isNotEmpty) AppLocalizations.of(context).cloudLocalLatestPrefix(localParts.join(' · ')),
      if (remoteParts.isNotEmpty) AppLocalizations.of(context).cloudRemoteAtPrefix(remoteParts.join(' · ')),
    ];

    return _buildSimpleStatusCard(
      local: _resolveLocalContext(),
      icon: CuIcons.cloudUpload,
      badgeLabel: AppLocalizations.of(context).cloudStatusPendingUploadBadge,
      badgeTone: CuBadgeTone.accent,
      title: changedCount > 0 ? AppLocalizations.of(context).cloudPendingUploadCountTitle(changedCount) : AppLocalizations.of(context).cloudPendingUploadTitle,
      subtitle: subtitleParts.isEmpty
          ? AppLocalizations.of(context).cloudPendingUploadSub
          : subtitleParts.join(' · '),
      highlightBorder: true,
      primaryAction: CuButton(
        kind: CuButtonKind.solid,
        icon: CuIcons.cloudUpload,
        label: AppLocalizations.of(context).cloudUploadToCloudBtn,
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
      if (rev != null) AppLocalizations.of(context).cloudRevisionLabel(rev.toString()),
      if (device != null && device.isNotEmpty) AppLocalizations.of(context).cloudFromDevice(device),
    ];
    final subtitleParts = <String>[
      if (remoteSide?.mapName != null) remoteSide!.mapName!,
      if (remoteSide?.wave != null) AppLocalizations.of(context).cloudWaveLabel(remoteSide!.wave!),
      if (time != null) timeSince(time.toLocal()),
      AppLocalizations.of(context).cloudAutoBackupBeforeDownload,
    ];

    return _buildSimpleStatusCard(
      local: _resolveLocalContext(),
      icon: CuIcons.cloudDownload,
      badgeLabel: AppLocalizations.of(context).cloudStatusCloudNewerBadge,
      badgeTone: CuBadgeTone.note,
      title: titleParts.isEmpty
          ? AppLocalizations.of(context).cloudNewerTitle
          : AppLocalizations.of(context).cloudNewerDetailTitle(titleParts.join(' · ')),
      subtitle: subtitleParts.join(' · '),
      highlightBorder: true,
      primaryAction: CuButton(
        kind: CuButtonKind.solid,
        icon: CuIcons.cloudDownload,
        label: AppLocalizations.of(context).cloudDownloadOverwriteBtn,
        enabled: _canOperate && head != null,
        onTap: (_canOperate && head != null) ? () => _restore(head) : null,
      ),
      secondaryAction: CuButton(
        kind: CuButtonKind.plain,
        label: AppLocalizations.of(context).cloudConflictUseLocal,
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
          CuNotice(
            tone: CuNoticeTone.warning,
            title: AppLocalizations.of(context).cloudConflictBannerTitle,
            text: AppLocalizations.of(context).cloudConflictBannerText,
          ),
          _buildSideComparePair(
            localBadge: changedCount > 0 ? AppLocalizations.of(context).cloudCardChangedCount(changedCount) : AppLocalizations.of(context).cloudCardLocalChanged,
            localSide: localSide,
            remoteBadge:
                AppLocalizations.of(context).cloudRevisionLabel('${remoteSide?.revision ?? head?.revision ?? '?'}'),
            remoteSide: remoteSide,
            head: head,
            localAction: CuButton(
              kind: CuButtonKind.plain,
              icon: CuIcons.cloudUpload,
              label: AppLocalizations.of(context).cloudKeepLocalBtn,
              expanded: true,
              enabled: _canOperate,
              onTap: _canOperate
                  ? () => _upload(confirmCurrentSnapshotId: head?.id)
                  : null,
            ),
            remoteAction: CuButton(
              kind: CuButtonKind.plain,
              icon: CuIcons.cloudDownload,
              label: AppLocalizations.of(context).cloudUseCloudBtn,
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
    final slotLabel = slot != null ? _shortSlotLabel(slot) : AppLocalizations.of(context).cloudCardCloudTitle;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.group,
        children: [
          CuNotice(
            tone: CuNoticeTone.info,
            title: AppLocalizations.of(context).cloudBoundFirstSyncTitle(slotLabel),
            text: AppLocalizations.of(context).cloudBoundFirstSyncText,
            action: !local.isDefaultProfile
                ? CuButton(
                    kind: CuButtonKind.quiet,
                    icon: CuIcons.linkOff,
                    label: AppLocalizations.of(context).cloudCancelBindBtn,
                    enabled: _busy == null,
                    onTap: _busy == null ? () => unawaited(_unbind()) : null,
                  )
                : null,
          ),
          _buildSideComparePair(
            localBadge: AppLocalizations.of(context).cloudLocalShort,
            localSide: outcome?.local,
            remoteBadge:
                AppLocalizations.of(context).cloudRevisionLabel('${outcome?.remote?.revision ?? head?.revision ?? '?'}'),
            remoteSide: outcome?.remote,
            head: head,
            localAction: CuButton(
              kind: CuButtonKind.plain,
              icon: CuIcons.cloudUpload,
              label: AppLocalizations.of(context).cloudUploadLocalBtn,
              expanded: true,
              enabled: _canOperate,
              onTap: _canOperate ? () => _upload() : null,
            ),
            remoteAction: CuButton(
              kind: CuButtonKind.solid,
              icon: CuIcons.cloudDownload,
              label: AppLocalizations.of(context).cloudDownloadCloudBtn,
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
        ? (localSide!.wave != null ? AppLocalizations.of(context).cloudCardMapWave(localSide.mapName!, localSide.wave!) : localSide.mapName!)
        : AppLocalizations.of(context).cloudCardNoMap;
    final localTime = localSide?.savedAt != null
        ? timeSince(localSide!.savedAt!.toLocal())
        : AppLocalizations.of(context).commonUnknown;
    final localSize = localSide != null
        ? AppLocalizations.of(context).cloudCardSizeDetail(formatBytes(localSide.totalBytes), localSide.fileCount)
        : AppLocalizations.of(context).commonUnknown;

    final remoteMap = remoteSide?.mapName != null
        ? (remoteSide!.wave != null ? AppLocalizations.of(context).cloudCardMapWave(remoteSide.mapName!, remoteSide.wave!) : remoteSide.mapName!)
        : AppLocalizations.of(context).cloudCardNoMap;
    final remoteTime = (remoteSide?.createdAt ?? head?.createdAt) != null
        ? timeSince((remoteSide?.createdAt ?? head?.createdAt)!.toLocal())
        : AppLocalizations.of(context).commonUnknown;
    final remoteDevice = remoteSide?.deviceName ?? head?.deviceId ?? AppLocalizations.of(context).cloudCardUnknownDevice;
    final remoteBytes = (remoteSide?.totalBytes ?? 0) > 0
        ? remoteSide!.totalBytes
        : (head?.size ?? 0);

    final leftCard = _buildCompareSideCard(
      icon: CuIcons.computer,
      title: AppLocalizations.of(context).cloudCardLocalTitle,
      badge: localBadge,
      badgeTone: CuBadgeTone.accent,
      rows: [
        (AppLocalizations.of(context).cloudCardLatestMap, localMap),
        (AppLocalizations.of(context).cloudCardSavedAt, localTime),
        (AppLocalizations.of(context).cloudCardSize, localSize),
      ],
      action: localAction,
    );

    final rightCard = _buildCompareSideCard(
      icon: CuIcons.cloud,
      title: AppLocalizations.of(context).cloudCardCloudTitle,
      badge: remoteBadge,
      badgeTone: CuBadgeTone.note,
      rows: [
        (AppLocalizations.of(context).cloudCardLatestMap, remoteMap),
        (AppLocalizations.of(context).cloudUploadSourceLabel, '$remoteDevice · $remoteTime'),
        (AppLocalizations.of(context).cloudCardSize, remoteBytes > 0 ? formatBytes(remoteBytes) : AppLocalizations.of(context).commonUnknown),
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
      icon: CuIcons.cloudUpload,
      iconColor: colors.interactive,
      borderColor: colors.interactiveLow.withAlpha(110),
      title: AppLocalizations.of(context).cloudNewSlotTitle,
      description: AppLocalizations.of(context).cloudNewSlotDesc,
      button: CuButton(
        kind: CuButtonKind.solid,
        icon: CuIcons.cloudUpload,
        label: AppLocalizations.of(context).cloudNewSlotBtn,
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
      icon: CuIcons.link,
      iconColor: colors.itemSecondary,
      borderColor: colors.border,
      title: AppLocalizations.of(context).cloudBindExistingCardTitle,
      description: AppLocalizations.of(context).cloudBindExistingCardDesc,
      button: CuButton(
        kind: CuButtonKind.plain,
        icon: CuIcons.folder,
        label: AppLocalizations.of(context).cloudSelectSlotBtn,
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
      icon: CuIcons.lock,
      badgeLabel: AppLocalizations.of(context).cloudOwnerLockedBadge,
      badgeTone: CuBadgeTone.warning,
      title: AppLocalizations.of(context).cloudOwnerLockedTitle(local.lockedOwner ?? AppLocalizations.of(context).cloudOwnerOtherAccount),
      subtitle: AppLocalizations.of(context).cloudOwnerLockedSub,
      primaryAction: CuButton(
        kind: CuButtonKind.solid,
        icon: CuIcons.swapHoriz,
        label: AppLocalizations.of(context).cloudTakeOwnershipBtn,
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
                  CuIcons.linkOff,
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
                            AppLocalizations.of(context).cloudBrokenLinkTitle,
                            style: textTheme.titleSmall?.copyWith(
                              color: colors.itemPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          CuBadge(
                            label: AppLocalizations.of(context).cloudBrokenLinkBadge,
                            tone: CuBadgeTone.danger,
                          ),
                        ],
                      ),
                      Text(
                        AppLocalizations.of(context).cloudBrokenLinkDesc,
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
                  icon: CuIcons.cloudUpload,
                  label: AppLocalizations.of(context).cloudRecreateUploadBtn,
                  enabled: _busy == null && _isLoggedIn,
                  onTap: (_busy == null && _isLoggedIn)
                      ? () => unawaited(_recreateFromStale())
                      : null,
                ),
                if (!local.isDefaultProfile)
                  CuButton(
                    kind: CuButtonKind.plain,
                    icon: CuIcons.folder,
                    label: AppLocalizations.of(context).cloudBindOtherSlotBtn,
                    enabled: _busy == null && _isLoggedIn,
                    onTap: (_busy == null && _isLoggedIn)
                        ? () => unawaited(_showBindWizardDialog())
                        : null,
                  ),
                CuButton(
                  kind: CuButtonKind.quiet,
                  icon: CuIcons.linkOff,
                  label: AppLocalizations.of(context).cloudClearBrokenLinkBtn,
                  enabled: _busy == null,
                  onTap: _busy == null
                      ? () async {
                          if (local.isDefaultProfile) {
                            try {
                              await CloudSaveService.discardProfileBinding(
                                'default',
                              );
                              if (!mounted) return;
                              await _reload();
                            } catch (error) {
                              if (!mounted) return;
                              addNotice(
                                icon: CuIcons.error,
                                title: AppL10n.current.cloudUnlinkFailedTitle,
                                content: describeMdtbbsError(error),
                              );
                            }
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
    final rawRemaining = (used == null || limit == null) ? null : limit - used;
    final displayRemaining = rawRemaining == null
        ? null
        : (rawRemaining < 0 ? 0 : rawRemaining);

    if (estimate == null && displayRemaining == null) return null;

    final secondaryStyle = textTheme.bodySmall?.copyWith(
      color: colors.itemSecondary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final estimateText = estimate == null
        ? (displayRemaining == null
            ? ''
            : AppLocalizations.of(context)
                .cloudQuotaRemaining(formatBytes(displayRemaining)))
        : AppLocalizations.of(context).cloudEstimateUpload(formatBytes(estimate.bytes), estimate.fileCount, estimate.modCount == 0 ? '' : AppLocalizations.of(context).cloudEstimateModsSuffix(estimate.modCount));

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
        '${AppLocalizations.of(context).cloudQuotaUsedFull(formatBytes(used), formatBytes(limit))} (${usedPercent.toStringAsFixed(1)}%)';
    final tooBig =
        estimate != null && rawRemaining != null && estimate.bytes > rawRemaining;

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
                label: AppLocalizations.of(context).cloudQuotaUsedShort,
                key: VersionCloudSaveContent.quotaUsedFillKey,
              ),
              if (estBytes > 0)
                CuPercentBarSegment(
                  value: estBytes,
                  label: AppLocalizations.of(context).cloudEstimateShort,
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
              AppLocalizations.of(context).cloudQuotaOverflowWarn(formatBytes(displayRemaining!)),
              style: textTheme.bodySmall?.copyWith(color: colors.error),
            ),
        ],
      ),
    );
  }

}
