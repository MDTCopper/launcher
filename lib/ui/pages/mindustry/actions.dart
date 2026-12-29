part of 'mindustry_download_page.dart';

extension _MindustryDownloadActions on _MindustryDownloadPageState {
  // ── 数据 ──

  /// 加载一次版本列表并把结果落进缓存；连续刷新用代号丢弃旧回包
  Future<void> _loadVersionAssets({bool manualRefresh = false}) async {
    final generation = ++_loadGeneration;
    bool ok;
    try {
      final result = await _fetchVersionAssets(manualRefresh: manualRefresh);
      if (!mounted || generation != _loadGeneration) return;
      if (!result.fromCache && result.source != null) {
        _MindustryDownloadPageState._versionList
          ..clear()
          ..addAll(result.list);
        _MindustryDownloadPageState._latestBeta = result.latestBeta;
        _MindustryDownloadPageState._versionListSource = result.source;
        final latestRelease = _latestRelease();
        addLog(
          .info,
          '版本列表加载完成：source=${result.actualSource}，'
          '总计=${_MindustryDownloadPageState._versionList.length}，'
          'BE=${_MindustryDownloadPageState._latestBeta?.tag ?? 'none'}，'
          '最新=${latestRelease?.tag ?? 'none'}，耗时=${result.elapsedMs}ms',
          tag: 'MindustryDownload',
        );
      }
      ok = result.ok;
    } catch (error) {
      addLogAndPrint(
        .warning,
        '版本列表加载失败：${removeNewlines('$error')}',
        tag: 'MindustryDownload',
      );
      if (!mounted || generation != _loadGeneration) return;
      ok = false;
    }
    _setState(() {
      _loading = false;
      _failed = !ok;
      _dataDirection = StageDirection.vertical;
      _recomputeFilters();
    });
  }

  /// 版本列表：完全走国内源 manifest 与 `mindustry-data-index`（不再直连 GitHub API）
  ///
  /// - `domesticFirst` 下用户手动点击刷新时，先刷国内清单，再额外强制拉取一次
  ///   `mindustry-data-index`（`mindustry/versions.json`）兜底，补齐国内源可能滞后的新版本。
  Future<
    ({
      bool ok,
      bool fromCache,
      BodySourceStrategy? source,
      List<MindustryRelease> list,
      MindustryRelease? latestBeta,
      String actualSource,
      int elapsedMs,
    })
  >
  _fetchVersionAssets({bool manualRefresh = false}) async {
    MindustryDownloadPage.debugFetchCount++;
    final customLoader = MindustryDownloadPage.debugFetchLoader;
    if (customLoader != null) {
      final ok = await customLoader();
      return (
        ok: ok,
        fromCache: true,
        source: null,
        list: const <MindustryRelease>[],
        latestBeta: null,
        actualSource: 'debug',
        elapsedMs: 0,
      );
    }
    if (MindustryDownloadPage.debugForceLoading) {
      return Completer<
        ({
          bool ok,
          bool fromCache,
          BodySourceStrategy? source,
          List<MindustryRelease> list,
          MindustryRelease? latestBeta,
          String actualSource,
          int elapsedMs,
        })
      >().future;
    }
    final bodySource = config.setting.downloadOptions.bodySource;

    if (!manualRefresh &&
        _MindustryDownloadPageState._versionList.isNotEmpty &&
        _MindustryDownloadPageState._versionListSource == bodySource) {
      addLog(
        .info,
        '命中内存缓存：source=$bodySource，条数=${_MindustryDownloadPageState._versionList.length}，'
        'latestBeta=${_MindustryDownloadPageState._latestBeta?.tag ?? 'none'}',
        tag: 'MindustryDownload',
      );
      return (
        ok: true,
        fromCache: true,
        source: bodySource,
        list: const <MindustryRelease>[],
        latestBeta: null,
        actualSource: 'memory_cache',
        elapsedMs: 0,
      );
    }

    final sw = Stopwatch()..start();
    addLog(
      .info,
      '开始获取版本列表：source=$bodySource，manualRefresh=$manualRefresh',
      tag: 'MindustryDownload',
    );

    final snapshot = MindustryReleaseListSnapshot.parse(
      await RemoteData.load(mindustryVersionsFile),
    );
    addLog(
      .info,
      '已解析本地快照：${snapshot.length} 条',
      tag: 'MindustryDownload',
    );

    final isDomesticOnly = bodySource == BodySourceStrategy.domesticOnly;
    List<MindustryRelease> latest = const [];
    MindustryRelease? latestBeta;
    String actualSource;
    List<MindustryRelease> resultList = const [];

    if (isDomesticOnly) {
      try {
        latest = await _fetchManifestReleases();
        actualSource = 'domestic_manifest';
        addLog(
          .info,
          '国内源 manifest 拉取成功：${latest.length} 条',
          tag: 'MindustryDownload',
        );
      } catch (e) {
        actualSource = 'domestic_failed';
        addLogAndPrint(
          .warning,
          '国内源版本列表拿不到：${removeNewlines('$e')}',
          tag: 'MindustryDownload',
        );
        latest = const [];
      }
      resultList = latest;
    } else if (bodySource == BodySourceStrategy.githubOnly) {
      final dataIndexAll = await DataIndexClient.loadMindustryVersions(
        refresh: manualRefresh,
      );
      if (dataIndexAll != null && dataIndexAll.isNotEmpty) {
        final split = _splitReleasesAndBeta(dataIndexAll);
        latest = split.releases;
        latestBeta = split.latestBeta;
        actualSource = 'data_index';
        addLog(
          .info,
          'data-index 拉取成功：正式版=${latest.length} 条，BE=${latestBeta?.tag ?? 'none'}',
          tag: 'MindustryDownload',
        );
      } else {
        actualSource = 'snapshot_only';
        addLogAndPrint(
          .warning,
          'data-index 拉取失败或为空，只列快照里的版本',
          tag: 'MindustryDownload',
        );
      }
      resultList = MindustryReleaseListSnapshot.merge(snapshot, latest);
    } else if (bodySource == BodySourceStrategy.githubFirst) {
      final dataIndexAll = await DataIndexClient.loadMindustryVersions(
        refresh: manualRefresh,
      );
      if (dataIndexAll != null && dataIndexAll.isNotEmpty) {
        final split = _splitReleasesAndBeta(dataIndexAll);
        latest = split.releases;
        latestBeta = split.latestBeta;
        actualSource = 'data_index';
        addLog(
          .info,
          'GitHub 优先：data-index 拉取成功，正式版=${latest.length} 条，BE=${latestBeta?.tag ?? 'none'}',
          tag: 'MindustryDownload',
        );
      } else {
        addLogAndPrint(
          .warning,
          'GitHub 优先：data-index 拉取失败或为空，退国内源 manifest',
          tag: 'MindustryDownload',
        );
        try {
          latest = await _fetchManifestReleases();
          actualSource = 'domestic_manifest_fallback';
          addLog(
            .info,
            '回退国内源 manifest 成功：${latest.length} 条',
            tag: 'MindustryDownload',
          );
        } catch (e) {
          actualSource = 'snapshot_only';
          addLogAndPrint(
            .warning,
            '国内源 manifest 也失败，只列快照里的版本：${removeNewlines('$e')}',
            tag: 'MindustryDownload',
          );
          latest = const [];
        }
      }
      resultList = MindustryReleaseListSnapshot.merge(snapshot, latest);
    } else {
      // domesticFirst：先拉国内源 manifest，失败退 data-index；
      // 手动刷新时额外强制拉取一次 data-index 兜底，避免国内源更新滞后
      var fetchedDataIndex = false;
      try {
        latest = await _fetchManifestReleases();
        actualSource = 'domestic_manifest';
        addLog(
          .info,
          '国内源优先：manifest 拉取成功，${latest.length} 条',
          tag: 'MindustryDownload',
        );
      } catch (e) {
        addLogAndPrint(
          .warning,
          '国内源版本列表拿不到，退 data-index：${removeNewlines('$e')}',
          tag: 'MindustryDownload',
        );
        fetchedDataIndex = true;
        final dataIndexAll = await DataIndexClient.loadMindustryVersions(
          refresh: manualRefresh,
        );
        if (dataIndexAll != null && dataIndexAll.isNotEmpty) {
          final split = _splitReleasesAndBeta(dataIndexAll);
          latest = split.releases;
          latestBeta = split.latestBeta;
          actualSource = 'data_index_fallback';
          addLog(
            .info,
            '回退 data-index 成功：正式版=${latest.length} 条，BE=${latestBeta?.tag ?? 'none'}',
            tag: 'MindustryDownload',
          );
        } else {
          actualSource = 'snapshot_only';
          addLogAndPrint(
            .warning,
            '获取最新版本列表失败，只列快照里的版本',
            tag: 'MindustryDownload',
          );
          latest = const [];
        }
      }

      var merged = MindustryReleaseListSnapshot.merge(snapshot, latest);
      if (manualRefresh && !fetchedDataIndex) {
        addLog(
          .info,
          '国内源手动刷新：额外请求 mindustry-data-index 兜底检查更新',
          tag: 'MindustryDownload',
        );
        final dataIndexAll = await DataIndexClient.loadMindustryVersions(
          refresh: true,
        );
        if (dataIndexAll != null && dataIndexAll.isNotEmpty) {
          final split = _splitReleasesAndBeta(dataIndexAll);
          latestBeta = split.latestBeta;
          final existingTags = {for (final r in merged) r.tag};
          final extraTags = [
            for (final r in split.releases)
              if (!existingTags.contains(r.tag)) r.tag,
          ];
          // 以国内源为准保留镜像地址，仅用 data-index 补齐缺失（通常为滞后的新版本）
          merged = MindustryReleaseListSnapshot.merge(split.releases, merged);
          actualSource = '$actualSource+data_index';
          addLog(
            .info,
            'data-index 兜底拉取成功：正式版=${split.releases.length} 条，BE=${latestBeta?.tag ?? 'none'}，'
            '国内源缺失/滞后补充 ${extraTags.length} 条'
            '${extraTags.isEmpty ? '' : '（${extraTags.take(5).join(', ')}）'}',
            tag: 'MindustryDownload',
          );
        } else {
          addLog(
            .warning,
            'data-index 兜底拉取失败或为空，保留当前列表',
            tag: 'MindustryDownload',
          );
        }
      }

      resultList = merged;
    }

    sw.stop();
    return (
      ok: resultList.isNotEmpty,
      fromCache: false,
      source: bodySource,
      list: resultList,
      latestBeta: isDomesticOnly ? null : latestBeta,
      actualSource: actualSource,
      elapsedMs: sw.elapsedMilliseconds,
    );
  }

  /// 将 data-index 的混合列表拆为正式版列表与最新 BE（按 build 号取最大）
  ({List<MindustryRelease> releases, MindustryRelease? latestBeta})
  _splitReleasesAndBeta(List<MindustryRelease> all) {
    final releases = <MindustryRelease>[];
    MindustryRelease? latestBeta;
    for (final item in all) {
      if (item.isBe) {
        if (latestBeta == null ||
            (item.buildNumber ?? -1) > (latestBeta.buildNumber ?? -1)) {
          latestBeta = item;
        }
      } else {
        releases.add(item);
      }
    }
    return (releases: releases, latestBeta: latestBeta);
  }

  Future<List<MindustryRelease>> _fetchManifestReleases() async {
    final response = await cio.get<String>(
      mindustryManifestUrl,
      responseType: ResponseType.plain,
    );
    return parseMindustryManifest(response.data ?? '');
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
    });
    _loadVersionAssets(manualRefresh: true);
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
