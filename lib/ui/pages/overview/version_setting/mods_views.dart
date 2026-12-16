part of '../version_setting.dart';

extension _ModsViews on _ModsState {
  /// 顶部无框筛选工具栏：对齐版本选择页（页签 + Copper 过滤 + 搜索框 + 视图切换 + 操作）
  Widget _buildToolbar({
    required bool compact,
    required double availableWidth,
    required int enabledCount,
    required int disabledCount,
    required int updatableCount,
  }) {
    final updatableTab = updatableCount > 0 ? '可更新 ($updatableCount)' : '可更新';
    final compactUpdatableTab = updatableCount > 0
        ? '更新($updatableCount)'
        : '更新';
    final tabs = compact
        ? ['全部', '启用', '禁用', compactUpdatableTab]
        : [
            '全部 (${_entries.length})',
            '已启用 ($enabledCount)',
            '已禁用 ($disabledCount)',
            updatableTab,
          ];

    final copperChip = CuChip(
      label: 'Copper',
      icon: Icons.bolt_rounded,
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
            hint: '刷新模组列表',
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
      hintText: compact ? '搜索模组…' : '搜索模组名称、作者、依赖或冲突…',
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
                    : Icons.checklist_rounded,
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
                    label: '导入模组',
                    onSelected: _importMods,
                  ),
                  CuMenuItem(
                    icon: CuIcons.folder,
                    label: '打开模组目录',
                    onSelected: _openModsFolder,
                  ),
                  CuMenuItem(
                    icon: CuIcons.refresh,
                    label: '刷新列表',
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
                label: _selectionMode ? '退出多选' : '多选',
                icon: _selectionMode
                    ? CuIcons.close
                    : Icons.checklist_rounded,
                onTap: _selectionMode
                    ? _exitSelectionMode
                    : _enterSelectionMode,
              ),
              CuButton(
                kind: CuButtonKind.plain,
                label: '导入模组',
                icon: CuIcons.add,
                onTap: _importMods,
              ),
              HintLayer(
                hint: '打开模组目录',
                child: CuIconButton(
                  icon: CuIcons.folder,
                  size: AppControlHeight.compact,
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
                '发现 $issueCount 个模组存在版本不兼容或冲突',
                style: textTheme.bodySmall?.copyWith(
                  color: colors.itemPrimary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            CuChip(
              label: '只看异常',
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
      skeletonBuilder: (context, mode, columns) =>
          mode == CuCollectionViewMode.cards
          ? _ModCardSkeletonGrid(count: _skeletonCount, columns: columns)
          : _ModSkeletonList(count: _skeletonCount),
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
      parentSlotOffset: hasIssueStrip ? 2 : 1,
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
              ? '按住已选项可一起拖出分享 · 拖入文件可导入 · Esc 退出'
              : 'Shift+点击可连选 · 拖入文件可导入 · Esc 退出')
        : (FileDragOut.isSupported
              ? '单击多选 · 右键菜单 · 拖入导入 / 拖动拖出'
              : '单击多选 · 右键更多操作 · 拖入导入');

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
            '已安装模组',
            style: textTheme.titleSmall?.copyWith(
              color: colors.itemPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            _loading ? '正在读取…' : '$enabledCount / ${_entries.length} 已启用',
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
                ? Icons.filter_list_off_rounded
                : CuIcons.mod,
            size: 36,
            color: colors.itemHint,
          ),
          Text(
            hasAnyMods ? '没有匹配的模组' : '还没有安装模组',
            style: textTheme.titleSmall?.copyWith(color: colors.itemSecondary),
          ),
          Text(
            hasAnyMods ? '调整搜索关键字或筛选条件试试' : '支持导入 .jar 与 .zip 格式的 Mindustry 模组',
            style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
          ),
          const SizedBox(height: AppSpacing.inline),
          if (hasAnyMods)
            CuButton(
              kind: CuButtonKind.quiet,
              label: '清除筛选',
              icon: CuIcons.refresh,
              onTap: _resetFilters,
            )
          else
            CuButton(
              kind: CuButtonKind.plain,
              label: '导入模组',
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
                  hint: '更新到 ${update.latestVersion}',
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
    final badges = _buildModBadges(entry, compact: compact);
    final metaLine = _formatMetaLine(entry);

    final rowContent = Row(
      children: [
        _buildSelectionCheckboxSlot(entry, selected: selected),
        _ModIconAvatar(
          iconBytes: entry.mod.icon,
          enabled: entry.enabled,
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
                      color: entry.enabled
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
    final badges = _buildModBadges(entry, compact: compact);
    final description = removeColorTags(entry.mod.description).trim();
    final authorVersion = [
      removeColorTags(entry.mod.author).trim(),
      generalizeText(entry.mod.version).trim(),
    ].where((text) => text.isNotEmpty).join(' · ');
    final footerParts = <String>[
      if (entry.fileSizeBytes > 0) formatBytes(entry.fileSizeBytes),
      if (entry.mod.dependencies.isNotEmpty)
        '依赖：${entry.mod.dependencies.join('、')}',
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
                enabled: entry.enabled,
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
                        color: entry.enabled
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
                color: entry.enabled ? colors.itemSecondary : colors.itemHint,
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
        const CuBadge(
          label: '核心',
          icon: Icons.lock_outline_rounded,
          tone: CuBadgeTone.neutral,
        ),
      );
    }
    if (entry.mod.copper) {
      badges.add(const CuBadge(label: 'Copper', tone: CuBadgeTone.accent));
    }
    if (entry.mod.hidden ?? false) {
      badges.add(const CuBadge(label: '插件', tone: CuBadgeTone.note));
    }
    if (!_satisfiesGameVersion(entry.mod)) {
      badges.add(const CuBadge(label: '不兼容', tone: CuBadgeTone.danger));
    }
    if (entry.mod.conflicts.isNotEmpty) {
      badges.add(
        CuBadge(
          label: '冲突：${entry.mod.conflicts.join('、')}',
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
          label: compact ? '可更新' : '可更新 ${update.latestVersion}',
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
          label: '更新到 ${update.latestVersion}',
          onSelected: () => _startModUpdateTask([entry]),
        ),
      if (!entry.isCoreMod)
        CuMenuItem(
          icon: entry.enabled ? CuIcons.block : CuIcons.check,
          label: entry.enabled ? '禁用模组' : '启用模组',
          onSelected: () => _toggleMod(entry, !entry.enabled),
        ),
      CuMenuItem(
        icon: CuIcons.folder,
        label: '定位文件',
        onSelected: () => _locateModFile(entry),
      ),
      CuMenuItem(
        icon: Icons.drive_file_move_outlined,
        label: '导出模组',
        onSelected: () => _exportMods([entry]),
      ),
      if (!entry.isCoreMod)
        CuMenuItem(
          icon: CuIcons.trash,
          label: '删除模组',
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
        ContextMenuHeader('已选 ${_selectedIds.length} 个模组'),
        ContextMenuAction(
          icon: CuIcons.arrowUp,
          label: '更新已选',
          onSelected: _batchUpdate,
        ),
        ContextMenuAction(
          icon: CuIcons.check,
          label: '启用已选',
          onSelected: () => _batchToggle(true),
        ),
        ContextMenuAction(
          icon: CuIcons.block,
          label: '禁用已选',
          onSelected: () => _batchToggle(false),
        ),
        ContextMenuAction(
          icon: useShare
              ? CuIcons.share
              : Icons.drive_file_move_outlined,
          label: useShare ? '分享已选' : '导出已选',
          onSelected: useShare ? _batchShare : _batchExport,
        ),
        const ContextMenuDivider(),
        ContextMenuAction(
          icon: CuIcons.trash,
          label: '删除已选',
          danger: true,
          onSelected: _batchDelete,
        ),
        const ContextMenuDivider(),
        ContextMenuAction(
          icon: CuIcons.close,
          label: '取消选择',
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
          label: '更新到 ${update.latestVersion}',
          onSelected: () => _startModUpdateTask([entry]),
        ),
      if (!entry.isCoreMod)
        ContextMenuAction(
          icon: entry.enabled ? CuIcons.block : CuIcons.check,
          label: entry.enabled ? '禁用模组' : '启用模组',
          onSelected: () => _toggleMod(entry, !entry.enabled),
        ),
      if (!isMobile)
        ContextMenuAction(
          icon: CuIcons.folder,
          label: '定位文件',
          onSelected: () => _locateModFile(entry),
        ),
      ContextMenuAction(
        icon: useShare
            ? CuIcons.share
            : Icons.drive_file_move_outlined,
        label: useShare ? '分享模组' : '导出模组',
        onSelected: () => useShare ? _shareMods([entry]) : _exportMods([entry]),
      ),
      if (!entry.isCoreMod) ...[
        const ContextMenuDivider(),
        ContextMenuAction(
          icon: CuIcons.trash,
          label: '删除模组',
          danger: true,
          onSelected: () => _deleteMod(entry),
        ),
      ],
    ];
  }
}
