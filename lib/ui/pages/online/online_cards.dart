part of 'online_page.dart';

extension _OnlineCards on _OnlinePageState {
  // ── ① 顶部阻断 / 进行中提示区 ───────────────────────────────

  List<Widget> _buildTopNotices(MultiplayerState state, bool loggedIn) {
    final caps = state.capabilities;
    final retrySeconds = _retrySeconds(state);
    final canRetry =
        !state.startingProxy && (retrySeconds == null || retrySeconds <= 0);
    final session = state.session;
    final notices = <Widget>[
      if (!loggedIn)
        CuNotice(
          tone: CuNoticeTone.info,
          title: AppLocalizations.of(context).onlineNeedAccountTitle,
          text: AppLocalizations.of(context).onlineNeedAccountText,
        ),
      if (caps != null && (!caps.usable || !caps.relayEnabled))
        CuNotice(
          tone: CuNoticeTone.warning,
          title: AppLocalizations.of(context).onlineServiceDownTitle,
          text: caps.usable ? AppLocalizations.of(context).onlineRelayDownText : AppLocalizations.of(context).onlineFeatureClosedText,
        ),
      if (state.reconnecting)
        CuNotice(
          tone: CuNoticeTone.warning,
          title: AppLocalizations.of(context).onlineReconnectingTitle,
          text: AppLocalizations.of(context).onlineReconnectAttempt(state.reconnectAttempt, _retrySuffix(state)),
        ),
      if (state.proxyError != null)
        CuNotice(
          tone: CuNoticeTone.danger,
          title: AppLocalizations.of(context).onlineChannelErrorTitle,
          text: '${state.proxyError!}${_retrySuffix(state)}',
          action: CuButton(
            kind: CuButtonKind.quiet,
            icon: CuIcons.refresh,
            label: retrySeconds != null && retrySeconds > 0
                ? AppLocalizations.of(context).onlineRetryAfterSec(retrySeconds)
                : AppLocalizations.of(context).commonRetry,
            enabled: canRetry,
            onTap: canRetry ? () => unawaited(_mp.retryProxy()) : null,
          ),
        )
      else if (state.heartbeatFailures > 0)
        CuNotice(
          tone: CuNoticeTone.warning,
          title: AppLocalizations.of(context).onlineNetworkUnstableTitle,
          text: AppLocalizations.of(context).onlineHeartbeatFailText(state.heartbeatFailures),
        ),
      if (session?.status == 'closing' || session?.status == 'expired')
        CuNotice(
          tone: CuNoticeTone.warning,
          title: session!.status == 'closing' ? AppLocalizations.of(context).onlineRoomClosingTitle : AppLocalizations.of(context).onlineRoomExpiredTitle,
          text: AppLocalizations.of(context).onlineRoomClosedHint,
        ),
      if (state.lastMessage != null)
        CuNotice(
          tone: state.lastMessageIsError
              ? CuNoticeTone.danger
              : CuNoticeTone.info,
          text: state.lastMessage!,
          onClose: _mp.clearMessage,
        ),
      if (LanLinkService.instance.isJoined)
        CuNotice(
          tone: CuNoticeTone.note,
          icon: Icons.cable_rounded,
          title: AppLocalizations.of(context).onlineLanLinkJoinedTitle,
          text: _lanLinkSummary(),
          action: CuButton(
            kind: CuButtonKind.plain,
            icon: CuIcons.linkOff,
            label: AppLocalizations.of(context).onlineLanLinkLeave,
            onTap: () => unawaited(_leaveLanLink()),
          ),
        ),
    ];
    return notices;
  }

  String _lanLinkSummary() {
    final room = LanLinkService.instance.activeRoom;
    final name = room == null || room.displayName.isEmpty
        ? AppL10n.current.onlineLanLinkRoomFallback
        : room.displayName;
    return AppL10n.current.onlineLanLinkLocalBridge(room?.code ?? '', name, LanLinkService.instance.localAddress);
  }

  // ── ② 核心状态主控卡 ──────────────────────────────────────

  Widget _buildMasterCard(MultiplayerState state, _OnlineStage stage) {
    return _buildSectionCard(
      slot: 1,
      enterKey: 'status',
      title: AppLocalizations.of(context).homeBoardOnlineStatus,
      subtitle: AppLocalizations.of(context).onlineStatusSubtitle,
      children: [_buildStatusBlock(state, stage)],
    );
  }

  /// 页面分段的统一卡壳：与 `VersionSettingCard` 同一套视觉（标题在卡外、卡面底 +
  /// 12 圆角 + 1px 描边 + 卡内分割线内衬），区别只在页面自己控制 [StageItem]
  /// 的槽位与 Key，让四段走路由舞台的 0/1/2/3 错峰
  Widget _buildSectionCard({
    required int slot,
    required String enterKey,
    required String title,
    String? subtitle,
    required List<Widget> children,
    Set<int>? dividerAfter,
  }) {
    final decorated = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      // 与 VersionSettingCard 相同：只在这些下标之后补一条带内衬的 1px 线
      if (i > 0 && (dividerAfter?.contains(i - 1) ?? false)) {
        decorated.add(_buildCardDivider());
      }
      decorated.add(children[i]);
    }
    final card = CuContentPanel(
      title: title,
      subtitle: subtitle,
      margin: EdgeInsets.zero,
      children: decorated,
    );
    return StageItem(
      key: ValueKey('online-section-$enterKey'),
      slot: slot,
      transitionBuilder: StageTransitions.depthSlide(
        enterBegin: 0.98,
        exitEnd: 0.985,
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.block),
        child: card,
      ),
    );
  }

  /// 卡内语义分割线：1px 线 + 上下各 4 内衬（与 VersionSettingCard 的卡内线同参）
  Widget _buildCardDivider() {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.tight),
      child: SizedBox(
        height: AppBorderWidth.hairline,
        width: double.infinity,
        child: ColoredBox(color: colors.border),
      ),
    );
  }

  /// 状态主控卡内层的凹槽块：状态头 + 该状态唯一的主行动
  ///
  /// 整块（头 + 体）包在状态段的 [SectionStage] 里：状态切换只在这里播轻量过渡，
  /// 页面其它三段与路由入场不受影响
  Widget _buildStatusBlock(MultiplayerState state, _OnlineStage stage) {
    final colors = AppColors.of(context);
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = _isCompactWidth(
            context,
            constraints.maxWidth,
            threshold: 620,
          );
          final content = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.group,
            children: [
              _buildStatusHeader(state, stage),
              switch (stage) {
                _OnlineStage.signedOut => _buildSignedOutBody(compact),
                _OnlineStage.idle => _buildIdleBody(state, compact),
                _OnlineStage.creating => _buildLoadingBox(
                  state.resuming || state.waitingForSession
                      ? AppLocalizations.of(context).onlineRestoringRoom
                      : AppLocalizations.of(context).onlineCreatingRoom,
                ),
                _OnlineStage.joining => _buildLoadingBox(AppLocalizations.of(context).onlineJoiningRoom),
                _OnlineStage.hosting ||
                _OnlineStage.guesting => _buildRoomBody(state, compact),
              },
            ],
          );
          return SectionStage.section(
            key: const ValueKey('online-stage-section'),
            stageId: 'online-stage-${stage.name}',
            direction: StageDirection.none,
            parentSlotOffset: 1,
            animateHeight: true,
            clipContent: true,
            child: StageItem(
              slot: 0,
              transitionBuilder: StageTransitions.fadeScale(
                begin: 0.98,
                exitEnd: 0.99,
              ),
              child: content,
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatusHeader(MultiplayerState state, _OnlineStage stage) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final inRoom =
        stage == _OnlineStage.hosting || stage == _OnlineStage.guesting;
    final refreshing = state.refreshingPeers;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.group,
      children: [
        Container(
          width: AppControlHeight.standard,
          height: AppControlHeight.standard,
          decoration: BoxDecoration(
            color: colors.cardBackground,
            borderRadius: AppRadius.itemShape,
            border: Border.all(
              color: colors.border,
              width: AppBorderWidth.hairline,
            ),
          ),
          child: Icon(
            _stageIcon(stage),
            size: AppIconSize.item,
            color: stage == _OnlineStage.signedOut
                ? colors.itemSecondary
                : colors.accentText,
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
                    _stageTitle(state, stage),
                    style: textTheme.titleSmall?.copyWith(
                      color: colors.itemPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  ..._buildStatusBadges(state, stage),
                ],
              ),
              Text(
                _stageDescription(state, stage),
                style: textTheme.bodySmall?.copyWith(
                  color: colors.itemSecondary,
                ),
              ),
            ],
          ),
        ),
        if (inRoom)
          CuIconButton(
            icon: CuIcons.refresh,
            iconSize: AppIconSize.item,
            hint: AppLocalizations.of(context).onlineRefreshRoomHint,
            enabled: !refreshing,
            onTap: refreshing ? null : () => unawaited(_refreshRoom()),
          ),
      ],
    );
  }

  List<Widget> _buildStatusBadges(MultiplayerState state, _OnlineStage stage) {
    final status = state.session?.status;
    return [
      if (stage == _OnlineStage.hosting)
        CuBadge(label: AppLocalizations.of(context).onlineRoleHost, tone: CuBadgeTone.accent),
      if (stage == _OnlineStage.guesting)
        CuBadge(label: AppLocalizations.of(context).onlineRoleMember, tone: CuBadgeTone.neutral),
      if (stage == _OnlineStage.creating || stage == _OnlineStage.joining)
        CuBadge(label: AppLocalizations.of(context).onlineStatusActive, tone: CuBadgeTone.note),
      if (status == 'closing' || status == 'expired')
        CuBadge(
          label: status == 'closing' ? AppLocalizations.of(context).onlineStatusClosing : AppLocalizations.of(context).onlineStatusExpired,
          tone: CuBadgeTone.danger,
        ),
    ];
  }

  Widget _buildLoadingBox(String message) {
    if (!MediaQuery.disableAnimationsOf(context)) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.section),
        child: CuLoadingState(message: message),
      );
    }
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Row(
      spacing: AppSpacing.related,
      children: [
        SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            value: 0.72,
            strokeWidth: 2,
            color: colors.interactive,
          ),
        ),
        Expanded(
          child: Text(
            message,
            style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
          ),
        ),
      ],
    );
  }

  // ── ②-未登录 ──────────────────────────────────────────────

  Widget _buildSignedOutBody(bool compact) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.group,
      children: [
        Text(
          AppLocalizations.of(context).onlineSignedOutPrompt,
          style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
        ),
        _buildActionArea(
          compact: compact,
          primary: CuButton(
            kind: CuButtonKind.solid,
            size: CuButtonSize.large,
            icon: CuIcons.accountCircle,
            label: AppLocalizations.of(context).friendsGoSignIn,
            expanded: compact,
            onTap: () => Navigator.pushNamed(context, accountPageRouteKey),
          ),
          secondary: [
            CuButton(
              kind: CuButtonKind.plain,
              icon: Icons.cable_rounded,
              label: AppLocalizations.of(context).onlineLanLinkJoin,
              onTap: () => unawaited(_showLanLinkJoin()),
            ),
          ],
        ),
      ],
    );
  }

  // ── ②-空闲（建房 / 加入 / LanLink） ───────────────────────

  Widget _buildIdleBody(MultiplayerState state, bool compact) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.group,
      children: [
        // 入口分段是页内主分段，但宽布局下不拉满整张卡
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: compact ? double.infinity : 480,
            ),
            child: CuSegment(
              options: [AppLocalizations.of(context).onlineTabCreate, AppLocalizations.of(context).onlineTabJoin, 'LanLink'],
              value: _mode.index,
              onChanged: (index) {
                if (index == _mode.index) return;
                final forward = index > _mode.index;
                _setState(() {
                  _modeDirection = StageDirection.step(
                    forward: forward,
                    horizontal: true,
                  );
                  _mode = _OnlineMode.values[index];
                });
              },
            ),
          ),
        ),
        SectionStage.section(
          key: const ValueKey('online-mode-section'),
          stageId: 'online-mode-${_mode.name}',
          direction: _modeDirection,
          animateHeight: false,
          clipContent: true,
          child: StageItem(
            slot: 0,
            transitionBuilder: StageTransitions.fadeSlide(),
            child: switch (_mode) {
              _OnlineMode.create => _buildCreateForm(state, compact),
              _OnlineMode.join => _buildJoinForm(state, compact),
              _OnlineMode.lanlink => _buildLanLinkForm(compact),
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCreateForm(MultiplayerState state, bool compact) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final caps = state.capabilities;
    final approvalSupported = caps?.requireApprovalSupported ?? true;
    final presetIndex = _roomPresets.indexWhere(
      (preset) =>
          preset.visibility == _visibility && preset.joinPolicy == _joinPolicy,
    );
    final l10n = AppLocalizations.of(context);
    String presetLabelOf(({String label, String visibility, String joinPolicy}) preset) =>
        switch (preset.visibility) {
          'private' => l10n.onlinePresetInviteOnly,
          'friends' => l10n.onlinePresetFriends,
          'public' => l10n.onlinePresetPublic,
          _ => preset.label,
        };
    final presetLabels = [
      for (final preset in _roomPresets) presetLabelOf(preset),
      if (presetIndex < 0) l10n.commonCustom,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.group,
      children: [
        CuTextField(
          controller: _roomNameController,
          label: AppLocalizations.of(context).onlineRoomNameLabel,
          hint: AppLocalizations.of(context).onlineRoomNameHint,
        ),
        _buildSettingRow(
          title: AppLocalizations.of(context).onlineMaxPlayersTitle,
          description: AppLocalizations.of(context).onlineMaxPlayersDesc,
          controlWidth: 220,
          control: CuSelect<int>(
            expanded: true,
            options: [
              for (final count in _maxPlayerChoices)
                CuSelectOption(value: count, label: AppLocalizations.of(context).onlinePlayerCountOption(count)),
            ],
            value: _maxPlayers,
            onChanged: (value) => _setState(() => _maxPlayers = value),
          ),
        ),
        _buildSettingRow(
          title: AppLocalizations.of(context).onlineApprovalTitle,
          description: approvalSupported
              ? (_requireApproval
                    ? AppLocalizations.of(context).onlineApprovalOnDesc
                    : AppLocalizations.of(context).onlineApprovalOffDesc)
              : AppLocalizations.of(context).onlineApprovalUnsupported,
          control: CuSwitch(
            value: _requireApproval,
            enabled: approvalSupported,
            onChanged: approvalSupported
                ? (value) => _setState(() => _requireApproval = value)
                : null,
          ),
        ),
        Text(
          AppLocalizations.of(context).onlineJoinPresetLabel,
          style: textTheme.labelMedium?.copyWith(color: colors.itemSecondary),
        ),
        // 宽布局给表单分段固定占宽，别让三格预设拉满整张卡
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: compact ? double.infinity : 380,
            ),
            child: CuSegment(
              options: presetLabels,
              value: presetIndex < 0 ? _roomPresets.length : presetIndex,
              onChanged: (index) {
                if (index >= _roomPresets.length) return;
                final preset = _roomPresets[index];
                _setState(() {
                  _visibility = preset.visibility;
                  _joinPolicy = preset.joinPolicy;
                });
              },
            ),
          ),
        ),
        Text(
          _presetDescription(),
          style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
        ),
        _buildAdvancedBlock(caps),
        _buildActionArea(
          compact: compact,
          primary: CuButton(
            kind: CuButtonKind.solid,
            size: CuButtonSize.large,
            icon: CuIcons.add,
            label: AppLocalizations.of(context).onlineTabCreate,
            expanded: compact,
            onTap: () => unawaited(_createRoom()),
          ),
          secondary: [
            CuButton(
              kind: CuButtonKind.quiet,
              icon: CuIcons.refresh,
              label: AppLocalizations.of(context).onlineReloadCaps,
              onTap: () => unawaited(_mp.loadCapabilities(force: true)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildJoinForm(MultiplayerState state, bool compact) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.group,
      children: [
        CuTextField(
          controller: _joinCodeController,
          focusNode: _joinCodeFocusNode,
          label: AppLocalizations.of(context).onlineRoomCodeLabel,
          hint: AppLocalizations.of(context).onlineRoomCodeHint,
          error: _joinCodeError,
          enabled: !state.joining,
          onSubmitted: (_) => unawaited(_joinByCode()),
        ),
        Text(
          AppLocalizations.of(context).onlineJoinHint,
          style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
        ),
        _buildActionArea(
          compact: compact,
          primary: CuButton(
            kind: CuButtonKind.solid,
            size: CuButtonSize.large,
            icon: CuIcons.login,
            label: AppLocalizations.of(context).onlineTabJoin,
            expanded: compact,
            enabled: !state.joining,
            onTap: state.joining ? null : () => unawaited(_joinByCode()),
          ),
          secondary: [
            CuButton(
              kind: CuButtonKind.plain,
              icon: Icons.content_paste_rounded,
              label: AppLocalizations.of(context).onlinePasteCode,
              enabled: !state.joining,
              onTap: state.joining ? null : () => unawaited(_pasteJoinCode()),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLanLinkForm(bool compact) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.group,
      children: [
        Text(
          AppLocalizations.of(context).onlineLanLinkDesc,
          style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
        ),
        _buildActionArea(
          compact: compact,
          primary: CuButton(
            kind: CuButtonKind.solid,
            size: CuButtonSize.large,
            icon: Icons.cable_rounded,
            label: AppLocalizations.of(context).onlineLanLinkJoin,
            expanded: compact,
            onTap: () => unawaited(_showLanLinkJoin()),
          ),
        ),
      ],
    );
  }

  /// 高级选项：默认收起，展开后是可见范围与加入方式两个正交下拉
  Widget _buildAdvancedBlock(MdtbbsMultiplayerCapabilities? caps) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildExpandHeader(
          icon: CuIcons.tune,
          label: _advancedExpanded ? AppLocalizations.of(context).onlineCollapseAdvanced : AppLocalizations.of(context).onlineExpandAdvanced,
          expanded: _advancedExpanded,
          onTap: () => _setState(() => _advancedExpanded = !_advancedExpanded),
        ),
        CuExpand(
          expanded: _advancedExpanded,
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.related),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.group,
              children: [
                if (caps == null)
                  Text(
                    AppLocalizations.of(context).onlineLoadingCaps,
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.itemHint,
                    ),
                  )
                else ...[
                  _buildSettingRow(
                    title: AppLocalizations.of(context).onlineVisibilityTitle,
                    description: AppLocalizations.of(context).onlineVisibilityDesc,
                    controlWidth: 220,
                    control: CuSelect<String>(
                      expanded: true,
                      options: [
                        for (final value in caps.visibility)
                          CuSelectOption(
                            value: value,
                            label: _visibilityLabel(value),
                          ),
                      ],
                      value: _effectiveVisibility(caps),
                      onChanged: (value) =>
                          _setState(() => _visibility = value),
                    ),
                  ),
                  _buildSettingRow(
                    title: AppLocalizations.of(context).onlineJoinPolicyTitle,
                    description: AppLocalizations.of(context).onlineJoinPolicyDesc,
                    controlWidth: 220,
                    control: CuSelect<String>(
                      expanded: true,
                      options: [
                        for (final value in caps.joinPolicies)
                          CuSelectOption(
                            value: value,
                            label: _joinPolicyLabel(value),
                          ),
                      ],
                      value: _effectiveJoinPolicy(caps),
                      onChanged: (value) =>
                          _setState(() => _joinPolicy = value),
                    ),
                  ),
                  Text(
                    AppLocalizations.of(context).onlineOrthoHint,
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.itemHint,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── ②-房间中（房主 / 房客） ───────────────────────────────

  Widget _buildRoomBody(MultiplayerState state, bool compact) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final session = state.session!;
    final isOwner = state.self?.role == 'owner';
    final code = state.joinCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.group,
      children: [
        _buildJoinCodeBlock(state, compact),
        Wrap(
          spacing: AppSpacing.related,
          runSpacing: AppSpacing.tight,
          children: [
            CuBadge(
              label: _roomPlayerLabel(state),
              tone: CuBadgeTone.neutral,
            ),
            CuBadge(
              label: _visibilityLabel(session.visibility),
              tone: CuBadgeTone.neutral,
            ),
            CuBadge(
              label: _joinPolicyLabel(session.joinPolicy),
              tone: CuBadgeTone.note,
            ),
            if (session.requireApproval == true)
              CuBadge(label: AppLocalizations.of(context).onlineApprovalBadge, tone: CuBadgeTone.note),
          ],
        ),
        Text(
          _roomPhaseLabel(state),
          style: textTheme.bodySmall?.copyWith(
            color: state.proxyError != null
                ? colors.error
                : state.proxyRunning
                ? colors.accentText
                : colors.itemSecondary,
          ),
        ),
        Text(
          _gameHint(state),
          style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
        ),
        _buildActionArea(
          compact: compact,
          primary: CuButton(
            kind: CuButtonKind.solid,
            size: CuButtonSize.large,
            icon: CuIcons.play,
            label: AppLocalizations.of(context).onlineLaunchCurrentGame,
            expanded: compact,
            onTap: () => unawaited(_launchCurrentGame()),
          ),
          secondary: [
            if (isOwner)
              CuButton(
                kind: CuButtonKind.plain,
                icon: CuIcons.personAdd,
                label: AppLocalizations.of(context).onlineInviteFriends,
                onTap: () => unawaited(_showInviteDialog()),
              ),
            if (code != null)
              CuButton(
                kind: CuButtonKind.plain,
                icon: CuIcons.share,
                label: AppLocalizations.of(context).onlineShareRoom,
                onTap: () => unawaited(_copy(_shareText(state), AppLocalizations.of(context).onlineShareRoomLabel)),
              ),
            if (state.proxyError != null)
              CuButton(
                kind: CuButtonKind.quiet,
                icon: CuIcons.copy,
                label: AppLocalizations.of(context).onlineCopyDiag,
                onTap: () =>
                    unawaited(_copy(_diagnostics(state), AppLocalizations.of(context).onlineDiagLabel)),
              ),
            if (isOwner && state.proxyError != null)
              CuButton(
                kind: CuButtonKind.quiet,
                icon: Icons.restart_alt,
                label: AppLocalizations.of(context).onlineRebuildRoom,
                enabled: !state.leaving,
                onTap: state.leaving
                    ? null
                    : () => unawaited(_rebuildRoom()),
              ),
            CuButton(
              kind: CuButtonKind.solid,
              danger: true,
              icon: isOwner
                  ? Icons.stop_circle_outlined
                  : CuIcons.logout,
              label: isOwner
                  ? (state.leaving ? AppLocalizations.of(context).onlineClosingRoom : AppLocalizations.of(context).onlineCloseRoom)
                  : (state.leaving ? AppLocalizations.of(context).onlineLeavingRoom : AppLocalizations.of(context).onlineLeaveRoom),
              enabled: !state.leaving,
              onTap: state.leaving
                  ? null
                  : () => unawaited(
                      isOwner ? _confirmCloseRoom() : _leaveRoom(),
                    ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildJoinCodeBlock(MultiplayerState state, bool compact) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final code = state.joinCode;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.group,
        vertical: AppSpacing.related,
      ),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: AppRadius.controlShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: Row(
        spacing: AppSpacing.related,
        children: [
          Icon(
            Icons.vpn_key_outlined,
            size: AppIconSize.item,
            color: colors.itemHint,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.inline,
              children: [
                Text(
                  AppLocalizations.of(context).onlineRoomCodeLabel,
                  style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
                ),
                if (code == null)
                  Text(
                    state.inSession
                        ? AppLocalizations.of(context).onlineNoCodeVisibility
                        : AppLocalizations.of(context).onlineCodeAfterStart,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.itemSecondary,
                    ),
                  )
                else
                  CuPressable(
                    onTap: () => unawaited(_copy(code, AppLocalizations.of(context).onlineRoomCodeLabel)),
                    borderRadius: AppRadius.itemShape,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.tight,
                      vertical: AppSpacing.inline,
                    ),
                    child: Text(
                      code,
                      style:
                          (compact
                                  ? textTheme.headlineSmall
                                  : textTheme.displaySmall)
                              ?.copyWith(
                                color: colors.accentText,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 2,
                              ),
                    ),
                  ),
              ],
            ),
          ),
          if (code != null)
            CuButton(
              kind: CuButtonKind.quiet,
              size: CuButtonSize.compact,
              icon: CuIcons.copy,
              label: AppLocalizations.of(context).commonCopy,
              onTap: () => unawaited(_copy(code, AppLocalizations.of(context).onlineRoomCodeLabel)),
            ),
        ],
      ),
    );
  }

  // ── ③ 成员 / 加入申请 / 邀请列表卡 ─────────────────────────

  Widget _buildListCard(MultiplayerState state, bool loggedIn) {
    final tabs = _listTabs(state);
    final resolvedIndex = tabs.indexOf(_listTab);
    final tabIndex = resolvedIndex >= 0 ? resolvedIndex : 0;
    return _buildSectionCard(
      slot: 2,
      enterKey: 'list',
      title: state.inSession ? AppLocalizations.of(context).onlineMembersInvitesTitle : AppLocalizations.of(context).onlineReceivedInvitesTitle,
      subtitle: state.inSession ? AppLocalizations.of(context).onlineMembersInvitesSub : AppLocalizations.of(context).onlineReceivedInvitesSub,
      dividerAfter: const {0},
      children: [
        _buildListHeader(state, loggedIn, tabs, tabIndex),
        // 子列表切段舞台：只有用户主动切段才换 stageId（epoch 自增），
        // 窗口 resize / 状态变化不重播
        SectionStage.section(
          key: const ValueKey('online-list-section'),
          stageId: 'online-list-$_listEpoch',
          direction: _listDirection,
          parentSlotOffset: 2,
          animateInitial: true,
          animateHeight: true,
          clipContent: true,
          child: _buildListBody(state, loggedIn, tabs[tabIndex]),
        ),
      ],
    );
  }

  Widget _buildListHeader(
    MultiplayerState state,
    bool loggedIn,
    List<_OnlineListTab> tabs,
    int tabIndex,
  ) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final tab = tabs[tabIndex];
    final loading = switch (tab) {
      _OnlineListTab.members => state.refreshingPeers,
      _OnlineListTab.requests => state.loadingJoinRequests,
      _OnlineListTab.invites => state.loadingInvites,
    };
    final onRefresh = switch (tab) {
      _OnlineListTab.members => () => unawaited(_refreshRoom()),
      _OnlineListTab.requests => () =>
          unawaited(_mp.refreshJoinRequests(announce: true)),
      _OnlineListTab.invites => () =>
          unawaited(_mp.refreshInvites(announce: true)),
    };
    final segmentOrLabel = tabs.length > 1
        ? CuSegment(
            options: [for (final item in tabs) _listTabLabel(item, state)],
            value: tabIndex,
            onChanged: (index) {
              if (tabs[index] == _listTab) return;
              final forward = index > tabIndex;
              _setState(() {
                _listDirection = StageDirection.step(
                  forward: forward,
                  horizontal: true,
                );
                _listTab = tabs[index];
                _listEpoch++;
              });
            },
          )
        : Text(
            _listTabLabel(tab, state),
            style: textTheme.bodyMedium?.copyWith(
              color: colors.itemSecondary,
            ),
          );
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = _isCompactWidth(
          context,
          constraints.maxWidth,
          threshold: 540,
        );
        return Row(
          spacing: AppSpacing.related,
          children: [
            // 窄布局分段撑满剩余宽度；宽布局给固定占宽，别让三格分段拉满整张卡
            if (compact)
              Expanded(child: segmentOrLabel)
            else ...[
              SizedBox(width: 300, child: segmentOrLabel),
              const Spacer(),
            ],
            CuIconButton(
              icon: CuIcons.refresh,
              iconSize: AppIconSize.item,
              hint: AppLocalizations.of(context).onlineRefreshListHint,
              enabled: loggedIn && !loading,
              onTap: loggedIn && !loading ? onRefresh : null,
            ),
          ],
        );
      },
    );
  }

  Widget _buildListBody(
    MultiplayerState state,
    bool loggedIn,
    _OnlineListTab tab,
  ) {
    if (!loggedIn) {
      return _buildEmpty(
        icon: CuIcons.mail,
        title: AppLocalizations.of(context).onlineInvitesSignInTitle,
        message: AppLocalizations.of(context).onlineInvitesSignInMsg,
      );
    }
    return switch (tab) {
      _OnlineListTab.members => _buildMemberList(state),
      _OnlineListTab.requests => _buildJoinRequestList(state),
      _OnlineListTab.invites => _buildInviteList(state),
    };
  }

  Widget _buildEmpty({
    required IconData icon,
    required String title,
    String? message,
  }) {
    return StageItem(
      slot: 0,
      transitionBuilder: StageTransitions.fadeSlide(),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.section),
        child: CuEmptyState(icon: icon, title: title, message: message),
      ),
    );
  }

  Widget _buildMemberList(MultiplayerState state) {
    if (state.peers.isEmpty) {
      return _buildEmpty(
        icon: CuIcons.community,
        title: AppLocalizations.of(context).onlineNoMembersTitle,
        message: AppLocalizations.of(context).onlineNoMembersMsg,
      );
    }
    return CuCollectionView<MdtbbsPeer>(
      items: state.peers,
      mode: CuCollectionViewMode.list,
      listWrappedInCard: false,
      lazy: false,
      stageKey: const ValueKey('online-members'),
      cardBuilder: (context, peer, index) => _buildPeerRow(state, peer),
      rowBuilder: (context, peer, index) => _buildPeerRow(state, peer),
    );
  }

  Widget _buildJoinRequestList(MultiplayerState state) {
    if (state.joinRequests.isEmpty) {
      return _buildEmpty(
        icon: Icons.how_to_reg_outlined,
        title: AppLocalizations.of(context).onlineNoRequestsTitle,
        message: AppLocalizations.of(context).onlineNoRequestsMsg,
      );
    }
    return CuCollectionView<MdtbbsJoinRequest>(
      items: state.joinRequests,
      mode: CuCollectionViewMode.list,
      listWrappedInCard: false,
      lazy: false,
      stageKey: const ValueKey('online-join-requests'),
      cardBuilder: (context, request, index) =>
          _buildJoinRequestRow(state, request),
      rowBuilder: (context, request, index) =>
          _buildJoinRequestRow(state, request),
    );
  }

  Widget _buildInviteList(MultiplayerState state) {
    if (state.invites.isEmpty) {
      return _buildEmpty(
        icon: CuIcons.mail,
        title: AppLocalizations.of(context).onlineNoInvitesTitle,
        message: AppLocalizations.of(context).onlineNoInvitesMsg,
      );
    }
    return CuCollectionView<MdtbbsInvite>(
      items: state.invites,
      mode: CuCollectionViewMode.list,
      listWrappedInCard: false,
      lazy: false,
      stageKey: const ValueKey('online-invites'),
      cardBuilder: (context, invite, index) => _buildInviteRow(state, invite),
      rowBuilder: (context, invite, index) => _buildInviteRow(state, invite),
    );
  }

  Widget _buildPeerRow(MultiplayerState state, MdtbbsPeer peer) {
    final isSelf = state.self?.peerId == peer.peerId;
    final active = peer.status == 'active';
    final friend = _isFriend(peer.userId);
    // 非好友又没资料：先拉一次公开资料，把名字显示出来
    if (!isSelf && !friend) _ensurePeerProfile(peer.userId);
    final known = _peerName(peer.userId);
    final name = isSelf ? AppLocalizations.of(context).onlineSelfLabel : (known ?? AppLocalizations.of(context).friendsUserFallback(peer.userId));
    final requested = _friendRequestSent.contains(peer.userId);
    return CuListTile(
      leading: UserAvatar(
        url: _peerAvatarUrl(peer.userId, isSelf: isSelf),
        size: 28,
        fallbackIcon: active ? CuIcons.person : Icons.person_off_outlined,
      ),
      title: Text(name),
      subtitle: Text(peer.role == 'owner' ? AppLocalizations.of(context).onlineRoleHost : AppLocalizations.of(context).onlineRoleMember),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.related,
        children: [
          if (!isSelf && !friend)
            CuButton(
              kind: CuButtonKind.plain,
              size: CuButtonSize.compact,
              icon: CuIcons.personAdd,
              label: requested ? AppLocalizations.of(context).onlineRequestSent : AppLocalizations.of(context).onlineAddFriend,
              enabled: !requested,
              onTap: requested
                  ? null
                  : () => unawaited(_addPeerAsFriend(peer.userId)),
            ),
          CuBadge(
            label: _peerStatusLabel(peer.status),
            tone: active ? CuBadgeTone.success : CuBadgeTone.neutral,
          ),
        ],
      ),
    );
  }

  Widget _buildJoinRequestRow(
    MultiplayerState state,
    MdtbbsJoinRequest request,
  ) {
    final busy = state.busyJoinRequestId == request.requestId;
    final createdAt = DateTime.tryParse(request.createdAt ?? '')?.toLocal();
    return CuListTile(
      leading: UserAvatar(
        url: request.avatarUrl,
        size: 28,
        fallbackIcon: CuIcons.person,
      ),
      title: Text(request.displayName),
      subtitle: Text(
        createdAt == null ? AppLocalizations.of(context).onlineAppliedDefault : AppLocalizations.of(context).onlineAppliedAgo(timeSince(createdAt)),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.related,
        children: [
          CuButton(
            kind: CuButtonKind.plain,
            size: CuButtonSize.compact,
            label: AppLocalizations.of(context).commonDecline,
            enabled: !busy,
            onTap: busy
                ? null
                : () => unawaited(_mp.rejectJoinRequest(request.requestId)),
          ),
          CuButton(
            kind: CuButtonKind.solid,
            size: CuButtonSize.compact,
            label: busy ? AppLocalizations.of(context).notifyProcessing : AppLocalizations.of(context).commonAccept,
            enabled: !busy,
            onTap: busy
                ? null
                : () => unawaited(_mp.approveJoinRequest(request.requestId)),
          ),
        ],
      ),
    );
  }

  Widget _buildInviteRow(MultiplayerState state, MdtbbsInvite invite) {
    final busy = state.busyInviteId == invite.inviteId;
    final name = invite.session?.activityName?.trim();
    final roomLabel = name == null || name.isEmpty ? AppLocalizations.of(context).onlineRoomFallback : '[$name]';
    return CuListTile(
      leading: Icon(
        CuIcons.mail,
        size: AppIconSize.item,
      ),
      title: Text(AppLocalizations.of(context).onlineInvitedYouTo(invite.senderUserId, roomLabel)),
      subtitle: Text(AppLocalizations.of(context).onlineInviteValidity),
      trailing: CuButton(
        kind: CuButtonKind.plain,
        size: CuButtonSize.compact,
        icon: CuIcons.login,
        label: busy ? AppLocalizations.of(context).onlineJoiningRoom : AppLocalizations.of(context).friendsJoin,
        enabled: !busy,
        onTap: busy ? null : () => unawaited(_joinInvite(invite)),
      ),
    );
  }

  // ── ④ 低频说明与规则折叠卡 ─────────────────────────────────

  Widget _buildMoreCard() {
    return _buildSectionCard(
      slot: 3,
      enterKey: 'rules',
      title: AppLocalizations.of(context).onlineRulesTitle,
      subtitle: AppLocalizations.of(context).onlineRulesSub,
      dividerAfter: const {0},
      children: [
        _buildExpandHeader(
          icon: Icons.help_outline_rounded,
          label: _moreExpanded ? AppLocalizations.of(context).onlineCollapseRules : AppLocalizations.of(context).onlineExpandRules,
          expanded: _moreExpanded,
          onTap: () => _setState(() => _moreExpanded = !_moreExpanded),
        ),
        CuExpand(
          expanded: _moreExpanded,
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.related),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.group,
              children: [
                _buildRuleItem(
                  Icons.key_rounded,
                  AppLocalizations.of(context).onlineRule1,
                ),
                _buildRuleItem(
                  Icons.visibility_outlined,
                  AppLocalizations.of(context).onlineRule2,
                ),
                _buildRuleItem(
                  Icons.dns_outlined,
                  AppLocalizations.of(context).onlineRule3,
                ),
                _buildRuleItem(
                  CuIcons.tune,
                  AppLocalizations.of(context).onlineRule4,
                ),
                _buildRuleItem(
                  Icons.cable_rounded,
                  AppLocalizations.of(context).onlineRule5,
                ),
              ],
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

  // ── 通用构建件 ────────────────────────────────────────────

  /// 设置行封装：按真实可用宽度与屏幕档位自适应窄布局
  ///
  /// 下拉 / 分段这类可拉伸控件在单行布局下必须给定占宽，否则 Row 会把无界宽度传给控件
  Widget _buildSettingRow({
    required String title,
    String description = '',
    required Widget control,
    double? controlWidth,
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
          narrow: compact,
        );
      },
    );
  }

  /// 折叠区标题行：整行可点，箭头跟随展开态旋转
  Widget _buildExpandHeader({
    required IconData icon,
    required String label,
    required bool expanded,
    required VoidCallback onTap,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return CuPressable(
      borderRadius: AppRadius.itemShape,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.tight,
        vertical: AppSpacing.related,
      ),
      onTap: onTap,
      child: Row(
        spacing: AppSpacing.related,
        children: [
          Icon(icon, size: AppIconSize.inline + 2, color: colors.itemSecondary),
          Expanded(
            child: Text(
              label,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.itemPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          AnimatedRotation(
            turns: expanded ? 0.5 : 0,
            duration: duration,
            child: Icon(
              CuIcons.chevronDown,
              size: AppIconSize.item,
              color: colors.itemHint,
            ),
          ),
        ],
      ),
    );
  }

  /// 主行动 + 次要按钮：窄布局主行动撑满整行、次要折到下方；
  /// 宽布局整组右对齐（与云存档页的状态卡动作簇同一口径）
  Widget _buildActionArea({
    required bool compact,
    required Widget primary,
    List<Widget> secondary = const [],
  }) {
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.related,
        children: [
          primary,
          if (secondary.isNotEmpty)
            Wrap(
              spacing: AppSpacing.related,
              runSpacing: AppSpacing.related,
              children: secondary,
            ),
        ],
      );
    }
    if (secondary.isEmpty) {
      return Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: primary,
        ),
      );
    }
    return Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.related,
      runSpacing: AppSpacing.related,
      children: [primary, ...secondary],
    );
  }
}
