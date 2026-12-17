import 'dart:math' as math;

import 'package:copper_launcher/ui/components/core/cu_optical_center.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/core/cu_stable_text.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 内核分段：单选语义的分段切换
///
/// 外观沿用设计层的「小立体」口径：凹槽底 + 一圈控件描边，选中格是一道上亮下暗的
/// 轻渐变 + 1px 细边 + 轻投影，与凹槽底的亮度差在两种主题下都看得出在动
///
/// 交互反馈与 [CuPressable] 一致：悬停 120ms、按下 90ms 的两层叠加色，只变色不缩放
/// 点按的水波被分段圆角裁住；叠层按每一格当下实际坐着的面取方向：未选中格坐凹槽底、
/// 选中格坐高亮面，与同底色的 [CuPressable] 列表行同值
///
/// 圆角分两档：凹槽用 `TemplateRadius.controlOuter`（与输入框 / 下拉头部的可见外框同值），
/// 高亮块用 `TemplateRadius.control`（凹槽圆角减一圈内衬，两者同心）；分项行在凹槽里垂直居中
///
/// 选中格不是瞬切：位置从旧格补间到新格（300ms / easeInOutCubic），
/// 文字颜色与字重挂在同一条补间上，不会先变色后移动
class CuSegment extends StatefulWidget {
  const CuSegment({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.icons,
    this.enabled = true,
  }) : assert(
         icons == null || icons.length == options.length,
         'icons 长度必须与 options 一致',
       );

  /// 选中高亮块；探针按它读补间中的位置与宽度
  static const Key highlightKey = ValueKey('cuSegmentHighlight');

  final List<String> options;
  final int value;
  final ValueChanged<int> onChanged;

  /// 与 [options] 等长的段内图标（可空；单项也可为 null）
  final List<IconData?>? icons;

  final bool enabled;

  @override
  State<CuSegment> createState() => _CuSegmentState();
}

/// 高亮块的渐变两端（tone，上亮下暗 = 抬起）
///
/// 暗色取 44 / 38：凹槽底是 tone 20、其上的悬停格约到 L* 30，高亮块要到 L* 40 一带
/// 才明显高出悬停格，不会被读成第二种选中；亮色取 98 / 96，是中性色阶的上限
/// （tone > 98 会触发 material_color_utilities 的色度 bug，见 `seed_tones.dart`），
/// 与凹槽底（90）的差靠 1px 细边 + 投影补足
(double, double) _highlightTones(TemplateSkin skin) =>
    skin.dark ? (44, 38) : (98, 96);

class _CuSegmentState extends State<CuSegment>
    with SingleTickerProviderStateMixin {
  /// 高亮块移动与文字状态变化共用这一条曲线
  ///
  /// 300ms / easeInOutCubic：两端都有位移、中段最快，滑动过程才读得出来；
  /// 前端集中的曲线会在前几帧就走掉大半距离，看着像直接跳到新格
  static const Duration _slideDuration = Duration(milliseconds: 300);
  static const Curve _slideCurve = Curves.easeInOutCubic;

  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: _slideDuration,
  );

  late final CurvedAnimation _slideCurveValue = CurvedAnimation(
    parent: _slide,
    curve: _slideCurve,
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
    if (countChanged && _position.value > _targetIndex) {
      // 选项变少 / 目标比当前靠前：直接落到合法格，避免高亮块停在已不存在的格上
      _position = _restAt(_targetIndex);
    }
    _slideTo(_targetIndex);
  }

  @override
  void dispose() {
    _slideCurveValue.dispose();
    _slide.dispose();
    super.dispose();
  }

  /// 从当前所在位置补间到新格；连续点击时从半路接着走，不回跳
  void _slideTo(int index) {
    _position = Tween<double>(
      begin: _position.value,
      end: index.toDouble(),
    ).animate(_slideCurveValue);
    _slide.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final colors = AppColors.of(context);
    final options = widget.options;
    final (highlightTop, highlightBottom) = _highlightTones(skin);
    // 高亮块中点的面：单格要按「坐在高亮块上」算悬停 / 按下叠层
    final highlightFace = skin.neutralTone(
      (highlightTop + highlightBottom) / 2,
    );

    return Container(
      constraints: const BoxConstraints(minHeight: AppControlHeight.standard),
      padding: const EdgeInsets.all(TemplateSpace.xs),
      decoration: BoxDecoration(
        color: skin.sunken,
        borderRadius: BorderRadius.circular(TemplateRadius.controlOuter),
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
                  // 分项行在凹槽里垂直居中：父级把分段拉到 48 高时文字不会浮在顶上
                  alignment: Alignment.center,
                  children: [
                    _buildHighlight(
                      skin,
                      slotWidth,
                      highlightTop,
                      highlightBottom,
                      options.length,
                    ),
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
                              highlightFace: highlightFace,
                              enabled: widget.enabled,
                              compactHorizontal: options.length >= 4,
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
  ///
  /// 位置按当前选项数夹住：选项变少时补间值可能还停在旧格上，不能画到凹槽外
  Widget _buildHighlight(
    TemplateSkin skin,
    double slotWidth,
    double topTone,
    double bottomTone,
    int optionCount,
  ) {
    final maxIndex = math.max(0, optionCount - 1).toDouble();
    return AnimatedBuilder(
      animation: _position,
      builder: (context, child) {
        final position = _position.value.clamp(0.0, maxIndex);
        final left = position * (slotWidth + TemplateSpace.xs);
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
              skin.neutralTone(topTone),
              skin.neutralTone(bottomTone),
            ],
          ),
          border: Border.all(
            color: skin.border,
            width: AppBorderWidth.hairline,
          ),
          boxShadow: [
            BoxShadow(
              color: skin.shadow,
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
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
    required this.highlightFace,
    required this.enabled,
    required this.onTap,
    this.icon,
    this.compactHorizontal = false,
  });

  final TemplateSkin skin;
  final Color splashColor;
  final String label;
  final IconData? icon;
  final int index;

  /// 父级的高亮补间：当前所在下标（小数）
  final Animation<double> slide;

  /// 高亮块的面色，单格选中时叠层按它算
  final Color highlightFace;
  final bool enabled;
  final bool compactHorizontal;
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

  /// 光学行高乘数（汉字墨迹在行盒里居中，见 [CuOpticalCenter]）
  double? _opticalFactor;
  Locale? _opticalLocale;

  Locale? _resolveAppLocale(BuildContext context) {
    final localizations = context.maybeL10n;
    return localizations == null ? null : Locale(localizations.localeName);
  }

  @override
  void initState() {
    super.initState();
    CuOpticalCenter.instance.addListener(_handleOpticalChange);
  }

  void _handleOpticalChange() {
    if (!mounted) return;
    final factor = CuOpticalCenter.instance.heightFactor(
      DefaultTextStyle.of(context).style.merge(TemplateType.item),
      MediaQuery.textScalerOf(context),
      locale: _opticalLocale,
    );
    if (factor != _opticalFactor) setState(() => _opticalFactor = factor);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _opticalLocale = _resolveAppLocale(context);
    _opticalFactor = CuOpticalCenter.instance.heightFactor(
      DefaultTextStyle.of(context).style.merge(TemplateType.item),
      MediaQuery.textScalerOf(context),
      locale: _opticalLocale,
    );
  }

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
    CuOpticalCenter.instance.removeListener(_handleOpticalChange);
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

    // 两个端点的叠层各算一次，单格内按选中进度连续插值
    // 未选中格自己不铺底，显示的就是凹槽底；凹槽底坐在卡面上，方向按「离开卡面」取
    // （暗色卡面在它下面 ⇒ 提亮；亮色卡面在它上面 ⇒ 压暗），与同底色的 CuPressable 行同值
    final troughHover = skin.hoverOn(skin.sunken);
    final troughPressed = skin.pressedOn(skin.sunken);
    // 选中格坐在高亮块上，方向取离开它下面的凹槽底
    final blockHover = skin.hoverOn(widget.highlightFace, on: skin.sunken);
    final blockPressed = skin.pressedOn(widget.highlightFace, on: skin.sunken);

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
                // 半格过渡时高亮块只盖住一半，叠层色也按这个比例在这两个端点之间走
                final hoverColor = Color.lerp(troughHover, blockHover, amount)!;
                final pressColor = Color.lerp(
                  troughPressed,
                  blockPressed,
                  amount,
                )!;
                return Stack(
                  fit: StackFit.passthrough,
                  children: [
                    if (enabled)
                      Positioned.fill(
                        child: _buildOverlay(
                          hoverColor,
                          _hover.value,
                          radius,
                        ),
                      ),
                    if (enabled)
                      Positioned.fill(
                        child: _buildOverlay(
                          pressColor,
                          _press.value,
                          radius,
                        ),
                      ),
                    Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: TemplateSpace.xs,
                        horizontal: widget.icon == null && !widget.compactHorizontal
                            ? TemplateSpace.md
                            : TemplateSpace.sm,
                      ),
                      child: Center(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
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
                                  // 光学行高：中英文字形墨迹落在行盒中心，行盒在分段里居中；
                                  // 未量完前用紧凑 1.2 行高，避免 40px 高度下被压偏
                                  height: _opticalFactor ?? 1.2,
                                  leadingDistribution: _opticalFactor == null
                                      ? TextLeadingDistribution.even
                                      : TextLeadingDistribution.proportional,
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
