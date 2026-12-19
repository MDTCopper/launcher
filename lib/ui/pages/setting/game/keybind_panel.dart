import 'dart:io';

import 'package:copper_launcher/data/mindustry/settings/key_code.dart';
import 'package:copper_launcher/data/mindustry/settings/keybind_metadata.dart';
import 'package:copper_launcher/data/mindustry/settings/keybind_settings.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_inline_confirm.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';

import 'key_capture_dialog.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// 游戏内键位编辑
///
/// 键位存在游戏 `settings.bin` 的 `keybind-default-keyboard-<名>-*` 键里，
/// 与启动器其它设置项不同：这里**直接改**选中版本的 settings.bin，
/// 不经过启动器自己的覆盖补丁（键位要跟着云存档整份同步）
///
/// 面板自身不套外卡：由调用方（游戏内设置页）提供分组卡，这里只出
/// 顶部说明条 + 按分组排好的行式条目
class KeybindPanel extends StatefulWidget {
  const KeybindPanel({super.key, required this.version, required this.specs});

  final Mindustry version;
  final List<KeybindSpec> specs;

  /// 测试探针：累计构建过的键位行数（窗口换档不应增长）
  @visibleForTesting
  static int get debugRowBuildCount => _KeybindPanelState.debugRowBuildCount;

  @visibleForTesting
  static void resetTestingHooks() => _KeybindPanelState.debugRowBuildCount = 0;

  @override
  State<StatefulWidget> createState() => _KeybindPanelState();
}

class _KeybindPanelState extends State<KeybindPanel> {
  late MindustrySettings _settings;

  /// 「全部恢复默认」的二次确认气泡控制器：交给它开关，按钮保留自身点击反馈
  final CuInlineConfirmController _resetAllConfirm =
      CuInlineConfirmController();

  /// 文件在、但解不开：一律不给改，免得把玩家的其它设置写坏
  bool _unreadable = false;

  /// 这个版本还没跑过游戏，改键位会新建 settings.bin
  bool _missingFile = false;

  /// 行列表缓存：行内容与宽度无关（横向还是换行由行内 [LayoutBuilder] 决定），
  /// 窗口换档只重新布局、不重建行；数据写入 / 主题变化才失效
  List<Widget>? _rowsCache;
  AppColors? _rowsCacheSkin;
  String? _rowsCacheLocale;
  bool _rowsDirty = true;

  /// 测试探针：累计构建过的键位行数（resize 不应增长）
  static int debugRowBuildCount = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant KeybindPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.version.id != widget.version.id) {
      _load();
    } else if (oldWidget.specs != widget.specs) {
      _invalidateRows();
    }
  }

  void _load() {
    final path = widget.version.settingPath;
    _missingFile = !File(path).existsSync();
    _settings = MindustrySettings.fromFile(path);
    _unreadable = !_settings.readable;
    _invalidateRows();
  }

  /// 行内容依赖键位值：写回 / 重读后让缓存失效
  void _invalidateRows() {
    _rowsDirty = true;
    _rowsCache = null;
  }

  // ── 读写 ──

  /// 某个键位当前的自定义值；null = 游戏默认
  MindustryKeybindValue? _valueOf(KeybindSpec spec) =>
      _settings.keybindValue(spec.name);

  bool get _hasCustom =>
      widget.specs.any((spec) => _settings.keybindValue(spec.name) != null);

  /// 单键键位写回；[ordinal] 是 arc KeyCode 序号
  Future<void> _writeSingle(KeybindSpec spec, int ordinal) async {
    _settings.setKeybindSingle(spec.name, ordinal);
    await _save('${spec.title} → ${_labelOf(ordinal)}');
  }

  /// 轴键位写回：只换一侧，另一侧保持当前值（没自定义就用默认）
  Future<void> _writeAxis(
    KeybindSpec spec, {
    required bool maxSide,
    required int ordinal,
  }) async {
    final current = _valueOf(spec);
    final fallbackMin = _ordinalOfName(spec.defaultKey);
    final fallbackMax = _ordinalOfName(spec.defaultKeyMax ?? spec.defaultKey);
    final min = maxSide ? (current?.min ?? fallbackMin) : ordinal;
    final max = maxSide ? ordinal : (current?.max ?? fallbackMax);
    _settings.setKeybindAxis(spec.name, min, max);
    await _save('${spec.title} → ${_labelOf(min)} / ${_labelOf(max)}');
  }

  Future<void> _save(String action) async {
    //先按内存里的新值刷新界面，写盘失败再读回磁盘上的真实状态
    if (mounted) {
      setState(() {
        _missingFile = false;
        _invalidateRows();
      });
    }
    try {
      await _settings.saveAsync();
      addLog(.info, '[${widget.version.tag}] 键位已写入：$action', tag: 'Version');
    } catch (e) {
      showFeedbackNotice(
        context: mounted ? context : null,
        title: AppL10n.current.keybindSaveFailedTitle,
        content: AppL10n.current.keybindSaveFailedContent,
        tone: CuNoticeTone.danger,
      );
      addLog(
        .error,
        '[${widget.version.tag}] 保存键位失败：$action，${removeNewlines('$e')}',
        tag: 'Version',
      );
      if (mounted) setState(_load);
    }
  }

  Future<void> _reset(KeybindSpec spec) async {
    _settings.resetKeybind(spec.name);
    await _save('${spec.title} 恢复默认');
  }

  Future<void> _resetAll() async {
    for (final spec in widget.specs) {
      _settings.resetKeybind(spec.name);
    }
    await _save('全部键位恢复默认');
  }

  // ── 捕获 ──

  Future<void> _captureSingle(KeybindSpec spec) async {
    if (_unreadable) return;
    final code = await showKeyCaptureDialog(
      context,
      title: spec.title,
      hint: Platform.isAndroid
          ? AppLocalizations.of(context).keybindCaptureHintAndroid
          : AppLocalizations.of(context).keybindCaptureHintDesktop,
    );
    if (code == null || !mounted) return;
    await _writeSingle(spec, code.ordinal);
  }

  Future<void> _captureAxis(KeybindSpec spec, {required bool maxSide}) async {
    if (_unreadable) return;
    final code = await showKeyCaptureDialog(
      context,
      title: '${spec.title} (${maxSide ? AppLocalizations.of(context).keybindAxisPositive : AppLocalizations.of(context).keybindAxisNegative})',
      hint: Platform.isAndroid
          ? AppLocalizations.of(context).keybindCaptureHintAndroid
          : AppLocalizations.of(context).keybindCaptureHintDesktop,
    );
    if (code == null || !mounted) return;
    await _writeAxis(spec, maxSide: maxSide, ordinal: code.ordinal);
  }

  // ── 显示值 ──

  String _labelOf(int ordinal) =>
      mindustryKeyCodeOf(ordinal)?.label ?? AppL10n.current.keybindCodeFallback(ordinal);

  int _ordinalOfName(String name) =>
      mindustryKeyCodeNamed(name)?.ordinal ?? mindustryUnsetKeyOrdinal;

  /// 单键键位显示的文字：自定义优先，否则是目录里的默认键
  String _singleLabel(KeybindSpec spec) {
    final value = _valueOf(spec);
    if (value == null) return _labelOf(_ordinalOfName(spec.defaultKey));
    if (value.isAxis) {
      return '${_labelOf(value.min!)} / ${_labelOf(value.max!)}';
    }
    return _labelOf(value.key!);
  }

  /// 轴键位某一侧的序号
  int _axisOrdinal(KeybindSpec spec, {required bool maxSide}) {
    final value = _valueOf(spec);
    if (value != null && value.isAxis) {
      return maxSide ? value.max! : value.min!;
    }
    final fallback = maxSide
        ? (spec.defaultKeyMax ?? spec.defaultKey)
        : spec.defaultKey;
    return _ordinalOfName(fallback);
  }

  /// 按分组排好的「组 → 键位」列表：组标题只在组第一行前出现
  List<(KeybindGroup, List<KeybindSpec>)> _groupedSpecs() {
    final groups = <(KeybindGroup, List<KeybindSpec>)>[];
    for (final spec in widget.specs) {
      if (groups.isEmpty || groups.last.$1 != spec.group) {
        groups.add((spec.group, [spec]));
      } else {
        groups.last.$2.add(spec);
      }
    }
    return groups;
  }

  // ── 构建 ──

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [_buildHeader(), if (!_unreadable) ..._buildRows(context)],
    );
  }

  /// 分组行列表：同主题、同数据时复用上次的 widget 实例，
  /// 窗口换档只触发重排（行内 [LayoutBuilder]），不重跑整份 88 行的构建
  List<Widget> _buildRows(BuildContext context) {
    final skin = AppColors.of(context);
    final locale = AppLocalizations.of(context).localeName;
    final cache = _rowsCache;
    if (cache != null &&
        !_rowsDirty &&
        identical(_rowsCacheSkin, skin) &&
        _rowsCacheLocale == locale) {
      return cache;
    }
    final rows = <Widget>[
      for (final group in _groupedSpecs()) _buildGroup(group.$1, group.$2),
    ];
    _rowsCache = rows;
    _rowsCacheSkin = skin;
    _rowsCacheLocale = locale;
    _rowsDirty = false;
    debugRowBuildCount += widget.specs.length;
    return rows;
  }

  /// 顶部说明条：写盘口径 + 平台 / 文件状态提示；全部恢复默认收进说明条动作位
  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.related,
      children: [
        CuNotice(
          tone: CuNoticeTone.note,
          text: AppLocalizations.of(context).gameSettingKeybindSubtitle,
          action: _buildResetAllButton(),
        ),
        if (Platform.isAndroid)
          CuNotice(tone: CuNoticeTone.warning, text: AppLocalizations.of(context).keybindMobileNotice),
        if (_missingFile)
          CuNotice(tone: CuNoticeTone.info, text: AppLocalizations.of(context).keybindNewFileNotice),
        if (_unreadable)
          CuNotice(
            tone: CuNoticeTone.danger,
            text: AppLocalizations.of(context).keybindUnreadableError,
          ),
      ],
    );
  }

  /// 「全部恢复默认」：有自定义键位时点击出气泡二次确认，没有改动时禁用
  ///
  /// 按钮自己的点击只交给 [CuInlineConfirm] 开气泡，不直接恢复
  Widget _buildResetAllButton() {
    final button = CuButton(
      label: AppLocalizations.of(context).keybindResetAll,
      icon: CuIcons.history,
      kind: CuButtonKind.plain,
      size: CuButtonSize.compact,
      enabled: _hasCustom,
      onTap: _hasCustom ? _resetAllConfirm.toggle : null,
    );
    if (!_hasCustom) return button;
    return CuInlineConfirm(
      controller: _resetAllConfirm,
      hint: AppLocalizations.of(context).keybindResetAllHint(widget.specs.length),
      confirmLabel: AppLocalizations.of(context).keybindResetAllConfirm,
      onConfirm: _resetAll,
      child: button,
    );
  }

  /// 一个分组：组标题 + 行式条目，条目之间 1px 分割线
  Widget _buildGroup(KeybindGroup group, List<KeybindSpec> specs) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            top: AppSpacing.related,
            bottom: AppSpacing.tight,
          ),
          child: Text(
            group.title,
            style: textTheme.labelLarge?.copyWith(color: colors.interactive),
          ),
        ),
        for (var i = 0; i < specs.length; i++) ...[
          _buildRow(specs[i]),
          if (i != specs.length - 1)
            SizedBox(
              height: AppBorderWidth.hairline,
              child: ColoredBox(color: colors.border),
            ),
        ],
      ],
    );
  }

  /// 键位行：标题在左，键位短按钮与恢复默认在右；横向空间不够时键位换到下一行
  Widget _buildRow(KeybindSpec spec) {
    final customized = _valueOf(spec) != null;
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    final chips = <Widget>[
      if (spec.axis) ...[
        _buildKeyChip(
          label: _labelOf(_axisOrdinal(spec, maxSide: false)),
          customized: customized,
          onTap: () => _captureAxis(spec, maxSide: false),
        ),
        _buildKeyChip(
          label: _labelOf(_axisOrdinal(spec, maxSide: true)),
          customized: customized,
          onTap: () => _captureAxis(spec, maxSide: true),
        ),
      ] else
        _buildKeyChip(
          label: _singleLabel(spec),
          customized: customized,
          onTap: () => _captureSingle(spec),
        ),
    ];
    final resetButton = CuIconButton.compact(
      icon: CuIcons.history,
      enabled: customized,
      hint: customized ? AppLocalizations.of(context).keybindResetSingleHint : null,
      onTap: customized ? () => _reset(spec) : null,
    );
    final title = Text(
      spec.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: textTheme.bodyMedium?.copyWith(color: colors.itemPrimary),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // 单键约 88 宽、轴键两个约 184 宽，再加恢复按钮与标题最小宽
        final chipsWidth = spec.axis ? 184.0 : 88.0;
        final needed =
            chipsWidth + AppSpacing.related * 2 + AppControlHeight.compact;
        final stacked = constraints.maxWidth < needed + 96;
        if (stacked) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.tight),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.tight,
              children: [
                title,
                Wrap(
                  spacing: AppSpacing.related,
                  runSpacing: AppSpacing.tight,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [...chips, resetButton],
                ),
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.tight),
          child: Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(child: title),
              ...chips,
              resetButton,
            ],
          ),
        );
      },
    );
  }

  /// 键位短按钮：自定义过的用主题色描边，未自定义用常规描边
  Widget _buildKeyChip({
    required String label,
    required bool customized,
    required VoidCallback onTap,
  }) {
    final colors = AppColors.of(context);
    return Container(
      decoration: BoxDecoration(
        borderRadius: AppRadius.controlShape,
        border: Border.all(
          color: customized ? colors.interactive : colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: CuPressable(
        onTap: onTap,
        borderRadius: AppRadius.controlShape,
        backgroundColor: colors.highBackgroundOnCard,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.group,
          vertical: AppSpacing.tight + AppSpacing.inline,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 64),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: customized ? colors.interactive : colors.itemPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
