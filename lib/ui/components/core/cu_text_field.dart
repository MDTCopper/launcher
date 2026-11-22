import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/text_context_menu.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 内核输入框：单行 / 多行、标签、错误态、前后缀、口令显隐
///
/// 与 `CuButton` / `CuSelect` 同一套控件令牌：高度 [standardHeight]、圆角 `TemplateRadius.control`、
/// 常态 1px 控件描边、聚焦 2px 强调色描边、错误态换危险色、禁用态描边与文字一起降透明度
///
/// 悬停只在底色上叠一层 120ms 的淡入淡出，不做颜色插值与缩放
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
    this.prefix,
    this.suffix,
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

  /// 前缀 / 后缀控件：图标、单位、清除按钮
  final Widget? prefix;
  final Widget? suffix;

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
    with SingleTickerProviderStateMixin {
  late TextEditingController _controller;
  late FocusNode _focusNode;
  bool _ownsController = false;
  bool _ownsFocusNode = false;

  late final AnimationController _hover = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 120),
  );

  bool _hovered = false;
  bool _focused = false;
  bool _revealed = false;

  bool get _multiline => widget.maxLines > 1;

  double get _fieldHeight => widget.height ?? CuTextField.standardHeight;

  @override
  void initState() {
    super.initState();
    _attach(widget);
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
    if (oldWidget.maxLength != widget.maxLength) setState(() {});
  }

  @override
  void dispose() {
    _detach();
    _hover.dispose();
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

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final radius = BorderRadius.circular(TemplateRadius.control);

    final activeBorder = _focused || widget.error != null;
    final borderColor = !widget.enabled
        ? skin.controlBorderDisabled
        : widget.error != null
        ? skin.danger
        : _focused
        ? skin.accent
        : skin.controlBorder;
    final borderWidth = activeBorder
        ? AppBorderWidth.emphasis
        : AppBorderWidth.hairline;

    // 聚焦面用强调色的软底；禁用与常态都落在凹槽面上，靠描边与文字区分
    final fillColor = !widget.enabled
        ? skin.sunken
        : _focused
        ? skin.accentTint
        : skin.sunken;

    final field = MouseRegion(
      cursor: widget.enabled
          ? SystemMouseCursors.text
          : SystemMouseCursors.basic,
      onEnter: widget.enabled ? (_) => _setHovered(true) : null,
      onExit: widget.enabled ? (_) => _setHovered(false) : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: _fieldHeight),
        child: SizedBox(
          height: _multiline ? null : _fieldHeight,
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: fillColor,
                    borderRadius: radius,
                  ),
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
              _buildTextField(skin),
              // 描边画在最上层：宽度在 1 / 2 之间切换也不挤动文字
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      border: Border.all(
                        color: borderColor,
                        width: borderWidth,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final label = widget.label;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TemplateSpace.xs,
      children: [
        if (label != null)
          Text(
            label,
            style: TemplateType.caption.copyWith(
              color: widget.enabled ? skin.textTertiary : skin.textDisabled,
            ),
          ),
        field,
        if (widget.error != null || widget.maxLength != null)
          _buildFootNote(skin),
      ],
    );
  }

  Widget _buildTextField(TemplateSkin skin) {
    final hasError = widget.error != null;
    return TextField(
      controller: _controller,
      focusNode: _focusNode,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      autofocus: widget.autofocus,
      obscureText: widget.obscure && !_revealed,
      maxLines: widget.maxLines,
      maxLength: widget.maxLength,
      keyboardType: widget.keyboardType,
      inputFormatters: widget.inputFormatters,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      cursorColor: skin.accent,
      cursorHeight: 18,
      style: (widget.textStyle ?? TemplateType.item).copyWith(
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
        contentPadding: EdgeInsets.symmetric(
          horizontal: TemplateSpace.md,
          vertical: _multiline ? TemplateSpace.sm : 9,
        ),
        prefixIcon: widget.prefix,
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        suffixIcon: _buildSuffix(skin),
        suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
      ),
    );
  }

  /// 口令态右侧的显隐按钮；给了后缀就与后缀并排
  Widget? _buildSuffix(TemplateSkin skin) {
    final suffix = widget.suffix;
    if (!widget.obscure) return suffix;
    final revealButton = IconButton(
      onPressed: widget.enabled
          ? () => setState(() => _revealed = !_revealed)
          : null,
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
