part of 'version_setting_page.dart';

/// 快捷与诊断：数据文件夹、快捷方式、导入导出、崩溃日志、版本信息、图标与变体

class _About extends StatefulWidget {
  const _About({this.animate = true, this.enterEpoch = 0});

  /// 卡片是否播入场动画（退场快照传 false）
  final bool animate;

  /// 换项代号：卡片错峰入场按它重播，窗口换档不重播
  final int enterEpoch;

  @override
  State<StatefulWidget> createState() => _AboutState();
}

class _AboutState extends State<_About> with _VersionFolderActions {
  /// 崩溃日志目录（游戏侧 默认数据目录/crashes）
  String get _crashesPath => _mindustry.crashesPath;

  /// 生成启动脚本：把当前版本的完整启动命令写成 .bat / .sh
  ///
  /// 加载器信息：原版 / Copper Loader（带版本号，loader 文件不在时标出来）
  String get _loaderInfoText {
    if (!_mindustry.isViaLoader) return AppL10n.current.vsVanilla;
    final loaderPath = LoaderLibrary.usablePath(
      _mindustry.resolvedLauncherPath,
    );
    if (loaderPath == null) return AppL10n.current.vsLoaderMissing;
    final version = LoaderLibrary.versionOf(File(loaderPath));
    return version == null ? 'Copper Loader' : 'Copper Loader $version';
  }

  /// 这个版本是不是走加载器、但一个可用的 loader 都找不到
  ///
  /// （库是空的，或记录里那个 loader 文件被删/数据根搬过）
  bool get _isLoaderMissing =>
      _mindustry.isViaLoader &&
      LoaderLibrary.usablePath(_mindustry.resolvedLauncherPath) == null;

  /// 补齐加载器：给已经转成 Copper 的版本重新指一个 loader
  ///
  /// 与「换启动器新建」不是一回事 —— 启动方式不变，只是把缺的文件补上
  Future<void> _repairLoader() async {
    final choice = await pickLoaderChoice(
      context,
      currentLoaderPath: _mindustry.resolvedLauncherPath,
      gameVersion: _mindustry.gameVersionString,
      gameMajor: _mindustry.versionNumber,
    );
    if (choice == null || !mounted) return;

    // 远程版本：下载进任务抽屉（带进度），下完再指给这个版本
    if (choice.remote case final remote?) {
      addTask(
        LoaderDownloadTask(
          tag: remote.tag,
          url: remote.url,
          afterDownload: _applyLoaderPath,
        ),
      );
      return;
    }

    final loaderPath = await resolveLoaderChoiceLocally(choice);
    if (loaderPath == null) return;
    await _applyLoaderPath(loaderPath);
  }

  /// 把 loader 指给当前版本（补齐加载器与「下完再指」共用）
  Future<void> _applyLoaderPath(String loaderPath) async {
    _mindustry.launcherPath = AppPaths.toStoredPath(loaderPath);
    await config.save();

    final version = LoaderLibrary.versionOf(File(loaderPath));
    if (mounted) {
      showToast(
        context: context,
        text: version == null
            ? AppL10n.current.vsLoaderInstalledFile(p.basename(loaderPath))
            : AppL10n.current.vsLoaderInstalledVer(version),
        icon: CuIcons.check,
        tone: CuNoticeTone.success,
      );
      setState(() {});
    }
  }

  /// 给这个版本在桌面建一个「点一下直接进游戏」的快捷方式
  ///
  /// 图标用玩家给版本换的那张（没换过用 jar 里的 logo）
  Future<void> _createDesktopShortcut() async {
    final requested = await ShortcutLaunch.requestPinShortcut(_mindustry);
    if (!mounted) return;
    if (requested) {
      showFeedbackNotice(
        context: context,
        title: AppL10n.current.vsShortcutRequestedTitle,
        content: AppL10n.current.vsShortcutRequestedContent(_mindustry.tag),
        tone: CuNoticeTone.success,
      );
      return;
    }
    showFeedbackNotice(
      context: context,
      title: AppL10n.current.vsShortcutFailedTitle,
      content: AppL10n.current.vsShortcutUnsupported,
      tone: CuNoticeTone.warning,
      duration: const Duration(seconds: 10),
    );
  }

  /// Windows：在桌面建一个直达这个版本的 .lnk（图标优先用版本图标）
  Future<void> _createWindowsDesktopShortcut() async {
    try {
      final result = await DesktopShortcut.create(_mindustry);
      if (!mounted) return;
      showFeedbackNotice(
        context: context,
        title: AppL10n.current.vsShortcutCreatedTitle,
        content: result.shortcutPath,
        tone: CuNoticeTone.success,
      );
    } catch (error) {
      if (!mounted) return;
      showFeedbackNotice(
        context: context,
        title: AppL10n.current.vsShortcutCreateFailedTitle,
        content: removeNewlines('$error'),
        tone: CuNoticeTone.danger,
      );
    }
  }

  /// 换版本图标：复制进数据根，启动器内显示与之后创建的桌面图标都用它
  Future<void> _changeVersionIcon() async {
    final path = await PathSelector.selectFile(
      confirmButtonText: AppL10n.current.vsPickIconConfirm,
      acceptedTypeGroups: [
        XTypeGroup(label: AppL10n.current.vsFileTypeImage, extensions: const ['png', 'jpg', 'jpeg', 'webp']),
      ],
    );
    if (path == null || !mounted) return;
    try {
      await VersionIconStorage.save(_mindustry, path);
      await config.save();
    } catch (e) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: AppL10n.current.vsChangeIconFailedTitle,
        content: AppL10n.current.vsChangeIconReadError,
        tone: CuNoticeTone.danger,
      );
      debugPrint('更换版本图标失败：$e');
      return;
    }
    if (!mounted) return;
    setState(() {});
    showToast(
      context: context,
      text: AppL10n.current.vsIconUpdatedToast,
      icon: CuIcons.check,
      tone: CuNoticeTone.success,
    );
  }

  /// 恢复默认图标（品牌图）
  Future<void> _resetVersionIcon() async {
    await VersionIconStorage.clear(_mindustry);
    await config.save();
    if (!mounted) return;
    setState(() {});
    showToast(
      context: context,
      text: AppL10n.current.vsIconRestoredToast,
      icon: CuIcons.check,
      tone: CuNoticeTone.success,
    );
  }

  /// 以当前版本为模板新建变体（流程见 createVersionVariant）
  ///
  /// 当前页只认 [_mindustry]，新版本会出现在版本列表里，所以这里不用刷新
  Future<void> _createVariant() async {
    await showCreateVersionVariantDialog(source: _mindustry, context: context);
  }

  /// 换一种启动方式，以当前版本为模板新建一个版本
  ///
  /// 启动器与 loader 的选择在 [_LauncherVariantButton] 的菜单里完成，这里只负责建版本；
  /// [pendingLoader] 是选了远程 loader 时那个还在后台下载的任务（弹窗先开、点创建时等它）
  Future<void> _createVariantWithLauncher({
    required LauncherType launcher,
    String? loaderPath,
    LoaderDownloadTask? pendingLoader,
  }) async {
    if (!mounted) return;
    await showCreateVersionVariantDialog(
      source: _mindustry,
      context: context,
      launcher: launcher,
      launcherPath: loaderPath == null
          ? null
          : AppPaths.toStoredPath(loaderPath),
      pendingLoader: pendingLoader,
      tagSuffix: launcher == LauncherType.copper ? 'Copper' : AppL10n.current.vsVanilla,
      dialogTitle: AppL10n.current.vsNewWithOtherLauncher,
    );
  }

  /// 导入资源：逐个识别 jar/mod/地图/蓝图 文件并导入
  Future<void> _importResources({required bool batch}) async {
    final typeGroups = [
      XTypeGroup(label: AppL10n.current.vsFileTypeSupported, extensions: ['jar', 'zip', 'msav', 'msch']),
    ];
    final paths = batch
        ? await PathSelector.selectFiles(acceptedTypeGroups: typeGroups)
        : [
            await PathSelector.selectFile(acceptedTypeGroups: typeGroups),
          ].whereType<String>().toList();
    if (paths.isEmpty) return;
    if (!mounted) return;
    showResourceImporter(paths, mindustry: _mindustry);
  }

  /// 收藏 / 取消收藏当前版本
  void _toggleLike() {
    setState(() {
      _mindustry.like = !_mindustry.like;
      config.save();
    });
  }

  /// 删除当前版本：统一走 [VersionOptions.deleteVersion]（含共享 jar 检查）
  Future<void> _deleteVersion() async {
    final tag = _mindustry.tag;
    final confirmed = await CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: AppL10n.current.vsDeleteVersionTitle(tag),
      message: AppL10n.current.vsDeleteVersionMsg(tag),
      actions: [
        CuDialogAction(label: AppL10n.current.commonCancel),
        CuDialogAction(label: AppL10n.current.commonDelete, style: CuDialogActionStyle.danger),
      ],
    );
    if (!confirmed) return;
    try {
      final deleted = await config.versionOptions.deleteVersion(_mindustry);
      if (!deleted) {
        showFeedbackNotice(
          context: mounted ? context : null,
          title: AppL10n.current.vsModsDeleteFailedTitle,
          content: AppL10n.current.vsDeleteGameFailedContent,
          tone: CuNoticeTone.danger,
        );
        return;
      }
      await config.save();
      if (mounted) Navigator.pop(context); // 版本设置页关闭，回到版本列表
    } catch (e) {
      addLog(.warning, '删除版本失败 [$tag]：$e', tag: 'Version');
      showFeedbackNotice(
        context: mounted ? context : null,
        title: AppL10n.current.vsModsDeleteFailedTitle,
        content: AppL10n.current.vsDeleteGameFailedContent,
        tone: CuNoticeTone.danger,
      );
    }
  }

  /// 查看崩溃日志：扫描崩溃日志目录（以及 android-wrapper 的 wrapper_log.txt）并弹出崩溃日志查看器
  Future<void> _viewCrashLogs() async {
    final dir = Directory(_crashesPath);
    final crashFiles = <File>[];
    if (await dir.exists()) {
      try {
        await for (final entity in dir.list(followLinks: false)) {
          if (entity is File) {
            crashFiles.add(entity);
          }
        }
      } catch (e) {
        addLog(.warning, '读取崩溃日志目录失败 [$_crashesPath]：$e', tag: 'Version');
      }
    }
    final wrapperLog = File(p.join(_mindustry.dataPath, 'wrapper_log.txt'));
    if (await wrapperLog.exists()) {
      crashFiles.add(wrapperLog);
    }
    if (crashFiles.isEmpty) {
      showToast(
        context: mounted ? context : null,
        text: AppL10n.current.vsNoCrashLogs,
        icon: CuIcons.info,
        tone: CuNoticeTone.info,
      );
      return;
    }
    DateTime modifiedOrEpoch(File file) {
      try {
        return file.lastModifiedSync();
      } catch (_) {
        return DateTime.fromMillisecondsSinceEpoch(0);
      }
    }

    crashFiles.sort(
      (a, b) => modifiedOrEpoch(b).compareTo(modifiedOrEpoch(a)),
    );
    if (!mounted) return;
    await showCrashLogsDialog(
      context,
      directoryPath: _crashesPath,
      files: crashFiles,
    );
  }

  /// 定位崩溃日志：打开崩溃日志所在文件夹
  Future<void> _locateCrashLogs() async {
    if (!(await Directory(_crashesPath).exists())) {
      showToast(
        context: mounted ? context : null,
        text: AppL10n.current.vsNoCrashLogs,
        icon: CuIcons.info,
        tone: CuNoticeTone.info,
      );
      return;
    }
    try {
      await PathSelector.openFolder(_crashesPath);
    } catch (e) {
      addLog(.warning, '打开崩溃日志目录失败 [$_crashesPath]：$e', tag: 'Version');
      if (mounted) {
        showToast(
          context: context,
          text: AppL10n.current.vsNoCrashLogs,
          icon: CuIcons.info,
          tone: CuNoticeTone.warning,
        );
      }
    }
  }

  /// 导出崩溃日志：将崩溃日志目录复制到用户选择的位置
  Future<void> _exportCrashLogs() async {
    final source = Directory(_crashesPath);
    if (!(await source.exists())) {
      showToast(
        context: mounted ? context : null,
        text: AppL10n.current.vsNoCrashLogs,
        icon: CuIcons.info,
        tone: CuNoticeTone.info,
      );
      return;
    }
    final target = await PathSelector.selectDirectory(
      confirmButtonText: AppL10n.current.vsExportHere,
    );
    if (target == null || !mounted) return;
    try {
      // 复制到目标下的 crashes 子目录，避免与目标目录内已有文件混在一起
      final targetCrashes = Directory(p.join(target, 'crashes'));
      if (!(await targetCrashes.exists())) {
        await targetCrashes.create(recursive: true);
      }
      await for (final entity in source.list()) {
        if (entity is File) {
          await entity.copy(
            p.join(targetCrashes.path, p.basename(entity.path)),
          );
        }
      }
      if (!mounted) return;
      showFeedbackNotice(
        context: context,
        title: AppL10n.current.vsExportSuccessTitle,
        content: AppL10n.current.vsExportSuccessContent(target),
        tone: CuNoticeTone.success,
      );
    } catch (e) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: AppL10n.current.vsExportFailedTitle,
        content: AppL10n.current.vsExportCrashError,
        tone: CuNoticeTone.danger,
      );
      debugPrint('导出崩溃日志失败：$e');
    }
  }

  /// 设置行：标题 + 最多两行说明 + 右侧控件；窄屏或可用空间不足时一律上下排布
  Widget _buildRow({
    required String title,
    String description = '',
    required Widget control,
    double? controlWidth,
    double controlMinWidth = 110,
    bool stacked = false,
    String? controlKind,
    bool? stretchControl,
    bool fullWidthDescription = false,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow =
            VersionSettingRow.isNarrowLayout(context) ||
            constraints.maxWidth < 460 ||
            constraints.maxWidth < controlMinWidth + 220;
        return VersionSettingRow(
          title: title,
          description: description,
          control: control,
          controlWidth: controlWidth,
          controlMinWidth: controlMinWidth,
          stacked: stacked ? true : null,
          narrow: narrow,
          controlKind: controlKind,
          stretchControl: stretchControl,
          fullWidthDescription: fullWidthDescription,
        );
      },
    );
  }

  /// 只读值：右对齐的单行文本（路径 / 时间这类不承载操作的字段）
  Widget _buildReadOnlyText(String value) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Align(
      alignment: Alignment.centerRight,
      child: Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.right,
        style: textTheme.bodySmall?.copyWith(color: colors.itemSecondary),
      ),
    );
  }

  /// 动作行：右侧一个铜按钮，按钮宽度按内容走
  Widget _buildActionRow({
    required String title,
    String description = '',
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    bool danger = false,
    bool enabled = true,
  }) {
    return _buildRow(
      title: title,
      description: description,
      control: CuButton(
        kind: CuButtonKind.plain,
        label: label,
        icon: icon,
        danger: danger,
        enabled: enabled,
        onTap: onTap,
      ),
    );
  }

  /// 模组加载器控件：带 Copper / 原版图标标识，缺失时展示补齐按钮
  Widget _buildLoaderControl({required bool loaderMissing}) {
    final iconPath = _mindustry.isViaLoader
        ? Images.copper
        : Images.mindustry;
    final badgeIcon = ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Image.asset(
        iconPath,
        width: 18,
        height: 18,
        fit: BoxFit.cover,
      ),
    );
    if (loaderMissing) {
      return Wrap(
        spacing: AppSpacing.tight,
        runSpacing: AppSpacing.tight,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.end,
        children: [
          badgeIcon,
          CuButton(
            kind: CuButtonKind.plain,
            label: AppLocalizations.of(context).vsInstallLoaderBtn,
            icon: CuIcons.toolbox,
            onTap: _repairLoader,
          ),
        ],
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.tight,
      children: [
        badgeIcon,
        Flexible(child: _buildReadOnlyText(_loaderInfoText)),
      ],
    );
  }

  /// 版本信息卡的设置行：名称 / 版本图标 / 本体文件类型（仅 Android） / 添加时间 / 加载器 / 收藏 / 删除
  List<Widget> _buildVersionInfoRows() {
    final l10n = AppLocalizations.of(context);
    final loaderMissing = _isLoaderMissing;
    final showAndroidBodyFormat = Platform.isAndroid;
    return [
      _buildActionRow(
        title: l10n.vsVersionNameTitle(_mindustry.tag),
        description: l10n.vsVersionNameDesc,
        label: l10n.vsRenameBtn,
        icon: CuIcons.edit,
        onTap: _changeVersionTag,
      ),
      _buildRow(
        title: l10n.vsVersionIconTitle,
        description: isDesktop
            ? l10n.vsVersionIconDescDesktop
            : l10n.vsVersionIconDescAndroid,
        controlMinWidth: 210,
        control: Wrap(
          spacing: AppSpacing.related,
          runSpacing: AppSpacing.tight,
          alignment: WrapAlignment.end,
          children: [
            CuButton(
              kind: CuButtonKind.plain,
              label: l10n.vsChangeIconBtn,
              icon: CuIcons.image,
              onTap: _changeVersionIcon,
            ),
            CuButton(
              kind: CuButtonKind.plain,
              label: l10n.vsRestoreDefaultBtn,
              icon: CuIcons.history,
              enabled: _mindustry.iconPath != null,
              onTap: _resetVersionIcon,
            ),
          ],
        ),
      ),
      if (showAndroidBodyFormat)
        _buildRow(
          title: l10n.vsBodyFormatTitle,
          description: _mindustry.isApk
              ? l10n.vsBodyFormatApkDesc
              : l10n.vsBodyFormatJarDesc,
          fullWidthDescription: true,
          controlMinWidth: 220,
          control: Wrap(
            spacing: AppSpacing.related,
            runSpacing: AppSpacing.tight,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.end,
            children: [
              buildBodyFormatBadge(_mindustry.bodyFormat),
              Text(
                _mindustry.isApk
                    ? l10n.vsBodyFormatApkValue
                    : l10n.vsBodyFormatJarValue,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.of(context).itemSecondary,
                ),
              ),
              CuButton(
                kind: CuButtonKind.plain,
                label: l10n.vsConvertFormatBtn,
                icon: CuIcons.swapHoriz,
                onTap: _convertBodyFormat,
              ),
            ],
          ),
        ),
      _buildRow(
        title: l10n.vsAddedTimeTitle,
        control: _buildReadOnlyText(
          _mindustry.addTime.toString().split('.').first,
        ),
      ),
      _buildRow(
        title: l10n.vsModLoaderTitle,
        description: loaderMissing
            ? l10n.vsLoaderMissingDesc
            : l10n.vsLoaderDesc,
        fullWidthDescription: true,
        controlMinWidth: loaderMissing ? 150 : 120,
        control: _buildLoaderControl(loaderMissing: loaderMissing),
      ),
      _buildRow(
        title: l10n.vsFavoriteTitle,
        control: CuSwitch(
          value: _mindustry.like,
          onChanged: (_) => _toggleLike(),
        ),
        controlMinWidth: 52,
      ),
      _buildActionRow(
        title: l10n.vsDeleteVersionRowTitle,
        description: l10n.vsDeleteVersionRowDesc,
        label: l10n.commonDelete,
        icon: CuIcons.trash,
        danger: true,
        onTap: _deleteVersion,
      ),
    ];
  }

  /// Android：原地转换当前版本的本体文件类型（JAR ↔ APK），保留版本身份、存档与云绑定
  Future<void> _convertBodyFormat() async {
    if (_mindustry.isApk) {
      await _convertCurrentToJar();
    } else {
      await _convertCurrentToApk();
    }
  }

  Future<void> _convertCurrentToApk() async {
    final l10n = AppLocalizations.of(context);
    final libraryApk = MindustryBody.findUsableLibraryBody(
      isBe: _mindustry.isBe,
      release: _mindustry.release,
      bodyFormat: GameBodyFormat.apk,
    );
    final message = _mindustry.isViaLoader
        ? '${l10n.vsConvertToApkCopperWarn}\n\n${l10n.vsConvertToApkMsg}'
        : l10n.vsConvertToApkMsg;

    final action = await CuDialog.showValue<_ConvertApkSource>(
      context,
      kind: _mindustry.isViaLoader
          ? CuDialogKind.warning
          : CuDialogKind.confirm,
      title: l10n.vsConvertToApkTitle,
      message: message,
      actions: [
        CuDialogAction<_ConvertApkSource>(label: l10n.commonCancel),
        if (libraryApk != null)
          CuDialogAction<_ConvertApkSource>(
            label: l10n.vsConvertReuseLibraryApkBtn,
            style: CuDialogActionStyle.primary,
            value: _ConvertApkSource.library,
          ),
        CuDialogAction<_ConvertApkSource>(
          label: l10n.vsConvertPickLocalApkBtn,
          value: _ConvertApkSource.localFile,
        ),
        CuDialogAction<_ConvertApkSource>(
          label: l10n.vsConvertExtractInstalledApkBtn,
          style: libraryApk == null
              ? CuDialogActionStyle.primary
              : CuDialogActionStyle.secondary,
          value: _ConvertApkSource.installedApp,
        ),
      ],
    );
    if (action == null || !mounted) return;

    String? apkPath;
    if (action == _ConvertApkSource.library) {
      apkPath = libraryApk?.resolvedJarPath;
    } else if (action == _ConvertApkSource.localFile) {
      apkPath = await PathSelector.selectFile(
        confirmButtonText: l10n.vsImportBtn,
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'APK',
            extensions: ['apk'],
            mimeTypes: [
              'application/vnd.android.package-archive',
              'application/octet-stream',
            ],
          ),
        ],
      );
    } else if (action == _ConvertApkSource.installedApp) {
      apkPath = await _extractInstalledApkForConversion(l10n);
    }
    if (apkPath == null || apkPath.trim().isEmpty || !mounted) return;

    final ok = await VersionBodyConverter.convertToApk(
      _mindustry,
      apkPath: apkPath.trim(),
    );
    if (!mounted) return;
    if (!ok) {
      showFeedbackNotice(
        context: context,
        title: l10n.vsConvertFailedTitle,
        content: l10n.verSelAndroidExtractFailed,
        tone: CuNoticeTone.danger,
      );
      return;
    }
    setState(() {});
    showToast(
      context: context,
      text: l10n.vsConvertSuccessApkToast,
      icon: CuIcons.check,
      tone: CuNoticeTone.success,
    );
  }

  Future<String?> _extractInstalledApkForConversion(
    AppLocalizations l10n,
  ) async {
    final apps = (await AndroidLocalGameImport.listInstalledApps())
        .where((app) => app.canImportApk)
        .toList();
    if (!mounted) return null;
    if (apps.isEmpty) {
      showToast(
        context: context,
        text: l10n.vsConvertNoInstalledApkToast,
        icon: CuIcons.info,
        tone: CuNoticeTone.warning,
      );
      return null;
    }

    AndroidInstalledMindustry? picked;
    if (apps.length == 1) {
      picked = apps.first;
    } else {
      picked = await CuDialog.showPanel<AndroidInstalledMindustry>(
        context,
        title: l10n.verSelAndroidPickAppTitle,
        icon: CuIcons.smartphone,
        maxWidth: 440,
        actions: [
          CuDialogAction<AndroidInstalledMindustry>(label: l10n.commonCancel),
        ],
        builder: (dialogContext) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.related,
          children: [
            for (final app in apps)
              CuEntryTile(
                icon: CuIcons.smartphone,
                title: app.displayLabel,
                subtitle: [
                  app.packageName,
                  if (app.versionName != null &&
                      app.versionName!.trim().isNotEmpty)
                    app.versionName!.trim(),
                ].join(' · '),
                onTap: () => Navigator.of(dialogContext).pop(app),
              ),
          ],
        ),
      );
    }
    if (picked == null || !mounted) return null;

    showToast(
      context: context,
      text: l10n.verSelAndroidExtractingApk,
      icon: CuIcons.download,
      tone: CuNoticeTone.info,
    );
    final extracted = await AndroidLocalGameImport.extractInstalledApkToLibrary(
      picked,
    );
    if (extracted == null && mounted) {
      showFeedbackNotice(
        context: context,
        title: l10n.vsConvertFailedTitle,
        content: l10n.verSelAndroidExtractFailed,
        tone: CuNoticeTone.danger,
      );
    }
    return extracted;
  }

  Future<void> _convertCurrentToJar() async {
    final l10n = AppLocalizations.of(context);
    final libraryJar = MindustryBody.findUsableLibraryBody(
      isBe: _mindustry.isBe,
      release: _mindustry.release,
      bodyFormat: GameBodyFormat.jar,
    );
    final action = await CuDialog.showValue<_ConvertJarSource>(
      context,
      kind: CuDialogKind.confirm,
      title: l10n.vsConvertToJarTitle,
      message: l10n.vsConvertToJarMsg,
      actions: [
        CuDialogAction<_ConvertJarSource>(label: l10n.commonCancel),
        if (libraryJar != null)
          CuDialogAction<_ConvertJarSource>(
            label: l10n.vsConvertReuseLibraryJarBtn,
            style: CuDialogActionStyle.primary,
            value: _ConvertJarSource.library,
          ),
        CuDialogAction<_ConvertJarSource>(
          label: l10n.vsConvertPickLocalJarBtn,
          value: _ConvertJarSource.localFile,
        ),
        CuDialogAction<_ConvertJarSource>(
          label: l10n.vsConvertDownloadJarBtn,
          style: libraryJar == null
              ? CuDialogActionStyle.primary
              : CuDialogActionStyle.secondary,
          value: _ConvertJarSource.download,
        ),
      ],
    );
    if (action == null || !mounted) return;

    String? jarPath;
    Mindustry? tempCreated;
    if (action == _ConvertJarSource.library) {
      jarPath = libraryJar?.resolvedJarPath;
    } else if (action == _ConvertJarSource.localFile) {
      jarPath = await PathSelector.selectFile(
        confirmButtonText: l10n.vsImportBtn,
        acceptedTypeGroups: const [
          XTypeGroup(label: 'Mindustry JAR', extensions: ['jar']),
        ],
      );
    } else if (action == _ConvertJarSource.download) {
      final prep = await prepareGameVersion(
        game: CloudGameInfo.fromVersion(_mindustry),
        targetFormat: GameBodyFormat.jar,
      );
      if (!mounted) return;
      final downloadTask = prep.task;
      if (downloadTask == null) {
        showFeedbackNotice(
          context: context,
          title: l10n.vsConvertFailedTitle,
          content: prep.failure ?? l10n.cloudInstallGameFailed,
          tone: CuNoticeTone.danger,
        );
        return;
      }
      final done = Completer<void>();
      void onTaskUpdate() {
        if (downloadTask.status == TaskStatus.completed ||
            downloadTask.status == TaskStatus.failed ||
            downloadTask.status == TaskStatus.cancel) {
          if (!done.isCompleted) done.complete();
        }
      }

      downloadTask.addListener(onTaskUpdate);
      addTask(downloadTask);
      onTaskUpdate();
      try {
        await done.future;
      } finally {
        downloadTask.removeListener(onTaskUpdate);
      }
      if (!mounted) return;
      final created = downloadTask.createdVersion;
      if (downloadTask.status != TaskStatus.completed || created == null) {
        showFeedbackNotice(
          context: context,
          title: l10n.vsConvertFailedTitle,
          content: downloadTask.statusLabel ?? l10n.cloudInstallGameFailed,
          tone: CuNoticeTone.danger,
        );
        return;
      }
      tempCreated = created;
      jarPath = created.resolvedJarPath;
    }
    if (jarPath == null || jarPath.trim().isEmpty || !mounted) return;

    final ok = await VersionBodyConverter.convertToJar(
      _mindustry,
      jarPath: jarPath.trim(),
    );
    // 先把当前版本切到新 .jar 引用，再删下载任务顺手建的临时版本记录，避免把唯一引用删空连带清掉本体
    if (ok && tempCreated != null) {
      await config.versionOptions.deleteVersion(tempCreated);
      await config.save();
    }
    if (!mounted) return;
    if (!ok) {
      showFeedbackNotice(
        context: context,
        title: l10n.vsConvertFailedTitle,
        content: l10n.vsImportFailedTitle,
        tone: CuNoticeTone.danger,
      );
      return;
    }
    setState(() {});
    showToast(
      context: context,
      text: l10n.vsConvertSuccessJarToast,
      icon: CuIcons.check,
      tone: CuNoticeTone.success,
    );
  }

  /// 快捷方式卡：数据文件夹使用响应式网格，再加快捷方式 / 存档导入
  List<Widget> _buildShortcutRows() {
    final modsPaths = _mindustry.modsPaths;
    final folderItems = <_QuickActionItem>[
      _QuickActionItem(
        label: AppLocalizations.of(context).vsFolderSaves,
        icon: CuIcons.save,
        onTap: (_) => _openFolder(_mindustry.savesPath),
      ),
      _QuickActionItem(
        label: AppLocalizations.of(context).vsFolderMaps,
        icon: CuIcons.map,
        onTap: (_) => _openFolder(_mindustry.mapsPath),
      ),
      _QuickActionItem(
        label: AppLocalizations.of(context).vsFolderSchematics,
        icon: CuIcons.paste,
        onTap: (_) => _openFolder(_mindustry.schematicsPath),
      ),
      _QuickActionItem(
        label: AppLocalizations.of(context).vsSecMods,
        icon: CuIcons.mod,
        onTap: (tileContext) {
          if (modsPaths.length <= 1) {
            _openFolder(modsPaths.first);
            return;
          }
          _showAdaptiveMenuBelow(tileContext, [
            ContextMenuAction(
              icon: CuIcons.mod,
              label: 'Copper',
              onSelected: () => _openFolder(modsPaths[0]),
            ),
            ContextMenuAction(
              icon: CuIcons.gridView,
              label: AppLocalizations.of(context).vsVanilla,
              onSelected: () => _openFolder(modsPaths[1]),
            ),
          ]);
        },
      ),
    ];

    final rows = <Widget>[
      if (isDesktop)
        _buildActionGridBlock(
          title: AppLocalizations.of(context).vsDataFoldersTitle,
          description: AppLocalizations.of(context).vsDataFoldersDesc,
          items: folderItems,
        ),
      if (!isDesktop)
        _buildActionRow(
          title: AppLocalizations.of(context).vsCreateShortcutTitleAndroid,
          label: AppLocalizations.of(context).commonCreate,
          icon: CuIcons.smartphone,
          onTap: _createDesktopShortcut,
        ),
      if (isDesktop && Platform.isWindows)
        _buildActionRow(
          title: AppLocalizations.of(context).vsCreateShortcutTitleDesktop,
          label: AppLocalizations.of(context).commonCreate,
          icon: CuIcons.smartphone,
          onTap: _createWindowsDesktopShortcut,
        ),
      if (isDesktop && LocalSaveImport.canImport(_mindustry))
        _buildActionRow(
          title: AppLocalizations.of(context).vsImportLocalSavesTitle,
          description: AppLocalizations.of(context).vsImportLocalSavesDesc,
          label: AppLocalizations.of(context).vsImportBtn,
          icon: CuIcons.downloadCircle,
          onTap: _importLocalSaves,
        ),
    ];
    return rows;
  }

  /// 聚合类快捷操作区块：标题 + 说明 + 响应式 Copper 网格
  Widget _buildActionGridBlock({
    required String title,
    required String description,
    required List<_QuickActionItem> items,
    int maxColumns = 4,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.tight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.related,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.inline,
            children: [
              Text(
                title,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.itemPrimary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                description,
                style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
              ),
            ],
          ),
          _QuickActionGrid(items: items, maxColumns: maxColumns),
        ],
      ),
    );
  }

  /// 诊断卡：崩溃日志的查看、定位与导出
  List<Widget> _buildCrashLogRows() {
    return [
      _buildRow(
        title: AppLocalizations.of(context).vsCrashLogsTitle,
        description: AppLocalizations.of(context).vsCrashLogsDesc,
        controlMinWidth: 260,
        control: Wrap(
          spacing: AppSpacing.related,
          runSpacing: AppSpacing.tight,
          alignment: WrapAlignment.end,
          children: [
            CuButton(
              kind: CuButtonKind.plain,
              label: AppLocalizations.of(context).commonView,
              icon: CuIcons.article,
              onTap: _viewCrashLogs,
            ),
            if (isDesktop)
              CuButton(
                kind: CuButtonKind.plain,
                label: AppLocalizations.of(context).vsLocateBtn,
                icon: CuIcons.folder,
                onTap: _locateCrashLogs,
              ),
            CuButton(
              kind: CuButtonKind.plain,
              label: AppLocalizations.of(context).vsExportBtn,
              icon: CuIcons.copy,
              onTap: _exportCrashLogs,
            ),
          ],
        ),
      ),
    ];
  }

  /// 变体卡：复制记录新建 / 换启动器新建
  List<Widget> _buildVariantRows() {
    return [
      _buildActionRow(
        title: AppLocalizations.of(context).vsNewVariantTitle,
        description: AppLocalizations.of(context).vsNewVariantDesc,
        label: AppLocalizations.of(context).vsNewVariantTitle,
        icon: CuIcons.copy,
        onTap: _createVariant,
      ),
      _buildRow(
        title: AppLocalizations.of(context).vsNewWithOtherLauncher,
        description: AppLocalizations.of(context).vsOtherLauncherDesc,
        control: _LauncherVariantButton(
          mindustry: _mindustry,
          onPick: (launcher, loaderPath, pendingLoader) =>
              _createVariantWithLauncher(
                launcher: launcher,
                loaderPath: loaderPath,
                pendingLoader: pendingLoader,
              ),
        ),
      ),
    ];
  }

  /// 导入资源：单文件 / 批量
  List<Widget> _buildImportRows() {
    if (!_mindustry.supportsResourceImport) return const [];
    return [
      _buildRow(
        title: AppLocalizations.of(context).vsImportResTitle,
        description: AppLocalizations.of(context).vsImportResDesc,
        controlMinWidth: 230,
        control: Wrap(
          spacing: AppSpacing.related,
          runSpacing: AppSpacing.tight,
          alignment: WrapAlignment.end,
          children: [
            CuButton(
              kind: CuButtonKind.plain,
              label: AppLocalizations.of(context).vsPickFileBtn,
              icon: CuIcons.layers,
              onTap: () => _importResources(batch: false),
            ),
            CuButton(
              kind: CuButtonKind.plain,
              label: AppLocalizations.of(context).vsBatchImportBtn,
              icon: CuIcons.folder,
              onTap: () => _importResources(batch: true),
            ),
          ],
        ),
      ),
    ];
  }

  /// 导出资源：存档 / 地图 / 蓝图 / 模组响应式网格
  List<Widget> _buildExportRows() {
    return [
      _buildActionGridBlock(
        title: AppLocalizations.of(context).vsExportResTitle,
        description: AppLocalizations.of(context).vsExportResDesc,
        items: [
          _QuickActionItem(
            label: AppLocalizations.of(context).vsFolderSaves,
            icon: CuIcons.save,
            onTap: (_) => _exportFolder(_mindustry.savesPath, 'saves'),
          ),
          _QuickActionItem(
            label: AppLocalizations.of(context).vsFolderMaps,
            icon: CuIcons.map,
            onTap: (_) => _exportFolder(_mindustry.mapsPath, 'maps'),
          ),
          _QuickActionItem(
            label: AppLocalizations.of(context).vsFolderSchematics,
            icon: CuIcons.paste,
            onTap: (_) =>
                _exportFolder(_mindustry.schematicsPath, 'schematics'),
          ),
          _QuickActionItem(
            label: AppLocalizations.of(context).vsSecMods,
            icon: CuIcons.mod,
            onTap: (_) => _exportFolder(_mindustry.modsPaths.first, 'mods'),
          ),
        ],
      ),
    ];
  }

  /// 把本机共享数据目录里的存档 / 地图 / 蓝图一键导进这个隔离版本（**覆盖同名**）
  ///
  /// 破坏性动作：先让用户确认（弹窗里写清源、目标、覆盖范围），跑完给一条带条数的通知
  Future<void> _importLocalSaves() async {
    final source = LocalSaveImport.sourcePath();
    if (source == null || source.trim().isEmpty) {
      showFeedbackNotice(
        context: context,
        title: AppL10n.current.vsImportFailedTitle,
        content: AppL10n.current.vsSharedDirNotFound,
        tone: CuNoticeTone.danger,
      );
      return;
    }

    final kinds = LocalSaveImport.defaultKinds
        .map((kind) => kind.label)
        .join('、');
    final confirmed = await CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: AppL10n.current.vsImportLocalConfirmTitle(_mindustry.tag),
      message: AppL10n.current.vsImportLocalConfirmMsg(source, (Platform.isAndroid || Platform.isIOS) ? _mindustry.tag : _mindustry.dataPath, kinds),
      actions: [
        CuDialogAction(label: AppL10n.current.commonCancel),
        CuDialogAction(label: AppL10n.current.vsImportBtn, style: CuDialogActionStyle.danger),
      ],
    );
    if (!confirmed) return;
    final LocalSaveImportReport? report;
    try {
      report = await LocalSaveImport.run(version: _mindustry);
    } catch (e) {
      addLog(.warning, '导入本机共享存档失败：$e', tag: 'Version');
      showFeedbackNotice(
        context: mounted ? context : null,
        title: AppL10n.current.vsImportFailedTitle,
        content: AppL10n.current.vsCannotImportLocal,
        tone: CuNoticeTone.danger,
      );
      return;
    }
    if (report == null) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: AppL10n.current.vsImportFailedTitle,
        content: AppL10n.current.vsCannotImportLocal,
        tone: CuNoticeTone.danger,
      );
      return;
    }
    showFeedbackNotice(
      context: mounted ? context : null,
      icon: CuIcons.checkCircle,
      title: report.total == 0 ? AppL10n.current.vsNothingToImportTitle : AppL10n.current.vsImportedLocalTitle,
      content: report.summary,
      tone: report.total == 0 ? CuNoticeTone.info : CuNoticeTone.success,
    );
    if (mounted) setState(() {});
  }

  void _changeVersionTag() async {
    final tag = await showAnimatedDialog<String>(
      context: context,
      pageBuilder: (_, _, _) => TagInputDialog(
        title: AppL10n.current.vsRenameDialogTitle,
        label: AppL10n.current.vsRenameFieldLabel,
        defaultText: _mindustry.tag,
        validate: (tag) {
          final e = WindowsFileNameValidator.tagValidate(tag);
          if (e != null) return e;
          if (tag == _mindustry.tag) return null; // 原名不判重
          final fold = config.versionOptions.versionFolds.firstWhere(
            (fold) => fold.versions.contains(_mindustry),
            orElse: () => VersionFold(tag: '', path: '', versions: []),
          );
          if (fold.versions.any((v) => v != _mindustry && v.tag == tag)) {
            return AppL10n.current.vsRenameDuplicateErr;
          }
          return null;
        },
      ),
    );
    if (tag == null || tag == _mindustry.tag || !mounted) return;

    final oldFolder = _mindustry.foldPath;
    // fold 目录算新路径用解析形态；记录里的 [Mindustry.path] 保持记录形态不动
    final newFolder = p.join(_mindustry.resolvedPath, tag);
    final folderExists = await Directory(oldFolder).exists();
    if (folderExists && oldFolder != newFolder) {
      final newFolderExists = await Directory(newFolder).exists();
      if (newFolderExists) {
        if (mounted) {
          showFeedbackNotice(
            context: context,
            title: AppL10n.current.vsRenameFailedTitle,
            content: AppL10n.current.vsRenameTargetExists,
            tone: CuNoticeTone.danger,
          );
        }
        return;
      }
      try {
        await Directory(oldFolder).rename(newFolder);
      } catch (e) {
        showFeedbackNotice(
          context: mounted ? context : null,
          title: AppL10n.current.vsRenameFailedTitle,
          content: AppL10n.current.vsRenameFolderError,
          tone: CuNoticeTone.danger,
        );
        debugPrint('重命名版本文件夹失败：$e');
        return;
      }
      // 本体在旧文件夹内时，记录跟着挪到新位置（比较与计算都用绝对路径，
      // 存回去仍走记录形态）
      final bodyPath = _mindustry.resolvedJarPath;
      if (p.isWithin(oldFolder, bodyPath)) {
        _mindustry.jarPath = AppPaths.toStoredPath(
          p.join(newFolder, p.relative(bodyPath, from: oldFolder)),
        );
      }
    }

    if (!mounted) return;
    setState(() => _mindustry.tag = tag);
    PageTopBar.of(context).setSuffix(tag);
    await config.save();
  }

  @override
  Widget build(BuildContext context) {
    final importable = _mindustry.supportsResourceImport;
    final shortcutRows = _buildShortcutRows();
    final resourceRows = [..._buildImportRows(), ..._buildExportRows()];
    final infoRows = _buildVersionInfoRows();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (shortcutRows.isNotEmpty)
          VersionSettingCard(
            enterKey: 'about-shortcuts',
            order: 1,
            animate: widget.animate,
            enterEpoch: widget.enterEpoch,
            title: AppLocalizations.of(context).vsShortcutsCardTitle,
            subtitle: isDesktop
                ? AppLocalizations.of(context).vsShortcutsCardSubDesktop
                : AppLocalizations.of(context).vsShortcutsCardSubAndroid,
            dividerAfter: {for (var i = 0; i < shortcutRows.length - 1; i++) i},
            children: shortcutRows,
          ),
        VersionSettingCard(
          enterKey: 'about-resources',
          order: 2,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: AppLocalizations.of(context).vsResIoCardTitle,
          subtitle: importable
              ? (isDesktop ? AppLocalizations.of(context).vsResIoCardSubDesktop : AppLocalizations.of(context).vsResIoCardSubMobile)
              : AppLocalizations.of(context).vsResIoUnsupported,
          dividerAfter: importable ? const {0} : const {},
          children: resourceRows,
        ),
        VersionSettingCard(
          enterKey: 'about-variant',
          order: 3,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: AppLocalizations.of(context).vsNewVariantTitle,
          subtitle: AppLocalizations.of(context).vsVariantCardSub,
          dividerAfter: const {0},
          children: _buildVariantRows(),
        ),
        VersionSettingCard(
          enterKey: 'about-diagnostics',
          order: 4,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: AppLocalizations.of(context).vsDiagCardTitle,
          subtitle: AppLocalizations.of(context).vsDiagCardSub,
          children: _buildCrashLogRows(),
        ),
        VersionSettingCard(
          enterKey: 'about-info',
          order: 5,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: AppLocalizations.of(context).vsInfoCardTitle,
          dividerAfter: {for (var i = 0; i < infoRows.length - 1; i++) i},
          children: infoRows,
        ),
      ],
    );
  }
}

class _QuickActionItem {
  const _QuickActionItem({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final void Function(BuildContext tileContext) onTap;
}

/// 聚合类快捷操作响应式网格：宽敞时按 maxColumns（最多 4 列），窄屏或可用宽度 < 460 自动切 2 列，统一使用标准 CuButton
class _QuickActionGrid extends StatelessWidget {
  const _QuickActionGrid({required this.items, this.maxColumns = 4});

  final List<_QuickActionItem> items;
  final int maxColumns;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final useNarrow =
            VersionSettingRow.isNarrowLayout(context) ||
            constraints.maxWidth < 540;
        final columns = useNarrow
            ? 2.clamp(1, items.length)
            : maxColumns.clamp(1, items.length);
        final rowCount = (items.length + columns - 1) ~/ columns;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.related,
          children: [
            for (var r = 0; r < rowCount; r++)
              Row(
                spacing: AppSpacing.related,
                children: [
                  for (var c = 0; c < columns; c++)
                    if (r * columns + c < items.length)
                      Expanded(
                        child: Builder(
                          builder: (tileContext) {
                            final item = items[r * columns + c];
                            return CuButton(
                              kind: CuButtonKind.plain,
                              label: item.label,
                              icon: item.icon,
                              expanded: true,
                              onTap: () => item.onTap(tileContext),
                            );
                          },
                        ),
                      )
                    else
                      const Expanded(child: SizedBox.shrink()),
                ],
              ),
          ],
        );
      },
    );
  }
}

/// 「换启动器新建」按钮：点击弹菜单选启动器（原版 / Copper）
///
/// 选 Copper 后弹**加载器选择页**（库内已有的直接复用、远程的下载进库、
/// 也可以选本地 jar）；选完 loader 就进新建变体的弹窗 —— **远程 loader 的下载
/// 不在这里等**（任务在后台跑，用户可以先填名字与继承，点「创建」时创建流程会等它）；
/// loader 最低兼容 Mindustry v146（[Mindustry.loaderMinRelease]），版本不够只提示不往下走
class _LauncherVariantButton extends StatefulWidget {
  const _LauncherVariantButton({required this.mindustry, required this.onPick});

  final Mindustry mindustry;

  /// 选好了：`(启动器, 库内路径, 还在下载的 loader 任务)`
  ///
  /// 选了远程 loader 时前两个是 `(copper, null)`，路径要等任务下完才知道
  final void Function(
    LauncherType launcher,
    String? loaderPath,
    LoaderDownloadTask? pendingLoader,
  )
  onPick;

  @override
  State<_LauncherVariantButton> createState() => _LauncherVariantButtonState();
}

class _LauncherVariantButtonState extends State<_LauncherVariantButton> {
  @override
  Widget build(BuildContext context) {
    return CuButton(
      kind: CuButtonKind.plain,
      icon: CuIcons.mod,
      label: AppLocalizations.of(context).vsNewWithOtherLauncher,
      onTap: () => _showAdaptiveMenuBelow(context, [
        ContextMenuHeader(AppLocalizations.of(context).vsSelectLauncherHeader),
        ContextMenuAction(
          icon: CuIcons.rocket,
          label: AppLocalizations.of(context).vsVanilla,
          onSelected: () => widget.onPick(LauncherType.mindustry, null, null),
        ),
        ContextMenuAction(
          icon: CuIcons.mod,
          label: 'Copper',
          onSelected: () => _chooseLoaderAndPick(),
        ),
      ]),
    );
  }

  /// 走 Copper：APK 版本先明确提示需转为 JAR（安卓桥）并拦截；旧版本 jar 则提醒不兼容（不拦，选择页逐项标注）
  Future<void> _chooseLoaderAndPick() async {
    if (widget.mindustry.isApk) {
      showFeedbackNotice(
        context: context,
        title: AppL10n.current.vsLoaderIncompatibleTitle,
        content: AppL10n.current.vsLoaderRequiresBridgeMsg,
        tone: CuNoticeTone.warning,
      );
      return;
    }
    if (!widget.mindustry.supportsLoader) {
      showFeedbackNotice(
        context: context,
        title: AppL10n.current.vsLoaderIncompatibleTitle,
        content:
            AppL10n.current.vsLoaderIncompatibleMsg(Mindustry.loaderMinRelease.toString(), widget.mindustry.release),
        tone: CuNoticeTone.warning,
      );
    }

    final choice = await pickLoaderChoice(
      context,
      currentLoaderPath: widget.mindustry.resolvedLauncherPath,
      gameVersion: widget.mindustry.gameVersionString,
      gameMajor: widget.mindustry.versionNumber,
    );
    if (choice == null || !mounted) return;

    // 远程版本：**不在这里等** —— 任务在后台下（进抽屉、带进度），立刻进新建变体
    // 弹窗让用户先填名字与继承；点「创建」时创建流程会等它（见 createVersionVariant）
    if (choice.remote case final remote?) {
      final task = LoaderDownloadTask(tag: remote.tag, url: remote.url);
      addTask(task);
      widget.onPick(LauncherType.copper, null, task);
      return;
    }

    final loaderPath = await resolveLoaderChoiceLocally(choice);
    if (loaderPath == null) return;
    widget.onPick(LauncherType.copper, loaderPath, null);
  }
}

/// 二级选择菜单：窄屏（竖屏 / 紧凑）走底部菜单，桌面宽屏仍用锚点菜单
void _showAdaptiveMenuBelow(
  BuildContext context,
  List<ContextMenuEntry> entries,
) {
  if (AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(context))) {
    unawaited(
      CuBottomSheetMenu.showFromContextEntries(context, entries: entries),
    );
    return;
  }
  ContextMenu.showBelow(context: context, entries: entries);
}

enum _ConvertApkSource { library, installedApp, localFile }

enum _ConvertJarSource { library, download, localFile }
