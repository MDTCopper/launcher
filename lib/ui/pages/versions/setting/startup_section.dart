part of 'version_setting_page.dart';

/// 启动设置：性能卡、启动选项与高级选项；含安卓桥参数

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

  /// Android ART 直跑模式（.apk 走 android-wrapper）
  bool get _isAndroidWrapper =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      _mindustry.usesAndroidWrapper;

  /// 安卓桥入口只在 Android + 非 APK 语义下出现；测试可用 debugDefaultTargetPlatformOverride 覆盖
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

  @override
  void initState() {
    super.initState();
    // 退场快照不读内存：只为淡出，不该再起定时器 / 异步读
    if (widget.live) _getRam();
  }

  @override
  void dispose() {
    _getMemoryTimer?.cancel();
    // 填了没回车就离开页面：JVM / 加载器参数都按「与配置不同才补存」处理；
    // 退场快照不留存（它的输入框是旧快照，回写会覆盖用户刚输入的值）
    if (widget.live) {
      _persistJvmParameter();
      if (loaderArgsController.text.trim() != (_mindustry.loaderArgs ?? '')) {
        _saveLoaderArgs();
      }
    }
    jvmParameterController.dispose();
    loaderArgsController.dispose();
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

  /// 游戏 Java：动态运行时列表用下拉，固定枚举才用分段
  Widget _buildJavaRow() {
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
      // Java 路径第二行需要更多实际空间：宽屏（>=1200）加宽到 520，
      // 标准 / 窄屏仍是 300；只有这一行传，其它行不受影响
      wideControlWidth: 520,
      // 自定义组合控件：显式声明类别与「可拉伸」，窄屏仍按可拉伸控件上下布局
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

  /// 内存占用与分配：一条轨道（复用组件 [MemoryUsageBar]，段色按主题色明度递减），不再画第二条「系统已用」轨
  Widget _buildMemoryUsage() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    // 单版本 autoMemory 为 null 时跟全局启动设置
    final effectiveAuto = autoMemory ?? launchOptions.autoMemory;
    // 分配值：自动时用实时估算，手动时用配置值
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

  /// 高性能显卡：跟随全局 / 关闭 / 开启，三态互斥用分项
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

  /// 打开安卓桥参数二级页
  Future<void> _openBridgeParams() async {
    final params = _BridgeParams.loadFor(_mindustry);
    final saved = await CuDialog.showPanel<bool>(
      context,
      title: AppLocalizations.of(context).vsBridgeArgsTitle,
      icon: CuIcons.tune,
      message: AppLocalizations.of(context).vsBridgeArgsDialogMsg,
      maxWidth: 480,
      builder: (_) => _BridgeParamsBody(params: params),
      actions: [
        CuDialogAction<bool>(label: AppLocalizations.of(context).commonCancel, value: false),
        CuDialogAction<bool>(
          label: AppLocalizations.of(context).commonSave,
          icon: CuIcons.check,
          style: CuDialogActionStyle.primary,
          value: true,
        ),
      ],
    );
    if (saved == true) {
      params.extraArgs = params.extraArgs.trim();
      try {
        await params.saveFor(_mindustry);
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
  }

  /// 安卓桥参数入口：只在 Android 语义下出现，整行点击进二级参数面板
  Widget _buildAndroidBridgeRow() {
    return CuEntryTile(
      icon: CuIcons.tune,
      title: AppLocalizations.of(context).vsBridgeArgsTitle,
      subtitle: AppLocalizations.of(context).vsBridgeArgsDesc,
      onTap: _openBridgeParams,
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
        ],
      );
    }

    final performanceRows = <Widget>[
      _buildMemoryModeRow(),
      // 只在「自定义」时展开滑条区域；收起后完全不占位
      SizedBox(
        // 单独一层量高度：展开中是过渡高度，收起后是 0
        child: CuExpand(
          expanded: autoMemory == false,
          child: _buildMemorySliderBlock(),
        ),
      ),
      _buildMemoryUsage(),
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
      _buildJvmRow(),
      if (_mindustry.isViaLoader) _buildLoaderArgsRow(),
      if (_isAndroidBridge) _buildAndroidBridgeRow(),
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
          // 内存一组、显卡单独一组
          dividerAfter: {performanceRows.length - 2},
          children: performanceRows,
        ),
        VersionSettingCard(
          enterKey: 'setting-startup',
          order: 2,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: l10n.vsLaunchCardTitle,
          subtitle: l10n.vsLaunchCardSub,
          dividerAfter: const {0},
          children: [_buildIsolationRow(), _buildJavaRow()],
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

/// 安卓桥的启动参数（二级页编辑、按版本存文件）
///
/// 落点：`<版本 fold>/bridge/launch-params.json`。桥参数目前只给用户编辑与留档，
/// 启动器侧真正消费它需要桥线接一下
class _BridgeParams {
  _BridgeParams({this.gl3 = true, this.logcat = true, this.extraArgs = ''});

  bool gl3;
  bool logcat;
  String extraArgs;

  static String filePathFor(Mindustry version) =>
      p.join(BridgeLauncher.bridgeDirPathFor(version), 'launch-params.json');

  static _BridgeParams loadFor(Mindustry version) {
    try {
      final file = File(filePathFor(version));
      if (!file.existsSync()) return _BridgeParams();
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map) return _BridgeParams();
      return _BridgeParams(
        gl3: decoded['gl3'] is bool ? decoded['gl3'] as bool : true,
        logcat: decoded['logcat'] is bool ? decoded['logcat'] as bool : true,
        extraArgs: decoded['extraArgs'] is String
            ? decoded['extraArgs'] as String
            : '',
      );
    } catch (_) {
      return _BridgeParams();
    }
  }

  Future<void> saveFor(Mindustry version) async {
    final file = File(filePathFor(version));
    await file.parent.create(recursive: true);
    await file.writeAsString(
      jsonEncode({'gl3': gl3, 'logcat': logcat, 'extraArgs': extraArgs}),
    );
  }
}

/// 安卓桥参数二级页内容：渲染后端 / logcat / 附加参数
class _BridgeParamsBody extends StatefulWidget {
  const _BridgeParamsBody({required this.params});

  final _BridgeParams params;

  @override
  State<_BridgeParamsBody> createState() => _BridgeParamsBodyState();
}

class _BridgeParamsBodyState extends State<_BridgeParamsBody> {
  late final TextEditingController _extraController = TextEditingController(
    text: widget.params.extraArgs,
  );

  @override
  void initState() {
    super.initState();
    _extraController.addListener(
      () => widget.params.extraArgs = _extraController.text,
    );
  }

  @override
  void dispose() {
    _extraController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.section,
        children: [
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(
                child: Text(
                  AppLocalizations.of(context).vsBridgeRenderer,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.itemPrimary,
                  ),
                ),
              ),
              SizedBox(
                width: 160,
                child: CuSegment(
                  options: const ['GL3', 'GL2'],
                  value: widget.params.gl3 ? 0 : 1,
                  onChanged: (index) =>
                      setState(() => widget.params.gl3 = index == 0),
                ),
              ),
            ],
          ),
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(
                child: Text(
                  AppLocalizations.of(context).vsBridgeLogcat,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.itemPrimary,
                  ),
                ),
              ),
              CuSwitch(
                value: widget.params.logcat,
                onChanged: (value) =>
                    setState(() => widget.params.logcat = value),
              ),
            ],
          ),
          CuTextField(
            controller: _extraController,
            label: AppLocalizations.of(context).vsBridgeExtraArgs,
            hint: AppLocalizations.of(context).vsBridgeExtraArgsHint,
            maxLines: 3,
            minLines: 3,
          ),
        ],
      ),
    );
  }
}
