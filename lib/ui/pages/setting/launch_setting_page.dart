import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/domain/bridge_installer.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_expand.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/selection/adaptive_select.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_slider.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/dropdown_layer.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/version/memory_usage.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/dialog/java_download_dialog.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/auto_memory.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/format/ram_rank_list.dart';
import 'package:copper_launcher/util/io/java/java_compat.dart';
import 'package:copper_launcher/util/io/java/java_finder.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:copper_launcher/util/system_info.dart';
import 'package:flutter/foundation.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

import 'mobile_runtime_page.dart';

/// 启动项设置页
///
/// 版面按「多分组设置页」：启动选项（隔离 / 窗口 / Java）、游戏内存、高级选项、
/// 版本专属设置各一张卡；内存的自动开关与滑条、占用条属于同一联动组，组内不放分割线
class LaunchSettingPage extends StatefulWidget {
  const LaunchSettingPage({super.key});

  /// 测试探针：页面创建次数与内存读取次数（窗口换档不应增长）
  @visibleForTesting
  static int debugInitCount = 0;

  @visibleForTesting
  static int debugRamReadCount = 0;

  @visibleForTesting
  static void resetTestingHooks() {
    debugInitCount = 0;
    debugRamReadCount = 0;
  }

  @override
  State<StatefulWidget> createState() => _LaunchSettingPageState();
}

class _LaunchSettingPageState extends State<LaunchSettingPage> {
  /// 分项内切换代号：本页没有段内切换，恒为 0；显式传给卡片，
  /// 让「换段重播、窗口换档不重播」的语义与模板一致
  final int _enterEpoch = 0;

  LaunchOptions get launchOptions => config.setting.launchOptions;

  Set<VersionIsolation> get versionIsolationSet =>
      launchOptions.versionIsolationSet;

  GameWindowSizeSet get gameWindowSizeSet => launchOptions.gameWindowSizeSet;

  WindowSize get customWindowSize => launchOptions.customWindowSize;

  JavaOptions get javaOptions => launchOptions.javaOptions;

  String get javaSelect => javaOptions.selectedJava;

  List<JavaInfo> get javas => javaOptions.javas;

  Memory get memory => launchOptions.memory;

  bool get autoMemory => launchOptions.autoMemory;

  bool get useGoodGPU => launchOptions.javaOptions.useBetterGPU;

  bool get autoWakeSteam => launchOptions.autoWakeSteam;

  /// 配置里有没有 Steam 版：没有就不显示「自动唤醒 Steam」（用不上）
  bool get hasSteamVersion => config.versionOptions.versionFolds.any(
    (fold) => fold.versions.any((version) => version.steam),
  );

  late final TextEditingController widthController;
  late final TextEditingController heightController;

  /// JVM 参数输入框：进入页面时以当前配置为初值
  late final TextEditingController jvmParameterController =
      TextEditingController(text: javaOptions.jvmParameter);

  static Memory freeMemory = Memory(gb: 12);
  static Memory totalMemory = Memory(gb: 16);

  /// 自动分配内存：选中版本 mod 体积之和（缓存，避免每 5 秒重扫目录）
  int _autoModTotalBytes = 0;

  /// 自动分配内存：当前估算出的分配值（随可用内存刷新）
  Memory _autoMemoryEstimate = const Memory(gb: 1);

  Timer? _getMemoryTimer;
  Future<BridgeRuntimeStatus>? _mobileRuntimeFuture;

  void _getRam() async {
    LaunchSettingPage.debugRamReadCount++;
    final snapshot = await SysInfo.getMemorySnapshot();
    if (!mounted) return;
    totalMemory = Memory(bytes: snapshot.totalBytes);
    freeMemory = Memory(bytes: snapshot.freeBytes);
    _autoMemoryEstimate = AutoMemory.estimate(
      availableBytes: snapshot.usableBytes,
      enabledModTotalBytes: _autoModTotalBytes,
    );
    setState(() {});

    // 模组体积扫描放后台更新，不阻塞首帧与切页动画
    unawaited(() async {
      await _loadAutoModTotal();
      if (!mounted) return;
      _autoMemoryEstimate = AutoMemory.estimate(
        availableBytes: snapshot.usableBytes,
        enabledModTotalBytes: _autoModTotalBytes,
      );
      setState(() {});
    }());

    // 上面的读取有多次 await：页面先退了就不要再建定时器
    _getMemoryTimer?.cancel();
    _getMemoryTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      final next = await SysInfo.getMemorySnapshot();
      if (!mounted) return;
      totalMemory = Memory(bytes: next.totalBytes);
      freeMemory = Memory(bytes: next.freeBytes);
      _autoMemoryEstimate = AutoMemory.estimate(
        availableBytes: next.usableBytes,
        enabledModTotalBytes: _autoModTotalBytes,
      );
      setState(() {});
    });
  }

  /// 加载选中版本的启用 mod 体积之和（自动分配的 mod 依据）
  Future<void> _loadAutoModTotal() async {
    final version = config.versionOptions.selectedVersion;
    _autoModTotalBytes = version == null
        ? 0
        : await sumEnabledModSizesIn(
            version.modsPaths,
            settingsPath: version.settingPath,
          );
  }

  String _formatRam(double ram) {
    return (ram).toStringAsFixed(1);
  }

  /// JVM 参数写回配置：内容没变就不写；回车与离开页面（dispose）共用这一份
  void _persistJvmParameter() {
    final text = jvmParameterController.text;
    if (javaOptions.jvmParameter == text) return;
    javaOptions.jvmParameter = text;
    config.save();
  }

  void _routeToVersionSetting() {
    Navigator.pushNamed(
      context,
      '/version_setting',
      arguments: {'version': config.versionOptions.selectedVersion},
    );
  }

  bool get _customWindowDirty {
    final width = int.tryParse(widthController.text) ?? 0;
    final height = int.tryParse(heightController.text) ?? 0;
    final size = customWindowSize;
    return width != size.width || height != size.height;
  }

  /// 保存自定义窗口大小：过小不生效，保持原值
  void _saveCustomWindowSize() {
    final width = int.tryParse(widthController.text) ?? 0;
    final height = int.tryParse(heightController.text) ?? 0;
    if (width <= 320 || height <= 160) {
      showToast(
        context: context,
        text: AppLocalizations.of(context).launchSettingWindowTooSmall,
        icon: CuIcons.warning,
        tone: CuNoticeTone.warning,
      );
      return;
    }
    setState(() {
      launchOptions.customWindowSize = WindowSize(width, height);
      config.save();
    });
  }

  /// 放弃修改：输入框回到已保存的窗口大小
  void _resetCustomWindowInputs() {
    final size = customWindowSize;
    setState(() {
      widthController.text = size.width.toString();
      heightController.text = size.height.toString();
    });
  }

  bool searching = false;

  ///打开下载 Java 对话框，默认选中当前版本推荐的 Java 主版本
  void _downloadJava() {
    final version = config.versionOptions.selectedVersion;
    final recommended = version == null
        ? null
        : JavaCompat.recommendedFor(
            version.versionNumber ?? version.releaseInt,
          );
    showJavaDownloadDialog(context, recommendedVersion: recommended);
  }

  void _searchJava() async {
    if (searching) return;
    searching = true;

    showToast(
      context: context,
      text: AppLocalizations.of(context).launchSettingSearchingJava,
      icon: CuIcons.search,
      tone: CuNoticeTone.info,
    );

    try {
      final Set<JavaInfo> list = {};
      final javas = await JavaFinder.getJavaInstallationsInfo(deepScan: true);
      //测试原有的java是否可用,重复版本会被覆盖
      list.addAll(javaOptions.javas);
      list.addAll(javas);

      javaOptions.javas = list.toList();
      config.save();

      if (list.isEmpty) {
        showFeedbackNotice(
          context: mounted ? context : null,
          title: AppL10n.current.launchSettingSearchJavaTitle,
          content: AppL10n.current.launchSettingSearchJavaEmpty,
          tone: CuNoticeTone.warning,
        );
      } else if (mounted) {
        showToast(
          context: context,
          text: AppLocalizations.of(context).launchSettingSearchJavaFound(list.length),
          icon: CuIcons.check,
          tone: CuNoticeTone.success,
        );
      }
    } finally {
      searching = false;
      if (mounted) setState(() {});
    }
  }

  void _addJava() async {
    final javaPath = await PathSelector.selectFile();
    if (javaPath == null) return;
    final version = await JavaFinder.getJavaVersion(javaPath);
    if (version == null) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: AppL10n.current.launchSettingAddJavaFailTitle,
        content: AppL10n.current.launchSettingAddJavaNotJava,
        tone: CuNoticeTone.danger,
      );
      return;
    } else {
      final storedPath = AppPaths.toStoredPath(javaPath);
      javaOptions.javas.removeWhere((j) => j.path == storedPath);
      javaOptions.javas.add(
        //手选的 JDK 通常在数据根外（原样绝对）；若恰好点在数据根里就记相对
        JavaInfo(path: storedPath, version: version),
      );
      await config.save();
      if (mounted) {
        showToast(
          context: context,
          text: AppLocalizations.of(context).launchSettingAddJavaSuccess('$version'),
          icon: CuIcons.check,
          tone: CuNoticeTone.success,
        );
        setState(() {});
      }
    }
  }

  @override
  void initState() {
    super.initState();
    LaunchSettingPage.debugInitCount++;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _getRam();
    });
    if (Platform.isAndroid) {
      _mobileRuntimeFuture = BridgeInstaller.readRuntimeStatus();
    }
    final size = launchOptions.customWindowSize;
    widthController = TextEditingController(text: '${size.width}')
      ..addListener(() => setState(() {}));
    heightController = TextEditingController(text: '${size.height}')
      ..addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    // _getRam 可能还没走到建定时器那一步，可空调用
    _getMemoryTimer?.cancel();
    // 填了没回车就离开页面：与配置不同才补存
    _persistJvmParameter();
    widthController.dispose();
    heightController.dispose();
    jvmParameterController.dispose();
    super.dispose();
  }

  // ── 数据处理 ──

  /// 内存档位数：内存档位表里不超过物理内存的一档
  int _memoryDivisions() {
    final limit =
        memoryRankList.indexWhere((element) => element >= totalMemory.inGB) - 1;
    if (limit < 0) return memoryRankList.length - 1;
    return limit.clamp(1, memoryRankList.length - 1);
  }

  /// 当前分配值（自动时用实时估算，手动时用配置值）
  Memory get _displayedMemory => autoMemory ? _autoMemoryEstimate : memory;

  /// Java 下拉里当前选中项对应的 Java；auto 时返回 null
  JavaInfo? get _selectedJavaInfo {
    for (final java in javas) {
      if (java.path == javaSelect) return java;
    }
    return null;
  }

  // ── 构建 ──

  /// 设置行：标题 + 最多两行说明 + 右侧控件；窄布局按控件类型自动转上下
  Widget _buildRow({
    required String title,
    String description = '',
    required Widget control,
    double? controlWidth,
    double? wideControlWidth,
    double controlMinWidth = 110,
    bool? stacked,
    String? controlKind,
    bool? stretchControl,
    bool fullWidthDescription = false,
  }) {
    return VersionSettingRow(
      title: title,
      description: description,
      control: control,
      controlWidth: controlWidth,
      wideControlWidth: wideControlWidth,
      controlMinWidth: controlMinWidth,
      stacked: stacked,
      narrow: VersionSettingRow.isNarrowLayout(context),
      controlKind: controlKind,
      stretchControl: stretchControl,
      fullWidthDescription: fullWidthDescription,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop =
        Platform.isWindows || Platform.isLinux || Platform.isMacOS;
    final isNarrow = VersionSettingRow.isNarrowLayout(context);
    final pagePadding = isNarrow ? AppSpacing.group : AppSpacing.section;

    return CuListView(
      key: const PageStorageKey<String>('launch-setting-scroll'),
      showScrollbar: true,
      padding: EdgeInsets.fromLTRB(
        pagePadding,
        pagePadding,
        pagePadding,
        AppSpacing.section,
      ),
      children: [
        _buildStartupCard(isDesktop: isDesktop),
        _buildMemoryCard(),
        _buildAdvancedCard(isDesktop: isDesktop),
        if (config.versionOptions.selectedVersion != null)
          _buildVersionSettingCard(),
        // 竖屏底部浮岛占位：滚到底时最后一张卡不会被导航岛压住
        const ShellBottomNavSpacer(),
      ],
    );
  }

  /// 启动选项：隔离 / 窗口大小 / Java 运行时
  Widget _buildStartupCard({required bool isDesktop}) {
    final rows = <Widget>[
      _buildIsolationRow(),
      if (isDesktop) _buildWindowSizeRow(),
      if (isDesktop)
        CuExpand(
          expanded: gameWindowSizeSet == GameWindowSizeSet.custom,
          child: _buildCustomWindowSizeRow(),
        ),
      // 安卓端普通玩家不需要碰手动 Java 选择/导入，收口在高级选项的「移动端运行环境」里
      if (isDesktop) _buildJavaRow(),
      if (isDesktop) _buildJavaActionGrid(),
    ];
    // 分组：隔离 | 窗口大小（含自定义展开） | Java（仅桌面）
    final dividerAfter = <int>{if (isDesktop) ...[0, 2]};
    return VersionSettingCard(
      enterKey: 'launch-setting-startup',
      order: 1,
      enterEpoch: _enterEpoch,
      title: AppLocalizations.of(context).launchSettingOptionsTitle,
      subtitle: AppLocalizations.of(context).launchSettingOptionsSubtitle,
      dividerAfter: dividerAfter,
      children: rows,
    );
  }

  /// 游戏默认隔离：多选下拉（无隔离 / 预览版 / 正式版 / Copper）
  Widget _buildIsolationRow() {
    return _buildRow(
      title: AppLocalizations.of(context).launchSettingIsolationTitle,
      description: AppLocalizations.of(context).launchSettingIsolationDesc,
      controlWidth: 300,
      controlKind: 'select',
      stretchControl: true,
      control: DropdownLayer<VersionIsolation>.multiSelect(
        hintText: AppLocalizations.of(context).launchSettingIsolationNone,
        topWidget: DropdownLayer.allSelectOrClearTopWidget(),
        textBuilder: DropdownLayer.allLabelsText(),
        options: [
          DropdownOption(value: .be, label: AppLocalizations.of(context).launchSettingEditionBe),
          DropdownOption(value: .mindustry, label: AppLocalizations.of(context).launchSettingEditionRelease),
          DropdownOption(value: .copper, label: 'Copper'),
        ],
        initialValues: launchOptions.versionIsolationSet,
        onMultiSelect: (set) {
          setState(() {
            launchOptions.versionIsolationSet
              ..clear()
              ..addAll(set);
            config.save();
          });
        },
      ),
    );
  }

  /// 游戏窗口大小：四档互斥（宽够时显示分段，空间不足时自动退回下拉框）
  Widget _buildWindowSizeRow() {
    final l10n = AppLocalizations.of(context);
    return _buildRow(
      title: l10n.launchSettingWindowSizeTitle,
      description: l10n.launchSettingWindowSizeDesc,
      controlWidth: 408,
      control: AdaptiveSelect<GameWindowSizeSet>(
        options: [
          CuSelectOption(
            value: GameWindowSizeSet.gameDefault,
            label: l10n.launchSettingWindowDefault,
          ),
          CuSelectOption(
            value: GameWindowSizeSet.maximize,
            label: l10n.launchSettingWindowMaximized,
          ),
          CuSelectOption(
            value: GameWindowSizeSet.fullScreen,
            label: l10n.launchSettingWindowFullscreen,
          ),
          CuSelectOption(
            value: GameWindowSizeSet.custom,
            label: l10n.launchSettingWindowCustom,
          ),
        ],
        value: gameWindowSizeSet,
        onChanged: (mode) {
          setState(() {
            launchOptions.gameWindowSizeSet = mode;
            config.save();
          });
        },
      ),
    );
  }

  /// 自定义窗口大小：宽 × 高，改动过才允许保存 / 取消
  Widget _buildCustomWindowSizeRow() {
    return _buildRow(
      title: AppLocalizations.of(context).launchSettingCustomWindowTitle,
      description: AppLocalizations.of(context).launchSettingCustomWindowDesc,
      stacked: true,
      control: ConstrainedBox(
        // 宽屏下行会拉到整卡宽：给输入组一个上限，避免两个输入框被拉得过长
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.related,
          children: [
            Row(
              spacing: AppSpacing.related,
              children: [
                Expanded(
                  child: CuTextField(
                    controller: widthController,
                    hint: AppLocalizations.of(context).launchSettingWidthHint,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(5),
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                  ),
                ),
                Text(
                  '×',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.of(context).itemHint,
                  ),
                ),
                Expanded(
                  child: CuTextField(
                    controller: heightController,
                    hint: AppLocalizations.of(context).launchSettingHeightHint,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(5),
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                  ),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: AppSpacing.related,
              children: [
                CuButton(
                  kind: CuButtonKind.quiet,
                  size: CuButtonSize.compact,
                  label: AppLocalizations.of(context).commonCancel,
                  enabled: _customWindowDirty,
                  onTap: _resetCustomWindowInputs,
                ),
                CuButton(
                  kind: CuButtonKind.plain,
                  size: CuButtonSize.compact,
                  label: AppLocalizations.of(context).commonSave,
                  icon: CuIcons.check,
                  enabled: _customWindowDirty,
                  onTap: _saveCustomWindowSize,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 游戏 Java：自动选择 + 已找到的 Java 列表（第二行显示路径）
  Widget _buildJavaRow() {
    final seenPaths = <String>{};
    final sorted = <JavaInfo>[
      for (final java in javas)
        if (java.isValid && seenPaths.add(java.path)) java,
    ]..sort((a, b) {
        if (a.version == null || b.version == null) return 0;
        return (b.version ?? 0) - (a.version ?? 0);
      });
    final selected = _selectedJavaInfo;
    return _buildRow(
      title: AppLocalizations.of(context).launchSettingJavaTitle,
      description: AppLocalizations.of(context).launchSettingJavaDesc,
      controlWidth: 300,
      wideControlWidth: 520,
      controlKind: 'select',
      stretchControl: true,
      control: CuSelect<String>(
        options: [
          CuSelectOption<String>(
            value: 'auto',
            label: AppLocalizations.of(context).launchSettingJavaAuto,
            icon: CuIcons.sparkles,
          ),
          for (final java in sorted)
            if (java.isValid)
              CuSelectOption<String>(
                value: java.path,
                label: java.version == null ? AppLocalizations.of(context).launchSettingJavaUnknown : 'Java ${java.version}',
                subtitle: (Platform.isAndroid || Platform.isIOS) ? null : java.resolvedPath,
                hint: (Platform.isAndroid || Platform.isIOS) ? null : java.resolvedPath,
              ),
        ],
        value: javaSelect,
        hint: AppLocalizations.of(context).launchSettingJavaAuto,
        headSubtitle: (Platform.isAndroid || Platform.isIOS) ? null : selected?.resolvedPath,
        headHint: (Platform.isAndroid || Platform.isIOS) ? null : selected?.resolvedPath,
        onChanged: (value) {
          setState(() {
            launchOptions.javaOptions.selectedJava = value;
            config.save();
          });
        },
      ),
    );
  }

  /// Java 相关快捷操作：下载 / 手动添加 / 自动搜索，响应式按钮网格
  Widget _buildJavaActionGrid() {
    final items = <_QuickAction>[
      if (javas.isEmpty || kDebugMode)
        _QuickAction(
          label: AppLocalizations.of(context).launchSettingJavaDownload,
          icon: CuIcons.java,
          onTap: _downloadJava,
        ),
      _QuickAction(
        label: AppLocalizations.of(context).launchSettingJavaAddManual,
        icon: CuIcons.folderCopy,
        onTap: _addJava,
      ),
      _QuickAction(label: AppLocalizations.of(context).launchSettingJavaAutoSearch, icon: CuIcons.search, onTap: _searchJava),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
      child: _QuickActionGrid(items: items),
    );
  }

  /// 游戏内存：自动分配开关 + 滑条 + 占用条，同一联动组
  Widget _buildMemoryCard() {
    final divisions = _memoryDivisions();
    var memoryRank = memoryRankList.indexWhere(
      (element) => element >= memory.inGB,
    );
    // 配置值超出档位表上限（手改过配置）时按最大档展示
    if (memoryRank < 0) memoryRank = memoryRankList.length - 1;
    final memoryValue = (memoryRank / divisions).clamp(0.0, 1.0);
    final selectedRank = (memoryValue * divisions).round().clamp(0, divisions);
    final selectedGB = memoryRankList[selectedRank];
    final valueLabel = selectedGB % 1 == 0
        ? '${selectedGB.toStringAsFixed(0)} GB'
        : '${selectedGB.toStringAsFixed(1)} GB';

    return VersionSettingCard(
      enterKey: 'launch-setting-memory',
      order: 2,
      enterEpoch: _enterEpoch,
      title: AppLocalizations.of(context).launchSettingMemoryTitle,
      subtitle: AppLocalizations.of(context).launchSettingMemorySubtitle,
      showDividers: false,
      children: [
        _buildRow(
          title: AppLocalizations.of(context).launchSettingMemoryAutoTitle,
          description: AppLocalizations.of(context).launchSettingMemoryAutoDesc,
          controlMinWidth: 52,
          control: CuSwitch(
            value: autoMemory,
            onChanged: (value) {
              setState(() {
                launchOptions.autoMemory = value;
                config.save();
              });
            },
          ),
        ),
        CuExpand(
          expanded: !autoMemory,
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.related),
            child: CuSlider(
              title: AppLocalizations.of(context).launchSettingMemoryLimitTitle,
              value: memoryValue,
              divisions: divisions,
              valueLabel: valueLabel,
              minLabel: '${memoryRankList.first} GB',
              maxLabel: '${memoryRankList[divisions]} GB',
              onChanged: (value) {
                setState(() {
                  final rank = (value * divisions).round().clamp(0, divisions);
                  launchOptions.memory = Memory(
                    bytes: (memoryRankList[rank] * GB).toInt(),
                  );
                  config.save();
                });
              },
            ),
          ),
        ),
        _buildMemoryUsage(),
      ],
    );
  }

  /// 内存占用与分配：一条轨道表达「已占用」与「将为游戏分配」
  Widget _buildMemoryUsage() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final displayedMemory = _displayedMemory;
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
          CuExpand(
            expanded: overLimit,
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpacing.inline),
              child: Text(
                AppLocalizations.of(context).launchSettingMemoryExceedWarning(
                  _formatRam(freeMemory.inGB),
                ),
                style: textTheme.bodySmall?.copyWith(color: colors.error),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 高级选项：显卡 / Steam 唤醒 / 多开 / JVM 参数 / 移动端运行环境
  Widget _buildAdvancedCard({required bool isDesktop}) {
    final rows = <Widget>[
      // 仅桌面端双显卡切换有意义，移动端隐藏
      if (isDesktop)
        _buildRow(
          title: AppLocalizations.of(context).launchSettingGpuTitle,
          description: AppLocalizations.of(context).launchSettingGpuDesc,
          controlMinWidth: 52,
          control: CuSwitch(
            value: useGoodGPU,
            onChanged: (value) {
              setState(() {
                launchOptions.javaOptions.useBetterGPU = value;
                config.save();
              });
            },
          ),
        ),
      // 只有装过 Steam 版才有意义：Steam 没在跑时游戏拿不到 Steam API
      if (hasSteamVersion)
        _buildRow(
          title: AppLocalizations.of(context).launchSettingSteamTitle,
          description: AppLocalizations.of(context).launchSettingSteamDesc,
          controlMinWidth: 52,
          control: CuSwitch(
            value: autoWakeSteam,
            onChanged: (value) {
              setState(() {
                launchOptions.autoWakeSteam = value;
                config.save();
              });
            },
          ),
        ),
      // 桌面才有意义：安卓同一时间只有一个游戏界面
      if (isDesktop)
        _buildRow(
          title: AppLocalizations.of(context).launchSettingMultiInstanceTitle,
          description: AppLocalizations.of(context).launchSettingMultiInstanceDesc,
          controlMinWidth: 52,
          control: CuSwitch(
            value: launchOptions.multiGame,
            onChanged: (value) {
              setState(() {
                launchOptions.multiGame = value;
                config.save();
              });
            },
          ),
        ),
      _buildRow(
        title: AppLocalizations.of(context).launchSettingJvmArgsTitle,
        description: AppLocalizations.of(context).launchSettingJvmArgsDesc,
        stacked: true,
        control: CuTextField(
          controller: jvmParameterController,
          hint: AppLocalizations.of(context).launchSettingJvmArgsHint,
          maxLines: 3,
          minLines: 3,
          onSubmitted: (_) => _persistJvmParameter(),
        ),
      ),
      // Android 独有：运行环境（Java / 桥 / 适配层）单独一页，这里只留入口
      if (Platform.isAndroid) _buildMobileRuntimeRow(),
    ];
    return VersionSettingCard(
      enterKey: 'launch-setting-advanced',
      order: 3,
      enterEpoch: _enterEpoch,
      title: AppLocalizations.of(context).launchSettingAdvancedTitle,
      subtitle: AppLocalizations.of(context).launchSettingAdvancedSubtitle,
      children: rows,
    );
  }

  /// 移动端运行环境入口：右侧按钮进独立页，说明行显示当前就绪状态
  Widget _buildMobileRuntimeRow() {
    _mobileRuntimeFuture ??= BridgeInstaller.readRuntimeStatus();
    return FutureBuilder<BridgeRuntimeStatus>(
      future: _mobileRuntimeFuture,
      builder: (context, snapshot) {
        final status = snapshot.data;
        final summary = status == null
            ? AppLocalizations.of(context).launchSettingMobileRuntimeChecking
            : status.isReady
            ? AppLocalizations.of(context).launchSettingMobileRuntimeReady(formatBytes(status.totalBytes))
            : AppLocalizations.of(context).launchSettingMobileRuntimeIncomplete;
        return _buildRow(
          title: AppLocalizations.of(context).launchSettingMobileRuntimeTitle,
          description: summary,
          fullWidthDescription: true,
          control: CuButton(
            kind: CuButtonKind.plain,
            label: AppLocalizations.of(context).commonOpen,
            icon: CuIcons.openInNew,
            onTap: () async {
              await Navigator.pushNamed(context, mobileRuntimePageRouteKey);
              if (!mounted) return;
              setState(() {
                _mobileRuntimeFuture = BridgeInstaller.readRuntimeStatus();
              });
            },
          ),
          controlMinWidth: 96,
          stretchControl: false,
          controlKind: 'button',
        );
      },
    );
  }

  /// 版本专属设置入口：转到单个版本的设置页
  Widget _buildVersionSettingCard() {
    return VersionSettingCard(
      enterKey: 'launch-setting-version',
      order: 4,
      enterEpoch: _enterEpoch,
      title: AppLocalizations.of(context).launchSettingPerVersionTitle,
      subtitle: AppLocalizations.of(context).launchSettingPerVersionSubtitle,
      showDividers: false,
      children: [
        _buildRow(
          title: AppLocalizations.of(context).launchSettingOpenVersionSettingTitle,
          description: AppLocalizations.of(context).launchSettingOpenVersionSettingDesc,
          control: CuButton(
            kind: CuButtonKind.plain,
            label: AppLocalizations.of(context).commonOpen,
            icon: CuIcons.tune,
            onTap: _routeToVersionSetting,
          ),
          controlMinWidth: 96,
          controlKind: 'button',
          stretchControl: false,
        ),
      ],
    );
  }
}

/// 聚合快捷操作条目
class _QuickAction {
  const _QuickAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
}

/// 聚合类快捷操作响应式网格：窄屏或可用宽度 < 460 切 2 列，宽敞最多 4 列
class _QuickActionGrid extends StatelessWidget {
  const _QuickActionGrid({required this.items});

  /// 宽敞时最多排几列
  static const int _maxColumns = 4;

  final List<_QuickAction> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final useNarrow =
            VersionSettingRow.isNarrowLayout(context) ||
            constraints.maxWidth < 460;
        final maxCols = useNarrow ? 2 : _maxColumns;
        final fitCols =
            ((constraints.maxWidth + AppSpacing.related) / (156 + AppSpacing.related))
                .floor()
                .clamp(1, maxCols);
        final columns = fitCols.clamp(1, items.length);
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
                        child: CuButton(
                          kind: CuButtonKind.plain,
                          label: items[r * columns + c].label,
                          icon: items[r * columns + c].icon,
                          expanded: true,
                          onTap: items[r * columns + c].onTap,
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
