part of '../version_setting.dart';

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
    if (!_mindustry.isViaLoader) return '原版';
    final loaderPath = LoaderLibrary.usablePath(
      _mindustry.resolvedLauncherPath,
    );
    if (loaderPath == null) return 'Copper Loader（加载器缺失）';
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
            ? '加载器已补齐：${p.basename(loaderPath)}'
            : '加载器已补齐：Copper Loader $version',
        icon: Icons.check,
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
        title: '已请求添加到桌面',
        content: '桌面出现「${_mindustry.tag}」后，点它直接启动游戏',
        tone: CuNoticeTone.success,
      );
      return;
    }
    showFeedbackNotice(
      context: context,
      title: '这台桌面不支持创建快捷方式',
      content: '可以在桌面编辑里手动添加快捷方式，或换一个桌面试试',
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
        title: '已创建桌面快捷方式',
        content: result.shortcutPath,
        tone: CuNoticeTone.success,
      );
    } catch (error) {
      if (!mounted) return;
      showFeedbackNotice(
        context: context,
        title: '创建快捷方式失败',
        content: removeNewlines('$error'),
        tone: CuNoticeTone.danger,
      );
    }
  }

  /// 换版本图标：复制进数据根，启动器内显示与之后创建的桌面图标都用它
  Future<void> _changeVersionIcon() async {
    final path = await PathSelector.selectFile(
      confirmButtonText: '使用这张图',
      acceptedTypeGroups: const [
        XTypeGroup(label: '图片', extensions: ['png', 'jpg', 'jpeg', 'webp']),
      ],
    );
    if (path == null || !mounted) return;
    try {
      await VersionIconStorage.save(_mindustry, path);
      await config.save();
    } catch (e) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: '更换图标失败',
        content: '读不了这张图片，换一张试试',
        tone: CuNoticeTone.danger,
      );
      debugPrint('更换版本图标失败：$e');
      return;
    }
    if (!mounted) return;
    setState(() {});
    showToast(
      context: context,
      text: '版本图标已更新',
      icon: Icons.check,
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
      text: '已恢复默认图标',
      icon: Icons.check,
      tone: CuNoticeTone.success,
    );
  }

  /// 以当前版本为模板新建变体（流程见 createVersionVariant）
  ///
  /// 当前页只认 [_mindustry]，新版本会出现在版本列表里，所以这里不用刷新
  Future<void> _createVariant() async {
    await createVersionVariant(source: _mindustry, context: context);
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
    await createVersionVariant(
      source: _mindustry,
      context: context,
      launcher: launcher,
      launcherPath: loaderPath == null
          ? null
          : AppPaths.toStoredPath(loaderPath),
      pendingLoader: pendingLoader,
      tagSuffix: launcher == LauncherType.copper ? 'Copper' : '原版',
      dialogTitle: '换启动器新建',
    );
  }

  /// 导入资源：逐个识别 jar/mod/地图/蓝图 文件并导入
  Future<void> _importResources({required bool batch}) async {
    const typeGroups = [
      XTypeGroup(label: '支持的文件', extensions: ['jar', 'zip', 'msav', 'msch']),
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
      title: '确定删除 [$tag]？',
      message: '[$tag] 的游戏文件与它的存档 / mod / 整合包 / 蓝图 / 地图都会被删除',
      actions: const [
        CuDialogAction(label: '取消'),
        CuDialogAction(label: '删除', style: CuDialogActionStyle.danger),
      ],
    );
    if (!confirmed) return;
    final deleted = await config.versionOptions.deleteVersion(_mindustry);
    if (!deleted) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: '删除失败',
        content: '无法删除游戏文件',
        tone: CuNoticeTone.danger,
      );
      return;
    }
    await config.save();
    if (mounted) Navigator.pop(context); // 版本设置页关闭，回到版本列表
  }

  /// 查看崩溃日志：打开崩溃日志所在文件夹
  Future<void> _viewCrashLogs() async {
    if (!(await Directory(_crashesPath).exists())) {
      showToast(
        context: mounted ? context : null,
        text: '暂无崩溃日志',
        icon: Icons.info_outline,
        tone: CuNoticeTone.info,
      );
      return;
    }
    PathSelector.openFolder(_crashesPath);
  }

  /// 导出崩溃日志：将崩溃日志目录复制到用户选择的位置
  Future<void> _exportCrashLogs() async {
    final source = Directory(_crashesPath);
    if (!(await source.exists())) {
      showToast(
        context: mounted ? context : null,
        text: '暂无崩溃日志',
        icon: Icons.info_outline,
        tone: CuNoticeTone.info,
      );
      return;
    }
    final target = await PathSelector.selectDirectory(
      confirmButtonText: '导出到此',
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
        title: '导出成功',
        content: '已导出到 $target',
        tone: CuNoticeTone.success,
      );
    } catch (e) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: '导出失败',
        content: '复制崩溃日志时出错',
        tone: CuNoticeTone.danger,
      );
      debugPrint('导出崩溃日志失败：$e');
    }
  }

  /// 设置行：标题 + 最多两行说明 + 右侧控件；窄布局一律上下
  Widget _buildRow({
    required String title,
    String description = '',
    required Widget control,
    double? controlWidth,
    double controlMinWidth = 110,
    bool stacked = false,
    String? controlKind,
    bool? stretchControl,
  }) {
    return VersionSettingRow(
      title: title,
      description: description,
      control: control,
      controlWidth: controlWidth,
      controlMinWidth: controlMinWidth,
      stacked: stacked ? true : null,
      narrow: VersionSettingRow.isNarrowLayout(context),
      controlKind: controlKind,
      stretchControl: stretchControl,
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

  /// 版本信息卡的设置行：名称 / 添加时间 / 加载器 / 收藏 / 删除
  List<Widget> _buildVersionInfoRows() {
    final loaderMissing = _isLoaderMissing;
    return [
      _buildActionRow(
        title: '版本名称',
        description: '改的是这个版本在启动器里的显示名，版本文件夹会一起重命名',
        label: '重命名',
        icon: Icons.drive_file_rename_outline,
        onTap: _changeVersionTag,
      ),
      _buildRow(
        title: '添加时间',
        control: _buildReadOnlyText(
          _mindustry.addTime.toString().split('.').first,
        ),
      ),
      _buildRow(
        title: '模组加载器',
        description: loaderMissing
            ? '加载器文件缺失，这个版本暂时起不来；点右侧补齐一个可用版本'
            : '启动时加载 Copper Loader；原版版本不经过加载器',
        control: loaderMissing
            ? CuButton(
                kind: CuButtonKind.plain,
                label: '补齐加载器',
                icon: Icons.build_circle_outlined,
                onTap: _repairLoader,
              )
            : _buildReadOnlyText(_loaderInfoText),
      ),
      _buildRow(
        title: '收藏',
        control: CuSwitch(
          value: _mindustry.like,
          onChanged: (_) => _toggleLike(),
        ),
        controlMinWidth: 52,
      ),
      _buildActionRow(
        title: '删除版本',
        description: '删除游戏文件与它的存档 / 模组 / 整合包 / 蓝图 / 地图，不可恢复',
        label: '删除',
        icon: Icons.delete_outline,
        danger: true,
        onTap: _deleteVersion,
      ),
    ];
  }

  /// 快捷方式卡：数据文件夹合并成一行（行内多个文字按钮），再加快捷方式 / 存档导入
  List<Widget> _buildShortcutRows() {
    Widget folderButton(String label, IconData icon, String path) {
      return CuButton(
        kind: CuButtonKind.plain,
        label: label,
        icon: icon,
        onTap: () => _openFolder(path),
      );
    }

    final rows = <Widget>[
      _buildRow(
        title: '数据文件夹',
        description: '存档 / 地图 / 蓝图 / 模组，点按钮直接打开对应目录',
        controlMinWidth: 350,
        control: Wrap(
          spacing: AppSpacing.related,
          runSpacing: AppSpacing.tight,
          children: [
            folderButton('存档', Icons.save_outlined, _mindustry.savesPath),
            folderButton('地图', Icons.map_outlined, _mindustry.mapsPath),
            folderButton('蓝图', Icons.paste, _mindustry.schematicsPath),
            _ModsFolderButton(
              mindustry: _mindustry,
              icon: LineIcons.puzzlePiece,
              label: '模组',
              onPick: (path, _) => _openFolder(path),
            ),
          ],
        ),
      ),
      if (!isDesktop)
        _buildActionRow(
          title: '创建桌面快捷方式',
          label: '创建',
          icon: Icons.add_to_home_screen,
          onTap: _createDesktopShortcut,
        ),
      if (isDesktop && Platform.isWindows)
        _buildActionRow(
          title: '创建桌面快捷方式',
          label: '创建',
          icon: Icons.add_to_home_screen,
          onTap: _createWindowsDesktopShortcut,
        ),
      if (LocalSaveImport.canImport(_mindustry))
        _buildActionRow(
          title: '导入本机存档',
          description: '把本机共享数据里的存档 / 地图 / 蓝图 / 模组搬进隔离版本，同名覆盖',
          label: '导入',
          icon: Icons.download_for_offline_outlined,
          onTap: _importLocalSaves,
        ),
    ];
    return rows;
  }

  /// 诊断卡：崩溃日志的查看与导出合并成一行
  List<Widget> _buildCrashLogRows() {
    return [
      _buildRow(
        title: '崩溃日志',
        description: '日志在游戏默认数据目录的 crashes 文件夹里',
        controlMinWidth: 230,
        control: Wrap(
          spacing: AppSpacing.related,
          runSpacing: AppSpacing.tight,
          children: [
            CuButton(
              kind: CuButtonKind.plain,
              label: '查看',
              icon: Icons.broken_image_outlined,
              onTap: _viewCrashLogs,
            ),
            CuButton(
              kind: CuButtonKind.plain,
              label: '导出',
              icon: Icons.file_copy,
              onTap: _exportCrashLogs,
            ),
          ],
        ),
      ),
    ];
  }

  /// 版本图标卡：换图 / 回默认
  List<Widget> _buildIconRows() {
    return [
      _buildActionRow(
        title: '自定义图标',
        description: '选择一张图片作为这个版本在启动器里的图标',
        label: '更换图标',
        icon: Icons.image_outlined,
        onTap: _changeVersionIcon,
      ),
      _buildActionRow(
        title: '恢复默认',
        label: '默认图标',
        icon: Icons.settings_backup_restore,
        enabled: _mindustry.iconPath != null,
        onTap: _resetVersionIcon,
      ),
    ];
  }

  /// 变体卡：复制记录新建 / 换启动器新建
  List<Widget> _buildVariantRows() {
    return [
      _buildActionRow(
        title: '新建变体',
        description: '复制版本记录新建一个版本，可分别勾选继承模组 / 存档 / 地图 / 蓝图 / 游戏设置',
        label: '新建变体',
        icon: Icons.copy_all,
        onTap: _createVariant,
      ),
      _buildRow(
        title: '换启动器新建',
        description: '以另一种启动方式（原版 / Copper）新建版本，当前版本不变',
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

  /// 导入资源：单文件 / 批量合并成一行
  List<Widget> _buildImportRows() {
    if (!_mindustry.supportsResourceImport) return const [];
    return [
      _buildRow(
        title: '导入资源',
        description: '选单个文件，或一次批量导入；支持 jar / zip / msav / msch',
        controlMinWidth: 250,
        control: Wrap(
          spacing: AppSpacing.related,
          runSpacing: AppSpacing.tight,
          children: [
            CuButton(
              kind: CuButtonKind.plain,
              label: '选择文件',
              icon: Icons.layers_outlined,
              onTap: () => _importResources(batch: false),
            ),
            CuButton(
              kind: CuButtonKind.plain,
              label: '批量导入',
              icon: Icons.folder_outlined,
              onTap: () => _importResources(batch: true),
            ),
          ],
        ),
      ),
    ];
  }

  /// 导出资源：存档 / 地图 / 模组 / 蓝图合并成一行
  List<Widget> _buildExportRows() {
    Widget exportButton(String label, IconData icon, String path, String sub) {
      return CuButton(
        kind: CuButtonKind.plain,
        label: label,
        icon: icon,
        onTap: () => _exportFolder(path, sub),
      );
    }

    return [
      _buildRow(
        title: '导出资源',
        description: '复制到所选目录下的同名子目录，不会和目标里已有文件混淆',
        controlMinWidth: 350,
        control: Wrap(
          spacing: AppSpacing.related,
          runSpacing: AppSpacing.tight,
          children: [
            exportButton('存档', Icons.save, _mindustry.savesPath, 'saves'),
            exportButton('地图', Icons.map_outlined, _mindustry.mapsPath, 'maps'),
            exportButton(
              '蓝图',
              Icons.paste,
              _mindustry.schematicsPath,
              'schematics',
            ),
            exportButton(
              '模组',
              Icons.extension_outlined,
              _mindustry.modsPaths.first,
              'mods',
            ),
          ],
        ),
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
        title: '导入失败',
        content: '拿不到本机共享数据目录',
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
      title: '把本机存档导入 [${_mindustry.tag}] ？',
      message:
          '从：$source\n'
          '到：${_mindustry.dataPath}\n\n'
          '会导入$kinds，同名文件直接覆盖；'
          '这个版本里不同名的旧文件会留着。游戏设置不在其中（按设备各留）。',
      actions: const [
        CuDialogAction(label: '取消'),
        CuDialogAction(label: '导入', style: CuDialogActionStyle.danger),
      ],
    );
    if (!confirmed) return;
    final report = await LocalSaveImport.run(version: _mindustry);
    if (report == null) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: '导入失败',
        content: '这个版本不能导入本机存档',
        tone: CuNoticeTone.danger,
      );
      return;
    }
    showFeedbackNotice(
      context: mounted ? context : null,
      icon: Icons.download_done,
      title: report.total == 0 ? '没找到可导入的内容' : '已导入本机存档',
      content: report.summary,
      tone: report.total == 0 ? CuNoticeTone.info : CuNoticeTone.success,
    );
    if (mounted) setState(() {});
  }

  void _changeVersionTag() async {
    final tag = await showAnimatedDialog<String>(
      context: context,
      pageBuilder: (_, _, _) => TagInputDialog(
        title: '修改版本名称',
        label: '版本标签',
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
            return '该版本名称已存在';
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
            title: '重命名失败',
            content: '目标文件夹已存在',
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
          title: '重命名失败',
          content: '无法重命名版本文件夹',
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
        VersionSettingCard(
          enterKey: 'about-shortcuts',
          order: 1,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '快捷方式',
          subtitle: '一键打开这个版本的各个数据文件夹；隔离版本还能把本机存档搬进来',
          // 数据文件夹一行一组，桌面快捷方式 / 导入本机存档一组
          dividerAfter: const {0},
          children: shortcutRows,
        ),
        VersionSettingCard(
          enterKey: 'about-resources',
          order: 2,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '资源导入导出',
          subtitle: importable
              ? '支持导入游戏地图、蓝图和模组；桌面端也可以把文件直接拖进窗口'
              : '该版本不支持导入资源：v126 之前的版本无法指定游戏数据目录，资源游戏目前未适配',
          // 导入一行、导出一行
          dividerAfter: importable ? const {0} : const {},
          children: resourceRows,
        ),
        VersionSettingCard(
          enterKey: 'about-icon',
          order: 3,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '版本图标',
          subtitle: '启动器内与之后创建的桌面图标都用这张图',
          children: _buildIconRows(),
        ),
        VersionSettingCard(
          enterKey: 'about-variant',
          order: 4,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '新建变体',
          subtitle: '游戏本体共用，新版本默认开启存档隔离；继承项在弹窗里勾选',
          children: _buildVariantRows(),
        ),
        VersionSettingCard(
          enterKey: 'about-diagnostics',
          order: 5,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '诊断',
          subtitle: '崩溃日志的查看与导出；日志落在游戏默认数据目录的 crashes 里',
          children: _buildCrashLogRows(),
        ),
        VersionSettingCard(
          enterKey: 'about-info',
          order: 6,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '版本信息',
          subtitle: '名称、加载器与收藏状态；删除版本作为危险动作放在最后',
          // 四条信息一组，删除单独一组
          dividerAfter: const {3},
          children: infoRows,
        ),
      ],
    );
  }
}

class _ModsFolderButton extends StatefulWidget {
  const _ModsFolderButton({
    required this.mindustry,
    required this.icon,
    required this.label,
    required this.onPick,
  });

  final Mindustry mindustry;
  final IconData icon;
  final String label;

  /// 选中目录后回调：`(目录绝对路径, 建议的导出名)`
  final void Function(String path, String name) onPick;

  @override
  State<_ModsFolderButton> createState() => _ModsFolderButtonState();
}

class _ModsFolderButtonState extends State<_ModsFolderButton> {
  @override
  Widget build(BuildContext context) {
    final modsPaths = widget.mindustry.modsPaths;

    return IconTextButton(
      icon: widget.icon,
      content: widget.label,
      onTap: modsPaths.length <= 1
          ? () => widget.onPick(modsPaths.first, 'mods')
          : () => _showAdaptiveMenuBelow(
              context,
              [
                ContextMenuAction(
                  icon: Icons.extension_outlined,
                  label: 'Copper',
                  onSelected: () => widget.onPick(modsPaths[0], 'copper-mods'),
                ),
                ContextMenuAction(
                  icon: Icons.widgets_outlined,
                  label: '原版',
                  onSelected: () => widget.onPick(modsPaths[1], 'mods'),
                ),
              ],
            ),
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
    return IconTextButton(
      icon: Icons.extension_outlined,
      content: '换启动器新建',
      onTap: () => _showAdaptiveMenuBelow(
        context,
        [
          ContextMenuAction(
            icon: Icons.rocket_launch_outlined,
            label: '原版',
            onSelected: () => widget.onPick(LauncherType.mindustry, null, null),
          ),
          ContextMenuAction(
            icon: Icons.extension_outlined,
            label: 'Copper',
            onSelected: () => _chooseLoaderAndPick(),
          ),
        ],
      ),
    );
  }

  /// 走 Copper：先提醒版本可能不兼容（不拦，选择页里会按适配表逐项标注），再弹加载器选择页
  Future<void> _chooseLoaderAndPick() async {
    if (!widget.mindustry.supportsLoader) {
      showFeedbackNotice(
        context: context,
        title: '版本可能不兼容',
        content:
            'Copper 加载器最低兼容 Mindustry v${Mindustry.loaderMinRelease}，'
            '这个版本是 ${widget.mindustry.release}',
        tone: CuNoticeTone.warning,
      );
    }

    final choice = await pickLoaderChoice(
      context,
      currentLoaderPath: widget.mindustry.resolvedLauncherPath,
      gameVersion: widget.mindustry.gameVersionString,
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
