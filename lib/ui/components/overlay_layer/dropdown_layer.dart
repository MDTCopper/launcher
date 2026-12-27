import 'dart:math' as math;

import 'package:copper_launcher/ui/components/button/icon_text_button.dart';
import 'package:copper_launcher/ui/components/core/cu_optical_center.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/components/button/action_button.dart';
import 'package:copper_launcher/ui/util/animation/animated_opacity_size.dart';
import 'package:flutter/gestures.dart' show GestureBinding, PointerScrollEvent;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

import 'popup_overlay.dart';
import 'hint_layer.dart';

/// 下拉选项
class DropdownOption<T> {
  final T value;
  final Widget? leading;
  final String label;
  final Widget? labelWidget;
  final VoidCallback? onTap;
  final T? selectValue;

  /// 第一行文字后的尾部小部件（如类型标签）；为 null 时不占位
  final Widget? labelTrailing;

  /// 第二行文字（如路径 / 备注）；为 null 时条目保持单行
  final String? subtitle;

  /// 悬停时展示的完整文字（走 [HintLayer]）；为 null 时不挂提示
  final String? hint;

  const DropdownOption({
    required this.value,
    required this.label,
    this.leading,
    this.onTap,
    this.selectValue,
    this.labelWidget,
    this.labelTrailing,
    this.subtitle,
    this.hint,
  });
}

/// 菜单顶部自定义区构建器（[DropdownLayer.topWidget]）
///
/// [controller] 提供选中集合与全选 / 重置能力，供场景自建“全选 / 重置”等工具栏
typedef DropdownTopWidgetBuilder<T> =
    Widget Function(BuildContext context, DropdownController<T> controller);

/// 头部展示文本构建器（[DropdownLayer.textBuilder]）
///
/// 返回自定义展示文本；返回 `null` 时回落内置 [DropdownLayer] 默认逻辑
/// （多选“已选 N 项” / 单选所选 label）；接收 [controller] 以读取选中集合
typedef DropdownTextBuilder<T> =
    String? Function(DropdownController<T> controller);

/// 下拉框菜单控制器：供菜单顶部自定义区、自定义头部与组合控件使用
///
/// 场景可按需自建“全选 / 重置”等工具栏；状态变化触发重建时读取到的值始终最新
class DropdownController<T> {
  _DropdownLayerState<T>? _state;

  void _attach(_DropdownLayerState<T> state) => _state = state;
  void _detach() => _state = null;

  /// 当前是否已全选（空选项列表视为未全选）
  bool get isAllSelected {
    final state = _state;
    if (state == null) return false;
    return state.widget.options.isNotEmpty &&
        state.selectValues.length == state.widget.options.length;
  }

  /// 全选：选中全部选项
  void selectAll() => _state?._selectAll();

  /// 重置：清空全部选项
  void reset() => _state?._resetAll();

  /// 当前选中集合
  Set<T> get selectValues => Set.of(_state?.selectValues ?? <T>{});
  List<DropdownOption<T>> get options => _state?.widget.options ?? [];

  /// 菜单是否展开
  bool get isExpanded => _state?.expanded ?? false;

  /// 键盘当前指向的条目下标；-1 = 没有
  int get activeIndex => _state?._activeIndex ?? -1;

  /// 打开 / 关闭菜单（自定义头部自己驱动开合时用）
  void open() => _state?._openMenu();

  void close() => _state?._closeMenu();

  /// 键盘指向移动一档 / 选中当前指向的条目
  ///
  /// 自定义头部在输入框里收上下键时用；菜单没展开时移动是空操作
  void moveActive(int delta) => _state?._moveActive(delta);

  void activateActive() => _state?._activateCurrent();
}

/// 下拉选择 Field：点击头部在下方展开选项菜单
///
/// 基于 [PopupOverlay] 实现：
/// - 菜单尺寸由布局管道提供
/// - 无需手动管理 OverlayEntry
/// - 菜单从头部下方展开，超出屏幕自动翻转
class DropdownLayer<T> extends StatefulWidget {
  final List<DropdownOption<T>> options;

  final T? initialValue;
  final String hintText;
  final void Function(T value)? onSelect;

  /// 头部自定义区：显示在内置头部内容与下拉图标之间（下拉图标左侧）
  final Widget? headExtra;

  /// 菜单顶部自定义区：显示在菜单内容最上方
  ///
  /// 接收 [DropdownController]，场景可按需自建“全选 / 重置”等工具栏
  final DropdownTopWidgetBuilder<T>? topWidget;

  /// 头部展示文本自定义构建器
  ///
  /// 返回非 null 时覆盖默认展示文本；返回 null 回落内置逻辑
  /// （多选“已选 N 项” / 单选所选 label / 未选显示 hintText）
  final DropdownTextBuilder<T>? textBuilder;

  /// 多选模式：菜单项变为复选框，勾选不收起菜单，头部显示"已选 N 项"
  final bool multiSelection;

  /// 多选模式的初始选中集合
  final Set<T>? initialValues;

  /// 多选回调：勾选变化后携带当前选中集合
  final ValueChanged<Set<T>>? onMultiSelect;

  final double width;
  final double menuHeight;
  final Color? color;
  final Color? hoverColor;
  final Border? border;
  final Border? hoverBorder;

  /// 外部控制器：组合控件（如搜索下拉）自己驱动开合与键盘指向时传入
  final DropdownController<T>? controller;

  /// 自定义头部：给了就替换内置的「文本 + 箭头」头部
  ///
  /// 头部自己决定何时调用 [DropdownController.open] / [DropdownController.close]，
  /// 菜单宽度仍以头部实际宽度为准
  final Widget Function(
    BuildContext context,
    DropdownController<T> controller,
  )?
  headBuilder;

  /// 菜单展开时是否把键盘焦点交给菜单（默认 true）
  ///
  /// 组合控件里输入框要保持焦点继续打字，这里传 false，键盘事件由头部自己收
  final bool takeMenuFocus;

  /// 是否吞掉菜单外的点击（不传给下层页面），默认 false 透传
  final bool consumeTapOutside;

  /// 头部第二行文字（如选中项的路径）；为 null 时头部保持单行
  final String? headSubtitle;

  /// 头部悬停时展示的完整文字（走 [HintLayer]）；为 null 时不挂提示
  final String? headHint;

  /// 头部第一行文字后的尾部小部件（如类型标签）；为 null 时不占位
  final Widget? headTrailing;

  /// 菜单没有任何选项时显示的占位（搜索下拉的空结果态）
  final Widget? emptyWidget;

  const DropdownLayer({
    super.key,
    this.initialValue,
    required this.options,
    this.hintText = 'null',
    this.onSelect,
    this.multiSelection = false,
    this.initialValues,
    this.onMultiSelect,
    this.menuHeight = 200,
    this.headExtra,
    this.topWidget,
    this.textBuilder,
    this.width = double.infinity,
    this.color,
    this.hoverColor,
    this.border,
    this.hoverBorder,
    this.controller,
    this.headBuilder,
    this.takeMenuFocus = true,
    this.consumeTapOutside = false,
    this.headSubtitle,
    this.headHint,
    this.headTrailing,
    this.emptyWidget,
  });

  /// 多选下拉独立构造器
  ///
  /// 单选用默认构造器，多选用本构造器，各参数含义与默认构造器一致
  factory DropdownLayer.multiSelect({
    Key? key,
    required List<DropdownOption<T>> options,
    required Set<T> initialValues,
    required ValueChanged<Set<T>> onMultiSelect,
    String? hintText,
    double width = double.infinity,
    double menuHeight = 200,
    Widget? headExtra,
    DropdownTopWidgetBuilder<T>? topWidget,
    DropdownTextBuilder<T>? textBuilder,
    Color? color,
    Color? hoverColor,
    Border? border,
    Border? hoverBorder,
    DropdownController<T>? controller,
    Widget Function(BuildContext context, DropdownController<T> controller)?
    headBuilder,
    bool takeMenuFocus = true,
    bool consumeTapOutside = false,
    Widget? emptyWidget,
  }) {
    return DropdownLayer<T>(
      key: key,
      options: options,
      initialValues: initialValues,
      onMultiSelect: onMultiSelect,
      hintText: hintText ?? AppL10n.current.commonUnlimited,
      width: width,
      menuHeight: menuHeight,
      headExtra: headExtra,
      topWidget: topWidget,
      textBuilder: textBuilder,
      color: color,
      hoverColor: hoverColor,
      border: border,
      hoverBorder: hoverBorder,
      controller: controller,
      headBuilder: headBuilder,
      takeMenuFocus: takeMenuFocus,
      consumeTapOutside: consumeTapOutside,
      emptyWidget: emptyWidget,
      multiSelection: true,
    );
  }

  /// 头部展示「所有已选项 label」（用「、」拼接）的 [textBuilder]
  ///
  /// 经 controller 读取选项与选中集合，头部直接列出已选 label
  /// （如“苹果、香蕉”），空选返回 null 回落默认（[hintText]）；适用于多选
  ///
  /// 用法：`DropdownLayer.multiSelect(textBuilder: DropdownLayer.allLabelsText(), ...)`
  static DropdownTextBuilder allLabelsText() => (controller) {
    final options = controller.options;
    final labels = options
        .where((option) => controller.selectValues.contains(option.value))
        .map((option) => option.label)
        .toList();
    return labels.isEmpty ? null : labels.join('、');
  };

  static DropdownTopWidgetBuilder allSelectOrClearTopWidget() =>
      (context, controller) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedOpacitySize(
            child: controller.selectValues.isNotEmpty
                ? IconTextButton(
                    padding: EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                    icon: CuIcons.removeSelection,
                    content: (context.maybeL10n ?? AppL10n.current).commonClear,
                    onTap: () => controller.reset(),
                  )
                : null,
          ),

          Expanded(child: SizedBox()),

          AnimatedOpacitySize(
            child: !controller.isAllSelected
                ? IconTextButton(
                    padding: EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                    icon: CuIcons.selectAll,
                    content: (context.maybeL10n ?? AppL10n.current).vsActionSelectAll,
                    onTap: () => controller.selectAll(),
                  )
                : null,
          ),
        ],
      );

  @override
  State<StatefulWidget> createState() => _DropdownLayerState<T>();
}

class _DropdownLayerState<T> extends State<DropdownLayer<T>>
    with TickerProviderStateMixin {
  final PopupOverlayController _popupController = PopupOverlayController();

  /// 供菜单顶部自定义区 / 自定义头部 / 组合控件使用的控制器
  late final DropdownController<T> controller;

  /// 菜单的键盘焦点：上下键换条目、Enter 选中；Esc 由 PopupOverlay 收
  final FocusNode _menuFocusNode = FocusNode(debugLabel: 'dropdownMenu');

  bool onHover = false;
  bool expanded = false;

  /// 键盘当前指向的条目下标；-1 = 没有
  int _activeIndex = -1;
  bool _focusScheduled = false;

  /// 最近一次移动指向是否来自键盘
  ///
  /// 鼠标悬停由 CuPressable 自己的补间画，这里不再预烘焙一层底；
  /// 键盘没有指针可依，才由它铺一层与悬停同档的淡底
  bool _keyboardNavigating = false;

  T? selectValue;
  Set<T> selectValues = {};

  bool get _multiSelection => widget.multiSelection;

  /// 头部 hover 过渡
  late final AnimationController selectController;

  /// 头部悬停 / 展开的颜色与描边宽度过渡
  static const Duration _headTransitionDuration = Duration(milliseconds: 140);
  static const Curve _headTransitionCurve = Curves.easeOut;

  late final AnimationController _headTransition = AnimationController(
    vsync: this,
    duration: _headTransitionDuration,
  );

  Color? _fromHeadFill;
  Color? _fromHeadBorder;
  double? _fromHeadBorderWidth;
  Color? _lastHeadFill;
  Color? _lastHeadBorder;
  double? _lastHeadBorderWidth;

  /// 箭头旋转
  late final AnimationController arrowController;
  late final Animation<double> turns;

  @override
  void initState() {
    super.initState();
    controller = widget.controller ?? DropdownController<T>();
    controller._attach(this);
    selectValue = widget.initialValue;
    selectValues = {...?widget.initialValues};

    selectController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
    );

    arrowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    turns = Tween(begin: 0.0, end: 0.5).animate(
      CurvedAnimation(
        parent: arrowController,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInBack,
      ),
    );
    CuOpticalCenter.instance.addListener(_handleOpticalChange);
  }

  /// 头部文字的汉字光学行高（暗色 / 亮色同口径；非中文语言跳过）
  TextStyle? _opticalLabelStyle(BuildContext context, Color color) {
    final base = DefaultTextStyle.of(context).style.merge(CuType.item);
    final localizations = context.maybeL10n;
    final locale = localizations == null
        ? null
        : Locale(localizations.localeName);
    final factor = CuOpticalCenter.instance.heightFactor(
      base,
      MediaQuery.textScalerOf(context),
      locale: locale,
    );
    return CuType.item.copyWith(
      height: factor,
      leadingDistribution: factor == null
          ? null
          : TextLeadingDistribution.proportional,
      color: color,
    );
  }

  void _handleOpticalChange() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant DropdownLayer<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialValue != widget.initialValue) {
      selectValue = widget.initialValue;
    }
    if (oldWidget.initialValues != widget.initialValues) {
      selectValues = {...?widget.initialValues};
    }
    // 选项被过滤 / 替换后，键盘指向不能落在列表外
    if (oldWidget.options.length != widget.options.length) {
      if (widget.options.isEmpty) {
        _activeIndex = -1;
      } else if (_activeIndex >= widget.options.length) {
        _activeIndex = widget.options.length - 1;
      }
    }
  }

  @override
  void dispose() {
    CuOpticalCenter.instance.removeListener(_handleOpticalChange);
    controller._detach();
    selectController.dispose();
    _headTransition.dispose();
    arrowController.dispose();
    _menuFocusNode.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------
  // 交互
  // ------------------------------------------------------------------

  void _toggle() {
    if (expanded) {
      _closeMenu();
    } else {
      _openMenu();
    }
  }

  void _openMenu() {
    expanded = true;
    _activeIndex = _initialActiveIndex();
    _keyboardNavigating = false;
    arrowController.forward();
    _hoverChange();
    setState(() {});
    // 菜单由专用定位策略固定在头部下方展开
    _popupController.open();
    _ensureMenuFocus();
  }

  void _closeMenu() {
    expanded = false;
    _activeIndex = -1;
    arrowController.reverse();
    _hoverChange();
    setState(() {});
    _popupController.dismiss();
  }

  void _onDismissStart() {
    if (!mounted || !expanded) return;
    expanded = false;
    _activeIndex = -1;
    arrowController.reverse();
    _hoverChange();
    setState(() {});
  }

  /// 打开时键盘指向当前选中项；单选未选 / 多选则从第一项起
  int _initialActiveIndex() {
    if (widget.options.isEmpty) return -1;
    final index = widget.options.indexWhere(
      (option) => option.value == selectValue,
    );
    return index < 0 ? 0 : index;
  }

  /// 菜单刚展开时抢一次焦点：之后的上下键 / Enter 才落到菜单上
  ///
  /// [DropdownLayer.takeMenuFocus] 为 false 时不动焦点，键盘由头部自己收
  void _ensureMenuFocus() {
    if (!widget.takeMenuFocus) return;
    if (_focusScheduled || _menuFocusNode.hasFocus) return;
    _focusScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusScheduled = false;
      if (!mounted || !expanded) return;
      _menuFocusNode.requestFocus();
    });
  }

  void _setActive(int index) {
    if (_activeIndex == index) return;
    setState(() => _activeIndex = index);
  }

  /// 上下键在条目间循环移动
  void _moveActive(int delta) {
    _keyboardNavigating = true;
    final count = widget.options.length;
    if (count == 0) return;
    final next = _activeIndex < 0
        ? (delta > 0 ? 0 : count - 1)
        : (_activeIndex + delta) % count;
    _setActive(next < 0 ? next + count : next);
  }

  /// Enter 选中键盘指向的条目
  void _activateCurrent() {
    if (_activeIndex < 0 || _activeIndex >= widget.options.length) return;
    final option = widget.options[_activeIndex];
    option.onTap?.call();
    if (_multiSelection) {
      _toggleMultiSelect(option.value);
    } else {
      _select(option.value);
    }
  }

  KeyEventResult _handleMenuKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowDown) {
      _moveActive(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _moveActive(-1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _activateCurrent();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _select(T value) {
    selectValue = value;
    _closeMenu();
    widget.onSelect?.call(value);
  }

  /// 多选切换：勾选/取消不收起菜单，变化后回调当前集合
  void _toggleMultiSelect(T value) {
    setState(() {
      if (selectValues.contains(value)) {
        selectValues.remove(value);
      } else {
        selectValues.add(value);
      }
    });
    widget.onMultiSelect?.call(Set.of(selectValues));
  }

  /// 多选全选
  void _selectAll() {
    setState(() {
      selectValues = {...widget.options.map((option) => option.value)};
    });
    widget.onMultiSelect?.call(Set.of(selectValues));
  }

  /// 多选重置
  void _resetAll() {
    setState(() => selectValues = {});
    widget.onMultiSelect?.call(<T>{});
  }

  void _hoverChange() {
    if (onHover || expanded) {
      selectController.forward();
    } else {
      selectController.reverse();
    }
    _restartHeadTransition();
  }

  /// 头部悬停 / 展开的颜色与描边宽度过渡：从上一帧实际画出的值接着走
  void _restartHeadTransition() {
    _fromHeadFill = _lastHeadFill;
    _fromHeadBorder = _lastHeadBorder;
    _fromHeadBorderWidth = _lastHeadBorderWidth;
    if (_fromHeadFill == null && _fromHeadBorder == null) return;
    _headTransition.forward(from: 0);
  }

  // ------------------------------------------------------------------
  // 菜单
  // ------------------------------------------------------------------

  Widget _buildMenu(BuildContext context, double anchorWidth) {
    final skin = cuSkinOf(context);
    final colors = AppColors.of(context);
    final radius = BorderRadius.circular(CuRadius.card);

    final width = anchorWidth;
    // 菜单顶部自定义区：显示在菜单内容最上方
    final topWidget = widget.topWidget?.call(context, controller);
    _ensureMenuFocus();

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerSignal: (event) {
        if (event is PointerScrollEvent) {
          GestureBinding.instance.pointerSignalResolver.register(event, (_) {});
        }
      },
      child: Material(
        color: Colors.transparent,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: widget.menuHeight),
          child: Container(
            width: width,
            padding: const EdgeInsets.all(CuSpace.xs),
            decoration: BoxDecoration(
              color: widget.color ?? skin.surface,
              borderRadius: radius,
              border: widget.border ?? Border.all(color: skin.border),
              boxShadow: [
                BoxShadow(
                  color: skin.shadow,
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(CuRadius.control),
              child: Focus(
                focusNode: _menuFocusNode,
                onKeyEvent: _handleMenuKey,
                child: CuSingleChildScrollView(
                  fadeMask: false,
                  isolateScroll: true,
                  child: Column(
                  spacing: CuSpace.xxs,
                  children: [
                    // 菜单顶部自定义区（场景按需提供，如 全选 / 重置 工具栏）
                    ?topWidget,
                    if (widget.options.isEmpty)
                      widget.emptyWidget ?? const SizedBox.shrink()
                    else
                      for (var i = 0; i < widget.options.length; i++)
                        _buildOption(skin, colors, widget.options[i], i),
                  ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 选项主体：默认单行；带 [DropdownOption.labelTrailing] / [subtitle] / [hint]
  /// 时叠尾部标签、第二行动态省略与 HintLayer（不传时仍走单行结构）
  Widget _buildOptionLabelArea(
    CuSkin skin,
    DropdownOption<T> option, {
    required bool selected,
    required Color foreground,
  }) {
    final labelText =
        option.labelWidget ??
        Text(
          option.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: CuType.item.copyWith(
            color: foreground,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        );
    final labelTrailing = option.labelTrailing;
    final subtitle = option.subtitle;
    final hint = option.hint;
    if (labelTrailing == null && subtitle == null && hint == null) {
      return labelText;
    }
    Widget firstLine = labelText;
    if (labelTrailing != null) {
      firstLine = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: labelText),
          const SizedBox(width: CuSpace.xs),
          labelTrailing,
        ],
      );
    }
    Widget area = firstLine;
    if (subtitle != null) {
      area = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          firstLine,
          _DynamicEllipsisText(
            subtitle,
            style: CuType.caption.copyWith(color: skin.textTertiary),
          ),
        ],
      );
    }
    if (hint != null) area = HintLayer(hint: hint, child: area);
    return area;
  }

  Widget _buildOption(
    CuSkin skin,
    AppColors colors,
    DropdownOption<T> option,
    int index,
  ) {
    // 多选：复选框样式，勾选切换但不收起菜单；
    // 用 ActionButton 承载选中态（背景 / 前景 / 加粗）动画切换
    if (_multiSelection) {
      return ActionButton(
        icon: option.leading,
        content: Expanded(child: option.labelWidget ?? Text(option.label)),
        selected: selectValues.contains(option.value),
        padding: const EdgeInsets.symmetric(
          horizontal: CuSpace.md,
          vertical: CuSpace.sm - 1,
        ),
        // 底色留透明：选中态本来就是叠在面板面上的强调色层，交给 CuPressable 的
        // 透明底口径算悬停 / 按下，才和单选条目、面板面上的列表行同一套
        backgroundColor: Colors.transparent,
        onTap: () => _toggleMultiSelect(option.value),
      );
    }

    final selected = option.value == selectValue;
    final radius = BorderRadius.circular(CuRadius.control);
    // 条目自己不铺底（透明底 CuPressable）：悬停 / 按下按 Transparent 口径走，
    // 与同一面板面上的 CuPressable 列表行完全同值
    final itemHover = skin.hoverOn(Colors.transparent);
    final itemPressed = skin.pressedOn(Colors.transparent);
    // 选中条目的面 = 强调色淡底叠在面板面上，状态叠层按这个实际合成面算
    final selectedFace = Color.alphaBlend(skin.selected, skin.surface);
    // 键盘指向才预铺一层淡底，且只铺一次；鼠标悬停交给 CuPressable 自己补间，
    // 两层叠在一起在暗色会发灰、亮色会发脏，也会让悬停看着像第二种选中
    final keyboardTint =
        index == _activeIndex && _keyboardNavigating && !selected
        ? Color.alphaBlend(itemHover, skin.surface)
        : null;
    final foreground = selected ? skin.accentText : skin.textPrimary;

    return MouseRegion(
      onEnter: (_) {
        _keyboardNavigating = false;
        _setActive(index);
      },
      child: CuPressable(
        onTap: () {
          option.onTap?.call();
          _select(option.value);
        },
        borderRadius: radius,
        // 未选中条目坐在面板面上，不铺自己的底色
        backgroundColor: keyboardTint ?? Colors.transparent,
        selected: selected,
        selectedColor: skin.selected,
        hoverColor: selected
            ? skin.hoverOn(selectedFace, on: skin.surface)
            : itemHover,
        pressedColor: selected
            ? skin.pressedOn(selectedFace, on: skin.surface)
            : itemPressed,
        rippleColor: colors.splash,
        padding: const EdgeInsets.symmetric(
          horizontal: CuSpace.sm + CuSpace.xxs,
          vertical: CuSpace.sm - 1,
        ),
        child: Row(
          spacing: CuSpace.sm,
          children: [
            if (option.leading != null)
              IconTheme(
                data: IconThemeData(
                  size: AppIconSize.inline,
                  color: selected ? skin.accentText : skin.textSecondary,
                ),
                child: option.leading!,
              ),
            Expanded(
              child: _buildOptionLabelArea(
                skin,
                option,
                selected: selected,
                foreground: foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 菜单动画：淡入 + 从锚点方向生长
  ///
  /// 生长方向跟随菜单实际方位（由 [PopupOverlayPlacement] 提供）：
  /// - 菜单在锚点下方 → 从菜单顶边（贴锚点）向下生长
  /// - 菜单在锚点上方 → 从菜单底边（贴锚点）向上生长（从下往上）
  /// - 沉底（上下都不够）→ 从锚点所在高度向外生长（锚点 = 触发组件位置）
  ///
  /// 用 [Transform.scale]（绘制层变换，不改布局尺寸）替代 SizeTransition /
  /// Align(heightFactor)：布局尺寸始终是菜单完整尺寸 → 浮层定位稳定，
  /// 不会出现动画结束偏移、收纳时偏移回去；也无 ClipRect 裁剪阴影问题
  Widget _dropdownAnimation(
    BuildContext context,
    Animation<double> animation,
    Widget child,
    PopupOverlayPlacement? placement,
  ) {
    // 展开 / 收起用 easeOutCubic：末段收得慢，更接近「面板落定」而不是匀速弹开
    double eased() =>
        Curves.easeOutCubic.transform(animation.value.clamp(0.0, 1.0));
    return FadeTransition(
      opacity: animation,
      child: AnimatedBuilder(
        // 监听动画每帧重建 Transform（不改变布局尺寸，定位稳定）
        animation: animation,
        builder: (context, child) => Transform.scale(
          scaleY: eased(),
          alignment: _growthAlignment(placement),
          child: child,
        ),
        child: child,
      ),
    );
  }

  /// 计算生长锚点：根据菜单与锚点的实际位置关系决定生长方向
  Alignment _growthAlignment(PopupOverlayPlacement? placement) {
    if (placement == null) return Alignment.topCenter;
    final menuTop = placement.position.dy;
    final menuBottom = menuTop + placement.childSize.height;
    final anchorBottom = placement.anchorRect.bottom;
    // 菜单在锚点下方：贴锚点的是菜单顶边 → 从顶边向下生长
    if (anchorBottom <= menuTop) return Alignment.topCenter;
    // 菜单在锚点上方：贴锚点的是菜单底边 → 从底边向上生长（从下往上）
    if (anchorBottom >= menuBottom) return Alignment.bottomCenter;
    // 沉底（锚点在菜单范围内）：从锚点所在高度向外生长
    final ratio = ((anchorBottom - menuTop) / placement.childSize.height).clamp(
      0.0,
      1.0,
    );
    return Alignment(0, ratio * 2 - 1);
  }

  // ------------------------------------------------------------------
  // Build
  // ------------------------------------------------------------------

  String get label {
    // 自定义文本构建器：返回非 null 则覆盖默认展示
    final custom = widget.textBuilder?.call(controller);
    if (custom != null) return custom;

    // 多选：空集 = 不限；否则显示已选数量
    if (_multiSelection) {
      if (selectValues.isEmpty) return widget.hintText;
      return (context.maybeL10n ?? AppL10n.current).vsSelectedCountBadge(selectValues.length);
    }
    if (selectValue == null) return widget.hintText;
    final DropdownOption<T> o = widget.options.firstWhere(
      (o) => selectValue == o.value,
      orElse: () =>
          DropdownOption<T>(value: selectValue as T, label: widget.hintText),
    );
    return o.label;
  }

  @override
  Widget build(BuildContext context) {
    final head =
        widget.headBuilder?.call(context, controller) ??
        _buildHead(cuSkinOf(context), AppColors.of(context));

    return PopupOverlay(
      controller: _popupController,
      animation: _dropdownAnimation,
      positionDelegate: const _DropdownPositionDelegate(gap: 4),
      animationDuration: const Duration(milliseconds: 200),
      // 关闭菜单的瞬间立即复位箭头与外框高亮
      onDismissStart: _onDismissStart,
      onClose: () {
        // 点击外部 / Esc 关闭时同步状态
        if (mounted && expanded) {
          expanded = false;
          _activeIndex = -1;
          arrowController.reverse();
          _hoverChange();
          setState(() {});
        }
      },

      dismissOnScrollOutside: true,
      dismissOnAnchorTap: false,
      consumeTapOutside: widget.consumeTapOutside,
      overlayChildBuilder: (context, anchorRect) =>
          _buildMenu(context, anchorRect.width),
      child: head,
    );
  }

  /// 头部展示区：默认单行；带 [headSubtitle] / [headHint] 时叠第二行、挂 HintLayer
  ///
  /// 不传这两个参数时返回单行 AnimatedSwitcher
  Widget _buildHeadLabelArea(BuildContext context, CuSkin skin) {
    final labelSwitcher = AnimatedSwitcher(
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      duration: const Duration(milliseconds: 200),
      layoutBuilder: (oldChild, children) {
        return Stack(
          alignment: Alignment.centerLeft,
          children: [?oldChild, ...children],
        );
      },
      child: Text(
        label,
        key: ValueKey(label),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        // 光学行高：汉字墨迹正好落在行盒中心，行盒在头部里居中
        style: _opticalLabelStyle(
          context,
          selectValue == null ? skin.textTertiary : skin.textPrimary,
        ),
      ),
    );
    final subtitle = widget.headSubtitle;
    final hint = widget.headHint;
    final labelTrailing = widget.headTrailing;
    if (subtitle == null && hint == null && labelTrailing == null) {
      return labelSwitcher;
    }
    Widget firstLine = labelSwitcher;
    if (labelTrailing != null) {
      firstLine = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: labelSwitcher),
          const SizedBox(width: CuSpace.xs),
          labelTrailing,
        ],
      );
    }
    Widget area = firstLine;
    if (subtitle != null) {
      area = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          firstLine,
          _DynamicEllipsisText(
            subtitle,
            style: CuType.caption.copyWith(color: skin.textTertiary),
          ),
        ],
      );
    }
    if (hint != null) area = HintLayer(hint: hint, child: area);
    return area;
  }

  /// 内置头部：文本 + 自定义区 + 箭头；悬停 / 展开的底色与描边走 140ms 过渡
  Widget _buildHead(CuSkin skin, AppColors colors) {
    final radius = BorderRadius.circular(CuRadius.controlOuter);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onExit: (_) {
        setState(() {
          onHover = false;
          _hoverChange();
        });
      },
      onEnter: (_) {
        setState(() {
          onHover = true;
          _hoverChange();
        });
      },
      child: AnimatedBuilder(
        animation: _headTransition,
        builder: (context, _) {
          final fill = _headFill(skin);
          final border = _headBorder(skin);
          final borderWidth = _headBorderWidth();
          _lastHeadFill = fill;
          _lastHeadBorder = border;
          _lastHeadBorderWidth = borderWidth;
          return CuPressable(
            onTap: _toggle,
            borderRadius: radius,
            backgroundColor: fill,
            hoverColor: skin.hoverOn(skin.sunken),
            pressedColor: skin.pressedOn(skin.sunken),
            rippleColor: colors.splash,
            child: SizedBox(
              width: widget.width,
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: CuSpace.md,
                      vertical: 9,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _buildHeadLabelArea(context, skin),
                        ),
                        // 头部自定义区：位于下拉图标左侧
                        if (widget.headExtra case final headExtra?) ...[
                          const SizedBox(width: CuSpace.sm),
                          headExtra,
                        ],
                        RotationTransition(
                          turns: turns,
                          child: Icon(
                            CuIcons.chevronDown,
                            color: skin.textSecondary,
                            size: AppIconSize.item,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // 描边画在最上层：宽度在 1 / 2 之间过渡也不挤动内容
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: radius,
                          border: Border.all(
                            color: border,
                            width: borderWidth,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Color _headFill(CuSkin skin) {
    final target = expanded ? skin.accentTint : skin.sunken;
    if (!_headTransition.isAnimating) return target;
    final t = _headTransitionCurve.transform(_headTransition.value);
    return Color.lerp(_fromHeadFill ?? target, target, t) ?? target;
  }

  Color _headBorder(CuSkin skin) {
    // 与 CuTextField 家族同一状态模型：悬停只叠填充层，描边保持控件常态色；
    // 只有展开 / 聚焦才换强调色描边（避免同一工具栏里搜索框与下拉框悬停表现分叉）
    final target = expanded ? skin.accent : skin.controlBorder;
    if (!_headTransition.isAnimating) return target;
    final t = _headTransitionCurve.transform(_headTransition.value);
    return Color.lerp(_fromHeadBorder ?? target, target, t) ?? target;
  }

  double _headBorderWidth() {
    final target = expanded
        ? AppBorderWidth.emphasis
        : AppBorderWidth.hairline;
    if (!_headTransition.isAnimating) return target;
    final t = _headTransitionCurve.transform(_headTransition.value);
    final from = _fromHeadBorderWidth ?? target;
    return from + (target - from) * t;
  }
}

/// 下拉定位策略：
/// 1. 优先显示在锚点下方
/// 2. 下方没空间 → 显示在锚点上方
/// 3. 上下都不够（菜单比屏幕高）→ 沉底（菜单底边贴屏幕底部）
class _DropdownPositionDelegate extends PopupOverlayPositionDelegate {
  final double gap;

  const _DropdownPositionDelegate({required this.gap});

  @override
  Offset getPosition({
    required Rect anchorRect,
    required Offset? position,
    required Size overlaySize,
    required Size childSize,
    required EdgeInsets padding,
  }) {
    var left = anchorRect.left;
    var top = anchorRect.bottom + gap;

    // 1. 优先下方
    if (top + childSize.height > overlaySize.height - padding.bottom) {
      // 2. 下方放不下 → 上方
      top = anchorRect.top - childSize.height - gap;
      // 3. 上方也放不下（菜单比屏幕高）→ 沉底
      if (top < padding.top) {
        top = overlaySize.height - padding.bottom - childSize.height;
      }
    }
    // 水平收拢：菜单比锚点宽时限制在屏幕内
    if (left + childSize.width > overlaySize.width - padding.right) {
      left = overlaySize.width - padding.right - childSize.width;
    }

    left = left
        .clamp(
          padding.left,
          math.max(
            padding.left,
            overlaySize.width - padding.right - childSize.width,
          ),
        )
        .toDouble();
    top = top
        .clamp(
          padding.top,
          math.max(
            padding.top,
            overlaySize.height - padding.bottom - childSize.height,
          ),
        )
        .toDouble();

    return Offset(left, top);
  }

  @override
  bool shouldReposition(PopupOverlayPositionDelegate oldDelegate) =>
      oldDelegate is! _DropdownPositionDelegate || oldDelegate.gap != gap;
}
/// 第二行文字的动态省略：按**真实可用宽度**决定是否省略
///
/// - 放得下：原样显示完整文字（一个字符都不少）
/// - 放不下：头尾省略，保留开头（如盘符）与结尾（如 java.exe）
///
/// 只有传入 subtitle / headSubtitle 时才会用到；单行默认路径仍是普通 `Text`
class _DynamicEllipsisText extends StatelessWidget {
  const _DynamicEllipsisText(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    // 与 Text 实际渲染一致：先并上 DefaultTextStyle（字体族等），否则 TextPainter
    // 会用测试默认字体把宽度算大，明明放得下也会提前省略
    final effectiveStyle = DefaultTextStyle.of(context).style.merge(style);
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        if (!maxWidth.isFinite) {
          return Text(text, maxLines: 1, softWrap: false, style: effectiveStyle);
        }
        final painter = TextPainter(
          text: TextSpan(text: text, style: effectiveStyle),
          textDirection: TextDirection.ltr,
          textScaler: textScaler,
          maxLines: 1,
        )..layout();
        final fits = painter.width <= maxWidth;
        painter.dispose();
        return Text(
          fits
              ? text
              : _middleEllipsisText(text, effectiveStyle, textScaler, maxWidth),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.clip,
          style: effectiveStyle,
        );
      },
    );
  }
}

/// 头尾省略：优先保住结尾（文件名），再用二分找能放下的最长开头
String _middleEllipsisText(
  String text,
  TextStyle style,
  TextScaler textScaler,
  double maxWidth,
) {
  if (text.isEmpty) return text;
  double widthOf(String value) {
    final painter = TextPainter(
      text: TextSpan(text: value, style: style),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  if (widthOf(text) <= maxWidth) return text;
  const ellipsis = '…';
  final separators = <int>[
    for (var i = 0; i < text.length; i++)
      if (text[i] == r'\' || text[i] == '/') i,
  ];
  final basenameIndex = separators.isEmpty ? -1 : separators.last;
  var tail = basenameIndex >= 0 ? text.substring(basenameIndex + 1) : text;
  if (separators.length >= 2) {
    final withParent = text.substring(separators[separators.length - 2] + 1);
    if (widthOf('$ellipsis$withParent') <= maxWidth * 0.65) {
      tail = withParent;
    }
  }
  if (tail.isEmpty) tail = text.substring(text.length - 1);

  var best = '$ellipsis$tail';
  var lo = 1;
  var hi = text.length - tail.length - 1;
  while (lo <= hi) {
    final head = (lo + hi) ~/ 2;
    final candidate = '${text.substring(0, head)}$ellipsis$tail';
    if (widthOf(candidate) <= maxWidth) {
      best = candidate;
      lo = head + 1;
    } else {
      hi = head - 1;
    }
  }
  return best;
}
