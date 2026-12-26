import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/domain/angle_library.dart';
import 'package:copper_launcher/domain/bridge_installer.dart';
import 'package:copper_launcher/domain/bridge_launch_params.dart';
import 'package:copper_launcher/domain/bridge_payload.dart';
import 'package:copper_launcher/domain/bridge_runtime_options.dart';
import 'package:copper_launcher/domain/payload_import.dart';
import 'package:copper_launcher/domain/jre_library.dart';
import 'package:copper_launcher/domain/loader_library.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/bridge_runtime_task.dart';
import 'package:copper_launcher/domain/tasks/loader_download_task.dart';
import 'package:copper_launcher/domain/wrapper_library.dart';
import 'package:copper_launcher/domain/wrapper_payload.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/io/git_refs.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:file_selector/file_selector.dart' show XTypeGroup;
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

/// 移动端运行环境子路由（从「启动设置」进）
const mobileRuntimePageRouteKey = '/setting/mobile_runtime';

/// 版本的「跟随最新」选项值
const _followLatest = '';

/// 移动端运行环境：统一管理 ART 后端与 JVM 后端组件、自定义加载器及游戏安卓移动库
///
/// 架构层序：
/// - ART 后端 → android-wrapper → 游戏 APK
/// - JVM 后端 → Java (JRE) + android-bridge → 可选自定义加载器（Copper Loader + loader-wrapper）→ 游戏 JAR + 游戏安卓移动库
class MobileRuntimePage extends StatelessWidget {
  const MobileRuntimePage({super.key});

  /// 仅供测试：替换可下载版本列表的来源，避免用例发起真实网络请求
  @visibleForTesting
  static Future<({List<String> jreVersions, List<String> bridgeTags})>
  Function()?
  debugVersionsLoader;

  @override
  Widget build(BuildContext context) {
    final narrow = AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(context));
    final padding = narrow ? AppSpacing.group : AppSpacing.section;

    return CuListView(
      padding: EdgeInsets.fromLTRB(padding, padding, padding, 0),
      children: const [
        MobileRuntimeSection(
          startOrder: 1,
          enterEpoch: 0,
          showPlatformWarning: true,
        ),
        ShellBottomNavSpacer(),
      ],
    );
  }
}

/// 移动端运行环境卡片组：可直接内联展开在「启动设置」中，也可由 [MobileRuntimePage] 独立承载
class MobileRuntimeSection extends StatefulWidget {
  const MobileRuntimeSection({
    super.key,
    this.startOrder = 1,
    this.enterEpoch = 0,
    this.showPlatformWarning = false,
    this.onRuntimeChanged,
  });

  /// 首张卡片的入场序号
  final int startOrder;

  /// 卡片入场代号
  final int enterEpoch;

  /// 非 Android 平台直接打开独立页时提示当前平台用不到
  final bool showPlatformWarning;

  /// 运行环境变更回调（导入 / 重命名 / 删除 JRE 或 ANGLE 库后通知外层刷新下拉）
  final VoidCallback? onRuntimeChanged;

  /// 本组件内部卡片数量（便于外层页面续排后续卡片的 order）
  static const int cardCount = 10;

  @override
  State<MobileRuntimeSection> createState() => _MobileRuntimeSectionState();
}

class _MobileRuntimeSectionState extends State<MobileRuntimeSection> {
  int get _enterEpoch => widget.enterEpoch;

  BridgeRuntimeStatus? _status;
  BridgeRuntimeOptions _options = BridgeRuntimeOptions();
  String? _abi;

  /// JVM 后端：android-bridge 远端可选版本
  List<String> _bridgeVersions = const [];

  /// JVM 后端：JRE 远端可选大版本
  List<String> _jreVersions = const [];

  /// JVM 后端：loader-wrapper 远端可选版本
  List<String> _wrapperVersions = const [];

  /// JVM 后端：Copper Loader 远端可选版本
  List<({String tag, String url})> _loaderReleases = const [];
  String? _selectedLoaderTag;

  /// JVM 后端：本地已安装的 Copper Loader 文件
  List<File> _localLoaders = const [];

  /// ART 后端：android-wrapper 远端可选版本
  List<String> _androidWrapperVersions = const [];

  /// ART 后端：本地已安装的 android-wrapper tag
  List<String> _localAndroidWrapperTags = const [];

  /// JVM 后端：本地已安装的 JRE 详情（含自定义命名变体）
  List<JreEntry> _localJreEntries = const [];

  /// JVM 后端：本地已导入的 ANGLE 图形库条目
  List<AngleEntry> _localAngleEntries = const [];

  bool _isLoadingVersions = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    _options = BridgeRuntimeOptions.load();
    final status = await BridgeInstaller.readRuntimeStatus();
    final abi = await BridgeInstaller.detectDeviceAbi();
    final localAndroidWrapperTags = WrapperLibrary.localWrapperTags();
    final localLoaders = LoaderLibrary.list();
    final localJreEntries = JreLibrary.listEntries();
    final localAngleEntries = AngleLibrary.listEntries();
    if (!mounted) return;
    setState(() {
      _status = status;
      _abi = abi;
      _localAndroidWrapperTags = localAndroidWrapperTags;
      _localLoaders = localLoaders;
      _localJreEntries = localJreEntries;
      _localAngleEntries = localAngleEntries;
    });
    widget.onRuntimeChanged?.call();
    _loadVersions();
  }

  /// 远端版本列表单独加载；离线或限流时保留本地版本与「跟随最新」
  Future<void> _loadVersions() async {
    setState(() => _isLoadingVersions = true);
    try {
      final useDebugLoader = MobileRuntimePage.debugVersionsLoader != null;
      final versions =
          await (MobileRuntimePage.debugVersionsLoader?.call() ??
              BridgeInstaller.fetchAvailableVersions());

      List<String> androidWrapperTags = const [];
      List<String> wrapperVersions = const [];
      List<({String tag, String url})> loaderReleases = const [];

      if (!useDebugLoader) {
        final results = await Future.wait<Object?>([
          GitRefs.fetchTags(WrapperPayload.wrapperRepo)
              .catchError((_) => const <String>[]),
          BridgeLibrary.fetchLoaderWrapperVersions()
              .catchError((_) => const <String>[]),
          LoaderLibrary.fetchReleases(limit: 15)
              .catchError((_) => const <({String tag, String url})>[]),
        ]);
        androidWrapperTags = results[0]! as List<String>;
        wrapperVersions = results[1]! as List<String>;
        loaderReleases = results[2]! as List<({String tag, String url})>;
      }

      if (!mounted) return;
      setState(() {
        _jreVersions = versions.jreVersions;
        _bridgeVersions = versions.bridgeTags;
        _androidWrapperVersions = androidWrapperTags;
        _wrapperVersions = wrapperVersions;
        _loaderReleases = loaderReleases;
        if (_selectedLoaderTag == null && loaderReleases.isNotEmpty) {
          _selectedLoaderTag = loaderReleases.first.tag;
        }
      });
    } on Object {
      // 离线或限流时保留已加载或空列表
    } finally {
      if (mounted) {
        setState(() => _isLoadingVersions = false);
      }
    }
  }

  Future<void> _saveOptions() async {
    await _options.save();
    if (!mounted) return;
    await _reload();
  }

  void _startTask(BridgeRuntimeTarget target, {required bool force}) {
    final task = BridgeRuntimeTask(target: target, force: force);
    void onTaskChanged() {
      if (task.status == TaskStatus.process) return;
      task.removeListener(onTaskChanged);
      if (mounted) _reload();
    }

    task.addListener(onTaskChanged);
    addTask(task);
    showToast(
      context: context,
      text: AppL10n.current.mrTaskQueued(target.label),
      icon: CuIcons.download,
      tone: CuNoticeTone.info,
    );
  }

  void _downloadSelectedLoader() {
    final tag = _selectedLoaderTag;
    if (tag == null || tag.isEmpty) return;
    ({String tag, String url})? release;
    for (final item in _loaderReleases) {
      if (item.tag == tag) {
        release = item;
        break;
      }
    }
    if (release == null) return;
    final task = LoaderDownloadTask(tag: release.tag, url: release.url);
    void onTaskChanged() {
      if (task.status == TaskStatus.process) return;
      task.removeListener(onTaskChanged);
      if (mounted) _reload();
    }

    task.addListener(onTaskChanged);
    addTask(task);
    showToast(
      context: context,
      text: AppL10n.current.mrTaskQueued('Copper Loader ${release.tag}'),
      icon: CuIcons.download,
      tone: CuNoticeTone.info,
    );
  }

  void _clear() {
    CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: AppL10n.current.mrCleanConfirmTitle,
      message: AppL10n.current.mrCleanConfirmMsg(
        formatBytes(_status?.totalBytes ?? 0),
      ),
      actions: [
        CuDialogAction(label: AppL10n.current.commonCancel),
        CuDialogAction(
          label: AppL10n.current.mrCleanBtn,
          style: CuDialogActionStyle.danger,
          onTap: () async {
            await BridgeInstaller.clearRuntime();
            if (!mounted) return;
            showToast(
              context: context,
              text: AppL10n.current.mrCleanedToast,
              icon: CuIcons.check,
              tone: CuNoticeTone.success,
            );
            await _reload();
          },
        ),
      ],
    );
  }

  void _clearNativeLibs() {
    final bytes = _status?.nativeLibBytes ?? 0;
    CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: AppL10n.current.mrClearNativeLibsConfirmTitle,
      message: AppL10n.current.mrClearNativeLibsConfirmMsg(formatBytes(bytes)),
      actions: [
        CuDialogAction(label: AppL10n.current.commonCancel),
        CuDialogAction(
          label: AppL10n.current.mrCleanBtn,
          style: CuDialogActionStyle.danger,
          onTap: () async {
            await BridgeLibrary.clearNativeLibs();
            if (!mounted) return;
            showToast(
              context: context,
              text: AppL10n.current.mrClearNativeLibsToast,
              icon: CuIcons.check,
              tone: CuNoticeTone.success,
            );
            await _reload();
          },
        ),
      ],
    );
  }

  void _confirmDeleteVersion({
    required String displayName,
    required Future<bool> Function() onDelete,
  }) {
    CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: AppL10n.current.mrDeleteVersionConfirmTitle(displayName),
      message: AppL10n.current.mrDeleteVersionConfirmMsg,
      actions: [
        CuDialogAction(label: AppL10n.current.commonCancel),
        CuDialogAction(
          label: AppL10n.current.commonDelete,
          style: CuDialogActionStyle.danger,
          onTap: () async {
            final deleted = await onDelete();
            if (!mounted) return;
            if (deleted) {
              showToast(
                context: context,
                text: AppL10n.current.mrDeletedVersionToast(displayName),
                icon: CuIcons.check,
                tone: CuNoticeTone.success,
              );
            }
            await _reload();
          },
        ),
      ],
    );
  }

  Future<void> _importAndroidWrapper() async {
    try {
      final path = await PathSelector.selectFile(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'Android Wrapper', extensions: ['jar']),
        ],
      );
      if (path == null || path.isEmpty) return;
      final imported = await WrapperLibrary.importWrapperJar(File(path));
      final tag =
          WrapperPayload.wrapperTagOf(imported.path) ??
          WrapperPayload.wrapperLocalTag;
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrImportAndroidWrapperSuccess(tag),
        icon: CuIcons.check,
        tone: CuNoticeTone.success,
      );
      await _reload();
    } on Object {
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrImportAndroidWrapperFailed,
        icon: CuIcons.warning,
        tone: CuNoticeTone.danger,
      );
    }
  }

  Future<String?> _promptEntryName({
    required String title,
    required String message,
    required String hint,
    required String initialValue,
  }) async {
    var latestValue = initialValue;
    final confirmed = await CuDialog.show(
      context,
      kind: CuDialogKind.confirm,
      title: title,
      message: message,
      content: _DialogNameField(
        initialValue: initialValue,
        hint: hint,
        onChanged: (value) => latestValue = value,
      ),
      actions: [
        CuDialogAction(label: AppL10n.current.commonCancel),
        CuDialogAction(
          label: AppL10n.current.commonConfirm,
          style: CuDialogActionStyle.primary,
        ),
      ],
    );
    if (!confirmed) return null;
    final value = latestValue.trim();
    return value.isEmpty ? null : value;
  }

  Future<void> _importJre({bool fromDirectory = false}) async {
    try {
      final path = fromDirectory
          ? await PathSelector.selectDirectory()
          : await PathSelector.selectFile(
              acceptedTypeGroups: const [
                XTypeGroup(
                  label: 'JRE Archive',
                  extensions: ['zip', 'tar', 'gz', 'xz', 'tgz'],
                ),
              ],
            );
      if (path == null || path.isEmpty || !mounted) return;
      final suggested = JreLibrary.suggestImportName(path);
      final chosenName = await _promptEntryName(
        title: AppL10n.current.mrJreNameDialogTitle,
        message: AppL10n.current.mrJreNameDialogMsg,
        hint: AppL10n.current.mrJreNameDialogHint,
        initialValue: suggested,
      );
      if (chosenName == null || !mounted) return;
      final jreRootPath = await BridgeLibrary.importJre(path, name: chosenName);
      final importedId = p.basename(jreRootPath);
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrImportJreSuccess(importedId),
        icon: CuIcons.check,
        tone: CuNoticeTone.success,
      );
      await _reload();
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
        text: AppL10n.current.mrImportJreFailed,
        icon: CuIcons.warning,
        tone: CuNoticeTone.danger,
      );
    }
  }

  Future<void> _renameJre(JreEntry entry) async {
    final chosenName = await _promptEntryName(
      title: AppL10n.current.mrRenameJreTitle,
      message: AppL10n.current.mrJreNameDialogMsg,
      hint: AppL10n.current.mrJreNameDialogHint,
      initialValue: entry.id,
    );
    if (chosenName == null || chosenName == entry.id || !mounted) return;
    try {
      final newId = await JreLibrary.renameVersion(entry.id, chosenName);
      // 同步更新单版本设置里绑定了旧 JRE 名称的条目
      final oldKey = JreLibrary.mindustryJavaKey(entry.id);
      final newKey = JreLibrary.mindustryJavaKey(newId);
      var configChanged = false;
      for (final fold in config.versionOptions.versionFolds) {
        for (final version in fold.versions) {
          if (version.java == oldKey) {
            version.java = newKey;
            configChanged = true;
          }
        }
      }
      if (configChanged) {
        await config.save();
      }
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrRenameJreSuccess(newId),
        icon: CuIcons.check,
        tone: CuNoticeTone.success,
      );
      await _reload();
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
        text: AppL10n.current.mrRenameJreFailed,
        icon: CuIcons.warning,
        tone: CuNoticeTone.danger,
      );
    }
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
      final chosenName = await _promptEntryName(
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
      await _reload();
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
    final chosenName = await _promptEntryName(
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
            );
          }
        }
      }
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrRenameJreSuccess(newName),
        icon: CuIcons.check,
        tone: CuNoticeTone.success,
      );
      await _reload();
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
        text: AppL10n.current.mrRenameJreFailed,
        icon: CuIcons.warning,
        tone: CuNoticeTone.danger,
      );
    }
  }

  Future<void> _importBridge() async {
    try {
      final path = await PathSelector.selectFile(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'Android Bridge', extensions: ['jar']),
        ],
      );
      if (path == null || path.isEmpty) return;
      final tag = await BridgeLibrary.importBridgeJar(File(path));
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrImportBridgeSuccess(tag),
        icon: CuIcons.check,
        tone: CuNoticeTone.success,
      );
      await _reload();
    } on Object {
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrImportBridgeFailed,
        icon: CuIcons.warning,
        tone: CuNoticeTone.danger,
      );
    }
  }

  Future<void> _importWrapper() async {
    try {
      final path = await PathSelector.selectFile(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'Loader Wrapper', extensions: ['jar']),
        ],
      );
      if (path == null || path.isEmpty) return;
      final version = await BridgeLibrary.importLoaderWrapper(File(path));
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrImportWrapperSuccess(version),
        icon: CuIcons.check,
        tone: CuNoticeTone.success,
      );
      await _reload();
    } on Object {
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrImportWrapperFailed,
        icon: CuIcons.warning,
        tone: CuNoticeTone.danger,
      );
    }
  }

  Future<void> _importLoader() async {
    try {
      final path = await PathSelector.selectFile(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'Copper Loader', extensions: ['jar']),
        ],
      );
      if (path == null || path.isEmpty) return;
      final importedPath = await LoaderLibrary.importDesktopJar(File(path));
      final ver =
          LoaderLibrary.versionOf(File(importedPath)) ??
          p.basename(importedPath);
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrLoaderImportSuccess(ver),
        icon: CuIcons.check,
        tone: CuNoticeTone.success,
      );
      await _reload();
    } on Object {
      if (!mounted) return;
      showToast(
        context: context,
        text: AppL10n.current.mrLoaderImportFailed,
        icon: CuIcons.warning,
        tone: CuNoticeTone.danger,
      );
    }
  }

  /// ART 后端 android-wrapper 下拉候选：远端 ∪ 本地 ∪ 当前钉住
  List<String> _androidWrapperChoices() {
    final tags = <String>{
      ..._androidWrapperVersions,
      ..._localAndroidWrapperTags,
      if (_options.androidWrapperTag != null &&
          _options.androidWrapperTag!.isNotEmpty)
        _options.androidWrapperTag!,
    }.toList()..sort((a, b) => WrapperPayload.compareTags(b, a));
    return tags;
  }

  /// JVM 后端 android-bridge 下拉候选：远端 ∪ 本地 ∪ 当前钉住
  List<String> _bridgeChoices(BridgeRuntimeStatus? status) {
    return <String>{
      ..._bridgeVersions,
      ...?status?.bridgeTags,
      if (_options.bridgeTag != null && _options.bridgeTag!.isNotEmpty)
        _options.bridgeTag!,
    }.toList();
  }

  /// JVM 后端 loader-wrapper 下拉候选：远端 ∪ 本地 ∪ 当前钉住
  List<String> _wrapperChoices(BridgeRuntimeStatus? status) {
    return <String>{
      ..._wrapperVersions,
      ...?status?.wrapperVersions,
      if (_options.wrapperVersion != null &&
          _options.wrapperVersion!.isNotEmpty)
        _options.wrapperVersion!,
    }.toList();
  }

  /// 一行「版本 · 占用」，没装给「未安装」
  String _installedLine(String? version, int bytes) =>
      version == null
          ? AppL10n.current.mrNotInstalled
          : '$version · ${formatBytes(bytes)}';

  /// 格式化 JRE 显示名：纯数字大版本显示 `Java 25`，自定义变体直接显示名称
  String _formatJreDisplayName(String id) =>
      int.tryParse(id) != null ? 'Java $id' : id;

  /// Java 那一行：纯数字按 `Java 25` 显示，自定义变体按条目名显示；没装给「未安装」
  String _jreLine(BridgeRuntimeStatus? status) {
    final version = status?.jreVersion;
    if (version == null) return AppL10n.current.mrNotInstalled;
    if (status?.jreInstalled != true) {
      return AppL10n.current.mrJavaNotInstalled(version);
    }
    return '${_formatJreDisplayName(version)} · ${formatBytes(status!.jreBytes)}';
  }

  /// Java 下拉候选：本地已装（含自定义变体） ∪ 远端大版本 ∪ 当前钉住
  List<String> _jreChoices(BridgeRuntimeStatus? status) {
    final versions = <String>{
      ...?status?.jreVersions,
      ..._jreVersions,
      if (_options.jreVersion != null && _options.jreVersion!.isNotEmpty)
        _options.jreVersion!,
    }.toList();
    int? majorOf(String id) {
      final pure = int.tryParse(id);
      if (pure != null) return pure;
      for (final entry in _localJreEntries) {
        if (entry.id == id && entry.majorVersion != null) {
          return int.tryParse(entry.majorVersion!);
        }
      }
      final m = RegExp(r'(\d+)').firstMatch(id);
      return m == null ? null : int.tryParse(m.group(1)!);
    }

    versions.sort((a, b) {
      final am = majorOf(a);
      final bm = majorOf(b);
      if (am != null && bm != null && am != bm) return bm.compareTo(am);
      if (am != null && bm == null) return -1;
      if (am == null && bm != null) return 1;
      return a.toLowerCase().compareTo(b.toLowerCase());
    });
    return versions;
  }

  /// 下拉里的一项：说清是已装、能下，还是上游没有
  String _jreOptionLabel(String version, BridgeRuntimeStatus? status) {
    final isNumeric = int.tryParse(version) != null;
    if ((status?.jreVersions ?? const <String>[]).contains(version)) {
      if (isNumeric) {
        return AppL10n.current.mrJavaInstalled(version);
      }
      JreEntry? matched;
      for (final entry in _localJreEntries) {
        if (entry.id == version) {
          matched = entry;
          break;
        }
      }
      final majorHint =
          matched?.majorVersion != null ? ' (Java ${matched!.majorVersion})' : '';
      return '$version$majorHint';
    }
    if (_jreVersions.contains(version)) {
      return AppL10n.current.mrJavaDownloadable(version);
    }
    if (_jreVersions.isEmpty) {
      return AppL10n.current.mrJavaNotInstalledParen(version);
    }
    return AppL10n.current.mrJavaUnavailable(version);
  }

  /// 设置行：标题 + 最多两行说明 + 右侧控件；空间不够时上下排布
  Widget _buildRow({
    required String title,
    String description = '',
    required Widget control,
    double? controlWidth,
    double controlMinWidth = 110,
    bool stacked = false,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow =
            VersionSettingRow.isNarrowLayout(context) ||
            constraints.maxWidth < 460 ||
            constraints.maxWidth < controlMinWidth + 220;
        return VersionSettingRow(
          title: title,
          description: description,
          control: control,
          controlWidth: controlWidth,
          controlMinWidth: controlMinWidth,
          stacked: stacked ? true : null,
          narrow: narrow,
        );
      },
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

  /// 卡内说明文字
  Widget _buildCaption(String text) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Text(
      text,
      style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
    );
  }

  /// 主行动按钮：整卡宽的标准按钮
  Widget _buildPrimaryAction({
    required String label,
    required IconData icon,
    required VoidCallback? onTap,
  }) {
    return CuButton(
      label: label,
      icon: icon,
      kind: CuButtonKind.solid,
      expanded: true,
      enabled: onTap != null,
      onTap: onTap ?? () {},
    );
  }

  /// 本地已安装版本列表（支持单项重命名与删除，窄屏安全不溢出）
  Widget _buildInstalledVersionList({
    required List<
      ({
        String label,
        String? subtitle,
        bool active,
        VoidCallback? onRename,
        VoidCallback onDelete,
      })
    >
    items,
  }) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.tight,
      children: [
        Text(
          l10n.mrInstalledVersionsTitle,
          style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
        ),
        for (final item in items)
          Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.itemPrimary,
                      ),
                    ),
                    if (item.subtitle != null)
                      Text(
                        item.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.itemHint,
                        ),
                      ),
                  ],
                ),
              ),
              if (item.active)
                CuBadge(
                  label: l10n.commonCurrent,
                  tone: CuBadgeTone.success,
                ),
              if (item.onRename != null)
                CuIconButton.compact(
                  icon: CuIcons.edit,
                  hint: l10n.commonRename,
                  onTap: item.onRename!,
                ),
              CuIconButton.compact(
                icon: CuIcons.trash,
                hint: l10n.commonDelete,
                onTap: item.onDelete,
              ),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final isReady = status?.isReady ?? false;

    var order = widget.startOrder;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showPlatformWarning && !Platform.isAndroid)
          _stagedBlock(
            0,
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.section),
              child: CuNotice(
                tone: CuNoticeTone.warning,
                title: AppLocalizations.of(context).mrNotAndroidTitle,
                text:
                    '${AppLocalizations.of(context).mrNotAndroidPrefix}${Platform.operatingSystem}',
              ),
            ),
          ),
        _buildIntroCard(context, order: order++),
        _buildReadyCard(context, status, order: order++),
        // ── ART 后端 ──
        _buildAndroidWrapperCard(context, status, order: order++),
        // ── JVM 后端：基础运行时 → 可选自定义加载器 → 游戏安卓移动库 ──
        _buildJreCard(context, status, order: order++),
        _buildBridgeCard(context, status, order: order++),
        _buildAngleCard(context, order: order++),
        _buildWrapperCard(context, status, order: order++),
        _buildLoaderCard(context, order: order++),
        _buildNativeLibsCard(context, status, order: order++),
        // ── 清理 ──
        _buildClearCard(context, status, isReady, order: order++),
      ],
    );
  }

  Widget _stagedBlock(int slot, Widget child) {
    return StageItem(
      slot: slot,
      transitionBuilder: StageTransitions.depthSlide(
        enterBegin: 0.98,
        exitEnd: 0.985,
      ),
      child: child,
    );
  }

  /// 运行环境架构：后端 → ART 后端 / JVM 后端 层序与特点
  Widget _buildIntroCard(BuildContext context, {required int order}) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    final hintStyle = textTheme.bodySmall?.copyWith(color: colors.itemHint);

    return VersionSettingCard(
      enterKey: 'mobile-runtime-intro',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.mrWhatIsThisTitle,
      subtitle: l10n.mrWhatIsThisSub,
      dividerAfter: const {0, 1, 2},
      children: [
        Text(
          l10n.mrWhatIsThisDesc,
          style: textTheme.bodySmall?.copyWith(
            color: colors.itemPrimary,
            height: 1.5,
          ),
        ),
        _buildQaTile(
          question: l10n.mrFaqJarQ,
          answer: l10n.mrFaqJarA,
          hintStyle: hintStyle,
        ),
        _buildQaTile(
          question: l10n.mrFaqJavaQ,
          answer: l10n.mrFaqJavaA,
          hintStyle: hintStyle,
        ),
        _buildQaTile(
          question: l10n.mrFaqBridgeQ,
          answer: l10n.mrFaqBridgeA,
          hintStyle: hintStyle,
        ),
      ],
    );
  }

  Widget _buildQaTile({
    required String question,
    required String answer,
    required TextStyle? hintStyle,
  }) {
    return CuListTile(
      borderRadius: BorderRadius.zero,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.related),
      title: Text(question),
      subtitle: Text(answer, style: hintStyle),
    );
  }

  /// 状态与一键准备：ART / JVM 双后端状态 + 按需补齐
  Widget _buildReadyCard(
    BuildContext context,
    BridgeRuntimeStatus? status, {
    required int order,
  }) {
    final l10n = AppLocalizations.of(context);
    final artReady = status?.androidWrapperReady ?? false;
    final jvmReady = status?.isReady ?? false;
    return VersionSettingCard(
      enterKey: 'mobile-runtime-ready',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.mrOneClickTitle,
      subtitle: l10n.mrOneClickSub,
      dividerAfter: const {0, 1},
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
        _buildCaption(l10n.mrOneClickCaption),
        _buildPrimaryAction(
          label: l10n.mrInstallAllBtn,
          icon: CuIcons.downloadCircle,
          onTap: () => _startTask(BridgeRuntimeTarget.all, force: false),
        ),
        CuButton(
          label: l10n.mrInstallArtBtn,
          icon: CuIcons.download,
          kind: CuButtonKind.plain,
          expanded: true,
          onTap: () =>
              _startTask(BridgeRuntimeTarget.androidWrapper, force: false),
        ),
      ],
    );
  }

  /// ART 后端 · android-wrapper（游戏 APK）
  Widget _buildAndroidWrapperCard(
    BuildContext context,
    BridgeRuntimeStatus? status, {
    required int order,
  }) {
    final l10n = AppLocalizations.of(context);
    final choices = _androidWrapperChoices();
    final localTags = _localAndroidWrapperTags;
    return VersionSettingCard(
      enterKey: 'mobile-runtime-android-wrapper',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.mrAndroidWrapperTitle,
      subtitle: l10n.mrAndroidWrapperSub,
      dividerAfter: {0, 1, if (localTags.isNotEmpty) 2},
      children: [
        _buildRow(
          title: l10n.commonCurrent,
          control: _buildReadOnlyText(
            _installedLine(
              status?.androidWrapperTag,
              status?.androidWrapperBytes ?? 0,
            ),
          ),
          controlMinWidth: 140,
        ),
        _buildRow(
          title: l10n.mrVersionTitle,
          description: _isLoadingVersions
              ? l10n.mrLoadingVersions
              : l10n.mrAndroidWrapperVersionDesc,
          controlWidth: 320,
          control: CuSelect<String>(
            value: _options.androidWrapperTag ?? _followLatest,
            expanded: true,
            onChanged: (value) {
              _options.androidWrapperTag = value.isEmpty ? null : value;
              _saveOptions();
            },
            options: [
              CuSelectOption(
                value: _followLatest,
                label: l10n.mrFollowLatest,
              ),
              for (final tag in choices)
                CuSelectOption(value: tag, label: tag),
            ],
          ),
        ),
        if (localTags.isNotEmpty)
          _buildInstalledVersionList(
            items: [
              for (final tag in localTags)
                (
                  label: tag,
                  subtitle: null,
                  active: tag == status?.androidWrapperTag,
                  onRename: null,
                  onDelete: () => _confirmDeleteVersion(
                    displayName: 'android-wrapper $tag',
                    onDelete: () => WrapperLibrary.deleteWrapperTag(tag),
                  ),
                ),
            ],
          ),
        _buildCaption(l10n.mrAndroidWrapperCaption),
        _buildPrimaryAction(
          label: l10n.mrReinstallAndroidWrapperBtn,
          icon: CuIcons.refresh,
          onTap: () =>
              _startTask(BridgeRuntimeTarget.androidWrapper, force: true),
        ),
        CuButton(
          label: l10n.mrImportAndroidWrapperBtn,
          icon: CuIcons.fileOpen,
          kind: CuButtonKind.plain,
          expanded: true,
          onTap: _importAndroidWrapper,
        ),
      ],
    );
  }

  /// JVM 后端 · Java 运行环境 (JRE)
  Widget _buildJreCard(
    BuildContext context,
    BridgeRuntimeStatus? status, {
    required int order,
  }) {
    final l10n = AppLocalizations.of(context);
    final localVersions = status?.jreVersions ?? const <String>[];
    return VersionSettingCard(
      enterKey: 'mobile-runtime-jre',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.mrJavaTitle,
      subtitle: l10n.mrJavaSub,
      dividerAfter: {0, 1, if (localVersions.isNotEmpty) 2},
      children: [
        _buildRow(
          title: l10n.commonCurrent,
          control: _buildReadOnlyText(_jreLine(status)),
          controlMinWidth: 140,
        ),
        _buildRow(
          title: l10n.mrVersionTitle,
          description: _isLoadingVersions
              ? l10n.mrLoadingVersions
              : l10n.mrJavaVersionDesc,
          controlWidth: 320,
          control: CuSelect<String>(
            value: _options.jreVersion ?? _followLatest,
            expanded: true,
            onChanged: (value) {
              _options.jreVersion = value.isEmpty ? null : value;
              _saveOptions();
            },
            options: [
              CuSelectOption(
                value: _followLatest,
                label: localVersions.isNotEmpty
                    ? l10n.mrFollowLatestJava(localVersions.first.toString())
                    : l10n.mrFollowLatest,
              ),
              for (final version in _jreChoices(status))
                CuSelectOption(
                  value: version,
                  label: _jreOptionLabel(version, status),
                ),
            ],
          ),
        ),
        if (_localJreEntries.isNotEmpty)
          _buildInstalledVersionList(
            items: [
              for (final entry in _localJreEntries)
                (
                  label: _formatJreDisplayName(entry.id),
                  subtitle: [
                    if (entry.majorVersion != null &&
                        int.tryParse(entry.id) == null)
                      'Java ${entry.majorVersion}',
                    if (entry.implementor != null) entry.implementor!,
                    formatBytes(entry.bytes),
                  ].join(' · '),
                  active: entry.id == status?.jreVersion,
                  onRename: () => _renameJre(entry),
                  onDelete: () => _confirmDeleteVersion(
                    displayName: _formatJreDisplayName(entry.id),
                    onDelete: () => JreLibrary.deleteVersion(entry.id),
                  ),
                ),
            ],
          ),
        _buildCaption(
          l10n.mrJavaCaption(_abi ?? l10n.commonUnknown),
        ),
        _buildPrimaryAction(
          label: l10n.mrInstallSelectedJavaBtn,
          icon: CuIcons.toolbox,
          onTap: () => _startTask(BridgeRuntimeTarget.jre, force: true),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final archiveBtn = CuButton(
              label: l10n.mrImportJreBtn,
              icon: CuIcons.fileOpen,
              kind: CuButtonKind.plain,
              expanded: true,
              onTap: () => _importJre(fromDirectory: false),
            );
            final dirBtn = CuButton(
              label: l10n.mrImportJreDirBtn,
              icon: CuIcons.folder,
              kind: CuButtonKind.plain,
              expanded: true,
              onTap: () => _importJre(fromDirectory: true),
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

  /// JVM 后端 · android-bridge
  Widget _buildBridgeCard(
    BuildContext context,
    BridgeRuntimeStatus? status, {
    required int order,
  }) {
    final l10n = AppLocalizations.of(context);
    final choices = _bridgeChoices(status);
    final localTags = status?.bridgeTags ?? const <String>[];
    return VersionSettingCard(
      enterKey: 'mobile-runtime-bridge',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.mrBridgeTitle,
      subtitle: l10n.mrBridgeSub,
      dividerAfter: {0, 1, if (localTags.isNotEmpty) 2},
      children: [
        _buildRow(
          title: l10n.commonCurrent,
          control: _buildReadOnlyText(
            _installedLine(status?.bridgeTag, status?.bridgeBytes ?? 0),
          ),
          controlMinWidth: 140,
        ),
        _buildRow(
          title: l10n.mrVersionTitle,
          description: _isLoadingVersions
              ? l10n.mrLoadingVersions
              : l10n.mrBridgeVersionDesc,
          controlWidth: 320,
          control: CuSelect<String>(
            value: _options.bridgeTag ?? _followLatest,
            expanded: true,
            onChanged: (value) {
              _options.bridgeTag = value.isEmpty ? null : value;
              _saveOptions();
            },
            options: [
              CuSelectOption(
                value: _followLatest,
                label: l10n.mrFollowLatest,
              ),
              for (final tag in choices)
                CuSelectOption(value: tag, label: tag),
            ],
          ),
        ),
        if (localTags.isNotEmpty)
          _buildInstalledVersionList(
            items: [
              for (final tag in localTags)
                (
                  label: tag,
                  subtitle: null,
                  active: tag == status?.bridgeTag,
                  onRename: null,
                  onDelete: () => _confirmDeleteVersion(
                    displayName: 'android-bridge $tag',
                    onDelete: () => BridgeLibrary.deleteBridgeTag(tag),
                  ),
                ),
            ],
          ),
        _buildCaption(l10n.mrBridgeCaption),
        _buildPrimaryAction(
          label: l10n.mrReinstallBridgeBtn,
          icon: CuIcons.refresh,
          onTap: () => _startTask(BridgeRuntimeTarget.bridge, force: true),
        ),
        CuButton(
          label: l10n.mrImportBridgeBtn,
          icon: CuIcons.fileOpen,
          kind: CuButtonKind.plain,
          expanded: true,
          onTap: _importBridge,
        ),
      ],
    );
  }

  /// JVM 后端 · 加载器适配层 (loader-wrapper)
  /// JVM 后端 · ANGLE 图形库（可选）
  Widget _buildAngleCard(BuildContext context, {required int order}) {
    final l10n = AppLocalizations.of(context);
    final entries = _localAngleEntries;
    final totalBytes = entries.fold<int>(0, (sum, e) => sum + e.bytes);
    final activeManagedName = AngleLibrary.nameFromKey(_options.bridgeAnglePath);
    return VersionSettingCard(
      enterKey: 'mobile-runtime-angle',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.mrAngleTitle,
      subtitle: l10n.mrAngleSub,
      dividerAfter: {0, if (entries.isNotEmpty) 1},
      children: [
        _buildRow(
          title: l10n.commonCurrent,
          control: _buildReadOnlyText(
            entries.isEmpty
                ? l10n.mrAngleEmpty
                : l10n.mrAngleSummary('${entries.length}', formatBytes(totalBytes)),
          ),
          controlMinWidth: 140,
        ),
        if (entries.isNotEmpty)
          _buildInstalledVersionList(
            items: [
              for (final entry in entries)
                (
                  label: entry.name,
                  subtitle: l10n.mrAngleEntrySub(
                    '${entry.soCount}',
                    formatBytes(entry.bytes),
                  ),
                  active: entry.name == activeManagedName,
                  onRename: () => _renameAngle(entry),
                  onDelete: () => _confirmDeleteVersion(
                    displayName: entry.name,
                    onDelete: () => AngleLibrary.deleteEntry(entry.name),
                  ),
                ),
            ],
          ),
        _buildCaption(l10n.mrAngleCaption),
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

  Widget _buildWrapperCard(
    BuildContext context,
    BridgeRuntimeStatus? status, {
    required int order,
  }) {
    final l10n = AppLocalizations.of(context);
    final choices = _wrapperChoices(status);
    final localVersions = status?.wrapperVersions ?? const <String>[];
    return VersionSettingCard(
      enterKey: 'mobile-runtime-wrapper',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.mrWrapperTitle,
      subtitle: l10n.mrWrapperSub,
      dividerAfter: {0, 1, if (localVersions.isNotEmpty) 2},
      children: [
        _buildRow(
          title: l10n.commonCurrent,
          control: _buildReadOnlyText(
            _installedLine(status?.wrapperVersion, status?.wrapperBytes ?? 0),
          ),
          controlMinWidth: 140,
        ),
        _buildRow(
          title: l10n.mrVersionTitle,
          description: _isLoadingVersions
              ? l10n.mrLoadingVersions
              : l10n.mrWrapperVersionDesc,
          controlWidth: 320,
          control: CuSelect<String>(
            value: _options.wrapperVersion ?? _followLatest,
            expanded: true,
            onChanged: (value) {
              _options.wrapperVersion = value.isEmpty ? null : value;
              _saveOptions();
            },
            options: [
              CuSelectOption(
                value: _followLatest,
                label: l10n.mrFollowLatest,
              ),
              for (final version in choices)
                CuSelectOption(value: version, label: version),
            ],
          ),
        ),
        if (localVersions.isNotEmpty)
          _buildInstalledVersionList(
            items: [
              for (final version in localVersions)
                (
                  label: version,
                  subtitle: null,
                  active: version == status?.wrapperVersion,
                  onRename: null,
                  onDelete: () => _confirmDeleteVersion(
                    displayName: 'loader-wrapper $version',
                    onDelete: () =>
                        BridgeLibrary.deleteLoaderWrapperVersion(version),
                  ),
                ),
            ],
          ),
        _buildCaption(
          l10n.mrWrapperCaption(BridgePayload.loaderWrapperVersion),
        ),
        _buildPrimaryAction(
          label: l10n.mrReinstallWrapperBtn,
          icon: CuIcons.refresh,
          onTap: () => _startTask(BridgeRuntimeTarget.wrapper, force: true),
        ),
        CuButton(
          label: l10n.mrImportWrapperBtn,
          icon: CuIcons.fileOpen,
          kind: CuButtonKind.plain,
          expanded: true,
          onTap: _importWrapper,
        ),
      ],
    );
  }

  /// JVM 后端 · 自定义加载器 (Copper Loader)
  Widget _buildLoaderCard(BuildContext context, {required int order}) {
    final l10n = AppLocalizations.of(context);
    final installedCount = _localLoaders.length;
    final hasRemote = _loaderReleases.isNotEmpty;
    final selectedTag =
        hasRemote && _loaderReleases.any((r) => r.tag == _selectedLoaderTag)
            ? _selectedLoaderTag!
            : (hasRemote ? _loaderReleases.first.tag : '');

    return VersionSettingCard(
      enterKey: 'mobile-runtime-loader',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.mrLoaderTitle,
      subtitle: l10n.mrLoaderSub,
      dividerAfter: {
        0,
        if (hasRemote) 1,
        if (_localLoaders.isNotEmpty) (hasRemote ? 2 : 1),
      },
      children: [
        _buildRow(
          title: l10n.commonCurrent,
          control: _buildReadOnlyText(
            installedCount == 0
                ? l10n.mrNotInstalled
                : l10n.mrLoaderCount(installedCount),
          ),
          controlMinWidth: 140,
        ),
        if (hasRemote)
          _buildRow(
            title: l10n.mrLoaderRemoteTitle,
            description: _isLoadingVersions
                ? l10n.mrLoadingVersions
                : l10n.mrLoaderRemoteDesc,
            controlWidth: 320,
            control: CuSelect<String>(
              value: selectedTag,
              expanded: true,
              onChanged: (value) {
                setState(() => _selectedLoaderTag = value);
              },
              options: [
                for (final release in _loaderReleases)
                  CuSelectOption(
                    value: release.tag,
                    label: 'Copper ${release.tag}',
                  ),
              ],
            ),
          ),
        if (_localLoaders.isNotEmpty)
          _buildInstalledVersionList(
            items: [
              for (final jar in _localLoaders)
                (
                  label:
                      'Copper ${LoaderLibrary.versionOf(jar) ?? p.basename(jar.path)}',
                  subtitle: jar.existsSync()
                      ? formatBytes(jar.lengthSync())
                      : null,
                  active: false,
                  onRename: null,
                  onDelete: () {
                    final label =
                        'Copper ${LoaderLibrary.versionOf(jar) ?? p.basename(jar.path)}';
                    _confirmDeleteVersion(
                      displayName: label,
                      onDelete: () => LoaderLibrary.deleteJar(jar),
                    );
                  },
                ),
            ],
          ),
        _buildCaption(l10n.mrLoaderCaption),
        if (hasRemote)
          _buildPrimaryAction(
            label: l10n.mrLoaderDownloadBtn,
            icon: CuIcons.download,
            onTap: _downloadSelectedLoader,
          ),
        CuButton(
          label: l10n.mrLoaderImportBtn,
          icon: CuIcons.fileOpen,
          kind: CuButtonKind.plain,
          expanded: true,
          onTap: _importLoader,
        ),
      ],
    );
  }

  /// JVM 后端 · 游戏安卓移动库 (Arc / GDX 原生库缓存)
  Widget _buildNativeLibsCard(
    BuildContext context,
    BridgeRuntimeStatus? status, {
    required int order,
  }) {
    final l10n = AppLocalizations.of(context);
    final count = status?.nativeLibCount ?? 0;
    final bytes = status?.nativeLibBytes ?? 0;
    return VersionSettingCard(
      enterKey: 'mobile-runtime-native-libs',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.mrNativeLibsTitle,
      subtitle: l10n.mrNativeLibsSub,
      dividerAfter: const {0},
      children: [
        _buildRow(
          title: l10n.commonCurrent,
          control: _buildReadOnlyText(
            count > 0
                ? l10n.mrNativeLibsStatus(count, formatBytes(bytes))
                : l10n.mrNativeLibsEmpty,
          ),
          controlMinWidth: 140,
        ),
        _buildCaption(l10n.mrNativeLibsCaption),
        CuButton(
          label: l10n.mrClearNativeLibsBtn,
          icon: CuIcons.trash,
          kind: CuButtonKind.plain,
          danger: true,
          expanded: true,
          enabled: bytes > 0,
          onTap: _clearNativeLibs,
        ),
      ],
    );
  }

  /// 清理基础运行环境
  Widget _buildClearCard(
    BuildContext context,
    BridgeRuntimeStatus? status,
    bool isReady, {
    required int order,
  }) {
    final l10n = AppLocalizations.of(context);
    return VersionSettingCard(
      enterKey: 'mobile-runtime-clear',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.mrCleanSectionTitle,
      subtitle: l10n.mrCleanSectionSub,
      dividerAfter: const {1},
      children: [
        _buildCaption(
          l10n.mrCleanCaption(formatBytes(status?.totalBytes ?? 0)),
        ),
        _buildRow(
          title: l10n.mrStatusTitle,
          control: CuBadge(
            label: isReady ? l10n.mrStatusReady : l10n.mrStatusIncomplete,
            tone: isReady ? CuBadgeTone.success : CuBadgeTone.danger,
          ),
          controlMinWidth: 110,
        ),
        CuButton(
          label: l10n.mrCleanRuntimeBtn,
          icon: CuIcons.trash,
          kind: CuButtonKind.plain,
          danger: true,
          expanded: true,
          enabled: (status?.totalBytes ?? 0) > 0,
          onTap: _clear,
        ),
      ],
    );
  }
}

class _DialogNameField extends StatefulWidget {
  const _DialogNameField({
    required this.initialValue,
    required this.hint,
    required this.onChanged,
  });

  final String initialValue;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  State<_DialogNameField> createState() => _DialogNameFieldState();
}

class _DialogNameFieldState extends State<_DialogNameField> {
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
