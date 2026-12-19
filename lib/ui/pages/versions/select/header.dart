part of 'version_select_page.dart';

extension _VersionSelectHeader on _VersionSelectPageState {
  /// 页内骨架区块的统一入场 / 退场包装：挂接外层路由舞台时间轴（四态全联动）
  ///
  /// 窗口换档重建子树时路由动画已完成，绑定它的元素天然停在静止态，不会重播
  Widget _sectionEnter(
    int order,
    Widget child, {
    StageTransitionBuilder? transitionBuilder,
  }) {
    return StageItem(
      slot: order,
      transitionBuilder: transitionBuilder ?? StageTransitions.fadeSlide(),
      child: child,
    );
  }

  /// 轻量卡面：与目录身份卡同一套卡面底 / 圆角 / 1px 描边，不做背景模糊
  BoxDecoration _cardSurfaceDecoration({bool shadow = false}) {
    final colors = AppColors.of(context);
    return BoxDecoration(
      color: colors.cardBackground,
      borderRadius: AppRadius.panelShape,
      border: Border.all(color: colors.border, width: AppBorderWidth.hairline),
      boxShadow: shadow
          ? [
              BoxShadow(
                color: colors.shadow,
                blurRadius: 12,
                offset: const Offset(0, 2),
              ),
            ]
          : null,
    );
  }

  /// 宽屏目录侧栏：整套侧栏包在一张卡里，内外衬与圆角取页面同一套令牌
  ///
  /// 用户口径「侧栏右侧不要分割线」：卡片只保留左 / 上 / 下三边描边，右侧留空，
  /// 靠卡面与页面底色差自然收边（圆角 / 投影 / 卡面语言照旧，不整块裸奔）；
  /// 因为不走 MainPageLayout 的侧栏槽位，也不会再有那条 1px 全高分割线。
  ///
  /// 第四批：
  /// - 顶部固定标题行「目录列表 / 分类列表」，刷新按钮移到标题行右对齐；
  /// - 目录条目在中间滚动区；添加 / 导入 / 扫描沉到侧栏底部固定，矮窗口也能滚；
  /// - 重命名 / 删除不属于侧栏操作区，移进内容区的目录身份卡；
  /// - 与内容区的间距收紧：去掉右侧外边距，间隙只由主滚动区左内衬
  ///   [AppSpacing.group] 提供；第五批把上边距从 [AppSpacing.section] 收到
  ///   [AppSpacing.related]，与左 / 下外边距成一套
  Widget _buildWideDirectoryRail() {
    final colors = AppColors.of(context);
    final rail = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.related,
        AppSpacing.related,
        0,
        AppSpacing.related,
      ),
      child: Container(
        // Row 给非 flex 子项的是松约束：卡片必须显式定宽，Column 里的
        // Expanded 标题行才有确定宽度可用
        width: _VersionSelectPageState._wideRailWidth - AppSpacing.related,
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
              title: isDesktop ? AppLocalizations.of(context).versionSelectFolderList : AppLocalizations.of(context).versionSelectCategoryList,
              // 刷新按钮从侧栏底部移到标题行，右对齐；按钮本身比顶栏那档小一号
              trailing: [_buildRefreshButton(size: _VersionSelectPageState._railHeaderActionSize)],
              // 追加验收 A：标题左缘对齐目录条目的图标列（条目 icon 左缘），
              // 不再贴卡片内衬；右侧内衬保持不变，刷新按钮仍右对齐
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
                // 卡片外侧只剩左 8 外边距（右侧间距交给内容区内衬）
                width: _VersionSelectPageState._wideRailWidth - AppSpacing.related,
                items: _buildDirectoryTiles(),
                itemsAtBottom: _buildRailActionTiles(),
              ),
            ),
          ],
        ),
      ),
    );
    return _sectionEnter(
      0,
      rail,
      transitionBuilder: StageTransitions.depthSlide(
        enterBegin: 0.985,
        exitEnd: 0.985,
      ),
    );
  }

  /// 宽屏侧栏底部操作：添加 / 导入 / 扫描沉底；刷新在标题行，
  /// 重命名 / 删除移进目录身份卡。操作组上方补一条 1px 分割线，
  /// 与卡片内其它分割线同口径（[AppColors.border] + [AppBorderWidth.hairline]）
  List<Widget> _buildRailActionTiles() {
    final colors = AppColors.of(context);
    return [
      SizedBox(
        height: AppBorderWidth.hairline,
        width: double.infinity,
        child: ColoredBox(color: colors.border),
      ),
      VersionActionTile(
        icon: CuIcons.folderAdd,
        label: isDesktop ? AppLocalizations.of(context).versionSelectAddFolder : AppLocalizations.of(context).versionSelectAddCategory,
        onTap: isDesktop ? _addNewFold : _addNewCategory,
      ),
      if (isDesktop) ...[
        VersionActionTile(
          icon: CuIcons.upload,
          label: AppLocalizations.of(context).versionSelectImportLocal,
          onTap: _importLocalGame,
        ),
        VersionActionTile(
          icon: CuIcons.gamepad,
          label: AppLocalizations.of(context).versionSelectScanSteam,
          onTap: _scanSteamVersions,
        ),
      ],
      if (Platform.isAndroid)
        VersionActionTile(
          icon: CuIcons.smartphone,
          label: AppLocalizations.of(context).versionSelectImportAndroidLocal,
          onTap: _importAndroidLocalGame,
        ),
    ];
  }

  List<Widget> _buildDirectoryTiles() {
    return [
      for (var i = 0; i < _versionFolds.length; i++)
        NavigationTile(
          icon: Icon(
            i == _VersionSelectPageState._index ? CuIcons.folderFilled : CuIcons.folder,
            size: AppIconSize.item,
          ),
          content: localizedVersionFoldName(context, _versionFolds[i].tag),
          lable: AppLocalizations.of(context).homeBoardVersionCount(_versionFolds[i].versions.length),
          hint: '${localizedVersionFoldName(context, _versionFolds[i].tag)}（${_versionFolds[i].versions.length}）',
          selected: i == _VersionSelectPageState._index,
          onTap: () => _switchFold(i),
        ),
    ];
  }

  Widget _buildMainScrollPane(MainLayoutTier tier) {
    final isPortrait = tier == MainLayoutTier.narrow;
    final pagePadding = isPortrait ? AppSpacing.group : AppSpacing.section;
    // 宽屏侧栏与内容卡之间的间距只由这里提供（AppSpacing.group，用户口径
    // 「与内容间隔小了」）；窄屏 / 标准档的内衬保持原值，不跟着变
    final leftPadding = tier == MainLayoutTier.wide
        ? AppSpacing.group
        : pagePadding;

    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth = (constraints.maxWidth - leftPadding - pagePadding)
            .clamp(200.0, double.infinity);
        final estimatedMax = _estimateMaxScrollExtent(
          tier: tier,
          contentWidth: contentWidth,
          viewportHeight: constraints.maxHeight,
        );

        final activeFold = _versionFolds[_VersionSelectPageState._index];
        return CuListView(
          // 档位切换会重建 / 重挂滚动区，用 PageStorage 找回原滚动位置
          key: const PageStorageKey<String>('version-select-main-scroll'),
          controller: _scrollController,
          showScrollbar: true,
          estimatedMaxScrollExtent: estimatedMax,
          padding: EdgeInsets.fromLTRB(
            leftPadding,
            pagePadding,
            pagePadding,
            AppSpacing.section,
          ),
          children: [
            // 文件夹切换为页面级舞台：整块目录身份卡 + 筛选工具栏 + 版本集合统一进退场
            SectionStage.section(
              stageId: 'version-fold-${_VersionSelectPageState._index}-${activeFold.path}',
              direction: _foldDirection,
              parentSlotOffset: 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildDirectoryCard(tier),
                  const SizedBox(height: AppSpacing.group),
                  _buildFilterToolbar(tier, availableWidth: contentWidth),
                  const SizedBox(height: AppSpacing.group),
                  _buildVersionStage(tier: tier, availableWidth: contentWidth),
                ],
              ),
            ),
            const ShellBottomNavSpacer(),
          ],
        );
      },
    );
  }

  /// 卡片网格的列数：窄屏 1 列，标准屏最多 2 列，宽屏按可用宽 2 / 3 列
  int _gridColumns({
    required MainLayoutTier tier,
    required double availableWidth,
  }) {
    return switch (tier) {
      MainLayoutTier.narrow => 1,
      MainLayoutTier.standard => availableWidth >= 480 ? 2 : 1,
      MainLayoutTier.wide =>
        availableWidth >= 780 ? 3 : (availableWidth >= 480 ? 2 : 1),
    };
  }

  /// 网格内容高：每行一张 128 高卡片 + 行距（估算用，实际由布局决定）
  double _estimatedGridHeight(int count, {required int columns}) {
    if (count <= 0) return 0;
    final rows = (count / columns).ceil();
    return rows * _VersionSelectPageState._cardHeight + (rows - 1) * AppSpacing.related;
  }

  /// 估计整页内容总高 → 估计最大滚动偏移，仅用于滚动条 thumb 长度
  ///
  /// 这里全部用页面已知的固定高度预算（卡高 / 行高 / 行数 / 工具条高），
  /// 不读真实布局，所以首帧就能给出稳定值；和真实 maxScrollExtent 的差
  /// 由探针记录，误差只影响 thumb 长度、不影响滚动能力
  double _estimateMaxScrollExtent({
    required MainLayoutTier tier,
    required double contentWidth,
    required double viewportHeight,
  }) {
    final isPortrait = tier == MainLayoutTier.narrow;
    final pagePadding = isPortrait ? AppSpacing.group : AppSpacing.section;
    final columns = _gridColumns(
      tier: tier,
      availableWidth: contentWidth,
    );

    // 目录身份卡：竖向「身份行 + 右下操作行」；窄屏身份列 3 行更高
    final cardHeight = isPortrait ? 132.0 : 113.0;
    // 分类页签 + 搜索 / 排序 / 视图：窄屏两行、横屏一行
    final toolbarHeight = isPortrait ? 134.0 : 90.0;

    final double stageHeight;
    final entries = _read == null ? null : _visibleEntries();
    if (entries == null) {
      stageHeight = isPortrait ? 196 : 210;
    } else if (entries.isEmpty) {
      stageHeight = isPortrait ? 196 : 210;
    } else if (_viewMode == VersionViewMode.list) {
      stageHeight = entries.length * kVersionRowHeight;
    } else {
      stageHeight = _estimatedGridHeight(entries.length, columns: columns);
    }

    final contentHeight =
        pagePadding + // 顶部页内衬
        cardHeight +
        AppSpacing.group + // 卡到工具条
        toolbarHeight +
        AppSpacing.group + // 工具条到内容
        stageHeight +
        AppSpacing.section; // 内容到页底
    // 竖屏底部浮岛占位（ShellBottomNavSpacer 展开态）
    final bottomReserve = isPortrait ? 96.0 : 0.0;
    return (contentHeight + bottomReserve - viewportHeight).clamp(
      0.0,
      double.infinity,
    );
  }

  /// 当前目录介绍卡：磨砂身份卡 + 「标题即切换器」+ 右下操作区。
  ///
  /// 规范「页内导航 · 手段 3」：目录切换收进卡标题下拉；低频目录操作
  /// （刷新 / 重命名 / 删除）收进卡右下操作区，不再占用页内顶栏。
  /// 切目录时长 / 曲线保持原来的 300ms 淡入上移 + 内容整段过渡
  ///
  /// 交互：**只有上部「版本介绍」是目录切换热区**（文件夹图标 + 标题 + 路径，
  /// 等同点标题）；底部「计数 + 刷新 / 更多」那行不参与整卡点击。上部热区里的
  /// 标题 / 刷新 / 更多各自是更深的 InkWell，会接走自己的点击；
  /// Enter / Space 由 [FocusableActionDetector] 走同一个 [_openFoldSwitcher]。
  Widget _buildDirectoryCard(MainLayoutTier tier) {
    final fold = _versionFolds[_VersionSelectPageState._index];
    final liked = fold.versions.where((version) => version.like).length;

    // 上部：内部圆角悬停高亮瓦片，右侧放置向下切换箭头，点击打开目录切换（窄屏底栏 / 桌面下拉）
    final header = Builder(
      builder: (cardAnchorContext) {
        final colors = AppColors.of(cardAnchorContext);
        return Semantics(
          button: true,
          label: isDesktop
              ? AppLocalizations.of(context).versionSelectFolderTooltip(localizedVersionFoldName(context, fold.tag), fold.versions.length, liked)
              : AppLocalizations.of(context).versionSelectCategoryTooltip(localizedVersionFoldName(context, fold.tag), fold.versions.length, liked),
          child: FocusableActionDetector(
            focusNode: _directoryCardFocusFor(_VersionSelectPageState._index),
            shortcuts: const {
              SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
              SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
              SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
            },
            actions: <Type, Action<Intent>>{
              ActivateIntent: CallbackAction<ActivateIntent>(
                onInvoke: (_) {
                  _openFoldSwitcher(cardAnchorContext);
                  return null;
                },
              ),
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.tight,
                AppSpacing.tight,
                AppSpacing.tight,
                0,
              ),
              child: CuPressable(
                onTap: () => _openFoldSwitcher(cardAnchorContext),
                borderRadius: AppRadius.itemShape,
                padding: const EdgeInsets.all(AppSpacing.related),
                child: Row(
                  spacing: AppSpacing.group,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _buildFoldIcon(),
                    Expanded(child: _buildFoldIdentity(fold)),
                    Icon(
                      CuIcons.chevronDown,
                      size: AppIconSize.item,
                      color: colors.itemSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        // 底部行：版本描述（数量统计）统一放在选卡下方 + 刷新 / 更多；不属于上部切换热区
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.group,
            AppSpacing.tight,
            AppSpacing.group,
            AppSpacing.group,
          ),
          child: Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(child: _buildFoldCounts(fold, liked)),
              _buildCardActions(),
            ],
          ),
        ),
      ],
    );

    final card = CuFrostedPanel(
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.panelShape,
      // 内衬已拆到上部热区 / 底部行各自 padding：卡片尺寸保持不变
      padding: EdgeInsets.zero,
      child: content,
    );
    return _sectionEnter(
      0,
      card,
      transitionBuilder: StageTransitions.depthSlide(
        enterBegin: 0.98,
        exitEnd: 0.985,
      ),
    );
  }

  /// 卡面小操作按钮：与顶栏按钮同档热区（[_VersionSelectPageState._navActionSize]），危险色可选
  Widget _buildCardAction({
    required IconData icon,
    required String hint,
    required VoidCallback onTap,
    bool danger = false,
  }) {
    final colors = AppColors.of(context);
    return HintLayer(
      hint: hint,
      child: CuPressable(
        onTap: onTap,
        borderRadius: AppRadius.controlShape,
        child: SizedBox(
          width: _VersionSelectPageState._navActionSize,
          height: _VersionSelectPageState._navActionSize,
          child: Icon(
            icon,
            size: AppIconSize.inline,
            color: danger ? colors.error : colors.itemSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildFoldIcon() {
    final colors = AppColors.of(context);
    return Container(
      width: AppControlHeight.standard,
      height: AppControlHeight.standard,
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: Icon(
        CuIcons.folder,
        size: AppIconSize.item,
        color: colors.itemSecondary,
      ),
    );
  }

  Widget _buildFoldIdentity(VersionFold fold) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isDefault = _VersionSelectPageState._index == 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.inline,
      children: [
        Row(
          spacing: AppSpacing.related,
          children: [
            Flexible(
              child: Text(
                localizedVersionFoldName(context, fold.tag),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleLarge?.copyWith(
                  color: colors.itemPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            CuBadge(
              label: isDefault ? AppLocalizations.of(context).commonDefault : AppLocalizations.of(context).commonCustom,
              tone: isDefault ? CuBadgeTone.accent : CuBadgeTone.neutral,
            ),
          ],
        ),
        if (!Platform.isAndroid && !Platform.isIOS)
          Text(
            formatPathForWrap(fold.resolvedPath),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              color: colors.itemHint,
              fontFamily: 'Consolas',
              fontFamilyFallback: const ['Courier New', 'monospace'],
            ),
          ),
      ],
    );
  }

  Widget _buildFoldCounts(VersionFold fold, int liked) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: .center,
      spacing: AppSpacing.group,
      children: [
        Flexible(
          child: Text(
            AppLocalizations.of(context).homeBoardVersionCount(fold.versions.length),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodyMedium?.copyWith(color: colors.itemPrimary),
          ),
        ),
        Flexible(
          child: Text(
            AppLocalizations.of(context).versionSelectLikedCount(liked),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
          ),
        ),
      ],
    );
  }

  /// 刷新按钮：图标 16、热区默认 [_VersionSelectPageState._navActionSize]（标准档顶栏 36）；
  /// 宽屏侧栏标题行传 [_VersionSelectPageState._railHeaderActionSize]（28）缩按钮不缩图标；
  /// 窄屏的刷新入口并进「更多」菜单里
  Widget _buildRefreshButton({double size = _VersionSelectPageState._navActionSize}) {
    final colors = AppColors.of(context);
    return HintLayer(
      hint: isDesktop
          ? AppLocalizations.of(context).versionSelectRefreshFolder
          : AppLocalizations.of(context).versionSelectRefreshCategory,
      child: CuPressable(
        onTap: () => _updateView(forceRefresh: true),
        borderRadius: AppRadius.controlShape,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(
            CuIcons.refresh,
            size: AppIconSize.inline,
            color: colors.itemSecondary,
          ),
        ),
      ),
    );
  }

  /// 打开目录切换菜单：窄屏走底栏菜单，桌面走正下方上下文菜单
  void _openFoldSwitcher(BuildContext anchorContext) {
    VersionSelectPage.foldSwitcherOpens++;
    if (AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(context))) {
      unawaited(
        CuBottomSheetMenu.showFromContextEntries(
          context,
          entries: _buildFoldSwitcherEntries(),
        ),
      );
      return;
    }
    ContextMenu.showBelow(
      context: anchorContext,
      entries: _buildFoldSwitcherEntries(),
      relocateOnReopen: true,
    );
  }

  /// 标题下拉的条目：各目录（图标 + 名称 + 版本数）+ 底部创建 / 导入 / 扫描
  List<ContextMenuEntry> _buildFoldSwitcherEntries() {
    final colors = AppColors.of(context);
    return [
      for (var i = 0; i < _versionFolds.length; i++)
        ContextMenuAction(
          // 与普通条目同一套图标渲染：图标槽边长 = ContextMenuStyle.iconSize
          // （AppIconSize.inline），选中行保留强调色 + 行尾打勾
          leading: Icon(
            i == _VersionSelectPageState._index ? CuIcons.folderFilled : CuIcons.folder,
            size: AppIconSize.inline,
            color: i == _VersionSelectPageState._index ? colors.interactive : colors.itemSecondary,
          ),
          label:
              '${localizedVersionFoldName(context, _versionFolds[i].tag)} · ${AppLocalizations.of(context).homeBoardVersionCount(_versionFolds[i].versions.length)}',
          checked: i == _VersionSelectPageState._index,
          onSelected: () => _switchFold(i),
        ),
      if (isDesktop || Platform.isAndroid) const ContextMenuDivider(),
      ContextMenuAction(
        icon: CuIcons.folderAdd,
        label: isDesktop ? AppLocalizations.of(context).versionSelectAddFolder : AppLocalizations.of(context).versionSelectAddCategory,
        onSelected: isDesktop ? _addNewFold : _addNewCategory,
      ),
      if (isDesktop) ...[
        ContextMenuAction(
          icon: CuIcons.upload,
          label: AppLocalizations.of(context).versionSelectImportLocal,
          onSelected: _importLocalGame,
        ),
        ContextMenuAction(
          icon: CuIcons.gamepad,
          label: AppLocalizations.of(context).versionSelectScanSteam,
          onSelected: _scanSteamVersions,
        ),
      ],
      if (Platform.isAndroid)
        ContextMenuAction(
          icon: CuIcons.smartphone,
          label: AppLocalizations.of(context).versionSelectImportAndroidLocal,
          onSelected: _importAndroidLocalGame,
        ),
    ];
  }

  /// 身份卡右下操作区：刷新 + 更多（目录级操作）
  Widget _buildCardActions() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.inline,
      children: [
        _buildCardAction(
          icon: CuIcons.refresh,
          hint: isDesktop
          ? AppLocalizations.of(context).versionSelectRefreshFolder
          : AppLocalizations.of(context).versionSelectRefreshCategory,
          onTap: () => _updateView(forceRefresh: true),
        ),
        _buildCardMoreMenu(),
      ],
    );
  }

  /// 身份卡「更多」：重命名 / 删除目录（删除仅非默认目录出现，危险色）
  Widget _buildCardMoreMenu() {
    return CuMenuButton(
      size: _VersionSelectPageState._navActionSize,
      hint: isDesktop
          ? AppLocalizations.of(context).versionSelectFolderActions
          : AppLocalizations.of(context).versionSelectCategoryActions,
      items: [
        CuMenuItem(
          icon: CuIcons.edit,
          label: isDesktop
              ? AppLocalizations.of(context).versionSelectRenameFolder
              : AppLocalizations.of(context).versionSelectRenameCategory,
          onSelected: () => _renameFold(_VersionSelectPageState._index),
        ),
        if (_VersionSelectPageState._index != 0)
          CuMenuItem(
            icon: CuIcons.trash,
            label: isDesktop
                ? AppLocalizations.of(context).versionSelectDeleteFolder
                : AppLocalizations.of(context).versionSelectDeleteCategory,
            danger: true,
            onSelected: () => _deleteFold(_VersionSelectPageState._index),
          ),
      ],
    );
  }

  /// 分类页签 + 严格同高的项目原生搜索 / 排序 / 视图切换控制栏
  ///
  /// 页签行、搜索、排序、视图按路由槽位 2 / 3 / 4 依次入场（与整页转场同一根时钟），
  /// 顺序上先页签、再搜索、最后两个右侧控件，避免整条工具条同时动
  Widget _buildFilterToolbar(
    MainLayoutTier tier, {
    required double availableWidth,
  }) {
    final isPortrait = tier == MainLayoutTier.narrow;
    // 主内容区不足 520（标准窗带左侧目录栏时常见 430~500）改用紧凑标签，避免 CuTabBar 溢出
    final compactTabs = isPortrait || availableWidth < 520;
    final stackControls = isPortrait || availableWidth < 460;
    final l10n = AppLocalizations.of(context);
    final names = [l10n.commonAll, l10n.versionSelectFilterVanilla, l10n.versionSelectFilterCopper, l10n.versionSelectFilterBeta];

    final search = _sectionEnter(2, _buildSearchField());
    final sort = _sectionEnter(3, _buildSortSelector(expanded: stackControls));
    final view = _sectionEnter(4, _buildViewSwitch());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        _sectionEnter(
          1,
          CuTabBar(
            tabs: [
              for (var i = 0; i < names.length; i++)
                compactTabs ? names[i] : '${names[i]} (${_countCategory(i)})',
            ],
            value: _category,
            onTap: _setCategory,
            trailing: _buildLikeToggle(compactTabs),
          ),
        ),
        if (stackControls)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              search,
              Row(
                spacing: AppSpacing.related,
                children: [
                  Expanded(child: sort),
                  view,
                ],
              ),
            ],
          )
        else
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(child: search),
              sort,
              view,
            ],
          ),
      ],
    );
  }

  /// 复用公共 [CuSearchField]：与排序下拉、视图分段严格同高
  Widget _buildSearchField() {
    return CuSearchField(
      controller: _searchController,
      hintText: AppLocalizations.of(context).versionSelectSearchHint,
      height: _VersionSelectPageState._toolbarControlHeight,
    );
  }

  /// 使用项目原生 [CuSelect]（基于 [DropdownLayer]）
  Widget _buildSortSelector({required bool expanded}) {
    return SizedBox(
      height: _VersionSelectPageState._toolbarControlHeight,
      child: CuSelect<VersionSortMode>(
        value: _sortMode,
        expanded: expanded,
        width: expanded ? double.infinity : 156,
        onChanged: _setSortMode,
        options: [
          for (final mode in VersionSortMode.values)
            CuSelectOption(
              value: mode,
              label: mode.localizedLabel(context),
              icon: CuIcons.sort,
            ),
        ],
      ),
    );
  }

  Widget _buildViewSwitch() {
    return CuViewModeSwitch(
      height: _VersionSelectPageState._toolbarControlHeight,
      mode: _viewMode == VersionViewMode.cards
          ? CuCollectionViewMode.cards
          : CuCollectionViewMode.list,
      onChanged: (mode) => _setViewMode(
        mode == CuCollectionViewMode.cards
            ? VersionViewMode.cards
            : VersionViewMode.list,
      ),
    );
  }

  Widget _buildLikeToggle(bool isPortrait) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final liked = _versionFolds.isEmpty
        ? 0
        : _versionFolds[_VersionSelectPageState._index].versions.where((v) => v.like).length;

    if (isPortrait) {
      return CuIconButton.compact(
        icon: _likeOnly ? CuIcons.starFilled : CuIcons.star,
        selected: _likeOnly,
        hint: AppLocalizations.of(context).versionSelectStarredOnlyHint(liked),
        onTap: _toggleLikeOnly,
      );
    }

    return SizedBox(
      height: AppControlHeight.compact,
      child: CuPressable(
        selected: _likeOnly,
        selectedColor: colors.selectedBackground,
        onTap: _toggleLikeOnly,
        borderRadius: AppRadius.controlShape,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.related),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.tight,
          children: [
            Icon(
              _likeOnly ? CuIcons.starFilled : CuIcons.star,
              size: AppIconSize.inline,
              color: _likeOnly ? colors.interactive : colors.itemSecondary,
            ),
            Text(
              AppLocalizations.of(context).versionSelectStarredChip(liked),
              style: textTheme.labelMedium?.copyWith(
                color: _likeOnly ? colors.itemPrimary : colors.itemSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 版本内容区（三层舞台嵌套：外层路由 → 中层数据/分类分项 → 内层视图形态分项）
  ///
}
