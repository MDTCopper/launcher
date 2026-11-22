import 'dart:math' as math;

import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/core/cu_stable_text.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 内核分段：单选语义的分段切换
///
/// 外观沿用设计层的「小立体」口径：凹槽底 + 一圈控件描边，选中格是一道上亮下暗的
/// 轻渐变；交互反馈与 [CuPressable] 一致：悬停 120ms、按下 90ms 的两层叠加色，
/// 只变色不缩放；点按有水波且被分段圆角裁住
///
/// 选中格不是瞬切：位置与宽度从旧格补间到新格（200ms / easeOutCubic），
/// 文字颜色与字重挂在同一条补间上，不会先变色后移动
class CuSegment extends StatefulWidget {
  const CuSegment({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.icons,
    this.enabled = true,
  });

  /// 选中高亮块；探针按它读补间中的位置与宽度
  static const Key highlightKey = ValueKey('cuSegmentHighlight');

  final List<String> options;
  final int value;
  final ValueChanged<int> onChanged;

  /// 与 [options] 等长的段内图标（可空）
  final List<IconData>? icons;

  final bool enabled;

  @override
  State<CuSegment> createState() => _CuSegmentState();
}

class _CuSegmentState extends State<CuSegment>
    with SingleTickerProviderStateMixin {
  /// 高亮块移动与文字状态变化共用这一条曲线
  static const Duration _slideDuration = Duration(milliseconds: 200);
  static const Curve _slideCurve = Curves.easeOutCubic;

  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: _slideDuration,
  );

  /// 高亮块当前所在的下标（小数 = 正在两格之间）
  late Animation<double> _position = _restAt(_targetIndex);

  int get _targetIndex => widget.options.isEmpty
      ? 0
      : widget.value.clamp(0, widget.options.length - 1);

  Animation<double> _restAt(int index) =>
      AlwaysStoppedAnimation<double>(index.toDouble());

  @override
  void didUpdateWidget(covariant CuSegment oldWidget) {
    super.didUpdateWidget(oldWidget);
    final indexChanged = oldWidget.value != widget.value;
    final countChanged = oldWidget.options.length != widget.options.length;
    if (!indexChanged && !countChanged) return;
    _slideTo(_targetIndex);
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  /// 从当前所在位置补间到新格；连续点击时从半路接着走，不回跳
  void _slideTo(int index) {
    _position = Tween<double>(
      begin: _position.value,
      end: index.toDouble(),
    ).animate(CurvedAnimation(parent: _slide, curve: _slideCurve));
    _slide.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final colors = AppColors.of(context);
    final options = widget.options;

    return Container(
      padding: const EdgeInsets.all(TemplateSpace.xs),
      decoration: BoxDecoration(
        color: skin.sunken,
        borderRadius: BorderRadius.circular(
          TemplateRadius.control + TemplateSpace.xs,
        ),
        border: Border.all(
          color: widget.enabled
              ? skin.controlBorder
              : skin.controlBorderDisabled,
        ),
      ),
      child: options.isEmpty
          ? const SizedBox.shrink()
          : LayoutBuilder(
              builder: (context, constraints) {
                final slotWidth = math.max(
                  0.0,
                  (constraints.maxWidth -
                          TemplateSpace.xs * (options.length - 1)) /
                      options.length,
                );
                return Stack(
                  children: [
                    _buildHighlight(skin, slotWidth),
                    Row(
                      spacing: TemplateSpace.xs,
                      children: [
                        for (var i = 0; i < options.length; i++)
                          Expanded(
                            child: _SegmentSlot(
                              skin: skin,
                              splashColor: colors.splash,
                              label: options[i],
                              icon: widget.icons == null
                                  ? null
                                  : widget.icons![i],
                              index: i,
                              slide: _position,
                              enabled: widget.enabled,
                              onTap: () => widget.onChanged(i),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
    );
  }

  /// 高亮块：[Positioned] 在内容之下，位置与宽度都从同一条补间里取
  Widget _buildHighlight(TemplateSkin skin, double slotWidth) {
    return AnimatedBuilder(
      animation: _position,
      builder: (context, child) {
        final left = _position.value * (slotWidth + TemplateSpace.xs);
        return Positioned(
          left: left,
          top: 0,
          bottom: 0,
          width: slotWidth,
          child: child!,
        );
      },
      child: DecoratedBox(
        key: CuSegment.highlightKey,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(TemplateRadius.control),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              skin.neutralTone(skin.dark ? 29 : 98),
              skin.neutralTone(skin.dark ? 25 : 96),
            ],
          ),
        ),
      ),
    );
  }
}

/// 分段的单格：自己管悬停 / 按下两层叠加色与水波；选中进度由父级补间传入
class _SegmentSlot extends StatefulWidget {
  const _SegmentSlot({
    required this.skin,
    required this.splashColor,
    required this.label,
    required this.index,
    required this.slide,
    required this.enabled,
    required this.onTap,
    this.icon,
  });

  final TemplateSkin skin;
  final Color splashColor;
  final String label;
  final IconData? icon;
  final int index;

  /// 父级的高亮补间：当前所在下标（小数）
  final Animation<double> slide;
  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_SegmentSlot> createState() => _SegmentSlotState();
}

class _SegmentSlotState extends State<_SegmentSlot>
    with TickerProviderStateMixin {
  late final AnimationController _hover = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 120),
  );
  late final AnimationController _press = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 90),
  );

  bool _hovered = false;
  bool _pressed = false;

  @override
  void didUpdateWidget(covariant _SegmentSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled) return;
    _hovered = false;
    _pressed = false;
    _hover.stop();
    _press.stop();
    _hover.value = 0;
    _press.value = 0;
  }

  @override
  void dispose() {
    _hover.dispose();
    _press.dispose();
    super.dispose();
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

  void _setPressed(bool value) {
    if (!widget.enabled || _pressed == value) return;
    setState(() => _pressed = value);
    if (value) {
      _press.forward();
    } else {
      _press.reverse();
    }
  }

  /// 选中进度：1 = 高亮块完全盖住本格，0 = 完全没盖住
  double _selectedAmount() =>
      (1 - (widget.slide.value - widget.index).abs()).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final skin = widget.skin;
    final enabled = widget.enabled;
    final radius = BorderRadius.circular(TemplateRadius.control);

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: enabled ? (_) => _setHovered(true) : null,
      onExit: enabled ? (_) => _setHovered(false) : null,
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: enabled ? widget.onTap : null,
            onTapDown: enabled ? (_) => _setPressed(true) : null,
            onTapUp: enabled ? (_) => _setPressed(false) : null,
            onTapCancel: enabled ? () => _setPressed(false) : null,
            borderRadius: radius,
            hoverColor: Colors.transparent,
            highlightColor: Colors.transparent,
            focusColor: Colors.transparent,
            splashColor: enabled ? widget.splashColor : Colors.transparent,
            child: AnimatedBuilder(
              animation: Listenable.merge([_hover, _press, widget.slide]),
              builder: (context, _) {
                final amount = _selectedAmount();
                // 叠层按「这一格当下坐着的面」算：选中格坐在近白高亮上，未选中格坐在凹槽底上
                final selectedBase = skin.neutralTone(skin.dark ? 27 : 97);
                final restingBase = amount >= 0.5 ? selectedBase : skin.sunken;
                return Stack(
                  fit: StackFit.passthrough,
                  children: [
                    if (enabled)
                      Positioned.fill(
                        child: _buildOverlay(
                          skin.hoverOn(restingBase, on: skin.sunken),
                          _hover.value,
                          radius,
                        ),
                      ),
                    if (enabled)
                      Positioned.fill(
                        child: _buildOverlay(
                          skin.pressedOn(restingBase, on: skin.sunken),
                          _press.value,
                          radius,
                        ),
                      ),
                    Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: TemplateSpace.sm,
                        horizontal: widget.icon == null
                            ? TemplateSpace.md
                            : TemplateSpace.sm,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: TemplateSpace.xs,
                        children: [
                          if (widget.icon != null)
                            Icon(
                              widget.icon,
                              size: 15,
                              color: _foreground(
                                skin,
                                amount,
                                skin.textSecondary,
                              ),
                            ),
                          Flexible(
                            child: CuStableText(
                              widget.label,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              style: TemplateType.item.copyWith(
                                color: _foreground(
                                  skin,
                                  amount,
                                  skin.textSecondary,
                                ),
                                fontWeight: !enabled
                                    ? FontWeight.w400
                                    : amount >= 0.5
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// 前景色与高亮移动同一条补间：两格之间的中间帧是两次选中色的插值
  Color _foreground(TemplateSkin skin, double amount, Color idleColor) {
    if (!widget.enabled) return skin.textDisabled;
    return Color.lerp(idleColor, skin.textPrimary, amount) ?? skin.textPrimary;
  }

  Widget _buildOverlay(Color color, double t, BorderRadius radius) {
    final alpha = (color.a * t).clamp(0.0, 1.0);
    if (alpha <= 0) return const SizedBox.shrink();
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color.withAlpha((alpha * 255).round()),
          borderRadius: radius,
        ),
      ),
    );
  }
}
