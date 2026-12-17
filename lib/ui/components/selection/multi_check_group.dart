import 'package:copper_launcher/ui/components/core/cu_checkbox.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:flutter/material.dart';

/// [MultiCheckGroup] 的单个可选项
class MultiCheckOption<T> {
  const MultiCheckOption({
    required this.value,
    required this.label,
    this.icon,
    this.hint,
    this.enabled = true,
  });

  final T value;
  final String label;
  final IconData? icon;
  final String? hint;
  final bool enabled;
}

/// 组合式多选胶囊组（归属 selection 组合层，复用核心 [CuCheckbox]）
///
/// 采用克隆版本弹窗验证过的胶囊按钮多选样式：未选为沉底面，选中为实心主题色 +
/// 左侧勾选图标，自动换行排布并维护集合切换语义。
class MultiCheckGroup<T> extends StatelessWidget {
  const MultiCheckGroup({
    super.key,
    required this.options,
    required this.selectedValues,
    this.onChanged,
    this.size = CuCheckboxSize.standard,
    this.spacing = TemplateSpace.sm,
    this.runSpacing = TemplateSpace.sm,
    this.enabled = true,
  });

  final List<MultiCheckOption<T>> options;
  final Set<T> selectedValues;
  final ValueChanged<Set<T>>? onChanged;
  final CuCheckboxSize size;
  final double spacing;
  final double runSpacing;
  final bool enabled;

  void _toggle(T value, bool nextSelected) {
    final callback = onChanged;
    if (!enabled || callback == null) return;
    final next = <T>{...selectedValues};
    if (nextSelected) {
      next.add(value);
    } else {
      next.remove(value);
    }
    callback(next);
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: spacing,
      runSpacing: runSpacing,
      children: [
        for (final option in options)
          CuCheckbox(
            value: selectedValues.contains(option.value),
            label: option.label,
            icon: option.icon,
            hint: option.hint,
            size: size,
            enabled: enabled && option.enabled,
            onChanged: enabled && option.enabled && onChanged != null
                ? (next) => _toggle(option.value, next)
                : null,
          ),
      ],
    );
  }
}
