part of '../version_setting_page.dart';

extension _ModsViews on _ModsState {
  /// 顶部无框筛选工具栏：对齐版本选择页（页签 + Copper 过滤 + 搜索框 + 视图切换 + 操作）
  Widget _buildToolbar({
    required bool compact,
    required double availableWidth,
    required int enabledCount,
    required int disabledCount,
    required int updatableCount,
  }) {
    final updatableTab = updatableCount > 0 ? AppLocalizations.of(context).vsModsTabUpdatableCount(updatableCount) : AppLocalizations.of(context).vsModsTabUpdatable;
    final compactUpdatableTab = updatableCount > 0
        ? AppLocalizations.of(context).vsModsTabUpdatableCompactCount(updatableCount)
        : AppLocalizations.of(context).vsActionUpdate;
    final tabs = compact
        ? [AppLocalizations.of(context).commonAll, AppLocalizations.of(context).commonOn, AppLocalizations.of(context).commonOff, compactUpdatableTab]
        : [
            AppLocalizations.of(context).vsModsTabAllCount(_entries.length),
            AppLocalizations.of(context).vsModsTabEnabledCount(enabledCount),
            AppLocalizations.of(context).vsModsTabDisabledCount(disabledCount),
            updatableTab,
          ];

    final copperChip = CuChip(
      label: 'Copper',
      icon: CuIcons.copperLoader,
      selected: _copperOnly,
      onTap: _toggleCopperOnly,
    );

    final trailingControls = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.tight,
      children: [
        copperChip,
        if (!compact)
          HintLayer(
            hint: AppLocalizations.of(context).vsModsRefreshHint,
            child: CuIconButton(
              icon: CuIcons.refresh,
              size: 32,
              iconSize: 16,
              onTap: _loading ? null : _refreshMods,
            ),
          ),
      ],
    );

    final searchField = CuSearchField(
      controller: _searchController,
      focusNode: _searchFocusNode,
      hintText: compact ? AppLocalizations.of(context).vsModsSearchCompact : AppLocalizations.of(context).vsModsSearchFull,
      onChanged: (value) => _setState(() => _searchText = value.trim()),
      onSubmitted: (value) => _setState(() => _searchText = value.trim()),
    );

    final viewSwitch = CuViewModeSwitch(
      mode: _viewMode,
      onChanged: (mode) {
        if (mode == _viewMode) return;
        _setState(() => _viewMode = mode);
        unawaited(PageViewModeStore.write(PageViewModeKeys.versionMods, mode));
      },
    );

    final stackSearchRow = compact || availableWidth < 560;
    final actionControls = compact
        ? Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.tight,
            children: [
              CuIconButton(
                icon: _selectionMode
                    ? CuIcons.close
                    : CuIcons.checklist,
                selected: _selectionMode,
                size: AppControlHeight.standard,
                iconSize: AppIconSize.item,
                onTap: _selectionMode
                    ? _exitSelectionMode
                    : _enterSelectionMode,
              ),
              CuMenuButton(
                icon: CuIcons.moreHoriz,
                size: AppControlHeight.standard,
                items: [
                  CuMenuItem(
                    icon: CuIcons.add,
                    label: AppLocalizations.of(context).vsModsImportBtn,
                    onSelected: _importMods,
                  ),
                  if (isDesktop)
                    CuMenuItem(
                      icon: CuIcons.folder,
                      label: AppLocalizations.of(context).vsModsOpenFolderBtn,
                      onSelected: _openModsFolder,
                    ),
                  CuMenuItem(
                    icon: CuIcons.refresh,
                    label: AppLocalizations.of(context).vsModsRefreshBtn,
                    onSelected: _refreshMods,
                  ),
                ],
              ),
            ],
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.tight,
            children: [
              CuButton(
                kind: _selectionMode ? CuButtonKind.solid : CuButtonKind.plain,
                label: _selectionMode ? AppLocalizations.of(context).vsModsExitMultiSelect : AppLocalizations.of(context).vsModsMultiSelect,
                icon: _selectionMode
                    ? CuIcons.close
                    : CuIcons.checklist,
                onTap: _selectionMode
                    ? _exitSelectionMode
                    : _enterSelectionMode,
              ),
              CuButton(
                kind: CuButtonKind.plain,
                label: AppLocalizations.of(context).vsModsImportBtn,
                icon: CuIcons.add,
                onTap: _importMods,
              ),
              if (isDesktop)
                HintLayer(
                  hint: AppLocalizations.of(context).vsModsOpenFolderBtn,
                  child: CuIconButton(
                    icon: CuIcons.folder,
                    size: AppControlHeight.standard,
                    iconSize: 18,
                    onTap: _openModsFolder,
                  ),
                ),
            ],
          );

    final toolbar = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        CuTabBar(
          tabs: tabs,
          value: _category.index,
          onTap: (index) => _setCategory(_ModCategory.values[index]),
          trailing: compact ? null : trailingControls,
        ),
        if (stackSearchRow)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              searchField,
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: AppSpacing.tight,
                      runSpacing: AppSpacing.tight,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        viewSwitch,
                        if (compact) copperChip,
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.tight),
                  actionControls,
                ],
              ),
            ],
          )
        else
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(child: searchField),
              viewSwitch,
              actionControls,
            ],
          ),
      ],
    );

    return StageItem(
      slot: 0,
      animate: widget.animate,
      transitionBuilder: StageTransitions.fadeSlide(),
      child: toolbar,
    );
  }

  /// 原版模式联动提示条：启用 `--vanilla` 时提示 Copper 模组加载规则，支持一键关闭原版模式
  Widget _buildVanillaModeBanner({
    required bool compact,
    required int skippedEnabledCount,
  }) {
    final l10n = AppLocalizations.of(context);
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final accent = skippedEnabledCount > 0 ? colors.warning : colors.interactive;
    final icon = skippedEnabledCount > 0 ? CuIcons.warning : CuIcons.info;
    final message = skippedEnabledCount > 0
        ? l10n.vsModsVanillaBannerSkipped(skippedEnabledCount)
        : l10n.vsModsVanillaBanner;
    final actionBtn = CuButton(
      key: const ValueKey('vs_mods_disable_vanilla_btn'),
      kind: CuButtonKind.quiet,
      size: CuButtonSize.compact,
      label: l10n.vsModsDisableVanillaBtn,
      onTap: _disableVanillaModeFromMods,
    );

    return StageItem(
      slot: 1,
      animate: widget.animate,
      transitionBuilder: StageTransitions.fadeSlide(),
      child: Container(
        key: const ValueKey('vs_mods_vanilla_mode_banner'),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.group,
          vertical: AppSpacing.related,
        ),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.10),
          borderRadius: AppRadius.itemShape,
          border: Border.all(
            color: accent.withValues(alpha: 0.35),
            width: AppBorderWidth.hairline,
          ),
        ),
        child: compact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.tight,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.related,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Icon(icon, size: 18, color: accent),
                      ),
                      Expanded(
                        child: Text(
                          message,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.itemPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Align(alignment: Alignment.centerRight, child: actionBtn),
                ],
              )
            : Row(
                spacing: AppSpacing.related,
                children: [
                  Icon(icon, size: 18, color: accent),
                  Expanded(
                    child: Text(
                      message,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.itemPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  actionBtn,
                ],
              ),
      ),
    );
  }

  /// 异常提示条：仅在存在版本不兼容或冲突模组时自动浮现，可一键切换「只看异常」
  Widget _buildIssueStrip(int issueCount) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return StageItem(
      slot: 1,
      animate: widget.animate,
      transitionBuilder: StageTransitions.fadeSlide(),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.group,
          vertical: AppSpacing.related,
        ),
        decoration: BoxDecoration(
          color: colors.warning.withValues(alpha: 0.10),
          borderRadius: AppRadius.itemShape,
          border: Border.all(
            color: colors.warning.withValues(alpha: 0.35),
            width: AppBorderWidth.hairline,
          ),
        ),
        child: Row(
          spacing: AppSpacing.related,
          children: [
            Icon(CuIcons.warning, size: 18, color: colors.warning),
            Expanded(
              child: Text(
                AppLocalizations.of(context).vsModsIssueBanner(issueCount),
                style: textTheme.bodySmall?.copyWith(
                  color: colors.itemPrimary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            CuChip(
              label: AppLocalizations.of(context).vsModsShowIssuesOnly,
              selected: _issueOnly,
              onTap: _toggleIssueOnly,
            ),
          ],
        ),
      ),
    );
  }

  /// 多视图集合展示区：外层数据舞台响应分类 / Copper / 异常筛选，内层 [CuCollectionView] 舞台独立响应卡片 / 列表视图切换
  Widget _buildCollectionStage({
    required bool compact,
    required List<_ModEntry> visible,
    required int enabledCount,
    required bool hasVanillaBanner,
    required bool hasIssueStrip,
  }) {
    final stage = CuCollectionView<_ModEntry>(
      items: visible,
      mode: _viewMode,
      loading: _loading,
      cardMinWidth: 300,
      maxColumns: 3,
      stageKey: ValueKey('mods-view-${_viewMode.name}-$_loading'),
      stageDirection: StageDirection.vertical,
      header: _buildCollectionHeader(
        compact: compact,
        enabledCount: enabledCount,
      ),
      empty: _buildEmptyState(hasAnyMods: _entries.isNotEmpty),
      skeletonBuilder: (context, _, _) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.block * 2),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.related,
            children: [
              const DotMatrixLoading(size: 56),
              Text(
                AppLocalizations.of(context).versionSelectLoadingList,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.of(context).itemHint,
                ),
              ),
            ],
          ),
        ),
      ),
      rowBuilder: (context, entry, index) => KeyedSubtree(
        key: ObjectKey(entry),
        child: _buildModRow(entry: entry, visible: visible, compact: compact),
      ),
      cardBuilder: (context, entry, index) => KeyedSubtree(
        key: ObjectKey(entry),
        child: _buildModCard(entry: entry, visible: visible, compact: compact),
      ),
    );

    return SectionStage.section(
      stageId: 'mods-data-$_dataEpoch-${visible.isEmpty}',
      direction: _dataDirection,
      parentSlotOffset: 1 + (hasVanillaBanner ? 1 : 0) + (hasIssueStrip ? 1 : 0),
      child: stage,
    );
  }

  /// 集合顶栏：数量统计 + 交互提示（列表模式嵌在卡头内，卡片模式平铺在网格上方）
  Widget _buildCollectionHeader({
    required bool compact,
    required int enabledCount,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final inListCard = _viewMode == CuCollectionViewMode.list || _entries.isEmpty;
    final hintText = _selectionMode
        ? (FileDragOut.isSupported
              ? AppLocalizations.of(context).vsModsHintSelectedDrag
              : AppLocalizations.of(context).vsModsHintSelected)
        : (FileDragOut.isSupported
              ? AppLocalizations.of(context).vsModsHintNormalDrag
              : AppLocalizations.of(context).vsModsHintNormal);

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
            AppLocalizations.of(context).vsModsInstalledTitle,
            style: textTheme.titleSmall?.copyWith(
              color: colors.itemPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            _loading ? AppLocalizations.of(context).vsModsReading : AppLocalizations.of(context).vsModsEnabledRatio(enabledCount, _entries.length),
            style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
          ),
          const Spacer(),
          if (!compact && !isMobile)
            Flexible(
              child: Text(
                hintText,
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

  /// 空态视图：区分「未安装任何模组」与「筛选无结果」
  Widget _buildEmptyState({required bool hasAnyMods}) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.section,
        vertical: AppSpacing.block * 2,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.related,
        children: [
          Icon(
            hasAnyMods
                ? CuIcons.filterOff
                : CuIcons.mod,
            size: 36,
            color: colors.itemHint,
          ),
          Text(
            hasAnyMods ? AppLocalizations.of(context).vsModsEmptyFilteredTitle : AppLocalizations.of(context).vsModsEmptyTitle,
            style: textTheme.titleSmall?.copyWith(color: colors.itemSecondary),
          ),
          Text(
            hasAnyMods ? AppLocalizations.of(context).vsModsEmptyFilteredMsg : AppLocalizations.of(context).vsModsEmptyMsg,
            style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
          ),
          const SizedBox(height: AppSpacing.inline),
          if (hasAnyMods)
            CuButton(
              kind: CuButtonKind.quiet,
              label: AppLocalizations.of(context).commonClearFilters,
              icon: CuIcons.refresh,
              onTap: _resetFilters,
            )
          else
            CuButton(
              kind: CuButtonKind.plain,
              label: AppLocalizations.of(context).vsModsImportBtn,
              icon: CuIcons.add,
              onTap: _importMods,
            ),
        ],
      ),
    );
  }

  /// 左侧复选框滑入 / 滑出槽位（列表行与卡片共用）
  Widget _buildSelectionCheckboxSlot(_ModEntry entry, {required bool selected}) {
    return SizeTransition(
      axis: Axis.horizontal,
      alignment: Alignment.centerLeft,
      sizeFactor: _selectionCurve,
      child: FadeTransition(
        opacity: _selectionCurve,
        child: Padding(
          padding: const EdgeInsets.only(right: AppSpacing.group),
          child: CuCheckbox(
            value: selected,
            enabled: !entry.isCoreMod,
            onChanged: entry.isCoreMod ? null : (_) => _toggleSelected(entry),
          ),
        ),
      ),
    );
  }

  /// 右侧开关与菜单滑出槽位（进入多选时与复选列同步平滑收起）
  Widget _buildTrailingControlsSlot(
    _ModEntry entry, {
    required bool compact,
    bool showMenu = true,
  }) {
    final update = entry.isCoreMod
        ? null
        : _updatableByInternalName[entry.mod.internalName];
    return SizeTransition(
      axis: Axis.horizontal,
      alignment: Alignment.centerRight,
      sizeFactor: _normalControlsCurve,
      child: FadeTransition(
        opacity: _normalControlsCurve,
        child: Padding(
          padding: const EdgeInsets.only(left: AppSpacing.group),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.related,
            children: [
              if (!compact &&
                  !isMobile &&
                  _category == _ModCategory.updatable &&
                  update != null &&
                  update.hasUpdate)
                HintLayer(
                  hint: AppLocalizations.of(context).vsModsUpdateTo(update.latestVersion),
                  child: CuIconButton(
                    icon: CuIcons.arrowUp,
                    size: 32,
                    iconSize: 16,
                    onTap: () => _startModUpdateTask([entry]),
                  ),
                ),
              CuSwitch(
                value: entry.enabled,
                enabled: !entry.isCoreMod,
                onChanged: entry.isCoreMod
                    ? null
                    : (next) => _toggleMod(entry, next),
              ),
              if (showMenu && !compact && !isMobile)
                CuMenuButton(
                  icon: CuIcons.moreHoriz,
                  size: 32,
                  items: _buildRowMenuItems(entry),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 给列表行 / 卡片统一套上 Windows 原生拖出与右键 / 窄屏底部菜单（对齐版本选择页）
  Widget _wrapItemInteractions(_ModEntry entry, Widget child) {
    var result = child;
    if (FileDragOut.isSupported) {
      result = _ModDragOutDetector(
        onDragStart: (globalPosition) => _startDragOut(entry, globalPosition),
        child: result,
      );
    }
    return CuContextMenuOrSheet(
      menuBuilder: (_) => _buildRowContextMenu(entry),
      child: result,
    );
  }

  /// 单个模组列表行
  Widget _buildModRow({
    required _ModEntry entry,
    required List<_ModEntry> visible,
    required bool compact,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final selected = _selectedIds.contains(entry.mod.internalName);
    final effectiveActive = entry.enabled && !_isSkippedByVanillaMode(entry);
    final badges = _buildModBadges(entry, compact: compact);
    final metaLine = _formatMetaLine(entry);

    final rowContent = Row(
      children: [
        _buildSelectionCheckboxSlot(entry, selected: selected),
        _ModIconAvatar(
          iconBytes: entry.mod.icon,
          enabled: effectiveActive,
          selectable: !entry.isCoreMod,
          selectionMode: _selectionMode,
          onTap: entry.isCoreMod
              ? null
              : () {
                  if (_selectionMode) {
                    _toggleSelected(entry);
                  } else {
                    _enterSelectionWith(entry);
                  }
                },
        ),
        const SizedBox(width: AppSpacing.group),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.inline,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.tight,
                runSpacing: AppSpacing.inline,
                children: [
                  Text(
                    removeColorTags(entry.mod.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      color: effectiveActive
                          ? colors.itemPrimary
                          : colors.itemHint,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  ...badges,
                ],
              ),
              if (metaLine.isNotEmpty)
                Text(
                  metaLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
                ),
            ],
          ),
        ),
        _buildTrailingControlsSlot(entry, compact: compact),
      ],
    );

    final tile = CuPressable(
      selected: selected,
      borderRadius: BorderRadius.zero,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.group : AppSpacing.section,
        vertical: AppSpacing.group,
      ),
      onTap: () => _onItemTap(entry, visible),
      child: rowContent,
    );

    return _wrapItemInteractions(entry, tile);
  }

  /// 单个模组卡片（卡片网格视图）
  Widget _buildModCard({
    required _ModEntry entry,
    required List<_ModEntry> visible,
    required bool compact,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final selected = _selectedIds.contains(entry.mod.internalName);
    final effectiveActive = entry.enabled && !_isSkippedByVanillaMode(entry);
    final badges = _buildModBadges(entry, compact: compact);
    final description = removeColorTags(entry.mod.description).trim();
    final authorVersion = [
      removeColorTags(entry.mod.author).trim(),
      generalizeText(entry.mod.version).trim(),
    ].where((text) => text.isNotEmpty).join(' · ');
    final footerParts = <String>[
      if (entry.fileSizeBytes > 0) formatBytes(entry.fileSizeBytes),
      if (entry.mod.dependencies.isNotEmpty)
        AppLocalizations.of(context).vsModsDepsPrefix(entry.mod.dependencies.join(', ')),
    ];

    final cardBody = CuPressable(
      selected: selected,
      borderRadius: AppRadius.panelShape,
      padding: const EdgeInsets.all(AppSpacing.group),
      onTap: () => _onItemTap(entry, visible),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: AppSpacing.related,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 11),
                child: _buildSelectionCheckboxSlot(entry, selected: selected),
              ),
              _ModIconAvatar(
                iconBytes: entry.mod.icon,
                enabled: effectiveActive,
                selectable: !entry.isCoreMod,
                selectionMode: _selectionMode,
                onTap: entry.isCoreMod
                    ? null
                    : () {
                        if (_selectionMode) {
                          _toggleSelected(entry);
                        } else {
                          _enterSelectionWith(entry);
                        }
                      },
              ),
              const SizedBox(width: AppSpacing.related),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.inline,
                  children: [
                    Text(
                      removeColorTags(entry.mod.name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        color: effectiveActive
                            ? colors.itemPrimary
                            : colors.itemHint,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (authorVersion.isNotEmpty)
                      Text(
                        authorVersion,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.itemHint,
                        ),
                      ),
                  ],
                ),
              ),
              _buildTrailingControlsSlot(
                entry,
                compact: compact,
                showMenu: false,
              ),
            ],
          ),
          if (badges.isNotEmpty)
            Wrap(
              spacing: AppSpacing.inline,
              runSpacing: AppSpacing.inline,
              children: badges,
            ),
          if (description.isNotEmpty)
            Text(
              description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: effectiveActive ? colors.itemSecondary : colors.itemHint,
              ),
            ),
          if (footerParts.isNotEmpty)
            Text(
              footerParts.join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
            ),
        ],
      ),
    );

    // 卡片外框描边随选中态平滑过渡（颜色端点每帧从 AppColors 取，换主题仍瞬切）
    final card = TweenAnimationBuilder<double>(
      tween: Tween<double>(end: selected ? 1 : 0),
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      builder: (context, progress, child) {
        final accentBorder = colors.interactive.withAlpha(
          colors.isDark ? 170 : 190,
        );
        final borderColor =
            Color.lerp(colors.border, accentBorder, progress) ?? colors.border;
        return Container(
          decoration: BoxDecoration(
            color: colors.cardBackground,
            borderRadius: AppRadius.panelShape,
            border: Border.all(
              color: borderColor,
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
          clipBehavior: Clip.antiAlias,
          child: child,
        );
      },
      child: cardBody,
    );

    return _wrapItemInteractions(entry, card);
  }

  /// 模组语义徽标：核心 / Copper / 插件 / 不兼容 / 冲突
  List<Widget> _buildModBadges(_ModEntry entry, {bool compact = false}) {
    final badges = <Widget>[];
    if (entry.isCoreMod) {
      badges.add(
        CuBadge(
          label: AppLocalizations.of(context).vsModsBadgeCore,
          icon: CuIcons.lock,
          tone: CuBadgeTone.neutral,
        ),
      );
    }
    if (entry.mod.copper) {
      badges.add(const CuBadge(label: 'Copper', tone: CuBadgeTone.accent));
    }
    if (entry.mod.hidden ?? false) {
      badges.add(CuBadge(label: AppLocalizations.of(context).vsModsBadgePlugin, tone: CuBadgeTone.note));
    }
    if (_isSkippedByVanillaMode(entry)) {
      badges.add(
        CuBadge(
          label: AppLocalizations.of(context).vsModsBadgeVanillaSkipped,
          tone: CuBadgeTone.warning,
        ),
      );
    }
    if (!_satisfiesGameVersion(entry.mod)) {
      badges.add(CuBadge(label: AppLocalizations.of(context).vsModsBadgeIncompatible, tone: CuBadgeTone.danger));
    }
    if (entry.mod.conflicts.isNotEmpty) {
      badges.add(
        CuBadge(
          label: AppLocalizations.of(context).vsModsBadgeConflict(entry.mod.conflicts.join(', ')),
          tone: CuBadgeTone.warning,
        ),
      );
    }
    final update = entry.isCoreMod
        ? null
        : _updatableByInternalName[entry.mod.internalName];
    if (update != null && update.hasUpdate) {
      badges.add(
        CuBadge(
          label: compact ? AppLocalizations.of(context).vsModsBadgeUpdatable : AppLocalizations.of(context).vsModsBadgeUpdatableVer(update.latestVersion),
          icon: CuIcons.arrowUp,
          tone: CuBadgeTone.success,
        ),
      );
    }
    return badges;
  }

  /// 行尾「···」菜单项（桌面端）
  List<CuMenuItem> _buildRowMenuItems(_ModEntry entry) {
    final update = entry.isCoreMod
        ? null
        : _updatableByInternalName[entry.mod.internalName];
    return [
      if (update != null && update.hasUpdate)
        CuMenuItem(
          icon: CuIcons.arrowUp,
          label: AppLocalizations.of(context).vsModsUpdateTo(update.latestVersion),
          onSelected: () => _startModUpdateTask([entry]),
        ),
      if (!entry.isCoreMod)
        CuMenuItem(
          icon: entry.enabled ? CuIcons.block : CuIcons.check,
          label: entry.enabled ? AppLocalizations.of(context).vsModsDisableMod : AppLocalizations.of(context).vsModsEnableMod,
          onSelected: () => _toggleMod(entry, !entry.enabled),
        ),
      CuMenuItem(
        icon: CuIcons.folder,
        label: AppLocalizations.of(context).vsModsRevealFile,
        onSelected: () => _locateModFile(entry),
      ),
      CuMenuItem(
        icon: CuIcons.folderMove,
        label: AppLocalizations.of(context).vsModsExportMod,
        onSelected: () => _exportMods([entry]),
      ),
      if (!entry.isCoreMod)
        CuMenuItem(
          icon: CuIcons.trash,
          label: AppLocalizations.of(context).vsModsDeleteMod,
          danger: true,
          onSelected: () => _deleteMod(entry),
        ),
    ];
  }

  /// 右键 / 窄屏底部菜单条目：右键在多选组内时自动切为批量菜单，否则针对当前单个模组
  List<ContextMenuEntry> _buildRowContextMenu(_ModEntry entry) {
    final useShare = Platform.isAndroid;
    final isBatchMenu =
        _selectedIds.contains(entry.mod.internalName) &&
        _selectedIds.length > 1;
    if (isBatchMenu) {
      return [
        ContextMenuHeader(AppLocalizations.of(context).vsModsSelectedHeader(_selectedIds.length)),
        ContextMenuAction(
          icon: CuIcons.arrowUp,
          label: AppLocalizations.of(context).vsModsUpdateSelected,
          onSelected: _batchUpdate,
        ),
        ContextMenuAction(
          icon: CuIcons.check,
          label: AppLocalizations.of(context).vsModsEnableSelected,
          onSelected: () => _batchToggle(true),
        ),
        ContextMenuAction(
          icon: CuIcons.block,
          label: AppLocalizations.of(context).vsModsDisableSelected,
          onSelected: () => _batchToggle(false),
        ),
        ContextMenuAction(
          icon: useShare
              ? CuIcons.share
              : CuIcons.folderMove,
          label: useShare ? AppLocalizations.of(context).vsModsShareSelected : AppLocalizations.of(context).vsModsExportSelected,
          onSelected: useShare ? _batchShare : _batchExport,
        ),
        const ContextMenuDivider(),
        ContextMenuAction(
          icon: CuIcons.trash,
          label: AppLocalizations.of(context).vsModsDeleteSelected,
          danger: true,
          onSelected: _batchDelete,
        ),
        const ContextMenuDivider(),
        ContextMenuAction(
          icon: CuIcons.close,
          label: AppLocalizations.of(context).vsModsClearSelection,
          onSelected: _exitSelectionMode,
        ),
      ];
    }

    final update = entry.isCoreMod
        ? null
        : _updatableByInternalName[entry.mod.internalName];
    return [
      ContextMenuHeader(removeColorTags(entry.mod.name)),
      if (update != null && update.hasUpdate)
        ContextMenuAction(
          icon: CuIcons.arrowUp,
          label: AppLocalizations.of(context).vsModsUpdateTo(update.latestVersion),
          onSelected: () => _startModUpdateTask([entry]),
        ),
      if (!entry.isCoreMod)
        ContextMenuAction(
          icon: entry.enabled ? CuIcons.block : CuIcons.check,
          label: entry.enabled ? AppLocalizations.of(context).vsModsDisableMod : AppLocalizations.of(context).vsModsEnableMod,
          onSelected: () => _toggleMod(entry, !entry.enabled),
        ),
      if (!isMobile)
        ContextMenuAction(
          icon: CuIcons.folder,
          label: AppLocalizations.of(context).vsModsRevealFile,
          onSelected: () => _locateModFile(entry),
        ),
      ContextMenuAction(
        icon: useShare
            ? CuIcons.share
            : CuIcons.folderMove,
        label: useShare ? AppLocalizations.of(context).vsModsShareMod : AppLocalizations.of(context).vsModsExportMod,
        onSelected: () => useShare ? _shareMods([entry]) : _exportMods([entry]),
      ),
      if (!entry.isCoreMod) ...[
        const ContextMenuDivider(),
        ContextMenuAction(
          icon: CuIcons.trash,
          label: AppLocalizations.of(context).vsModsDeleteMod,
          danger: true,
          onSelected: () => _deleteMod(entry),
        ),
      ],
    ];
  }
}
