import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/dropdown_layer.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 下拉选项
class CuSelectOption<T> {
  const CuSelectOption({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

/// 内核下拉选择：复用项目既有的 [DropdownLayer]（展开面板、选中态、外点关闭、
/// 上下键 + Enter 都在它那），这里只把 [CuSelectOption] 映射成 [DropdownOption]
///
/// 头部与输入框、按钮同一档：高度 [kCuControlHeight]、圆角 `TemplateRadius.controlOuter`、
/// 1px 控件描边，展开时换 2px 强调色描边 + 强调色软底；不用官方 MenuAnchor
class CuSelect<T> extends StatelessWidget {
  const CuSelect({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.hint = '请选择',
    this.enabled = true,
    this.expanded = false,
    this.width,
    this.consumeTapOutside = false,
  });

  final List<CuSelectOption<T>> options;
  final T? value;
  final ValueChanged<T> onChanged;
  final String hint;
  final bool enabled;

  /// 撑满可用宽度
  final bool expanded;

  /// 自定义宽度；为空时按 [expanded] 决定（撑满或 240）
  final double? width;

  /// 菜单展开时是否吞掉外部点击（不传给下层页面）；默认 false 透传
  final bool consumeTapOutside;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);

    Widget select = DropdownLayer<T>(
      initialValue: value,
      hintText: hint,
      options: [
        for (final option in options)
          DropdownOption(
            value: option.value,
            label: option.label,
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
      menuHeight: (options.length * 40.0).clamp(80.0, 280.0),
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
