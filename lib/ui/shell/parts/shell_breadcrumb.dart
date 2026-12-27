import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_stable_text.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/util/route/route_trail.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';

/// 顶栏「路由线路」：从根到当前的整条路由栈
///
/// 空间充足时完整展开；放不下时按 Windows 地址栏方式从前向后折叠进 `···`，
/// 永远优先保住当前路由，点击 `···` 用全局 [ContextMenu] 弹出整条路由列表一键跳转
class ShellBreadcrumb {
  const ShellBreadcrumb(
    this.label, {
    this.onTap,
    this.tag,
    this.boxed = false,
    this.icon,
    this.current = false,
    this.menuOptions = const [],
  });

  final String label;

  /// 可点跳转；[boxed] 为 true 时忽略
  final VoidCallback? onTap;

  /// 跟在名称后面的小字，如版本 tag / 资源名
  final String? tag;

  /// 页面内路由：框起来；带 [menuOptions] 时可点击弹出段内换段菜单
  final bool boxed;

  /// 可选前置图标
  final IconData? icon;

  /// 当前所在页；页面内分项跟在它后面，不能靠「最后一段」判断
  final bool current;

  /// 页内分段下拉切换项（非空时 [boxed] 胶囊带下拉箭头，点击弹出切换菜单）
  final List<PageTopBarSectionOption> menuOptions;

  String get fullText => tag == null || tag!.isEmpty ? label : '$label $tag';
}

/// 顶栏路由路径条（Windows 地址栏风格 `···` 折叠 + 推入 / 吸收动效）
///
/// 行为要点：
/// - 变更检测覆盖 [ShellBreadcrumb.label] / [ShellBreadcrumb.tag] /
///   [ShellBreadcrumb.boxed] / [ShellBreadcrumb.current] / [ShellBreadcrumb.icon]
/// - 空间不足时按整段折叠前缀进 `···`（稳态绝不出现半截裁剪）；带页内 [boxed] 分项时，
///   当前路由优先级高于页内分项，极窄时优先收起分项，仍放不下则保留 `···` 并对当前路由做省略号截断
/// - 点击 `···` 复用项目 [ContextMenu.showBelow] 展示完整路由栈，按钮本身无激活态
/// - 路由或 tag 变化时播放淡入淡出与滑入/吸收过渡；仅窗口宽度变化时跳过动画瞬时重排
class ShellBreadcrumbBar extends StatefulWidget {
  const ShellBreadcrumbBar({super.key, required this.crumbs, this.fadeColor});

  final List<ShellBreadcrumb> crumbs;

  /// 兼容保留参数（折叠式布局无需边缘滚动渐隐）
  final Color? fadeColor;

  @override
  State<ShellBreadcrumbBar> createState() => _ShellBreadcrumbBarState();
}

/// 单个面包屑的完整视觉签名（精准感知 label / tag / boxed / current / icon 变化）
@immutable
class _CrumbSignature {
  const _CrumbSignature({
    required this.label,
    required this.tag,
    required this.boxed,
    required this.current,
    required this.icon,
    required this.hasMenu,
  });

  factory _CrumbSignature.from(ShellBreadcrumb crumb) => _CrumbSignature(
    label: crumb.label,
    tag: crumb.tag,
    boxed: crumb.boxed,
    current: crumb.current,
    icon: crumb.icon,
    hasMenu: crumb.menuOptions.isNotEmpty,
  );

  final String label;
  final String? tag;
  final bool boxed;
  final bool current;
  final IconData? icon;
  final bool hasMenu;

  @override
  bool operator ==(Object other) =>
      other is _CrumbSignature &&
      other.label == label &&
      other.tag == tag &&
      other.boxed == boxed &&
      other.current == current &&
      other.icon == icon &&
      other.hasMenu == hasMenu;

  @override
  int get hashCode => Object.hash(label, tag, boxed, current, icon, hasMenu);
}

/// 某次布局测量后的折叠快照
class _BreadcrumbLayout {
  const _BreadcrumbLayout({
    required this.crumbs,
    required this.showEllipsis,
    required this.visibleIndices,
    required this.naturalWidths,
    required this.tailMaxWidth,
    required this.currentIndex,
  });

  final List<ShellBreadcrumb> crumbs;
  final bool showEllipsis;
  final List<int> visibleIndices;
  final List<double> naturalWidths;

  /// 仅当单个幸存段仍超出可用宽时非空，用于对该段做省略号限宽
  final double? tailMaxWidth;
  final int currentIndex;

  double widthFor(int index) {
    final natural = naturalWidths[index];
    if (tailMaxWidth != null &&
        visibleIndices.length == 1 &&
        visibleIndices.first == index) {
      return math.min(natural, tailMaxWidth!);
    }
    return natural;
  }

  bool isCurrent(int index) => index == currentIndex;
}

class _ShellBreadcrumbBarState extends State<ShellBreadcrumbBar>
    with SingleTickerProviderStateMixin {
  static const Duration _transitionDuration = Duration(milliseconds: 200);
  static const double _slideOffset = 10;

  static const double _leadingPadding = AppSpacing.related;
  static const double _trailingPadding = AppSpacing.group;
  static const double _separatorIconSize = 14;
  static const double _separatorGap = AppSpacing.inline;
  static const double _separatorSlotWidth =
      _separatorIconSize + _separatorGap * 2;
  static const double _ellipsisButtonWidth = 28;
  static const double _ellipsisButtonHeight = 26;
  static const double _itemHorizontalPadding = 8;
  static const double _itemVerticalPadding = 2;
  static const double _boxedHorizontalPadding = 8;
  static const double _boxedVerticalPadding = 1;
  static const double _itemInnerSpacing = 4;
  static const double _routeIconSize = 14;
  static const double _boxedIconSize = 12;

  static const TextStyle _crumbStyle = TextStyle(
    fontSize: 14,
    height: 20 / 14,
  );
  static const TextStyle _tagStyle = TextStyle(
    fontSize: 11,
    height: 14 / 11,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.3,
  );

  late final AnimationController _transitionController = AnimationController(
    vsync: this,
    duration: _transitionDuration,
    value: 1.0,
  );

  bool _menuOpenedBySelf = false;
  int _menuGeneration = 0;

  List<_CrumbSignature> _signatures = const [];
  _BreadcrumbLayout? _fromLayout;
  _BreadcrumbLayout? _toLayout;
  double? _lastAvailableWidth;

  /// 本次更新来自路由 / tag 变化（需播动画），区别于单纯的窗口改宽（跳过动画）
  bool _pendingRouteAnimation = false;
  bool _isSyncingLayout = false;

  @override
  void initState() {
    super.initState();
    _signatures = _signaturesOf(widget.crumbs);
    _transitionController.addStatusListener(_handleTransitionStatus);
  }

  @override
  void didUpdateWidget(covariant ShellBreadcrumbBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextSignatures = _signaturesOf(widget.crumbs);
    if (!listEquals(_signatures, nextSignatures)) {
      _signatures = nextSignatures;
      _pendingRouteAnimation = true;
      _dismissOwnMenuAfterFrame();
    } else if (_toLayout != null) {
      // 签名未变但外部可能刷新了 onTap 闭包，静默更新引用
      _toLayout = _BreadcrumbLayout(
        crumbs: widget.crumbs,
        showEllipsis: _toLayout!.showEllipsis,
        visibleIndices: _toLayout!.visibleIndices,
        naturalWidths: _toLayout!.naturalWidths,
        tailMaxWidth: _toLayout!.tailMaxWidth,
        currentIndex: _toLayout!.currentIndex,
      );
    }
  }

  @override
  void dispose() {
    if (_menuOpenedBySelf && ContextMenu.isShowing) {
      _menuOpenedBySelf = false;
      ContextMenu.dismiss(immediate: true);
    }
    _transitionController
      ..removeStatusListener(_handleTransitionStatus)
      ..dispose();
    super.dispose();
  }

  static List<_CrumbSignature> _signaturesOf(List<ShellBreadcrumb> crumbs) =>
      crumbs.map(_CrumbSignature.from).toList(growable: false);

  void _handleTransitionStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && _fromLayout != null) {
      if (_isSyncingLayout) {
        _fromLayout = null;
        return;
      }
      setState(() => _fromLayout = null);
    }
  }

  void _dismissOwnMenuAfterFrame() {
    if (!_menuOpenedBySelf) return;
    _menuOpenedBySelf = false;
    final generation = ++_menuGeneration;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (generation == _menuGeneration && ContextMenu.isShowing) {
        ContextMenu.dismiss(immediate: true);
      }
    });
  }

  void _openContextMenu(BuildContext buttonContext) {
    final crumbs = _toLayout?.crumbs ?? widget.crumbs;
    if (crumbs.isEmpty) return;
    final currentIndex = _currentIndexOf(crumbs);
    final entries = <ContextMenuEntry>[
      for (var index = 0; index < crumbs.length; index++)
        if (crumbs[index].boxed)
          ContextMenuAction(
            label: crumbs[index].fullText,
            icon: crumbs[index].icon,
            enabled: false,
          )
        else
          ContextMenuAction(
            label: crumbs[index].fullText,
            icon: crumbs[index].icon,
            checked: index == currentIndex,
            enabled: index != currentIndex && crumbs[index].onTap != null,
            onSelected: index != currentIndex ? crumbs[index].onTap : null,
          ),
    ];

    final generation = ++_menuGeneration;
    _menuOpenedBySelf = true;
    ContextMenu.showBelow(
      context: buttonContext,
      entries: entries,
      relocateOnReopen: false,
    ).whenComplete(() {
      if (generation == _menuGeneration) {
        _menuOpenedBySelf = false;
      }
    });
  }

  int _currentIndexOf(List<ShellBreadcrumb> crumbs) {
    for (var index = crumbs.length - 1; index >= 0; index--) {
      if (crumbs[index].current) return index;
    }
    for (var index = crumbs.length - 1; index >= 0; index--) {
      if (!crumbs[index].boxed) return index;
    }
    return crumbs.length - 1;
  }

  double _measureTextWidth(
    BuildContext context,
    String text,
    TextStyle style,
  ) {
    final defaultStyle = DefaultTextStyle.of(context).style;
    final painter = TextPainter(
      text: TextSpan(text: text, style: defaultStyle.merge(style)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    // 向上取整并留 1px 抗锯齿余量，防止子像素舍入导致文字意外触发省略号
    final width = painter.width.ceilToDouble() + 1;
    painter.dispose();
    return width;
  }

  /// 精确测量每个面包屑的自然占用宽度（不含前置分隔符）
  List<double> _measureNaturalWidths(
    BuildContext context,
    List<ShellBreadcrumb> crumbs,
  ) {
    return List<double>.generate(crumbs.length, (index) {
      final crumb = crumbs[index];
      if (crumb.boxed) {
        var width = _boxedHorizontalPadding * 2 + 2;
        if (crumb.icon != null) {
          width += _boxedIconSize + _itemInnerSpacing;
        }
        width += _measureTextWidth(context, crumb.label, _tagStyle);
        if (crumb.tag != null && crumb.tag!.isNotEmpty) {
          width +=
              _itemInnerSpacing +
              _measureTextWidth(context, crumb.tag!, _tagStyle);
        }
        if (crumb.menuOptions.isNotEmpty) {
          width += _itemInnerSpacing + _boxedIconSize;
        }
        return width;
      }

      // 路由段使用 CuStableText（以 w600 定宽），测量同样按 w600 算确保严丝合缝
      var width = _itemHorizontalPadding * 2;
      if (crumb.icon != null) {
        width += _routeIconSize + _itemInnerSpacing;
      }
      width += _measureTextWidth(
        context,
        crumb.label,
        _crumbStyle.copyWith(fontWeight: FontWeight.w600),
      );
      if (crumb.tag != null && crumb.tag!.isNotEmpty) {
        width +=
            _itemInnerSpacing +
            _measureTextWidth(context, crumb.tag!, _tagStyle);
      }
      return width;
    }, growable: false);
  }

  /// 计算折叠布局：
  /// 1. 放得下就全展开（无 `···`）
  /// 2. 放不下优先把当前页之前的历史路由从左往右整节收进 `···`
  /// 3. 若仍放不下，按「当前页优先级大于页内 boxed 分项」收起尾部分项
  /// 4. 极端窄宽下保底留住 `···`（若有其他段）并对当前页做省略号截断
  _BreadcrumbLayout _computeLayout(
    BuildContext context,
    List<ShellBreadcrumb> crumbs,
    double availableWidth,
  ) {
    final count = crumbs.length;
    final currentIndex = _currentIndexOf(crumbs);
    final naturalWidths = _measureNaturalWidths(context, crumbs);
    final budget = math.max(
      0.0,
      availableWidth - _leadingPadding - _trailingPadding,
    );

    double widthForRange(List<int> indices, {required bool withEllipsis}) {
      var total = 0.0;
      if (withEllipsis) {
        total += _ellipsisButtonWidth + _separatorSlotWidth;
      }
      for (var position = 0; position < indices.length; position++) {
        if (position > 0) total += _separatorSlotWidth;
        total += naturalWidths[indices[position]];
      }
      return total;
    }

    // 1. 整条完整放下
    final allIndices = List<int>.generate(count, (index) => index);
    if (widthForRange(allIndices, withEllipsis: false) <= budget) {
      return _BreadcrumbLayout(
        crumbs: crumbs,
        showEllipsis: false,
        visibleIndices: allIndices,
        naturalWidths: naturalWidths,
        tailMaxWidth: null,
        currentIndex: currentIndex,
      );
    }

    // 2. 从左往右把历史前缀整节折进 `···`，尽量保留当前页与尾部分项
    for (var start = 1; start <= currentIndex; start++) {
      final candidate = [
        for (var index = start; index < count; index++) index,
      ];
      if (widthForRange(candidate, withEllipsis: true) <= budget) {
        return _BreadcrumbLayout(
          crumbs: crumbs,
          showEllipsis: true,
          visibleIndices: candidate,
          naturalWidths: naturalWidths,
          tailMaxWidth: null,
          currentIndex: currentIndex,
        );
      }
    }

    // 3. 当前页 + 尾部分项仍放不下：当前页优先级大于页内分项，从尾端依次收起分项
    for (var end = count - 2; end >= currentIndex; end--) {
      final candidate = [
        for (var index = currentIndex; index <= end; index++) index,
      ];
      final needEllipsis = currentIndex > 0 || end < count - 1;
      if (widthForRange(candidate, withEllipsis: needEllipsis) <= budget) {
        return _BreadcrumbLayout(
          crumbs: crumbs,
          showEllipsis: needEllipsis,
          visibleIndices: candidate,
          naturalWidths: naturalWidths,
          tailMaxWidth: null,
          currentIndex: currentIndex,
        );
      }
    }

    // 4. 极端窄宽兜底：整条顶栏连最新当前页都放不下；若存在其他段则保底显示 `···`，
    //    剩余宽度全部给当前页做省略号截断，绝不溢出
    final needEllipsis = count > 1;
    final reserved = needEllipsis
        ? (_ellipsisButtonWidth + _separatorSlotWidth)
        : 0.0;
    final tailBudget = math.max(0.0, budget - reserved);
    return _BreadcrumbLayout(
      crumbs: crumbs,
      showEllipsis: needEllipsis,
      visibleIndices: [currentIndex],
      naturalWidths: naturalWidths,
      tailMaxWidth: tailBudget,
      currentIndex: currentIndex,
    );
  }

  /// 对比新旧路由栈，返回相同路由前缀长度（同槽位且同 label/boxed 视为同一段，仅 tag 变化也算同段）
  int _commonRoutePrefix(
    List<ShellBreadcrumb> previous,
    List<ShellBreadcrumb> next,
  ) {
    final limit = math.min(previous.length, next.length);
    var prefix = 0;
    while (prefix < limit &&
        previous[prefix].label == next[prefix].label &&
        previous[prefix].boxed == next[prefix].boxed) {
      prefix++;
    }
    return prefix;
  }

  /// 同步计算目标布局：窗口改宽直接瞬变，路由 / tag 变化则启动统一动效
  void _syncLayout(BuildContext context, double availableWidth) {
    if (widget.crumbs.isEmpty) {
      _fromLayout = null;
      _toLayout = null;
      _lastAvailableWidth = availableWidth;
      _pendingRouteAnimation = false;
      return;
    }

    final widthChanged =
        _lastAvailableWidth != null &&
        (availableWidth - _lastAvailableWidth!).abs() > 0.5;
    _lastAvailableWidth = availableWidth;

    final nextLayout = _computeLayout(context, widget.crumbs, availableWidth);

    // 首次渲染：直接落位不播动画
    if (_toLayout == null) {
      _toLayout = nextLayout;
      _fromLayout = null;
      _pendingRouteAnimation = false;
      _transitionController.value = 1.0;
      return;
    }

    // 窗口宽度变化：直接按新宽度瞬变落位，不拿旧宽度快照播动画
    if (widthChanged) {
      _isSyncingLayout = true;
      try {
        _fromLayout = null;
        _transitionController.stop();
        _transitionController.value = 1.0;
      } finally {
        _isSyncingLayout = false;
      }
      _toLayout = nextLayout;
      _pendingRouteAnimation = false;
      return;
    }

    // 路由或 tag 变化：以旧布局为起点、新布局为终点启动同步动效
    if (_pendingRouteAnimation) {
      _pendingRouteAnimation = false;
      _fromLayout = _toLayout;
      _toLayout = nextLayout;
      _transitionController.forward(from: 0.0);
      return;
    }

    // 常规重建（主题 / 回调更新）：保持当前目标布局同步
    _toLayout = nextLayout;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.crumbs.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        _syncLayout(context, availableWidth);
        final target = _toLayout;
        if (target == null) return const SizedBox.shrink();

        return SizedBox(
          width: availableWidth,
          child: ClipRect(
            child: Padding(
              padding: const EdgeInsets.only(
                left: _leadingPadding,
                right: _trailingPadding,
              ),
              child: AnimatedBuilder(
                animation: _transitionController,
                builder: (context, _) {
                  final from = _fromLayout;
                  if (from == null || _transitionController.value >= 0.999) {
                    return _buildStaticBar(context, target);
                  }
                  final raw = _transitionController.value;
                  final motion = Curves.easeOutCubic.transform(raw);
                  final fadeIn = const Interval(
                    0.12,
                    1.0,
                    curve: Curves.easeOut,
                  ).transform(raw);
                  final fadeOut =
                      1.0 -
                      const Interval(
                        0.0,
                        0.85,
                        curve: Curves.easeIn,
                      ).transform(raw);
                  return OverflowBox(
                    minWidth: 0,
                    maxWidth: double.infinity,
                    alignment: Alignment.centerLeft,
                    child: _buildTransitionBar(
                      context,
                      from: from,
                      to: target,
                      motion: motion,
                      fadeIn: fadeIn,
                      fadeOut: fadeOut,
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  /// 稳态面包屑条（无动画进行时）
  Widget _buildStaticBar(BuildContext context, _BreadcrumbLayout layout) {
    final children = <Widget>[];
    if (layout.showEllipsis) {
      children.add(_buildEllipsisButton(context));
    }
    for (
      var position = 0;
      position < layout.visibleIndices.length;
      position++
    ) {
      final index = layout.visibleIndices[position];
      final needsSeparator = layout.showEllipsis || position > 0;
      children.add(
        _buildSegmentWidget(
          context,
          layout: layout,
          index: index,
          withSeparator: needsSeparator,
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: children,
    );
  }

  /// 路由 / tag 变化过渡条（无回弹，纯平滑滑入/吸收 + 清晰淡入淡出）：
  /// - 根切换：简洁整体交叉淡入淡出
  /// - 同根栈变化 / tag 变化：
  ///   左端被挤出的前序段整体滑入 `···` 隧道并淡出（或从 `···` 滑出淡入），
  ///   右端新段从旧段右侧长出淡入（或退出时缩回旧段淡出），同槽状态变化平滑交叉淡变且不改变占位宽
  Widget _buildTransitionBar(
    BuildContext context, {
    required _BreadcrumbLayout from,
    required _BreadcrumbLayout to,
    required double motion,
    required double fadeIn,
    required double fadeOut,
  }) {
    final commonPrefix = _commonRoutePrefix(from.crumbs, to.crumbs);

    // 根路由直接切换（如切侧边主导航）：整体交叉淡入淡出
    if (commonPrefix == 0) {
      return Stack(
        alignment: Alignment.centerLeft,
        children: [
          IgnorePointer(
            child: Opacity(
              opacity: fadeOut.clamp(0.0, 1.0),
              child: _buildStaticBar(context, from),
            ),
          ),
          Opacity(
            opacity: fadeIn.clamp(0.0, 1.0),
            child: _buildStaticBar(context, to),
          ),
        ],
      );
    }

    final children = <Widget>[];

    // 1. 隧道入口 `···`：常驻 / 展开淡入 / 收起淡出
    if (from.showEllipsis && to.showEllipsis) {
      children.add(_buildEllipsisButton(context));
    } else if (!from.showEllipsis && to.showEllipsis) {
      children.add(
        _buildTunnelSlot(
          factor: motion,
          opacity: fadeIn,
          slideDx: -_slideOffset * (1.0 - motion),
          child: _buildEllipsisButton(context),
        ),
      );
    } else if (from.showEllipsis && !to.showEllipsis) {
      children.add(
        IgnorePointer(
          child: _buildTunnelSlot(
            factor: 1.0 - motion,
            opacity: fadeOut,
            slideDx: -_slideOffset * motion,
            child: _buildEllipsisButton(context),
          ),
        ),
      );
    }

    final fromSet = from.visibleIndices.toSet();
    final toSet = to.visibleIndices.toSet();
    final fromFirst = from.visibleIndices.first;
    final toFirst = to.visibleIndices.first;

    // 2. 左侧被压入 `···` 隧道的前序段（微幅左移 + 淡出，同时收拢占位宽）
    for (final index in from.visibleIndices) {
      if (index >= commonPrefix) break;
      if (index < toFirst) {
        final needsSeparator = from.showEllipsis || index > fromFirst;
        children.add(
          IgnorePointer(
            child: _buildTunnelSlot(
              factor: 1.0 - motion,
              opacity: fadeOut,
              slideDx: -_slideOffset * motion,
              child: _buildSegmentWidget(
                context,
                layout: from,
                index: index,
                withSeparator: needsSeparator,
              ),
            ),
          ),
        );
      }
    }

    // 3. 左侧从 `···` 隧道中显现出来的前序段（微幅右移 + 淡入，同时展开占位宽）
    for (final index in to.visibleIndices) {
      if (index >= commonPrefix) break;
      if (index < fromFirst) {
        final needsSeparator = to.showEllipsis || index > toFirst;
        children.add(
          _buildTunnelSlot(
            factor: motion,
            opacity: fadeIn,
            slideDx: -_slideOffset * (1.0 - motion),
            child: _buildSegmentWidget(
              context,
              layout: to,
              index: index,
              withSeparator: needsSeparator,
            ),
          ),
        );
      }
    }

    // 4. 共同可见的稳定段：
    //    - 仅 isCurrent 变化（宽度完全一致）：不套估算宽度 SizedBox，直接原位 Stack 交叉淡变，
    //      杜绝后续段（如「默认文件夹」）被估算余量向右推开又跳回的问题
    //    - 真正发生宽度变化（如 tag 变长短 / 截断宽度变化）：平滑插值宽度 + 交叉淡变
    for (final index in to.visibleIndices) {
      if (index >= commonPrefix) break;
      if (!fromSet.contains(index)) continue;
      final oldNeedsSep = from.showEllipsis || index > fromFirst;
      final newNeedsSep = to.showEllipsis || index > toFirst;
      final oldCrumb = from.crumbs[index];
      final newCrumb = to.crumbs[index];
      final oldWidth =
          from.widthFor(index) + (oldNeedsSep ? _separatorSlotWidth : 0);
      final newWidth =
          to.widthFor(index) + (newNeedsSep ? _separatorSlotWidth : 0);
      final widthDiffers =
          (oldWidth - newWidth).abs() > 0.5 ||
          oldCrumb.tag != newCrumb.tag ||
          oldCrumb.icon != newCrumb.icon;
      final styleOnlyChanged =
          !widthDiffers && from.isCurrent(index) != to.isCurrent(index);

      if (!widthDiffers && !styleOnlyChanged) {
        children.add(
          _buildSegmentWidget(
            context,
            layout: to,
            index: index,
            withSeparator: newNeedsSep,
          ),
        );
      } else if (styleOnlyChanged) {
        children.add(
          Stack(
            alignment: Alignment.centerLeft,
            children: [
              IgnorePointer(
                child: Opacity(
                  opacity: fadeOut.clamp(0.0, 1.0),
                  child: _buildSegmentWidget(
                    context,
                    layout: from,
                    index: index,
                    withSeparator: oldNeedsSep,
                  ),
                ),
              ),
              Opacity(
                opacity: fadeIn.clamp(0.0, 1.0),
                child: _buildSegmentWidget(
                  context,
                  layout: to,
                  index: index,
                  withSeparator: newNeedsSep,
                ),
              ),
            ],
          ),
        );
      } else {
        final lerpedWidth = lerpDouble(oldWidth, newWidth, motion)!;
        children.add(
          SizedBox(
            width: lerpedWidth,
            child: ClipRect(
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  IgnorePointer(
                    child: OverflowBox(
                      minWidth: 0,
                      maxWidth: double.infinity,
                      alignment: Alignment.centerLeft,
                      child: Opacity(
                        opacity: fadeOut.clamp(0.0, 1.0),
                        child: _buildSegmentWidget(
                          context,
                          layout: from,
                          index: index,
                          withSeparator: oldNeedsSep,
                        ),
                      ),
                    ),
                  ),
                  OverflowBox(
                    minWidth: 0,
                    maxWidth: double.infinity,
                    alignment: Alignment.centerLeft,
                    child: Opacity(
                      opacity: fadeIn.clamp(0.0, 1.0),
                      child: _buildSegmentWidget(
                        context,
                        layout: to,
                        index: index,
                        withSeparator: newNeedsSep,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }
    }

    // 5. 右侧新旧尾段：压栈长出淡入、弹栈吸收淡出、同槽替换平滑交叉淡变
    final exitingTail = [
      for (final index in from.visibleIndices)
        if (index >= commonPrefix ||
            (index < commonPrefix && !toSet.contains(index) && index > toFirst))
          index,
    ];
    final enteringTail = [
      for (final index in to.visibleIndices)
        if (index >= commonPrefix ||
            (index < commonPrefix &&
                !fromSet.contains(index) &&
                index > fromFirst))
          index,
    ];

    if (exitingTail.length == 1 &&
        enteringTail.length == 1 &&
        exitingTail.first == enteringTail.first) {
      final oldIdx = exitingTail.first;
      final newIdx = enteringTail.first;
      final oldNeedsSep = from.showEllipsis || oldIdx > fromFirst;
      final newNeedsSep = to.showEllipsis || newIdx > toFirst;
      final oldWidth =
          from.widthFor(oldIdx) + (oldNeedsSep ? _separatorSlotWidth : 0);
      final newWidth =
          to.widthFor(newIdx) + (newNeedsSep ? _separatorSlotWidth : 0);
      children.add(
        SizedBox(
          width: lerpDouble(oldWidth, newWidth, motion)!,
          child: ClipRect(
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                IgnorePointer(
                  child: OverflowBox(
                    minWidth: 0,
                    maxWidth: double.infinity,
                    alignment: Alignment.centerLeft,
                    child: Opacity(
                      opacity: fadeOut.clamp(0.0, 1.0),
                      child: _buildSegmentWidget(
                        context,
                        layout: from,
                        index: oldIdx,
                        withSeparator: oldNeedsSep,
                      ),
                    ),
                  ),
                ),
                OverflowBox(
                  minWidth: 0,
                  maxWidth: double.infinity,
                  alignment: Alignment.centerLeft,
                  child: Opacity(
                    opacity: fadeIn.clamp(0.0, 1.0),
                    child: _buildSegmentWidget(
                      context,
                      layout: to,
                      index: newIdx,
                      withSeparator: newNeedsSep,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } else if (exitingTail.isNotEmpty && enteringTail.isNotEmpty) {
      // 同时有退场尾段与入场尾段（如尾段换名并追加分项）：叠在同一起点交叉淡变，
      // 避免入场尾段先排在退场尾段右侧、动画结束再突然左跳
      children.add(
        Stack(
          alignment: Alignment.centerLeft,
          children: [
            IgnorePointer(
              child: _buildTailMotionSlot(
                opacity: fadeOut,
                slideDx: -_slideOffset * motion,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final index in exitingTail)
                      _buildSegmentWidget(
                        context,
                        layout: from,
                        index: index,
                        withSeparator: from.showEllipsis || index > fromFirst,
                      ),
                  ],
                ),
              ),
            ),
            _buildTailMotionSlot(
              opacity: fadeIn,
              slideDx: -_slideOffset * (1.0 - motion),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final index in enteringTail)
                    _buildSegmentWidget(
                      context,
                      layout: to,
                      index: index,
                      withSeparator: to.showEllipsis || index > toFirst,
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    } else {
      for (final index in exitingTail) {
        final needsSeparator = from.showEllipsis || index > fromFirst;
        children.add(
          IgnorePointer(
            child: _buildTailMotionSlot(
              opacity: fadeOut,
              slideDx: -_slideOffset * motion,
              child: _buildSegmentWidget(
                context,
                layout: from,
                index: index,
                withSeparator: needsSeparator,
              ),
            ),
          ),
        );
      }
      for (final index in enteringTail) {
        final needsSeparator = to.showEllipsis || index > toFirst;
        children.add(
          _buildTailMotionSlot(
            opacity: fadeIn,
            slideDx: -_slideOffset * (1.0 - motion),
            child: _buildSegmentWidget(
              context,
              layout: to,
              index: index,
              withSeparator: needsSeparator,
            ),
          ),
        );
      }
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: children,
    );
  }

  /// 左侧隧道槽：占位宽平滑收放，内容只做克制小位移（[_slideOffset]）+ 淡入淡出
  Widget _buildTunnelSlot({
    required double factor,
    required double opacity,
    required double slideDx,
    required Widget child,
  }) {
    final clampedFactor = factor.clamp(0.0, 1.0);
    if (clampedFactor <= 0.001) return const SizedBox.shrink();
    return ClipRect(
      child: Align(
        alignment: Alignment.centerLeft,
        widthFactor: clampedFactor,
        child: Transform.translate(
          offset: Offset(slideDx, 0),
          child: Opacity(opacity: opacity.clamp(0.0, 1.0), child: child),
        ),
      ),
    );
  }

  /// 右侧尾段槽：整段轻位移（[_slideOffset]）+ 淡入淡出，不做整段宽度的长距离横扫
  Widget _buildTailMotionSlot({
    required double opacity,
    required double slideDx,
    required Widget child,
  }) {
    final clampedOpacity = opacity.clamp(0.0, 1.0);
    if (clampedOpacity <= 0.001) return const SizedBox.shrink();
    return Transform.translate(
      offset: Offset(slideDx, 0),
      child: Opacity(opacity: clampedOpacity, child: child),
    );
  }

  Widget _buildSeparator(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _separatorGap),
      child: Icon(
        CuIcons.chevronRight,
        size: _separatorIconSize,
        color: colors.itemHint,
      ),
    );
  }

  Widget _buildSegmentWidget(
    BuildContext context, {
    required _BreadcrumbLayout layout,
    required int index,
    required bool withSeparator,
  }) {
    final crumb = layout.crumbs[index];
    final isCurrent = layout.isCurrent(index);
    final isTruncatedTail =
        layout.tailMaxWidth != null &&
        layout.visibleIndices.length == 1 &&
        layout.visibleIndices.first == index;

    Widget item = _BreadcrumbItem(
      item: crumb,
      current: isCurrent,
      crumbStyle: _crumbStyle,
      tagStyle: _tagStyle,
      maxWidth: isTruncatedTail ? layout.tailMaxWidth : null,
    );

    if (isTruncatedTail &&
        layout.naturalWidths[index] > layout.tailMaxWidth! + 0.5) {
      item = HintLayer(
        hint: crumb.fullText,
        preferPosition: HintPosition.bottom,
        child: item,
      );
    }

    if (!withSeparator) return item;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [_buildSeparator(context), item],
    );
  }

  /// 省略入口 `···`：无激活态，点击走全局 [ContextMenu.showBelow] 弹出完整路由列表
  Widget _buildEllipsisButton(BuildContext context) {
    final colors = AppColors.of(context);
    return Builder(
      builder: (buttonContext) => MouseRegion(
        cursor: SystemMouseCursors.click,
        child: CuPressable(
          onTap: () => _openContextMenu(buttonContext),
          hoverColor: colors.highBackgroundOnCard,
          borderRadius: AppRadius.controlShape,
          child: SizedBox(
            width: _ellipsisButtonWidth,
            height: _ellipsisButtonHeight,
            child: Center(
              child: Icon(
                CuIcons.moreHoriz,
                size: AppIconSize.inline,
                color: colors.itemSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BreadcrumbItem extends StatelessWidget {
  const _BreadcrumbItem({
    required this.item,
    required this.current,
    required this.crumbStyle,
    required this.tagStyle,
    this.maxWidth,
  });

  final ShellBreadcrumb item;
  final bool current;
  final TextStyle crumbStyle;
  final TextStyle tagStyle;

  /// 非空时表示空间极端紧凑，需要对该段文字做省略号截断
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final constrained = maxWidth != null;

    if (item.boxed) {
      final hasMenu = item.menuOptions.isNotEmpty;
      Widget boxed = Container(
        padding: const EdgeInsets.symmetric(
          horizontal: _ShellBreadcrumbBarState._boxedHorizontalPadding,
          vertical: _ShellBreadcrumbBarState._boxedVerticalPadding,
        ),
        decoration: BoxDecoration(
          border: Border.all(color: colors.border),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: _ShellBreadcrumbBarState._itemInnerSpacing,
          children: [
            if (item.icon != null)
              Icon(
                item.icon,
                size: _ShellBreadcrumbBarState._boxedIconSize,
                color: colors.itemHint,
              ),
            Flexible(
              fit: FlexFit.loose,
              child: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tagStyle.copyWith(
                  color: (current || hasMenu)
                      ? colors.itemSecondary
                      : colors.itemHint,
                ),
              ),
            ),
            if (item.tag != null && item.tag!.isNotEmpty)
              Flexible(
                fit: FlexFit.loose,
                child: Text(
                  item.tag!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tagStyle.copyWith(color: colors.itemHint),
                ),
              ),
            if (hasMenu)
              Icon(
                CuIcons.chevronDown,
                size: _ShellBreadcrumbBarState._boxedIconSize,
                color: colors.itemSecondary,
              ),
          ],
        ),
      );
      if (hasMenu) {
        final boxedContent = boxed;
        boxed = Builder(
          builder: (buttonContext) => HintLayer(
            hint: (context.maybeL10n ?? AppL10n.current).shellSwitchSection,
            preferPosition: HintPosition.bottom,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: CuPressable(
                key: const ValueKey('shell_breadcrumb_section_switcher'),
                borderRadius: BorderRadius.circular(6),
                hoverColor: colors.highBackgroundOnCard,
                onTap: () => ContextMenu.showBelow(
                  context: buttonContext,
                  relocateOnReopen: false,
                  entries: [
                    for (final option in item.menuOptions)
                      ContextMenuAction(
                        label: option.label,
                        icon: option.icon,
                        checked: option.selected,
                        onSelected: option.onSelected,
                      ),
                  ],
                ),
                child: boxedContent,
              ),
            ),
          ),
        );
      }
      if (constrained) {
        boxed = ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth!),
          child: boxed,
        );
      }
      return boxed;
    }

    final hasTag = item.tag != null && item.tag!.isNotEmpty;
    final labelText = CuStableText(
      item.label,
      style: crumbStyle.copyWith(
        color: current ? colors.itemPrimary : colors.itemSecondary,
        fontWeight: current ? FontWeight.w600 : FontWeight.w500,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    const itemPadding = EdgeInsets.symmetric(
      horizontal: _ShellBreadcrumbBarState._itemHorizontalPadding,
      vertical: _ShellBreadcrumbBarState._itemVerticalPadding,
    );

    // 极端窄宽且带 tag 时：优先保证主名称完整可读，先压缩 tag，实在塞不下再隐藏 tag 把全部空间留给主名称
    var showTag = hasTag;
    var labelNeedsFlex = constrained;
    if (constrained && hasTag) {
      final innerBudget = math.max(
        0.0,
        maxWidth! -
            _ShellBreadcrumbBarState._itemHorizontalPadding * 2 -
            (item.icon != null
                ? _ShellBreadcrumbBarState._routeIconSize +
                      _ShellBreadcrumbBarState._itemInnerSpacing
                : 0),
      );
      final labelPainter = TextPainter(
        text: TextSpan(
          text: item.label,
          style: DefaultTextStyle.of(
            context,
          ).style.merge(crumbStyle.copyWith(fontWeight: FontWeight.w600)),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final labelWidth = labelPainter.width.ceilToDouble() + 1;
      labelPainter.dispose();
      const minTagVisibleWidth = 28.0;
      if (labelWidth +
              _ShellBreadcrumbBarState._itemInnerSpacing +
              minTagVisibleWidth <=
          innerBudget) {
        labelNeedsFlex = false;
        showTag = true;
      } else {
        labelNeedsFlex = true;
        showTag = false;
      }
    }

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: _ShellBreadcrumbBarState._itemInnerSpacing,
      children: [
        if (item.icon != null)
          Icon(
            item.icon,
            size: _ShellBreadcrumbBarState._routeIconSize,
            color: current ? colors.interactive : colors.itemHint,
          ),
        if (labelNeedsFlex)
          Flexible(fit: FlexFit.loose, child: labelText)
        else
          labelText,
        if (showTag)
          if (constrained)
            Flexible(
              fit: FlexFit.loose,
              child: Text(
                item.tag!,
                style: tagStyle.copyWith(
                  color: current ? colors.itemSecondary : colors.itemHint,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            )
          else
            Text(
              item.tag!,
              style: tagStyle.copyWith(
                color: current ? colors.itemSecondary : colors.itemHint,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
      ],
    );

    Widget result;
    if (current || item.onTap == null) {
      result = Padding(padding: itemPadding, child: content);
    } else {
      result = MouseRegion(
        cursor: SystemMouseCursors.click,
        child: CuPressable(
          onTap: item.onTap,
          borderRadius: BorderRadius.circular(6),
          hoverColor: colors.highBackgroundOnCard,
          padding: itemPadding,
          child: content,
        ),
      );
    }

    if (constrained) {
      result = ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth!),
        child: result,
      );
    }
    return result;
  }
}
