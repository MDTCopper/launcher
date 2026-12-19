import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_expand.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/selection/adaptive_select.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/components/core/cu_slider.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/scroll/list_view.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/components/version/version_setting_card.dart';
import 'package:copper_launcher/ui/components/version/version_setting_row.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/format/byte_unit.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/github_mirror.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/components/scroll/scroll_fade_mask.dart';

/// 下载设置：下载参数、HTTP 代理与 GitHub 镜像加速
///
/// 版面按「多分组设置页」模板：每个主题分组一张卡，独立设置项之间用 1px
/// 分割线，强相关联动组（代理方式 + 自定义表单）不加线；聚合操作走标准按钮网格
class DownloadSettingPage extends StatefulWidget {
  const DownloadSettingPage({super.key});

  @override
  State<StatefulWidget> createState() => _DownloadSettingPageState();
}

class _DownloadSettingPageState extends State<DownloadSettingPage> {
  /// 分项内切换代号：本页没有段内切换，恒为 0；显式传给卡片，
  /// 让「换段重播、窗口换档不重播」的语义与模板一致
  final int _enterEpoch = 0;

  Setting get setting => config.setting;

  DownloadOptions get downloadOptions => setting.downloadOptions;

  ProxyOptions get proxyOptions => setting.proxyOptions;

  ///限速档位（MB/s），0 表示不限速
  static const List<double> speedRankMBList = [
    0,
    0.1,
    0.2,
    0.3,
    0.4,
    0.5,
    0.6,
    0.8,
    1.0,
    1.2,
    1.5,
    2.0,
    2.5,
    3.0,
    3.5,
    4.0,
    5.0,
    6.0,
    7.0,
    8.0,
    9.0,
    10.0,
    15.0,
    20.0,
  ];

  /// 节点列表固定高度：节点多时在卡内滚动，不把页面撑长
  static const double _nodeListHeight = 300;

  late final TextEditingController githubTokenController;
  late final TextEditingController proxyHostController;
  late final TextEditingController proxyPortController;
  late final TextEditingController proxyUsernameController;
  late final TextEditingController proxyPasswordController;
  late final TextEditingController customNodeController;
  final FocusNode _customNodeFocusNode = FocusNode();
  String? _customNodeError;

  ///节点 → 测速耗时毫秒（null 表示失败）
  final Map<String, int?> _latencyMap = {};

  ///正在测速的节点
  final Set<String> _testingNodes = {};

  bool _testingAll = false;
  bool _crawling = false;

  @override
  void initState() {
    super.initState();
    githubTokenController = TextEditingController(text: setting.githubToken);
    proxyHostController = TextEditingController(text: proxyOptions.host);
    proxyPortController = TextEditingController(
      text: proxyOptions.port <= 0 ? '' : '${proxyOptions.port}',
    );
    proxyUsernameController = TextEditingController(
      text: proxyOptions.username,
    );
    proxyPasswordController = TextEditingController(
      text: proxyOptions.password,
    );
    customNodeController = TextEditingController();
    customNodeController.addListener(_clearCustomNodeError);
  }

  void _persistUncommittedFields() {
    var dirty = false;
    final token = githubTokenController.text.trim();
    if (setting.githubToken != token) {
      setting.githubToken = token;
      dirty = true;
    }
    if (proxyOptions.mode == ProxyMode.custom) {
      final host = proxyHostController.text.trim();
      final port = int.tryParse(proxyPortController.text.trim()) ?? 0;
      final username = proxyUsernameController.text.trim();
      final password = proxyPasswordController.text;
      if (proxyOptions.host != host ||
          proxyOptions.port != port ||
          proxyOptions.username != username ||
          proxyOptions.password != password) {
        proxyOptions.host = host;
        proxyOptions.port = port;
        proxyOptions.username = username;
        proxyOptions.password = password;
        dirty = true;
      }
    }
    if (dirty) _persistAndSync();
  }

  @override
  void dispose() {
    _persistUncommittedFields();
    githubTokenController.dispose();
    proxyHostController.dispose();
    proxyPortController.dispose();
    proxyUsernameController.dispose();
    proxyPasswordController.dispose();
    customNodeController.removeListener(_clearCustomNodeError);
    customNodeController.dispose();
    _customNodeFocusNode.dispose();
    super.dispose();
  }

  void _clearCustomNodeError() {
    if (_customNodeError != null && mounted) {
      setState(() => _customNodeError = null);
    }
  }

  ///写回 config 并同步网络单例（新请求/新下载即时生效）
  void _persistAndSync() {
    config.save();
    cio.applySettings(config.setting);
    addLog(
      .info,
      '下载设置已更新：代理：${cio.proxyInfo}；'
      '镜像：${config.setting.mirrorOptions.enabled ? config.setting.mirrorOptions.strategy.name : '关闭'}；'
      '限速：${downloadOptions.speedLimitBytes}；线程：${downloadOptions.maxTread}',
      tag: 'Setting',
    );
  }

  ///当前限速在档位列表中的下标
  int _speedRankIndex() {
    final bytes = downloadOptions.speedLimitBytes;
    if (bytes <= 0) return 0;
    final mb = (bytes / MB * 10).roundToDouble() / 10;
    for (int i = 0; i < speedRankMBList.length; i++) {
      if (speedRankMBList[i] >= mb) return i;
    }

    return speedRankMBList.length - 1;
  }

  void _saveProxyCustom() {
    setState(() {
      proxyOptions.host = proxyHostController.text.trim();
      proxyOptions.port = int.tryParse(proxyPortController.text.trim()) ?? 0;
      proxyOptions.username = proxyUsernameController.text.trim();
      proxyOptions.password = proxyPasswordController.text;
    });
    _persistAndSync();
  }

  Future<void> _crawlNodes() async {
    if (_crawling) return;
    setState(() => _crawling = true);
    try {
      await GithubMirror.instance.refreshCrawledNodes();
      if (!mounted) return;
      setState(() {
        _latencyMap.clear();
        //展示爬取预检得到的延迟
        _latencyMap.addAll(GithubMirror.instance.crawledLatencies);
      });
      showToast(
        context: context,
        text: AppLocalizations.of(context).downloadSettingNodesFetched,
        icon: CuIcons.cloudDone,
        tone: CuNoticeTone.success,
      );
    } finally {
      if (mounted) setState(() => _crawling = false);
    }
  }

  Future<void> _testNode(String node) async {
    if (_testingNodes.contains(node)) return;
    setState(() => _testingNodes.add(node));
    try {
      final ms = await GithubMirror.instance.measure(node, GithubMirror.probeUrl);
      if (mounted) {
        setState(() => _latencyMap[node] = ms);
      }
    } finally {
      if (mounted) setState(() => _testingNodes.remove(node));
    }
  }

  Future<void> _testAllNodes() async {
    if (_testingAll) return;
    final nodes = GithubMirror.instance.allNodes;
    if (nodes.isEmpty) return;
    setState(() {
      _testingAll = true;
      _testingNodes.addAll(nodes);
    });
    try {
      for (final node in nodes) {
        final ms = await GithubMirror.instance.measure(
          node,
          GithubMirror.probeUrl,
        );
        if (!mounted) return;
        setState(() {
          _testingNodes.remove(node);
          _latencyMap[node] = ms;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _testingNodes.removeAll(nodes);
          _testingAll = false;
        });
      }
    }
  }

  void _addCustomNode() {
    final node = GithubMirror.normalizeNode(customNodeController.text);
    final customs = config.setting.mirrorOptions.customNodes;
    if (node == null) {
      setState(() => _customNodeError = AppLocalizations.of(context).downloadSettingInvalidNode);
      _customNodeFocusNode.requestFocus();
      return;
    }
    if (customs.contains(node)) {
      setState(() => _customNodeError = AppLocalizations.of(context).downloadSettingDuplicateNode);
      _customNodeFocusNode.requestFocus();
      return;
    }
    setState(() {
      _customNodeError = null;
      customs.add(node);
      customNodeController.clear();
      _latencyMap.remove(node);
    });
    _persistAndSync();
    showToast(
      context: context,
      text: AppLocalizations.of(context).downloadSettingNodeAdded(node),
      icon: CuIcons.check,
      tone: CuNoticeTone.success,
    );
  }

  void _removeCustomNode(String node) {
    setState(() {
      config.setting.mirrorOptions.customNodes.remove(node);
      _latencyMap.remove(node);
    });
    _persistAndSync();
  }

  String _latencyText(String node) {
    if (_testingNodes.contains(node)) return AppLocalizations.of(context).downloadSettingTesting;
    final ms = _latencyMap[node];
    if (ms == null) return _latencyMap.containsKey(node) ? AppLocalizations.of(context).downloadSettingUnavailable : AppLocalizations.of(context).downloadSettingTapToTest;
    return '$ms ms';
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

  /// 卡内说明文字：不占控件的灰字
  Widget _buildCaption(String text) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Text(
      text,
      style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
    );
  }

  @override
  Widget build(BuildContext context) {
    final narrow = AppBreakpoints.isPortraitLayout(MediaQuery.sizeOf(context));
    final padding = narrow ? AppSpacing.group : AppSpacing.section;

    return CuListView(
      padding: EdgeInsets.fromLTRB(padding, padding, padding, 0),
      children: [
        _buildDownloadCard(context),
        _buildProxyCard(context),
        _buildMirrorCard(context),
        const ShellBottomNavSpacer(),
      ],
    );
  }

  /// 下载卡：限速 / 线程 / 本体来源 / GitHub Token
  Widget _buildDownloadCard(BuildContext context) {
    final rankIndex = _speedRankIndex();
    final divisions = speedRankMBList.length - 1;
    final downloadSpeed = rankIndex == 0
        ? AppLocalizations.of(context).downloadSettingUnlimited
        : '${speedRankMBList[rankIndex].toStringAsFixed(1)} MB/s';

    return VersionSettingCard(
      enterKey: 'download-setting-download',
      order: 1,
      enterEpoch: _enterEpoch,
      title: AppLocalizations.of(context).downloadSettingSectionTitle,
      subtitle: AppLocalizations.of(context).downloadSettingSectionSubtitle,
      dividerAfter: const {0, 1, 2},
      children: [
        CuSlider(
          title: AppLocalizations.of(context).downloadSettingSpeedLimitTitle,
          value: rankIndex / divisions,
          divisions: divisions,
          valueLabel: downloadSpeed,
          minLabel: AppLocalizations.of(context).downloadSettingUnlimited,
          maxLabel: '${speedRankMBList.last.toStringAsFixed(0)} MB/s',
          onChanged: (value) {
            final rank = (value * divisions).round().clamp(0, divisions);
            setState(() {
              downloadOptions.speedLimitBytes = (speedRankMBList[rank] * MB)
                  .round();
            });
            _persistAndSync();
          },
        ),
        CuSlider(
          key: const ValueKey('downloadSettingThreadsSlider'),
          title: AppLocalizations.of(context).downloadSettingThreadsTitle,
          value: (downloadOptions.maxTread.clamp(1, 16) - 1) / 15,
          min: 1,
          max: 16,
          divisions: 15,
          valueLabel: AppLocalizations.of(context).downloadSettingThreadsValue(
            downloadOptions.maxTread.clamp(1, 16),
          ),
          minLabel: '1',
          maxLabel: '16',
          onChanged: (value) {
            setState(() {
              downloadOptions.maxTread = (1 + value * 15).round().clamp(1, 16);
            });
            _persistAndSync();
          },
        ),
        _buildRow(
          title: AppLocalizations.of(context).downloadSettingGameSourceTitle,
          description:
              AppLocalizations.of(context).downloadSettingGameSourceDesc,
          controlWidth: 300,
          control: CuSelect<BodySourceStrategy>(
            value: downloadOptions.bodySource,
            expanded: true,
            onChanged: (value) {
              setState(() {
                downloadOptions.bodySource = value;
              });
              _persistAndSync();
            },
            options: [
              CuSelectOption(
                value: BodySourceStrategy.domesticFirst,
                label: AppLocalizations.of(context).downloadSettingSourceCnFirst,
              ),
              CuSelectOption(
                value: BodySourceStrategy.githubFirst,
                label: AppLocalizations.of(context).downloadSettingSourceOfficialFirst,
              ),
              CuSelectOption(
                value: BodySourceStrategy.domesticOnly,
                label: AppLocalizations.of(context).downloadSettingSourceCnOnly,
              ),
              CuSelectOption(
                value: BodySourceStrategy.githubOnly,
                label: AppLocalizations.of(context).downloadSettingSourceOfficialOnly,
              ),
            ],
          ),
        ),
        _buildRow(
          title: AppLocalizations.of(context).downloadSettingGithubTokenTitle,
          description: AppLocalizations.of(context).downloadSettingGithubTokenDesc,
          stacked: true,
          control: CuTextField(
            controller: githubTokenController,
            label: 'Token',
            hint: AppLocalizations.of(context).downloadSettingGithubTokenHint,
            onSubmitted: (_) {
              setState(() {
                setting.githubToken = githubTokenController.text.trim();
              });
              _persistAndSync();
            },
          ),
        ),
      ],
    );
  }

  /// 代理卡：代理方式与自定义表单是强相关联动组，组内不放分割线
  Widget _buildProxyCard(BuildContext context) {
    return VersionSettingCard(
      enterKey: 'download-setting-proxy',
      order: 2,
      enterEpoch: _enterEpoch,
      title: AppLocalizations.of(context).downloadSettingProxySectionTitle,
      subtitle: AppLocalizations.of(context).downloadSettingProxySectionSubtitle,
      dividerAfter: const {},
      children: [
        _buildRow(
          title: AppLocalizations.of(context).downloadSettingProxyModeTitle,
          description: AppLocalizations.of(context).downloadSettingProxyModeDesc,
          controlWidth: 300,
          control: AdaptiveSelect<ProxyMode>(
            options: [
              CuSelectOption(
                value: ProxyMode.system,
                label: AppLocalizations.of(context).downloadSettingProxySystem,
              ),
              CuSelectOption(
                value: ProxyMode.custom,
                label: AppLocalizations.of(context).downloadSettingProxyCustom,
              ),
              CuSelectOption(
                value: ProxyMode.off,
                label: AppLocalizations.of(context).downloadSettingProxyOff,
              ),
            ],
            value: proxyOptions.mode,
            onChanged: (mode) {
              setState(() {
                proxyOptions.mode = mode;
                //切到自定义且没填地址时给常用默认值，避免留下空表单
                if (mode == ProxyMode.custom) {
                  if (proxyOptions.host.isEmpty) {
                    proxyOptions.host = '127.0.0.1';
                    proxyHostController.text = proxyOptions.host;
                  }
                  if (proxyOptions.port <= 0) {
                    proxyOptions.port = 7890;
                    proxyPortController.text = '${proxyOptions.port}';
                  }
                }
              });
              _persistAndSync();
            },
          ),
        ),
        CuExpand(
          expanded: proxyOptions.mode == ProxyMode.custom,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildRow(
                title: AppLocalizations.of(context).downloadSettingProxyHostTitle,
                description: AppLocalizations.of(context).downloadSettingProxyHostDesc,
                stacked: true,
                control: CuTextField(
                  controller: proxyHostController,
                  hint: '127.0.0.1',
                  onSubmitted: (_) => _saveProxyCustom(),
                ),
              ),
              _buildRow(
                title: AppLocalizations.of(context).downloadSettingProxyPortTitle,
                description: AppLocalizations.of(context).downloadSettingProxyPortDesc,
                stacked: true,
                control: CuTextField(
                  controller: proxyPortController,
                  hint: '7890',
                  keyboardType: TextInputType.number,
                  onSubmitted: (_) => _saveProxyCustom(),
                ),
              ),
              _buildRow(
                title: AppLocalizations.of(context).downloadSettingProxyUserTitle,
                description: AppLocalizations.of(context).downloadSettingProxyUserDesc,
                stacked: true,
                control: CuTextField(
                  controller: proxyUsernameController,
                  onSubmitted: (_) => _saveProxyCustom(),
                ),
              ),
              _buildRow(
                title: AppLocalizations.of(context).downloadSettingProxyPassTitle,
                description: AppLocalizations.of(context).downloadSettingProxyPassDesc,
                stacked: true,
                control: CuTextField(
                  controller: proxyPasswordController,
                  obscure: true,
                  onSubmitted: (_) => _saveProxyCustom(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// GitHub 镜像加速卡：开关 / 策略 / 快捷操作 / 自定义节点 / 节点列表
  Widget _buildMirrorCard(BuildContext context) {
    final mirror = GithubMirror.instance;
    final customs = config.setting.mirrorOptions.customNodes;
    final presetCount = mirror.presetNodes.length + mirror.crawledNodes.length;
    final nodes = <({String node, bool custom})>[
      for (final node in mirror.presetNodes) (node: node, custom: false),
      for (final node in mirror.crawledNodes) (node: node, custom: false),
      for (final node in customs) (node: node, custom: true),
    ];

    return VersionSettingCard(
      enterKey: 'download-setting-mirror',
      order: 3,
      enterEpoch: _enterEpoch,
      title: AppLocalizations.of(context).downloadSettingMirrorSectionTitle,
      subtitle: AppLocalizations.of(context).downloadSettingMirrorSectionSubtitle,
      dividerAfter: const {1, 4},
      children: [
        _buildRow(
          title: AppLocalizations.of(context).downloadSettingMirrorEnableTitle,
          description: AppLocalizations.of(context).downloadSettingMirrorEnableDesc,
          controlMinWidth: 52,
          control: CuSwitch(
            value: mirror.enabled,
            onChanged: (value) {
              setState(() {
                config.setting.mirrorOptions.enabled = value;
              });
              _persistAndSync();
            },
          ),
        ),
        _buildRow(
          title: AppLocalizations.of(context).downloadSettingMirrorStrategyTitle,
          description: AppLocalizations.of(context).downloadSettingMirrorStrategyDesc,
          controlWidth: 300,
          control: CuSelect<MirrorStrategy>(
            value: config.setting.mirrorOptions.strategy,
            expanded: true,
            onChanged: (value) {
              setState(() {
                config.setting.mirrorOptions.strategy = value;
              });
              _persistAndSync();
            },
            options: [
              CuSelectOption(value: MirrorStrategy.githubFirst, label: AppLocalizations.of(context).downloadSettingSourceOfficialFirst),
              CuSelectOption(value: MirrorStrategy.mirrorFirst, label: AppLocalizations.of(context).downloadSettingMirrorFirst),
              CuSelectOption(value: MirrorStrategy.githubOnly, label: AppLocalizations.of(context).downloadSettingSourceOfficialOnly),
            ],
          ),
        ),
        _buildCaption(AppLocalizations.of(context).downloadSettingNodeStats(presetCount, customs.length)),
        _buildActionGrid([
          (
            icon: CuIcons.cloudDownload,
            label: _crawling ? AppLocalizations.of(context).downloadSettingFetching : AppLocalizations.of(context).downloadSettingFetchNodes,
            enabled: !_crawling,
            onTap: _crawlNodes,
          ),
          (
            icon: CuIcons.bolt,
            label: _testingAll ? AppLocalizations.of(context).downloadSettingTesting : AppLocalizations.of(context).downloadSettingTestAll,
            enabled: !_testingAll,
            onTap: _testAllNodes,
          ),
        ]),
        _buildAddNodeRow(),
        _buildNodeList(nodes),
      ],
    );
  }

  /// 聚合快捷操作：可用宽 < 460 切 2 列，标准 CuButton 平铺
  Widget _buildActionGrid(
    List<({IconData icon, String label, bool enabled, VoidCallback onTap})>
    actions,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = AppSpacing.related;
        final maxCols = constraints.maxWidth < 460 ? 2 : actions.length;
        final fitCols = ((constraints.maxWidth + gap) / (156 + gap))
            .floor()
            .clamp(1, maxCols);
        final columns = fitCols.clamp(1, actions.length);
        final itemWidth =
            ((constraints.maxWidth - gap * (columns - 1)) / columns)
                .floorToDouble();
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final action in actions)
              SizedBox(
                width: itemWidth,
                child: CuButton(
                  label: action.label,
                  icon: action.icon,
                  kind: CuButtonKind.plain,
                  expanded: true,
                  enabled: action.enabled,
                  onTap: action.onTap,
                ),
              ),
          ],
        );
      },
    );
  }

  /// 添加自定义节点：输入框与按钮同基线对齐，窄屏自动上下排
  Widget _buildAddNodeRow() {
    final l10n = AppLocalizations.of(context);
    final field = CuTextField(
      controller: customNodeController,
      focusNode: _customNodeFocusNode,
      hint: '${l10n.downloadSettingNodePrefixLabel}（https://example.com/）',
      error: _customNodeError,
      onSubmitted: (_) => _addCustomNode(),
    );
    final button = CuButton(
      label: l10n.downloadSettingAddCustomNode,
      icon: CuIcons.add,
      kind: CuButtonKind.plain,
      onTap: _addCustomNode,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 460) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              field,
              Align(alignment: Alignment.centerRight, child: button),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.related,
          children: [
            Expanded(child: field),
            button,
          ],
        );
      },
    );
  }

  /// 节点列表：卡内定高滚动，一行一个节点，点行测速、自定义节点可移除
  Widget _buildNodeList(List<({String node, bool custom})> nodes) {
    if (nodes.isEmpty) {
      return SizedBox(
        height: _nodeListHeight,
        child: CuEmptyState(
          icon: CuIcons.server,
          title: AppLocalizations.of(context).downloadSettingNoNodesTitle,
          message: AppLocalizations.of(context).downloadSettingNoNodesMessage,
        ),
      );
    }
    final colors = AppColors.of(context);
    return Container(
      height: _nodeListHeight,
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: ScrollFadeSurface(
        color: colors.lowBackgroundOnCard,
        child: CuSingleChildScrollView(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < nodes.length; index++)
                _buildNodeTile(
                  nodes[index].node,
                  isCustom: nodes[index].custom,
                  showDivider: index != nodes.length - 1,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNodeTile(
    String node, {
    required bool isCustom,
    required bool showDivider,
  }) {
    final colors = AppColors.of(context);
    return CuListTile(
      borderRadius: BorderRadius.zero,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.related,
        vertical: AppSpacing.tight,
      ),
      leading: Icon(
        isCustom ? CuIcons.star : CuIcons.globe,
        size: AppIconSize.item,
      ),
      title: Text(node, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: AnimatedSwitcher(
        duration: (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (currentChild, previousChildren) => Stack(
          alignment: Alignment.centerLeft,
          children: [
            ...previousChildren,
            ?currentChild,
          ],
        ),
        child: Text(
          _latencyText(node),
          key: ValueKey(_latencyText(node)),
        ),
      ),
      trailing: isCustom
          ? CuIconButton.compact(
              icon: CuIcons.trash,
              hint: AppLocalizations.of(context).downloadSettingRemoveNodeHint,
              onTap: () => _removeCustomNode(node),
            )
          : null,
      onTap: () => _testNode(node),
      decoration: showDivider
          ? BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: colors.border,
                  width: AppBorderWidth.hairline,
                ),
              ),
            )
          : null,
    );
  }
}
