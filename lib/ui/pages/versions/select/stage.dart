part of 'version_select_page.dart';

extension _VersionSelectStage on _VersionSelectPageState {
  /// - 中层 `SectionStage` 响应目录 / 分类（按 Tab 左右方向滑）/ 收藏 / 排序 / 骨架与空态切换；
  ///   挂 `parentSlotOffset: 3` 顺延排在路由页头之后
  /// - 内层 `SectionStage` 独立响应「卡片 ↔ 列表」视图切换（纵向轻浮），不惊动中层分类舞台；
  ///   快切分类紧接切视图或进出路由时，三层舞台通过 `StageMotion` 实时叠加、处处连续
  Widget _buildVersionStage({
    required MainLayoutTier tier,
    required double availableWidth,
  }) {
    final isLoading = _read == null;
    final rows = isLoading ? null : _visibleEntries();
    final isEmpty = rows != null && rows.isEmpty;
    if (isEmpty && !_wasEmpty) _emptyGeneration++;
    _wasEmpty = isEmpty;

    final dataStageId =
        'version-data-${_VersionSelectPageState._index}-$_dataEpoch-'
        '${isLoading
            ? 'loading'
            : isEmpty
            ? 'empty-$_emptyGeneration'
            : 'ready'}';

    return SectionStage.section(
      stageId: dataStageId,
      direction: _dataDirection,
      parentSlotOffset: 2,
      child: isEmpty
          ? _buildEmptyState(tier == MainLayoutTier.narrow)
          : SectionStage.view(
              stageId: 'version-view-${_viewMode.name}',
              direction: StageDirection.horizontal(
                forward: _viewMode == VersionViewMode.list,
              ),
              child: _buildVersionContent(
                tier: tier,
                availableWidth: availableWidth,
                rows: rows,
              ),
            ),
    );
  }

  Widget _buildVersionContent({
    required MainLayoutTier tier,
    required double availableWidth,
    required List<(Mindustry, _VersionEntry)>? rows,
  }) {
    final isPortrait = tier == MainLayoutTier.narrow;
    if (rows == null) {
      return _buildLoadingState(isPortrait: isPortrait);
    }

    if (rows.isEmpty) return _buildEmptyState(isPortrait);

    if (_viewMode == VersionViewMode.list) {
      return _buildListView(rows: rows, isPortrait: isPortrait);
    }
    return _buildCardGrid(
      rows: rows,
      tier: tier,
      availableWidth: availableWidth,
    );
  }

  Widget _buildCardGrid({
    required List<(Mindustry, _VersionEntry)> rows,
    required MainLayoutTier tier,
    required double availableWidth,
  }) {
    final columns = _gridColumns(
      tier: tier,
      availableWidth: availableWidth,
    );
    final rowCount = (rows.length + columns - 1) ~/ columns;

    return CuLazyColumn(
      itemCount: rowCount,
      itemExtent: _VersionSelectPageState._cardHeight,
      spacing: AppSpacing.related,
      itemBuilder: (context, rowIndex) {
        final start = rowIndex * columns;
        final end = (start + columns).clamp(0, rows.length);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.related,
          children: [
            for (var index = start; index < end; index++)
              Expanded(
                child: _buildVersionCard(
                  waveSlot: CuCollectionView.waveSlot(index, columns: columns),
                  version: rows[index].$1,
                  entry: rows[index].$2,
                ),
              ),
            for (var pad = end - start; pad < columns; pad++)
              const Expanded(child: SizedBox.shrink()),
          ],
        );
      },
    );
  }

  /// 版本卡片：外层包 [CuContextMenuOrSheet]，支持右键 / 长按与 `···` 相同的快捷菜单
  Widget _buildVersionCard({
    required int waveSlot,
    required Mindustry version,
    required _VersionEntry entry,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isCurrent = config.versionOptions.selectedVersion == version;
    final source = versionSourceOf(version);
    final timeInfo = version.playTime != null
        ? '${_formatPlayTime(version.playTime)} · ${_formatLastLaunch(version.lastLaunchTime)}'
        : AppL10n.current.versionSelectNeverLaunched;

    final card = CuContextMenuOrSheet(
      menuBuilder: (_) => _versionContextEntries(version),
      child: SizedBox(
        height: _VersionSelectPageState._cardHeight,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: colors.cardBackground,
            borderRadius: AppRadius.panelShape,
            border: Border.all(
              color: isCurrent
                  ? colors.interactive.withAlpha(colors.isDark ? 160 : 180)
                  : colors.border,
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
          child: Container(
            decoration: BoxDecoration(
              color: isCurrent
                  ? colors.selectedBackground.withAlpha(colors.isDark ? 92 : 98)
                  : null,
              borderRadius: AppRadius.panelShape,
            ),
            child: CuPressable(
              selected: isCurrent,
              selectedColor: Colors.transparent,
              onTap: () => _select(version),
              borderRadius: AppRadius.panelShape,
              padding: const EdgeInsets.all(AppSpacing.group),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    spacing: AppSpacing.related,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: colors.lowBackgroundOnCard,
                          borderRadius: AppRadius.itemShape,
                          border: Border.all(color: colors.border),
                        ),
                        child: VersionIcon(
                          version: version,
                          height: 36,
                          fallbackScale: 0.82,
                          fit: BoxFit.contain,
                          borderRadius: AppRadius.itemShape,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: AppSpacing.inline,
                          children: [
                            Text(
                              version.tag,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleSmall?.copyWith(
                                color: colors.itemPrimary,
                                fontWeight: isCurrent
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                              ),
                            ),
                            Row(
                              spacing: AppSpacing.tight,
                              children: [
                                Flexible(
                                  child: Text(
                                    version.displayRelease,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colors.itemSecondary,
                                    ),
                                  ),
                                ),
                                CuBadge(label: source.localizedLabel(context), tone: source.tone),
                                if (isMobileJarBadgeVisible(version))
                                  buildBodyFormatBadge(GameBodyFormat.jar),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CuIconButton.compact(
                            icon: version.like
                                ? CuIcons.starFilled
                                : CuIcons.star,
                            selected: version.like,
                            hint: version.like ? AppLocalizations.of(context).versionSelectUnstarHint : AppLocalizations.of(context).versionSelectStarHint,
                            onTap: () => _collect(version),
                          ),
                          CuMenuButton(
                            size: 28,
                            items: _versionMenuItems(version),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Row(
                    spacing: AppSpacing.tight,
                    children: [
                      if (isCurrent)
                        CuBadge(label: AppLocalizations.of(context).commonCurrent, tone: CuBadgeTone.accent),
                      if (_hasCloudSave(version))
                        CuBadge(label: AppLocalizations.of(context).homeBoardCloudSync, tone: CuBadgeTone.note),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.tight + AppSpacing.inline,
                          vertical: AppSpacing.inline,
                        ),
                        decoration: BoxDecoration(
                          color: colors.lowBackgroundOnCard,
                          borderRadius: AppRadius.controlShape,
                        ),
                        child: Text(
                          _isolationLabel(version),
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.itemSecondary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          timeInfo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.itemHint,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (!Platform.isAndroid && !Platform.isIOS)
                    Row(
                      spacing: AppSpacing.tight,
                      children: [
                        Icon(
                          CuIcons.article,
                          size: 12,
                          color: colors.itemHint,
                        ),
                        Expanded(
                          child: Text(
                            entry.jarLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall?.copyWith(
                              color: colors.itemHint,
                              fontFamily: 'Consolas',
                              fontFamilyFallback: const [
                                'Courier New',
                                'monospace',
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return StageItem(
      key: ValueKey(version.id),
      slot: waveSlot,
      duration: const Duration(milliseconds: 400),
      transitionBuilder: StageTransitions.depthSlide(),
      child: card,
    );
  }

  /// 紧凑列表模式：背景卡面挂 slot 0 独立景深浮现，行条目从 slot 1 依次错位入场，
  /// 两者同级铺在 Stack 中，既保留统一卡面边框与圆角，又不产生嵌套双倍压暗或双倍位移
  Widget _buildListView({
    required List<(Mindustry, _VersionEntry)> rows,
    required bool isPortrait,
  }) {
    return Stack(
      children: [
        Positioned.fill(
          child: StageItem(
            slot: 0,
            transitionBuilder: StageTransitions.decoratedDepthSlide(
              decoration: _cardSurfaceDecoration(),
              enterBegin: 0.98,
              exitEnd: 0.985,
            ),
            child: const SizedBox.expand(),
          ),
        ),
        ClipRRect(
          borderRadius: AppRadius.panelShape,
          child: CuLazyColumn(
            itemCount: rows.length,
            itemExtent: kVersionRowHeight,
            itemKeyBuilder: (index) => ValueKey(rows[index].$1.id),
            itemBuilder: (context, index) => _buildListRow(
              index: index,
              last: index == rows.length - 1,
              isPortrait: isPortrait,
              row: rows[index],
            ),
          ),
        ),
      ],
    );
  }

  /// 本地判断版本是否开启云存档或存在云存档绑定（只读本地状态，零网络阻塞）
  bool _hasCloudSave(Mindustry version) =>
      CloudSaveService.isEnabled(version) ||
      CloudSaveService.localState(version) != null;

  Widget _buildListRow({
    required int index,
    required bool last,
    required bool isPortrait,
    required (Mindustry, _VersionEntry) row,
  }) {
    final (version, entry) = row;
    final isCurrent = config.versionOptions.selectedVersion == version;
    final rowWidget = CuContextMenuOrSheet(
      menuBuilder: (_) => _versionContextEntries(version),
      child: VersionRow(
        version: version,
        current: isCurrent,
        selected: isCurrent,
        showPath: !isPortrait,
        pathLabel: entry.jarLabel,
        cloudSave: _hasCloudSave(version),
        showDivider: !last,
        onTap: () => _select(version),
        onToggleLike: () => _collect(version),
        menuItems: _versionMenuItems(version),
      ),
    );

    return StageItem(
      key: ValueKey(version.id),
      slot: CuCollectionView.waveSlot(index, columns: 1, baseSlot: 1),
      transitionBuilder: StageTransitions.fadeSlide(
        enterBegin: 0.98,
        exitEnd: 0.985,
      ),
      child: rowWidget,
    );
  }

  Widget _buildLoadingState({required bool isPortrait}) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final panel = Container(
      decoration: _cardSurfaceDecoration(),
      child: SizedBox(
        height: isPortrait ? 196 : 210,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.related,
            children: [
              const DotMatrixLoading(size: 64),
              Text(
                AppLocalizations.of(context).versionSelectLoadingList,
                style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
              ),
            ],
          ),
        ),
      ),
    );

    // 读取加载态：纯淡入，换目录 / 刷新通过内层舞台平滑交接
    return StageItem(
      slot: 0,
      transitionBuilder: StageTransitions.fade(),
      child: panel,
    );
  }

  Widget _buildEmptyState(bool isPortrait) {
    final hasFilters = _likeOnly || _category != 0 || _searchQuery.isNotEmpty;
    final title = _searchQuery.isNotEmpty
        ? AppLocalizations.of(context).versionSelectEmptySearchTitle(_searchQuery)
        : _likeOnly
        ? AppLocalizations.of(context).versionSelectEmptyStarredTitle
        : AppLocalizations.of(context).versionSelectEmptyCategoryTitle;
    final message = _searchQuery.isNotEmpty
        ? AppLocalizations.of(context).versionSelectEmptySearchMsg
        : _likeOnly
        ? AppLocalizations.of(context).versionSelectEmptyStarredMsg
        : isDesktop
        ? AppLocalizations.of(context).versionSelectEmptyCategoryMsgDesktop
        : AppLocalizations.of(context).versionSelectEmptyCategoryMsgMobile;

    final empty = Container(
      decoration: _cardSurfaceDecoration(),
      child: SizedBox(
        // 窄屏原 190 在 Microsoft YaHei UI 字重下会比内容矮 2px（骨架行溢出），
        // 补到 196 留出余量；横屏 210 不变
        height: isPortrait ? 196 : 210,
        child: CuEmptyState(
          icon: _searchQuery.isNotEmpty
              ? CuIcons.searchOff
              : CuIcons.inbox,
          title: title,
          message: message,
          action: Wrap(
            spacing: AppSpacing.related,
            runSpacing: AppSpacing.tight,
            alignment: WrapAlignment.center,
            children: [
              if (hasFilters)
                CuButton(
                  label: AppLocalizations.of(context).commonClearFilters,
                  icon: CuIcons.filterOff,
                  onTap: _clearFilters,
                ),
              if (!hasFilters && isDesktop)
                CuButton(
                  label: AppLocalizations.of(context).versionSelectImportLocal,
                  icon: CuIcons.upload,
                  onTap: _importLocalGame,
                ),
              if (!hasFilters)
                CuButton(
                  kind: CuButtonKind.plain,
                  label: isDesktop ? AppLocalizations.of(context).versionSelectAddFolder : AppLocalizations.of(context).versionSelectAddCategory,
                  icon: CuIcons.folderAdd,
                  onTap: isDesktop ? _addNewFold : _addNewCategory,
                ),
            ],
          ),
        ),
      ),
    );

    // 空态入场：旧内容由 SectionStage 淡出退清，空态带轻微景深浮现
    return StageItem(
      slot: 0,
      transitionBuilder: StageTransitions.depthSlide(
        enterBegin: 0.97,
        exitEnd: 0.98,
      ),
      child: empty,
    );
  }
}
