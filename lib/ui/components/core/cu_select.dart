import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/dropdown_layer.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';

/// 下拉选项
class CuSelectOption<T> {
  const CuSelectOption({
    required this.value,
    required this.label,
    this.icon,
    this.labelTrailing,
    this.subtitle,
    this.hint,
  });

  final T value;
  final String label;
  final IconData? icon;

  /// 第一行文字后的尾部小部件（如类型标签）；为 null 时不占位
  final Widget? labelTrailing;

  /// 第二行文字（如路径 / 备注）；为 null 时条目保持单行
  final String? subtitle;

  /// 悬停时展示的完整文字（走项目 HintLayer 口径）；为 null 时不挂提示
  final String? hint;
}

/// 内核下拉选择：复用项目既有的 [DropdownLayer]（展开面板、选中态、外点关闭、
/// 上下键 + Enter 都在它那），这里只把 [CuSelectOption] 映射成 [DropdownOption]
///
/// 头部与输入框、按钮同一档：高度 [kCuControlHeight]、圆角 `TemplateRadius.controlOuter`、
/// 1px 控件描边，展开时换 2px 强调色描边 + 强调色软底；不用官方 MenuAnchor
///
/// 需要两行内容（头部第二行 / 选项第二行）时只多传 [headSubtitle]、[headHint]、
/// [CuSelectOption.subtitle]、[CuSelectOption.hint] 四个可选参数；面板仍是
/// [DropdownLayer] 的标准面板
class CuSelect<T> extends StatelessWidget {
  const CuSelect({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.hint,
    this.enabled = true,
    this.expanded = false,
    this.width,
    this.consumeTapOutside = false,
    this.headSubtitle,
    this.headHint,
    this.headTrailing,
  });

  final List<CuSelectOption<T>> options;
  final T? value;
  final ValueChanged<T> onChanged;
  final String? hint;
  final bool enabled;

  /// 撑满可用宽度
  final bool expanded;

  /// 自定义宽度；为空时按 [expanded] 决定（撑满或 240）
  final double? width;

  /// 菜单展开时是否吞掉外部点击（不传给下层页面）；默认 false 透传
  final bool consumeTapOutside;

  /// 头部第二行文字（如选中项的路径）；为 null 时头部保持单行
  final String? headSubtitle;

  /// 头部悬停时展示的完整文字（走项目 HintLayer 口径）；为 null 时不挂提示
  final String? headHint;

  /// 头部第一行文字后的尾部小部件（如类型标签）；为 null 时默认树不变
  final Widget? headTrailing;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);

    Widget select = DropdownLayer<T>(
      initialValue: value,
      hintText: hint ?? (context.maybeL10n ?? AppL10n.current).commonPleaseSelect,
      headSubtitle: headSubtitle,
      headHint: headHint,
      headTrailing: headTrailing,
      options: [
        for (final option in options)
          DropdownOption(
            value: option.value,
            label: option.label,
            labelTrailing: option.labelTrailing,
            subtitle: option.subtitle,
            hint: option.hint,
            leading: option.icon == null
                ? null
                : Icon(
                    option.icon,
                    size: AppIconSize.inline,
                    color: skin.textSecondary,
                  ),
          ),
      ],
      onSelect: onChanged,
      width: width ?? (expanded ? double.infinity : 240),
      // 单行条目按 40、两行条目按 58 估算总高；不传 subtitle/hint 时
      // 为 options.length * 40、上限 280
      menuHeight: options
          .fold<double>(
            0,
            (sum, option) =>
                sum +
                ((option.subtitle == null && option.hint == null) ? 40.0 : 58.0),
          )
          .clamp(80.0, 280.0),
      consumeTapOutside: consumeTapOutside,
    );

    if (!enabled) {
      // IgnorePointer 只挡指针，键盘 / 焦点遍历仍能把下拉打开：真禁用要连焦点一起排掉
      select = ExcludeFocus(
        child: IgnorePointer(
          child: Semantics(
            enabled: false,
            child: Opacity(opacity: 0.5, child: select),
          ),
        ),
      );
    }
    return select;
  }
}
