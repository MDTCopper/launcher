import 'dart:io';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/domain/bridge_installer.dart';
import 'package:copper_launcher/domain/bridge_runtime_options.dart';
import 'package:copper_launcher/domain/payload_import.dart';
import 'package:copper_launcher/domain/jre_library.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/bridge_runtime_task.dart';
import 'package:copper_launcher/domain/wrapper_library.dart';
import 'package:copper_launcher/domain/wrapper_payload.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/dialog/runtime_version_download_dialog.dart';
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

/// APK 运行环境二级页路由（ART 后端）
const mobileArtRuntimePageRouteKey = '/setting/mobile_runtime/art';

/// JAR 运行环境二级页路由（JVM 后端）
const mobileJvmRuntimePageRouteKey = '/setting/mobile_runtime/jvm';

/// 运行环境卡片组过滤模式
enum MobileRuntimeBackendFilter { all, art, jvm }

/// 版本的「跟随最新」选项值
const _followLatest = '';

/// 移动端运行环境：统一管理 ART 后端与 JVM 后端组件、自定义加载器及游戏安卓移动库
///
/// 架构层序：
/// - ART 后端 → android-wrapper → 游戏 APK
/// - JVM 后端 → Java (JRE) + android-bridge → 可选自定义加载器（Copper Loader）→ 游戏 JAR + 游戏安卓移动库
class MobileRuntimePage extends StatelessWidget {
  const MobileRuntimePage({
    super.key,
    this.filter = MobileRuntimeBackendFilter.all,
  });

  final MobileRuntimeBackendFilter filter;

  /// 仅供测试：替换可下载版本列表的来源，避免用例发起真实网络请求
  @visibleForTesting
  static Future<({List<String> jreVersions, List<String> bridgeTags})>
  Function()?
  debugVersionsLoader;

  /// 内部判断当前是否处于测试注入模式（避免跨文件触发 visibleForTesting 告警）
  static bool get hasDebugVersionsLoader => debugVersionsLoader != null;

  /// 一键装齐 / 按当前选择与更新策略更新：
  /// - 有缺失或更新版本时直接入队安装/更新任务（`force: false`）
  /// - 所有组件已与目标版本一致时弹窗提示用户是否重新安装（`force: true`）
  static Future<void> runOneClickInstall(
    BuildContext context, {
    VoidCallback? onCompleted,
  }) async {
    final l10n = AppLocalizations.of(context);
    showToast(
      context: context,
      text: l10n.mrOneClickCheckingToast,
      icon: CuIcons.refresh,
      tone: CuNoticeTone.info,
    );
    final plan = await BridgeInstaller.planOneClickUpdate();
    if (!context.mounted) return;
    void enqueue({required bool force}) {
      final task = BridgeRuntimeTask(
        target: BridgeRuntimeTarget.all,
        force: force,
      );
      void onTaskChanged() {
        if (task.status == TaskStatus.process) return;
        task.removeListener(onTaskChanged);
        onCompleted?.call();
      }

      task.addListener(onTaskChanged);
      addTask(task);
      showToast(
        context: context,
        text: AppL10n.current.mrTaskQueued(BridgeRuntimeTarget.all.label),
        icon: CuIcons.download,
        tone: CuNoticeTone.info,
      );
    }

    if (plan.allUpToDate) {
      await CuDialog.show(
        context,
        kind: CuDialogKind.confirm,
        title: l10n.mrOneClickUpToDateTitle,
        message: l10n.mrOneClickUpToDateMsg,
        actions: [
          CuDialogAction(label: l10n.commonCancel),
          CuDialogAction(
            label: l10n.mrOneClickReinstallBtn,
            style: CuDialogActionStyle.primary,
            onTap: () {
              if (context.mounted) enqueue(force: true);
            },
          ),
        ],
      );
      return;
    }
    enqueue(force: false);
  }

  @override
  Widget build(BuildContext context) {
    final narrow = AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(context));
    final padding = narrow ? AppSpacing.group : AppSpacing.section;

    return CuListView(
      padding: EdgeInsets.fromLTRB(padding, padding, padding, 0),
      children: [
        MobileRuntimeSection(
          startOrder: 1,
          enterEpoch: 0,
          showPlatformWarning: true,
          filter: filter,
        ),
        const ShellBottomNavSpacer(),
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
    this.filter = MobileRuntimeBackendFilter.all,
    this.onRuntimeChanged,
  });

  /// 首张卡片的入场序号
  final int startOrder;

  /// 卡片入场代号
  final int enterEpoch;

  /// 非 Android 平台直接打开独立页时提示当前平台用不到
  final bool showPlatformWarning;

  /// 按后端过滤展示组件卡片
  final MobileRuntimeBackendFilter filter;

  /// 运行环境变更回调（导入 / 重命名 / 删除 JRE 或 ANGLE 库后通知外层刷新下拉）
  final VoidCallback? onRuntimeChanged;

  /// 本组件内部卡片数量（便于外层页面续排后续卡片的 order）
  static const int cardCount = 6;

  @override
  State<MobileRuntimeSection> createState() => _MobileRuntimeSectionState();
}

class _MobileRuntimeSectionState extends State<MobileRuntimeSection> {
  int get _enterEpoch => widget.enterEpoch;

  BridgeRuntimeStatus? _status;
  BridgeRuntimeOptions _options = BridgeRuntimeOptions();
  String? _abi;

  /// ART 后端：本地已安装的 android-wrapper tag
  List<String> _localAndroidWrapperTags = const [];

  /// JVM 后端：本地已安装的 JRE 详情（含自定义命名变体）
  List<JreEntry> _localJreEntries = const [];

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
    final localJreEntries = JreLibrary.listEntries();
    if (!mounted) return;
    setState(() {
      _status = status;
      _abi = abi;
      _localAndroidWrapperTags = localAndroidWrapperTags;
      _localJreEntries = localJreEntries;
    });
    widget.onRuntimeChanged?.call();
  }

  Future<void> _saveOptions() async {
    await _options.save();
    if (!mounted) return;
    await _reload();
  }

  void _startTask(
    BridgeRuntimeTarget target, {
    String? version,
    required bool force,
  }) {
    final task = BridgeRuntimeTask(
      target: target,
      version: version,
      force: force,
    );
    void onTaskChanged() {
      if (task.status == TaskStatus.process) return;
      task.removeListener(onTaskChanged);
      if (mounted) _reload();
    }

    task.addListener(onTaskChanged);
    addTask(task);
    showToast(
      context: context,
      text: AppL10n.current.mrTaskQueued(
        version != null && version.isNotEmpty
            ? '${target.label} ($version)'
            : target.label,
      ),
      icon: CuIcons.download,
      tone: CuNoticeTone.info,
    );
  }

  Future<void> _openAndroidWrapperDownloadDialog() async {
    final l10n = AppLocalizations.of(context);
    final installed = _localAndroidWrapperTags.toSet();
    final picked = await showRuntimeVersionDownloadDialog<String>(
      context,
      title: l10n.mrDownloadDialogTitle(l10n.mrAndroidWrapperTitle),
      initialValue: _options.androidWrapperTag,
      fetchOptions: () async {
        final tags = MobileRuntimePage.debugVersionsLoader != null
            ? const <String>[]
            : await GitRefs.fetchTags(WrapperPayload.wrapperRepo);
        return [
          for (final tag in tags)
            RuntimeDownloadOption(
              value: tag,
              label: tag,
              installed: installed.contains(tag),
            ),
        ];
      },
    );
    if (picked == null || !mounted) return;
    _startTask(
      BridgeRuntimeTarget.androidWrapper,
      version: picked,
      force: true,
    );
  }

  Future<void> _openJreDownloadDialog() async {
    final l10n = AppLocalizations.of(context);
    final picked = await showRuntimeVersionDownloadDialog<String>(
      context,
      title: l10n.mrDownloadDialogTitle(l10n.mrJavaTitle),
      initialValue: _options.jreVersion,
      hint: l10n.mrJavaCaption(_abi ?? l10n.commonUnknown),
      fetchOptions: () async {
        final versions =
            await (MobileRuntimePage.debugVersionsLoader?.call() ??
                BridgeInstaller.fetchAvailableVersions());
        return [
          for (final ver in versions.jreVersions)
            RuntimeDownloadOption(
              value: ver,
              label: _formatJreDisplayName(ver),
              installed: JreLibrary.hasEntryOrMajorVersion(ver),
            ),
        ];
      },
    );
    if (picked == null || !mounted) return;
    _startTask(BridgeRuntimeTarget.jre, version: picked, force: true);
  }

  Future<void> _openBridgeDownloadDialog() async {
    final l10n = AppLocalizations.of(context);
    final installed = (_status?.bridgeTags ?? const <String>[]).toSet();
    final picked = await showRuntimeVersionDownloadDialog<String>(
      context,
      title: l10n.mrDownloadDialogTitle(l10n.mrBridgeTitle),
      initialValue: _options.bridgeTag,
      hint: l10n.mrBridgeCaption,
      fetchOptions: () async {
        final versions =
            await (MobileRuntimePage.debugVersionsLoader?.call() ??
                BridgeInstaller.fetchAvailableVersions());
        return [
          for (final tag in versions.bridgeTags)
            RuntimeDownloadOption(
              value: tag,
              label: tag,
              installed: installed.contains(tag),
            ),
        ];
      },
    );
    if (picked == null || !mounted) return;
    _startTask(BridgeRuntimeTarget.bridge, version: picked, force: true);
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

  /// ART 后端 android-wrapper 下拉候选：本地已装 ∪ 当前钉住
  List<String> _androidWrapperChoices() {
    final tags = <String>{
      ..._localAndroidWrapperTags,
      if (_options.androidWrapperTag != null &&
          _options.androidWrapperTag!.isNotEmpty)
        _options.androidWrapperTag!,
    }.toList()..sort((a, b) => WrapperPayload.compareTags(b, a));
    return tags;
  }

  /// JVM 后端 android-bridge 下拉候选：本地已装 ∪ 当前钉住
  List<String> _bridgeChoices(BridgeRuntimeStatus? status) {
    return <String>{
      ...?status?.bridgeTags,
      if (_options.bridgeTag != null && _options.bridgeTag!.isNotEmpty)
        _options.bridgeTag!,
    }.toList();
  }

  /// 格式化 JRE 显示名：纯数字大版本显示 `Java 25`，自定义变体直接显示名称
  String _formatJreDisplayName(String id) =>
      int.tryParse(id) != null ? 'Java $id' : id;

  /// Java 下拉候选：本地已装（含自定义变体） ∪ 当前钉住
  List<String> _jreChoices(BridgeRuntimeStatus? status) {
    final versions = <String>{
      ...?status?.jreVersions,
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

  /// 本地 JRE 下拉项文案：纯数字显示 `Java 25`，自定义命名附加主版本提示
  String _jreLocalOptionLabel(String version, BridgeRuntimeStatus? status) {
    final isInstalled =
        (status?.jreVersions ?? const <String>[]).contains(version);
    if (!isInstalled) {
      return AppL10n.current.mrJavaNotInstalledParen(version);
    }
    if (int.tryParse(version) != null) {
      return 'Java $version';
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

  /// 操作按钮：整卡宽（仅顶部一键准备用 solid，其余组件卡用 plain 保持层级克制）
  Widget _buildPrimaryAction({
    required String label,
    required IconData icon,
    required VoidCallback? onTap,
    CuButtonKind kind = CuButtonKind.plain,
  }) {
    return CuButton(
      label: label,
      icon: icon,
      kind: kind,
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
        if (widget.filter == MobileRuntimeBackendFilter.all)
          _buildReadyCard(context, status, order: order++),
        // ── ART 后端 ──
        if (widget.filter == MobileRuntimeBackendFilter.all ||
            widget.filter == MobileRuntimeBackendFilter.art)
          _buildAndroidWrapperCard(context, status, order: order++),
        // ── JVM 后端：基础运行时 → 可选自定义加载器 → 游戏安卓移动库 ──
        if (widget.filter == MobileRuntimeBackendFilter.all ||
            widget.filter == MobileRuntimeBackendFilter.jvm) ...[
          _buildJreCard(context, status, order: order++),
          _buildBridgeCard(context, status, order: order++),
          _buildNativeLibsCard(context, status, order: order++),
        ],
        // ── 清理 ──
        _buildClearCard(context, status, order: order++),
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
        _buildPrimaryAction(
          label: l10n.mrInstallAllBtn,
          icon: CuIcons.downloadCircle,
          kind: CuButtonKind.solid,
          onTap: () => MobileRuntimePage.runOneClickInstall(
            context,
            onCompleted: () {
              if (mounted) _reload();
            },
          ),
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
    final activeTag = status?.androidWrapperTag;
    final followLabel = activeTag != null
        ? l10n.mrFollowLatestWithVer(activeTag)
        : l10n.mrFollowLatestWithVer(l10n.mrNotInstalled);
    return VersionSettingCard(
      enterKey: 'mobile-runtime-android-wrapper',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.mrAndroidWrapperTitle,
      subtitle: l10n.mrAndroidWrapperSub,
      titleHelpTooltip: l10n.backendTooltipArt,
      dividerAfter: {0, if (localTags.isNotEmpty) 1},
      children: [
        _buildRow(
          title: l10n.mrVersionTitle,
          description: l10n.mrAndroidWrapperVersionDesc,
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
                label: followLabel,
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
                  active: tag == activeTag,
                  onRename: null,
                  onDelete: () => _confirmDeleteVersion(
                    displayName: 'android-wrapper $tag',
                    onDelete: () => WrapperLibrary.deleteWrapperTag(tag),
                  ),
                ),
            ],
          ),
        _buildPrimaryAction(
          label: l10n.mrDownloadVersionBtn,
          icon: CuIcons.download,
          onTap: _openAndroidWrapperDownloadDialog,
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
    final activeJre = status?.jreInstalled == true ? status?.jreVersion : null;
    final followLabel = activeJre != null
        ? l10n.mrFollowLatestWithVer(_formatJreDisplayName(activeJre))
        : l10n.mrFollowLatestWithVer(l10n.mrNotInstalled);
    return VersionSettingCard(
      enterKey: 'mobile-runtime-jre',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.mrJavaTitle,
      subtitle: l10n.mrJavaSub,
      dividerAfter: {0, if (_localJreEntries.isNotEmpty) 1},
      children: [
        _buildRow(
          title: l10n.mrVersionTitle,
          description: l10n.mrJavaVersionDesc,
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
                label: followLabel,
              ),
              for (final version in _jreChoices(status))
                CuSelectOption(
                  value: version,
                  label: _jreLocalOptionLabel(version, status),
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
                  active: entry.id == activeJre,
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
          label: l10n.mrDownloadVersionBtn,
          icon: CuIcons.download,
          onTap: _openJreDownloadDialog,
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
    final activeTag = status?.bridgeTag;
    final followLabel = activeTag != null
        ? l10n.mrFollowLatestWithVer(activeTag)
        : l10n.mrFollowLatestWithVer(l10n.mrNotInstalled);
    return VersionSettingCard(
      enterKey: 'mobile-runtime-bridge',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.mrBridgeTitle,
      subtitle: l10n.mrBridgeSub,
      titleHelpTooltip: l10n.backendTooltipJvm,
      dividerAfter: {0, if (localTags.isNotEmpty) 1},
      children: [
        _buildRow(
          title: l10n.mrVersionTitle,
          description: l10n.mrBridgeVersionDesc,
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
                label: followLabel,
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
                  active: tag == activeTag,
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
          label: l10n.mrDownloadVersionBtn,
          icon: CuIcons.download,
          onTap: _openBridgeDownloadDialog,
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
    BridgeRuntimeStatus? status, {
    required int order,
  }) {
    final l10n = AppLocalizations.of(context);
    return VersionSettingCard(
      enterKey: 'mobile-runtime-clear',
      order: order,
      enterEpoch: _enterEpoch,
      title: l10n.mrCleanSectionTitle,
      subtitle: l10n.mrCleanSectionSub,
      dividerAfter: const {0},
      children: [
        _buildCaption(
          l10n.mrCleanCaption(formatBytes(status?.totalBytes ?? 0)),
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
