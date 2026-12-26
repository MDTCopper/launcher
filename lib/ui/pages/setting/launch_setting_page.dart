import 'dart:async';
import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/domain/angle_library.dart';
import 'package:copper_launcher/domain/bridge_installer.dart';
import 'package:copper_launcher/domain/bridge_launch_params.dart';
import 'package:copper_launcher/domain/payload_import.dart';
import 'package:copper_launcher/domain/bridge_runtime_options.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_entry_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_expand.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/selection/adaptive_select.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/overlay_layer/dropdown_layer.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/dialog/java_download_dialog.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/io/java/java_compat.dart';
import 'package:copper_launcher/util/io/java/java_finder.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:file_selector/file_selector.dart' show XTypeGroup;
import 'package:flutter/foundation.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

import 'jvm_setting_widgets.dart';
import 'copper_loader_card.dart';
import 'mobile_runtime_page.dart';

/// 启动项设置页
///
/// 版面按「多分组设置页」：启动选项（隔离 / 窗口 / Java）、游戏内存、高级选项、
/// 移动端运行环境（Android）与版本专属设置各一张卡；桌面端与安卓端平级展开各自运行时配置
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

  /// 移动端全局后端配置（ART / JVM 后端选项）
  BridgeRuntimeOptions _mobileOptions = BridgeRuntimeOptions();
  BridgeRuntimeStatus? _mobileStatus;
  List<AngleEntry> _angleEntries = const [];
  bool _angleCustomPathMode = false;

  /// JVM 后端附加桥参数输入框（Android）
  late final TextEditingController bridgeExtraArgsController;

  /// JVM 后端自定义 ANGLE 库目录输入框（Android）
  late final TextEditingController bridgeAnglePathController;

  /// JVM 参数写回配置：内容没变就不写；回车与离开页面（dispose）共用这一份
  void _persistJvmParameter() {
    final text = jvmParameterController.text;
    if (javaOptions.jvmParameter == text) return;
    javaOptions.jvmParameter = text;
    config.save();
  }

  /// 移动端附加桥参数写回 runtime.json
  void _persistBridgeExtraArgs() {
    if (!Platform.isAndroid) return;
    final text = bridgeExtraArgsController.text.trim();
    if (_mobileOptions.bridgeExtraArgs == text) return;
    _mobileOptions.bridgeExtraArgs = text;
    unawaited(_mobileOptions.save());
  }

  /// 移动端自定义 ANGLE 库目录写回 runtime.json
  void _persistBridgeAnglePath() {
    if (!Platform.isAndroid || !_angleCustomPathMode) return;
    final text = bridgeAnglePathController.text.trim();
    if (_mobileOptions.bridgeAnglePath == text) return;
    _mobileOptions.bridgeAnglePath = text;
    unawaited(_mobileOptions.save());
  }

  void _reloadMobileRuntimeOptions() {
    if (!mounted || !Platform.isAndroid) return;
    final fresh = BridgeRuntimeOptions.load();
    final entries = AngleLibrary.listEntries();
    final isCustom =
        fresh.bridgeAnglePath.isNotEmpty &&
        AngleLibrary.nameFromKey(fresh.bridgeAnglePath) == null;
    setState(() {
      _mobileOptions = fresh;
      _angleEntries = entries;
      _angleCustomPathMode = isCustom;
      if (isCustom && bridgeAnglePathController.text != fresh.bridgeAnglePath) {
        bridgeAnglePathController.text = fresh.bridgeAnglePath;
      }
    });
    unawaited(_refreshMobileStatus());
  }

  Future<void> _refreshMobileStatus() async {
    final status = await BridgeInstaller.readRuntimeStatus();
    if (!mounted) return;
    setState(() => _mobileStatus = status);
  }

  Future<void> _routeToMobileRuntime() async {
    await Navigator.pushNamed(context, mobileRuntimePageRouteKey);
    if (mounted) _reloadMobileRuntimeOptions();
  }
  Future<String?> _promptAngleName({
    required String title,
    required String message,
    required String hint,
    required String initialValue,
  }) async {
    var draft = initialValue;
    final l10n = AppLocalizations.of(context);
    final confirmed = await CuDialog.show(
      context,
      kind: CuDialogKind.content,
      title: title,
      message: message,
      content: _AngleDialogNameField(
        initialValue: initialValue,
        hint: hint,
        onChanged: (value) => draft = value,
      ),
      actions: [
        CuDialogAction(label: l10n.commonCancel),
        CuDialogAction(
          label: l10n.commonConfirm,
          style: CuDialogActionStyle.primary,
        ),
      ],
    );
    if (!confirmed) return null;
    final trimmed = draft.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _importAngle({bool fromDirectory = false}) async {
    try {
      final path = fromDirectory
          ? await PathSelector.selectDirectory()
          : await PathSelector.selectFile(
              acceptedTypeGroups: const [
                XTypeGroup(
                  label: 'ANGLE Archive',
                  extensions: ['zip', 'apk', 'tar', 'gz', 'xz', 'tgz'],
                ),
              ],
            );
      if (path == null || path.isEmpty || !mounted) return;
      final suggested = AngleLibrary.suggestImportName(path);
      final chosenName = await _promptAngleName(
        title: AppL10n.current.mrAngleNameDialogTitle,
        message: AppL10n.current.mrAngleNameDialogMsg,
        hint: AppL10n.current.mrAngleNameDialogHint,
        initialValue: suggested,
      );
      if (chosenName == null || !mounted) return;
      final importedName = await AngleLibrary.importAngle(
        path,
        name: chosenName,
      );
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrImportAngleSuccess(importedName),
        icon: CuIcons.check,
        tone: CuNoticeTone.success,
      );
      _reloadMobileRuntimeOptions();
    } on PayloadImportException catch (error) {
      if (!mounted) return;
      showToast(
        context: context,
        text: error.message,
        icon: CuIcons.warning,
        tone: CuNoticeTone.danger,
      );
    } on Object {
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrImportAngleFailed,
        icon: CuIcons.warning,
        tone: CuNoticeTone.danger,
      );
    }
  }

  Future<void> _renameAngle(AngleEntry entry) async {
    final chosenName = await _promptAngleName(
      title: AppL10n.current.mrRenameAngleTitle,
      message: AppL10n.current.mrAngleNameDialogMsg,
      hint: AppL10n.current.mrAngleNameDialogHint,
      initialValue: entry.name,
    );
    if (chosenName == null || chosenName == entry.name || !mounted) return;
    try {
      final renamed = await AngleLibrary.renameEntry(entry.name, chosenName);
      if (!renamed) return;
      final newName = AngleLibrary.sanitizeName(chosenName);
      final oldKey = AngleLibrary.managedKey(entry.name);
      final newKey = AngleLibrary.managedKey(newName);
      for (final fold in config.versionOptions.versionFolds) {
        for (final version in fold.versions) {
          final params = BridgeLaunchParams.loadFor(version);
          if (params.anglePath == oldKey) {
            await BridgeLaunchParams.saveFor(
              version,
              glMode: params.glModeOverride,
              angle: params.angleOverride,
              anglePath: newKey,
              noJvmArgs: params.noJvmArgsOverride,
              logLevel: params.logLevelOverride,
              logcat: params.logcatOverride,
              extraArgs: params.extraArgs,
              bridgeTag: params.bridgeTagOverride,
            );
          }
        }
      }
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrRenameAngleSuccess(newName),
        icon: CuIcons.check,
        tone: CuNoticeTone.success,
      );
      _reloadMobileRuntimeOptions();
    } on PayloadImportException catch (error) {
      if (!mounted) return;
      showToast(
        context: context,
        text: error.message,
        icon: CuIcons.warning,
        tone: CuNoticeTone.danger,
      );
    } on Object {
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrRenameAngleFailed,
        icon: CuIcons.warning,
        tone: CuNoticeTone.danger,
      );
    }
  }

  void _confirmDeleteAngle(AngleEntry entry) {
    final l10n = AppLocalizations.of(context);
    CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: l10n.mrDeleteVersionTitle,
      message: l10n.mrDeleteVersionMsg(entry.name),
      actions: [
        CuDialogAction(label: l10n.commonCancel),
        CuDialogAction(
          label: l10n.commonDelete,
          style: CuDialogActionStyle.danger,
          onTap: () async {
            final ok = await AngleLibrary.deleteEntry(entry.name);
            if (!mounted) return;
            showToast(
              context: context,
              text: ok
                  ? AppL10n.current.mrDeleteVersionSuccess(entry.name)
                  : AppL10n.current.mrDeleteVersionFailed(entry.name),
              icon: ok ? CuIcons.check : CuIcons.warning,
              tone: ok ? CuNoticeTone.success : CuNoticeTone.danger,
            );
            _reloadMobileRuntimeOptions();
          },
        ),
      ],
    );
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

  /// 打开下载 Java 对话框，默认选中当前版本推荐的 Java 主版本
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
      // 测试原有的java是否可用,重复版本会被覆盖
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
        // 手选的 JDK 通常在数据根外（原样绝对）；若恰好点在数据根里就记相对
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

    if (Platform.isAndroid) {
      _mobileOptions = BridgeRuntimeOptions.load();
      _angleEntries = AngleLibrary.listEntries();
      _angleCustomPathMode =
          _mobileOptions.bridgeAnglePath.isNotEmpty &&
          AngleLibrary.nameFromKey(_mobileOptions.bridgeAnglePath) == null;
      unawaited(_refreshMobileStatus());
    }
    bridgeExtraArgsController = TextEditingController(
      text: _mobileOptions.bridgeExtraArgs,
    );
    bridgeAnglePathController = TextEditingController(
      text: _angleCustomPathMode ? _mobileOptions.bridgeAnglePath : '',
    );
    final size = launchOptions.customWindowSize;
    widthController = TextEditingController(text: '${size.width}')
      ..addListener(() => setState(() {}));
    heightController = TextEditingController(text: '${size.height}')
      ..addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    // 填了没回车就离开页面：与配置不同才补存
    _persistJvmParameter();
    _persistBridgeExtraArgs();
    _persistBridgeAnglePath();
    widthController.dispose();
    heightController.dispose();
    jvmParameterController.dispose();
    bridgeExtraArgsController.dispose();
    bridgeAnglePathController.dispose();
    super.dispose();
  }

  // ── 数据处理 ──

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
        _buildStartupCard(isDesktop: isDesktop, order: order++),
        if (isAndroid) _buildMobileRuntimeSummaryCard(order: order++),
        if (isDesktop || isAndroid)
          CopperLoaderSettingCard(order: order++, enterEpoch: _enterEpoch),
        if (isDesktop || isAndroid)
          JvmMemorySettingCard(
            enterKey: 'launch-setting-memory',
            order: order++,
            enterEpoch: _enterEpoch,
            onRamRead: () => LaunchSettingPage.debugRamReadCount++,
          ),
        if (isDesktop) _buildAdvancedCard(order: order++),
        if (isAndroid) _buildJvmBackendCard(order: order++),
        if (isAndroid) _buildArtBackendCard(order: order++),
        if (config.versionOptions.selectedVersion != null)
          _buildVersionSettingCard(order: order++),
        // 竖屏底部浮岛占位：滚到底时最后一张卡不会被导航岛压住
        const ShellBottomNavSpacer(),
      ],
    );
  }

  /// 启动选项：隔离 / 窗口大小 / Java 运行时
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
    // 分组：隔离 | 窗口大小（含自定义展开） | Java（仅桌面）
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

  /// 高级选项：桌面端（显卡 / Steam 唤醒 / 多开 / JVM 参数）；安卓端（JVM 后端渲染 / logcat / JVM 参数 / 附加桥参数 / ART 调试日志）
  /// Android JVM 后端 ANGLE 图形库选择：关闭 / 系统自带 / 已导入库 / 自定义路径
  Widget _buildBridgeAngleSourceRow(AppLocalizations l10n) {
    final managedName = AngleLibrary.nameFromKey(_mobileOptions.bridgeAnglePath);
    final selectedValue = _angleCustomPathMode
        ? 'custom'
        : managedName != null
        ? AngleLibrary.managedKey(managedName)
        : _mobileOptions.bridgeAngle
        ? 'system'
        : 'off';
    final managedNames = <String>[
      for (final entry in _angleEntries) entry.name,
      if (managedName != null &&
          !_angleEntries.any((entry) => entry.name == managedName))
        managedName,
    ];
    return _buildRow(
      title: l10n.launchSettingBridgeAngleSourceTitle,
      description: l10n.launchSettingBridgeAngleSourceDesc,
      controlWidth: 300,
      controlKind: 'select',
      stretchControl: true,
      control: CuSelect<String>(
        value: selectedValue,
        expanded: true,
        options: [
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
            if (value == 'off') {
              _angleCustomPathMode = false;
              _mobileOptions.bridgeAngle = false;
              _mobileOptions.bridgeAnglePath = '';
            } else if (value == 'system') {
              _angleCustomPathMode = false;
              _mobileOptions.bridgeAngle = true;
              _mobileOptions.bridgeAnglePath = '';
            } else if (value == 'custom') {
              _angleCustomPathMode = true;
              _mobileOptions.bridgeAngle = false;
              _mobileOptions.bridgeAnglePath =
                  bridgeAnglePathController.text.trim();
            } else {
              _angleCustomPathMode = false;
              _mobileOptions.bridgeAngle = false;
              _mobileOptions.bridgeAnglePath = value;
            }
          });
          unawaited(_mobileOptions.save());
        },
      ),
    );
  }

  /// Android 移动运行环境概览卡：ART / JVM 状态 + 一键装齐 + 同卡二级页面入口
  Widget _buildMobileRuntimeSummaryCard({required int order}) {
    final l10n = AppLocalizations.of(context);
    final artReady = _mobileStatus?.androidWrapperReady ?? false;
    final jvmReady = _mobileStatus?.isReady ?? false;
    return VersionSettingCard(
      enterKey: 'launch-setting-mobile-runtime',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.mrOneClickTitle,
      subtitle: l10n.mrOneClickSub,
      dividerAfter: const {0, 1, 2},
      children: [
        _buildRow(
          title: l10n.mrArtBackendStatus,
          control: CuBadge(
            label: artReady ? l10n.mrStatusReady : l10n.mrNotInstalled,
            tone: artReady ? CuBadgeTone.success : CuBadgeTone.warning,
          ),
          controlMinWidth: 96,
        ),
        _buildRow(
          title: l10n.mrJvmBackendStatus,
          control: CuBadge(
            label: jvmReady ? l10n.mrStatusReady : l10n.mrStatusIncomplete,
            tone: jvmReady ? CuBadgeTone.success : CuBadgeTone.warning,
          ),
          controlMinWidth: 96,
        ),
        CuButton(
          label: l10n.mrInstallAllBtn,
          icon: CuIcons.downloadCircle,
          kind: CuButtonKind.solid,
          expanded: true,
          onTap: () => MobileRuntimePage.runOneClickInstall(
            context,
            onCompleted: _reloadMobileRuntimeOptions,
          ),
        ),
        CuEntryTile(
          icon: CuIcons.toolbox,
          title: l10n.mrManageComponentsTitle,
          subtitle: l10n.mrManageComponentsSub,
          onTap: _routeToMobileRuntime,
        ),
      ],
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

  /// ANGLE 图形库管理块（归属 JVM 后端选项卡片内）：已导入库列表 + 压缩包/目录导入
  Widget _buildAngleManagementBlock(AppLocalizations l10n) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final activeManagedName = AngleLibrary.nameFromKey(
      _mobileOptions.bridgeAnglePath,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        if (_angleEntries.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.tight,
            children: [
              Text(
                l10n.mrInstalledVersionsTitle,
                style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
              ),
              for (final entry in _angleEntries)
                Row(
                  spacing: AppSpacing.related,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium?.copyWith(
                              color: colors.itemPrimary,
                            ),
                          ),
                          Text(
                            l10n.mrAngleEntrySub(
                              '${entry.soCount}',
                              formatBytes(entry.bytes),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.itemHint,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (entry.name == activeManagedName)
                      CuBadge(
                        label: l10n.commonCurrent,
                        tone: CuBadgeTone.success,
                      ),
                    CuIconButton.compact(
                      icon: CuIcons.edit,
                      hint: l10n.commonRename,
                      onTap: () => _renameAngle(entry),
                    ),
                    CuIconButton.compact(
                      icon: CuIcons.trash,
                      hint: l10n.commonDelete,
                      onTap: () => _confirmDeleteAngle(entry),
                    ),
                  ],
                ),
            ],
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            final archiveBtn = CuButton(
              label: l10n.mrImportAngleArchiveBtn,
              icon: CuIcons.fileOpen,
              kind: CuButtonKind.plain,
              expanded: true,
              onTap: () => _importAngle(fromDirectory: false),
            );
            final dirBtn = CuButton(
              label: l10n.mrImportAngleDirBtn,
              icon: CuIcons.folder,
              kind: CuButtonKind.plain,
              expanded: true,
              onTap: () => _importAngle(fromDirectory: true),
            );
            if (constraints.maxWidth < 340) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.related,
                children: [archiveBtn, dirBtn],
              );
            }
            return Row(
              spacing: AppSpacing.related,
              children: [
                Expanded(child: archiveBtn),
                Expanded(child: dirBtn),
              ],
            );
          },
        ),
      ],
    );
  }

  /// Android 全局 JVM 后端选项（独立卡片）
  Widget _buildJvmBackendCard({required int order}) {
    final l10n = AppLocalizations.of(context);
    final rows = <Widget>[
      _buildRow(
        title: l10n.launchSettingBridgeRendererTitle,
        description: l10n.launchSettingBridgeRendererDesc,
        controlWidth: VersionSettingRow.controlWidthWide,
        control: AdaptiveSelect<BridgeGlMode>(
          options: [
            CuSelectOption(
              value: BridgeGlMode.auto,
              label: l10n.bridgeGlModeAuto,
            ),
            const CuSelectOption(value: BridgeGlMode.gl3, label: 'GL3'),
            const CuSelectOption(value: BridgeGlMode.gl2, label: 'GL2'),
          ],
          value: _mobileOptions.bridgeGlMode,
          onChanged: (mode) {
            setState(() {
              _mobileOptions.bridgeGlMode = mode;
            });
            unawaited(_mobileOptions.save());
          },
        ),
      ),
      _buildBridgeAngleSourceRow(l10n),
      if (_angleCustomPathMode)
        _buildRow(
          title: l10n.launchSettingBridgeAnglePathTitle,
          description: l10n.launchSettingBridgeAnglePathDesc,
          stacked: true,
          control: CuTextField(
            controller: bridgeAnglePathController,
            hint: l10n.launchSettingBridgeAnglePathHint,
            maxLines: 1,
            onSubmitted: (_) => _persistBridgeAnglePath(),
          ),
        ),
      _buildAngleManagementBlock(l10n),
      _buildRow(
        title: l10n.launchSettingBridgeNoJvmArgsTitle,
        description: l10n.launchSettingBridgeNoJvmArgsDesc,
        controlMinWidth: 52,
        control: CuSwitch(
          value: _mobileOptions.bridgeNoJvmArgs,
          onChanged: (value) {
            setState(() {
              _mobileOptions.bridgeNoJvmArgs = value;
            });
            unawaited(_mobileOptions.save());
          },
        ),
      ),
      _buildRow(
        title: l10n.launchSettingBridgeLogLevelTitle,
        description: l10n.launchSettingBridgeLogLevelDesc,
        controlWidth: VersionSettingRow.controlWidthWide,
        control: AdaptiveSelect<BridgeLogLevel>(
          options: [
            CuSelectOption(
              value: BridgeLogLevel.normal,
              label: l10n.bridgeLogLevelNormal,
            ),
            CuSelectOption(
              value: BridgeLogLevel.debug,
              label: l10n.bridgeLogLevelDebug,
            ),
            CuSelectOption(
              value: BridgeLogLevel.verbose,
              label: l10n.bridgeLogLevelVerbose,
            ),
          ],
          value: _mobileOptions.bridgeLogLevel,
          onChanged: (level) {
            setState(() {
              _mobileOptions.bridgeLogLevel = level;
            });
            unawaited(_mobileOptions.save());
          },
        ),
      ),
      _buildRow(
        title: l10n.launchSettingBridgeLogcatTitle,
        description: l10n.launchSettingBridgeLogcatDesc,
        controlMinWidth: 52,
        control: CuSwitch(
          value: _mobileOptions.bridgeLogcat,
          onChanged: (value) {
            setState(() {
              _mobileOptions.bridgeLogcat = value;
            });
            unawaited(_mobileOptions.save());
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
      _buildRow(
        title: l10n.launchSettingBridgeExtraArgsTitle,
        description: l10n.launchSettingBridgeExtraArgsDesc,
        stacked: true,
        control: CuTextField(
          controller: bridgeExtraArgsController,
          hint: l10n.vsBridgeExtraArgsHint,
          maxLines: 2,
          minLines: 2,
          onSubmitted: (_) => _persistBridgeExtraArgs(),
        ),
      ),
    ];
    return VersionSettingCard(
      enterKey: 'launch-setting-jvm-backend',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.launchSettingJvmBackendTitle,
      subtitle: l10n.launchSettingJvmBackendSubtitle,
      titleHelpTooltip: l10n.backendTooltipJvm,
      children: rows,
    );
  }

  /// Android 全局 ART 后端选项（独立卡片）
  Widget _buildArtBackendCard({required int order}) {
    final l10n = AppLocalizations.of(context);
    return VersionSettingCard(
      enterKey: 'launch-setting-art-backend',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.launchSettingArtBackendTitle,
      subtitle: l10n.launchSettingArtBackendSubtitle,
      titleHelpTooltip: l10n.backendTooltipArt,
      children: [
        _buildRow(
          title: l10n.launchSettingArtDebugTitle,
          description: l10n.launchSettingArtDebugDesc,
          controlMinWidth: 52,
          control: CuSwitch(
            value: _mobileOptions.androidWrapperDebug,
            onChanged: (value) {
              setState(() {
                _mobileOptions.androidWrapperDebug = value;
              });
              unawaited(_mobileOptions.save());
            },
          ),
        ),
      ],
    );
  }

  /// 版本专属设置入口：转到单个版本的设置页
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

class _AngleDialogNameField extends StatefulWidget {
  const _AngleDialogNameField({
    required this.initialValue,
    required this.hint,
    required this.onChanged,
  });

  final String initialValue;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  State<_AngleDialogNameField> createState() => _AngleDialogNameFieldState();
}

class _AngleDialogNameFieldState extends State<_AngleDialogNameField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CuTextField(
      controller: _controller,
      hint: widget.hint,
      maxLines: 1,
      onChanged: widget.onChanged,
    );
  }
}
