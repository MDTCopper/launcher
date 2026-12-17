import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 可点击表面的统一反馈：**只变色、不变形**
///
/// 为什么不用 `ReboundContainer` 的缩放：整块缩小时，行内分隔线会跟着缩、
/// 行外分隔线会露缝，密集列表 / 表格 / 菜单也无法稳定排版；密集场景统一走
/// 这里的颜色反馈（悬停 +6~8%、按下 +10~14%、选中用强调色淡底），
/// 只有独立的主行动按钮才保留轻微回弹
///
/// 状态优先级：禁用 > 按下 > 选中 > 悬停 > 常态
///
/// 颜色**瞬间切换**，不做隐式插值：隐式动画（AnimatedContainer 一类）在换主题时
/// 会从旧色缓动到新色，看起来慢半拍
class CuPressable extends StatefulWidget {
  const CuPressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongTap,
    this.onSecondaryTap,
    this.enabled = true,
    this.selected = false,
    this.borderRadius,
    this.padding,
    this.margin,
    this.backgroundColor,
    this.hoverColor,
    this.pressedColor,
    this.hoverBase,
    this.selectedColor,
    this.decoration,
    this.clipBehavior = Clip.none,
    this.onPressedChanged,
    this.ripple = true,
    this.rippleColor,
    this.splashFactory,
  });

  final Widget child;

  final VoidCallback? onTap;
  final VoidCallback? onLongTap;
  final VoidCallback? onSecondaryTap;

  final bool enabled;
  final bool selected;

  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  final Color? backgroundColor;
  final Color? hoverColor;
  final Color? pressedColor;

  /// 可点面所在底色（跨面逃生口）：页面底 / 浮层 / 凹槽上的透明底可点面传它，
  /// 悬停 / 按下色就按这个底色推导；不传默认按卡面（`cardBackground`）算
  ///
  /// 卡内按钮不要传：默认值已经覆盖，逐点手填 hoverColor 是禁止的
  final Color? hoverBase;

  final Color? selectedColor;

  /// 透传给底层的容器装饰（边框 / 描边等）；颜色与圆角仍由本组件接管
  /// 行底分隔线一类的事情由调用方在这里传，不在组件内部特判
  final BoxDecoration? decoration;

  final Clip clipBehavior;

  /// 按下状态变化（给需要轻微回弹的主按钮用；不要在回调里改颜色做动画）
  final ValueChanged<bool>? onPressedChanged;

  /// 点击水波；关闭后只保留变色反馈
  final bool ripple;

  /// 水波颜色；默认取主题 splash
  final Color? rippleColor;

  /// 水波工厂；默认用主题（桌面/安卓 M3 可能是 InkSparkle，想更明显可传 InkRipple.splashFactory）
  final InteractiveInkFeatureFactory? splashFactory;

  @override
  State<CuPressable> createState() => _AppPressableState();
}

class _AppPressableState extends State<CuPressable>
    with TickerProviderStateMixin {
  /// 悬停 / 按下的插值进度（0~1）
  ///
  /// 只插值这两个交互态；颜色端点每次 build 从 [AppColors] 重新取，
  /// 所以换主题时颜色**立刻**变成新色，不会被这两条曲线拖慢
  late final AnimationController _hover = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 120),
  );
  late final AnimationController _press = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 90),
  );
  late final AnimationController _selected = AnimationController(
    vsync: this,
    value: widget.selected && widget.enabled ? 1 : 0,
    duration: const Duration(milliseconds: 160),
    reverseDuration: const Duration(milliseconds: 140),
  );
  late final CurvedAnimation _selectedCurve = CurvedAnimation(
    parent: _selected,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeOutCubic,
  );

  bool _rawHovered = false;
  bool _hovered = false;
  bool _pressed = false;
  int _descendantHoverCount = 0;
  bool _reportedHoverToParent = false;
  CuPressableHoverController? _parentHoverController;

  late final CuPressableHoverController _hoverController =
      CuPressableHoverController(_onDescendantHoverDelta);

  bool get _isActive =>
      widget.enabled && (widget.onTap != null || widget.onLongTap != null);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextParent = CuPressableHoverScope.maybeOf(context);
    if (nextParent != _parentHoverController) {
      if (_reportedHoverToParent) {
        _parentHoverController?.onDescendantHoverDelta(-1);
        nextParent?.onDescendantHoverDelta(1);
      }
      _parentHoverController = nextParent;
    }
  }

  @override
  void dispose() {
    if (_reportedHoverToParent) {
      _parentHoverController?.onDescendantHoverDelta(-1);
      _reportedHoverToParent = false;
    }
    _hover.dispose();
    _press.dispose();
    _selected.dispose();
    _selectedCurve.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant CuPressable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isActive) {
      _setReportedHoverToParent(false);
    }
    if (!widget.enabled) {
      _rawHovered = false;
      _hovered = false;
      _pressed = false;
      _hover.stop();
      _press.stop();
      _selected.stop();
      _hover.value = 0;
      _press.value = 0;
      _selected.value = 0;
      return;
    }
    if (widget.selected != oldWidget.selected || !oldWidget.enabled) {
      if (widget.selected) {
        _selected.forward();
      } else {
        _selected.reverse();
      }
    }
  }

  void _setReportedHoverToParent(bool value) {
    if (_reportedHoverToParent == value) return;
    _reportedHoverToParent = value;
    _parentHoverController?.onDescendantHoverDelta(value ? 1 : -1);
  }

  void _onDescendantHoverDelta(int delta) {
    _descendantHoverCount = (_descendantHoverCount + delta).clamp(0, 9999);
    // 继续向上冒泡，保证 3 层及以上嵌套的底层交互面同样让出悬停显色
    _parentHoverController?.onDescendantHoverDelta(delta);
    if (!mounted) return;
    _syncEffectiveHover();
  }

  void _syncEffectiveHover() {
    final next = _rawHovered && _descendantHoverCount == 0 && _isActive;
    if (_hovered == next) return;
    _hovered = next;
    // _hover 由 AnimatedBuilder 监听驱动，不调用 setState：
    // 既避免无谓重建，也保证子组件在 finalizeTree/dispose 阶段释放计数时不触发树锁断言
    if (next) {
      _hover.forward();
    } else {
      _hover.reverse();
    }
  }

  void _setHovered(bool value) {
    if (_rawHovered == value) return;
    _rawHovered = value;
    _setReportedHoverToParent(value && _isActive);
    _syncEffectiveHover();
  }

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
    if (value) {
      _press.forward();
    } else {
      _press.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final enabled = widget.enabled;
    final active =
        enabled && (widget.onTap != null || widget.onLongTap != null);

    final base = widget.backgroundColor ?? Colors.transparent;
    final selectedFill = widget.selectedColor ?? colors.indicatorBackground;

    // 悬停 / 按下 / 选中都画成**叠在底上的半透明层**，只动画各层自己的 alpha：
    // - 底色始终不变，不会出现「底色忽明忽暗」
    // - 悬停层 → 按下层是相加关系，按下时只是在悬停结果上再压一档，不会互相顶掉
    // - 颜色端点每帧从 AppColors 重取，换主题仍然瞬切
    // 默认状态色按「底色 + 叠层」算出来：悬停 / 按下一定与底色不同
    //
    // 交互态默认由组件自己按「所在面」决定，调用点只在跨面时传 hoverBase：
    // - 透明底 + 没传 hoverBase：按卡面语义，悬停取 raised 卡面色 `highBackgroundOnCard`
    //   （与列表行 / CuSegment 一致），不再走 stateOn() 的「透明 → 黑白中性灰」分支
    // - 传了 hoverBase（页面底 / 浮层 / 凹槽）：按该底色推导悬停 / 按下叠层
    // - 不透明底：仍按自身底色推导
    // - 显式 hoverColor / pressedColor 优先级最高（兼容旧调用点）
    // 选中态 + selectedColor 为空/完全透明：说明选中底由父级画（例如版本卡外层
    // 的 selectedBackground 色块），这时悬停要按「选中面」推导，不能再盖一块
    // raised 卡面把选中观感顶掉
    final effectiveBase = !enabled
        ? base
        : widget.selected
        ? selectedFill
        : base;
    final selectedOnParent =
        widget.selected &&
        (widget.selectedColor == null || widget.selectedColor!.a <= 0);
    final Color stateBase;
    if (widget.hoverBase != null) {
      stateBase = widget.hoverBase!;
    } else if (selectedOnParent) {
      // 选中底由父级画：把半透明选中色与卡面合成成实际看到的不透明选中面，
      // 再按它推导悬停 / 按下，避免半透明 base 又落回中性黑白兜底
      stateBase = Color.alphaBlend(
        colors.selectedBackground,
        colors.cardBackground,
      );
    } else if (effectiveBase.a < 1 && widget.selected) {
      // 选中底由组件自己的半透明 selectedColor 画：同样先合成成实际选中面
      stateBase = Color.alphaBlend(effectiveBase, colors.cardBackground);
    } else {
      stateBase = effectiveBase.a < 1 ? colors.cardBackground : effectiveBase;
    }
    // 普通透明底按卡面语义取 raised；选中面 / 跨面 / 不透明底按所在面推导
    final Color hoverColor = widget.hoverColor ??
        (effectiveBase.a < 1 && !widget.selected && widget.hoverBase == null
            ? colors.highBackgroundOnCard
            : colors.hoverOn(stateBase));
    final Color pressColor =
        widget.pressedColor ?? colors.pressedOn(stateBase);

    Widget overlay(Color color, double t) {
      final alpha = (color.a * t).clamp(0.0, 1.0);
      if (alpha <= 0) return const SizedBox.shrink();
      return IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color.withAlpha((alpha * 255).round()),
            borderRadius: widget.borderRadius,
          ),
        ),
      );
    }

    // 选中 / 悬停 / 按下三层的绘制顺序：先画反馈层，再画墨层与内容
    //
    // Material 的 splash 画在 InkWell 子内容之前；若反馈层还留在 InkWell.child 里，
    // 不透明的 raised 悬停色（highBackgroundOnCard α1）会把整个 splash 盖住，
    // 看起来「波纹没了」。把反馈层移到 Material **之前**作为兄弟层，splash 就在
    // 叠层之上、内容之下，既保留水波又保持颜色语义不变
    final feedbackLayers = AnimatedBuilder(
      animation: Listenable.merge([_hover, _press, _selectedCurve]),
      builder: (context, child) {
        return Stack(
          fit: StackFit.passthrough,
          children: [
            // 选中层在最底，悬停 / 按下依次叠加
            if (enabled)
              Positioned.fill(
                child: overlay(selectedFill, _selectedCurve.value),
              ),
            if (enabled)
              Positioned.fill(child: overlay(hoverColor, _hover.value)),
            if (enabled)
              Positioned.fill(child: overlay(pressColor, _press.value)),
          ],
        );
      },
    );

    // 水波画在反馈层之上、内容之下：Material 透明，只负责承载 InkWell 的墨层
    final inkLayer = Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: active ? widget.onTap : null,
        onLongPress: active ? widget.onLongTap : null,
        onSecondaryTap: active ? widget.onSecondaryTap : null,
        onTapDown: active
            ? (_) {
                _setPressed(true);
                widget.onPressedChanged?.call(true);
              }
            : null,
        onTapUp: active
            ? (_) {
                _setPressed(false);
                widget.onPressedChanged?.call(false);
              }
            : null,
        onTapCancel: active
            ? () {
                _setPressed(false);
                widget.onPressedChanged?.call(false);
              }
            : null,
        borderRadius: widget.borderRadius,
        hoverColor: Colors.transparent,
        highlightColor: Colors.transparent,
        focusColor: Colors.transparent,
        splashFactory: widget.splashFactory,
        splashColor: widget.ripple
            ? (widget.rippleColor ?? colors.splash)
            : Colors.transparent,
        child: Padding(
          padding: widget.padding ?? EdgeInsets.zero,
          child: CuPressableHoverScope(
            controller: _hoverController,
            child: widget.child,
          ),
        ),
      ),
    );

    // 最外层仍用 ClipRRect 兜住圆角：墨层与反馈层都会被圆角裁切
    final content = ClipRRect(
      borderRadius: widget.borderRadius ?? BorderRadius.zero,
      child: Stack(
        fit: StackFit.passthrough,
        children: [Positioned.fill(child: feedbackLayers), inkLayer],
      ),
    );

    final rawDecoration = widget.decoration;
    final rawBorder = rawDecoration?.border;
    final liftBorder = rawBorder != null && rawBorder.isUniform;
    final bgDecoration = liftBorder
        ? BoxDecoration(
            color: base,
            image: rawDecoration?.image,
            borderRadius: widget.borderRadius,
            boxShadow: rawDecoration?.boxShadow,
            gradient: rawDecoration?.gradient,
            backgroundBlendMode: rawDecoration?.backgroundBlendMode,
            shape: rawDecoration?.shape ?? BoxShape.rectangle,
          )
        : (rawDecoration ?? const BoxDecoration()).copyWith(
            color: base,
            borderRadius: widget.borderRadius,
          );
    final fgDecoration = liftBorder
        ? BoxDecoration(
            border: rawBorder,
            borderRadius: widget.borderRadius,
          )
        : null;

    return MouseRegion(
      cursor: active ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: active ? (_) => _setHovered(true) : null,
      onExit: active ? (_) => _setHovered(false) : null,
      child: Container(
        margin: widget.margin,
        clipBehavior: widget.clipBehavior,
        decoration: bgDecoration,
        foregroundDecoration: fgDecoration,
        child: content,
      ),
    );
  }
}

/// 悬停隔离控制器：由外层交互容器（[CuPressable] / `CuTextField`）提供给后代交互控件，
/// 用于在指针悬停到上层可点击子控件时暂时让出外层悬停显色。
class CuPressableHoverController {
  const CuPressableHoverController(this.onDescendantHoverDelta);

  final void Function(int delta) onDescendantHoverDelta;
}

/// 悬停隔离作用域：向子树暴露最近的 [CuPressableHoverController]。
class CuPressableHoverScope extends InheritedWidget {
  const CuPressableHoverScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final CuPressableHoverController controller;

  static CuPressableHoverController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<CuPressableHoverScope>()
        ?.controller;
  }

  @override
  bool updateShouldNotify(covariant CuPressableHoverScope oldWidget) =>
      oldWidget.controller != controller;
}

/// 悬停隔离守卫：供非 [CuPressable] 的交互控件（如 [CuSwitch] / [CuCheckbox]）包裹使用
///
/// 当指针悬停在上层交互控件时，通知外层 [CuPressable] 暂时让出悬停显色，
/// 避免底层悬停色把上层交互反馈盖住。
class CuPressableHoverGuard extends StatefulWidget {
  const CuPressableHoverGuard({
    super.key,
    required this.child,
    this.active = true,
  });

  final Widget child;
  final bool active;

  @override
  State<CuPressableHoverGuard> createState() => _CuPressableHoverGuardState();
}

class _CuPressableHoverGuardState extends State<CuPressableHoverGuard> {
  bool _reported = false;
  CuPressableHoverController? _parent;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = CuPressableHoverScope.maybeOf(context);
    if (next != _parent) {
      if (_reported) {
        _parent?.onDescendantHoverDelta(-1);
        next?.onDescendantHoverDelta(1);
      }
      _parent = next;
    }
  }

  @override
  void didUpdateWidget(covariant CuPressableHoverGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active && _reported) {
      _setReported(false);
    }
  }

  @override
  void dispose() {
    if (_reported) {
      _parent?.onDescendantHoverDelta(-1);
      _reported = false;
    }
    super.dispose();
  }

  void _setReported(bool value) {
    if (_reported == value) return;
    _reported = value;
    _parent?.onDescendantHoverDelta(value ? 1 : -1);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;
    return MouseRegion(
      opaque: false,
      onEnter: (_) => _setReported(true),
      onExit: (_) => _setReported(false),
      child: widget.child,
    );
  }
}
