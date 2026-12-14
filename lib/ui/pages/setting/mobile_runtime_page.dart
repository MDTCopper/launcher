import 'dart:io';

import 'package:copper_launcher/domain/bridge_installer.dart';
import 'package:copper_launcher/domain/bridge_payload.dart';
import 'package:copper_launcher/domain/bridge_runtime_options.dart';
import 'package:copper_launcher/domain/task.dart';
import 'package:copper_launcher/domain/task_manager.dart';
import 'package:copper_launcher/domain/tasks/bridge_runtime_task.dart';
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
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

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
    if (!mounted) return;
    setState(() {
      _status = status;
      _abi = abi;
    });
    _loadVersions();
  }

  /// 版本列表要联网（仓库 tag），单独加载，失败就只留「跟随最新」
  Future<void> _loadVersions() async {
    setState(() => _isLoadingVersions = true);
    final versions =
        await (MobileRuntimePage.debugVersionsLoader?.call() ??
            BridgeInstaller.fetchAvailableVersions());
    if (!mounted) return;
    setState(() {
      _jreVersions = versions.jreVersions;
      _bridgeVersions = versions.bridgeTags;
      _isLoadingVersions = false;
    });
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
      text: '已加入任务：${target.label}',
      icon: Icons.downloading,
      tone: CuNoticeTone.info,
    );
  }

  void _clear() {
    CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: '清理移动端运行环境？',
      message:
          '会删掉 Java 运行环境、Copper 桥与模组加载器适配层'
          '（当前共 ${formatBytes(_status?.totalBytes ?? 0)}）；'
          'arc 原生库保留，下次启动会自动重新下载',
      actions: [
        const CuDialogAction(label: '取消'),
        CuDialogAction(
          label: '清理',
          style: CuDialogActionStyle.danger,
          onTap: () async {
            await BridgeInstaller.clearRuntime();
            if (!mounted) return;
            showToast(
              context: context,
              text: '已清理运行环境，下次启动会重新下载',
              icon: CuIcons.check,
              tone: CuNoticeTone.success,
            );
            await _reload();
          },
        ),
      ],
    );
  }

  /// 一行「版本 · 占用」，没装给「未安装」
  String _installedLine(String? version, int bytes) =>
      version == null ? '未安装' : '$version · ${formatBytes(bytes)}';

  /// Java 那一行：按大版本显示（`Java 25`），没装给「未安装」
  String _jreLine(BridgeRuntimeStatus? status) {
    final version = status?.jreVersion;
    if (version == null) return '未安装';
    if (status?.jreInstalled != true) return 'Java $version · 未安装';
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
      return 'Java $version（已安装）';
    }
    if (_jreVersions.contains(version)) return 'Java $version（可下载）';
    // 版本列表没取到（离线）时不乱下结论
    if (_jreVersions.isEmpty) return 'Java $version（未安装）';
    return 'Java $version（上游没有这个版本）';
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
                title: '当前平台用不到',
                text:
                    '这份运行环境只在 Android 上用得上，当前平台是'
                    '${Platform.operatingSystem}',
              ),
            ),
          ),
        _buildIntroCard(context),
        _buildReadyCard(context),
        _buildJreCard(context, status),
        _buildBridgeCard(context, status),
        _buildWrapperCard(context, status),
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
      title: '这是什么',
      subtitle: 'Android 上跑桌面版游戏要的那套载荷',
      dividerAfter: const {0, 1, 2},
      children: [
        Text(
          'Android 上跑桌面版游戏要用的一整套运行环境：一份 Java、一层 Copper 桥、'
          '一个跑模组时的适配层。与游戏版本无关，装一次所有版本共用。',
          style: textTheme.bodyMedium,
        ),
        _buildQaTile(
          question: '为什么是 .jar 而不是 apk',
          answer:
              '官方 Android 版是另一套工程，桌面版的模组在它上面跑不了；'
              '这里跑的是桌面版本体，所以需要下面这些。',
          hintStyle: hintStyle,
        ),
        _buildQaTile(
          question: '为什么 Java 是特别定制的',
          answer: '官方 JDK 没有对应 Android 的完整分发，这份是按设备 ABI 重新构建的。',
          hintStyle: hintStyle,
        ),
        _buildQaTile(
          question: 'Copper 桥是干什么的',
          answer: '负责把这份 Java 拉起来、摆好参数与模组环境，再把游戏画面接到 Android 上。',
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
      title: '一键准备好',
      subtitle: '缺什么装什么，已经齐的不重下',
      dividerAfter: const {},
      children: [
        _buildCaption('不想逐项挑版本就用这个：缺什么装什么，已经齐的不重下。'),
        _buildPrimaryAction(
          label: '把运行环境装齐',
          icon: Icons.download_for_offline_outlined,
          onTap: () => _startTask(BridgeRuntimeTarget.all, force: false),
        ),
      ],
    );
  }

  /// Java 运行环境：当前版本 / 可选版本 / 重装
  Widget _buildJreCard(BuildContext context, BridgeRuntimeStatus? status) {
    return VersionSettingCard(
      enterKey: 'mobile-runtime-jre',
      order: 3,
      enterEpoch: _enterEpoch,
      title: 'Java 运行环境',
      subtitle: '按 Java 大版本管理',
      dividerAfter: const {0, 1},
      children: [
        _buildRow(
          title: '当前',
          control: _buildReadOnlyText(_jreLine(status)),
          controlMinWidth: 140,
        ),
        _buildRow(
          title: '版本',
          description: _isLoadingVersions ? '正在读取可下载版本…' : '跟随最新或钉住某个大版本',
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
                    ? '跟随最新（当前 Java ${status!.jreVersions.first}）'
                    : '跟随最新',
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
          '按 Java 大版本管理（17 / 25 …）：跟随最新就用上游最新的那份，'
          '钉住别的版本会缺哪份装哪份；上游换构建不会自动重下。'
          '设备 ABI：${_abi ?? '未知'}',
        ),
        _buildPrimaryAction(
          label: '安装 / 重装所选版本',
          icon: Icons.build_circle_outlined,
          onTap: () => _startTask(BridgeRuntimeTarget.jre, force: true),
        ),
      ],
    );
  }

  /// Copper 桥：当前版本 / 可选版本 / 重装
  Widget _buildBridgeCard(BuildContext context, BridgeRuntimeStatus? status) {
    return VersionSettingCard(
      enterKey: 'mobile-runtime-bridge',
      order: 4,
      enterEpoch: _enterEpoch,
      title: 'Copper 桥',
      subtitle: '启动游戏时真正干活的那层',
      dividerAfter: const {0, 1},
      children: [
        _buildRow(
          title: '当前',
          control: _buildReadOnlyText(
            _installedLine(status?.bridgeTag, status?.bridgeBytes ?? 0),
          ),
          controlMinWidth: 140,
        ),
        _buildRow(
          title: '版本',
          description: _isLoadingVersions ? '正在读取可下载版本…' : '跟随最新或钉住某个 tag',
          controlWidth: 320,
          control: CuSelect<String>(
            value: _options.bridgeTag ?? _followLatest,
            expanded: true,
            onChanged: (value) {
              _options.bridgeTag = value.isEmpty ? null : value;
              _saveOptions();
            },
            options: [
              const CuSelectOption(value: _followLatest, label: '跟随最新'),
              for (final tag in _bridgeVersions)
                CuSelectOption(value: tag, label: tag),
            ],
          ),
        ),
        _buildCaption('启动游戏时真正干活的那层（现在上游只有 snapshot：跟着 main 走）'),
        _buildPrimaryAction(
          label: '重装 Copper 桥',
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
      order: 5,
      enterEpoch: _enterEpoch,
      title: '模组加载器适配层',
      subtitle: '跑 Copper 模组的版本才用得上',
      dividerAfter: const {0},
      children: [
        _buildRow(
          title: '当前',
          control: _buildReadOnlyText(
            _installedLine(status?.wrapperVersion, status?.wrapperBytes ?? 0),
          ),
          controlMinWidth: 140,
        ),
        _buildCaption(
          '只有跑 Copper 模组的版本才用得上，原版启动不需要它'
          '（版本固定 ${BridgePayload.loaderWrapperVersion}，与加载器一起编译）',
        ),
        _buildPrimaryAction(
          label: '重装模组加载器适配层',
          icon: CuIcons.refresh,
          onTap: () => _startTask(BridgeRuntimeTarget.wrapper, force: true),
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
      order: 6,
      enterEpoch: _enterEpoch,
      title: '清理',
      subtitle: '删掉 Java、桥与适配层，arc 原生库保留',
      dividerAfter: const {1},
      children: [
        _buildCaption(
          '删掉上面三项（共 ${formatBytes(status?.totalBytes ?? 0)}），'
          'arc 原生库保留；下次启动会自动重新下载',
        ),
        _buildRow(
          title: '状态',
          control: CuBadge(
            label: isReady ? '已就绪' : '不齐（缺件）',
            tone: isReady ? CuBadgeTone.success : CuBadgeTone.danger,
          ),
          controlMinWidth: 110,
        ),
        CuButton(
          label: '清理运行环境',
          icon: CuIcons.trash,
          kind: CuButtonKind.plain,
          danger: true,
          expanded: true,
          onTap: _clear,
        ),
      ],
    );
  }
}
