part of 'mindustry_download_page.dart';

extension _MindustryDownloadViews on _MindustryDownloadPageState {
  /// 页面正文：宽屏把分类侧栏与主滚动区拼成一行；窄屏 / 标准档只有主滚动区
  Widget _buildPageBody(MainLayoutTier tier) {
    final wide = tier == MainLayoutTier.wide;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide)
          StageItem(
            slot: 0,
            transitionBuilder: StageTransitions.depthSlide(
              enterBegin: 0.98,
              exitEnd: 0.985,
            ),
            child: _buildWideCategoryRail(),
          )
        else
          const SizedBox.shrink(),
        Expanded(child: _buildMainScrollPane(tier)),
      ],
    );
  }

  /// 宽屏分类侧栏：完整四边描边的浮卡，标题行放刷新，底部分类操作按需沉底
  Widget _buildWideCategoryRail() {
    final colors = AppColors.of(context);
    final railWidth =
        _MindustryDownloadPageState._wideRailWidth - AppSpacing.related;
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
        icon: const Icon(CuIcons.gridView, size: AppIconSize.item),
        content: AppLocalizations.of(context).commonAll,
        lable: AppLocalizations.of(
          context,
        ).homeBoardVersionCount(_totalVersionCount()),
        hint: AppLocalizations.of(
          context,
        ).mindustryDlAllTooltip(_totalVersionCount()),
        selected: _category == 0,
        onTap: () => _setCategory(0),
      ),
      for (var i = 0; i < _categories.length; i++)
        NavigationTile(
          icon: const Icon(CuIcons.layers, size: AppIconSize.item),
          content: _categories[i].major.label,
          lable: AppLocalizations.of(
            context,
          ).homeBoardVersionCount(_categories[i].count),
          hint: '${_categories[i].major.label} (${_categories[i].count})',
          selected: _category == i + 1,
          onTap: () => _setCategory(i + 1),
        ),
    ];
  }

  /// 侧栏底部操作：下载指定 build（只用国内源时没有 BE，也不留空分割线）
  List<Widget> _buildRailActions() {
    if (config.setting.downloadOptions.bodySource ==
        BodySourceStrategy.domesticOnly) {
      return const [];
    }
    final colors = AppColors.of(context);
    return [
      SizedBox(
        height: AppBorderWidth.hairline,
        width: double.infinity,
        child: ColoredBox(color: colors.border),
      ),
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
    final leftPadding = tier == MainLayoutTier.wide
        ? AppSpacing.group
        : pagePadding;

    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth = (constraints.maxWidth - leftPadding - pagePadding)
            .clamp(200.0, double.infinity);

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
            tier: tier,
          ),
          children: [
            StageItem(
              key: const ValueKey('mindustry-identity-item'),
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
            _buildLatestStage(
              latest: latest,
              beta: beta,
              compact: contentWidth < 460,
            ),
            StageItem(
              key: const ValueKey('mindustry-stats-item'),
              slot: 2,
              transitionBuilder: StageTransitions.fadeSlide(),
              child: Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.group),
                child: _buildStatsRow(availableWidth: contentWidth),
              ),
            ),
            StageItem(
              key: const ValueKey('mindustry-toolbar-item'),
              slot: 3,
              transitionBuilder: StageTransitions.fadeSlide(),
              child: Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.group),
                child: _buildToolbar(tier: tier, availableWidth: contentWidth),
              ),
            ),
            _buildCollectionStage(compact: contentWidth < 480),
            const ShellBottomNavSpacer(),
          ],
        );
      },
    );
  }

  /// 是否处于「有数据可展示」的稳态
  bool get _hasRows => !_loading && !_failed && _visible.isNotEmpty;

  /// 最新版本快捷区舞台：保持列表槽位恒定并在载入完成后播放舞台入场，避免顶掉下方列表舞台
  Widget _buildLatestStage({
    required MindustryRelease? latest,
    required MindustryRelease? beta,
    required bool compact,
  }) {
    final hasLatest = latest != null || beta != null;
    final latestStageId = hasLatest
        ? 'mindustry-latest-${latest?.tag ?? ''}-${beta?.tag ?? ''}'
        : 'mindustry-latest-empty';
    return SectionStage.section(
      key: const ValueKey('mindustry-latest-stage'),
      stageId: latestStageId,
      direction: StageDirection.vertical,
      parentSlotOffset: 1,
      animateHeight: true,
      child: hasLatest
          ? StageItem(
              slot: 0,
              transitionBuilder: StageTransitions.fadeSlide(),
              child: Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.group),
                child: _buildLatestBlock(
                  latest: latest,
                  beta: beta,
                  compact: compact,
                ),
              ),
            )
          : const SizedBox.shrink(),
    );
  }

  /// 版本集合舞台：响应分类 / 排序 / 三态切换（纯列表视图，无骨架占位）
  Widget _buildCollectionStage({required bool compact}) {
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
      key: const ValueKey('mindustry-collection-stage'),
      stageId: dataStageId,
      direction: _dataDirection,
      parentSlotOffset: _MindustryDownloadPageState._firstEntrySlot,
      child: !_hasRows
          ? _buildStateCard()
          : _buildListView(items: items, compact: compact),
    );
  }

  /// 三态内容卡：加载指示 / 失败重试 / 空态
  Widget _buildStateCard() {
    final Widget child;
    if (_loading) {
      final colors = AppColors.of(context);
      child = Container(
        decoration: _cardSurfaceDecoration(),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.page),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.related,
            children: [
              const DotMatrixLoading(size: 64),
              Text(
                AppLocalizations.of(context).versionSelectLoadingList,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.itemHint,
                ),
              ),
            ],
          ),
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

  /// 单卡列表视图：统一背景卡面外饰 + 圆角裁剪 + 分割线无圆角瓦片 + 行级懒加载
  Widget _buildListView({
    required List<MindustryRelease> items,
    required bool compact,
  }) {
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
          child: CuListTileStyle(
            borderRadius: BorderRadius.zero,
            child: CuLazyColumn(
              itemCount: items.length,
              estimatedItemExtent: _MindustryDownloadPageState._listRowHeight,
              spacing: AppBorderWidth.hairline,
              cacheKey: 'mindustry-list-$_dataEpoch',
              itemKeyBuilder: (index) => ValueKey(
                '${items[index].isBe ? 'be-' : ''}${items[index].tag}',
              ),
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
                key: ValueKey(
                  'mindustry-row-stage-${items[index].isBe ? 'be-' : ''}${items[index].tag}',
                ),
                slot: CuCollectionView.waveSlot(index, columns: 1, baseSlot: 1),
                transitionBuilder: StageTransitions.fadeSlide(
                  enterBegin: 0.98,
                  exitEnd: 0.985,
                ),
                child: _buildVersionRow(items[index], compact: compact),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 顶部身份卡：宽屏下刷新与指定 build 已在左侧栏常驻，身份卡保持简洁不重复
  Widget _buildIdentityCard(MainLayoutTier tier) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isPortrait = tier == MainLayoutTier.narrow;
    final showActions = tier != MainLayoutTier.wide;

    return LayoutBuilder(
      builder: (context, constraints) {
        final stackActions =
            showActions && (isPortrait || constraints.maxWidth < 540);
        final actions = showActions
            ? <Widget>[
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
              ]
            : const <Widget>[];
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
                  if (showActions && !stackActions) ...actions,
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

  /// 最新版本快捷下载：最新正式版 + 最新预览版，点行或按钮直接进下载弹窗
  Widget _buildLatestBlock({
    required MindustryRelease? latest,
    required MindustryRelease? beta,
    required bool compact,
  }) {
    return CuContentPanel(
      title: AppLocalizations.of(context).mindustryDlLatestTitle,
      subtitle: AppLocalizations.of(context).mindustryDlLatestSub,
      flush: true,
      divider: true,
      children: [
        if (latest != null)
          _buildLatestTile(
            label: AppLocalizations.of(context).mindustryDlLatestRelease,
            release: latest,
            compact: compact,
          ),
        if (beta != null)
          _buildLatestTile(
            label: AppLocalizations.of(context).mindustryDlLatestBe,
            release: beta,
            compact: compact,
          ),
      ],
    );
  }

  /// 最新版快捷行：名称 + 日期 + 下载 / 创建新版本按钮
  Widget _buildLatestTile({
    required String label,
    required MindustryRelease release,
    required bool compact,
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
      title: downloaded && !compact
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
          : Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: downloaded && compact
          ? Row(
              spacing: AppSpacing.tight,
              children: [
                Flexible(
                  child: Text(
                    '${release.name} · ${_releaseDate(release)}',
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
          : Text(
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
        CuSelectOption(
          value: 0,
          label: AppLocalizations.of(
            context,
          ).mindustryDlAllCount(_totalVersionCount()),
        ),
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
    final l10n = AppLocalizations.of(context);
    final stats = Text(
      _loading ? l10n.versionSelectLoadingList : _buildStatsLine(l10n),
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

  /// 工具栏：搜索 + 分类 + 排序（内置升降序切换）；窄屏 / 空间不足时折行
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
        width: veryCompact ? double.infinity : 148,
        sortDescending: _sortDescending,
        onSortOrderChanged: _setSortDescending,
        onChanged: _setSortMode,
        options: [
          for (final mode in _ReleaseSortMode.values)
            CuSelectOption(
              value: mode,
              label: mode.localizedLabel(context),
              icon: CuIcons.sort,
            ),
        ],
      ),
    );
    if (!showCategory) {
      return Row(
        spacing: AppSpacing.related,
        children: [Expanded(child: search), sort],
      );
    }
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.related,
        children: [
          search,
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(child: category!),
              veryCompact ? Expanded(child: sort) : sort,
            ],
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
          icon: CuIcons.wifiOff,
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
          icon: _searchQuery.isNotEmpty ? CuIcons.searchOff : CuIcons.inbox,
          title: title,
          message: message,
          action: CuButton(
            label: hasFilters
                ? AppLocalizations.of(context).commonClearFilters
                : AppLocalizations.of(context).mindustryDlRefreshList,
            icon: hasFilters ? CuIcons.filterOff : CuIcons.refresh,
            kind: CuButtonKind.plain,
            onTap: hasFilters ? _clearFilters : _refreshVersions,
          ),
        ),
      ),
    );
  }

  /// 版本列表行：窄屏将状态徽标上移至标题行，释放副标题整行宽度保证日期列不被挤爆
  Widget _buildVersionRow(MindustryRelease release, {required bool compact}) {
    MindustryDownloadPage.debugEntryBuildCount++;
    final l10n = AppLocalizations.of(context);
    final latest = _latestRelease();
    final isLatest = latest != null && latest.tag == release.tag;
    final downloaded = _isReleaseDownloaded(release);

    final badges = <Widget>[
      if (downloaded)
        CuBadge(label: l10n.commonDownloaded, tone: CuBadgeTone.success),
      if (isLatest)
        CuBadge(label: l10n.commonLatest, tone: CuBadgeTone.accent),
      if (release.isBe)
        CuBadge(label: l10n.mindustryDlBadgeBe, tone: CuBadgeTone.danger),
    ];

    final tagWidth = compact ? 68.0 : 84.0;
    final majorWidth = compact ? 42.0 : 52.0;

    return CuContextMenuOrSheet(
      menuBuilder: (_) => _buildVersionMenu(release),
      child: CuListTile(
        key: ValueKey(
          'mindustry-row-${release.isBe ? 'be-' : ''}${release.tag}',
        ),
        onTap: () => _buildDownloadPopup(release),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.group,
          vertical: AppSpacing.related,
        ),
        leading: _buildReleaseIcon(size: 32),
        title: compact && badges.isNotEmpty
            ? Row(
                spacing: AppSpacing.tight,
                children: [
                  Expanded(
                    child: Text(
                      release.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  ...badges,
                ],
              )
            : Text(release.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Row(
          spacing: compact ? AppSpacing.tight : AppSpacing.related,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: tagWidth,
              child: _buildAlignedInfoCell(
                icon: CuIcons.tag,
                text: release.tag,
              ),
            ),
            SizedBox(
              width: majorWidth,
              child: _buildAlignedInfoCell(
                icon: CuIcons.layers,
                text: release.major.label,
              ),
            ),
            Expanded(
              child: _buildAlignedInfoCell(
                icon: CuIcons.history,
                text: _releaseDate(release),
              ),
            ),
          ],
        ),
        trailing: !compact && badges.isNotEmpty
            ? Wrap(spacing: AppSpacing.inline, children: badges)
            : null,
      ),
    );
  }

  /// 对齐的单项信息格：图标 + 单行省略文案，保证每列信息竖向对齐
  Widget _buildAlignedInfoCell({
    required IconData icon,
    required String text,
  }) {
    final colors = AppColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: AppSpacing.inline,
      children: [
        Icon(icon, size: AppIconSize.inline, color: colors.itemHint),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: colors.itemHint),
          ),
        ),
      ],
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
    required MainLayoutTier tier,
  }) {
    final narrow = tier == MainLayoutTier.narrow;
    final latestRows =
        (_latestRelease() == null ? 0 : 1) +
        (_MindustryDownloadPageState._latestBeta == null ? 0 : 1);
    final headerHeight =
        (narrow ? 152.0 : 130.0) +
        12 +
        (latestRows == 0
            ? 0.0
            : 48.0 +
                  latestRows *
                      (_MindustryDownloadPageState._listRowHeight +
                          AppSpacing.related)) +
        12 +
        20 +
        12 +
        (narrow ? 80.0 : 64.0);
    final bodyHeight =
        _visible.length * _MindustryDownloadPageState._listRowHeight;
    final spacerHeight = narrow ? 96.0 : 0.0;
    final contentHeight =
        AppSpacing.section * 2 + headerHeight + bodyHeight + spacerHeight;
    return (contentHeight - viewportHeight).clamp(0.0, double.infinity);
  }
}
