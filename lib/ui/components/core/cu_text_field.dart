import 'dart:math' as math;

import 'package:copper_launcher/ui/components/core/cu_optical_center.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/text_context_menu.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 内核输入框：单行 / 多行、标签、错误态、前后缀、口令显隐
///
/// 与 `CuButton` / `CuSelect` 同一套控件令牌：高度 [standardHeight]、圆角 `TemplateRadius.controlOuter`、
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
  });

  /// 标准控件高度，与 `CuButton` 同档
  static const double standardHeight = kCuControlHeight;

  /// 覆盖控件高度；默认 [standardHeight]，外层给了固定高度时按外层撑满
  final double? height;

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

  bool _hovered = false;
  bool _focused = false;
  bool _revealed = false;

  /// 汉字字形视觉重心的光学补偿（向上偏移，见 [CuOpticalCenter]）
  double _opticalShift = 0;

  /// 光学量用的实际绘制样式（字族来自主题 bodyLarge，与 TextField 内部合并口径一致）
  TextStyle? _opticalStyle;
  TextScaler _opticalScaler = TextScaler.noScaling;

  bool get _multiline => widget.maxLines > 1;

  double get _fieldHeight => widget.height ?? CuTextField.standardHeight;

  TextStyle get _textStyle => widget.textStyle ?? TemplateType.item;

  TextStyle _resolveOpticalStyle(BuildContext context) {
    final base = Theme.of(context).textTheme.bodyLarge;
    return base == null ? _textStyle : base.merge(_textStyle);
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
    _opticalShift = CuOpticalCenter.instance.shiftFor(
      _opticalStyle!,
      _opticalScaler,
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
      _hovered = false;
      _hover.stop();
      _hover.value = 0;
    }
    if (oldWidget.error != widget.error ||
        oldWidget.enabled != widget.enabled) {
      _restartStateTransition();
    }
    if (oldWidget.maxLength != widget.maxLength) setState(() {});
    if (oldWidget.textStyle != widget.textStyle) {
      _opticalStyle = _resolveOpticalStyle(context);
      _opticalShift = CuOpticalCenter.instance.shiftFor(
        _opticalStyle!,
        _opticalScaler,
      );
    }
  }

  void _handleOpticalChange() {
    if (!mounted) return;
    final shift = CuOpticalCenter.instance.shiftFor(
      _opticalStyle ?? _textStyle,
      _opticalScaler,
    );
    if ((shift - _opticalShift).abs() > 0.001) {
      setState(() => _opticalShift = shift);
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

  void _setHovered(bool value) {
    if (!widget.enabled || _hovered == value) return;
    setState(() => _hovered = value);
    if (value) {
      _hover.forward();
    } else {
      _hover.reverse();
    }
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
    final skin = cuSkinOf(context);
    final label = widget.label;
    final hasFootNote = widget.error != null || widget.maxLength != null;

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
          spacing: TemplateSpace.xs,
          children: [
            if (label != null)
              Text(
                label,
                style: TemplateType.caption.copyWith(
                  color: widget.enabled
                      ? skin.textTertiary
                      : skin.textDisabled,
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
            if (hasFootNote) _buildFootNote(skin),
          ],
        );
      },
    );
  }

  /// 底 / 悬停叠层 / 内容 / 描边四层；只有底与描边两层随状态过渡重建
  Widget _buildFieldBox(TemplateSkin skin, double? fieldHeight) {
    final radius = BorderRadius.circular(TemplateRadius.controlOuter);

    return Stack(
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
        _buildContent(skin, fieldHeight),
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

  Widget _buildContent(TemplateSkin skin, double? fieldHeight) {
    final prefix = widget.prefix;
    final suffix = _buildSuffix(skin);
    return Row(
      crossAxisAlignment: fieldHeight == null
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.stretch,
      children: [
        if (prefix != null)
          _buildAffixSlot(
            prefix,
            onTap: widget.onPrefixTap,
            alignTop: fieldHeight == null,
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
          _buildAffixSlot(
            suffix,
            onTap: widget.onSuffixTap,
            alignTop: fieldHeight == null,
          ),
      ],
    );
  }

  /// 前后缀槽：放在 TextField 外面，点击不经过输入框的手势，不会抢焦点
  Widget _buildAffixSlot(
    Widget child, {
    required VoidCallback? onTap,
    required bool alignTop,
  }) {
    final decorated = onTap == null
        ? child
        : CuPressable(
            onTap: widget.enabled ? onTap : null,
            enabled: widget.enabled,
            borderRadius: BorderRadius.circular(TemplateRadius.control),
            padding: const EdgeInsets.all(TemplateSpace.xs),
            child: child,
          );
    return alignTop
        ? Padding(
            padding: const EdgeInsets.only(top: TemplateSpace.sm),
            child: decorated,
          )
        : Center(child: decorated);
  }

  Widget _buildTextField(
    TemplateSkin skin, {
    required double? fieldHeight,
    required bool hasPrefix,
    required bool hasSuffix,
  }) {
    final hasError = widget.error != null;
    final textStyle = widget.textStyle ?? TemplateType.item;
    final horizontal = TemplateSpace.md;
    final vertical = fieldHeight == null
        ? TemplateSpace.sm
        : math.max(
            0.0,
            (fieldHeight - _lineHeightOf(context, textStyle)) / 2,
          );
    // 行盒居中之后汉字墨迹重心仍比行盒中心低 ~1px：上下内衬各错开光学补偿量的一半，
    // 让「汉字字形视觉重心」落在盒中心（总内衬不变，框高与前后缀居中都不动）
    final opticalTop = math.max(0.0, vertical - _opticalShift);
    final opticalBottom = 2 * vertical - opticalTop;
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
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        hintText: widget.hint.isEmpty ? null : widget.hint,
        hintStyle: TemplateType.item.copyWith(
          color: hasError
              ? skin.dangerText
              : widget.enabled
              ? skin.textTertiary
              : skin.textDisabled,
        ),
        // 字数由本组件画，关掉 Material 那套计数器
        counterText: '',
        contentPadding: EdgeInsets.only(
          left: hasPrefix ? TemplateSpace.xs : horizontal,
          right: hasSuffix ? TemplateSpace.xs : horizontal,
          top: opticalTop,
          bottom: opticalBottom,
        ),
      ),
    );
  }

  /// 文本行高：直接问字体（带字族 / 字重 / 缩放），不靠「字号 × 系数」估
  ///
  /// 不同字族的 ascent / descent 不一样，按系数估出来的行高在换字体后会差 1~2px，
  /// 内衬跟着算错就会「文字偏高 / 偏低」
  double _lineHeightOf(BuildContext context, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: '中', style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final height = painter.preferredLineHeight;
    painter.dispose();
    return height;
  }

  Color _targetBorder(TemplateSkin skin) => !widget.enabled
      ? skin.controlBorderDisabled
      : widget.error != null
      ? skin.danger
      : _focused
      ? skin.accent
      : skin.controlBorder;

  Color _targetFill(TemplateSkin skin) => !widget.enabled
      ? skin.sunken
      : _focused
      ? skin.accentTint
      : skin.sunken;

  double _targetBorderWidth() =>
      widget.error != null || _focused
      ? AppBorderWidth.emphasis
      : AppBorderWidth.hairline;

  Color _animatedBorder(TemplateSkin skin) {
    final target = _targetBorder(skin);
    if (!_state.isAnimating) return target;
    final t = _stateCurve.transform(_state.value);
    return Color.lerp(_fromBorder ?? target, target, t) ?? target;
  }

  Color _animatedFill(TemplateSkin skin) {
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
  Widget? _buildSuffix(TemplateSkin skin) {
    final suffix = widget.suffix;
    if (!widget.obscure) return suffix;
    final revealButton = IconButton(
      onPressed: widget.enabled
          ? () => setState(() => _revealed = !_revealed)
          : null,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      icon: Icon(
        _revealed ? Icons.visibility_off : Icons.visibility,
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

  Widget _buildFootNote(TemplateSkin skin) {
    final error = widget.error;
    return Row(
      spacing: TemplateSpace.xs,
      children: [
        Expanded(
          child: error == null
              ? const SizedBox.shrink()
              : Text(
                  error,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TemplateType.caption.copyWith(color: skin.dangerText),
                ),
        ),
        if (widget.maxLength != null)
          Text(
            '${_controller.text.characters.length} / ${widget.maxLength}',
            style: TemplateType.micro.copyWith(color: skin.textTertiary),
          ),
      ],
    );
  }
}
