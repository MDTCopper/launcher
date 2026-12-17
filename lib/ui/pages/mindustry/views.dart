part of 'mindustry_download_page.dart';

extension _MindustryDownloadViews on _MindustryDownloadPageState {
  /// 页面正文：宽屏把分类侧栏与主滚动区拼成一行；窄屏 / 标准档只有主滚动区
  Widget _buildPageBody(MainLayoutTier tier) {
    final wide = tier == MainLayoutTier.wide;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide) _buildWideCategoryRail() else const SizedBox.shrink(),
        Expanded(child: _buildMainScrollPane(tier)),
      ],
    );
  }

  /// 宽屏分类侧栏：整块包在一张卡里，标题行放刷新，底部分类操作沉底
  Widget _buildWideCategoryRail() {
    final colors = AppColors.of(context);
    final railWidth = _MindustryDownloadPageState._wideRailWidth - AppSpacing.related;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.related,
        AppSpacing.related,
        0,
        AppSpacing.related,
      ),
      child: Container(
        width: railWidth,
        decoration: BoxDecoration(
          color: colors.cardBackground,
          borderRadius: AppRadius.panelShape,
          border: Border(
            left: BorderSide(
              color: colors.border,
              width: AppBorderWidth.hairline,
            ),
            top: BorderSide(
              color: colors.border,
              width: AppBorderWidth.hairline,
            ),
            bottom: BorderSide(
              color: colors.border,
              width: AppBorderWidth.hairline,
            ),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            VersionSectionHeader(
              title: AppLocalizations.of(context).mindustryDlCategories,
              trailing: [
                CuIconButton.compact(
                  icon: CuIcons.refresh,
                  hint: AppLocalizations.of(context).mindustryDlRefreshList,
                  onTap: _refreshVersions,
                ),
              ],
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.section,
                AppSpacing.related,
                AppSpacing.related,
                AppSpacing.tight,
              ),
            ),
            Expanded(
              child: PageNavigationRail(
                collapse: false,
                width: railWidth,
                items: _buildCategoryTiles(),
                itemsAtBottom: _buildRailActions(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 侧栏分类条目：全部 + 有版本的大版本（条数取缓存）
  List<Widget> _buildCategoryTiles() {
    return [
      NavigationTile(
        icon: const Icon(Icons.apps, size: AppIconSize.item),
        content: AppLocalizations.of(context).commonAll,
        lable: AppLocalizations.of(context).homeBoardVersionCount(_totalVersionCount()),
        hint: AppLocalizations.of(context).mindustryDlAllTooltip(_totalVersionCount()),
        selected: _category == 0,
        onTap: () => _setCategory(0),
      ),
      for (var i = 0; i < _categories.length; i++)
        NavigationTile(
          icon: const Icon(CuIcons.layers, size: AppIconSize.item),
          content: _categories[i].major.label,
          lable: AppLocalizations.of(context).homeBoardVersionCount(_categories[i].count),
          hint: '${_categories[i].major.label}（${_categories[i].count}）',
          selected: _category == i + 1,
          onTap: () => _setCategory(i + 1),
        ),
    ];
  }

  /// 侧栏底部操作：下载指定 build（只用国内源时没有 BE）
  List<Widget> _buildRailActions() {
    final colors = AppColors.of(context);
    return [
      SizedBox(
        height: AppBorderWidth.hairline,
        width: double.infinity,
        child: ColoredBox(color: colors.border),
      ),
      if (config.setting.downloadOptions.bodySource !=
          BodySourceStrategy.domesticOnly)
        VersionActionTile(
          icon: CuIcons.tag,
          label: AppLocalizations.of(context).mindustryDlByBuild,
          onTap: _openBeBuildDownload,
        ),
    ];
  }

  /// 主滚动区：头部块 + 两层舞台包装的懒加载版本集合 + 底部占位
  Widget _buildMainScrollPane(MainLayoutTier tier) {
    final isPortrait = tier == MainLayoutTier.narrow;
    final pagePadding = isPortrait ? AppSpacing.group : AppSpacing.section;
    // 宽屏：侧栏与内容卡的间距由内容区左内衬给（12）
    final leftPadding = tier == MainLayoutTier.wide
        ? AppSpacing.group
        : pagePadding;

    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth = (constraints.maxWidth - leftPadding - pagePadding)
            .clamp(200.0, double.infinity);
        final columns = _viewMode == CuCollectionViewMode.cards
            ? CuCollectionView.gridColumns(
                contentWidth,
                cardMinWidth: 290,
                maxColumns: 3,
              )
            : 1;
        final latest = _latestRelease();
        final beta = _MindustryDownloadPageState._latestBeta;

        return CuListView(
          key: const PageStorageKey<String>('mindustry-download-main-scroll'),
          padding: EdgeInsets.fromLTRB(
            leftPadding,
            pagePadding,
            pagePadding,
            AppSpacing.section,
          ),
          estimatedMaxScrollExtent: _estimateMaxScrollExtent(
            viewportHeight: constraints.maxHeight,
            columns: columns,
            tier: tier,
          ),
          children: [
            StageItem(
              slot: 0,
              transitionBuilder: StageTransitions.depthSlide(
                enterBegin: 0.98,
                exitEnd: 0.985,
              ),
              child: Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.group),
                child: _buildIdentityCard(tier),
              ),
            ),
            if (latest != null || beta != null)
              StageItem(
                slot: 1,
                transitionBuilder: StageTransitions.fadeSlide(),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.group),
                  child: _buildLatestBlock(latest: latest, beta: beta),
                ),
              ),
            StageItem(
              slot: 2,
              transitionBuilder: StageTransitions.fadeSlide(),
              child: Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.group),
                child: _buildStatsRow(availableWidth: contentWidth),
              ),
            ),
            StageItem(
              slot: 3,
              transitionBuilder: StageTransitions.fadeSlide(),
              child: Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.group),
                child: _buildToolbar(tier: tier, availableWidth: contentWidth),
              ),
            ),
            _buildCollectionStage(columns: columns),
            const ShellBottomNavSpacer(),
          ],
        );
      },
    );
  }

  /// 是否处于「有数据可展示」的稳态
  bool get _hasRows => !_loading && !_failed && _visible.isNotEmpty;

  /// 真实行数：卡片模式按列数分组成行，列表模式一行一个
  int _rowCount(int columns) {
    if (_viewMode == CuCollectionViewMode.list) return _visible.length;
    if (columns <= 1) return _visible.length;
    return (_visible.length + columns - 1) ~/ columns;
  }

  /// 版本集合舞台：中层响应分类 / 排序 / 三态切换，内层响应卡片 ↔ 列表切换
  Widget _buildCollectionStage({required int columns}) {
    final items = List<MindustryRelease>.unmodifiable(_visible);
    final dataStageId =
        'mindustry-data-$_dataEpoch-'
        '${_loading
            ? 'loading'
            : _failed
            ? 'failed'
            : items.isEmpty
            ? 'empty'
            : 'ready'}';

    return SectionStage.section(
      stageId: dataStageId,
      direction: _dataDirection,
      parentSlotOffset: _MindustryDownloadPageState._firstEntrySlot,
      child: !_hasRows
          ? _buildStateCard(columns)
          : SectionStage.view(
              stageId: 'mindustry-view-${_viewMode.name}',
              direction: StageDirection.horizontal(
                forward: _viewMode == CuCollectionViewMode.list,
              ),
              child: _viewMode == CuCollectionViewMode.list
                  ? _buildListView(items: items)
                  : _buildCardGrid(items: items, columns: columns),
            ),
    );
  }

  /// 三态内容卡：载入骨架 / 失败重试 / 空态
  Widget _buildStateCard(int columns) {
    final Widget child;
    if (_loading) {
      child = KeyedSubtree(
        key: MindustryDownloadPage.skeletonKey,
        child: _MindustrySkeleton(
          mode: _viewMode,
          columns: _viewMode == CuCollectionViewMode.cards ? columns : 1,
        ),
      );
    } else if (_failed) {
      child = _buildErrorState();
    } else {
      child = _buildEmptyState();
    }

    return StageItem(
      slot: 0,
      transitionBuilder: StageTransitions.depthSlide(
        enterBegin: 0.98,
        exitEnd: 0.985,
      ),
      child: child,
    );
  }

  /// 卡片网格视图：按行懒加载，恢复卡片级对角波错位入场动画
  Widget _buildCardGrid({
    required List<MindustryRelease> items,
    required int columns,
  }) {
    final rowCount = columns <= 1
        ? items.length
        : (items.length + columns - 1) ~/ columns;
    return CuLazyColumn(
      itemCount: rowCount,
      itemExtent: _MindustryDownloadPageState._cardHeight,
      spacing: AppSpacing.related,
      itemBuilder: (context, rowIndex) {
        final start = rowIndex * columns;
        final end = (start + columns).clamp(0, items.length);
        return SizedBox(
          height: _MindustryDownloadPageState._cardHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              for (var index = start; index < end; index++)
                Expanded(
                  child: StageItem(
                    key: ValueKey('mindustry-card-stage-${items[index].tag}'),
                    slot: CuCollectionView.waveSlot(index, columns: columns),
                    transitionBuilder: StageTransitions.depthSlide(),
                    child: _buildVersionCard(items[index]),
                  ),
                ),
              for (var pad = end - start; pad < columns; pad++)
                const Expanded(child: SizedBox.shrink()),
            ],
          ),
        );
      },
    );
  }

  /// 单卡列表视图：统一背景卡面外饰 + 圆角裁剪 + 行级懒加载与错位入场
  Widget _buildListView({required List<MindustryRelease> items}) {
    final colors = AppColors.of(context);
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
            itemCount: items.length,
            estimatedItemExtent: _MindustryDownloadPageState._listRowHeight,
            spacing: AppBorderWidth.hairline,
            cacheKey: 'mindustry-list-$_dataEpoch',
            itemKeyBuilder: (index) => ValueKey(items[index].tag),
            dividerBuilder: (context, index) => StageItem(
              slot: CuCollectionView.waveSlot(index, columns: 1, baseSlot: 1),
              transitionBuilder: StageTransitions.fadeSlide(
                enterBegin: 0.98,
                exitEnd: 0.985,
              ),
              child: Divider(
                height: AppBorderWidth.hairline,
                thickness: AppBorderWidth.hairline,
                color: colors.border,
              ),
            ),
            itemBuilder: (context, index) => StageItem(
              key: ValueKey('mindustry-row-stage-${items[index].tag}'),
              slot: CuCollectionView.waveSlot(index, columns: 1, baseSlot: 1),
              transitionBuilder: StageTransitions.fadeSlide(
                enterBegin: 0.98,
                exitEnd: 0.985,
              ),
              child: _buildVersionRow(items[index]),
            ),
          ),
        ),
      ],
    );
  }

  /// 顶部身份卡：图标 + 名称 + 一句说明 + 刷新 / 下载指定 build
  Widget _buildIdentityCard(MainLayoutTier tier) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isPortrait = tier == MainLayoutTier.narrow;

    return LayoutBuilder(
      builder: (context, constraints) {
        final stackActions = isPortrait || constraints.maxWidth < 540;
        final actions = <Widget>[
          CuButton(
            label: AppLocalizations.of(context).commonRefresh,
            icon: CuIcons.refresh,
            kind: CuButtonKind.plain,
            size: CuButtonSize.compact,
            onTap: _refreshVersions,
          ),
          if (config.setting.downloadOptions.bodySource !=
              BodySourceStrategy.domesticOnly)
            CuButton(
              label: AppLocalizations.of(context).mindustryDlByBuild,
              icon: CuIcons.tag,
              kind: CuButtonKind.plain,
              size: CuButtonSize.compact,
              onTap: _openBeBuildDownload,
            ),
        ];
        return CuFrostedPanel(
          style: CuFrostedStyle.subtle,
          borderRadius: AppRadius.panelShape,
          padding: EdgeInsets.all(
            stackActions ? AppSpacing.group : AppSpacing.section,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              Row(
                spacing: AppSpacing.group,
                children: [
                  _buildReleaseIcon(size: stackActions ? 40 : AppIconSize.hero),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: AppSpacing.inline,
                      children: [
                        Text(
                          AppLocalizations.of(context).mindustryDlHeroTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleLarge?.copyWith(
                            color: colors.itemPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          AppLocalizations.of(context).mindustryDlHeroSubtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.itemHint,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!stackActions) ...actions,
                ],
              ),
              if (stackActions)
                Wrap(
                  spacing: AppSpacing.related,
                  runSpacing: AppSpacing.tight,
                  children: actions,
                ),
            ],
          ),
        );
      },
    );
  }

  /// 最新版本快捷下载：最新正式版 + 最新预览版，点行或「下载」直接进下载弹窗
  Widget _buildLatestBlock({
    required MindustryRelease? latest,
    required MindustryRelease? beta,
  }) {
    return CuContentPanel(
      title: AppLocalizations.of(context).mindustryDlLatestTitle,
      subtitle: AppLocalizations.of(context).mindustryDlLatestSub,
      flush: true,
      divider: true,
      children: [
        if (latest != null)
          _buildLatestTile(
            icon: CuIcons.rocket,
            label: AppLocalizations.of(context).mindustryDlLatestRelease,
            release: latest,
          ),
        if (beta != null)
          _buildLatestTile(
            icon: Icons.science_outlined,
            label: AppLocalizations.of(context).mindustryDlLatestBe,
            release: beta,
          ),
      ],
    );
  }

  /// 最新版快捷行：名称 + 日期 + 下载 / 创建新版本按钮
  Widget _buildLatestTile({
    required IconData icon,
    required String label,
    required MindustryRelease release,
  }) {
    final l10n = AppLocalizations.of(context);
    final downloaded = _isReleaseDownloaded(release);
    return CuListTile(
      onTap: () => _buildDownloadPopup(release),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.group,
        vertical: AppSpacing.related,
      ),
      leading: _buildReleaseIcon(size: 32),
      title: downloaded
          ? Row(
              spacing: AppSpacing.tight,
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                CuBadge(
                  label: l10n.commonDownloaded,
                  tone: CuBadgeTone.success,
                ),
              ],
            )
          : Text(label),
      subtitle: Text(
        '${release.name} · ${_releaseDate(release)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: CuButton(
        label: downloaded
            ? l10n.mindustryDlCreateNewVersion
            : l10n.commonDownload,
        icon: downloaded ? CuIcons.add : CuIcons.download,
        kind: CuButtonKind.plain,
        size: CuButtonSize.compact,
        onTap: () => _buildDownloadPopup(release),
      ),
    );
  }

  /// 分类筛选：版本筛选是「选项」语义，用 CuSelect；宽屏由侧栏承载
  Widget _buildCategorySelect({required bool expanded}) {
    return CuSelect<int>(
      value: _category,
      expanded: expanded,
      width: expanded ? double.infinity : 158,
      onChanged: _setCategory,
      options: [
        CuSelectOption(value: 0, label: AppLocalizations.of(context).mindustryDlAllCount(_totalVersionCount())),
        for (var i = 0; i < _categories.length; i++)
          CuSelectOption(
            value: i + 1,
            label: '${_categories[i].major.label} (${_categories[i].count})',
          ),
      ],
    );
  }

  /// 统计 / 版本描述行：数量与区间在左，来源说明右对齐（窄屏折行）
  Widget _buildStatsRow({required double availableWidth}) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final stats = Text(
      _loading ? AppLocalizations.of(context).versionSelectLoadingList : _statsLine,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
    );
    final source = Text(
      _bodySourceLabel(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
    );
    if (availableWidth < 460) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.inline,
        children: [stats, source],
      );
    }
    return Row(
      spacing: AppSpacing.related,
      children: [Expanded(child: stats), source],
    );
  }

  /// 工具栏：搜索 + 分类 + 排序 + 视图切换；窄屏 / 空间不足时折行
  Widget _buildToolbar({
    required MainLayoutTier tier,
    required double availableWidth,
  }) {
    final showCategory = tier != MainLayoutTier.wide;
    final veryCompact = availableWidth < 460;
    final compact = availableWidth < 620;
    final search = CuSearchField(
      controller: _searchController,
      hintText: AppLocalizations.of(context).mindustryDlSearchHint,
      height: _MindustryDownloadPageState._toolbarControlHeight,
    );
    final category = showCategory
        ? _buildCategorySelect(expanded: compact)
        : null;
    final sort = SizedBox(
      height: _MindustryDownloadPageState._toolbarControlHeight,
      child: CuSelect<_ReleaseSortMode>(
        value: _sortMode,
        expanded: veryCompact,
        width: veryCompact ? double.infinity : 152,
        onChanged: _setSortMode,
        options: [
          for (final mode in _ReleaseSortMode.values)
            CuSelectOption(
              value: mode,
              label: mode.localizedLabel(context),
              icon: Icons.sort_rounded,
            ),
        ],
      ),
    );
    final view = CuViewModeSwitch(
      height: _MindustryDownloadPageState._toolbarControlHeight,
      mode: _viewMode,
      onChanged: _setViewMode,
    );

    if (!showCategory) {
      return Row(
        spacing: AppSpacing.related,
        children: [Expanded(child: search), sort, view],
      );
    }
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.related,
        children: [
          search,
          if (veryCompact) ...[
            Row(
              spacing: AppSpacing.related,
              children: [
                Expanded(child: category!),
                Expanded(child: sort),
              ],
            ),
            Align(alignment: Alignment.centerRight, child: view),
          ] else
            Row(
              spacing: AppSpacing.related,
              children: [Expanded(child: category!), sort, view],
            ),
        ],
      );
    }
    return Row(
      spacing: AppSpacing.related,
      children: [
        Expanded(child: search),
        category!,
        sort,
        view,
      ],
    );
  }

  /// 失败态：网络错误 + 重试
  Widget _buildErrorState() {
    return Container(
      decoration: _cardSurfaceDecoration(),
      child: SizedBox(
        height: 220,
        child: CuErrorState(
          icon: Icons.wifi_off_rounded,
          title: AppLocalizations.of(context).mindustryDlErrorTitle,
          message: AppLocalizations.of(context).mindustryDlErrorMsg,
          action: CuButton(
            label: AppLocalizations.of(context).commonRetry,
            icon: CuIcons.refresh,
            kind: CuButtonKind.plain,
            onTap: _refreshVersions,
          ),
        ),
      ),
    );
  }

  /// 空态：区分「筛选无结果」与「分类里本来就没有」
  Widget _buildEmptyState() {
    final hasFilters = _searchQuery.isNotEmpty || _category != 0;
    final title = _searchQuery.isNotEmpty
        ? AppLocalizations.of(context).versionSelectEmptySearchTitle(_searchQuery)
        : AppLocalizations.of(context).versionSelectEmptyCategoryTitle;
    final message = _searchQuery.isNotEmpty
        ? AppLocalizations.of(context).versionSelectEmptySearchMsg
        : AppLocalizations.of(context).mindustryDlEmptyCategoryMsg;
    return Container(
      decoration: _cardSurfaceDecoration(),
      child: SizedBox(
        height: 220,
        child: CuEmptyState(
          icon: _searchQuery.isNotEmpty
              ? Icons.search_off_rounded
              : CuIcons.inbox,
          title: title,
          message: message,
          action: CuButton(
            label: hasFilters ? AppLocalizations.of(context).commonClearFilters : AppLocalizations.of(context).mindustryDlRefreshList,
            icon: hasFilters
                ? CuIcons.filterOff
                : CuIcons.refresh,
            kind: CuButtonKind.plain,
            onTap: hasFilters ? _clearFilters : _refreshVersions,
          ),
        ),
      ),
    );
  }

  /// 版本卡片：名称 / tag / 状态徽标 / 发布日期，点击进下载弹窗
  Widget _buildVersionCard(MindustryRelease release) {
    MindustryDownloadPage.debugEntryBuildCount++;
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final latest = _latestRelease();
    final isLatest = latest != null && latest.tag == release.tag;
    final downloaded = _isReleaseDownloaded(release);

    final card = Container(
      key: ValueKey('mindustry-card-${release.tag}'),
      height: _MindustryDownloadPageState._cardHeight,
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: AppRadius.panelShape,
        border: Border.all(
          color: colors.border,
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
      child: CuPressable(
        onTap: () => _buildDownloadPopup(release),
        borderRadius: AppRadius.panelShape,
        padding: const EdgeInsets.all(AppSpacing.group),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.start,
          spacing: AppSpacing.related,
          children: [
            Row(
              spacing: AppSpacing.related,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildReleaseIcon(size: 36),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.inline,
                    children: [
                      Text(
                        release.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          color: colors.itemPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        release.tag,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.itemHint,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isLatest)
                  CuBadge(label: AppLocalizations.of(context).commonLatest, tone: CuBadgeTone.accent),
              ],
            ),
            Wrap(
              spacing: AppSpacing.inline,
              runSpacing: AppSpacing.inline,
              children: [
                if (downloaded)
                  CuBadge(
                    label: AppLocalizations.of(context).commonDownloaded,
                    tone: CuBadgeTone.success,
                  ),
                if (release.isBe)
                  CuBadge(
                    label: AppLocalizations.of(context).mindustryDlBadgeBe,
                    tone: CuBadgeTone.danger,
                  ),
                CuBadge(label: release.major.label, tone: CuBadgeTone.neutral),
              ],
            ),
            Text(
              AppLocalizations.of(context).mindustryDlReleasedOn(_releaseDate(release)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
            ),
          ],
        ),
      ),
    );
    return CuContextMenuOrSheet(
      menuBuilder: (_) => _buildVersionMenu(release),
      child: card,
    );
  }

  /// 版本列表行：与卡片同一套信息，行尾只留状态徽标
  Widget _buildVersionRow(MindustryRelease release) {
    MindustryDownloadPage.debugEntryBuildCount++;
    final latest = _latestRelease();
    final isLatest = latest != null && latest.tag == release.tag;
    final downloaded = _isReleaseDownloaded(release);
    return CuContextMenuOrSheet(
      menuBuilder: (_) => _buildVersionMenu(release),
      child: CuListTile(
        key: ValueKey('mindustry-row-${release.tag}'),
        onTap: () => _buildDownloadPopup(release),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.group,
          vertical: AppSpacing.related,
        ),
        leading: _buildReleaseIcon(size: 32),
        title: Text(release.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          _releaseSubtitle(release),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Wrap(
          spacing: AppSpacing.inline,
          children: [
            if (downloaded)
              CuBadge(label: AppLocalizations.of(context).commonDownloaded, tone: CuBadgeTone.success),
            if (isLatest)
              CuBadge(label: AppLocalizations.of(context).commonLatest, tone: CuBadgeTone.accent),
            if (release.isBe)
              CuBadge(label: AppLocalizations.of(context).mindustryDlBadgeBe, tone: CuBadgeTone.danger),
          ],
        ),
      ),
    );
  }

  /// 右键 / 长按菜单：下载 / 创建新版本、复制版本号
  List<ContextMenuEntry> _buildVersionMenu(MindustryRelease release) {
    final l10n = AppLocalizations.of(context);
    final downloaded = _isReleaseDownloaded(release);
    return [
      ContextMenuHeader(release.name),
      ContextMenuAction(
        icon: downloaded ? CuIcons.add : CuIcons.download,
        label: downloaded
            ? l10n.mindustryDlCreateNewVersion
            : l10n.mindustryDlDownloadThis,
        onSelected: () => _buildDownloadPopup(release),
      ),
      ContextMenuAction(
        icon: CuIcons.copy,
        label: l10n.mindustryDlCopyVersion,
        onSelected: () => _copyTag(release),
      ),
    ];
  }

  /// 版本图标位：品牌 logo 兜底
  Widget _buildReleaseIcon({required double size}) {
    final colors = AppColors.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: ClipRRect(
        borderRadius: AppRadius.itemShape,
        child: Image.asset(
          Images.mindustry,
          cacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
              .round()
              .clamp(1, 256),
          fit: BoxFit.contain,
        ),
      ),
    );
  }

  /// 轻量卡面：卡面底 + 面板圆角 + 1px 描边 + 轻投影
  BoxDecoration _cardSurfaceDecoration() {
    final colors = AppColors.of(context);
    return BoxDecoration(
      color: colors.cardBackground,
      borderRadius: AppRadius.panelShape,
      border: Border.all(color: colors.border, width: AppBorderWidth.hairline),
      boxShadow: [
        BoxShadow(
          color: colors.shadow,
          blurRadius: 12,
          offset: const Offset(0, 2),
        ),
      ],
    );
  }

  /// 滚动条总长估值：只用于 thumb 长度，误差不影响滚动能力
  double _estimateMaxScrollExtent({
    required double viewportHeight,
    required int columns,
    required MainLayoutTier tier,
  }) {
    final narrow = tier == MainLayoutTier.narrow;
    final latestRows =
        (_latestRelease() == null ? 0 : 1) + (_MindustryDownloadPageState._latestBeta == null ? 0 : 1);
    final headerHeight =
        (narrow ? 152.0 : 130.0) +
        12 +
        (latestRows == 0
            ? 0.0
            : 48.0 + latestRows * (_MindustryDownloadPageState._listRowHeight + AppSpacing.related)) +
        12 +
        20 +
        12 +
        (columns == 1 && _viewMode == CuCollectionViewMode.cards ? 80.0 : 64.0);
    final bodyHeight = _viewMode == CuCollectionViewMode.cards
        ? _rowCount(columns) * (_MindustryDownloadPageState._cardHeight + AppSpacing.related)
        : _rowCount(columns) * _MindustryDownloadPageState._listRowHeight;
    final spacerHeight = narrow ? 96.0 : 0.0;
    final contentHeight =
        AppSpacing.section * 2 + headerHeight + bodyHeight + spacerHeight;
    return (contentHeight - viewportHeight).clamp(0.0, double.infinity);
  }
}
