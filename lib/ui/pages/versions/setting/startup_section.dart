part of 'version_setting_page.dart';

/// 启动设置：性能卡、启动选项与高级选项；桌面端与安卓端（ART / JVM 后端）平级展开各自选项

class _Setting extends StatefulWidget {
  const _Setting({this.animate = true, this.enterEpoch = 0, this.live = true});

  /// 卡片是否播入场动画（退场快照传 false）
  final bool animate;

  /// 换段代号：卡片错峰入场按它重播
  final int enterEpoch;

  /// 是否是真正在用的那一段：退场快照传 false，不读内存、不在 dispose 补存参数
  final bool live;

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

  /// Android ART 后端模式（.apk 走 android-wrapper）
  bool get _isAndroidWrapper =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      _mindustry.usesAndroidWrapper;

  /// Android JVM 后端模式（.jar 走 android-bridge）；测试可用 debugDefaultTargetPlatformOverride 覆盖
  bool get _isAndroidBridge =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      !_mindustry.usesAndroidWrapper;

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
  List<String> _localBridgeTags = const [];
  List<String> _androidJreVersions = const [];
  List<JreEntry> _androidJreEntries = const [];
  List<AngleEntry> _androidAngleEntries = const [];
  bool _bridgeAngleCustomPathMode = false;

  /// Android ART 后端：单版本调试日志、包装器版本覆盖与运行缓存大小
  bool? _artDebugOverride;
  String? _artWrapperTagOverride;
  List<String> _localAndroidWrapperTags = const [];
  int _artCacheBytes = 0;

  /// 本地已安装的 Copper 加载器列表
  List<File> _localLoaders = const [];

  Timer? _getMemoryTimer;
  void _getRam() async {
    final free = await SysInfo.getFreePhysicalMemory();
    freeMemory = Memory(bytes: free);
    final total = await SysInfo.getTotalPhysicalMemory();
    totalMemory = Memory(bytes: total);
    await _loadAutoModTotal();
    await _refreshAutoMemoryEstimate();
    // 页面可能在读内存期间就被换下（换段快照 / 直接关页）：别在 dispose 后再起周期定时器
    if (!mounted) return;
    setState(() {});
    _getMemoryTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      final free = await SysInfo.getFreePhysicalMemory();
      freeMemory = Memory(bytes: free);
      await _refreshAutoMemoryEstimate();
      if (mounted) setState(() {});
    });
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

  /// Android JVM 后端自定义 ANGLE 库目录输入框 controller
  late final TextEditingController bridgeAnglePathController;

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
    final anglePath = _bridgeAngleCustomPathMode
        ? bridgeAnglePathController.text.trim()
        : _savedBridgeAnglePath;
    _savedBridgeExtraArgs = extra;
    _savedBridgeAnglePath = anglePath;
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

  @override
  void initState() {
    super.initState();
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
      _bridgeAngleCustomPathMode =
          _savedBridgeAnglePath.isNotEmpty &&
          AngleLibrary.nameFromKey(_savedBridgeAnglePath) == null;
    } else if (_isAndroidWrapper) {
      final params = WrapperLaunchParams.loadFor(_mindustry, android: true);
      _artDebugOverride = params.debugOverride;
      _artWrapperTagOverride = params.wrapperTagOverride;
      _localAndroidWrapperTags = WrapperLibrary.localWrapperTags();
      _artCacheBytes = WrapperLauncher.cacheBytesFor(_mindustry);
    }
    bridgeExtraArgsController = TextEditingController(
      text: _savedBridgeExtraArgs,
    );
    bridgeAnglePathController = TextEditingController(
      text: _bridgeAngleCustomPathMode ? _savedBridgeAnglePath : '',
    );
    // 退场快照不读内存：只为淡出，不该再起定时器 / 异步读
    if (_mindustry.isViaLoader) {
      _localLoaders = LoaderLibrary.list();
    }
    if (widget.live && !_isAndroidWrapper) _getRam();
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
          (bridgeExtraArgsController.text.trim() != _savedBridgeExtraArgs ||
              (_bridgeAngleCustomPathMode &&
                  bridgeAnglePathController.text.trim() !=
                      _savedBridgeAnglePath))) {
        unawaited(_saveBridgeParams());
      }
    }
    jvmParameterController.dispose();
    loaderArgsController.dispose();
    bridgeExtraArgsController.dispose();
    bridgeAnglePathController.dispose();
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
      if (selectedVersion != null) selectedVersion,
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

  /// Copper 加载器版本覆盖（桌面端与 Android JVM 后端共用）：跟随全局 + 本地已装版本
  Widget _buildCopperLoaderVersionRow() {
    final l10n = AppLocalizations.of(context);
    final resolvedCurrent = _mindustry.resolvedLauncherPath;
    final options = <CuSelectOption<String>>[
      CuSelectOption<String>(value: '', label: l10n.vsFollowGlobal),
    ];
    final seenPaths = <String>{};
    for (final jar in _localLoaders) {
      final path = jar.path;
      seenPaths.add(path);
      final ver = LoaderLibrary.versionOf(jar) ?? p.basename(path);
      options.add(CuSelectOption<String>(value: path, label: 'Copper $ver'));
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
          CuSelectOption<String>(value: resolvedCurrent, label: 'Copper $ver'),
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
          setState(() {
            _mindustry.launcherPath = value.isEmpty
                ? null
                : LoaderLibrary.storedPathForRecord(value);
            config.save();
          });
        },
      ),
    );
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

  /// Android JVM 后端 ANGLE 图形库：跟随全局 / 关闭 / 系统自带 / 已导入库 / 自定义路径
  Widget _buildBridgeAngleRow() {
    final l10n = AppLocalizations.of(context);
    final managedName = AngleLibrary.nameFromKey(_savedBridgeAnglePath);
    final selectedValue = _bridgeAngleCustomPathMode
        ? 'custom'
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
          CuSelectOption<String>(
            value: 'custom',
            label: l10n.angleModeCustomPath,
          ),
        ],
        onChanged: (value) {
          setState(() {
            if (value.isEmpty) {
              _bridgeAngleCustomPathMode = false;
              _bridgeAngleOverride = null;
              _savedBridgeAnglePath = '';
            } else if (value == 'off') {
              _bridgeAngleCustomPathMode = false;
              _bridgeAngleOverride = false;
              _savedBridgeAnglePath = '';
            } else if (value == 'system') {
              _bridgeAngleCustomPathMode = false;
              _bridgeAngleOverride = true;
              _savedBridgeAnglePath = '';
            } else if (value == 'custom') {
              _bridgeAngleCustomPathMode = true;
              _bridgeAngleOverride = false;
              _savedBridgeAnglePath = bridgeAnglePathController.text.trim();
            } else {
              _bridgeAngleCustomPathMode = false;
              _bridgeAngleOverride = false;
              _savedBridgeAnglePath = value;
            }
          });
          unawaited(_saveBridgeParams());
        },
      ),
    );
  }

  /// Android JVM 后端自定义 ANGLE 库目录（--angle-path）
  Widget _buildBridgeAnglePathRow() {
    final l10n = AppLocalizations.of(context);
    return _buildRow(
      title: l10n.launchSettingBridgeAnglePathTitle,
      description: l10n.vsBridgeAnglePathDesc,
      stacked: true,
      control: CuTextField(
        controller: bridgeAnglePathController,
        hint: l10n.vsLeaveEmptyGlobal,
        maxLines: 1,
        onSubmitted: (_) => unawaited(_saveBridgeParams()),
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_isAndroidWrapper) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VersionSettingCard(
            enterKey: 'setting-startup',
            order: 1,
            animate: widget.animate,
            enterEpoch: widget.enterEpoch,
            title: l10n.vsLaunchCardTitle,
            subtitle: l10n.vsLaunchCardSub,
            children: [_buildIsolationRow()],
          ),
          VersionSettingCard(
            enterKey: 'setting-art-backend',
            order: 2,
            animate: widget.animate,
            enterEpoch: widget.enterEpoch,
            title: l10n.vsArtCardTitle,
            subtitle: l10n.vsArtCardSub,
            titleHelpTooltip: l10n.backendTooltipArt,
            dividerAfter: const {0, 1},
            children: [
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
      // 只在「自定义」时展开滑条区域；收起后完全不占位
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
        if (_bridgeAngleCustomPathMode) _buildBridgeAnglePathRow(),
      ] else
        _buildGpuRow(),
    ];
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
      if (_isAndroidBridge) _buildBridgeNoJvmArgsRow(),
      _buildJvmRow(),
      if (_mindustry.isViaLoader) _buildLoaderArgsRow(),
      if (_isAndroidBridge) _buildBridgeLogLevelRow(),
      if (_isAndroidBridge) _buildBridgeLogcatRow(),
      if (_isAndroidBridge) _buildBridgeExtraArgsRow(),
    ];
    final firstDividerIndex = noticeVisible ? 1 : 0;
    final jarTopNotice = _isAndroidBridge
        ? Padding(
            padding: const EdgeInsets.only(
              bottom: VersionSettingCard.cardSpacing,
            ),
            child: CuNotice(
              key: const ValueKey('vs_android_jar_notice'),
              tone: CuNoticeTone.info,
              title: l10n.vsAndroidJarNoticeTitle,
              text: l10n.vsAndroidJarNoticeText,
            ),
          )
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (jarTopNotice != null)
          widget.animate
              ? StageItem(
                  key: ValueKey(
                    'version-setting-card-android-jar-notice-${widget.enterEpoch}',
                  ),
                  slot: 0,
                  transitionBuilder: StageTransitions.depthSlide(
                    enterBegin: 0.98,
                    exitEnd: 0.985,
                  ),
                  child: jarTopNotice,
                )
              : jarTopNotice,
        VersionSettingCard(
          enterKey: 'setting-performance',
          order: 1,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: l10n.vsPerfCardTitle,
          subtitle: l10n.vsPerfCardSub,
          // 内存一组（0..2），与下方渲染/显卡区以单条分割线隔开
          dividerAfter: const {2},
          children: performanceRows,
        ),
        VersionSettingCard(
          enterKey: 'setting-startup',
          order: 2,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: l10n.vsLaunchCardTitle,
          subtitle: l10n.vsLaunchCardSub,
          titleHelpTooltip: _isAndroidBridge ? l10n.backendTooltipJvm : null,
          dividerAfter: {
            0,
            if (_isAndroidBridge) 1,
            if (_mindustry.isViaLoader) (_isAndroidBridge ? 2 : 1),
          },
          children: [
            _buildIsolationRow(),
            _buildJavaRow(),
            if (_isAndroidBridge) _buildBridgeVersionRow(),
            if (_mindustry.isViaLoader) _buildCopperLoaderVersionRow(),
          ],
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
