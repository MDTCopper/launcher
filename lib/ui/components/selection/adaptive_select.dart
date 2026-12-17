import 'dart:math' as math;

import 'package:copper_launcher/ui/components/core/cu_segment.dart';
import 'package:copper_launcher/ui/components/core/cu_select.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:flutter/material.dart';

/// 自适应单选控件：在 [CuSegment]（分段）与 [CuSelect]（下拉框）之间自动切换
///
/// 切换规则（满足任一条件即使用 [CuSelect] 下拉框）：
/// 1. 可选项超过 [maxSegmentOptions]（默认 4）时，优先使用下拉框；
/// 2. 当前可用宽度不足以让 [CuSegment] 完整放满所有分段（任一选项文字将被截断）时，
///    自动退回下拉框；
/// 3. 选项为空或当前 [value] 未命中任何选项时，走下拉框以显示占位提示 [hint]。
class AdaptiveSelect<T> extends StatelessWidget {
  const AdaptiveSelect({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.maxSegmentOptions = defaultMaxSegmentOptions,
    this.hint,
    this.enabled = true,
    this.expanded = true,
    this.width,
    this.consumeTapOutside = false,
    this.headSubtitle,
    this.headHint,
    this.headTrailing,
  }) : assert(maxSegmentOptions >= 1, 'maxSegmentOptions 必须 >= 1');

  /// 分段模式允许的最大选项数：超过此数量（> 4）时优先使用下拉框
  static const int defaultMaxSegmentOptions = 4;

  /// 与 [CuSegment] 内 _SegmentSlot 保持一致的图标尺寸、描边与安全余量
  static const double _slotIconSize = 15.0;
  static const double _outerBorderTotal = 2.0;
  static const double _slotWidthSafetyMargin = 2.0;

  final List<CuSelectOption<T>> options;
  final T? value;
  final ValueChanged<T> onChanged;

  /// 允许以分段展示的最大选项数；超过该值时优先使用下拉框
  final int maxSegmentOptions;

  /// 下拉框模式下的占位提示
  final String? hint;
  final bool enabled;

  /// 下拉框模式下是否撑满父级可用宽度（默认 true，与分段占位保持一致）
  final bool expanded;

  /// 自定义宽度；为空时跟随父级约束（无界约束下分段取自身最小宽，下拉框取默认宽）
  final double? width;

  /// 下拉框展开时是否吞掉外部点击
  final bool consumeTapOutside;

  /// 下拉框头部第二行文字
  final String? headSubtitle;

  /// 下拉框头部悬停提示
  final String? headHint;

  /// 下拉框头部尾部小部件
  final Widget? headTrailing;

  /// 计算 [CuSegment] 在不截断任意选项文案前提下所需的最小外框宽度
  ///
  /// [CuSegment] 所有分格等宽，因此最小总宽由「最宽一格所需宽度 × 格数 + 格间距 + 外衬与描边」决定；
  /// 文案宽度按 [CuSegment] 内 `CuStableText` 的最宽字重（`FontWeight.w600`）测量。
  static double measureSegmentMinWidth<T>({
    required BuildContext context,
    required List<CuSelectOption<T>> options,
  }) {
    if (options.isEmpty) return 0;

    final count = options.length;
    final compactHorizontal = count >= 4;
    final textDirection = Directionality.of(context);
    final textScaler = MediaQuery.textScalerOf(context);
    final measureStyle = DefaultTextStyle.of(
      context,
    ).style.merge(TemplateType.item).copyWith(fontWeight: FontWeight.w600);

    var maxSlotWidth = 0.0;
    for (final option in options) {
      final hasIcon = option.icon != null;
      final horizontalPadding = !hasIcon && !compactHorizontal
          ? TemplateSpace.md
          : TemplateSpace.sm;
      final painter = TextPainter(
        text: TextSpan(text: option.label, style: measureStyle),
        textDirection: textDirection,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      final textWidth = painter.width;
      painter.dispose();

      final iconExtra = hasIcon ? _slotIconSize + TemplateSpace.xs : 0.0;
      final slotWidth =
          horizontalPadding * 2 +
          iconExtra +
          textWidth +
          _slotWidthSafetyMargin;
      if (slotWidth > maxSlotWidth) {
        maxSlotWidth = slotWidth;
      }
    }

    final gaps = TemplateSpace.xs * (count - 1);
    final outerChrome = TemplateSpace.xs * 2 + _outerBorderTotal;
    return maxSlotWidth * count + gaps + outerChrome;
  }

  /// 判断当前条件是否应使用下拉框
  static bool shouldUseDropdown<T>({
    required BuildContext context,
    required List<CuSelectOption<T>> options,
    required double availableWidth,
    int maxSegmentOptions = defaultMaxSegmentOptions,
    T? value,
  }) {
    if (options.isEmpty || options.length > maxSegmentOptions) {
      return true;
    }
    if (value != null && !options.any((option) => option.value == value)) {
      return true;
    }
    if (!availableWidth.isFinite) {
      return false;
    }
    final minSegmentWidth = measureSegmentMinWidth(
      context: context,
      options: options,
    );
    return availableWidth < minSegmentWidth;
  }

  @override
  Widget build(BuildContext context) {
    final selectedIndex = value == null
        ? -1
        : options.indexWhere((option) => option.value == value);

    return LayoutBuilder(
      builder: (context, constraints) {
        final boundedWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : double.infinity;
        final effectiveWidth = width != null
            ? (boundedWidth.isFinite
                  ? math.min(width!, boundedWidth)
                  : width!)
            : boundedWidth;

        final exceedMaxOptions =
            options.isEmpty || options.length > maxSegmentOptions;
        final missingSelection = selectedIndex < 0;
        final minSegmentWidth = exceedMaxOptions || missingSelection
            ? 0.0
            : measureSegmentMinWidth(context: context, options: options);
        final notEnoughSpace =
            effectiveWidth.isFinite && effectiveWidth < minSegmentWidth;

        final useDropdown =
            exceedMaxOptions || missingSelection || notEnoughSpace;

        if (useDropdown) {
          final selectWidth = effectiveWidth.isFinite
              ? (width != null ? effectiveWidth : null)
              : width;
          return CuSelect<T>(
            options: options,
            value: value,
            onChanged: onChanged,
            hint: hint,
            enabled: enabled,
            expanded: selectWidth == null && expanded && effectiveWidth.isFinite,
            width: selectWidth,
            consumeTapOutside: consumeTapOutside,
            headSubtitle: headSubtitle,
            headHint: headHint,
            headTrailing: headTrailing,
          );
        }

        final hasAnyIcon = options.any((option) => option.icon != null);
        final segment = CuSegment(
          options: [for (final option in options) option.label],
          icons: hasAnyIcon
              ? [for (final option in options) option.icon]
              : null,
          value: selectedIndex,
          enabled: enabled,
          onChanged: (index) => onChanged(options[index].value),
        );

        if (width != null) {
          return SizedBox(width: effectiveWidth, child: segment);
        }
        if (!effectiveWidth.isFinite) {
          return SizedBox(width: minSegmentWidth, child: segment);
        }
        return segment;
      },
    );
  }
}
