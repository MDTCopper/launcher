import 'dart:io';

import 'package:copper_launcher/domain/bridge_installer.dart';
import 'package:copper_launcher/domain/bridge_payload.dart';
import 'package:copper_launcher/domain/bridge_runtime_options.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/bridge_runtime_task.dart';
import 'package:copper_launcher/domain/wrapper_library.dart';
import 'package:copper_launcher/domain/wrapper_payload.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/io/git_refs.dart';
import 'package:copper_launcher/util/io/path_selector.dart';
import 'package:file_selector/file_selector.dart' show XTypeGroup;
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

import 'jvm_setting_widgets.dart';

/// 移动端运行环境子路由（从「启动设置 → 高级选项」进）
const mobileRuntimePageRouteKey = '/setting/mobile_runtime';

/// Java 运行环境版本的「跟随最新」选项值（下拉里用不到具体值时拿它表示不钉）
const _followLatest = '';

/// 移动端运行环境：Android 上跑桌面版游戏要的那份载荷（Java + 桥 + 适配层）
///
/// 页面分四层：先说清这是什么与三个「为什么」，再给不懂的人一个「一键准备好」，
/// 然后是各部分的版本与重装，最后是清理；更细的说明留给帮助页
///
/// 版面按「多分组设置页」模板：每部分一张卡，独立设置项之间用 1px 分割线，
/// 强相关联动组（说明 + 主行动）不加线
class MobileRuntimePage extends StatefulWidget {
  const MobileRuntimePage({super.key});

  /// 仅供测试：替换可下载版本列表的来源，避免用例发起真实网络请求
  @visibleForTesting
  static Future<({List<String> jreVersions, List<String> bridgeTags})>
  Function()?
  debugVersionsLoader;

  @override
  State<MobileRuntimePage> createState() => _MobileRuntimePageState();
}

class _MobileRuntimePageState extends State<MobileRuntimePage> {
  /// 分项内切换代号：本页没有段内切换，恒为 0；显式传给卡片，
  /// 让「换段重播、窗口换档不重播」的语义与模板一致
  final int _enterEpoch = 0;

  BridgeRuntimeStatus? _status;
  BridgeRuntimeOptions _options = BridgeRuntimeOptions();
  String? _abi;

  /// 桥的可选版本（仓库 tag）
  List<String> _bridgeVersions = const [];

  /// Java 可选的大版本（`jre<版本>` 的 tag，最高的在前）
  List<String> _jreVersions = const [];

  /// Android 包装器远端可选版本（仓库 tag）
  List<String> _androidWrapperVersions = const [];

  /// 本地已安装的 Android 包装器 tag
  List<String> _localAndroidWrapperTags = const [];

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
    if (!mounted) return;
    setState(() {
      _status = status;
      _abi = abi;
      _localAndroidWrapperTags = localAndroidWrapperTags;
    });
    _loadVersions();
  }

  /// 版本列表要联网（仓库 tag），单独加载，失败就只留「跟随最新」
  Future<void> _loadVersions() async {
    setState(() => _isLoadingVersions = true);
    try {
      final useDebugLoader = MobileRuntimePage.debugVersionsLoader != null;
      final versions =
          await (MobileRuntimePage.debugVersionsLoader?.call() ??
              BridgeInstaller.fetchAvailableVersions());
      List<String> androidWrapperTags = const [];
      if (!useDebugLoader) {
        try {
          androidWrapperTags = await GitRefs.fetchTags(
            WrapperPayload.wrapperRepo,
          );
        } on Object {
          // 离线或限流时保留空列表，仍可选「跟随最新」与本地版本
        }
      }
      if (!mounted) return;
      setState(() {
        _jreVersions = versions.jreVersions;
        _bridgeVersions = versions.bridgeTags;
        _androidWrapperVersions = androidWrapperTags;
      });
    } on Object {
      // 拉取失败保留已加载或空列表（仍可选「跟随最新」）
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
    // 任务在抽屉里跑，跑完把这一页的状态刷新一下（否则还显示旧的版本 / 占用）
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

  void _clear() {
    CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: AppL10n.current.mrCleanConfirmTitle,
      message: AppL10n.current.mrCleanConfirmMsg(formatBytes(_status?.totalBytes ?? 0)),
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

  /// Android 包装器下拉候选：远端 tag ∪ 本地已装 tag ∪ 当前钉住的 tag（优先级降序）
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

  /// 一行「版本 · 占用」，没装给「未安装」
  String _installedLine(String? version, int bytes) =>
      version == null ? AppL10n.current.mrNotInstalled : '$version · ${formatBytes(bytes)}';

  /// Java 那一行：按大版本显示（`Java 25`），没装给「未安装」
  String _jreLine(BridgeRuntimeStatus? status) {
    final version = status?.jreVersion;
    if (version == null) return AppL10n.current.mrNotInstalled;
    if (status?.jreInstalled != true) return AppL10n.current.mrJavaNotInstalled(version.toString());
    return 'Java $version · ${formatBytes(status!.jreBytes)}';
  }

  /// Java 下拉候选：上游 release 的版本 ∪ 本地已装的版本（降序）
  List<String> _jreChoices(BridgeRuntimeStatus? status) {
    final versions =
        <String>{
            ..._jreVersions,
            ...?status?.jreVersions,
            if (_options.jreVersion != null) _options.jreVersion!,
          }.where((version) => int.tryParse(version) != null).toList()
          ..sort((a, b) => int.parse(b).compareTo(int.parse(a)));
    return versions;
  }

  /// 下拉里的一项：说清是已装、能下，还是上游根本没有这个版本
  String _jreOptionLabel(String version, BridgeRuntimeStatus? status) {
    if ((status?.jreVersions ?? const <String>[]).contains(version)) {
      return AppL10n.current.mrJavaInstalled(version.toString());
    }
    if (_jreVersions.contains(version)) return AppL10n.current.mrJavaDownloadable(version.toString());
    // 版本列表没取到（离线）时不乱下结论
    if (_jreVersions.isEmpty) return AppL10n.current.mrJavaNotInstalledParen(version.toString());
    return AppL10n.current.mrJavaUnavailable(version.toString());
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

  /// 卡内说明文字：不占控件的灰字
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
    required VoidCallback onTap,
  }) {
    return CuButton(
      label: label,
      icon: icon,
      kind: CuButtonKind.solid,
      expanded: true,
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final isReady = status?.isReady ?? false;
    final narrow = AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(context));
    final padding = narrow ? AppSpacing.group : AppSpacing.section;

    return CuListView(
      padding: EdgeInsets.fromLTRB(padding, padding, padding, 0),
      children: [
        if (!Platform.isAndroid)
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
        _buildIntroCard(context),
        _buildReadyCard(context),
        JvmMemorySettingCard(
          enterKey: 'mobile-runtime-memory',
          order: 3,
          enterEpoch: _enterEpoch,
        ),
        JvmArgsSettingCard(
          enterKey: 'mobile-runtime-jvm-args',
          order: 4,
          enterEpoch: _enterEpoch,
        ),
        _buildJreCard(context, status),
        _buildBridgeCard(context, status),
        _buildWrapperCard(context, status),
        _buildAndroidWrapperCard(context, status),
        _buildClearCard(context, status, isReady),
        const ShellBottomNavSpacer(),
      ],
    );
  }

  /// 页内块级入场：与卡片共用同一条舞台时间轴，slot 按页面顺序排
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

  /// 这是什么：一段总述 + 三个「为什么」
  Widget _buildIntroCard(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    final hintStyle = textTheme.bodySmall?.copyWith(color: colors.itemHint);

    return VersionSettingCard(
      enterKey: 'mobile-runtime-intro',
      order: 1,
      enterEpoch: _enterEpoch,
      title: AppLocalizations.of(context).mrWhatIsThisTitle,
      subtitle: AppLocalizations.of(context).mrWhatIsThisSub,
      dividerAfter: const {0, 1, 2},
      children: [
        Text(
          AppLocalizations.of(context).mrWhatIsThisDesc,
          style: textTheme.bodyMedium,
        ),
        _buildQaTile(
          question: AppLocalizations.of(context).mrFaqJarQ,
          answer: AppLocalizations.of(context).mrFaqJarA,
          hintStyle: hintStyle,
        ),
        _buildQaTile(
          question: AppLocalizations.of(context).mrFaqJavaQ,
          answer: AppLocalizations.of(context).mrFaqJavaA,
          hintStyle: hintStyle,
        ),
        _buildQaTile(
          question: AppLocalizations.of(context).mrFaqBridgeQ,
          answer: AppLocalizations.of(context).mrFaqBridgeA,
          hintStyle: hintStyle,
        ),
      ],
    );
  }

  /// 问答行：问题 + 说明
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

  /// 一键准备好：缺什么装什么
  Widget _buildReadyCard(BuildContext context) {
    return VersionSettingCard(
      enterKey: 'mobile-runtime-ready',
      order: 2,
      enterEpoch: _enterEpoch,
      title: AppLocalizations.of(context).mrOneClickTitle,
      subtitle: AppLocalizations.of(context).mrOneClickSub,
      dividerAfter: const {},
      children: [
        _buildCaption(AppLocalizations.of(context).mrOneClickCaption),
        _buildPrimaryAction(
          label: AppLocalizations.of(context).mrInstallAllBtn,
          icon: CuIcons.downloadCircle,
          onTap: () => _startTask(BridgeRuntimeTarget.all, force: false),
        ),
      ],
    );
  }

  /// Java 运行环境：当前版本 / 可选版本 / 重装
  Widget _buildJreCard(BuildContext context, BridgeRuntimeStatus? status) {
    return VersionSettingCard(
      enterKey: 'mobile-runtime-jre',
      order: 5,
      enterEpoch: _enterEpoch,
      title: AppLocalizations.of(context).mrJavaTitle,
      subtitle: AppLocalizations.of(context).mrJavaSub,
      dividerAfter: const {0, 1},
      children: [
        _buildRow(
          title: AppLocalizations.of(context).commonCurrent,
          control: _buildReadOnlyText(_jreLine(status)),
          controlMinWidth: 140,
        ),
        _buildRow(
          title: AppLocalizations.of(context).mrVersionTitle,
          description: _isLoadingVersions ? AppLocalizations.of(context).mrLoadingVersions : AppLocalizations.of(context).mrJavaVersionDesc,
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
                label: (status?.jreVersions.isNotEmpty ?? false)
                    ? AppLocalizations.of(context).mrFollowLatestJava(status!.jreVersions.first.toString())
                    : AppLocalizations.of(context).mrFollowLatest,
              ),
              for (final version in _jreChoices(status))
                CuSelectOption(
                  value: version,
                  label: _jreOptionLabel(version, status),
                ),
            ],
          ),
        ),
        _buildCaption(
          AppLocalizations.of(context).mrJavaCaption(_abi ?? AppLocalizations.of(context).commonUnknown),
        ),
        _buildPrimaryAction(
          label: AppLocalizations.of(context).mrInstallSelectedJavaBtn,
          icon: CuIcons.toolbox,
          onTap: () => _startTask(BridgeRuntimeTarget.jre, force: true),
        ),
      ],
    );
  }

  /// Copper 桥：当前版本 / 可选版本 / 重装
  Widget _buildBridgeCard(BuildContext context, BridgeRuntimeStatus? status) {
    return VersionSettingCard(
      enterKey: 'mobile-runtime-bridge',
      order: 6,
      enterEpoch: _enterEpoch,
      title: AppLocalizations.of(context).mrBridgeTitle,
      subtitle: AppLocalizations.of(context).mrBridgeSub,
      dividerAfter: const {0, 1},
      children: [
        _buildRow(
          title: AppLocalizations.of(context).commonCurrent,
          control: _buildReadOnlyText(
            _installedLine(status?.bridgeTag, status?.bridgeBytes ?? 0),
          ),
          controlMinWidth: 140,
        ),
        _buildRow(
          title: AppLocalizations.of(context).mrVersionTitle,
          description: _isLoadingVersions ? AppLocalizations.of(context).mrLoadingVersions : AppLocalizations.of(context).mrBridgeVersionDesc,
          controlWidth: 320,
          control: CuSelect<String>(
            value: _options.bridgeTag ?? _followLatest,
            expanded: true,
            onChanged: (value) {
              _options.bridgeTag = value.isEmpty ? null : value;
              _saveOptions();
            },
            options: [
              CuSelectOption(value: _followLatest, label: AppLocalizations.of(context).mrFollowLatest),
              if (_options.bridgeTag != null &&
                  _options.bridgeTag!.isNotEmpty &&
                  !_bridgeVersions.contains(_options.bridgeTag))
                CuSelectOption(
                  value: _options.bridgeTag!,
                  label: _options.bridgeTag!,
                ),
              for (final tag in _bridgeVersions)
                CuSelectOption(value: tag, label: tag),
            ],
          ),
        ),
        _buildCaption(AppLocalizations.of(context).mrBridgeCaption),
        _buildPrimaryAction(
          label: AppLocalizations.of(context).mrReinstallBridgeBtn,
          icon: CuIcons.refresh,
          onTap: () => _startTask(BridgeRuntimeTarget.bridge, force: true),
        ),
      ],
    );
  }

  /// 模组加载器适配层：当前版本 / 说明 / 重装
  Widget _buildWrapperCard(BuildContext context, BridgeRuntimeStatus? status) {
    return VersionSettingCard(
      enterKey: 'mobile-runtime-wrapper',
      order: 7,
      enterEpoch: _enterEpoch,
      title: AppLocalizations.of(context).mrWrapperTitle,
      subtitle: AppLocalizations.of(context).mrWrapperSub,
      dividerAfter: const {0},
      children: [
        _buildRow(
          title: AppLocalizations.of(context).commonCurrent,
          control: _buildReadOnlyText(
            _installedLine(status?.wrapperVersion, status?.wrapperBytes ?? 0),
          ),
          controlMinWidth: 140,
        ),
        _buildCaption(
          AppLocalizations.of(context).mrWrapperCaption(BridgePayload.loaderWrapperVersion),
        ),
        _buildPrimaryAction(
          label: AppLocalizations.of(context).mrReinstallWrapperBtn,
          icon: CuIcons.refresh,
          onTap: () => _startTask(BridgeRuntimeTarget.wrapper, force: true),
        ),
      ],
    );
  }

  /// Android 包装器（ART 直跑 .apk）：当前版本 / 可选版本 / 安装重装 / 本地导入
  Widget _buildAndroidWrapperCard(
    BuildContext context,
    BridgeRuntimeStatus? status,
  ) {
    final l10n = AppLocalizations.of(context);
    final choices = _androidWrapperChoices();
    return VersionSettingCard(
      enterKey: 'mobile-runtime-android-wrapper',
      order: 8,
      enterEpoch: _enterEpoch,
      title: l10n.mrAndroidWrapperTitle,
      subtitle: l10n.mrAndroidWrapperSub,
      dividerAfter: const {0, 1},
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

  /// 清理：状态 + 危险动作
  Widget _buildClearCard(
    BuildContext context,
    BridgeRuntimeStatus? status,
    bool isReady,
  ) {
    return VersionSettingCard(
      enterKey: 'mobile-runtime-clear',
      order: 9,
      enterEpoch: _enterEpoch,
      title: AppLocalizations.of(context).mrCleanSectionTitle,
      subtitle: AppLocalizations.of(context).mrCleanSectionSub,
      dividerAfter: const {1},
      children: [
        _buildCaption(
          AppLocalizations.of(context).mrCleanCaption(formatBytes(status?.totalBytes ?? 0)),
        ),
        _buildRow(
          title: AppLocalizations.of(context).mrStatusTitle,
          control: CuBadge(
            label: isReady ? AppLocalizations.of(context).mrStatusReady : AppLocalizations.of(context).mrStatusIncomplete,
            tone: isReady ? CuBadgeTone.success : CuBadgeTone.danger,
          ),
          controlMinWidth: 110,
        ),
        CuButton(
          label: AppLocalizations.of(context).mrCleanRuntimeBtn,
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
