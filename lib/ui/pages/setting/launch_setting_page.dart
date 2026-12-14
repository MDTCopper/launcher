import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/domain/bridge_installer.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_expand.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_segment.dart';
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

  void _getRam() async {
    LaunchSettingPage.debugRamReadCount++;
    final free = await SysInfo.getFreePhysicalMemory();
    freeMemory = Memory(bytes: free);
    final total = await SysInfo.getTotalPhysicalMemory();
    totalMemory = Memory(bytes: total);
    await _loadAutoModTotal();
    await _refreshAutoMemoryEstimate();
    // 上面的读取有多次 await：页面先退了就不要再建定时器
    if (!mounted) return;
    setState(() {});
    _getMemoryTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      final free = await SysInfo.getFreePhysicalMemory();
      freeMemory = Memory(bytes: free);
      await _refreshAutoMemoryEstimate();
      if (mounted) setState(() {});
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

  /// 用当前可用内存 + 已缓存的 mod 体积刷新自动分配估算值
  Future<void> _refreshAutoMemoryEstimate() async {
    final available = await SysInfo.getUsablePhysicalMemory();
    _autoMemoryEstimate = AutoMemory.estimate(
      availableBytes: available,
      enabledModTotalBytes: _autoModTotalBytes,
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
      return; //TODO 窗口过小警告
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
      text: '正在搜索 Java…',
      icon: Icons.search,
      tone: CuNoticeTone.info,
    );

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
        title: '搜索 Java',
        content: '没有找到可用的 Java：可手动添加',
        tone: CuNoticeTone.warning,
      );
    } else if (mounted) {
      showToast(
        context: context,
        text: '共找到可用 Java：${list.length} 个',
        icon: Icons.check,
        tone: CuNoticeTone.success,
      );
    }

    searching = false;
    if (mounted) setState(() {});
  }

  void _addJava() async {
    final javaPath = await PathSelector.selectFile();
    if (javaPath == null) return;
    final version = await JavaFinder.getJavaVersion(javaPath);
    if (version == null) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: '添加失败',
        content: '该文件不是 Java',
        tone: CuNoticeTone.danger,
      );
      return;
    } else {
      javaOptions.javas.add(
        //手选的 JDK 通常在数据根外（原样绝对）；若恰好点在数据根里就记相对
        JavaInfo(path: AppPaths.toStoredPath(javaPath), version: version),
      );
      await config.save();
      if (mounted) {
        showToast(
          context: context,
          text: '已添加 Java $version',
          icon: Icons.check,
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
    _getRam();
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
      _buildJavaRow(),
      _buildJavaActionGrid(),
    ];
    // 分组：隔离 | 窗口大小（含自定义展开） | Java
    final dividerAfter = <int>{0, if (isDesktop) 2};
    return VersionSettingCard(
      enterKey: 'launch-setting-startup',
      order: 1,
      enterEpoch: _enterEpoch,
      title: '启动选项',
      subtitle: '下载与导入游戏时的默认隔离、窗口大小与 Java 运行时',
      dividerAfter: dividerAfter,
      children: rows,
    );
  }

  /// 游戏默认隔离：多选下拉（无隔离 / 预览版 / 正式版 / Copper）
  Widget _buildIsolationRow() {
    return _buildRow(
      title: '游戏默认隔离设置',
      description: '在下载或导入游戏时，给游戏的默认隔离设置；一项都不选就是不隔离',
      controlWidth: 300,
      controlKind: 'select',
      stretchControl: true,
      control: DropdownLayer<VersionIsolation>.multiSelect(
        hintText: '无隔离',
        topWidget: DropdownLayer.allSelectOrClearTopWidget(),
        textBuilder: DropdownLayer.allLabelsText(),
        options: const [
          DropdownOption(value: .be, label: '预览版'),
          DropdownOption(value: .mindustry, label: '正式版'),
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

  /// 游戏窗口大小：四档互斥
  Widget _buildWindowSizeRow() {
    const order = [
      GameWindowSizeSet.gameDefault,
      GameWindowSizeSet.maximize,
      GameWindowSizeSet.fullScreen,
      GameWindowSizeSet.custom,
    ];
    // 分段格宽有限，标签用短词；「默认」= 游戏自己的窗口大小
    const labels = ['默认', '最大化', '全屏', '自定义'];
    final index = order.indexOf(gameWindowSizeSet).clamp(0, order.length - 1);
    return _buildRow(
      title: '游戏窗口大小',
      description: '启动游戏时窗口怎么摆放；默认用游戏自己的窗口，选自定义后可以填具体尺寸',
      controlWidth: 320,
      control: CuSegment(
        options: labels,
        value: index,
        onChanged: (position) {
          setState(() {
            launchOptions.gameWindowSizeSet = order[position];
            config.save();
          });
        },
      ),
    );
  }

  /// 自定义窗口大小：宽 × 高，改动过才允许保存 / 取消
  Widget _buildCustomWindowSizeRow() {
    return _buildRow(
      title: '自定义窗口大小',
      description: '宽 × 高（像素），最小 320 × 160',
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
                    hint: '宽度',
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(5),
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                  ),
                ),
                Text('×'),
                Expanded(
                  child: CuTextField(
                    controller: heightController,
                    hint: '高度',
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
                  label: '取消',
                  enabled: _customWindowDirty,
                  onTap: _resetCustomWindowInputs,
                ),
                CuButton(
                  kind: CuButtonKind.plain,
                  size: CuButtonSize.compact,
                  label: '保存',
                  icon: Icons.check,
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
    final sorted = javas.toList()
      ..sort((a, b) {
        if (a.version == null || b.version == null) return 0;
        return (b.version ?? 0) - (a.version ?? 0);
      });
    final selected = _selectedJavaInfo;
    return _buildRow(
      title: '游戏 Java',
      description: '启动器全局使用的 Java；版本设置里可以给单个版本单独指定',
      controlWidth: 300,
      wideControlWidth: 520,
      controlKind: 'select',
      stretchControl: true,
      control: CuSelect<String>(
        options: [
          const CuSelectOption<String>(
            value: 'auto',
            label: '自动选择合适的 Java',
            icon: Icons.auto_awesome,
          ),
          for (final java in sorted)
            if (java.isValid)
              CuSelectOption<String>(
                value: java.path,
                label: java.version == null ? '未知版本' : 'Java ${java.version}',
                subtitle: java.resolvedPath,
                hint: java.resolvedPath,
              ),
        ],
        value: javaSelect,
        hint: '自动选择合适的 Java',
        headSubtitle: selected?.resolvedPath,
        headHint: selected?.resolvedPath,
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
          label: '下载 Java',
          icon: CuIcons.java,
          onTap: _downloadJava,
        ),
      _QuickAction(
        label: '手动添加',
        icon: Icons.folder_copy_outlined,
        onTap: _addJava,
      ),
      _QuickAction(label: '自动搜索', icon: Icons.search, onTap: _searchJava),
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
      title: '游戏内存',
      subtitle: '自动分配会按可用内存和模组体积估算，也可以手动指定上限',
      showDividers: false,
      children: [
        _buildRow(
          title: '内存自动分配',
          description: '按当前可用内存与已启用模组体积估算一个合适值',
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
              title: '内存上限',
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
          if (overLimit)
            Text(
              '当前可用内存仅 ${_formatRam(freeMemory.inGB)} GB，分配值已超过可用内存',
              style: textTheme.bodySmall?.copyWith(color: colors.error),
            ),
        ],
      ),
    );
  }

  /// 高级选项：显卡 / Steam 唤醒 / 多开 / JVM 参数 / 移动端运行环境
  Widget _buildAdvancedCard({required bool isDesktop}) {
    final rows = <Widget>[
      _buildRow(
        title: '使用高性能显卡',
        description: '让系统优先用独立显卡跑游戏',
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
          title: '自动唤醒 Steam',
          description: 'Steam 没在跑时先启动并登录，否则游戏拿不到 Steam API',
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
          title: '多游戏运行',
          description: '允许同时运行多个数据目录不同的版本',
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
        title: 'JVM 虚拟机参数',
        description: '额外传给 Java 虚拟机的启动参数；留空使用默认参数',
        stacked: true,
        control: CuTextField(
          controller: jvmParameterController,
          hint: '留空使用默认参数',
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
      title: '高级选项',
      subtitle: '显卡、Steam 唤醒与启动参数',
      children: rows,
    );
  }

  /// 移动端运行环境入口：右侧按钮进独立页，说明行显示当前就绪状态
  Widget _buildMobileRuntimeRow() {
    return FutureBuilder<BridgeRuntimeStatus>(
      future: BridgeInstaller.readRuntimeStatus(),
      builder: (context, snapshot) {
        final status = snapshot.data;
        final summary = status == null
            ? '正在检查…'
            : status.isReady
            ? '已就绪 · ${formatBytes(status.totalBytes)}'
            : '不齐，点开装齐';
        return _buildRow(
          title: '移动端运行环境',
          description: summary,
          fullWidthDescription: true,
          control: CuButton(
            kind: CuButtonKind.plain,
            label: '打开',
            icon: Icons.open_in_new_rounded,
            onTap: () {
              Navigator.pushNamed(context, mobileRuntimePageRouteKey);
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
      title: '版本专属设置',
      subtitle: '这些是全局默认值，单个版本可以单独覆盖',
      showDividers: false,
      children: [
        _buildRow(
          title: '转到单独版本设置',
          description: '按版本单独调整启动参数、内存、模组与云存档',
          control: CuButton(
            kind: CuButtonKind.plain,
            label: '打开',
            icon: Icons.tune_rounded,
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
        final columns = useNarrow
            ? 2.clamp(1, items.length)
            : _maxColumns.clamp(1, items.length);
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
