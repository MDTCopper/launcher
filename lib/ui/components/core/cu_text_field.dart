import 'dart:math' as math;

import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_optical_center.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/text_context_menu.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// 内核输入框：单行 / 多行、标签、错误态、前后缀、口令显隐
///
/// 与 `CuButton` / `CuSelect` 同一套控件令牌：高度 [standardHeight]、圆角 `CuRadius.controlOuter`、
/// 常态 1px 控件描边、聚焦 2px 强调色描边、错误态换危险色、禁用态描边与文字一起降透明度
///
/// 单行被外层撑高时（例如工具栏把搜索框拉到 44 / 48），正文与 hint 始终在一个行高里垂直居中，
/// 前后缀控件也按整框高度居中；圆角不参与任何动画
///
/// 悬停 / 聚焦 / 错误三种状态各有过渡：悬停是 120ms 的底色叠层，描边色与聚焦底是 140ms 的颜色插值
class CuTextField extends StatefulWidget {
  const CuTextField({
    super.key,
    this.controller,
    this.label,
    this.hint = '',
    this.error,
    this.enabled = true,
    this.obscure = false,
    this.maxLines = 1,
    this.minLines,
    this.prefix,
    this.suffix,
    this.onPrefixTap,
    this.onSuffixTap,
    this.onTap,
    this.maxLength,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.focusNode,
    this.keyboardType,
    this.inputFormatters,
    this.readOnly = false,
    this.textStyle,
    this.contextMenuBuilder,
    this.height,
    this.skin,
    this.showFootNote = true,
  });

  /// 标准控件高度，与 `CuButton` 同档
  static const double standardHeight = kCuControlHeight;

  /// 覆盖控件高度；默认 [standardHeight]，外层给了固定高度时按外层撑满
  final double? height;

  /// 设计层可传入自己的皮肤：不传时走当前主题的 Cu 皮肤
  ///
  /// 设计层（`TemplateTextField`）与内核共用同一套几何 / 光学居中，
  /// 只把颜色换成设计稿里的那份皮肤，观感才不会再分成两套
  final CuSkin? skin;

  /// 是否在输入框下方渲染错误提示与字数脚注（辅助输入条等外部自行展示提示语时可关闭）
  final bool showFootNote;

  /// 输入框元信息（label / hint / error / maxLength）变更信号，供辅助输入条实时同步提示语
  static final ValueNotifier<int> metadataRevision = ValueNotifier<int>(0);

  final TextEditingController? controller;

  /// 输入框上方的说明文字（可选）
  final String? label;

  final String hint;
  final String? error;
  final bool enabled;

  /// 口令态：右侧自动加显隐按钮
  final bool obscure;

  final int maxLines;

  /// 多行时的最小行数；给了它高度按行数自适应，不再被单行定高限制
  final int? minLines;

  /// 前缀 / 后缀控件：图标、单位、清除按钮
  final Widget? prefix;
  final Widget? suffix;

  /// 前后缀的点击回调；给了就套一层按压反馈，且点击不会把焦点抢进输入框
  final VoidCallback? onPrefixTap;
  final VoidCallback? onSuffixTap;

  /// 输入区域的点击回调（获得焦点外的额外动作由调用方决定）
  final VoidCallback? onTap;

  /// 字数上限：给了就在右下角显示 `n / max`
  final int? maxLength;

  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final FocusNode? focusNode;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final bool readOnly;
  final TextStyle? textStyle;

  /// 右键 / 长按菜单；默认走铜样式文本菜单
  ///
  /// 要退回框架默认那份就传
  /// `(context, state) => AdaptiveTextSelectionToolbar.editableText(editableTextState: state)`
  final EditableTextContextMenuBuilder? contextMenuBuilder;

  /// 行高缓存当前条目数（测试用：确认 `_lineHeightOf` 命中缓存）
  @visibleForTesting
  static int get lineHeightCacheEntryCount => _lineHeightCache.length;

  /// 行高缓存：每次 build 都现 layout 一次 TextPainter 太浪费，按样式 + 缩放缓存
  static final Map<String, double> _lineHeightCache = <String, double>{};

  @override
  State<CuTextField> createState() => _CuTextFieldState();
}

class _CuTextFieldState extends State<CuTextField>
    with TickerProviderStateMixin {
  /// 状态色过渡时长：描边色、聚焦底、错误色
  static const Duration _stateDuration = Duration(milliseconds: 140);
  static const Curve _stateCurve = Curves.easeOut;

  late TextEditingController _controller;
  late FocusNode _focusNode;
  bool _ownsController = false;
  bool _ownsFocusNode = false;

  /// 整框（输入区 + 前后缀内衬）的外层 RenderBox：用于区分「点框内空白/图标」和「点框外」
  final GlobalKey _boxKey = GlobalKey();

  late final AnimationController _hover = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 120),
  );

  late final AnimationController _state = AnimationController(
    vsync: this,
    duration: _stateDuration,
  );

  /// 状态过渡的起点与上一帧实际画出的颜色（换主题 / 连续切状态时接着走）
  Color? _fromBorder;
  Color? _fromFill;
  double? _fromBorderWidth;
  Color? _lastBorder;
  Color? _lastFill;
  double? _lastBorderWidth;

  bool _rawHovered = false;
  bool _hovered = false;
  bool _focused = false;
  bool _revealed = false;
  int _descendantHoverCount = 0;

  late final CuPressableHoverController _hoverController =
      CuPressableHoverController(_onDescendantHoverDelta);

  /// 光学行高乘数（见 [CuOpticalCenter]）：null = 还没量出来，先用设计行高
  double? _opticalFactor;

  /// 光学量用的实际绘制样式（字族来自主题 bodyLarge，与 TextField 内部合并口径一致）
  TextStyle? _opticalStyle;
  TextScaler _opticalScaler = TextScaler.noScaling;
  Locale? _opticalLocale;

  Locale? _resolveAppLocale(BuildContext context) {
    final localizations = context.maybeL10n;
    return localizations == null ? null : Locale(localizations.localeName);
  }

  bool get _multiline => widget.maxLines > 1;

  double get _fieldHeight => widget.height ?? CuTextField.standardHeight;

  TextStyle get _textStyle => widget.textStyle ?? CuType.item;

  TextStyle _resolveOpticalStyle(BuildContext context) {
    final base = Theme.of(context).textTheme.bodyLarge;
    return base == null ? _textStyle : base.merge(_textStyle);
  }

  /// 实际绘制的文字样式：量出光学行高后按乘数收行高，让汉字墨迹在行盒里居中
  ///
  /// 行距分布必须同时切成 proportional：主题默认的 even 会把额外行距上下平分，
  /// 那样 ink 相对行盒中心是个常量，改行高修不动
  TextStyle get _renderedTextStyle {
    final factor = _opticalFactor;
    if (factor == null) return _textStyle;
    return _textStyle.copyWith(
      height: factor,
      leadingDistribution: TextLeadingDistribution.proportional,
    );
  }

  @override
  void initState() {
    super.initState();
    _attach(widget);
    CuOpticalCenter.instance.addListener(_handleOpticalChange);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _opticalStyle = _resolveOpticalStyle(context);
    _opticalScaler = MediaQuery.textScalerOf(context);
    _opticalLocale = _resolveAppLocale(context);
    _opticalFactor = CuOpticalCenter.instance.heightFactor(
      _opticalStyle!,
      _opticalScaler,
      locale: _opticalLocale,
    );
    _logEnvironmentOnce(context);
  }

  /// 自检用：debug 下在控制台打一行运行环境（用户可据此确认 DPR / 缩放 / 密度）
  static bool _envLogged = false;

  static void _logEnvironmentOnce(BuildContext context) {
    if (!kDebugMode || _envLogged) return;
    _envLogged = true;
    final media = MediaQuery.of(context);
    final density = Theme.of(context).visualDensity;
    debugPrint(
      '[CuInput] dpr=${media.devicePixelRatio} '
      'textScaler=${media.textScaler.scale(1.0).toStringAsFixed(2)} '
      'visualDensity=(${density.horizontal}, ${density.vertical}) '
      '（内核内衬已显式按 VisualDensity.standard 排，桌面 compact 不再顶偏）',
    );
  }

  @override
  void didUpdateWidget(covariant CuTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode ||
        oldWidget.controller != widget.controller) {
      _detach();
      _attach(widget);
    }
    if (!widget.enabled) {
      _rawHovered = false;
      _hovered = false;
      _hover.stop();
      _hover.value = 0;
    }
    if (oldWidget.error != widget.error ||
        oldWidget.enabled != widget.enabled) {
      _restartStateTransition();
    }
    if (widget.showFootNote &&
        (oldWidget.label != widget.label ||
            oldWidget.hint != widget.hint ||
            oldWidget.error != widget.error ||
            oldWidget.maxLength != widget.maxLength)) {
      CuTextField.metadataRevision.value++;
    }
    if (oldWidget.maxLength != widget.maxLength) setState(() {});
    if (oldWidget.textStyle != widget.textStyle) {
      _opticalStyle = _resolveOpticalStyle(context);
      _opticalFactor = CuOpticalCenter.instance.heightFactor(
        _opticalStyle!,
        _opticalScaler,
        locale: _opticalLocale,
      );
    }
  }

  void _handleOpticalChange() {
    if (!mounted) return;
    final factor = CuOpticalCenter.instance.heightFactor(
      _opticalStyle ?? _textStyle,
      _opticalScaler,
      locale: _opticalLocale,
    );
    if (factor != _opticalFactor) {
      setState(() => _opticalFactor = factor);
    }
  }

  @override
  void dispose() {
    CuOpticalCenter.instance.removeListener(_handleOpticalChange);
    _detach();
    _hover.dispose();
    _state.dispose();
    super.dispose();
  }

  void _attach(CuTextField widget) {
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? TextEditingController();
    _ownsFocusNode = widget.focusNode == null;
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_handleFocusChanged);
    _controller.addListener(_handleTextChanged);
  }

  void _detach() {
    _focusNode.removeListener(_handleFocusChanged);
    _controller.removeListener(_handleTextChanged);
    if (_ownsFocusNode) _focusNode.dispose();
    if (_ownsController) _controller.dispose();
  }

  void _handleFocusChanged() {
    if (_focused == _focusNode.hasFocus) return;
    _restartStateTransition();
    setState(() => _focused = _focusNode.hasFocus);
  }

  void _handleTextChanged() {
    if (widget.maxLength == null) return;
    setState(() {});
  }

  void _onDescendantHoverDelta(int delta) {
    _descendantHoverCount = (_descendantHoverCount + delta).clamp(0, 9999);
    if (!mounted) return;
    _syncEffectiveHover();
  }

  void _syncEffectiveHover() {
    final next = _rawHovered && _descendantHoverCount == 0 && widget.enabled;
    if (_hovered == next) return;
    _hovered = next;
    if (next) {
      _hover.forward();
    } else {
      _hover.reverse();
    }
  }

  void _setHovered(bool value) {
    if (_rawHovered == value) return;
    _rawHovered = value;
    _syncEffectiveHover();
  }

  /// 从上一次画出的颜色开始，把描边色 / 聚焦底 / 描边宽度过渡到新目标
  void _restartStateTransition() {
    _fromBorder = _lastBorder;
    _fromFill = _lastFill;
    _fromBorderWidth = _lastBorderWidth;
    if (_fromBorder == null && _fromFill == null) return;
    _state.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final skin = widget.skin ?? cuSkinOf(context);
    final label = widget.label;
    final hasFootNote =
        widget.showFootNote &&
        (widget.error != null || widget.maxLength != null);

    return LayoutBuilder(
      builder: (context, constraints) {
        // 外层用固定高度撑高（如工具栏把搜索框拉到 48）时按外层高度走；
        // 有标签 / 脚注时不抢高度，避免内容越界
        final renderedHeight =
            !_multiline &&
                label == null &&
                !hasFootNote &&
                constraints.hasTightHeight
            ? math.max(_fieldHeight, constraints.maxHeight)
            : _fieldHeight;
        final fieldHeight = _multiline ? null : renderedHeight;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (label != null)
              Padding(
                padding: const EdgeInsets.only(bottom: CuSpace.xs),
                child: Text(
                  label,
                  style: CuType.caption.copyWith(
                    color: widget.enabled
                        ? skin.textTertiary
                        : skin.textDisabled,
                  ),
                ),
              ),
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: _fieldHeight),
              child: SizedBox(
                height: fieldHeight,
                child: MouseRegion(
                  cursor: widget.enabled
                      ? SystemMouseCursors.text
                      : SystemMouseCursors.basic,
                  onEnter: widget.enabled ? (_) => _setHovered(true) : null,
                  onExit: widget.enabled ? (_) => _setHovered(false) : null,
                  child: _buildFieldBox(skin, fieldHeight),
                ),
              ),
            ),
            if (widget.showFootNote)
              _buildAnimatedFootNote(skin, visible: hasFootNote),
          ],
        );
      },
    );
  }

  /// 底 / 悬停叠层 / 内容 / 描边四层；只有底与描边两层随状态过渡重建
  Widget _buildFieldBox(CuSkin skin, double? fieldHeight) {
    final radius = BorderRadius.circular(CuRadius.controlOuter);

    return Stack(
      key: _boxKey,
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _state,
            builder: (context, _) {
              final fill = _animatedFill(skin);
              _lastFill = fill;
              return DecoratedBox(
                decoration: BoxDecoration(color: fill, borderRadius: radius),
              );
            },
          ),
        ),
        if (widget.enabled)
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _hover,
              builder: (context, _) {
                final color = skin.hoverOn(skin.sunken);
                final alpha = (color.a * _hover.value).clamp(0.0, 1.0);
                if (alpha <= 0) return const SizedBox.shrink();
                return IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color.withAlpha((alpha * 255).round()),
                      borderRadius: radius,
                    ),
                  ),
                );
              },
            ),
          ),
        CuPressableHoverScope(
          controller: _hoverController,
          child: _buildContent(skin, fieldHeight),
        ),
        // 描边画在最上层：宽度在 1 / 2 之间过渡也不挤动文字
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _state,
              builder: (context, _) {
                final border = _animatedBorder(skin);
                final width = _animatedBorderWidth();
                _lastBorder = border;
                _lastBorderWidth = width;
                return DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(color: border, width: width),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildContent(CuSkin skin, double? fieldHeight) {
    final prefix = widget.prefix;
    final suffix = _buildSuffix(skin);
    return Row(
      crossAxisAlignment: fieldHeight == null
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.stretch,
      children: [
        if (prefix != null)
          Padding(
            padding: const EdgeInsets.only(left: CuSpace.sm),
            child: _buildAffixSlot(
              prefix,
              onTap: widget.onPrefixTap,
              alignTop: fieldHeight == null,
            ),
          ),
        Expanded(
          child: _buildTextField(
            skin,
            fieldHeight: fieldHeight,
            hasPrefix: prefix != null,
            hasSuffix: suffix != null,
          ),
        ),
        if (suffix != null)
          Padding(
            padding: const EdgeInsets.only(right: CuSpace.sm),
            child: _buildAffixSlot(
              suffix,
              onTap: widget.onSuffixTap,
              alignTop: fieldHeight == null,
            ),
          ),
      ],
    );
  }

  /// 前后缀槽：放在 TextField 外面，但不抢输入框焦点
  ///
  /// - 已经自带点击面的子级（[CuPressable] / [CuIconButton]）不再套外层，避免内衬翻倍与状态覆盖；
  /// - 传了显式 [onTap] 时套一层 [CuPressable]（提供独立悬停反馈并向输入框让出外框悬停）；
  /// - 未传 [onTap] 的纯装饰图标仅用 [GestureDetector] 在点击时把焦点送进输入框，不伪造按钮悬停也不抑制外框悬停
  Widget _buildAffixSlot(
    Widget child, {
    required VoidCallback? onTap,
    required bool alignTop,
  }) {
    final canFocus = widget.enabled && !widget.readOnly;
    final Widget decorated;
    if (child is CuPressable || child is CuIconButton) {
      decorated = child;
    } else if (onTap != null) {
      decorated = CuPressable(
        onTap: widget.enabled ? onTap : null,
        enabled: widget.enabled,
        borderRadius: BorderRadius.circular(CuRadius.control),
        padding: const EdgeInsets.all(CuSpace.xs),
        child: child,
      );
    } else {
      decorated = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: canFocus ? () => _focusNode.requestFocus() : null,
        child: Padding(
          padding: const EdgeInsets.all(CuSpace.xs),
          child: child,
        ),
      );
    }
    return alignTop
        ? Padding(
            padding: const EdgeInsets.only(top: CuSpace.sm),
            child: decorated,
          )
        : Center(child: decorated);
  }

  Widget _buildTextField(
    CuSkin skin, {
    required double? fieldHeight,
    required bool hasPrefix,
    required bool hasSuffix,
  }) {
    final hasError = widget.error != null;
    final textStyle = _renderedTextStyle;
    final horizontal = CuSpace.md;
    final vertical = fieldHeight == null
        ? CuSpace.sm
        : math.max(
            0.0,
            (fieldHeight - _lineHeightOf(context, textStyle)) / 2,
          );
    return TextField(
      controller: _controller,
      focusNode: _focusNode,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      autofocus: widget.autofocus,
      obscureText: widget.obscure && !_revealed,
      maxLines: widget.maxLines,
      minLines: widget.minLines,
      maxLength: widget.maxLength,
      keyboardType: widget.keyboardType,
      inputFormatters: widget.inputFormatters,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      onTap: widget.onTap,
      // 点在自身框内（前后缀内衬 / 边框空白）不算框外：不丢焦点；框外仍按桌面习惯失焦
      onTapOutside: (event) {
        final box = _boxKey.currentContext?.findRenderObject();
        if (box is RenderBox && box.attached && box.hasSize) {
          final local = box.globalToLocal(event.position);
          if ((Offset.zero & box.size).contains(local)) return;
        }
        // 框外：与桌面原生 TextField 默认口径一致，只有桌面平台失焦；
        // 移动端不处理，避免把「点下拉菜单条目」也当成失焦（会触发重开）
        final desktop =
            defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.macOS;
        if (desktop) _focusNode.unfocus();
      },
      // 单行时内容在框里垂直居中：不依赖 InputDecorator 的默认对齐
      textAlignVertical: TextAlignVertical.center,
      cursorColor: skin.accent,
      cursorHeight: 18,
      style: textStyle.copyWith(
        color: widget.enabled ? skin.textPrimary : skin.textDisabled,
      ),
      contextMenuBuilder: widget.contextMenuBuilder ?? copperTextContextMenu,
      decoration: InputDecoration(
        isDense: true,
        // Windows / macOS / Linux 的 ThemeData 默认 visualDensity 是 compact，
        // InputDecorator 会把内容整体上提 4px（baseSizeAdjustment.dy = -8，一半落在
        // baseline 上），我们按固定高度 + 对称内衬居中，必须显式关掉这层密度偏移，
        // 否则桌面端所有输入框都比盒中心高约 4px
        visualDensity: VisualDensity.standard,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        hintText: widget.hint.isEmpty ? null : widget.hint,
        hintStyle: CuType.item.copyWith(
          height: _renderedTextStyle.height,
          leadingDistribution: _renderedTextStyle.leadingDistribution,
          color: hasError
              ? skin.dangerText
              : widget.enabled
              ? skin.textTertiary
              : skin.textDisabled,
        ),
        // 字数由本组件画，关掉 Material 那套计数器
        counterText: '',
        contentPadding: EdgeInsets.only(
          left: hasPrefix ? CuSpace.xs : horizontal,
          right: hasSuffix ? CuSpace.xs : horizontal,
          top: vertical,
          bottom: vertical,
        ),
      ),
    );
  }

  /// 文本行高：直接问字体（带字族 / 字重 / 缩放），不靠「字号 × 系数」估
  ///
  /// 不同字族的 ascent / descent 不一样，按系数估出来的行高在换字体后会差 1~2px，
  /// 内衬跟着算错就会「文字偏高 / 偏低」；结果按样式 + 缩放缓存（见 [CuTextField._lineHeightCache]）
  double _lineHeightOf(BuildContext context, TextStyle style) {
    final textScaler = MediaQuery.textScalerOf(context);
    final key =
        '${style.fontFamily}|${style.fontSize}|${style.fontWeight}|'
        '${style.height}|${style.leadingDistribution}|'
        '${textScaler.scale(100).toStringAsFixed(2)}';
    final cache = CuTextField._lineHeightCache;
    final cached = cache[key];
    if (cached != null) return cached;
    final painter = TextPainter(
      text: TextSpan(text: '中', style: style),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout();
    final height = painter.preferredLineHeight;
    painter.dispose();
    if (cache.length > 64) cache.clear();
    cache[key] = height;
    return height;
  }

  Color _targetBorder(CuSkin skin) => !widget.enabled
      ? skin.controlBorderDisabled
      : widget.error != null
      ? skin.danger
      : _focused
      ? skin.accent
      : skin.controlBorder;

  Color _targetFill(CuSkin skin) => !widget.enabled
      ? skin.sunken
      : _focused
      ? skin.accentTint
      : skin.sunken;

  double _targetBorderWidth() =>
      widget.error != null || _focused
      ? AppBorderWidth.emphasis
      : AppBorderWidth.hairline;

  Color _animatedBorder(CuSkin skin) {
    final target = _targetBorder(skin);
    if (!_state.isAnimating) return target;
    final t = _stateCurve.transform(_state.value);
    return Color.lerp(_fromBorder ?? target, target, t) ?? target;
  }

  Color _animatedFill(CuSkin skin) {
    final target = _targetFill(skin);
    if (!_state.isAnimating) return target;
    final t = _stateCurve.transform(_state.value);
    return Color.lerp(_fromFill ?? target, target, t) ?? target;
  }

  double _animatedBorderWidth() {
    final target = _targetBorderWidth();
    if (!_state.isAnimating) return target;
    final t = _stateCurve.transform(_state.value);
    final from = _fromBorderWidth ?? target;
    return from + (target - from) * t;
  }

  /// 口令态右侧的显隐按钮；给了后缀就与后缀并排
  ///
  /// 用 [CuPressable] 而不是 Material 的 IconButton：IconButton 在暗色下默认悬停
  /// 会铺一层 onSurface 灰底（不是项目 hover 语义色），这里走同一套悬停叠层
  Widget? _buildSuffix(CuSkin skin) {
    final suffix = widget.suffix;
    if (!widget.obscure) return suffix;
    final revealButton = CuPressable(
      onTap: widget.enabled
          ? () => setState(() => _revealed = !_revealed)
          : null,
      enabled: widget.enabled,
      borderRadius: BorderRadius.circular(CuRadius.control),
      padding: const EdgeInsets.all(CuSpace.xs),
      child: Icon(
        _revealed ? CuIcons.eyeOff : CuIcons.eye,
        size: 18,
        color: widget.enabled ? skin.textTertiary : skin.textDisabled,
      ),
    );
    if (suffix == null) return revealButton;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [suffix, revealButton],
    );
  }

  Widget _buildAnimatedFootNote(CuSkin skin, {required bool visible}) {
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final duration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return AnimatedSize(
      duration: duration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: visible
          ? Padding(
              padding: const EdgeInsets.only(top: CuSpace.xs),
              child: _buildFootNote(skin, duration: duration),
            )
          : const SizedBox.shrink(),
    );
  }

  Widget _buildFootNote(CuSkin skin, {required Duration duration}) {
    final error = widget.error;
    return Row(
      spacing: CuSpace.xs,
      children: [
        Expanded(
          child: AnimatedSwitcher(
            duration: duration,
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            layoutBuilder: (currentChild, previousChildren) => Stack(
              alignment: Alignment.centerLeft,
              children: [
                ...previousChildren,
                ?currentChild,
              ],
            ),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, -0.18),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: error == null
                ? const SizedBox.shrink(key: ValueKey('cu_tf_err_empty'))
                : Text(
                    error,
                    key: ValueKey('cu_tf_err_$error'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CuType.caption.copyWith(color: skin.dangerText),
                  ),
          ),
        ),
        if (widget.maxLength != null)
          Text(
            '${_controller.text.characters.length} / ${widget.maxLength}',
            style: CuType.micro.copyWith(color: skin.textTertiary),
          ),
      ],
    );
  }
}
