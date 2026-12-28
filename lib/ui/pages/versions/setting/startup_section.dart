part of 'version_setting_page.dart';

/// 启动设置：性能卡、启动选项与高级选项；桌面端与安卓端（ART / JVM 后端）平级展开各自选项

class _Setting extends StatefulWidget {
  const _Setting({
    this.animate = true,
    this.enterEpoch = 0,
    this.live = true,
    this.onVersionChanged,
  });

  /// 卡片是否播入场动画（退场快照传 false）
  final bool animate;

  /// 换段代号：卡片错峰入场按它重播
  final int enterEpoch;

  /// 是否是真正在用的那一段：退场快照传 false，不读内存、不在 dispose 补存参数
  final bool live;

  /// 切换运行时类型等修改版本元信息后回调，用于刷新身份卡徽标
  final VoidCallback? onVersionChanged;

  @override
  State<StatefulWidget> createState() => _SettingState();
}

class _SettingState extends State<_Setting> {
  LaunchOptions get launchOptions => config.setting.launchOptions;

  bool get isolation => _mindustry.isolation;

  JavaOptions get javaOptions => launchOptions.javaOptions;

  String? get javaSelect {
    final java = _mindustry.java;
    if (java == null || java.isEmpty) return null;
    if (java == 'auto') return 'auto';
    // 比较用解析后的路径：记录里可能是相对、也可能是老的绝对路径，返回列表里对应的标准 path 供下拉匹配
    final javaPath = AppPaths.resolveStoredPath(java);
    for (final it in javas) {
      if (it.resolvedPath == javaPath) return it.path;
    }
    return null;
  }

  List<JavaInfo> get javas => javaOptions.javas;

  Memory get memory {
    if (autoMemory == null) return launchOptions.memory;
    return _mindustry.memory ??= launchOptions.memory;
  }

  bool? get autoMemory => _mindustry.autoMemory;

  bool? get useBetterGPU => _mindustry.useBetterGPU;

  String? get jvmParameter => _mindustry.jvmParameter;

  /// 当前是否运行在 Android 平台；测试可显式覆写 debugDefaultTargetPlatformOverride
  bool get _isAndroidPlatform =>
      !kIsWeb &&
      (debugDefaultTargetPlatformOverride != null
          ? debugDefaultTargetPlatformOverride == TargetPlatform.android
          : Platform.isAndroid);

  /// Android ART 后端模式（.apk 走 android-wrapper）
  bool get _isAndroidWrapper =>
      _isAndroidPlatform && _mindustry.usesAndroidWrapper;

  /// Android JVM 后端模式（.jar 走 android-bridge）
  bool get _isAndroidBridge =>
      _isAndroidPlatform && !_mindustry.usesAndroidWrapper;

  static Memory freeMemory = Memory(gb: 12);
  static Memory totalMemory = Memory(gb: 16);

  /// 自动分配内存：该版本启用 mod 体积之和（缓存，避免每 5 秒重扫目录）
  int _autoModTotalBytes = 0;

  /// 自动分配内存：当前估算出的分配值（随可用内存刷新）
  Memory _autoMemoryEstimate = const Memory(gb: 1);

  /// Android JVM 后端：单版本覆盖参数（对齐 android-bridge 真实选项）
  BridgeGlMode? _bridgeGlModeOverride;
  bool? _bridgeAngleOverride;
  String _savedBridgeAnglePath = '';
  bool? _bridgeNoJvmArgsOverride;
  BridgeLogLevel? _bridgeLogLevelOverride;
  bool? _bridgeLogcatOverride;
  String _savedBridgeExtraArgs = '';
  String? _bridgeTagOverride;
  bool _advancedExpanded = false;
  List<String> _localBridgeTags = const [];
  List<String> _androidJreVersions = const [];
  List<JreEntry> _androidJreEntries = const [];
  List<AngleEntry> _androidAngleEntries = const [];

  /// Android ART 后端：单版本调试日志、包装器版本覆盖与运行缓存大小
  bool? _artDebugOverride;
  String? _artWrapperTagOverride;
  List<String> _localAndroidWrapperTags = const [];
  int _artCacheBytes = 0;

  /// 本地已安装的 Copper 加载器列表
  List<File> _localLoaders = const [];

  Timer? _getMemoryTimer;
  bool _ramInitInFlight = false;
  void _getRam() async {
    if (_ramInitInFlight) return;
    _ramInitInFlight = true;
    try {
      final free = await SysInfo.getFreePhysicalMemory();
      freeMemory = Memory(bytes: free);
      final total = await SysInfo.getTotalPhysicalMemory();
      totalMemory = Memory(bytes: total);
      await _loadAutoModTotal();
      await _refreshAutoMemoryEstimate();
      // 页面可能在读内存期间就被换下（换段快照 / 直接关页）：别在 dispose 后再起周期定时器
      if (!mounted) return;
      setState(() {});
      _getMemoryTimer?.cancel();
      _getMemoryTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
        final free = await SysInfo.getFreePhysicalMemory();
        freeMemory = Memory(bytes: free);
        await _refreshAutoMemoryEstimate();
        if (mounted) setState(() {});
      });
    } finally {
      _ramInitInFlight = false;
    }
  }

  /// 加载该版本启用 mod 的体积之和（自动分配的 mod 依据）
  Future<void> _loadAutoModTotal() async {
    _autoModTotalBytes = await sumEnabledModSizesIn(
      _mindustry.modsPaths,
      settingsPath: _mindustry.settingPath,
    );
  }

  /// 用当前可用内存 + 已缓存的 mod 体积刷新自动分配估算值
  Future<void> _refreshAutoMemoryEstimate() async {
    final available = await SysInfo.getUsablePhysicalMemory();
    _autoMemoryEstimate = AutoMemory.estimate(
      availableBytes: available,
      enabledModTotalBytes: _autoModTotalBytes,
    );
  }

  /// jvm 参数输入框 controller：进入页面时以当前值为初值
  late final TextEditingController jvmParameterController =
      TextEditingController(text: _mindustry.jvmParameter ?? '');

  /// 加载器参数输入框 controller：进入页面时以当前值为初值
  late final TextEditingController loaderArgsController = TextEditingController(
    text: _mindustry.loaderArgs ?? '',
  );

  /// Android JVM 后端附加桥参数输入框 controller
  late final TextEditingController bridgeExtraArgsController;


  String _formatRam(double ram) {
    return (ram).toStringAsFixed(1);
  }

  /// JVM 参数写回配置：与加载器参数同款「内容没变就不写」
  ///
  /// 回车与离开页面（dispose）共用这一份；dispose 里不能再 setState
  void _persistJvmParameter() {
    final text = jvmParameterController.text;
    if ((_mindustry.jvmParameter ?? '') == text) return;
    _mindustry.jvmParameter = text;
    config.save();
  }

  /// 加载器参数输入完成后写回配置：空串存 null，免得配置里留个空字段
  void _saveLoaderArgs() {
    final text = loaderArgsController.text.trim();
    _mindustry.loaderArgs = text.isEmpty ? null : text;
    config.save();
  }

  /// 保存 Android JVM 后端单版本桥参数
  Future<void> _saveBridgeParams() async {
    final extra = bridgeExtraArgsController.text.trim();
    final anglePath = _savedBridgeAnglePath;
    _savedBridgeExtraArgs = extra;
    try {
      await BridgeLaunchParams.saveFor(
        _mindustry,
        glMode: _bridgeGlModeOverride,
        angle: _bridgeAngleOverride,
        anglePath: anglePath,
        noJvmArgs: _bridgeNoJvmArgsOverride,
        logLevel: _bridgeLogLevelOverride,
        logcat: _bridgeLogcatOverride,
        extraArgs: extra,
        bridgeTag: _bridgeTagOverride,
      );
    } catch (e) {
      addLog(.warning, '保存安卓桥参数失败：$e', tag: 'Version');
      if (mounted) {
        showFeedbackNotice(
          context: context,
          title: AppL10n.current.vsBridgeArgsTitle,
          content: removeNewlines('$e'),
          tone: CuNoticeTone.danger,
        );
      }
    }
  }

  /// 保存 Android ART 后端单版本调试日志覆盖
  Future<void> _saveArtParams() async {
    try {
      await WrapperLaunchParams.saveFor(
        _mindustry,
        debug: _artDebugOverride,
        wrapperTag: _artWrapperTagOverride,
      );
    } catch (e) {
      addLog(.warning, '保存 ART 后端参数失败：$e', tag: 'Version');
    }
  }

  /// 清理当前版本 ART 运行缓存
  Future<void> _clearArtCache() async {
    await WrapperLauncher.deleteCacheFor(_mindustry);
    if (!mounted) return;
    setState(() {
      _artCacheBytes = WrapperLauncher.cacheBytesFor(_mindustry);
    });
    showToast(
      context: context,
      text: AppL10n.current.vsArtClearCacheToast,
      icon: CuIcons.check,
      tone: CuNoticeTone.success,
    );
  }

  void _reloadBackendRuntimeState() {
    if (_isAndroidBridge) {
      final params = BridgeLaunchParams.loadFor(_mindustry, android: true);
      _bridgeGlModeOverride = params.glModeOverride;
      _bridgeAngleOverride = params.angleOverride;
      _savedBridgeAnglePath = params.anglePath;
      _bridgeNoJvmArgsOverride = params.noJvmArgsOverride;
      _bridgeLogLevelOverride = params.logLevelOverride;
      _bridgeLogcatOverride = params.logcatOverride;
      _savedBridgeExtraArgs = params.extraArgs;
      _bridgeTagOverride = params.bridgeTagOverride;
      _localBridgeTags = BridgeLibrary.localBridgeTags();
      _androidJreEntries = JreLibrary.listEntries();
      _androidJreVersions = [for (final e in _androidJreEntries) e.id];
      _androidAngleEntries = AngleLibrary.listEntries();
    } else if (_isAndroidWrapper) {
      final params = WrapperLaunchParams.loadFor(_mindustry, android: true);
      _artDebugOverride = params.debugOverride;
      _artWrapperTagOverride = params.wrapperTagOverride;
      _localAndroidWrapperTags = WrapperLibrary.localWrapperTags();
      _artCacheBytes = WrapperLauncher.cacheBytesFor(_mindustry);
    }
    if (_mindustry.isViaLoader) {
      _localLoaders = LoaderLibrary.list();
    }
    if (widget.live &&
        !_isAndroidWrapper &&
        _getMemoryTimer == null &&
        !_ramInitInFlight) {
      _getRam();
    }
  }

  @override
  void initState() {
    super.initState();
    _reloadBackendRuntimeState();
    bridgeExtraArgsController = TextEditingController(
      text: _savedBridgeExtraArgs,
    );
  }

  @override
  void dispose() {
    _getMemoryTimer?.cancel();
    // 填了没回车就离开页面：JVM / 加载器 / 桥参数都按「与配置不同才补存」处理；
    // 退场快照不留存（它的输入框是旧快照，回写会覆盖用户刚输入的值）
    if (widget.live) {
      _persistJvmParameter();
      if (loaderArgsController.text.trim() != (_mindustry.loaderArgs ?? '')) {
        _saveLoaderArgs();
      }
      if (_isAndroidBridge &&
          bridgeExtraArgsController.text.trim() != _savedBridgeExtraArgs) {
        unawaited(_saveBridgeParams());
      }
    }
    jvmParameterController.dispose();
    loaderArgsController.dispose();
    bridgeExtraArgsController.dispose();
    super.dispose();
  }

  /// 设置行：标题 + 最多两行说明 + 右侧控件；窄布局一律上下
  Widget _buildRow({
    required String title,
    String description = '',
    required Widget control,
    double? controlWidth,
    double? wideControlWidth,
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
      wideControlWidth: wideControlWidth,
      controlMinWidth: controlMinWidth,
      stacked: stacked ? true : null,
      narrow: VersionSettingRow.isNarrowLayout(context),
      controlKind: controlKind,
      stretchControl: stretchControl,
    );
  }

  /// 只读值：右对齐的单行文本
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

  /// 存档隔离：二值开关；Steam 版由 Steam 管，固定只读
  Widget _buildIsolationRow() {
    if (_mindustry.steam) {
      return _buildRow(
        title: AppLocalizations.of(context).vsIsolationTitle,
        description: AppLocalizations.of(context).vsIsolationSteamDesc,
        control: _buildReadOnlyText(AppLocalizations.of(context).vsManagedBySteam),
        controlMinWidth: 140,
      );
    }
    if (!_mindustry.allowsSharedDataDir) {
      return _buildRow(
        title: AppLocalizations.of(context).vsIsolationTitle,
        description: AppLocalizations.of(context).vsIsolationForcedDesc,
        control: _buildReadOnlyText(AppLocalizations.of(context).vsIsolationForced),
        controlMinWidth: 140,
      );
    }
    return _buildRow(
      title: AppLocalizations.of(context).vsIsolationTitle,
      description: AppLocalizations.of(context).vsIsolationDesc,
      control: CuSwitch(
        value: isolation,
        onChanged: (value) {
          setState(() {
            _mindustry.isolation = value;
            config.save();
          });
          // 数据目录跟着开关走，记一条免得事后翻 config 才知道改动何时发生
          addLog(
            .info,
            '[${_mindustry.tag}] 存档隔离${value ? '开启' : '关闭'}，数据目录：${_mindustry.dataPath}',
            tag: 'Version',
          );
        },
      ),
      controlMinWidth: 52,
    );
  }

  /// 游戏 Java：桌面端选本地 JDK，Android JVM 后端选内置 JRE 版本
  Widget _buildJavaRow() {
    if (_isAndroidBridge) {
      return _buildAndroidJreRow();
    }
    if (_mindustry.steam && !_mindustry.isViaLoader) {
      return _buildRow(
        title: AppLocalizations.of(context).vsJavaTitle,
        description: AppLocalizations.of(context).vsJavaSteamDesc,
        control: _buildReadOnlyText(AppLocalizations.of(context).vsSteamBundled),
        controlMinWidth: 140,
      );
    }

    final sorted = javas.toList()
      ..sort((a, b) {
        if (a.version == null || b.version == null) return 0;
        return (b.version ?? 0) - (a.version ?? 0);
      });
    final choices = <_JavaChoice>[
      _JavaChoice.followSystem(),
      _JavaChoice.auto(),
      for (final java in sorted)
        if (java.isValid) _JavaChoice.of(java),
    ];

    return _buildRow(
      title: AppLocalizations.of(context).vsJavaTitle,
      description: _mindustry.steam
          ? SteamVersion.loaderNeedsFullJdk
          : AppLocalizations.of(context).vsJavaDesc,
      controlWidth: 300,
      wideControlWidth: 520,
      controlKind: 'select',
      stretchControl: true,
      control: _JavaSelectField(
        choices: choices,
        value: javaSelect,
        onChanged: (value) {
          setState(() {
            _mindustry.java = value;
            config.save();
          });
        },
      ),
    );
  }

  String _formatAndroidJreOption(String version, AppLocalizations l10n) {
    if (!_androidJreVersions.contains(version)) {
      return l10n.mrJavaNotInstalledParen(version);
    }
    if (int.tryParse(version) != null) {
      return l10n.mrJavaInstalled(version);
    }
    for (final entry in _androidJreEntries) {
      if (entry.id == version && entry.majorVersion != null) {
        return '$version (Java ${entry.majorVersion})';
      }
    }
    return version;
  }

  /// Android JVM 后端内置 JRE 选择：跟随全局 + 本地已装 JRE（含自定义命名变体）
  Widget _buildAndroidJreRow() {
    final l10n = AppLocalizations.of(context);
    final isAuto = _mindustry.java == 'auto';
    final selectedVersion = JreLibrary.versionFromMindustryJava(_mindustry.java);
    final selectedValue = isAuto ? 'auto' : (selectedVersion ?? '');
    final versions = <String>{
      ..._androidJreVersions,
      ?selectedVersion,
    }.toList()
      ..sort((a, b) {
        final ai = int.tryParse(a);
        final bi = int.tryParse(b);
        if (ai != null && bi != null) return bi.compareTo(ai);
        return b.compareTo(a);
      });

    return _buildRow(
      title: l10n.vsJavaTitle,
      description: l10n.vsAndroidJreDesc,
      controlWidth: 300,
      controlKind: 'select',
      stretchControl: true,
      control: CuSelect<String>(
        value: selectedValue,
        expanded: true,
        options: [
          CuSelectOption<String>(
            value: '',
            label: l10n.vsFollowGlobal,
          ),
          CuSelectOption<String>(
            value: 'auto',
            label: l10n.javaAutoSelect,
          ),
          for (final version in versions)
            CuSelectOption<String>(
              value: version,
              label: _formatAndroidJreOption(version, l10n),
            ),
        ],
        onChanged: (value) {
          setState(() {
            _mindustry.java = value.isEmpty
                ? null
                : value == 'auto'
                ? 'auto'
                : JreLibrary.mindustryJavaKey(value);
            config.save();
          });
        },
      ),
    );
  }

  /// Android JVM 后端 android-bridge 版本覆盖：跟随全局 + 本地已装版本
  Widget _buildBridgeVersionRow() {
    final l10n = AppLocalizations.of(context);
    final selected = _bridgeTagOverride ?? '';
    final tags = <String>{
      ..._localBridgeTags,
      if (selected.isNotEmpty) selected,
    }.toList();
    return _buildRow(
      title: l10n.vsBridgeVersionTitle,
      description: l10n.vsBridgeVersionDesc,
      controlWidth: 300,
      controlKind: 'select',
      stretchControl: true,
      control: CuSelect<String>(
        value: selected,
        expanded: true,
        options: [
          CuSelectOption<String>(value: '', label: l10n.vsFollowGlobal),
          for (final tag in tags) CuSelectOption<String>(value: tag, label: tag),
        ],
        onChanged: (value) {
          setState(() {
            _bridgeTagOverride = value.isEmpty ? null : value;
          });
          unawaited(_saveBridgeParams());
        },
      ),
    );
  }

  /// Android ART 后端 android-wrapper 版本覆盖：跟随全局 + 本地已装版本
  Widget _buildArtWrapperVersionRow() {
    final l10n = AppLocalizations.of(context);
    final selected = _artWrapperTagOverride ?? '';
    final tags = <String>{
      ..._localAndroidWrapperTags,
      if (selected.isNotEmpty) selected,
    }.toList();
    return _buildRow(
      title: l10n.vsArtWrapperVersionTitle,
      description: l10n.vsArtWrapperVersionDesc,
      controlWidth: 300,
      controlKind: 'select',
      stretchControl: true,
      control: CuSelect<String>(
        value: selected,
        expanded: true,
        options: [
          CuSelectOption<String>(value: '', label: l10n.vsFollowGlobal),
          for (final tag in tags) CuSelectOption<String>(value: tag, label: tag),
        ],
        onChanged: (value) {
          setState(() {
            _artWrapperTagOverride = value.isEmpty ? null : value;
          });
          unawaited(_saveArtParams());
        },
      ),
    );
  }

  /// Copper 加载器版本选择（桌面端与 Android JVM 后端共用）：跟随最新 + 本地已装版本
  Widget _buildCopperLoaderVersionRow() {
    final l10n = AppLocalizations.of(context);
    final resolvedCurrent = _mindustry.resolvedLauncherPath;
    final newestJar = LoaderLibrary.newestOf(_localLoaders);
    final newestVer = newestJar == null
        ? null
        : LoaderLibrary.versionOf(newestJar);
    final options = <CuSelectOption<String>>[
      CuSelectOption<String>(
        value: '',
        label: l10n.mrFollowLatestWithVer(newestVer ?? l10n.mrNotInstalled),
      ),
    ];
    final seenPaths = <String>{};
    for (final jar in _localLoaders) {
      final path = jar.path;
      seenPaths.add(path);
      final ver = LoaderLibrary.versionOf(jar) ?? p.basename(path);
      options.add(CuSelectOption<String>(value: path, label: ver));
    }
    var selectedValue = '';
    if (resolvedCurrent != null && resolvedCurrent.isNotEmpty) {
      if (seenPaths.contains(resolvedCurrent)) {
        selectedValue = resolvedCurrent;
      } else {
        final ver =
            LoaderLibrary.versionOf(File(resolvedCurrent)) ??
            p.basename(resolvedCurrent);
        options.add(
          CuSelectOption<String>(value: resolvedCurrent, label: ver),
        );
        selectedValue = resolvedCurrent;
      }
    }
    return _buildRow(
      title: l10n.vsCopperLoaderVersionTitle,
      description: l10n.vsCopperLoaderVersionDesc,
      controlWidth: 300,
      controlKind: 'select',
      stretchControl: true,
      control: CuSelect<String>(
        value: selectedValue,
        expanded: true,
        options: options,
        onChanged: (value) {
          final prevLoaderPath = _mindustry.resolvedLauncherPath;
          final wasImplicit = _mindustry.isViaLoader && prevLoaderPath == null;
          setState(() {
            _mindustry.launcherPath = value.isEmpty
                ? null
                : LoaderLibrary.storedPathForRecord(value);
          });
          unawaited(_saveAndCleanupLoader(prevLoaderPath, wasImplicit));
        },
      ),
    );
  }

  Future<void> _saveAndCleanupLoader(
    String? prevLoaderPath,
    bool wasImplicit,
  ) async {
    await config.save();
    final allVersions = config.versionOptions.versionFolds
        .expand((fold) => fold.versions)
        .toList();
    final deleted = await LoaderLibrary.cleanupIfDroppedToZero(
      previousLauncherPath: prevLoaderPath,
      wasImplicitFallback: wasImplicit,
      versions: allVersions,
    );
    if (deleted.isNotEmpty && mounted) {
      setState(() {
        _localLoaders = LoaderLibrary.list();
      });
    }
  }

  /// 内存分配：跟随全局 / 自动分配 / 自定义，三态互斥用分项
  Widget _buildMemoryModeRow() {
    final selected = autoMemory == null ? 0 : (autoMemory! ? 1 : 2);
    return _buildRow(
      title: AppLocalizations.of(context).vsMemTitle,
      description: AppLocalizations.of(context).vsMemDesc,
      controlWidth: VersionSettingRow.controlWidthWide,
      control: CuSegment(
        options: [AppLocalizations.of(context).vsFollowGlobal, AppLocalizations.of(context).vsAutoAlloc, AppLocalizations.of(context).commonCustom],
        value: selected,
        onChanged: (index) {
          setState(() {
            _mindustry.autoMemory = switch (index) {
              0 => null,
              1 => true,
              _ => false,
            };
            config.save();
          });
        },
      ),
    );
  }

  /// 自定义内存上限：Copper 风格滑条（组件 [CuSlider]）
  Widget _buildMemorySliderBlock() {
    final divisions = _memoryDivisions();
    final rawRank = memoryRankList.indexWhere(
      (element) => element >= memory.inGB,
    );
    final memoryRank = rawRank < 0 ? divisions : rawRank;
    final memoryValue = (memoryRank / divisions).clamp(0.0, 1.0);
    final selectedRank = (memoryValue * divisions).round().clamp(0, divisions);
    final selectedGB =
        memoryRankList[selectedRank.clamp(0, memoryRankList.length - 1)];
    final valueLabel = selectedGB % 1 == 0
        ? '${selectedGB.toStringAsFixed(0)} GB'
        : '${selectedGB.toStringAsFixed(1)} GB';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
      child: CuSlider(
        title: AppLocalizations.of(context).vsCustomMemLimit,
        value: memoryValue,
        divisions: divisions,
        valueLabel: valueLabel,
        minLabel: '${memoryRankList.first} GB',
        maxLabel: '${memoryRankList[divisions]} GB',
        onChanged: (value) {
          setState(() {
            final rank = (value * divisions).round().clamp(0, divisions);
            _mindustry.memory = Memory(
              bytes: (memoryRankList[rank] * GB).toInt(),
            );
            config.save();
          });
        },
      ),
    );
  }

  /// 档位数：内存档位表里不超过物理内存的一档
  int _memoryDivisions() {
    var divisions =
        memoryRankList.indexWhere((element) => element >= totalMemory.inGB) - 1;
    if (divisions < 1) divisions = memoryRankList.length - 1;
    return divisions;
  }

  /// 内存占用与分配：一条轨道（复用组件 [MemoryUsageBar]）
  Widget _buildMemoryUsage() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final effectiveAuto = autoMemory ?? launchOptions.autoMemory;
    final displayedMemory = effectiveAuto ? _autoMemoryEstimate : memory;
    final overLimit = displayedMemory > freeMemory;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.tight,
        children: [
          MemoryUsageBar(
            totalGB: totalMemory.inGB,
            usedGB: (totalMemory - freeMemory).inGB,
            allocatedGB: displayedMemory.inGB,
          ),
          if (overLimit)
            Text(
              AppLocalizations.of(context).vsFreeMemHint(_formatRam(freeMemory.inGB)),
              style: textTheme.bodySmall?.copyWith(color: colors.error),
            ),
        ],
      ),
    );
  }

  /// 桌面端高性能显卡：跟随全局 / 关闭 / 开启
  Widget _buildGpuRow() {
    final selected = useBetterGPU == null ? 0 : (useBetterGPU! ? 2 : 1);
    return _buildRow(
      title: AppLocalizations.of(context).vsHighPerfGpuTitle,
      description: AppLocalizations.of(context).vsHighPerfGpuDesc,
      controlWidth: VersionSettingRow.controlWidthWide,
      control: CuSegment(
        options: [AppLocalizations.of(context).vsFollowGlobal, AppLocalizations.of(context).commonOff, AppLocalizations.of(context).commonOn],
        value: selected,
        onChanged: (index) {
          setState(() {
            _mindustry.useBetterGPU = switch (index) {
              0 => null,
              1 => false,
              _ => true,
            };
            config.save();
          });
        },
      ),
    );
  }

  /// Android JVM 后端渲染请求：跟随全局 / 自动 / GL3 / GL2
  Widget _buildBridgeRendererRow() {
    final l10n = AppLocalizations.of(context);
    final value = _bridgeGlModeOverride?.name ?? '';
    return _buildRow(
      title: l10n.vsBridgeRenderer,
      description: l10n.vsBridgeRendererDesc,
      controlWidth: 220,
      controlKind: 'select',
      stretchControl: true,
      control: CuSelect<String>(
        value: value,
        expanded: true,
        options: [
          CuSelectOption<String>(value: '', label: l10n.vsFollowGlobal),
          CuSelectOption<String>(value: BridgeGlMode.auto.name, label: l10n.bridgeGlModeAuto),
          CuSelectOption<String>(value: BridgeGlMode.gl3.name, label: 'GL3'),
          CuSelectOption<String>(value: BridgeGlMode.gl2.name, label: 'GL2'),
        ],
        onChanged: (selected) {
          setState(() {
            _bridgeGlModeOverride =
                selected.isEmpty ? null : BridgeGlMode.tryParse(selected);
          });
          unawaited(_saveBridgeParams());
        },
      ),
    );
  }

  /// Android JVM 后端 ANGLE 图形库：跟随全局 / 关闭 / 系统自带 / 已导入库
  Widget _buildBridgeAngleRow() {
    final l10n = AppLocalizations.of(context);
    final managedName = AngleLibrary.nameFromKey(_savedBridgeAnglePath);
    final hasLegacyCustom =
        _savedBridgeAnglePath.isNotEmpty && managedName == null;
    final selectedValue = hasLegacyCustom
        ? 'legacy_custom'
        : managedName != null
        ? AngleLibrary.managedKey(managedName)
        : _bridgeAngleOverride == null
        ? ''
        : (_bridgeAngleOverride! ? 'system' : 'off');
    final managedNames = <String>[
      for (final entry in _androidAngleEntries) entry.name,
      if (managedName != null &&
          !_androidAngleEntries.any((entry) => entry.name == managedName))
        managedName,
    ];
    return _buildRow(
      title: l10n.launchSettingBridgeAngleSourceTitle,
      description: l10n.vsBridgeAngleDesc,
      controlWidth: 300,
      controlKind: 'select',
      stretchControl: true,
      control: CuSelect<String>(
        value: selectedValue,
        expanded: true,
        options: [
          CuSelectOption<String>(value: '', label: l10n.vsFollowGlobal),
          CuSelectOption<String>(value: 'off', label: l10n.angleModeOff),
          CuSelectOption<String>(value: 'system', label: l10n.angleModeSystem),
          for (final name in managedNames)
            CuSelectOption<String>(
              value: AngleLibrary.managedKey(name),
              label: l10n.angleModeManaged(name),
            ),
          if (hasLegacyCustom)
            CuSelectOption<String>(
              value: 'legacy_custom',
              label: l10n.angleModeCustomPath,
            ),
        ],
        onChanged: (value) {
          if (value == 'legacy_custom') return;
          setState(() {
            if (value.isEmpty) {
              _bridgeAngleOverride = null;
              _savedBridgeAnglePath = '';
            } else if (value == 'off') {
              _bridgeAngleOverride = false;
              _savedBridgeAnglePath = '';
            } else if (value == 'system') {
              _bridgeAngleOverride = true;
              _savedBridgeAnglePath = '';
            } else {
              _bridgeAngleOverride = false;
              _savedBridgeAnglePath = value;
            }
          });
          unawaited(_saveBridgeParams());
        },
      ),
    );
  }

  /// Android JVM 后端禁用内置 JVM 调优参数（--no-jvm-args）：跟随全局 / 关闭 / 开启
  Widget _buildBridgeNoJvmArgsRow() {
    final l10n = AppLocalizations.of(context);
    final selected = _bridgeNoJvmArgsOverride == null
        ? 0
        : (_bridgeNoJvmArgsOverride! ? 2 : 1);
    return _buildRow(
      title: l10n.launchSettingBridgeNoJvmArgsTitle,
      description: l10n.vsBridgeNoJvmArgsDesc,
      controlWidth: VersionSettingRow.controlWidthWide,
      control: CuSegment(
        options: [l10n.vsFollowGlobal, l10n.commonOff, l10n.commonOn],
        value: selected,
        onChanged: (index) {
          setState(() {
            _bridgeNoJvmArgsOverride = switch (index) {
              0 => null,
              1 => false,
              _ => true,
            };
          });
          unawaited(_saveBridgeParams());
        },
      ),
    );
  }

  /// Android JVM 后端日志级别：跟随全局 / 标准 / 调试 (-d) / 详细 (--verbose)
  Widget _buildBridgeLogLevelRow() {
    final l10n = AppLocalizations.of(context);
    final value = _bridgeLogLevelOverride?.name ?? '';
    return _buildRow(
      title: l10n.launchSettingBridgeLogLevelTitle,
      description: l10n.vsBridgeLogLevelDesc,
      controlWidth: 220,
      controlKind: 'select',
      stretchControl: true,
      control: CuSelect<String>(
        value: value,
        expanded: true,
        options: [
          CuSelectOption<String>(value: '', label: l10n.vsFollowGlobal),
          CuSelectOption<String>(
            value: BridgeLogLevel.normal.name,
            label: l10n.bridgeLogLevelNormal,
          ),
          CuSelectOption<String>(
            value: BridgeLogLevel.debug.name,
            label: l10n.bridgeLogLevelDebug,
          ),
          CuSelectOption<String>(
            value: BridgeLogLevel.verbose.name,
            label: l10n.bridgeLogLevelVerbose,
          ),
        ],
        onChanged: (selected) {
          setState(() {
            _bridgeLogLevelOverride =
                selected.isEmpty ? null : BridgeLogLevel.tryParse(selected);
          });
          unawaited(_saveBridgeParams());
        },
      ),
    );
  }

  /// Android JVM 后端 logcat 日志：跟随全局 / 关闭 / 开启
  Widget _buildBridgeLogcatRow() {
    final l10n = AppLocalizations.of(context);
    final selected = _bridgeLogcatOverride == null
        ? 0
        : (_bridgeLogcatOverride! ? 2 : 1);
    return _buildRow(
      title: l10n.vsBridgeLogcat,
      description: l10n.vsBridgeLogcatDesc,
      controlWidth: VersionSettingRow.controlWidthWide,
      control: CuSegment(
        options: [l10n.vsFollowGlobal, l10n.commonOff, l10n.commonOn],
        value: selected,
        onChanged: (index) {
          setState(() {
            _bridgeLogcatOverride = switch (index) {
              0 => null,
              1 => false,
              _ => true,
            };
          });
          unawaited(_saveBridgeParams());
        },
      ),
    );
  }

  /// Android JVM 后端附加桥参数（展开在高级选项卡片内，不再折叠进弹窗）
  Widget _buildBridgeExtraArgsRow() {
    final l10n = AppLocalizations.of(context);
    return _buildRow(
      title: l10n.vsBridgeExtraArgs,
      description: l10n.vsBridgeExtraArgsDesc,
      stacked: true,
      control: CuTextField(
        controller: bridgeExtraArgsController,
        hint: l10n.vsBridgeExtraArgsHint,
        maxLines: 2,
        minLines: 2,
        onSubmitted: (_) => unawaited(_saveBridgeParams()),
      ),
    );
  }

  /// Android ART 后端调试日志（-d）：跟随全局 / 关闭 / 开启
  Widget _buildArtDebugRow() {
    final l10n = AppLocalizations.of(context);
    final selected = _artDebugOverride == null
        ? 0
        : (_artDebugOverride! ? 2 : 1);
    return _buildRow(
      title: l10n.vsArtDebugTitle,
      description: l10n.vsArtDebugDesc,
      controlWidth: VersionSettingRow.controlWidthWide,
      control: CuSegment(
        options: [l10n.vsFollowGlobal, l10n.commonOff, l10n.commonOn],
        value: selected,
        onChanged: (index) {
          setState(() {
            _artDebugOverride = switch (index) {
              0 => null,
              1 => false,
              _ => true,
            };
          });
          unawaited(_saveArtParams());
        },
      ),
    );
  }

  /// Android ART 后端运行缓存清理
  Widget _buildArtCacheRow() {
    final l10n = AppLocalizations.of(context);
    return _buildRow(
      title: l10n.vsArtCacheTitle,
      description: l10n.vsArtCacheDesc(formatBytes(_artCacheBytes)),
      controlMinWidth: 112,
      control: CuButton(
        kind: CuButtonKind.plain,
        size: CuButtonSize.compact,
        icon: CuIcons.trash,
        label: l10n.vsArtClearCacheBtn,
        enabled: _artCacheBytes > 0,
        onTap: _clearArtCache,
      ),
    );
  }

  /// JVM 参数：固定上下布局 + 多行；回车写回，不回车离开页面也会在 dispose 补存
  Widget _buildJvmRow() {
    return _buildRow(
      title: AppLocalizations.of(context).vsJvmArgsTitle,
      description: AppLocalizations.of(context).vsJvmArgsDesc,
      stacked: true,
      control: CuTextField(
        controller: jvmParameterController,
        hint: AppLocalizations.of(context).vsLeaveEmptyGlobal,
        maxLines: 3,
        minLines: 3,
        onSubmitted: (_) => _persistJvmParameter(),
      ),
    );
  }

  /// Copper 模组加载器原版模式（`--vanilla`）：仅当前实例独立开关
  Widget _buildLoaderVanillaModeRow() {
    final l10n = AppLocalizations.of(context);
    return KeyedSubtree(
      key: const ValueKey('vs_loader_vanilla_mode_row'),
      child: _buildRow(
        title: l10n.vsLoaderVanillaModeTitle,
        description: l10n.vsLoaderVanillaModeDesc,
        controlMinWidth: 52,
        control: CuSwitch(
          value: _mindustry.loaderVanillaMode == true,
          onChanged: (value) {
            setState(() {
              _mindustry.loaderVanillaMode = value;
              config.save();
            });
          },
        ),
      ),
    );
  }

  /// Copper Loader 参数（数据键 `loaderArgs`）
  ///
  /// 只有走 Copper 加载器的版本才有这一项；固定上下布局 + 多行
  Widget _buildLoaderArgsRow() {
    return _buildRow(
      title: AppLocalizations.of(context).vsLoaderArgsTitle,
      description: AppLocalizations.of(context).vsLoaderArgsDesc,
      stacked: true,
      control: CuTextField(
        controller: loaderArgsController,
        hint: AppLocalizations.of(context).vsLeaveEmptyDefault,
        maxLines: 3,
        minLines: 3,
        onSubmitted: (_) => _saveLoaderArgs(),
      ),
    );
  }

  static const String _advancedNoticeDismissedKey =
      'version_setting.advanced_notice_dismissed';

  bool get _advancedNoticeDismissed =>
      config.setting.customSetting[_advancedNoticeDismissedKey] == true;

  void _dismissAdvancedNotice() {
    setState(() {
      config.setting.customSetting[_advancedNoticeDismissedKey] = true;
    });
    unawaited(config.save());
  }

  /// Android 后端运行时卡片：显式展示当前后端类型（ART / JVM）与本体格式，支持一键切换运行时类型
  Widget _buildAndroidBackendRuntimeCard({required int order}) {
    final l10n = AppLocalizations.of(context);
    return VersionSettingCard(
      key: const ValueKey('vs_android_backend_runtime_card'),
      enterKey: 'setting-backend-runtime',
      order: order,
      animate: widget.animate,
      enterEpoch: widget.enterEpoch,
      title: l10n.vsBackendRuntimeCardTitle,
      subtitle: l10n.vsBackendRuntimeCardSub,
      trailing: _mindustry.isApk ? 'ART · APK' : 'JVM · JAR',
      children: [
        Row(
          spacing: AppSpacing.tight,
          children: [
            Flexible(
              child: Text(
                _mindustry.isApk
                    ? l10n.vsBodyFormatApkValue
                    : l10n.vsBodyFormatJarValue,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.of(context).itemPrimary,
                ),
              ),
            ),
            HelpLinkButton(
              anchor: _mindustry.isApk
                  ? HelpAnchor.artBackend
                  : HelpAnchor.jvmBackend,
              tooltip: _mindustry.isApk
                  ? l10n.backendTooltipArt
                  : l10n.backendTooltipJvm,
            ),
            const Spacer(),
            CuButton(
              kind: CuButtonKind.plain,
              size: CuButtonSize.compact,
              icon: CuIcons.swapHoriz,
              label: l10n.vsSwitchBackendRuntimeBtn,
              onTap: _convertBodyFormat,
            ),
          ],
        ),
      ],
    );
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
    _reloadBackendRuntimeState();
    setState(() {});
    widget.onVersionChanged?.call();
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
    _reloadBackendRuntimeState();
    setState(() {});
    widget.onVersionChanged?.call();
    showToast(
      context: context,
      text: l10n.vsConvertSuccessJarToast,
      icon: CuIcons.check,
      tone: CuNoticeTone.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';

    // Android ART（APK）：合并原本孤立的 1 行「启动」卡，收敛为 2 张卡
    if (_isAndroidWrapper) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildAndroidBackendRuntimeCard(order: 0),
          VersionSettingCard(
            enterKey: 'setting-art-backend',
            order: 1,
            animate: widget.animate,
            enterEpoch: widget.enterEpoch,
            title: isZh ? '常规与 ART 选项' : 'General & ART',
            subtitle: isZh
                ? '版本隔离、wrapper 版本与调试日志'
                : 'Isolation, wrapper version, and debug log',
            dividerAfter: const {0},
            children: [
              _buildIsolationRow(),
              _buildArtWrapperVersionRow(),
              _buildArtDebugRow(),
              _buildArtCacheRow(),
            ],
          ),
        ],
      );
    }

    final performanceRows = <Widget>[
      _buildMemoryModeRow(),
      SizedBox(
        child: CuExpand(
          expanded: autoMemory == false,
          child: _buildMemorySliderBlock(),
        ),
      ),
      _buildMemoryUsage(),
      if (_isAndroidBridge) ...[
        _buildBridgeRendererRow(),
        _buildBridgeAngleRow(),
      ] else
        _buildGpuRow(),
    ];

    // Android JVM（JAR）：把高频常规与低频高级拆清，高级与调试默认折叠
    if (_isAndroidBridge) {
      final startupChildren = <Widget>[
        _buildIsolationRow(),
        _buildJavaRow(),
        _buildBridgeVersionRow(),
        if (_mindustry.isViaLoader) ...[
          _buildCopperLoaderVersionRow(),
          _buildLoaderVanillaModeRow(),
        ],
      ];
      final advancedChildren = <Widget>[
        _buildBridgeNoJvmArgsRow(),
        _buildJvmRow(),
        if (_mindustry.isViaLoader) _buildLoaderArgsRow(),
        _buildBridgeLogLevelRow(),
        _buildBridgeLogcatRow(),
        _buildBridgeExtraArgsRow(),
        Wrap(
          spacing: AppSpacing.related,
          runSpacing: AppSpacing.tight,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _HelpQuickChip(
              label: isZh ? '渲染器' : 'Renderer',
              anchor: HelpAnchor.glRenderer,
            ),
            _HelpQuickChip(label: 'ANGLE', anchor: HelpAnchor.angle),
            _HelpQuickChip(
              label: isZh ? 'JVM 参数' : 'JVM args',
              anchor: HelpAnchor.jvmArgs,
            ),
            _HelpQuickChip(
              label: isZh ? '附加参数' : 'Extra args',
              anchor: HelpAnchor.extraArgs,
            ),
            _HelpQuickChip(
              label: isZh ? '日志' : 'Logging',
              anchor: HelpAnchor.logging,
            ),
          ],
        ),
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildAndroidBackendRuntimeCard(order: 0),
          VersionSettingCard(
            enterKey: 'setting-startup',
            order: 1,
            animate: widget.animate,
            enterEpoch: widget.enterEpoch,
            title: l10n.vsLaunchCardTitle,
            subtitle: isZh
                ? '版本隔离、JRE 与组件版本'
                : 'Isolation, JRE, and component versions',
            dividerAfter: const {0},
            children: startupChildren,
          ),
          VersionSettingCard(
            enterKey: 'setting-performance',
            order: 2,
            animate: widget.animate,
            enterEpoch: widget.enterEpoch,
            title: isZh ? '性能与渲染' : 'Performance & Rendering',
            subtitle: isZh
                ? '内存上限与图形渲染设置'
                : 'Memory limit and graphics rendering',
            dividerAfter: const {2},
            children: performanceRows,
          ),
          VersionSettingCard(
            enterKey: 'setting-advanced',
            order: 3,
            animate: widget.animate,
            enterEpoch: widget.enterEpoch,
            title: isZh ? '高级与调试' : 'Advanced & Debug',
            subtitle: isZh
                ? '日常无需改动，排查问题时展开'
                : 'Rarely needed; expand when troubleshooting',
            showDividers: false,
            children: [
              CuButton(
                kind: CuButtonKind.plain,
                icon: _advancedExpanded ? CuIcons.chevronUp : CuIcons.chevronDown,
                label: _advancedExpanded
                    ? (isZh ? '收起高级选项' : 'Hide advanced options')
                    : (isZh ? '展开高级选项' : 'Show advanced options'),
                expanded: true,
                onTap: () =>
                    setState(() => _advancedExpanded = !_advancedExpanded),
              ),
              CuExpand(
                expanded: _advancedExpanded,
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.related),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.related,
                    children: advancedChildren,
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    }

    // 桌面端：保持原有 3 卡结构不变
    final noticeVisible = !_advancedNoticeDismissed;
    final advancedChildren = <Widget>[
      if (noticeVisible)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.related),
          child: CuNotice(
            tone: CuNoticeTone.note,
            title: l10n.vsSafetyTipTitle,
            text: l10n.vsSafetyTipText,
            onClose: _dismissAdvancedNotice,
          ),
        ),
      _buildJvmRow(),
      if (_mindustry.isViaLoader) _buildLoaderArgsRow(),
    ];
    final firstDividerIndex = noticeVisible ? 1 : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VersionSettingCard(
          enterKey: 'setting-performance',
          order: 1,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: l10n.vsPerfCardTitle,
          subtitle: l10n.vsPerfCardSub,
          dividerAfter: const {2},
          children: performanceRows,
        ),
        Builder(
          builder: (context) {
            final startupChildren = <Widget>[
              _buildIsolationRow(),
              _buildJavaRow(),
              if (_mindustry.isViaLoader) ...[
                _buildCopperLoaderVersionRow(),
                _buildLoaderVanillaModeRow(),
              ],
            ];
            return VersionSettingCard(
              enterKey: 'setting-startup',
              order: 2,
              animate: widget.animate,
              enterEpoch: widget.enterEpoch,
              title: l10n.vsLaunchCardTitle,
              subtitle: l10n.vsLaunchCardSub,
              dividerAfter: {
                for (var i = 0; i < startupChildren.length - 1; i++) i,
              },
              children: startupChildren,
            );
          },
        ),
        VersionSettingCard(
          enterKey: 'setting-advanced',
          order: 3,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: l10n.vsAdvancedCardTitle,
          subtitle: l10n.vsAdvancedCardSub,
          dividerAfter: {
            for (
              var i = firstDividerIndex;
              i < advancedChildren.length - 1;
              i++
            )
              i,
          },
          children: advancedChildren,
        ),
      ],
    );
  }
}

class _HelpQuickChip extends StatelessWidget {
  const _HelpQuickChip({required this.label, required this.anchor});

  final String label;
  final HelpAnchor anchor;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.control),
      onTap: () => HelpNavigation.open(context, anchor),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.control),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            Icon(CuIcons.helpCircle, size: 13, color: colors.itemHint),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.itemSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _ConvertApkSource { library, installedApp, localFile }

enum _ConvertJarSource { library, download, localFile }
