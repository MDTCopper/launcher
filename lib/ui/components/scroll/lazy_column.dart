import 'dart:math' as math;

import 'package:copper_launcher/ui/components/animation/stage_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

/// 视口感知的 Box 级懒加载弹性容器；支持纵向与横向，可置于任意外层 [Scrollable] 内
///
/// 向上查找与 [direction] 主轴一致的最近 [ScrollableState]：
/// - 命中同向滚动容器时，仅对可见区与两端 [cacheExtent] 缓冲区内的索引调用 [itemBuilder]，
///   缓冲区外用精确主轴尺寸的 [SizedBox] 占位，保持外层卡片外饰与滚动条总长稳定
/// - 未命中同向滚动容器（如外层无滚动，或横向组件放在纵向滚动中）时，自动降级为全量 [Flex]
class CuLazyFlex extends StatefulWidget {
  const CuLazyFlex({
    super.key,
    required this.direction,
    required this.itemCount,
    required this.itemBuilder,
    this.crossAxisAlignment = CrossAxisAlignment.stretch,
    this.itemExtent,
    this.estimatedItemExtent = 64.0,
    this.spacing = 0.0,
    this.cacheExtent = 300.0,
    this.dividerBuilder,
    this.itemKeyBuilder,
    this.cacheKey,
  }) : assert(itemCount >= 0),
       assert(itemExtent == null || itemExtent > 0),
       assert(estimatedItemExtent > 0),
       assert(spacing >= 0),
       assert(cacheExtent >= 0);

  /// 主轴方向；纵向匹配纵向滚动，横向匹配横向滚动
  final Axis direction;

  /// 子项总数
  final int itemCount;

  /// 子项构建器；仅对当前可见区与缓冲区内的索引调用
  final IndexedWidgetBuilder itemBuilder;

  /// 副轴对齐方式
  final CrossAxisAlignment crossAxisAlignment;

  /// 固定主轴尺寸；传入后总长与可见索引均为 O(1) 精确计算
  final double? itemExtent;

  /// 不定长模式下的预估主轴尺寸；仅在 [itemExtent] 为 null 时生效
  final double estimatedItemExtent;

  /// 相邻子项间距；传入 [dividerBuilder] 时需与分割线主轴尺寸一致
  final double spacing;

  /// 视口两端额外预加载的缓冲像素
  final double cacheExtent;

  /// 可选行间 / 列间分割线构建器
  final IndexedWidgetBuilder? dividerBuilder;

  /// 可选稳定 Key 生成器；未传时默认按索引生成
  final Key Function(int index)? itemKeyBuilder;

  /// 不定长模式下的尺寸缓存标识；变化时清空已测尺寸缓存
  final Object? cacheKey;

  @override
  State<CuLazyFlex> createState() => _CuLazyFlexState();
}

/// 纵向 Box 级懒加载列容器；[CuLazyFlex] 的纵向便捷封装
class CuLazyColumn extends StatelessWidget {
  const CuLazyColumn({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.crossAxisAlignment = CrossAxisAlignment.stretch,
    this.itemExtent,
    this.estimatedItemExtent = 64.0,
    this.spacing = 0.0,
    this.cacheExtent = 300.0,
    this.dividerBuilder,
    this.itemKeyBuilder,
    this.cacheKey,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final CrossAxisAlignment crossAxisAlignment;
  final double? itemExtent;
  final double estimatedItemExtent;
  final double spacing;
  final double cacheExtent;
  final IndexedWidgetBuilder? dividerBuilder;
  final Key Function(int index)? itemKeyBuilder;
  final Object? cacheKey;

  @override
  Widget build(BuildContext context) {
    return CuLazyFlex(
      direction: Axis.vertical,
      itemCount: itemCount,
      itemBuilder: itemBuilder,
      crossAxisAlignment: crossAxisAlignment,
      itemExtent: itemExtent,
      estimatedItemExtent: estimatedItemExtent,
      spacing: spacing,
      cacheExtent: cacheExtent,
      dividerBuilder: dividerBuilder,
      itemKeyBuilder: itemKeyBuilder,
      cacheKey: cacheKey,
    );
  }
}

/// 横向 Box 级懒加载行容器；[CuLazyFlex] 的横向便捷封装
class CuLazyRow extends StatelessWidget {
  const CuLazyRow({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.itemExtent,
    this.estimatedItemExtent = 120.0,
    this.spacing = 0.0,
    this.cacheExtent = 300.0,
    this.dividerBuilder,
    this.itemKeyBuilder,
    this.cacheKey,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final CrossAxisAlignment crossAxisAlignment;
  final double? itemExtent;
  final double estimatedItemExtent;
  final double spacing;
  final double cacheExtent;
  final IndexedWidgetBuilder? dividerBuilder;
  final Key Function(int index)? itemKeyBuilder;
  final Object? cacheKey;

  @override
  Widget build(BuildContext context) {
    return CuLazyFlex(
      direction: Axis.horizontal,
      itemCount: itemCount,
      itemBuilder: itemBuilder,
      crossAxisAlignment: crossAxisAlignment,
      itemExtent: itemExtent,
      estimatedItemExtent: estimatedItemExtent,
      spacing: spacing,
      cacheExtent: cacheExtent,
      dividerBuilder: dividerBuilder,
      itemKeyBuilder: itemKeyBuilder,
      cacheKey: cacheKey,
    );
  }
}

class _CuLazyFlexState extends State<CuLazyFlex> with WidgetsBindingObserver {
  ScrollableState? _scrollable;
  ScrollPosition? _scrollPosition;

  /// 本容器起点在外层同向滚动内容坐标系中的绝对主轴坐标
  double? _anchorInScroll;

  /// 上一次参与窗口计算时的视口主轴尺寸与容器副轴尺寸；变化时重新校准
  double? _lastViewportExtent;
  double? _lastCrossExtent;

  /// 当前挂载的子项闭区间；[_lastIndex] < [_firstIndex] 表示尚未初始化或空列表
  int _firstIndex = 0;
  int _lastIndex = -1;

  /// 当前视口真正可见的首项索引；用于不定长模式下判断尺寸校正是否发生在视口前侧
  int _firstVisibleIndex = 0;

  /// 不定长模式下的已测量主轴尺寸缓存表
  List<double?> _measuredExtents = <double?>[];
  final Map<int, double> _pendingMeasurements = <int, double>{};

  /// 纯内部滚动 / 视口校准期间复用的子项缓存；外部更新时清空
  final Map<int, Widget> _itemCache = <int, Widget>{};

  bool _postFrameScheduled = false;
  bool _measurementsScheduled = false;

  /// 挂载或重置缓存后是否发生过真实滚动；仅滚动之后才对视口前侧的实测差值做滚动补偿，
  /// 避免页内分项切回恢复大偏移时把首帧实测差值误叠加到 scrollPixels 导致跳到底部
  bool _hasScrolledSinceReset = false;

  bool get _isVertical => widget.direction == Axis.vertical;
  bool get _isFixedExtent => widget.itemExtent != null;

  double _mainOffset(Offset offset) => _isVertical ? offset.dy : offset.dx;
  double _mainSize(Size size) => _isVertical ? size.height : size.width;
  double _crossSize(Size size) => _isVertical ? size.width : size.height;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncMeasuredList(reset: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 显式订阅窗口尺寸，窗口缩放时确保触发重建与视口重新校准
    MediaQuery.maybeSizeOf(context);
    _attachMatchingScrollable();
    _ensureInitialRange();
    _schedulePostFrameCalibration();
  }

  @override
  void didUpdateWidget(covariant CuLazyFlex oldWidget) {
    super.didUpdateWidget(oldWidget);
    _itemCache.clear();
    final axisChanged = oldWidget.direction != widget.direction;
    if (axisChanged) {
      _attachMatchingScrollable();
    }
    final resetCache =
        axisChanged ||
        oldWidget.cacheKey != widget.cacheKey ||
        oldWidget.itemExtent != widget.itemExtent ||
        oldWidget.estimatedItemExtent != widget.estimatedItemExtent;
    if (resetCache) {
      _hasScrolledSinceReset = false;
    }
    if (resetCache || oldWidget.itemCount != widget.itemCount) {
      _syncMeasuredList(reset: resetCache);
      _clampActiveRange();
    }
    if (widget.itemCount > 0 && (_lastIndex < _firstIndex || axisChanged)) {
      _firstIndex = 0;
      _lastIndex = -1;
      _ensureInitialRange();
    }
    _schedulePostFrameCalibration();
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    _schedulePostFrameCalibration();
  }

  @override
  void dispose() {
    _itemCache.clear();
    WidgetsBinding.instance.removeObserver(this);
    _scrollPosition?.removeListener(_handleScroll);
    super.dispose();
  }

  void _syncMeasuredList({required bool reset}) {
    if (_isFixedExtent) {
      _measuredExtents = const <double?>[];
      _pendingMeasurements.clear();
      return;
    }
    if (reset) {
      _measuredExtents = List<double?>.filled(
        widget.itemCount,
        null,
        growable: true,
      );
      _pendingMeasurements.clear();
      return;
    }
    if (_measuredExtents.length < widget.itemCount) {
      _measuredExtents.addAll(
        List<double?>.filled(widget.itemCount - _measuredExtents.length, null),
      );
    } else if (_measuredExtents.length > widget.itemCount) {
      _measuredExtents.removeRange(widget.itemCount, _measuredExtents.length);
    }
    _pendingMeasurements.removeWhere((index, _) => index >= widget.itemCount);
  }

  void _clampActiveRange() {
    if (widget.itemCount <= 0) {
      _firstIndex = 0;
      _lastIndex = -1;
      _firstVisibleIndex = 0;
      return;
    }
    final maxIndex = widget.itemCount - 1;
    if (_firstIndex > maxIndex) _firstIndex = maxIndex;
    if (_lastIndex > maxIndex) _lastIndex = maxIndex;
    if (_lastIndex < _firstIndex) _lastIndex = _firstIndex;
    if (_firstVisibleIndex > maxIndex) _firstVisibleIndex = maxIndex;
  }

  void _attachMatchingScrollable() {
    final nextScrollable = _findMatchingScrollable(context);
    final nextPosition = nextScrollable?.position;
    if (nextScrollable == _scrollable && nextPosition == _scrollPosition) {
      return;
    }
    _scrollPosition?.removeListener(_handleScroll);
    _scrollable = nextScrollable;
    _scrollPosition = nextPosition;
    _anchorInScroll = null;
    _hasScrolledSinceReset = false;
    _scrollPosition?.addListener(_handleScroll);
  }

  /// 向上查找最近的同向 [ScrollableState]，方向不符时返回 null 以触发降级全量渲染
  ScrollableState? _findMatchingScrollable(BuildContext context) {
    ScrollableState? found;
    context.visitAncestorElements((element) {
      if (element is StatefulElement && element.state is ScrollableState) {
        final state = element.state as ScrollableState;
        if (axisDirectionToAxis(state.axisDirection) == widget.direction) {
          found = state;
          return false;
        }
      }
      return true;
    });
    return found;
  }

  /// 首帧未完成布局前按保守窗口初始化，避免首帧闪白
  void _ensureInitialRange() {
    if (widget.itemCount <= 0) {
      _firstIndex = 0;
      _lastIndex = -1;
      return;
    }
    if (_scrollable == null) {
      _firstIndex = 0;
      _lastIndex = widget.itemCount - 1;
      _firstVisibleIndex = 0;
      return;
    }
    if (_lastIndex >= _firstIndex) return;

    final windowSize = MediaQuery.maybeSizeOf(context);
    final fallbackViewport = windowSize != null
        ? _mainSize(windowSize)
        : 800.0;
    final viewportExtent =
        (_scrollPosition != null && _scrollPosition!.hasViewportDimension)
        ? _scrollPosition!.viewportDimension
        : fallbackViewport;
    final estimateStride =
        (widget.itemExtent ?? widget.estimatedItemExtent) + widget.spacing;
    final initialCount = ((viewportExtent + widget.cacheExtent) / estimateStride)
        .ceil()
        .clamp(1, widget.itemCount);
    _firstIndex = 0;
    _lastIndex = initialCount - 1;
    _firstVisibleIndex = 0;
  }

  void _schedulePostFrameCalibration() {
    if (_postFrameScheduled) return;
    _postFrameScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _postFrameScheduled = false;
      if (!mounted) return;
      _calibrateAndUpdate();
    });
  }

  bool _measureAnchor() {
    final scrollable = _scrollable;
    final position = _scrollPosition;
    if (scrollable == null ||
        position == null ||
        !position.hasPixels ||
        !position.hasViewportDimension) {
      return false;
    }
    final box = context.findRenderObject();
    final viewportBox = scrollable.context.findRenderObject();
    if (box is! RenderBox ||
        viewportBox is! RenderBox ||
        !box.attached ||
        !viewportBox.attached ||
        !box.hasSize ||
        !viewportBox.hasSize) {
      return false;
    }
    final startInViewport = _mainOffset(
      box.localToGlobal(Offset.zero, ancestor: viewportBox),
    );
    _anchorInScroll = startInViewport + position.pixels;
    _lastViewportExtent = position.viewportDimension;
    return true;
  }

  void _calibrateAndUpdate() {
    if (widget.itemCount <= 0) return;
    if (_scrollable == null) {
      if (_firstIndex != 0 || _lastIndex != widget.itemCount - 1) {
        setState(() {
          _firstIndex = 0;
          _lastIndex = widget.itemCount - 1;
          _firstVisibleIndex = 0;
        });
      }
      return;
    }
    if (!_measureAnchor()) return;
    _updateVisibleRange();
  }

  void _handleScroll() {
    if (!mounted || widget.itemCount <= 0) return;
    _hasScrolledSinceReset = true;
    if (!_measureAnchor() && _anchorInScroll == null) {
      return;
    }
    _updateVisibleRange();
  }

  void _handleLayoutSize(Size size) {
    final cross = _crossSize(size);
    final crossChanged =
        _lastCrossExtent != null && (_lastCrossExtent! - cross).abs() >= 0.5;
    _lastCrossExtent = cross;
    final position = _scrollPosition;
    final viewportChanged =
        position != null &&
        position.hasViewportDimension &&
        (_lastViewportExtent == null ||
            (_lastViewportExtent! - position.viewportDimension).abs() >= 0.5);

    if (crossChanged && !_isFixedExtent) {
      // 副轴尺寸改变会影响不定长子项的折行或纵横比，清空旧尺寸下的测量缓存
      _syncMeasuredList(reset: true);
    }
    if (crossChanged || viewportChanged) {
      _anchorInScroll = null;
      _schedulePostFrameCalibration();
    }
  }

  void _updateVisibleRange() {
    final position = _scrollPosition;
    final anchor = _anchorInScroll;
    if (position == null ||
        anchor == null ||
        !position.hasPixels ||
        !position.hasViewportDimension) {
      return;
    }
    final containerStart = anchor - position.pixels;
    final viewportExtent = position.viewportDimension;
    final visibleStart = math.max(0.0, -containerStart);
    final cacheStart = math.max(0.0, -containerStart - widget.cacheExtent);
    final cacheEnd = math.max(
      cacheStart,
      viewportExtent - containerStart + widget.cacheExtent,
    );

    final (nextFirst, nextLast, nextFirstVisible) = _computeRange(
      cacheStart: cacheStart,
      cacheEnd: cacheEnd,
      visibleStart: visibleStart,
    );

    _firstVisibleIndex = nextFirstVisible;
    if (nextFirst == _firstIndex && nextLast == _lastIndex) return;

    // 避免在布局阶段同步调用 setState
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      _schedulePostFrameCalibration();
      return;
    }
    setState(() {
      _firstIndex = nextFirst;
      _lastIndex = nextLast;
    });
  }

  (int first, int last, int firstVisible) _computeRange({
    required double cacheStart,
    required double cacheEnd,
    required double visibleStart,
  }) {
    final count = widget.itemCount;
    if (count <= 0) return (0, -1, 0);

    if (_isFixedExtent) {
      final stride = widget.itemExtent! + widget.spacing;
      final first = (cacheStart / stride).floor().clamp(0, count - 1);
      final last = (cacheEnd / stride).floor().clamp(first, count - 1);
      final firstVisible = (visibleStart / stride).floor().clamp(0, count - 1);
      return (first, last, firstVisible);
    }

    var offset = 0.0;
    var first = count - 1;
    var firstFound = false;
    var last = count - 1;
    var firstVisible = count - 1;
    var visibleFound = false;

    for (var index = 0; index < count; index++) {
      final itemExtent = _extentOf(index);
      final itemEnd = offset + itemExtent;
      if (!firstFound && itemEnd >= cacheStart) {
        first = index;
        firstFound = true;
      }
      if (!visibleFound && itemEnd >= visibleStart) {
        firstVisible = index;
        visibleFound = true;
      }
      if (offset <= cacheEnd) {
        last = index;
      } else if (firstFound) {
        break;
      }
      offset = itemEnd + widget.spacing;
    }

    if (!firstFound) {
      first = count - 1;
      last = count - 1;
    }
    if (last < first) last = first;
    return (first, last, firstVisible);
  }

  double _extentOf(int index) {
    if (_isFixedExtent) return widget.itemExtent!;
    if (index < _measuredExtents.length) {
      return _measuredExtents[index] ?? widget.estimatedItemExtent;
    }
    return widget.estimatedItemExtent;
  }

  double _leadingSpacerExtent(int first) {
    if (first <= 0) return 0.0;
    if (_isFixedExtent) {
      return first * (widget.itemExtent! + widget.spacing);
    }
    var sum = 0.0;
    for (var index = 0; index < first; index++) {
      sum += _extentOf(index) + widget.spacing;
    }
    return sum;
  }

  double _trailingSpacerExtent(int last) {
    final remaining = widget.itemCount - 1 - last;
    if (remaining <= 0) return 0.0;
    if (_isFixedExtent) {
      return remaining * (widget.itemExtent! + widget.spacing);
    }
    var sum = 0.0;
    for (var index = last + 1; index < widget.itemCount; index++) {
      sum += _extentOf(index) + widget.spacing;
    }
    return sum;
  }

  void _recordMeasuredExtent(int index, double extent) {
    if (_isFixedExtent || index < 0 || index >= widget.itemCount) return;
    final previous = _measuredExtents[index];
    if (previous != null && (previous - extent).abs() < 0.5) return;
    _pendingMeasurements[index] = extent;
    if (_measurementsScheduled) return;
    _measurementsScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measurementsScheduled = false;
      if (!mounted) return;
      _applyPendingMeasurements();
    });
  }

  void _applyPendingMeasurements() {
    if (_pendingMeasurements.isEmpty) return;
    var beforeDelta = 0.0;
    var changed = false;

    for (final entry in _pendingMeasurements.entries) {
      final index = entry.key;
      final measured = entry.value;
      if (index < 0 || index >= _measuredExtents.length) continue;
      final previous = _measuredExtents[index] ?? widget.estimatedItemExtent;
      final delta = measured - previous;
      if (delta.abs() < 0.5) continue;
      _measuredExtents[index] = measured;
      changed = true;
      if (index < _firstVisibleIndex) {
        beforeDelta += delta;
      }
    }
    _pendingMeasurements.clear();
    if (!changed) return;

    // 仅在非退场态且挂载/重置后发生过滚动时补偿视口前侧实测差值，避免切回大偏移页面时被推到底部
    final position = _scrollPosition;
    final isExitingStage = StageScope.maybeOf(context)?.overlayTimeline != null;
    if (_hasScrolledSinceReset &&
        !isExitingStage &&
        beforeDelta.abs() >= 0.5 &&
        position != null &&
        position.hasPixels &&
        position.pixels > 0) {
      final adjusted = math.max(0.0, position.pixels + beforeDelta);
      position.correctPixels(adjusted);
    }
    _measureAnchor();
    setState(() {
      final anchor = _anchorInScroll;
      if (position != null &&
          anchor != null &&
          position.hasPixels &&
          position.hasViewportDimension) {
        final containerStart = anchor - position.pixels;
        final visibleStart = math.max(0.0, -containerStart);
        final cacheStart = math.max(0.0, -containerStart - widget.cacheExtent);
        final cacheEnd = math.max(
          cacheStart,
          position.viewportDimension - containerStart + widget.cacheExtent,
        );
        final (nextFirst, nextLast, nextFirstVisible) = _computeRange(
          cacheStart: cacheStart,
          cacheEnd: cacheEnd,
          visibleStart: visibleStart,
        );
        _firstIndex = nextFirst;
        _lastIndex = nextLast;
        _firstVisibleIndex = nextFirstVisible;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.itemCount <= 0) {
      _itemCache.clear();
      return const SizedBox.shrink();
    }

    final maxIndex = widget.itemCount - 1;
    final first = _firstIndex.clamp(0, maxIndex);
    final last = (_lastIndex < first ? first : _lastIndex).clamp(
      first,
      maxIndex,
    );
    _itemCache.removeWhere((index, _) => index < first || index > last);
    final leadingSpacer = _leadingSpacerExtent(first);
    final trailingSpacer = _trailingSpacerExtent(last);

    return _CuLazyLayoutObserver(
      onLayoutSize: _handleLayoutSize,
      child: Flex(
        direction: widget.direction,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: widget.crossAxisAlignment,
        children: [
          if (leadingSpacer > 0) _buildSpacer(leadingSpacer),
          for (var index = first; index <= last; index++) ...[
            _buildItem(context, index),
            if (index < last) _buildSeparator(context, index),
          ],
          if (trailingSpacer > 0) _buildSpacer(trailingSpacer),
        ],
      ),
    );
  }

  Widget _buildSpacer(double extent) =>
      _isVertical ? SizedBox(height: extent) : SizedBox(width: extent);

  Widget _buildItem(BuildContext context, int index) {
    final cached = _itemCache[index];
    if (cached != null) return cached;

    final key = widget.itemKeyBuilder?.call(index) ?? ValueKey<int>(index);
    final child = widget.itemBuilder(context, index);
    final built = _isFixedExtent
        ? KeyedSubtree(key: key, child: child)
        : KeyedSubtree(
            key: key,
            child: _CuLazyItemMeasurer(
              direction: widget.direction,
              onExtentMeasured: (extent) =>
                  _recordMeasuredExtent(index, extent),
              child: child,
            ),
          );
    _itemCache[index] = built;
    return built;
  }

  Widget _buildSeparator(BuildContext context, int index) {
    if (widget.dividerBuilder != null) {
      return KeyedSubtree(
        key: ValueKey<String>('cu-lazy-sep-$index'),
        child: widget.dividerBuilder!(context, index),
      );
    }
    if (widget.spacing > 0) {
      return _buildSpacer(widget.spacing);
    }
    return const SizedBox.shrink();
  }
}

/// 轻量尺寸上报包装；在布局完成后把主轴真实尺寸回传给不定长模式下的 [CuLazyFlex]
class _CuLazyItemMeasurer extends SingleChildRenderObjectWidget {
  const _CuLazyItemMeasurer({
    required this.direction,
    required this.onExtentMeasured,
    required super.child,
  });

  final Axis direction;
  final ValueChanged<double> onExtentMeasured;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderCuLazyItemMeasurer(
      direction: direction,
      onExtentMeasured: onExtentMeasured,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderCuLazyItemMeasurer renderObject,
  ) {
    renderObject
      ..direction = direction
      ..onExtentMeasured = onExtentMeasured;
  }
}

class _RenderCuLazyItemMeasurer extends RenderProxyBox {
  _RenderCuLazyItemMeasurer({
    required this.direction,
    required this.onExtentMeasured,
  });

  Axis direction;
  ValueChanged<double> onExtentMeasured;
  double? _lastExtent;

  @override
  void performLayout() {
    super.performLayout();
    final extent = direction == Axis.vertical ? size.height : size.width;
    if (_lastExtent == null || (_lastExtent! - extent).abs() >= 0.5) {
      _lastExtent = extent;
      onExtentMeasured(extent);
    }
  }
}

/// 布局尺寸与外层视口尺寸变化感知包装；窗口缩放或侧栏切宽时触发视口重校准
class _CuLazyLayoutObserver extends SingleChildRenderObjectWidget {
  const _CuLazyLayoutObserver({
    required this.onLayoutSize,
    required super.child,
  });

  final ValueChanged<Size> onLayoutSize;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderCuLazyLayoutObserver(onLayoutSize: onLayoutSize);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderCuLazyLayoutObserver renderObject,
  ) {
    renderObject.onLayoutSize = onLayoutSize;
  }
}

class _RenderCuLazyLayoutObserver extends RenderProxyBox {
  _RenderCuLazyLayoutObserver({required this.onLayoutSize});

  ValueChanged<Size> onLayoutSize;

  @override
  void performLayout() {
    super.performLayout();
    onLayoutSize(size);
  }
}
