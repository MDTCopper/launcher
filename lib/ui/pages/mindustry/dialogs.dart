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
  LoaderChoice? loaderChoice;
  String? error;
  bool _disposed = false;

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

  String get bodySourceLabel {
    final asset = mindustryMeta.desktopJarAsset;
    if (asset == null) return AppL10n.current.mindustryDlNoAsset;

    final candidateUrls = asset.urlsFor(
      config.setting.downloadOptions.bodySource,
    );
    if (candidateUrls.isEmpty) return AppL10n.current.mindustryDlNoSource;

    return candidateUrls.first.startsWith(mindustryManifestBase)
        ? AppL10n.current.mindustryDlSourceCn
        : AppL10n.current.mindustryDlSourceOfficial;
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
    if (error != null) return;
    addTask(
      MindustryDownloadTask(
        mindustryMeta: mindustryMeta,
        tag: tag,
        loader: loaderChoice,
      ),
    );
    Navigator.of(dialogContext).pop();
  }

  Future<void> chooseLauncher(BuildContext dialogContext) async {
    var choice = await pickLoaderChoice(
      dialogContext,
      currentLoaderPath: loaderChoice?.loaderPath,
      allowNone: true,
      gameVersion: gameVersionOf(
        release: mindustryMeta.tag,
        isBe: mindustryMeta.isBe,
      ),
    );
    if (choice == null || _disposed) return;

    if (choice.pickLocalFile) {
      final picked = await PathSelector.selectFile(
        acceptedTypeGroups: const [loaderJarTypeGroup],
      );
      if (picked == null || _disposed) return;
      choice = LoaderChoice.localFile(picked);
    }

    loaderChoice = choice;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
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
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        return Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TemplateSpace.md,
            children: [
              CuTextField(
                label: AppLocalizations.of(context).mindustryDlGameName,
                error: widget.state.error,
                controller: _controller,
                autofocus: true,
              ),
              Wrap(
                spacing: TemplateSpace.sm,
                runSpacing: TemplateSpace.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    AppLocalizations.of(context).mindustryDlLoaderMode,
                    style: TemplateType.item.copyWith(color: skin.textPrimary),
                  ),
                  CuButton(
                    icon: (widget.state.loaderChoice?.useNone ?? true)
                        ? CuIcons.rocket
                        : CuIcons.mod,
                    label: widget.state.loaderChoice?.describe ?? AppLocalizations.of(context).mindustryDlVanillaJar,
                    kind: CuButtonKind.plain,
                    onTap: () => unawaited(
                      widget.state.chooseLauncher(widget.dialogContext),
                    ),
                  ),
                  Text(
                    AppLocalizations.of(context).mindustryDlSourceLabel(widget.state.bodySourceLabel),
                    style: TemplateType.caption.copyWith(
                      color: skin.textSecondary,
                    ),
                  ),
                ],
              ),
              if (widget.state.hasReusableBody)
                CuNotice(
                  text: AppLocalizations.of(context).mindustryDlReuseBodyNotice,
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
        return Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: TemplateSpace.sm,
            runSpacing: TemplateSpace.sm,
            children: [
              CuButton(
                label: AppLocalizations.of(context).commonCancel,
                icon: CuIcons.close,
                kind: CuButtonKind.plain,
                onTap: () => Navigator.of(dialogContext).pop(),
              ),
              CuButton(
                label: state.hasReusableBody
                    ? AppLocalizations.of(context).mindustryDlCreateNewVersion
                    : AppLocalizations.of(context).mindustryDlStart,
                icon: state.hasReusableBody ? CuIcons.add : CuIcons.download,
                kind: CuButtonKind.solid,
                enabled: state.error == null,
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
///
/// release 列表接口最多只翻得动 1000 条，更老的 build 从列表里拿不到，
/// 所以指定 build 一律走 tag 直查；build 不存在时 GitHub 返回 404，
/// dio 会抛出 [DioException]
Future<MindustryRelease> _fetchBeByBuild(String build) async {
  final response = await cio.get<Map<String, dynamic>>(
    '$githubBeUrl/tags/$build',
    headers: gameDownloadHeaders,
  );
  return MindustryRelease.fromGithubJson(response.data!);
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
          : AppL10n.current.mindustryDlFetchFailed('${statusCode ?? err.message}');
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
            spacing: TemplateSpace.sm,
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
                style: TemplateType.caption.copyWith(color: skin.textSecondary),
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
            spacing: TemplateSpace.sm,
            runSpacing: TemplateSpace.sm,
            children: [
              CuButton(
                label: AppLocalizations.of(context).commonCancel,
                icon: CuIcons.close,
                kind: CuButtonKind.plain,
                enabled: !state.isLoading,
                onTap: () => Navigator.of(dialogContext).pop(),
              ),
              CuButton(
                label: state.isLoading ? AppLocalizations.of(context).mindustryDlQuerying : AppLocalizations.of(context).mindustryDlQueryVersion,
                icon: CuIcons.searchOff,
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
