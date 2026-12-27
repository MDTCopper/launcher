import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:copper_launcher/ui/components/scroll/scroll_fade_mask.dart';
import 'package:copper_launcher/ui/util/mixin/stateful_mixin.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

///桌面端滚动容器，容纳可滚动组件，使之能通过鼠标滚轮顺滑滚动，必须搭配外部滚动控制器与官方提供的可滚动组件联动(适用于离散型滚轮)
///
///由于必须关闭物理效果，无法拖动界面进行滚动，也无法拖动滚动条，也不能通过触摸板滚动
///
///这里就自行构建了一个滚动条，做了基本的主题适配
class DesktopScrollViewContainer extends StatefulWidget {
  const DesktopScrollViewContainer({
    super.key,
    required this.controller,
    required this.child,

    this.scrollDirection = Axis.vertical,
    this.sensitivity = 1.5,
    this.trackpadSensitivity = 0.33,
    this.scrollbarAlignment,
    this.maxVelocity = 2000,
    this.estimatedMaxScrollExtent,
    this.showScrollbar = true,
    this.fadeMask = false,
    this.fadeSize = ScrollFadeMask.kDefaultFadeSize,
    this.absorbBoundaryScroll = false,
  });

  final Widget child;

  /// 离散滚轮灵敏度
  final double sensitivity;

  /// 触控板灵敏度
  final double trackpadSensitivity;

  final Axis scrollDirection;

  /// 滚动条位置（默认：垂直滚动条在右侧，水平滚动条在底部）
  final AlignmentGeometry? scrollbarAlignment;

  /// 预测最大偏移（惰性列表提供）：滚动条 thumb / 点击 / 拖动用此值计算，
  /// 避免惰性列表 maxScrollExtent 估算（平均外推）导致的跳变
  /// 不传则用 position.maxScrollExtent；到达实际边界时自动重校为实际值
  final double? estimatedMaxScrollExtent;

  /// 触控板惯性速度上限（px/s），<= 0 表示不限速
  /// 速度经 tanh 非线性映射：低速≈真实，高速渐近逼近该值
  final double maxVelocity;

  /// 是否绘制滚动条；关掉后滚轮与触控板照常接管
  final bool showScrollbar;

  /// 是否对内容两端做淡化遮罩；遮罩只包内容，滚动条画在其上层不受影响
  final bool fadeMask;

  /// 淡化遮罩厚度（垂直：高度，水平：宽度）
  final double fadeSize;

  /// 到顶/到底无法继续滚动时，是否依然消费滚轮事件，阻止其冒泡到外层滚动容器
  /// （适用于浮层/下拉菜单等需要与底层页面滚动隔离的场景）
  final bool absorbBoundaryScroll;

  final ScrollController controller;

  @override
  State<StatefulWidget> createState() => _DesktopScrollViewContainerState();
}

class _DesktopScrollViewContainerState extends State<DesktopScrollViewContainer>
    with TickerProviderStateMixin, StatefulMixin {
  static const _kMinThumbHeight = 20.0;
  static const _kFadeDuration = Duration(milliseconds: 300);
  static const _kAutoHideDelay = Duration(seconds: 1);

  late final ScrollController _controller = widget.controller;
  late final AnimationController _fadeController;

  /// 触控板惯性模拟控制器（离手速度 → 减速滑行）
  late final AnimationController _inertiaController;

  /// 仅驱动右侧 / 底部滚动条局部重建，滚动期间不对整个容器树调用 setState
  final ValueNotifier<int> _scrollbarTick = ValueNotifier<int>(0);
  bool _scrollbarMounted = false;

  void _notifyScrollbar() {
    if (!mounted) return;
    _scrollbarTick.value++;
  }

  // 拖拽起点快照；只在点下那一刻锁定鼠标与滚动的换算比例，避免内容总高变化时滑块乱跳
  double _dragStartLocalPos = 0.0;
  double _dragStartScrollPixels = 0.0;
  double _dragScrollPerTrackPx = 0.0;

  // 目标滚动位置
  double _targetOffset = 0.0;

  // 按平台调整滚轮灵敏度
  double get _sensitivity {
    if (Platform.isMacOS) {
      return widget.sensitivity * 40.0;
    }
    return widget.sensitivity;
  }

  bool get _isVertical => widget.scrollDirection == Axis.vertical;

  /// 滚动视图重建那一帧会短暂同时挂着新旧两个 position，这时
  /// [ScrollController.position] 会断言；取不到唯一 position 就当暂不可用处理
  ScrollPosition? get _position {
    final positions = _controller.positions;
    return positions.length == 1 ? positions.single : null;
  }

  // ── 滚动条 hover 时的有效灵敏度（窄区域需要更灵敏）──

  bool get _isScrollbarHovered => isHovered;

  /// 滚动条有效最大偏移：预测优先（稳定），到达实际边界后重校为实际值
  double? _effectiveMax;

  double get _scrollMax =>
      _effectiveMax ??
      widget.estimatedMaxScrollExtent ??
      _position?.maxScrollExtent ??
      0;

  /// 滚轮有效灵敏度：滚动条 hover 时 ×2
  double get _effectiveScrollSensitivity =>
      _sensitivity * (_isScrollbarHovered ? 2 : 1);

  /// 触控板有效灵敏度：滚动条 hover 时 ×2
  double get _effectiveTrackpadSensitivity =>
      widget.trackpadSensitivity * (_isScrollbarHovered ? 2 : 1);

  /// 惯性速度有效上限：滚动条 hover 时 ×2
  double get _effectiveMaxVelocity =>
      widget.maxVelocity * (_isScrollbarHovered ? 2 : 1);

  // 主轴滚动增量（垂直取 dy，水平取 dx）
  double _axisDelta(Offset delta) => _isVertical ? delta.dy : delta.dx;

  // 主轴本地坐标（垂直取 dy，水平取 dx）
  double _axisLocal(Offset local) => _isVertical ? local.dy : local.dx;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: _kFadeDuration,
    );

    // 惯性控制器 value 跟随 Simulation 的真实滚动位置（offset 可能远超 0~1），
    // 必须放开 value 边界，否则被 clamp 到 [0,1] 导致滚动条瞬间回顶
    _inertiaController =
        AnimationController(
            vsync: this,
            lowerBound: double.negativeInfinity,
            upperBound: double.infinity,
          )
          ..addListener(_onInertia)
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed ||
                status == AnimationStatus.dismissed) {
              _targetOffset = _position?.pixels ?? _targetOffset;
            }
          });

    statesController.addListener(_stateUpdate);

    _controller.addListener(_onScroll); //滚轮滚动时显示滚动条

    //帧后回调,监听后续布局更改
    WidgetsBinding.instance.addPostFrameCallback(_listenLayoutChanges);
  }

  //帧回调，监听布局变化
  void _listenLayoutChanges(_) {
    if (!mounted) return;
    _updateScrollMetrics();
    // 持续监听后续布局更新
    WidgetsBinding.instance.addPostFrameCallback(_listenLayoutChanges);
  }

  double _lastMaxScrollExtent = -1;
  void _updateScrollMetrics() {
    final position = _position;
    if (position == null) return;
    final currentMaxExtent = position.maxScrollExtent;
    final needsMount = !_scrollbarMounted && widget.showScrollbar;
    if (currentMaxExtent == _lastMaxScrollExtent && !needsMount) return;

    // 最大偏移变化（如切页换内容）：失效已校准的 _effectiveMax，
    // 让 _scrollMax 回落重新计算，否则沿用冻结旧值会算出错误的 thumb
    _effectiveMax = null;
    _lastMaxScrollExtent = currentMaxExtent;
    final offset = position.pixels;
    if (currentMaxExtent <= 0.0 || offset > currentMaxExtent) {
      _controller.jumpTo(currentMaxExtent);
    }
    // 内容变化（刷新 / 切页）：同步 _targetOffset 到实际位置，
    // 否则停留在最大偏移时刷新，_targetOffset 残留旧最大值，
    // 后续滚轮判定（isMin/isMax、needReverse）错位 → 无法滑动
    _targetOffset = position.pixels;

    if (needsMount) {
      setState(() => _scrollbarMounted = true);
    } else {
      _notifyScrollbar();
    }
  }

  void _stateUpdate() {
    if (!mounted) return;
    if (isDisabled) {
      _fadeController.reverse();
      _notifyScrollbar();
      return;
    }
    if (isDragged || isScrolledUnder || isHovered) {
      _showScrollBar();
    }
    _resetHideTimer();
    _notifyScrollbar();
  }

  // 滚动时仅局部刷新滚动条，不触发整棵内容容器重建
  void _onScroll() {
    if (!mounted) return;
    final position = _position;
    if (position != null) {
      // 越界检测：offset 超过当前最大偏移时自动回弹
      if (position.pixels > position.maxScrollExtent) {
        _controller.jumpTo(position.maxScrollExtent);
        return;
      }
      // 到达实际边界 → 把预测重校为实际值（滚动条对齐；底部内容全构建后精确）
      if (position.pixels >= position.maxScrollExtent - 1 ||
          position.pixels <= position.minScrollExtent + 1) {
        if (_effectiveMax != position.maxScrollExtent) {
          _effectiveMax = position.maxScrollExtent;
        }
      }
    }
    _handleOutScroll();
    _notifyScrollbar();
  }

  @override
  void didUpdateWidget(covariant DesktopScrollViewContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 预测更新（外层 rebuild / 可变列表）：重置重校，重新用新预测
    if (oldWidget.estimatedMaxScrollExtent != widget.estimatedMaxScrollExtent) {
      _effectiveMax = null;
    }
  }

  void _showScrollBar() {
    if (!_fadeController.isForwardOrCompleted) {
      _fadeController.forward();
    }
  }

  Timer? _autoHideTimer;
  void _resetHideTimer() {
    _autoHideTimer?.cancel();
    _autoHideTimer = Timer(_kAutoHideDelay, () {
      if (!isHovered && !isDragged && !isScrolledUnder && mounted) {
        _fadeController.reverse();
      }
    });
  }

  void _handleOutScroll() {
    if (isDragged) return; //不响应拖动
    if (_isInnerScroll) return; //不响应内部滚动
    _targetOffset = _position?.pixels ?? _targetOffset;
    if (!isScrolledUnder) {
      _showScrollBar();
      _resetHideTimer();
    }
  }

  bool _isInnerScroll = false;
  Timer? _innerScrollTimer;

  /// 判断滚轮方向是否还能继续滚动（未到边界）
  bool _canScroll(PointerScrollEvent event) {
    final position = _position;
    if (position == null) return false;
    final raw = _isVertical
        ? event.scrollDelta.dy
        : (event.scrollDelta.dx != 0
              ? event.scrollDelta.dx
              : event.scrollDelta.dy);
    // 既看实际位置也看动画目标位：内层滚轮动画已瞄准边界时，
    // 不再吞掉后续同向滚轮事件，直接放行冒泡给外层滚动容器
    const eps = 0.5;
    if (raw > 0) {
      final effective = _isInnerScroll
          ? max(position.pixels, _targetOffset)
          : position.pixels;
      return effective < position.maxScrollExtent - eps;
    }
    if (raw < 0) {
      final effective = _isInnerScroll
          ? min(position.pixels, _targetOffset)
          : position.pixels;
      return effective > position.minScrollExtent + eps;
    }
    return false;
  }

  void _handleScroll(PointerScrollEvent event) {
    _stopInertia();
    _isInnerScroll = true;
    _innerScrollTimer?.cancel();
    _innerScrollTimer = Timer(const Duration(milliseconds: 300), () {
      _isInnerScroll = false;
    });

    // 鼠标滚轮：垂直列表取 dy；横向列表取 dx，若无水平滚轮（dx=0）则回退到 dy，
    // 让普通鼠标滚轮也能滚动横向内容
    final double rawDelta;
    if (_isVertical) {
      rawDelta = event.scrollDelta.dy;
    } else {
      rawDelta = event.scrollDelta.dx != 0
          ? event.scrollDelta.dx
          : event.scrollDelta.dy;
    }
    final delta = rawDelta * _effectiveScrollSensitivity;
    final position = _position;
    if (position == null) return;
    final minExtent = position.minScrollExtent;
    final maxExtent = position.maxScrollExtent;

    const eps = 0.5;
    final isMin = (_targetOffset <= minExtent + eps && delta <= 0);
    final isMax = (_targetOffset >= maxExtent - eps && delta >= 0);
    if (isMin || isMax) return;

    final currentDelta = (_targetOffset - position.pixels);
    final needReverse = (currentDelta * delta).isNegative;
    if (needReverse) _targetOffset = position.pixels;

    _targetOffset += delta; // 累加偏移
    _targetOffset = _targetOffset.clamp(minExtent, maxExtent);

    _controller.animateTo(
      _targetOffset,
      duration: const Duration(milliseconds: 300),
      curve: Curves.fastEaseInToSlowEaseOut,
    );
  }

  // ── 触控板连续滚动（PanZoom 手势）──

  /// 手势起点的滚动位置（触控板从起点跟随手指，jumpTo 即时跟随）
  double _panZoomOffset = 0.0;

  /// 最近几次触控板滚动的 (缩放后 delta, 时间秒) 样本，用于估算离手速度
  final List<(double, double)> _recentPan = [];

  /// 当前正在处理 PanZoom 手势的容器（嵌套滚动时最内层优先）
  static _DesktopScrollViewContainerState? _panZoomOwner;

  void _handlePanZoomStart(PointerPanZoomStartEvent event) {
    final position = _position;
    if (position == null) return;
    // 不可滚动的内层容器不抢占 PanZoom 所有权
    if (position.maxScrollExtent > position.minScrollExtent) {
      // 嵌套滚动：hit test 从内到外，最内层先收到 start，成为 PanZoom 处理者
      _panZoomOwner ??= this;
    }
    _stopInertia();
    _isInnerScroll = true;
    _recentPan.clear();
    _panZoomOffset = position.pixels;
  }

  void _handlePanZoomUpdate(PointerPanZoomUpdateEvent event) {
    // 嵌套滚动：只有当前处理者响应；owner 被释放（内层到边界）时接管
    if (_panZoomOwner != null && _panZoomOwner != this) return;
    _panZoomOwner ??= this;

    _isInnerScroll = true;
    _innerScrollTimer?.cancel();
    _innerScrollTimer = Timer(const Duration(milliseconds: 300), () {
      _isInnerScroll = false;
    });

    // 触控板：沿主轴移动（垂直：手指下滑 → offset 减小；水平：手指右滑 → offset 减小）
    // 独立于滚轮的 trackpadSensitivity；滚动条 hover 时翻倍
    final delta = _axisDelta(event.panDelta) * _effectiveTrackpadSensitivity;
    final position = _position;
    if (position == null) return;
    final minExtent = position.minScrollExtent;
    final maxExtent = position.maxScrollExtent;

    // 已在边界且继续同向越界：立即释放所有权并清空样本，让外层在同一帧接管
    const eps = 0.5;
    if ((position.pixels <= minExtent + eps && delta > 0) ||
        (position.pixels >= maxExtent - eps && delta < 0)) {
      _panZoomOwner = null;
      _recentPan.clear();
      return;
    }

    _panZoomOffset = (_panZoomOffset - delta).clamp(minExtent, maxExtent);
    // 连续手势走 jumpTo，即时跟随无动画延迟
    _controller.jumpTo(_panZoomOffset);

    // 到边界继续越界滚动 → 释放处理权并清空样本，避免松手时再对边界触发无效惯性
    if ((_panZoomOffset <= minExtent + eps && delta > 0) ||
        (_panZoomOffset >= maxExtent - eps && delta < 0)) {
      _panZoomOwner = null;
      _recentPan.clear();
    }

    // 记录速度样本（缩放后的 delta + 时间秒）
    _recentPan.add((delta, event.timeStamp.inMicroseconds / 1e6));
    if (_recentPan.length > 5) _recentPan.removeAt(0);

    if (!isScrolledUnder) {
      _showScrollBar();
      _resetHideTimer();
      _notifyScrollbar();
    }
  }

  void _handlePanZoomEnd(PointerPanZoomEndEvent event) {
    final wasOwner = _panZoomOwner == this;
    if (wasOwner) _panZoomOwner = null;
    _isInnerScroll = false;
    _targetOffset = _position?.pixels ?? _targetOffset;

    // 仅当前容器仍持有 PanZoom 处理权时才估算速度并启动惯性，
    // 避免已释放给外层的内层容器在离手时重复触发惯性
    double velocity = 0;
    if (wasOwner && _recentPan.length >= 2) {
      final first = _recentPan.first;
      final last = _recentPan.last;
      final dt = last.$2 - first.$2;
      if (dt > 0) {
        double total = 0;
        for (final sample in _recentPan) {
          total += sample.$1;
        }
        velocity = total / dt;
      }
    }
    _recentPan.clear();

    if (wasOwner && velocity != 0) {
      _startInertia(velocity);
    }
  }

  /// 停止惯性模拟（新输入介入时调用）
  void _stopInertia() {
    if (_inertiaController.isAnimating) _inertiaController.stop();
  }

  /// 惯性模拟：离手速度 → ClampingScrollSimulation 减速（到边界拖停）
  void _startInertia(double velocityPxPerSecond) {
    final position = _position;
    if (position == null) return;
    final min = position.minScrollExtent;
    final max = position.maxScrollExtent;
    if (max <= min) return;

    // 速度映射：低速≈真实、高速渐近上限（tanh），避免超速惯性
    final mapped = _mapVelocity(velocityPxPerSecond);
    // 触控板方向：panY 正（手指下滑）→ offset 减小，故取负
    final v = -mapped;
    if (v.abs() < 1) return; // 速度太小不启动

    _inertiaController.animateWith(
      ClampingScrollSimulation(position: position.pixels, velocity: v),
    );
  }

  /// 速度映射函数：`vMax * tanh(v / vMax)`（dart:math 无 tanh，用 exp 等价式）
  ///
  /// - 低速（`v << vMax`）≈ 真实速度
  /// - 高速渐近逼近 [maxVelocity]，不会超速
  /// - [maxVelocity] <= 0 时不限速
  double _mapVelocity(double velocity) {
    final vMax = _effectiveMaxVelocity.abs();
    if (vMax <= 0) return velocity;
    final x = velocity / vMax;
    // tanh(x) = (e^(2x) - 1) / (e^(2x) + 1)；|x| 过大时 exp 溢出，直接趋近 ±1
    if (x.abs() > 10) return velocity.isNegative ? -vMax : vMax;
    final e = exp(2 * x);
    return vMax * (e - 1) / (e + 1);
  }

  void _onInertia() {
    final position = _position;
    if (position == null) return;
    final min = position.minScrollExtent;
    final max = position.maxScrollExtent;
    _controller.jumpTo(_inertiaController.value.clamp(min, max));
  }

  void _handleTrackTap(
    TapUpDetails details,
    double thumbOffset,
    double thumbHeight,
    double trackHeight,
  ) {
    final position = _position;
    if (position == null) return;
    final localPos = _axisLocal(details.localPosition);
    if (localPos >= thumbOffset && localPos <= thumbOffset + thumbHeight) {
      return;
    }
    final maxThumb = trackHeight - thumbHeight;
    if (maxThumb <= 0) return;
    _stopInertia();
    final ratio = ((localPos - thumbHeight / 2) / maxThumb).clamp(0.0, 1.0);
    final target = (ratio * _scrollMax).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    _targetOffset = target;
    _controller.animateTo(
      target,
      duration: const Duration(milliseconds: 300),
      curve: Curves.fastEaseInToSlowEaseOut,
    );
  }

  void _handleDragStart(
    DragStartDetails details,
    double thumbOffset,
    double thumbHeight,
    double trackHeight,
  ) {
    final position = _position;
    if (position == null) return;
    final maxThumb = trackHeight - thumbHeight;
    final maxScroll = _scrollMax;
    if (maxThumb <= 0 || maxScroll <= 0) return;

    _stopInertia();
    final localPos = _axisLocal(details.localPosition);
    final thumbTop = thumbOffset;
    final thumbBottom = thumbTop + thumbHeight;

    statesController.update(WidgetState.dragged, true);
    _dragStartLocalPos = localPos;
    _dragScrollPerTrackPx = maxScroll / maxThumb;

    if (localPos >= thumbTop && localPos <= thumbBottom) {
      _dragStartScrollPixels = position.pixels;
      return;
    }

    // 在轨道空白处按下并直接拖动时，先跳到落点再以当前锁定比例跟拖
    final ratio = ((localPos - thumbHeight / 2) / maxThumb).clamp(0.0, 1.0);
    final target = (ratio * maxScroll).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    _dragStartScrollPixels = target;
    _targetOffset = target;
    _controller.jumpTo(target);
  }

  // 按拖拽起点锁定的比例跟随鼠标偏移滚动，不受途中 maxScrollExtent 跳变干扰
  void _handleDragUpdate(DragUpdateDetails details) {
    final position = _position;
    if (!isDragged || position == null || _dragScrollPerTrackPx <= 0) return;

    final localPos = _axisLocal(details.localPosition);
    final mouseDelta = localPos - _dragStartLocalPos;
    final rawTarget =
        _dragStartScrollPixels + mouseDelta * _dragScrollPerTrackPx;
    _targetOffset = rawTarget.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    _controller.jumpTo(_targetOffset);
  }

  void _handleDragEnd() {
    statesController.update(WidgetState.dragged, false);
    _dragScrollPerTrackPx = 0.0;
  }

  Widget _buildListView() {
    return Listener(
      onPointerSignal: (PointerSignalEvent event) {
        if (event is! PointerScrollEvent) return;
        // 嵌套滚动：内层还能滚时消费事件（resolver 保证只有最内层处理，
        // 外层不响应）；内层到边界时不注册，事件自然冒泡到外层滚动容器
        if (_canScroll(event)) {
          GestureBinding.instance.pointerSignalResolver.register(
            event,
            (e) => _handleScroll(e as PointerScrollEvent),
          );
        } else if (widget.absorbBoundaryScroll) {
          GestureBinding.instance.pointerSignalResolver.register(
            event,
            (_) {},
          );
        }
      },
      // 触控板：Flutter 桌面端（macOS 等）把两指平移发成 PanZoom 手势，
      // 不产生 PointerScrollEvent，需单独处理（连续滚动走 jumpTo 即时跟随）
      onPointerPanZoomStart: _handlePanZoomStart,
      onPointerPanZoomUpdate: _handlePanZoomUpdate,
      onPointerPanZoomEnd: _handlePanZoomEnd,
      child: ScrollConfiguration(
        behavior: const MaterialScrollBehavior().copyWith(
          scrollbars: false,
          physics: const NeverScrollableScrollPhysics(),
        ),
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            // 只响应本容器（depth 0）的滚动，忽略内层嵌套滚动冒泡上来的通知，
            // 避免滚动内层时外层滚动条误显示
            if (n.depth != 0) return false;
            if (n is ScrollStartNotification || n is ScrollUpdateNotification) {
              statesController.update(WidgetState.scrolledUnder, true);
            } else if (n is ScrollEndNotification) {
              statesController.update(WidgetState.scrolledUnder, false);
            }
            return false;
          },
          child: _buildContent(),
        ),
      ),
    );
  }

  /// 内容两端淡化；遮罩只包内容，滚动条画在 Stack 上层所以不被淡化
  Widget _buildContent() {
    if (!widget.fadeMask) return widget.child;
    return ScrollFadeMask(
      controller: _controller,
      scrollDirection: widget.scrollDirection,
      fadeSize: widget.fadeSize,
      child: widget.child,
    );
  }

  Widget _buildScrollBar() {
    final states = statesController.value;
    final theme = Theme.of(context).scrollbarTheme;
    final thumbColor =
        theme.thumbColor?.resolve(states) ?? Colors.grey.shade600;
    final thickness = theme.thickness?.resolve(states) ?? 8;
    final radius = BorderRadius.all(theme.radius ?? Radius.circular(8));
    //final trackVisibility = theme.trackVisibility;//默认可视
    final trackColor =
        theme.trackColor?.resolve(states) ?? Colors.grey.shade600.withAlpha(85);
    final trackBorderColor = theme.trackBorderColor?.resolve(states);

    final isVertical = _isVertical;
    // 滚动条位置：默认垂直在右侧、水平在底部，可覆盖
    final alignment =
        widget.scrollbarAlignment ??
        (isVertical ? Alignment.centerRight : Alignment.bottomCenter);

    return Align(
      alignment: alignment,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final position = _position;
          if (position == null) return const SizedBox.shrink();
          // 如果最大偏移量为0，内容未溢出，不显示滚动条
          final maxScroll = _scrollMax;
          if (maxScroll <= 0) {
            if (isDragged) statesController.update(WidgetState.dragged, false);
            if (isHovered) statesController.update(WidgetState.hovered, false);
            return FadeTransition(
              opacity: _fadeController,
              child: Container(
                width: isVertical ? thickness : constraints.maxWidth,
                height: isVertical ? constraints.maxHeight : thickness,
                decoration: BoxDecoration(
                  color: thumbColor,
                  borderRadius: radius,
                ),
              ),
            );
          }

          // 主轴尺寸（垂直=高，水平=宽），内容总长 = 滚出 + 可见
          final mainSize = isVertical
              ? constraints.maxHeight
              : constraints.maxWidth;
          final contentSize = maxScroll + mainSize;

          // 滑块主轴尺寸按比例缩放不低于最小值
          final thumbRatio = mainSize / contentSize;
          final thumbMain = max(thumbRatio * mainSize, _kMinThumbHeight);

          final currentScroll = position.pixels;
          final scrollRatio = (currentScroll / maxScroll).clamp(0.0, 1.0);

          // 滑块主轴位置
          final maxThumbOffset = max(0.0, mainSize - thumbMain);
          final thumbOffset = scrollRatio * maxThumbOffset;

          // 拖拽与点击均只接受鼠标设备，触控板双指不触发拖拽（走 PanZoom 滚动分支）
          final Widget dragArea = RawGestureDetector(
            behavior: HitTestBehavior.translucent,
            gestures: {
              TapGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                    () => TapGestureRecognizer(
                      supportedDevices: const {PointerDeviceKind.mouse},
                    ),
                    (instance) {
                      instance.onTapUp = (details) {
                        _handleTrackTap(details, thumbOffset, thumbMain, mainSize);
                      };
                    },
                  ),
              if (isVertical)
                VerticalDragGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      VerticalDragGestureRecognizer
                    >(
                      () => VerticalDragGestureRecognizer()
                        ..dragStartBehavior = DragStartBehavior.down
                        ..supportedDevices = {PointerDeviceKind.mouse},
                      (instance) {
                        instance
                          ..onStart = (details) {
                            _handleDragStart(
                              details,
                              thumbOffset,
                              thumbMain,
                              mainSize,
                            );
                          }
                          ..onUpdate = _handleDragUpdate
                          ..onEnd = (_) {
                            _handleDragEnd();
                          }
                          ..onCancel = _handleDragEnd;
                      },
                    )
              else
                HorizontalDragGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      HorizontalDragGestureRecognizer
                    >(
                      () => HorizontalDragGestureRecognizer()
                        ..dragStartBehavior = DragStartBehavior.down
                        ..supportedDevices = {PointerDeviceKind.mouse},
                      (instance) {
                        instance
                          ..onStart = (details) {
                            _handleDragStart(
                              details,
                              thumbOffset,
                              thumbMain,
                              mainSize,
                            );
                          }
                          ..onUpdate = _handleDragUpdate
                          ..onEnd = (_) {
                            _handleDragEnd();
                          }
                          ..onCancel = _handleDragEnd;
                      },
                    ),
            },
            child: FadeTransition(
              opacity: _fadeController,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.fastOutSlowIn,
                width: isVertical ? thickness : mainSize,
                height: isVertical ? mainSize : thickness,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: trackColor,
                    borderRadius: radius,
                    border: trackBorderColor == null
                        ? null
                        : Border.all(color: trackBorderColor),
                  ),
                  child: Align(
                    alignment: isVertical
                        ? Alignment.topCenter
                        : Alignment.centerLeft,
                    child: Padding(
                      padding: isVertical
                          ? EdgeInsets.only(top: thumbOffset)
                          : EdgeInsets.only(left: thumbOffset),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: thumbColor,
                          borderRadius: radius,
                        ),
                        child: SizedBox(
                          width: isVertical ? thickness : thumbMain,
                          height: isVertical ? thumbMain : thickness,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );

          return MouseRegion(
            onEnter: (_) => statesController.update(WidgetState.hovered, true),
            onExit: (_) => statesController.update(WidgetState.hovered, false),
            // 滚动条上也支持离散滚轮滚动：走 pointerSignalResolver 避免双滚，
            // 且滑到尽头时不再注册处理，让外层容器自然接管
            child: Listener(
              onPointerSignal: (PointerSignalEvent event) {
                if (event is! PointerScrollEvent) return;
                if (_canScroll(event)) {
                  GestureBinding.instance.pointerSignalResolver.register(
                    event,
                    (PointerSignalEvent e) =>
                        _handleScroll(e as PointerScrollEvent),
                  );
                } else if (widget.absorbBoundaryScroll) {
                  GestureBinding.instance.pointerSignalResolver.register(
                    event,
                    (_) {},
                  );
                }
              },
              child: dragArea,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      // passthrough：约束透传给 ListView，Stack 尺寸 = 内容；
      // expand 会在无界约束（shrinkWrap 上下文，如模块内）下崩溃；
      // 页面级有界约束下 ListView 默认撑满，行为不变
      fit: StackFit.passthrough,
      children: [
        _buildListView(),
        // 滚动条用 Positioned.fill 覆盖、不参与 Stack 尺寸计算：
        // Align 在松散约束下会撑满 constraints.biggest（如下拉菜单
        // maxHeight 封顶 200）→ 把整个 Stack 撑成 200、菜单莫名变高；
        // 页面级紧约束下两者结果一致，行为不变
        if (_position != null && widget.showScrollbar)
          Positioned.fill(
            child: ListenableBuilder(
              listenable: _scrollbarTick,
              builder: (context, _) => _buildScrollBar(),
            ),
          ),
      ],
    );
  }

  @override
  void dispose() {
    // 手势中途卸载：静态 owner 还指着已销毁的 State，下一个实例就抢不到处理权
    if (_panZoomOwner == this) _panZoomOwner = null;
    _controller.removeListener(_onScroll);
    statesController.removeListener(_stateUpdate);
    _autoHideTimer?.cancel();
    _innerScrollTimer?.cancel();
    _fadeController.dispose();
    _inertiaController.dispose();
    _scrollbarTick.dispose();
    super.dispose();
  }
}

/// 独立自绘桌面滚动条：与 [DesktopScrollViewContainer] 共用同一套视觉主题、
/// 悬停加宽、鼠标拖拽、滚轮转发与自动隐藏逻辑
///
/// 适合把滚动条独立贴到整页最右缘（如宽布局有侧边栏、或列表外层带内边距时），
/// 搭配 `CuListView(controller: ..., showScrollbar: false)` 使用，不重复绘制双滚动条
class CuDesktopScrollbar extends StatefulWidget {
  const CuDesktopScrollbar({
    super.key,
    required this.controller,
    this.scrollDirection = Axis.vertical,
    this.alignment,
    this.sensitivity = 1.5,
  });

  final ScrollController controller;
  final Axis scrollDirection;
  final AlignmentGeometry? alignment;
  final double sensitivity;

  @override
  State<CuDesktopScrollbar> createState() => _CuDesktopScrollbarState();
}

class _CuDesktopScrollbarState extends State<CuDesktopScrollbar>
    with SingleTickerProviderStateMixin, StatefulMixin {
  static const _kMinThumbHeight = 20.0;
  static const _kFadeDuration = Duration(milliseconds: 300);
  static const _kAutoHideDelay = Duration(seconds: 1);

  late final AnimationController _fadeController = AnimationController(
    vsync: this,
    duration: _kFadeDuration,
  );
  Timer? _autoHideTimer;
  double _dragStartLocalPos = 0;
  double _dragStartScrollPixels = 0;
  double _dragScrollPerTrackPx = 0;

  bool get _isVertical => widget.scrollDirection == Axis.vertical;

  ScrollPosition? get _position {
    final positions = widget.controller.positions;
    return positions.length == 1 ? positions.single : null;
  }

  @override
  void initState() {
    super.initState();
    statesController.addListener(_onStateChanged);
    widget.controller.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant CuDesktopScrollbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onScroll);
      widget.controller.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    _autoHideTimer?.cancel();
    statesController.removeListener(_onStateChanged);
    widget.controller.removeListener(_onScroll);
    _fadeController.dispose();
    super.dispose();
  }

  void _onStateChanged() {
    if (!mounted) return;
    setState(() {
      if (isDragged || isHovered) {
        if (!_fadeController.isForwardOrCompleted) _fadeController.forward();
      }
      _resetHideTimer();
    });
  }

  void _onScroll() {
    if (!mounted) return;
    if (!_fadeController.isForwardOrCompleted) _fadeController.forward();
    _resetHideTimer();
    setState(() {});
  }

  void _resetHideTimer() {
    _autoHideTimer?.cancel();
    _autoHideTimer = Timer(_kAutoHideDelay, () {
      if (!isHovered && !isDragged && mounted) {
        _fadeController.reverse();
      }
    });
  }

  void _handleTrackTap(
    TapUpDetails details,
    double thumbOffset,
    double thumbMain,
    double mainSize,
  ) {
    final position = _position;
    if (position == null || position.maxScrollExtent <= 0) return;
    final local = _isVertical
        ? details.localPosition.dy
        : details.localPosition.dx;
    if (local >= thumbOffset && local <= thumbOffset + thumbMain) return;
    final maxThumb = mainSize - thumbMain;
    if (maxThumb <= 0) return;
    final ratio = ((local - thumbMain / 2) / maxThumb).clamp(0.0, 1.0);
    final target = (ratio * position.maxScrollExtent).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    widget.controller.animateTo(
      target,
      duration: const Duration(milliseconds: 300),
      curve: Curves.fastEaseInToSlowEaseOut,
    );
  }

  void _handleDragStart(
    DragStartDetails details,
    double thumbOffset,
    double thumbMain,
    double mainSize,
  ) {
    final position = _position;
    if (position == null || position.maxScrollExtent <= 0) return;
    final maxThumb = mainSize - thumbMain;
    if (maxThumb <= 0) return;
    statesController.update(WidgetState.dragged, true);
    final local = _isVertical
        ? details.localPosition.dy
        : details.localPosition.dx;
    _dragStartLocalPos = local;
    _dragScrollPerTrackPx = position.maxScrollExtent / maxThumb;
    if (local >= thumbOffset && local <= thumbOffset + thumbMain) {
      _dragStartScrollPixels = position.pixels;
      return;
    }
    final ratio = ((local - thumbMain / 2) / maxThumb).clamp(0.0, 1.0);
    final target = (ratio * position.maxScrollExtent).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    _dragStartScrollPixels = target;
    widget.controller.jumpTo(target);
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    final position = _position;
    if (!isDragged || position == null || _dragScrollPerTrackPx <= 0) return;
    final local = _isVertical
        ? details.localPosition.dy
        : details.localPosition.dx;
    final mouseDelta = local - _dragStartLocalPos;
    final target = (_dragStartScrollPixels + mouseDelta * _dragScrollPerTrackPx)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    widget.controller.jumpTo(target);
  }

  void _handleDragEnd() {
    statesController.update(WidgetState.dragged, false);
    _dragScrollPerTrackPx = 0;
  }

  void _handleWheel(PointerScrollEvent event) {
    final position = _position;
    if (position == null || position.maxScrollExtent <= 0) return;
    final delta = _isVertical ? event.scrollDelta.dy : event.scrollDelta.dx;
    final next = (position.pixels + delta * widget.sensitivity * 2).clamp(
      0.0,
      position.maxScrollExtent,
    );
    widget.controller.jumpTo(next);
  }

  @override
  Widget build(BuildContext context) {
    if (!Platform.isWindows && !Platform.isLinux && !Platform.isMacOS) {
      return const SizedBox.shrink();
    }
    final position = _position;
    if (position == null) return const SizedBox.shrink();

    final states = statesController.value;
    final theme = Theme.of(context).scrollbarTheme;
    final thumbColor =
        theme.thumbColor?.resolve(states) ?? Colors.grey.shade600;
    final thickness = theme.thickness?.resolve(states) ?? 8;
    final radius = BorderRadius.all(theme.radius ?? const Radius.circular(8));
    final trackColor =
        theme.trackColor?.resolve(states) ?? Colors.grey.shade600.withAlpha(85);
    final trackBorderColor = theme.trackBorderColor?.resolve(states);
    final alignment =
        widget.alignment ??
        (_isVertical ? Alignment.centerRight : Alignment.bottomCenter);

    return Align(
      alignment: alignment,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final currentPosition = _position;
          if (currentPosition == null) return const SizedBox.shrink();
          final maxScroll = currentPosition.maxScrollExtent;
          if (maxScroll <= 0) return const SizedBox.shrink();

          final mainSize = _isVertical
              ? constraints.maxHeight
              : constraints.maxWidth;
          final contentSize = maxScroll + mainSize;
          final thumbMain = max(
            (mainSize / contentSize) * mainSize,
            _kMinThumbHeight,
          );
          final maxThumbOffset = mainSize - thumbMain;
          final thumbOffset =
              (currentPosition.pixels / maxScroll).clamp(0.0, 1.0) *
              maxThumbOffset;

          final dragArea = RawGestureDetector(
            behavior: HitTestBehavior.translucent,
            gestures: {
              TapGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                    () => TapGestureRecognizer(
                      supportedDevices: const {PointerDeviceKind.mouse},
                    ),
                    (instance) {
                      instance.onTapUp = (details) {
                        _handleTrackTap(details, thumbOffset, thumbMain, mainSize);
                      };
                    },
                  ),
              if (_isVertical)
                VerticalDragGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      VerticalDragGestureRecognizer
                    >(
                      () => VerticalDragGestureRecognizer()
                        ..dragStartBehavior = DragStartBehavior.down
                        ..supportedDevices = {PointerDeviceKind.mouse},
                      (instance) {
                        instance
                          ..onStart = (details) {
                            _handleDragStart(
                              details,
                              thumbOffset,
                              thumbMain,
                              mainSize,
                            );
                          }
                          ..onUpdate = _handleDragUpdate
                          ..onEnd = (_) {
                            _handleDragEnd();
                          }
                          ..onCancel = _handleDragEnd;
                      },
                    )
              else
                HorizontalDragGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      HorizontalDragGestureRecognizer
                    >(
                      () => HorizontalDragGestureRecognizer()
                        ..dragStartBehavior = DragStartBehavior.down
                        ..supportedDevices = {PointerDeviceKind.mouse},
                      (instance) {
                        instance
                          ..onStart = (details) {
                            _handleDragStart(
                              details,
                              thumbOffset,
                              thumbMain,
                              mainSize,
                            );
                          }
                          ..onUpdate = _handleDragUpdate
                          ..onEnd = (_) {
                            _handleDragEnd();
                          }
                          ..onCancel = _handleDragEnd;
                      },
                    ),
            },
            child: FadeTransition(
              opacity: _fadeController,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.fastOutSlowIn,
                width: _isVertical ? thickness : mainSize,
                height: _isVertical ? mainSize : thickness,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: trackColor,
                    borderRadius: radius,
                    border: trackBorderColor == null
                        ? null
                        : Border.all(color: trackBorderColor),
                  ),
                  child: Align(
                    alignment: _isVertical
                        ? Alignment.topCenter
                        : Alignment.centerLeft,
                    child: Padding(
                      padding: _isVertical
                          ? EdgeInsets.only(top: thumbOffset)
                          : EdgeInsets.only(left: thumbOffset),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: thumbColor,
                          borderRadius: radius,
                        ),
                        child: SizedBox(
                          width: _isVertical ? thickness : thumbMain,
                          height: _isVertical ? thumbMain : thickness,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );

          return MouseRegion(
            onEnter: (_) => statesController.update(WidgetState.hovered, true),
            onExit: (_) => statesController.update(WidgetState.hovered, false),
            child: Listener(
              onPointerSignal: (event) {
                if (event is PointerScrollEvent) _handleWheel(event);
              },
              child: dragArea,
            ),
          );
        },
      ),
    );
  }
}
