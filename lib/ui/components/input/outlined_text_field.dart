import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class OutlinedInputDecoration extends InputDecoration {
  @override
  OutlineInputBorder? get errorBorder =>
      super.errorBorder as OutlineInputBorder?;
  @override
  OutlineInputBorder? get focusedBorder =>
      super.focusedBorder as OutlineInputBorder?;
  @override
  OutlineInputBorder? get focusedErrorBorder =>
      super.focusedErrorBorder as OutlineInputBorder?;
  @override
  OutlineInputBorder? get disabledBorder =>
      super.disabledBorder as OutlineInputBorder?;
  @override
  OutlineInputBorder? get enabledBorder =>
      super.enabledBorder as OutlineInputBorder?;
  @override
  OutlineInputBorder? get border => super.border as OutlineInputBorder?;

  const OutlinedInputDecoration({
    super.icon,
    super.iconColor,
    //super.label,
    //super.labelText,
    super.labelStyle,
    super.floatingLabelStyle,
    //super.error,
    //super.errorText,
    super.errorStyle,
    super.hintText,
    super.hintStyle,
    super.isDense,
    super.contentPadding,
    super.prefixIcon,
    super.prefix,
    super.prefixText,
    super.prefixIconConstraints,
    super.prefixStyle,
    super.prefixIconColor,
    super.suffixIcon,
    super.suffix,
    super.suffixText,
    super.suffixStyle,
    super.suffixIconColor,
    super.suffixIconConstraints,
    super.filled,
    super.fillColor,
    super.focusColor,
    super.hoverColor,
    OutlineInputBorder? focusedBorder,
    OutlineInputBorder? focusedErrorBorder,
    OutlineInputBorder? disabledBorder,
    OutlineInputBorder? enabledBorder,
    OutlineInputBorder? border,
    super.enabled,
    super.constraints,
    super.visualDensity,
  }) : super(
         enabledBorder: enabledBorder,
         focusedErrorBorder: focusedErrorBorder,
         focusedBorder: focusedBorder,
         border: border,
         errorBorder: enabledBorder,
       );
}

/// 旧输入框入口：**薄委托 [CuTextField]**（与 `ReboundButton` → `CuPressable` 同一做法）
///
/// 只保留外围能力：旁置标签与标签列宽、错误 / 字数（由内核画在框下）、
/// 外层 `decoration` 的提示语与前缀 / 后缀映射；边框 / 焦点 / 禁用等观感一律走内核令牌，
/// 避免全项目调用点断裂
class OutlinedTextField extends StatelessWidget {
  const OutlinedTextField({
    super.key,
    this.label,
    this.labelWidth,
    this.labelSpacing,
    this.controller,
    this.textStyle,
    this.inputFormatters,
    this.statesController,
    this.borderAnimationDuration,
    this.errorAnimationDuration,
    this.focusNode,
    this.enable,
    this.error,
    this.decoration,
    this.onEditingComplete,
    this.obscureText = false,
    this.contextMenuBuilder,
  });

  final String? label;
  final double? labelWidth;
  final double? labelSpacing;
  final String? error;
  final TextEditingController? controller;
  final TextStyle? textStyle;
  final OutlinedInputDecoration? decoration;
  final List<TextInputFormatter>? inputFormatters;
  final FocusNode? focusNode;
  final bool? enable;
  final VoidCallback? onEditingComplete;

  /// 口令类输入用它遮住内容；默认按普通文本显示
  final bool obscureText;

  /// 右键 / 长按菜单；默认走铜样式文本菜单（由内核接上）
  ///
  /// 要退回框架默认那份就传
  /// `(context, state) => AdaptiveTextSelectionToolbar.editableText(editableTextState: state)`
  final EditableTextContextMenuBuilder? contextMenuBuilder;

  /// 兼容旧签名而保留：状态与边框过渡已由 [CuTextField] 接管
  final WidgetStatesController? statesController;
  final Duration? borderAnimationDuration;
  final Duration? errorAnimationDuration;

  @override
  Widget build(BuildContext context) {
    final decoration = this.decoration;

    Widget buildField({double? height}) => CuTextField(
      controller: controller,
      focusNode: focusNode,
      height: height,
      hint: decoration?.hintText ?? '',
      prefix: decoration?.prefixIcon ?? decoration?.prefix,
      suffix: decoration?.suffixIcon ?? decoration?.suffix,
      obscure: obscureText,
      enabled: enable ?? true,
      error: error,
      textStyle: textStyle,
      inputFormatters: inputFormatters,
      contextMenuBuilder: contextMenuBuilder,
      onSubmitted: onEditingComplete == null
          ? null
          : (_) => onEditingComplete!(),
    );

    final label = this.label;
    if (label == null) {
      // 旧调用点常用 SizedBox(height: 44) 定高：撑满外层，避免比同排控件矮一截
      return LayoutBuilder(
        builder: (context, constraints) => buildField(
          height: constraints.hasTightHeight ? constraints.maxHeight : null,
        ),
      );
    }

    final labelText = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: textStyle ?? Theme.of(context).textTheme.bodyMedium,
    );
    return Row(
      children: [
        if (labelWidth == null)
          labelText
        else
          SizedBox(width: labelWidth! - 8, child: labelText),
        SizedBox(width: labelSpacing ?? 16),
        Expanded(child: buildField()),
      ],
    );
  }
}
