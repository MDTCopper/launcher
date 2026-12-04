import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/panel/content_panel_module.dart';
import 'package:copper_launcher/ui/components/panel/list_content_panel.dart';
import 'package:copper_launcher/ui/components/rebound/rebound_checkbox.dart';

import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/ui/components/overlay_layer/dropdown_layer.dart';
import 'package:copper_launcher/ui/components/button/rebound_button.dart';
import 'package:copper_launcher/ui/components/button/icon_text_button.dart';
import 'package:copper_launcher/ui/components/input/outlined_text_field.dart';
import 'package:copper_launcher/ui/components/percent_bar.dart';
import 'package:copper_launcher/ui/components/setting_bar/checkbox_setting_bar.dart';
import 'package:copper_launcher/ui/components/setting_bar/input_setting_bar.dart';
import 'package:copper_launcher/ui/components/setting_bar/option_setting_bar.dart';
import 'package:copper_launcher/ui/components/setting_bar/switch_setting_bar.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/io/java/java_compat.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/util/io/java/java_finder.dart';
import 'package:copper_launcher/ui/dialog/java_download_dialog.dart';

import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:copper_launcher/util/format/path_format.dart';
import 'package:copper_launcher/util/auto_memory.dart';
import 'package:copper_launcher/util/system_info.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:line_icons/line_icons.dart';

import '../../../core/app_config.dart';
import '../../../util/format/ram_rank_list.dart';

import 'package:copper_launcher/ui/components/setting_bar/slider_setting_bar.dart';

import 'package:copper_launcher/domain/bridge_installer.dart';
import 'package:copper_launcher/ui/components/tile/rebound_list_tile.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';

import 'mobile_runtime_page.dart';

class LaunchSettingPage extends StatefulWidget {
  const LaunchSettingPage({super.key});

  @override
  State<StatefulWidget> createState() => _LaunchSettingPageState();
}

class _LaunchSettingPageState extends State<LaunchSettingPage> {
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

  String get jvmParameter => javaOptions.jvmParameter;

  late final TextEditingController widthController;
  late final TextEditingController heightController;
  static Memory freeMemory = Memory(gb: 12);
  static Memory totalMemory = Memory(gb: 16);

  /// 自动分配内存：选中版本 mod 体积之和（缓存，避免每 5 秒重扫目录）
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

  void _routeToVersionSetting() {
    Navigator.pushNamed(
      context,
      '/version_setting',
      arguments: {'version': config.versionOptions.selectedVersion},
    );
  }

  /// 移动端运行环境：这块东西多，单独一页，这里只给一行入口 + 当前状态
  Widget _buildMobileRuntimeEntry() {
    final colors = AppColors.of(context);
    return FutureBuilder<BridgeRuntimeStatus>(
      future: BridgeInstaller.readRuntimeStatus(),
      builder: (context, snapshot) {
        final status = snapshot.data;
        final summary = status == null
            ? '正在检查…'
            : status.isReady
            ? '已就绪 · ${formatBytes(status.totalBytes)}'
            : '不齐，点开装齐';
        return ReboundListTile(
          leading: const Icon(Icons.memory),
          title: const Text('移动端运行环境'),
          subtitle: Text(
            summary,
            style: TextStyle(
              color: status != null && !status.isReady
                  ? colors.error
                  : colors.itemHint,
            ),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () {
            Navigator.pushNamed(context, mobileRuntimePageRouteKey);
          },
        );
      },
    );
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
    widthController.dispose();
    heightController.dispose();
    super.dispose();
  }

  Widget _buildDefaultVersionIsolationSettingBar() {
    return CheckboxSettingBar(
      title: '游戏默认隔离设置',
      hint: '在下载或导入游戏时，给游戏的默认隔离设置',
      optionsWidth: 252,
      options: [
        ReboundCheckbox(
          value: versionIsolationSet.isEmpty,
          label: '无隔离',
          onChange: (value) {
            setState(() {
              if (value) {
                launchOptions.versionIsolationSet.clear();
              } else {
                launchOptions.versionIsolationSet.addAll(
                  VersionIsolation.values,
                );
              }
              config.save();
            });
          },
        ),
        ReboundCheckbox(
          value: versionIsolationSet.contains(VersionIsolation.be),
          label: '预览版',
          onChange: (value) {
            setState(() {
              if (value) {
                launchOptions.versionIsolationSet.add(.be);
              } else {
                launchOptions.versionIsolationSet.remove(VersionIsolation.be);
              }
              config.save();
            });
          },
        ),
        ReboundCheckbox(
          value: launchOptions.versionIsolationSet.contains(
            VersionIsolation.mindustry,
          ),
          label: '正式版',
          onChange: (value) {
            setState(() {
              if (value) {
                launchOptions.versionIsolationSet.add(.mindustry);
              } else {
                launchOptions.versionIsolationSet.remove(
                  VersionIsolation.mindustry,
                );
              }
              config.save();
            });
          },
        ),
        ReboundCheckbox(
          value: launchOptions.versionIsolationSet.contains(
            VersionIsolation.copper,
          ),
          label: 'Copper',
          onChange: (value) {
            setState(() {
              if (value) {
                launchOptions.versionIsolationSet.add(.copper);
              } else {
                launchOptions.versionIsolationSet.remove(
                  VersionIsolation.copper,
                );
              }
              config.save();
            });
          },
        ),
      ],
      dropdown: DropdownLayer<VersionIsolation>.multiSelect(
        hintText: '无隔离',
        topWidget: DropdownLayer.allSelectOrClearTopWidget(),
        textBuilder: DropdownLayer.allLabelsText(),
        options: [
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

  var animating = false;

  Widget _buildGameWindowSizeSettingBar() {
    Widget buildCustomWinSizeSetting() {
      if (gameWindowSizeSet != GameWindowSizeSet.custom) {
        return SizedBox();
      }
      final width = int.tryParse(widthController.text) ?? 0;
      final height = int.tryParse(heightController.text) ?? 0;
      final size = customWindowSize;
      final showB = width != size.width || height != size.height;

      Widget buildButton() {
        final Widget child;
        if (!animating && !showB) {
          child = SizedBox();
        } else {
          animating = true;
          child = Row(
            spacing: 8,
            children: [
              SizedBox(width: 8),
              IconTextButton(
                icon: Icons.check,
                padding: EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                content: '保存',
                onTap: () {
                  setState(() {
                    if (width <= 320 || height <= 160) {
                      return; //TODO 窗口过小警告
                    }
                    final winSize = WindowSize(width, height);
                    launchOptions.customWindowSize = winSize;
                    config.save();
                  });
                },
              ),
              IconTextButton(
                icon: Icons.close,
                padding: EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                content: '取消',
                onTap: () {
                  setState(() {
                    widthController.text = size.width.toString();
                    heightController.text = size.height.toString();
                  });
                },
              ),
            ],
          );
        }
        return AnimatedOpacity(
          opacity: showB ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 200),
          onEnd: () => setState(() => animating = false),
          child: AnimatedScale(
            scale: showB ? 1.0 : 0.5,
            duration: const Duration(milliseconds: 300),
            curve: Curves.ease,
            child: child,
          ),
        );
      }

      return Column(
        children: [
          SizedBox(height: 8),
          Row(
            children: [
              SizedBox(width: 158, child: Text('自定义窗口大小')),
              Expanded(
                child: Row(
                  spacing: 4,
                  children: [
                    Expanded(
                      child: OutlinedTextField(
                        controller: widthController,
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(5),
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                      ),
                    ),
                    Icon(
                      Icons.close,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    Expanded(
                      child: OutlinedTextField(
                        controller: heightController,
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(5),
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 300),
                curve: Curves.ease,
                child: buildButton(),
              ),
            ],
          ),
        ],
      );
    }

    return Column(
      children: [
        OptionSettingBar<GameWindowSizeSet>(
          title: '游戏窗口大小',
          initialValue: gameWindowSizeSet,
          onSelect: (value) {
            setState(() {
              launchOptions.gameWindowSizeSet = value;
              config.save();
            });
          },
          options: [
            DropdownOption<GameWindowSizeSet>(
              value: GameWindowSizeSet.gameDefault,
              label: '游戏默认',
            ),
            DropdownOption<GameWindowSizeSet>(
              value: GameWindowSizeSet.maximize,
              label: '最大化',
            ),
            DropdownOption<GameWindowSizeSet>(
              value: GameWindowSizeSet.fullScreen,
              label: '全屏',
            ),
            DropdownOption<GameWindowSizeSet>(
              value: GameWindowSizeSet.custom,
              label: '自定义',
            ),
          ],
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.ease,
          alignment: Alignment.topCenter,
          child: buildCustomWinSizeSetting(),
        ),
      ],
    );
  }

  Widget _buildJavaSettingBar() {
    final list = [];

    final js = javas.toList()
      ..sort((a, b) {
        if (a.version == null || b.version == null) return 0;
        return (b.version ?? 0) - (a.version ?? 0);
      });

    for (var it in js) {
      if (!it.isValid) continue;

      final label = it.version == null ? '未知版本' : 'Java ${it.version}';

      list.add(
        DropdownOption<String>(
          value: it.path,
          label: '$label ( "${formatPathForWrap(it.resolvedPath)}" )',
        ),
      );
    }

    return Column(
      spacing: 8,
      children: [
        OptionSettingBar<String>(
          title: '游戏Java',
          initialValue: javaSelect,
          onSelect: (value) {
            setState(() {
              launchOptions.javaOptions.selectedJava = value;
              config.save();
            });
          },
          options: [
            DropdownOption<String>(value: 'auto', label: '自动选择合适的Java'),
            ...list,
          ],
        ),

        Row(
          mainAxisSize: MainAxisSize.max,
          mainAxisAlignment: MainAxisAlignment.end,
          spacing: 16,
          children: [
            if (launchOptions.javaOptions.javas.isEmpty || kDebugMode)
              IconTextButton(
                icon: LineIcons.java,
                content: '下载Java',
                onTap: _downloadJava,
              ),
            IconTextButton(
              icon: Icons.folder_copy_outlined,
              content: '手动添加',
              onTap: _addJava,
            ),
            IconTextButton(
              icon: Icons.search,
              content: '自动搜索',
              onTap: _searchJava,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAutoMemorySettingBar() {
    return SwitchSettingBar(
      title: '内存自动分配',
      value: autoMemory,
      onChanged: (value) {
        setState(() {
          launchOptions.autoMemory = value;
          config.save();
        });
      },
    );
  }

  Widget _buildMemorySettingBar() {
    var divisions =
        memoryRankList.indexWhere((element) => element >= totalMemory.inGB) - 1;

    if (divisions < 0) divisions = memoryRankList.length;

    final memoryRank = memoryRankList.indexWhere(
      (element) => element >= memory.inGB,
    );

    final memoryValue = memoryRank / divisions;

    return SliderSettingBar(
      title: '内存 ${(memory.inGB).toStringAsFixed(1)}GB',
      label: '${(memory.inGB).toStringAsFixed(1)}GB',
      divisions: divisions,
      onChanged: (value) {
        setState(() {
          final rank = (value * divisions).round();
          launchOptions.memory = Memory(
            bytes: (memoryRankList[rank] * GB).toInt(),
          );
          config.save();
        });
      },
      value: memoryValue,
    );
  }

  Widget _buildMemoryInfo() {
    final free = _formatRam(freeMemory.inGB);
    final total = _formatRam(totalMemory.inGB);
    final used = _formatRam((totalMemory - freeMemory).inGB);
    // 分配值：自动时用实时估算，手动时用配置值
    final displayedMemory = autoMemory ? _autoMemoryEstimate : memory;
    final allocation = autoMemory
        ? '${_formatRam(_autoMemoryEstimate.inGB)} GB'
        : '${_formatRam(displayedMemory.inGB)} GB';
    final occupy = ((1 - freeMemory.bytes / totalMemory.bytes) * 100)
        .toStringAsFixed(1);

    return Column(
      spacing: 8,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PercentBar(
          total: totalMemory.bytes.toDouble(),
          dataList: [
            PercentBarData(value: (totalMemory - freeMemory).bytes.toDouble()),
            PercentBarData(
              value: min(
                displayedMemory.bytes.toDouble(),
                freeMemory.bytes.toDouble(),
              ),
            ),
          ],
        ),
        Text('当前占用  $used / $total GB ($occupy%)'),
        Row(
          children: [
            Text('将为游戏分配   $allocation '),
            Expanded(child: SizedBox()),
            AnimatedOpacity(
              opacity: displayedMemory > freeMemory ? 1 : 0,
              curve: Curves.ease,
              duration: const Duration(milliseconds: 200),
              child: Text('( 当前可用内存仅 $free GB )'),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop =
        Platform.isWindows || Platform.isLinux || Platform.isMacOS;

    return ListContentPanel(
      items: [
        ContentPanelModule(
          title: '启动选项',
          child: Column(
            spacing: 8,
            children: [
              _buildDefaultVersionIsolationSettingBar(),

              if (isDesktop) _buildGameWindowSizeSettingBar(),

              _buildJavaSettingBar(),
              //if (gameWindowSizeSet == GameWindowSizeSet.custom)
            ],
          ),
        ),
        ContentPanelModule(
          title: '游戏内存',
          child: Column(
            spacing: 8,
            children: [
              _buildAutoMemorySettingBar(),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.fastOutSlowIn,
                alignment: Alignment.topCenter,
                child: autoMemory ? SizedBox() : _buildMemorySettingBar(),
              ),
              _buildMemoryInfo(),
            ],
          ),
        ),
        ContentPanelModule(
          title: '高级选项',
          child: Column(
            spacing: 8,
            children: [
              SwitchSettingBar(
                title: '使用高性能显卡',
                value: useGoodGPU,
                onChanged: (value) {
                  setState(() {
                    launchOptions.javaOptions.useBetterGPU = value;
                    config.save();
                  });
                },
              ),
              // 只有装过 Steam 版才有意义：Steam 没在跑时游戏拿不到 Steam API
              if (hasSteamVersion)
                SwitchSettingBar(
                  title: '自动唤醒 Steam',
                  value: autoWakeSteam,
                  onChanged: (value) {
                    setState(() {
                      launchOptions.autoWakeSteam = value;
                      config.save();
                    });
                  },
                ),
              // 桌面才有意义：安卓同一时间只有一个游戏界面
              if (isDesktop)
                SwitchSettingBar(
                  title: '多游戏运行',
                  value: launchOptions.multiGame,
                  onChanged: (value) {
                    setState(() {
                      launchOptions.multiGame = value;
                      config.save();
                    });
                  },
                ),
              InputSettingBar(title: 'jvm虚拟机参数'),
              // Android 独有：运行环境（Java / 桥 / 适配层）单独一页，这里只留入口
              if (Platform.isAndroid) _buildMobileRuntimeEntry(),
            ],
          ),
        ),
        SizedBox(height: 8),
        if (config.versionOptions.selectedVersion != null)
          Center(
            child: ReboundButton(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              borderRadius: BorderRadius.circular(16),
              pressedScale: 0.9,
              elevation: 2,
              hoverElevation: 4,
              child: Row(
                mainAxisSize: .min,
                spacing: 8,
                children: [
                  Icon(Icons.launch, size: 40),
                  Text(
                    '转到单独版本设置',
                    style: Theme.of(context).textTheme.displayMedium,
                  ),
                ],
              ),
              onTap: () {
                _routeToVersionSetting();
              },
            ),
          ),
        SizedBox(height: 8),
      ],
    );
  }
}
