part of '../version_setting.dart';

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
    //比较用解析后的路径：记录里可能是相对、也可能是老的绝对路径
    final javaPath = java == null ? null : AppPaths.resolveStoredPath(java);
    final exist = javas.any((it) => it.resolvedPath == javaPath);
    if (exist) {
      return java;
    } else {
      _mindustry.java = null;
      return null;
    }
  }

  List<JavaInfo> get javas => javaOptions.javas;

  Memory get memory {
    if (autoMemory == null) return launchOptions.memory;
    return _mindustry.memory ??= launchOptions.memory;
  }

  bool? get autoMemory => _mindustry.autoMemory;

  bool? get useBetterGPU => _mindustry.useBetterGPU;

  String? get jvmParameter => _mindustry.jvmParameter;

  /// 安卓桥入口只在 Android 语义下出现；测试可用 debugDefaultTargetPlatformOverride 覆盖
  bool get _isAndroidBridge =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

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
    // 内存滑条拖动后的 1s 防抖保存：离开页面时清掉定时器并立刻补一次落盘，
    // 否则切页/关窗前的最后一次拖动会丢（也会给测试留下 pending timer）
    if (saveTimer != null) {
      saveTimer!.cancel();
      saveTimer = null;
      if (widget.live) unawaited(config.save());
    }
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
        title: '游戏存档隔离',
        description: 'Steam 版的存档位置由 Steam 管理，不能在启动器里改',
        control: _buildReadOnlyText('由 Steam 管理（固定）'),
        controlMinWidth: 140,
      );
    }
    return _buildRow(
      title: '游戏存档隔离',
      description: '给这个版本单独放存档 / 模组 / 地图，和别的版本互不影响',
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
        title: '游戏 Java',
        description: 'Steam 版原版固定用 Steam 自带的 Java，不能改',
        control: _buildReadOnlyText('Steam 自带（固定）'),
        controlMinWidth: 140,
      );
    }

    final sorted = javas.toList()
      ..sort((a, b) {
        if (a.version == null || b.version == null) return 0;
        return (b.version ?? 0) - (a.version ?? 0);
      });
    final choices = <_JavaChoice>[
      const _JavaChoice.followSystem(),
      for (final java in sorted)
        if (java.isValid) _JavaChoice.of(java),
    ];

    return _buildRow(
      title: '游戏 Java',
      description: _mindustry.steam
          ? SteamVersion.loaderNeedsFullJdk
          : '选这个版本启动游戏用的 Java 运行时；默认跟随系统已安装的 Java',
      controlWidth: 300,
      // Java 路径第二行需要更多实际空间：宽屏（>=1200）加宽到 520，
      // 标准 / 窄屏仍是 300；只有这一行传，其它行不受影响
      wideControlWidth: 520,
      // 自定义组合控件：显式声明类别与「可拉伸」，窄屏仍按可拉伸控件上下布局
      controlKind: 'select',
      stretchControl: true,
      control: _JavaSelectField(
        key: const ValueKey('version-setting-java-select'),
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
      title: '内存分配',
      description: '跟随全局用启动器设置里的内存；自动分配按可用内存和已启用模组体积估算',
      controlWidth: VersionSettingRow.controlWidthWide,
      control: CuSegment(
        options: const ['跟随全局', '自动分配', '自定义'],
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

  Timer? saveTimer;

  /// 自定义内存上限：M3 竖杠风格滑条（组件 [CuMemorySlider]）
  Widget _buildMemorySliderBlock() {
    final divisions = _memoryDivisions();
    final memoryRank = memoryRankList.indexWhere(
      (element) => element >= memory.inGB,
    );
    final memoryValue = (memoryRank / divisions).clamp(0.0, 1.0);
    final selectedRank = (memoryValue * divisions).round().clamp(0, divisions);
    final selectedGB = memoryRankList[selectedRank.clamp(
      0,
      memoryRankList.length - 1,
    )];
    final valueLabel = selectedGB % 1 == 0
        ? '${selectedGB.toStringAsFixed(0)} GB'
        : '${selectedGB.toStringAsFixed(1)} GB';

    return Padding(
      key: const ValueKey('version-setting-memory-slider'),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
      child: CuMemorySlider(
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
            saveTimer?.cancel();
            saveTimer = Timer(const Duration(seconds: 1), () {
              config.save();
            });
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

  /// 内存占用与分配：一条轨道（复用组件 [CuMemoryUsage]），不再画第二条「系统已用」轨
  Widget _buildMemoryUsage() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    // 单版本 autoMemory 为 null 时跟全局（默认 true）
    final effectiveAuto = autoMemory ?? true;
    // 分配值：自动时用实时估算，手动时用配置值
    final displayedMemory = effectiveAuto ? _autoMemoryEstimate : memory;
    final overLimit = displayedMemory > freeMemory;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.tight,
        children: [
          CuMemoryUsage(
            key: const ValueKey('version-setting-memory-usage'),
            totalGB: totalMemory.inGB,
            usedGB: (totalMemory - freeMemory).inGB,
            allocatedGB: displayedMemory.inGB,
          ),
          if (overLimit)
            Text(
              '当前可用内存仅 ${_formatRam(freeMemory.inGB)} GB',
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
      title: '使用高性能显卡',
      description: '让系统用独立显卡跑游戏；跟随全局沿用启动器里的选择',
      controlWidth: VersionSettingRow.controlWidthWide,
      control: CuSegment(
        options: const ['跟随全局', '关闭', '开启'],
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
      title: 'JVM 参数',
      description: '额外传给 Java 虚拟机的启动参数；空着就是默认',
      stacked: true,
      control: CuTextField(
        key: const ValueKey('version-setting-jvm-parameter'),
        controller: jvmParameterController,
        hint: '-Xmx2G 这类参数',
        maxLines: 3,
        minLines: 3,
        onSubmitted: (_) => _persistJvmParameter(),
      ),
    );
  }

  /// Copper Loader 参数：就是原来的「加载器参数」（数据键 `loaderArgs` 不变）
  ///
  /// 只有走 Copper 加载器的版本才有这一项；固定上下布局 + 多行
  Widget _buildLoaderArgsRow() {
    return _buildRow(
      title: 'Copper Loader 参数',
      description: '传给 Copper Loader 的额外参数；桌面与安卓桥都会透传',
      stacked: true,
      control: CuTextField(
        key: const ValueKey('version-setting-loader-args'),
        controller: loaderArgsController,
        hint: '额外参数',
        maxLines: 3,
        minLines: 3,
        onSubmitted: (_) => _saveLoaderArgs(),
      ),
    );
  }

  /// 打开安卓桥参数二级页（对话框系统由其它线统一维护，这里只做一个编辑页）
  void _openBridgeParams() {
    showAnimatedDialog<void>(
      context: context,
      pageBuilder: (_, _, _) => Center(
        child: Material(
          color: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520, maxHeight: 600),
            child: _BridgeParamsDialog(version: _mindustry),
          ),
        ),
      ),
    );
  }

  /// 安卓桥参数入口：只在 Android 语义下出现，点开是二级页（对话框）
  Widget _buildAndroidBridgeRow() {
    return _buildRow(
      title: '安卓桥参数',
      description: '仅 Android：桥的渲染后端、logcat 与附加参数',
      controlMinWidth: 110,
      control: CuButton(
        kind: CuButtonKind.plain,
        label: '打开',
        icon: Icons.open_in_new_rounded,
        onTap: _openBridgeParams,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final performanceRows = <Widget>[
      _buildMemoryModeRow(),
      // 只在「自定义」时展开滑条区域；收起后完全不占位
      SizedBox(
        // 单独一层量高度：展开中是过渡高度，收起后是 0
        key: const ValueKey('version-setting-memory-expand-size'),
        child: CuExpand(
          key: const ValueKey('version-setting-memory-expand'),
          expanded: autoMemory == false,
          child: _buildMemorySliderBlock(),
        ),
      ),
      _buildMemoryUsage(),
      _buildGpuRow(),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VersionSettingCard(
          enterKey: 'setting-performance',
          order: 1,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '性能',
          subtitle: '启动时申请多少内存、用哪块显卡，是最高频的两个选择',
          // 内存一组、显卡单独一组
          dividerAfter: {performanceRows.length - 2},
          children: performanceRows,
        ),
        VersionSettingCard(
          enterKey: 'setting-startup',
          order: 2,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '启动选项',
          subtitle: '存档隔离与 Java 运行时；只影响这个版本',
          children: [_buildIsolationRow(), _buildJavaRow()],
        ),
        VersionSettingCard(
          enterKey: 'setting-advanced',
          order: 3,
          animate: widget.animate,
          enterEpoch: widget.enterEpoch,
          title: '高级选项',
          subtitle: '参数类输入集中在这里：JVM、Copper Loader 与安卓桥',
          children: [
            _buildJvmRow(),
            if (_mindustry.isViaLoader) _buildLoaderArgsRow(),
            if (_isAndroidBridge) _buildAndroidBridgeRow(),
          ],
        ),
      ],
    );
  }
}

/// 安卓桥的启动参数（二级页编辑、按版本存文件）
///
/// 落点：`<版本 fold>/bridge/launch-params.json`。桥参数目前只给用户编辑与留档，
/// 启动器侧真正消费它需要桥线接一下（不在本页文件范围，见回信遗留）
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

/// 安卓桥参数二级页：渲染后端 / logcat / 附加参数
class _BridgeParamsDialog extends StatefulWidget {
  const _BridgeParamsDialog({required this.version});

  final Mindustry version;

  @override
  State<StatefulWidget> createState() => _BridgeParamsDialogState();
}

class _BridgeParamsDialogState extends State<_BridgeParamsDialog> {
  late final _BridgeParams _params = _BridgeParams.loadFor(widget.version);
  late final TextEditingController _extraController = TextEditingController(
    text: _params.extraArgs,
  );

  @override
  void dispose() {
    _extraController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    _params.extraArgs = _extraController.text.trim();
    await _params.saveFor(widget.version);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Container(
      key: const ValueKey('android-bridge-params-dialog'),
      padding: const EdgeInsets.all(AppSpacing.block),
      decoration: BoxDecoration(
        color: colors.cardBackground,
        borderRadius: AppRadius.panelShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.shadow,
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.section,
        children: [
          Text(
            '安卓桥参数',
            style: textTheme.titleMedium?.copyWith(
              color: colors.itemPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            '只有 Android 启动走桥时生效；参数按版本保存在桥目录里',
            style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
          ),
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(
                child: Text(
                  '渲染后端',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.itemPrimary,
                  ),
                ),
              ),
              SizedBox(
                width: 160,
                child: CuSegment(
                  options: const ['GL3', 'GL2'],
                  value: _params.gl3 ? 0 : 1,
                  onChanged: (index) =>
                      setState(() => _params.gl3 = index == 0),
                ),
              ),
            ],
          ),
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(
                child: Text(
                  'logcat 日志',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.itemPrimary,
                  ),
                ),
              ),
              CuSwitch(
                value: _params.logcat,
                onChanged: (value) => setState(() => _params.logcat = value),
              ),
            ],
          ),
          CuTextField(
            key: const ValueKey('android-bridge-extra-args'),
            controller: _extraController,
            label: '附加参数',
            hint: '空格分隔的额外桥参数',
            maxLines: 3,
            minLines: 3,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: AppSpacing.related,
            children: [
              CuButton(
                kind: CuButtonKind.quiet,
                label: '取消',
                onTap: () => Navigator.of(context).pop(),
              ),
              CuButton(label: '保存', icon: Icons.check, onTap: _save),
            ],
          ),
        ],
      ),
    );
  }
}
