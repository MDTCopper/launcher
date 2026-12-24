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
      _dataDirection = StageDirection.vertical;
      _recomputeFilters();
    });
  }

  /// 版本列表：来源策略决定列表从哪来，保证列出来的版本都下得动
  Future<bool> _fetchVersionAssets() async {
    MindustryDownloadPage.debugFetchCount++;
    final customLoader = MindustryDownloadPage.debugFetchLoader;
    if (customLoader != null) {
      return customLoader();
    }
    if (MindustryDownloadPage.debugForceLoading) {
      return Completer<bool>().future;
    }
    final bodySource = config.setting.downloadOptions.bodySource;

    if (_MindustryDownloadPageState._versionList.isNotEmpty &&
        _MindustryDownloadPageState._versionListSource == bodySource) {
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

  Future<List<MindustryRelease>> _fetchManifestReleases() async {
    final response = await cio.get<String>(
      mindustryManifestUrl,
      responseType: ResponseType.plain,
    );
    return parseMindustryManifest(response.data ?? '');
  }

  Future<List<MindustryRelease>> _fetchLatestReleases() async {
    final releases = await _fetchReleaseArray(
      '$githubMindustryUrl?per_page=$mindustryVersionPageSize',
    );
    return [
      for (final release in releases)
        MindustryRelease.fromGithubJson(release as Map<String, dynamic>),
    ];
  }

  Future<MindustryRelease?> _fetchLatestBeta() async {
    final releases = await _fetchReleaseArray('$githubBeUrl?per_page=1');
    if (releases.isEmpty || releases.first is! Map<String, dynamic>) {
      return null;
    }
    return MindustryRelease.fromGithubJson(
      releases.first as Map<String, dynamic>,
    );
  }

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
      throw FormatException(
        'release 响应不是 JSON：${_MindustryDownloadPageState._preview(raw)}',
      );
    }
    if (decoded is! List) {
      throw FormatException(
        'release 响应不是 JSON 数组：${_MindustryDownloadPageState._preview(raw)}',
      );
    }
    return decoded;
  }

  /// 全部带可下载资产的版本（正式版 + 最新 BE），作为分类计数、总计与列表的唯一口径
  Iterable<MindustryRelease> _installableReleases() sync* {
    for (final release in _MindustryDownloadPageState._versionList) {
      if (release.assets.isNotEmpty) yield release;
    }
    final beta = _MindustryDownloadPageState._latestBeta;
    if (beta != null && beta.assets.isNotEmpty) {
      yield beta;
    }
  }

  void _recomputeFilters() {
    final allInstallable = _installableReleases().toList(growable: false);
    final categories = <_MajorFilter>[];
    for (final major in MindustryMajorVersion.values) {
      final versions = <MindustryRelease>[
        for (final release in allInstallable)
          if (release.major == major) release,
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
    final visible = allInstallable.where((release) {
      if (selected != null && release.major != selected) return false;
      if (query.isEmpty) return true;
      return release.name.toLowerCase().contains(query) ||
          release.tag.toLowerCase().contains(query);
    }).toList();
    visible.sort(_compareReleases);
    _visible = visible;
  }

  MindustryMajorVersion? _selectedMajor() {
    if (_category <= 0 || _category > _categories.length) return null;
    return _categories[_category - 1].major;
  }

  MindustryRelease? _latestRelease() {
    MindustryRelease? best;
    for (final release in _MindustryDownloadPageState._versionList) {
      if (release.assets.isEmpty) continue;
      if (best == null) {
        best = release;
        continue;
      }
      final currentBuild = release.buildNumber ?? -1;
      final bestBuild = best.buildNumber ?? -1;
      if (currentBuild > bestBuild) best = release;
    }
    return best;
  }

  int _totalVersionCount() => _installableReleases().length;

  int _compareReleases(MindustryRelease a, MindustryRelease b) {
    final asc = switch (_sortMode) {
      _ReleaseSortMode.build => (a.buildNumber ?? 0).compareTo(
        b.buildNumber ?? 0,
      ),
      _ReleaseSortMode.name => a.name.toLowerCase().compareTo(
        b.name.toLowerCase(),
      ),
    };
    return _sortDescending ? -asc : asc;
  }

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

  String _trimBuild(double build) => build == build.roundToDouble()
      ? build.toInt().toString()
      : build.toString();

  String _releaseDate(MindustryRelease release) {
    final date = release.releaseDate.split('T').first;
    return date.isEmpty
        ? (context.maybeL10n ?? AppL10n.current).dlActDateUnknown
        : date;
  }

  String _bodySourceLabel() {
    final l10n = AppLocalizations.of(context);
    return switch (config.setting.downloadOptions.bodySource) {
      BodySourceStrategy.domesticFirst => l10n.dlActSourceDomesticFirst,
      BodySourceStrategy.githubFirst => l10n.dlActSourceGithubFirst,
      BodySourceStrategy.domesticOnly => l10n.dlActSourceDomesticOnly,
      BodySourceStrategy.githubOnly => l10n.dlActSourceGithubOnly,
    };
  }

  String _buildStatsLine([AppLocalizations? localized]) {
    final l10n = localized ?? (mounted ? context.maybeL10n : null) ?? AppL10n.current;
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
      _dataDirection = StageDirection.step(forward: forward, horizontal: false);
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

  void _setSortDescending(bool descending) {
    if (descending == _sortDescending) return;
    _setState(() {
      _sortDescending = descending;
      _dataDirection = StageDirection.none;
      _dataEpoch++;
      _recomputeFilters();
    });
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

  void _refreshVersions() {
    _setState(() {
      _MindustryDownloadPageState._versionList.clear();
      _MindustryDownloadPageState._latestBeta = null;
      _category = 0;
      _categories = const [];
      _visible = const [];
      _loading = true;
      _failed = false;
      _dataDirection = StageDirection.vertical;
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
        maxWidth: 500,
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
        icon: CuIcons.search,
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
}
