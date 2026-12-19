part of 'mindustry_download_page.dart';

class _DownloadMindustryState extends ChangeNotifier {
  _DownloadMindustryState(this.mindustryMeta)
    : hasReusableBody =
          MindustryBody.findUsableLibraryBody(
            isBe: mindustryMeta.isBe,
            release: mindustryMeta.tag,
          ) !=
          null {
    tag = hasReusableBody
        ? _suggestUniqueTag(mindustryMeta.name)
        : mindustryMeta.name;
    error = check(tag);
  }

  final MindustryRelease mindustryMeta;
  final bool hasReusableBody;
  late String tag;
  bool useCopperLoader = false;
  LoaderChoice? selectedLoader;
  String? error;

  LoaderChoice? get effectiveLoader =>
      useCopperLoader ? selectedLoader : const LoaderChoice.none();

  /// 本地可复用或当前来源策略下至少有一条可下载链接
  bool get hasDownloadableSource {
    if (hasReusableBody) return true;
    final asset = mindustryMeta.desktopJarAsset;
    if (asset == null) return false;
    return asset.urlsFor(config.setting.downloadOptions.bodySource).isNotEmpty;
  }

  bool get canSubmit =>
      error == null &&
      hasDownloadableSource &&
      (!useCopperLoader || selectedLoader != null);

  static String _suggestUniqueTag(String base) {
    final used = config.versionOptions.versionFolds
        .expand((fold) => fold.versions)
        .map((version) => version.tag)
        .toSet();
    if (!used.contains(base)) return base;
    var index = 2;
    while (used.contains('$base ($index)')) {
      index++;
    }
    return '$base ($index)';
  }

  void updateTag(String value) {
    tag = value;
    error = check(value);
    notifyListeners();
  }

  void setUseCopperLoader(bool value) {
    if (useCopperLoader == value) return;
    useCopperLoader = value;
    notifyListeners();
  }

  void setSelectedLoader(LoaderChoice choice) {
    selectedLoader = choice;
    notifyListeners();
  }

  ({String label, CuBadgeTone tone}) get bodySourceInfo {
    final asset = mindustryMeta.desktopJarAsset;
    if (asset == null) {
      return (label: AppL10n.current.mindustryDlNoAsset, tone: CuBadgeTone.danger);
    }

    final candidateUrls = asset.urlsFor(
      config.setting.downloadOptions.bodySource,
    );
    if (candidateUrls.isEmpty) {
      return (label: AppL10n.current.mindustryDlNoSource, tone: CuBadgeTone.danger);
    }

    final isCn = candidateUrls.first.startsWith(mindustryManifestBase);
    return (
      label: isCn
          ? AppL10n.current.mindustryDlSourceCn
          : AppL10n.current.mindustryDlSourceOfficial,
      tone: isCn ? CuBadgeTone.accent : CuBadgeTone.neutral,
    );
  }

  String? check(String? tag) {
    final err = WindowsFileNameValidator.tagValidate(tag);
    if (err != null) return err;

    final versionFolds = config.versionOptions.versionFolds;
    for (final versionFold in versionFolds) {
      for (final versions in versionFold.versions) {
        if (versions.tag == tag) {
          return AppL10n.current.mindustryDlNameExists;
        }
      }
    }
    return null;
  }

  void startDownload(BuildContext dialogContext) {
    if (!canSubmit) return;
    addTask(
      MindustryDownloadTask(
        mindustryMeta: mindustryMeta,
        tag: tag,
        loader: effectiveLoader,
      ),
    );
    Navigator.of(dialogContext).pop();
  }
}

class _DownloadMindustryBody extends StatefulWidget {
  const _DownloadMindustryBody({
    required this.dialogContext,
    required this.state,
  });

  final BuildContext dialogContext;
  final _DownloadMindustryState state;

  @override
  State<_DownloadMindustryBody> createState() => _DownloadMindustryBodyState();
}

class _DownloadMindustryBodyState extends State<_DownloadMindustryBody> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.state.tag,
  );

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => widget.state.updateTag(_controller.text));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final l10n = AppLocalizations.of(context);
    final gameVersion = gameVersionOf(
      release: widget.state.mindustryMeta.tag,
      isBe: widget.state.mindustryMeta.isBe,
    );

    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final source = widget.state.bodySourceInfo;
        return Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.group,
            children: [
              CuTextField(
                label: l10n.mindustryDlGameName,
                error: widget.state.error,
                controller: _controller,
                autofocus: true,
                onSubmitted: (_) =>
                    widget.state.startDownload(widget.dialogContext),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.related,
                children: [
                  Row(
                    spacing: AppSpacing.related,
                    children: [
                      Expanded(
                        child: Text(
                          l10n.mindustryDlLoaderMode,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: skin.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      CuBadge(
                        label: l10n.mindustryDlSourceLabel(source.label),
                        tone: source.tone,
                      ),
                    ],
                  ),
                  CuSegment(
                    options: [
                      l10n.loaderModeVanilla,
                      l10n.loaderModeCopper,
                    ],
                    icons: const [CuIcons.rocket, CuIcons.mod],
                    value: widget.state.useCopperLoader ? 1 : 0,
                    onChanged: (idx) =>
                        widget.state.setUseCopperLoader(idx == 1),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      child: widget.state.useCopperLoader
                          ? Padding(
                              key: const ValueKey('copper-loader-selector'),
                              padding: const EdgeInsets.only(
                                top: AppSpacing.inline,
                              ),
                              child: LoaderSelectorView(
                                gameVersion: gameVersion,
                                allowNone: false,
                                selected: widget.state.selectedLoader,
                                autoSelectBest: true,
                                showLocalImportAction: true,
                                maxListHeight: 196,
                                onSelected: widget.state.setSelectedLoader,
                              ),
                            )
                          : const SizedBox.shrink(
                              key: ValueKey('vanilla-loader-empty'),
                            ),
                    ),
                  ),
                ],
              ),
              if (widget.state.hasReusableBody)
                CuNotice(
                  text: l10n.mindustryDlReuseBodyNotice,
                  tone: CuNoticeTone.info,
                ),
              if (widget.state.mindustryMeta.era.downloadHint case final hint?)
                CuNotice(text: hint, tone: CuNoticeTone.warning),
            ],
          ),
        );
      },
    );
  }
}

class _DownloadMindustryFooter extends StatelessWidget {
  const _DownloadMindustryFooter({
    required this.dialogContext,
    required this.state,
  });

  final BuildContext dialogContext;
  final _DownloadMindustryState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final l10n = AppLocalizations.of(context);
        return Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.related,
            runSpacing: AppSpacing.related,
            children: [
              CuButton(
                label: l10n.commonCancel,
                icon: CuIcons.close,
                kind: CuButtonKind.plain,
                onTap: () => Navigator.of(dialogContext).pop(),
              ),
              CuButton(
                label: state.hasReusableBody
                    ? l10n.mindustryDlCreateNewVersion
                    : l10n.mindustryDlStart,
                icon: state.hasReusableBody ? CuIcons.add : CuIcons.download,
                kind: CuButtonKind.solid,
                enabled: state.canSubmit,
                onTap: () => state.startDownload(dialogContext),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 按 build 号查 be release：MindustryBuilds 的 tag 就是 build 号
Future<MindustryRelease> _fetchBeByBuild(String build) async {
  final response = await cio.get<dynamic>(
    '$githubBeUrl/tags/$build',
    headers: gameDownloadHeaders,
  );
  final data = response.data;
  if (data is! Map<String, dynamic>) {
    throw const FormatException('Unexpected response format');
  }
  return MindustryRelease.fromGithubJson(data);
}

class _BeBuildState extends ChangeNotifier {
  String input = '';
  String? error;
  bool isLoading = false;
  bool _disposed = false;

  void updateInput(String value) {
    input = value;
    if (error != null) {
      error = null;
      notifyListeners();
    }
  }

  Future<void> confirm(BuildContext dialogContext) async {
    if (isLoading) return;
    final build = input.trim();
    if (build.isEmpty) {
      error = AppL10n.current.mindustryDlEnterBuild;
      notifyListeners();
      return;
    }
    isLoading = true;
    error = null;
    notifyListeners();

    try {
      final mindustryMeta = await _fetchBeByBuild(build);
      if (_disposed || !dialogContext.mounted) return;
      Navigator.of(dialogContext).pop(mindustryMeta);
    } on DioException catch (err) {
      if (_disposed) return;
      final statusCode = err.response?.statusCode;
      isLoading = false;
      error = statusCode == 404
          ? AppL10n.current.mindustryDlBuildNotFound(build)
          : AppL10n.current.mindustryDlFetchFailed(
              '${statusCode ?? err.message}',
            );
      notifyListeners();
    } catch (err) {
      if (_disposed) return;
      isLoading = false;
      error = AppL10n.current.mindustryDlFetchFailed('$err');
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class _BeBuildBody extends StatefulWidget {
  const _BeBuildBody({required this.dialogContext, required this.state});

  final BuildContext dialogContext;
  final _BeBuildState state;

  @override
  State<_BeBuildBody> createState() => _BeBuildBodyState();
}

class _BeBuildBodyState extends State<_BeBuildBody> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.state.input,
  );

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => widget.state.updateInput(_controller.text));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        return Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              CuTextField(
                label: AppLocalizations.of(context).mindustryDlBuildLabel,
                error: widget.state.error,
                controller: _controller,
                enabled: !widget.state.isLoading,
                autofocus: true,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onSubmitted: (_) =>
                    unawaited(widget.state.confirm(widget.dialogContext)),
              ),
              Text(
                AppLocalizations.of(context).mindustryDlBuildHint,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: skin.textSecondary),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BeBuildFooter extends StatelessWidget {
  const _BeBuildFooter({required this.dialogContext, required this.state});

  final BuildContext dialogContext;
  final _BeBuildState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.related,
            runSpacing: AppSpacing.related,
            children: [
              CuButton(
                label: AppLocalizations.of(context).commonCancel,
                icon: CuIcons.close,
                kind: CuButtonKind.plain,
                enabled: !state.isLoading,
                onTap: () => Navigator.of(dialogContext).pop(),
              ),
              CuButton(
                label: state.isLoading
                    ? AppLocalizations.of(context).mindustryDlQuerying
                    : AppLocalizations.of(context).mindustryDlQueryVersion,
                icon: CuIcons.search,
                kind: CuButtonKind.solid,
                enabled: !state.isLoading,
                onTap: () => unawaited(state.confirm(dialogContext)),
              ),
            ],
          ),
        );
      },
    );
  }
}
