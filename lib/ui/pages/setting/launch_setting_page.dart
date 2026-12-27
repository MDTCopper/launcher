import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/domain/bridge_installer.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_entry_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_expand.dart';
import 'package:copper_launcher/ui/components/core/cu_help_link_button.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/dropdown_layer.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/selection/adaptive_select.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/dialog/java_download_dialog.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/io/java/java_compat.dart';
import 'package:copper_launcher/util/io/java/java_finder.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'jvm_setting_widgets.dart';
import 'mobile_runtime_page.dart';

/// 启动项设置页
///
/// 桌面端保持启动选项 / 游戏内存 / 高级选项 / 版本专属设置四张卡；
/// 移动端精简为运行环境（含 ART / JVM 二级页入口与「当前版本使用」标识）、
/// 常规启动（隔离 + 游戏内存）和版本专属设置三张卡。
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
  final int _enterEpoch = 0;

  LaunchOptions get launchOptions => config.setting.launchOptions;

  Set<VersionIsolation> get versionIsolationSet =>
      launchOptions.versionIsolationSet;

  GameWindowSizeSet get gameWindowSizeSet => launchOptions.gameWindowSizeSet;

  WindowSize get customWindowSize => launchOptions.customWindowSize;

  JavaOptions get javaOptions => launchOptions.javaOptions;

  String get javaSelect => javaOptions.selectedJava;

  List<JavaInfo> get javas => javaOptions.javas;

  bool get useGoodGPU => launchOptions.javaOptions.useBetterGPU;

  bool get autoWakeSteam => launchOptions.autoWakeSteam;

  /// 配置里有没有 Steam 版：没有就不显示「自动唤醒 Steam」（用不上）
  bool get hasSteamVersion => config.versionOptions.versionFolds.any(
    (fold) => fold.versions.any((version) => version.steam),
  );

  late final TextEditingController widthController;
  late final TextEditingController heightController;

  /// JVM 参数输入框（桌面端）
  late final TextEditingController jvmParameterController =
      TextEditingController(text: javaOptions.jvmParameter);

  /// 移动端运行环境状态
  BridgeRuntimeStatus? _mobileStatus;

  void _persistJvmParameter() {
    final text = jvmParameterController.text;
    if (javaOptions.jvmParameter == text) return;
    javaOptions.jvmParameter = text;
    config.save();
  }

  Future<void> _refreshMobileStatus() async {
    if (!Platform.isAndroid) return;
    final status = await BridgeInstaller.readRuntimeStatus();
    if (!mounted) return;
    setState(() => _mobileStatus = status);
  }

  Future<void> _routeToMobileBackend(String routeKey) async {
    await Navigator.pushNamed(context, routeKey);
    if (mounted) unawaited(_refreshMobileStatus());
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

  void _resetCustomWindowInputs() {
    final size = customWindowSize;
    setState(() {
      widthController.text = size.width.toString();
      heightController.text = size.height.toString();
    });
  }

  bool searching = false;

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
      javaOptions.javas.add(JavaInfo(path: storedPath, version: version));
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

    if (Platform.isAndroid) {
      unawaited(_refreshMobileStatus());
    }
    final size = launchOptions.customWindowSize;
    widthController = TextEditingController(text: '${size.width}')
      ..addListener(() => setState(() {}));
    heightController = TextEditingController(text: '${size.height}')
      ..addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _persistJvmParameter();
    widthController.dispose();
    heightController.dispose();
    jvmParameterController.dispose();
    super.dispose();
  }

  JavaInfo? get _selectedJavaInfo {
    for (final java in javas) {
      if (java.path == javaSelect) return java;
    }
    return null;
  }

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
    final isAndroid = Platform.isAndroid;
    final isNarrow = VersionSettingRow.isNarrowLayout(context);
    final pagePadding = isNarrow ? AppSpacing.group : AppSpacing.section;

    var order = 0;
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
        if (isAndroid) ...[
          _buildMobileRuntimeSummaryCard(order: order++),
          _buildMobileGeneralCard(order: order++),
        ] else ...[
          _buildStartupCard(isDesktop: isDesktop, order: order++),
          if (isDesktop)
            JvmMemorySettingCard(
              enterKey: 'launch-setting-memory',
              order: order++,
              enterEpoch: _enterEpoch,
              onRamRead: () => LaunchSettingPage.debugRamReadCount++,
            ),
          if (isDesktop) _buildAdvancedCard(order: order++),
        ],
        if (config.versionOptions.selectedVersion != null)
          _buildVersionSettingCard(order: order++),
        const ShellBottomNavSpacer(),
      ],
    );
  }

  /// 移动端运行环境总览卡：状态 + 当前版本使用标签 + 一键装齐 + 两个后端二级页入口
  Widget _buildMobileRuntimeSummaryCard({required int order}) {
    final l10n = AppLocalizations.of(context);
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    final selected = config.versionOptions.selectedVersion;
    final isUsingApk = selected?.isApk == true;
    final isUsingJar = selected != null && !selected.isApk;
    final artReady = _mobileStatus?.androidWrapperReady ?? false;
    final jvmReady = _mobileStatus?.isReady ?? false;

    final currentLabel = isZh ? '当前版本使用' : 'Active version';
    final artTitle = isZh ? 'APK 运行环境（ART）' : 'APK Runtime (ART)';
    final jvmTitle = isZh ? 'JAR 运行环境（JVM）' : 'JAR Runtime (JVM)';
    final artSub = isZh ? '组件管理、调试日志' : 'Components & debug log';
    final jvmSub = isZh ? '渲染 / ANGLE、参数与组件' : 'Renderer, ANGLE, args & components';

    return VersionSettingCard(
      enterKey: 'launch-setting-mobile-runtime',
      order: order,
      enterEpoch: _enterEpoch,
      title: isZh ? '运行环境' : 'Runtime',
      subtitle: isZh
          ? '按所选游戏版本类型自动匹配对应环境'
          : 'Automatically matches your selected game format',
      showDividers: false,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.related,
          children: [
            _MobileBackendStatusRow(
              title: isZh ? 'ART（APK）' : 'ART (APK)',
              isCurrent: isUsingApk,
              currentLabel: currentLabel,
              statusLabel: artReady ? l10n.mrStatusReady : l10n.mrNotInstalled,
              statusTone: artReady ? CuBadgeTone.success : CuBadgeTone.warning,
              anchor: HelpAnchor.artBackend,
              helpTooltip: isZh ? '查看 ART 说明' : 'Learn about ART',
            ),
            _MobileBackendStatusRow(
              title: isZh ? 'JVM（JAR）' : 'JVM (JAR)',
              isCurrent: isUsingJar,
              currentLabel: currentLabel,
              statusLabel: jvmReady ? l10n.mrStatusReady : l10n.mrStatusIncomplete,
              statusTone: jvmReady ? CuBadgeTone.success : CuBadgeTone.warning,
              anchor: HelpAnchor.jvmBackend,
              helpTooltip: isZh ? '查看 JVM 说明' : 'Learn about JVM',
            ),
            CuButton(
              label: l10n.mrInstallAllBtn,
              icon: CuIcons.downloadCircle,
              kind: CuButtonKind.solid,
              expanded: true,
              onTap: () => MobileRuntimePage.runOneClickInstall(
                context,
                onCompleted: _refreshMobileStatus,
              ),
            ),
            const SizedBox(height: AppSpacing.tight),
            CuEntryTile(
              icon: CuIcons.smartphone,
              title: artTitle,
              subtitle: isUsingApk ? '$currentLabel · $artSub' : artSub,
              onTap: () => _routeToMobileBackend(mobileArtRuntimePageRouteKey),
            ),
            CuEntryTile(
              icon: CuIcons.java,
              title: jvmTitle,
              subtitle: isUsingJar ? '$currentLabel · $jvmSub' : jvmSub,
              onTap: () => _routeToMobileBackend(mobileJvmRuntimePageRouteKey),
            ),
          ],
        ),
      ],
    );
  }

  /// 移动端常规启动卡：合并「版本隔离」与「游戏内存」
  Widget _buildMobileGeneralCard({required int order}) {
    final isZh = Localizations.localeOf(context).languageCode == 'zh';
    return VersionSettingCard(
      enterKey: 'launch-setting-mobile-general',
      order: order,
      enterEpoch: _enterEpoch,
      title: isZh ? '常规启动' : 'General launch',
      subtitle: isZh
          ? '版本隔离与内存分配'
          : 'Version isolation and memory allocation',
      dividerAfter: const {0},
      children: [
        _buildIsolationRow(),
        JvmMemorySettingRows(
          onRamRead: () => LaunchSettingPage.debugRamReadCount++,
        ),
      ],
    );
  }

  /// 启动选项（桌面端）：隔离 / 窗口大小 / Java 运行时
  Widget _buildStartupCard({required bool isDesktop, required int order}) {
    final rows = <Widget>[
      _buildIsolationRow(),
      if (isDesktop) _buildWindowSizeRow(),
      if (isDesktop)
        CuExpand(
          expanded: gameWindowSizeSet == GameWindowSizeSet.custom,
          child: _buildCustomWindowSizeRow(),
        ),
      if (isDesktop) _buildJavaRow(),
      if (isDesktop) _buildJavaActionGrid(),
    ];
    final dividerAfter = <int>{if (isDesktop) ...[0, 2]};
    return VersionSettingCard(
      enterKey: 'launch-setting-startup',
      order: order,
      enterEpoch: _enterEpoch,
      title: AppLocalizations.of(context).launchSettingOptionsTitle,
      subtitle: isDesktop
          ? AppLocalizations.of(context).launchSettingOptionsSubtitleDesktop
          : AppLocalizations.of(context).launchSettingOptionsSubtitleAndroid,
      dividerAfter: dividerAfter,
      children: rows,
    );
  }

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
          DropdownOption(
            value: .be,
            label: AppLocalizations.of(context).launchSettingEditionBe,
          ),
          DropdownOption(
            value: .mindustry,
            label: AppLocalizations.of(context).launchSettingEditionRelease,
          ),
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

  Widget _buildCustomWindowSizeRow() {
    return _buildRow(
      title: AppLocalizations.of(context).launchSettingCustomWindowTitle,
      description: AppLocalizations.of(context).launchSettingCustomWindowDesc,
      stacked: true,
      control: ConstrainedBox(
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
                label: java.version == null
                    ? AppLocalizations.of(context).launchSettingJavaUnknown
                    : 'Java ${java.version}',
                subtitle: (Platform.isAndroid || Platform.isIOS)
                    ? null
                    : java.resolvedPath,
                hint: (Platform.isAndroid || Platform.isIOS)
                    ? null
                    : java.resolvedPath,
              ),
        ],
        value: javaSelect,
        hint: AppLocalizations.of(context).launchSettingJavaAuto,
        headSubtitle:
            (Platform.isAndroid || Platform.isIOS) ? null : selected?.resolvedPath,
        headHint:
            (Platform.isAndroid || Platform.isIOS) ? null : selected?.resolvedPath,
        onChanged: (value) {
          setState(() {
            launchOptions.javaOptions.selectedJava = value;
            config.save();
          });
        },
      ),
    );
  }

  Widget _buildJavaActionGrid() {
    final items = <_QuickAction>[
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
      _QuickAction(
        label: AppLocalizations.of(context).launchSettingJavaAutoSearch,
        icon: CuIcons.search,
        onTap: _searchJava,
      ),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
      child: _QuickActionGrid(items: items),
    );
  }

  /// 桌面端高级选项：显卡 / Steam 唤醒 / 多开 / JVM 参数
  Widget _buildAdvancedCard({required int order}) {
    final l10n = AppLocalizations.of(context);
    final rows = <Widget>[
      _buildRow(
        title: l10n.launchSettingGpuTitle,
        description: l10n.launchSettingGpuDesc,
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
      if (hasSteamVersion)
        _buildRow(
          title: l10n.launchSettingSteamTitle,
          description: l10n.launchSettingSteamDesc,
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
      _buildRow(
        title: l10n.launchSettingMultiInstanceTitle,
        description: l10n.launchSettingMultiInstanceDesc,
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
        title: l10n.launchSettingJvmArgsTitle,
        description: l10n.launchSettingJvmArgsDesc,
        stacked: true,
        control: CuTextField(
          controller: jvmParameterController,
          hint: l10n.launchSettingJvmArgsHint,
          maxLines: 3,
          minLines: 3,
          onSubmitted: (_) => _persistJvmParameter(),
        ),
      ),
    ];
    return VersionSettingCard(
      enterKey: 'launch-setting-advanced',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.launchSettingAdvancedTitle,
      subtitle: l10n.launchSettingAdvancedSubtitleDesktop,
      children: rows,
    );
  }

  /// 版本专属设置入口
  Widget _buildVersionSettingCard({required int order}) {
    return VersionSettingCard(
      enterKey: 'launch-setting-version',
      order: order,
      enterEpoch: _enterEpoch,
      title: AppLocalizations.of(context).launchSettingPerVersionTitle,
      subtitle: AppLocalizations.of(context).launchSettingPerVersionSubtitle,
      showDividers: false,
      children: [
        CuEntryTile(
          icon: CuIcons.tune,
          title: AppLocalizations.of(context).launchSettingOpenVersionSettingTitle,
          subtitle: AppLocalizations.of(context).launchSettingOpenVersionSettingDesc,
          onTap: _routeToVersionSetting,
        ),
      ],
    );
  }
}

class _MobileBackendStatusRow extends StatelessWidget {
  const _MobileBackendStatusRow({
    required this.title,
    required this.isCurrent,
    required this.currentLabel,
    required this.statusLabel,
    required this.statusTone,
    required this.anchor,
    required this.helpTooltip,
  });

  final String title;
  final bool isCurrent;
  final String currentLabel;
  final String statusLabel;
  final CuBadgeTone statusTone;
  final HelpAnchor anchor;
  final String helpTooltip;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Row(
      spacing: AppSpacing.tight,
      children: [
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodyMedium?.copyWith(color: colors.itemPrimary),
          ),
        ),
        HelpLinkButton(anchor: anchor, tooltip: helpTooltip),
        if (isCurrent)
          CuBadge(label: currentLabel, tone: CuBadgeTone.accent),
        const Spacer(),
        CuBadge(label: statusLabel, tone: statusTone),
      ],
    );
  }
}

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

class _QuickActionGrid extends StatelessWidget {
  const _QuickActionGrid({required this.items});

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
