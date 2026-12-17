part of 'mindustry_download_page.dart';

extension _MindustryDownloadActions on _MindustryDownloadPageState {
  // ── 数据 ──

  /// 加载一次版本列表并把结果落进缓存；连续刷新用代号丢弃旧回包
  Future<void> _loadVersionAssets() async {
    final generation = ++_loadGeneration;
    bool ok;
    try {
      ok = await _fetchVersionAssets();
    } catch (error) {
      addLogAndPrint(
        .warning,
        '版本列表加载失败：${removeNewlines('$error')}',
        tag: 'MindustryDownload',
      );
      ok = false;
    }
    if (!mounted || generation != _loadGeneration) return;
    _setState(() {
      _loading = false;
      _failed = !ok;
      _recomputeFilters();
    });
  }

  /// 版本列表：来源策略决定列表从哪来，保证列出来的版本都下得动
  ///
  /// - 只用国内源：只列国内源有的版本 —— 不合快照，快照里的老版本（v125.1 及以下）
  ///   国内源没有，列出来选中也是没有可用下载来源
  /// - 只用官方源：完全不碰国内主机，列表走官方 API，失败退快照
  /// - 优先两档：国内 manifest 优先，失败退官方 API，再与快照合并补老版本
  Future<bool> _fetchVersionAssets() async {
    MindustryDownloadPage.debugFetchCount++;
    if (MindustryDownloadPage.debugForceLoading) {
      return Completer<bool>().future;
    }
    final bodySource = config.setting.downloadOptions.bodySource;

    //列表是按来源策略拉的：策略没变、列表还在，就直接用缓存
    if (_MindustryDownloadPageState._versionList.isNotEmpty && _MindustryDownloadPageState._versionListSource == bodySource) {
      return true;
    }
    _MindustryDownloadPageState._versionList.clear();
    _MindustryDownloadPageState._latestBeta = null;
    _MindustryDownloadPageState._versionListSource = bodySource;

    final snapshot = MindustryReleaseListSnapshot.parse(
      await RemoteData.load(mindustryVersionsFile),
    );
    final isDomesticOnly = bodySource == BodySourceStrategy.domesticOnly;

    List<MindustryRelease> latest;
    if (isDomesticOnly) {
      try {
        latest = await _fetchManifestReleases();
      } catch (e) {
        addLogAndPrint(
          .warning,
          '国内源版本列表拿不到：${removeNewlines('$e')}',
          tag: 'MindustryDownload',
        );
        latest = const [];
      }
      _MindustryDownloadPageState._versionList
        ..clear()
        ..addAll(latest);
    } else if (bodySource == BodySourceStrategy.githubOnly) {
      try {
        latest = await _fetchLatestReleases();
      } catch (e) {
        addLogAndPrint(
          .warning,
          '获取最新版本列表失败，只列快照里的版本：${removeNewlines('$e')}',
          tag: 'MindustryDownload',
        );
        latest = const [];
      }
      _MindustryDownloadPageState._versionList
        ..clear()
        ..addAll(MindustryReleaseListSnapshot.merge(snapshot, latest));
    } else {
      try {
        latest = await _fetchManifestReleases();
      } catch (e) {
        addLogAndPrint(
          .warning,
          '国内源版本列表拿不到，退 GitHub API：${removeNewlines('$e')}',
          tag: 'MindustryDownload',
        );
        try {
          latest = await _fetchLatestReleases();
        } catch (e) {
          addLogAndPrint(
            .warning,
            '获取最新版本列表失败，只列快照里的版本：${removeNewlines('$e')}',
            tag: 'MindustryDownload',
          );
          latest = const [];
        }
      }
      _MindustryDownloadPageState._versionList
        ..clear()
        ..addAll(MindustryReleaseListSnapshot.merge(snapshot, latest));
    }

    //be 的 build 太多，只取最新一条，其余走「下载指定 build」；
    //国内 manifest 里没有 BE，只用国内源时这段整个不显示
    if (isDomesticOnly) {
      _MindustryDownloadPageState._latestBeta = null;
    } else {
      try {
        _MindustryDownloadPageState._latestBeta = await _fetchLatestBeta();
      } catch (e) {
        addLogAndPrint(
          .warning,
          '获取最新 be 版本失败：${removeNewlines('$e')}',
          tag: 'MindustryDownload',
        );
        _MindustryDownloadPageState._latestBeta = null;
      }
    }
    return _MindustryDownloadPageState._versionList.isNotEmpty;
  }

  /// 取国内源的版本清单（一次拿全量，本体地址也直接指向它）
  Future<List<MindustryRelease>> _fetchManifestReleases() async {
    final response = await cio.get<String>(
      mindustryManifestUrl,
      responseType: ResponseType.plain,
    );
    return parseMindustryManifest(response.data ?? '');
  }

  /// 取官方最新一页 release（一页 100 条，够覆盖新版本）
  Future<List<MindustryRelease>> _fetchLatestReleases() async {
    final releases = await _fetchReleaseArray(
      '$githubMindustryUrl?per_page=$mindustryVersionPageSize',
    );
    return [
      for (final release in releases)
        MindustryRelease.fromGithubJson(release as Map<String, dynamic>),
    ];
  }

  Future<MindustryRelease> _fetchLatestBeta() async {
    final releases = await _fetchReleaseArray('$githubBeUrl?per_page=1');
    return MindustryRelease.fromGithubJson(
      releases.first as Map<String, dynamic>,
    );
  }

  /// 取 release 数组，防御式解析
  ///
  /// 不能直接用 `cio.get<List<dynamic>>`：dio 只在响应 content-type 是 JSON 时
  /// 才 `jsonDecode`，而镜像节点回包有时带非 json 的 content-type（或直接是 HTML
  /// 错误页）——此时 data 是 String，强转就会抛
  /// `type 'String' is not a subtype of type 'List<dynamic>?'`；这里拿原始串自己
  /// 解析，内容不对抛清晰错误（调用方回退快照）
  Future<List<dynamic>> _fetchReleaseArray(String url) async {
    final response = await cio.get<String>(
      url,
      headers: gameDownloadHeaders,
      responseType: ResponseType.plain,
    );
    final raw = response.data ?? '';

    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      throw FormatException('release 响应不是 JSON：${_MindustryDownloadPageState._preview(raw)}');
    }
    if (decoded is! List) {
      throw FormatException('release 响应不是 JSON 数组：${_MindustryDownloadPageState._preview(raw)}');
    }
    return decoded;
  }

  /// 重算分类缓存、可见列表与统计文案（数据 / 分类 / 排序 / 搜索变化时调用）
  void _recomputeFilters() {
    final categories = <_MajorFilter>[];
    for (final major in MindustryMajorVersion.values) {
      final versions = <MindustryRelease>[
        for (final release in _MindustryDownloadPageState._versionList)
          if (release.assets.isNotEmpty && release.major == major) release,
      ];
      if (versions.isEmpty) continue;
      categories.add((
        major: major,
        count: versions.length,
        range: _rangeSummaryOf(major, versions),
      ));
    }
    _categories = categories;
    if (_category > categories.length) _category = 0;

    final selected = _selectedMajor();
    final query = _searchQuery.toLowerCase();
    final visible = <MindustryRelease>[
      ..._MindustryDownloadPageState._versionList,
      ?_MindustryDownloadPageState._latestBeta,
    ].where((release) {
      if (release.assets.isEmpty) return false;
      if (selected != null && release.major != selected) return false;
      if (query.isEmpty) return true;
      return release.name.toLowerCase().contains(query) ||
          release.tag.toLowerCase().contains(query);
    }).toList();
    visible.sort(_compareReleases);
    _visible = visible;
    _statsLine = _buildStatsLine();
  }

  /// 当前分类选中的大版本；「全部」为 null
  MindustryMajorVersion? _selectedMajor() {
    if (_category <= 0 || _category > _categories.length) return null;
    return _categories[_category - 1].major;
  }

  /// 最新正式版：列表第一项（列表本身已按新到旧排）
  MindustryRelease? _latestRelease() =>
      _MindustryDownloadPageState._versionList.isEmpty ? null : _MindustryDownloadPageState._versionList.first;

  /// 全部条目数：正式版列表 + 一条最新 BE 预览
  int _totalVersionCount() =>
      _MindustryDownloadPageState._versionList.length + (_MindustryDownloadPageState._latestBeta == null ? 0 : 1);

  int _compareReleases(MindustryRelease a, MindustryRelease b) {
    return switch (_sortMode) {
      _ReleaseSortMode.latest => (b.buildNumber ?? 0).compareTo(
        a.buildNumber ?? 0,
      ),
      _ReleaseSortMode.buildAsc => (a.buildNumber ?? 0).compareTo(
        b.buildNumber ?? 0,
      ),
      _ReleaseSortMode.name => a.name.toLowerCase().compareTo(
        b.name.toLowerCase(),
      ),
    };
  }

  /// 分段说明：区间上界取**实际列出来的最后那个版本**
  ///
  /// 不拿下一档的起点当上界——那个版本属于下一档（v4 的上界是 v96，不是 v97）
  String _rangeSummaryOf(
    MindustryMajorVersion major,
    List<MindustryRelease> versions,
  ) {
    final minBuild = major.minBuild;
    if (major.maxBuild == null) return 'v${_trimBuild(minBuild)}+';

    var lastBuild = minBuild;
    for (final version in versions) {
      final build = version.buildNumber;
      if (build != null && build > lastBuild) lastBuild = build;
    }
    return 'v${_trimBuild(minBuild)} ~ v${_trimBuild(lastBuild)}';
  }

  /// build 号去掉多余的小数位（41.0 → 41、104.6 原样）
  String _trimBuild(double build) => build == build.roundToDouble()
      ? build.toInt().toString()
      : build.toString();

  /// 版本发布日期：只取日期部分，空值给占位
  String _releaseDate(MindustryRelease release) {
    final date = release.releaseDate.split('T').first;
    return date.isEmpty ? AppL10n.current.dlActDateUnknown : date;
  }

  /// 列表行的副标题：大版本 · 日期 · 来源标签
  String _releaseSubtitle(MindustryRelease release) {
    final parts = [
      release.major.label,
      _releaseDate(release),
      if (release.isBe) AppL10n.current.dlActBeTag,
    ];
    return parts.join(' · ');
  }

  /// 当前来源策略的一句话说明
  String _bodySourceLabel() {
    final l10n = AppLocalizations.of(context);
    return switch (config.setting.downloadOptions.bodySource) {
      BodySourceStrategy.domesticFirst => l10n.dlActSourceDomesticFirst,
      BodySourceStrategy.githubFirst => l10n.dlActSourceGithubFirst,
      BodySourceStrategy.domesticOnly => l10n.dlActSourceDomesticOnly,
      BodySourceStrategy.githubOnly => l10n.dlActSourceGithubOnly,
    };
  }

  /// 统计行文案：全部时给总数 + 最新，分类时给该版本区间的条数与区间
  String _buildStatsLine() {
    final l10n = AppL10n.current;
    final total = _totalVersionCount();
    if (_category == 0) {
      final latest = _latestRelease();
      return latest == null
          ? l10n.dlActStatsTotal(total)
          : l10n.dlActStatsTotalLatest(total, latest.name);
    }
    final filter = _categories[_category - 1];
    return l10n.dlActStatsCategory(
      filter.major.label,
      filter.count,
      filter.range,
    );
  }

  void _onSearchChanged() {
    final next = _searchController.text.trim();
    if (next == _searchQuery) return;
    _setState(() {
      _searchQuery = next;
      _recomputeFilters();
    });
  }

  void _setCategory(int index) {
    if (index == _category) return;
    final forward = index > _category;
    _setState(() {
      _category = index;
      _dataDirection = StageDirection.horizontal(forward: forward);
      _dataEpoch++;
      _recomputeFilters();
    });
  }

  void _setSortMode(_ReleaseSortMode mode) {
    if (mode == _sortMode) return;
    _setState(() {
      _sortMode = mode;
      _dataDirection = StageDirection.none;
      _dataEpoch++;
      _recomputeFilters();
    });
  }

  void _setViewMode(CuCollectionViewMode mode) {
    if (mode == _viewMode) return;
    _setState(() => _viewMode = mode);
    unawaited(PageViewModeStore.write(_MindustryDownloadPageState._viewModeKey, mode));
  }

  void _clearFilters() {
    _searchController.clear();
    _setState(() {
      _searchQuery = '';
      _category = 0;
      _dataDirection = StageDirection.none;
      _dataEpoch++;
      _recomputeFilters();
    });
  }

  /// 手动刷新：清掉内存里的列表、be 与缓存，重新拉一遍
  void _refreshVersions() {
    _setState(() {
      _MindustryDownloadPageState._versionList.clear();
      _MindustryDownloadPageState._latestBeta = null;
      _category = 0;
      _categories = const [];
      _visible = const [];
      _statsLine = '';
      _loading = true;
      _failed = false;
      _loadVersionAssets();
    });
  }

  Future<void> _copyTag(MindustryRelease release) async {
    await Clipboard.setData(ClipboardData(text: release.tag));
    if (!mounted) return;
    showToast(
      context: context,
      text: AppLocalizations.of(context).dlActCopiedTag(release.tag),
      icon: CuIcons.check,
      tone: CuNoticeTone.success,
    );
  }

  Future<void> _buildDownloadPopup(MindustryRelease mindustry) async {
    final state = _DownloadMindustryState(mindustry);
    final l10n = AppLocalizations.of(context);
    try {
      await CuDialog.showPanel<void>(
        context,
        title: state.hasReusableBody
            ? l10n.dlActCreateVersionTitle(mindustry.name)
            : l10n.dlActDownloadTitle(mindustry.name),
        icon: state.hasReusableBody ? CuIcons.add : CuIcons.download,
        maxWidth: 460,
        builder: (dialogContext) => _DownloadMindustryBody(
          dialogContext: dialogContext,
          state: state,
        ),
        footerBuilder: (dialogContext) => _DownloadMindustryFooter(
          dialogContext: dialogContext,
          state: state,
        ),
      );
    } finally {
      state.dispose();
    }
  }

  /// 输入 build 号下载 be：先查 release，拿到元数据再走统一的下载弹窗
  Future<void> _openBeBuildDownload() async {
    final state = _BeBuildState();
    final MindustryRelease? mindustryMeta;
    try {
      mindustryMeta = await CuDialog.showPanel<MindustryRelease>(
        context,
        title: AppLocalizations.of(context).dlActDownloadBeTitle,
        icon: Icons.manage_search_rounded,
        maxWidth: 420,
        builder: (dialogContext) =>
            _BeBuildBody(dialogContext: dialogContext, state: state),
        footerBuilder: (dialogContext) =>
            _BeBuildFooter(dialogContext: dialogContext, state: state),
      );
    } finally {
      state.dispose();
    }
    if (mindustryMeta == null || !mounted) return;
    await _buildDownloadPopup(mindustryMeta);
  }

  // ── 构建 ──
}
