import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FontFeature, lerpDouble;

import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/popup_overlay.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

/// 滑动条调整浮窗控制器
///
/// 滑动条自身的长按 / 拖动仅显示跟手数值提示且松手即收；
/// 需要长时间保留带 `-` / `+` 步进与数字编辑的[调整浮窗面板]时，
/// 需通过本控制器或 [CuSlider.showAdjustmentPanel] 在滑动条正上方打开
class CuSliderController {
  _CuSliderState? _state;

  /// 调整浮窗面板当前是否打开
  bool get isAdjustmentPanelOpen => _state?._isAdjustmentPanelOpen ?? false;

  void _attach(_CuSliderState state) => _state = state;
  void _detach() => _state = null;

  /// 在滑动条正上方打开调整浮窗面板
  void openAdjustmentPanel() => _state?._openAdjustmentPanel();

  /// 关闭调整浮窗面板
  Future<void> closeAdjustmentPanel({bool immediate = false}) =>
      _state?._closeAdjustmentPanel(immediate: immediate) ?? Future.value();

  /// 切换调整浮窗面板开关
  void toggleAdjustmentPanel() => _state?._toggleAdjustmentPanel();
}

/// Copper 风格滑动条
///
/// 视觉结构：
/// - 粗实心胶囊横条轨道（高 [trackHeight]），左激活色、右卡面低背景色
/// - 中间细高竖杠把手，常态两侧留间隙 [gapIdle]；长按或拖动时两侧横条向中心聚拢，
///   同时竖杠加粗增高（[thumbWidthIdle] → [thumbWidthMerged]、
///   [thumbHeightIdle] → [thumbHeightMerged]）并盖住横条端点
/// - 离散档位点绘制在未激活侧轨道上；间距小于 [stopMinSpacing] 时整组隐藏
///
/// 浮层区分：
/// - **直接操作滑动条（拖动 / 长按）**：在竖杠上方弹出纯数值浮层跟随移动，无正负微调按钮，
///   松手或取消立即收起，不提供任何常驻保留方式
/// - **外部触发调整浮窗（[controller] / [showAdjustmentPanel]）**：在滑动条正上方弹出
///   磨砂调整浮窗面板，包含 `-` / `+` 步进按钮；[editable] 为 true 时中间可编辑数字
class CuSlider extends StatefulWidget {
  const CuSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.divisions = 0,
    this.title,
    this.valueLabel,
    this.minLabel,
    this.maxLabel,
    this.enabled = true,
    this.onChangeEnd,
    this.controller,
    this.showAdjustmentPanel = false,
    this.onAdjustmentPanelClosed,
    this.editable = false,
    this.min = 0,
    this.max = 100,
    this.decimalPlaces = 0,
    this.unit,
    this.numberValue,
    this.onNumberSubmitted,
  });

  /// 归一化位置 0~1
  final double value;

  /// 离散档位数（>=1 按档位吸附；<=0 视为连续模式）
  final int divisions;

  /// 可选标题文案（传入时显示顶部标题行）
  final String? title;

  /// 当前值展示文案（如 `4 GB`）；为空时按数值或百分比显示
  final String? valueLabel;

  /// 轨道左端量程说明
  final String? minLabel;

  /// 轨道右端量程说明
  final String? maxLabel;

  /// 归一化位置变化回调
  final ValueChanged<double> onChanged;

  /// 单次调整落定后的回调（点击 / 拖动结束 / 长按拖动结束 / 步进 / 输入提交）
  final ValueChanged<double>? onChangeEnd;

  final bool enabled;

  /// 外露控制器：唯一可通过命令打开 / 关闭调整浮窗面板的入口
  final CuSliderController? controller;

  /// 声明式参数：为 true 时在滑动条正上方打开调整浮窗面板
  final bool showAdjustmentPanel;

  /// 调整浮窗面板被外部点击 / Esc / 滚动关闭时的回调
  final VoidCallback? onAdjustmentPanelClosed;

  /// 调整浮窗面板内是否允许直接编辑数字
  final bool editable;

  /// 线性映射最小值（[numberValue] / [onNumberSubmitted] 未提供时生效）
  final double min;

  /// 线性映射最大值（[numberValue] / [onNumberSubmitted] 未提供时生效）
  final double max;

  /// 数字编辑允许并格式化的小数位数
  final int decimalPlaces;

  /// 数字编辑输入框后缀单位（如 `GB` / `%`）
  final String? unit;

  /// 非线性刻度场景下外部直接提供的当前数值（为空时由 [min]~[max] 线性换算）
  final double? numberValue;

  /// 自定义数字提交回调；为空时按 [min]~[max] 线性换算为归一化位置并触发 [onChanged]
  final ValueChanged<double>? onNumberSubmitted;

  // ── 几何令牌 ──

  /// 粗横条轨道高度
  static const double trackHeight = 14;

  /// 常态竖杠宽度
  static const double thumbWidthIdle = 4;

  /// 聚拢合并后的加粗竖杠宽度（盖住聚拢后的横条端点）
  static const double thumbWidthMerged = 10;

  /// 常态竖杠高度
  static const double thumbHeightIdle = 28;

  /// 聚拢合并后的竖杠高度
  static const double thumbHeightMerged = 34;

  /// 常态竖杠边缘到两侧横条的间隙
  static const double gapIdle = 6;

  /// 合并后间隙（横条端点收进加粗竖杠内）
  static const double gapMerged = 0;

  /// 轨道交互带高度
  static const double trackBandHeight = 40;

  /// 长按竖杠的左右命中容差半径
  static const double thumbLongPressHitRadius = 28;

  /// 档位点最小间距，低于该值整组隐藏
  static const double stopMinSpacing = 12;

  /// 档位点直径
  static const double stopDotSize = 4;

  /// 连续模式下键盘与浮窗按钮单次步进量
  static const double continuousStep = 0.05;

  /// 浮窗与轨道带的间距
  static const double popupGap = AppSpacing.related;

  /// 点击轨道后竖杠滑动时长
  static const Duration tapAnimation = Duration(milliseconds: 180);

  /// 聚拢加粗 / 松手复原时长
  static const Duration mergeAnimation = Duration(milliseconds: 200);

  /// 键盘与浮窗按钮步进时长
  static const Duration keyAnimation = Duration(milliseconds: 150);

  /// 拖动松手吸附到档位的时长
  static const Duration snapAnimation = Duration(milliseconds: 120);

  /// 浮窗入场 / 退场时长
  static const Duration popupAnimation = Duration(milliseconds: 160);

  static const Key sliderKey = ValueKey('cu-slider');
  static const Key trackKey = ValueKey('cu-slider-track');
  static const Key fillKey = ValueKey('cu-slider-fill');
  static const Key inactiveTrackKey = ValueKey('cu-slider-inactive');
  static const Key handleKey = ValueKey('cu-slider-handle');
  static const Key valueKey = ValueKey('cu-slider-value');

  /// 拖动 / 长按时的纯数值跟手浮窗
  static const Key valuePopupKey = ValueKey('cu-slider-value-popup');

  /// 外露控制器 / 参数打开的调整浮窗面板
  static const Key adjustmentPanelKey = ValueKey('cu-slider-adjustment-panel');
  static const Key decreaseButtonKey = ValueKey('cu-slider-popup-decrease');
  static const Key increaseButtonKey = ValueKey('cu-slider-popup-increase');
  static const Key numberInputKey = ValueKey('cu-slider-popup-number-input');
  static Key stopDotKey(int index) => ValueKey('cu-slider-stop-$index');

  @override
  State<CuSlider> createState() => _CuSliderState();
}

class _CuSliderState extends State<CuSlider> with TickerProviderStateMixin {
  /// 当前视觉显示位置（始终作为所有滑动动画的唯一起点）
  late double _display = _clamp(widget.value);

  /// 有界滑动动画（0→1 插值 [_slideFrom] 到 [_slideTo]，杜绝旧值回弹）
  late final AnimationController _slideController = AnimationController(
    vsync: this,
    duration: CuSlider.tapAnimation,
  );
  double _slideFrom = 0;
  double _slideTo = 0;
  int _slideGeneration = 0;
  bool _sliding = false;

  /// 聚拢合并进度：0=常态分离，1=两侧横条聚拢且竖杠加粗覆盖
  late final AnimationController _mergeController = AnimationController(
    vsync: this,
    duration: CuSlider.mergeAnimation,
  );

  /// 拖动 / 长按期间的纯数值跟手浮窗（松手即关，无按钮、不可常驻）
  final PopupOverlayController _valueHintOverlay = PopupOverlayController();

  /// 仅由外部 controller / showAdjustmentPanel 打开的居中调整浮窗面板
  final PopupOverlayController _adjustmentOverlay = PopupOverlayController();

  final FocusNode _focusNode = FocusNode(debugLabel: 'CuSlider');
  final TextEditingController _numberController = TextEditingController();
  final FocusNode _numberFocusNode = FocusNode(debugLabel: 'CuSliderNumber');

  bool _dragging = false;
  bool _longPressing = false;
  bool _longPressMoved = false;
  double _longPressOriginDx = 0;
  double _longPressOriginValue = 0;
  bool _hovered = false;
  bool _isAdjustmentPanelOpen = false;

  static double _clamp(double value) => value.clamp(0.0, 1.0);

  bool get _isActivelyAdjusting => _dragging || _longPressing;

  double get _stepSize =>
      widget.divisions > 0 ? 1 / widget.divisions : CuSlider.continuousStep;

  double get _currentNumericValue =>
      widget.numberValue ?? (widget.min + _display * (widget.max - widget.min));

  String get _formattedEditableNumber => _formatNumber(_currentNumericValue);

  String get _effectiveValueLabel {
    if (widget.valueLabel != null) return widget.valueLabel!;
    if (widget.unit != null && widget.unit!.isNotEmpty) {
      return '$_formattedEditableNumber ${widget.unit}';
    }
    return '${(_display * 100).round()}%';
  }

  @override
  void initState() {
    super.initState();
    _slideFrom = _display;
    _slideTo = _display;
    _slideController.addListener(_handleSlideTick);
    _numberFocusNode.addListener(_handleNumberFocusChange);
    _syncNumberInputText(force: true);
    widget.controller?._attach(this);

    if (widget.showAdjustmentPanel && widget.enabled) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.showAdjustmentPanel && widget.enabled) {
          _openAdjustmentPanel();
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant CuSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach();
      widget.controller?._attach(this);
    }
    if (!widget.enabled && oldWidget.enabled) {
      _cancelActiveInteractions();
      _closeAdjustmentPanel(immediate: true);
    }
    if (!_dragging && !_longPressing && !_sliding) {
      final next = _clamp(widget.value);
      if ((next - _display).abs() > 0.0001) {
        _display = next;
      }
    }
    if (widget.showAdjustmentPanel != oldWidget.showAdjustmentPanel) {
      if (widget.showAdjustmentPanel && widget.enabled) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (mounted && widget.showAdjustmentPanel && widget.enabled) {
            _openAdjustmentPanel();
          }
        });
      } else {
        _closeAdjustmentPanel();
      }
    }
    _syncNumberInputText();
  }

  @override
  void dispose() {
    widget.controller?._detach();
    _slideController
      ..removeListener(_handleSlideTick)
      ..dispose();
    _mergeController.dispose();
    _numberFocusNode
      ..removeListener(_handleNumberFocusChange)
      ..dispose();
    _numberController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  String _formatNumber(double value) {
    final decimals = math.max(0, widget.decimalPlaces);
    if (decimals == 0) return value.round().toString();
    final fixed = value.toStringAsFixed(decimals);
    return fixed
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  void _syncNumberInputText({bool force = false}) {
    if (!force && _numberFocusNode.hasFocus) return;
    final formatted = _formattedEditableNumber;
    if (_numberController.text != formatted) {
      _numberController.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
  }

  void _handleNumberFocusChange() {
    if (!_numberFocusNode.hasFocus && _isAdjustmentPanelOpen) {
      _commitNumberInput();
    }
  }

  void _commitNumberInput() {
    if (!widget.enabled || !widget.editable) return;
    final raw = _numberController.text.trim();
    final parsed = double.tryParse(raw);
    if (parsed == null || !parsed.isFinite) {
      _syncNumberInputText(force: true);
      return;
    }

    if (widget.onNumberSubmitted != null) {
      widget.onNumberSubmitted!(parsed);
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncNumberInputText(force: true);
      });
      return;
    }

    final span = widget.max - widget.min;
    if (span <= 0) {
      _syncNumberInputText(force: true);
      return;
    }
    final clampedNumber = parsed.clamp(widget.min, widget.max).toDouble();
    final target = _snap((clampedNumber - widget.min) / span);
    _emit(target);
    _emitEnd(target);
    _animateDisplayTo(target, CuSlider.keyAnimation);
    final snappedNumber = widget.min + target * span;
    final formatted = _formatNumber(snappedNumber);
    _numberController.value = TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  void _handleSlideTick() {
    final progress = Curves.easeOutCubic.transform(_slideController.value);
    final next = _clamp(_slideFrom + (_slideTo - _slideFrom) * progress);
    if ((next - _display).abs() > 0.00001) {
      setState(() => _display = next);
      _syncNumberInputText();
    }
  }

  double _snap(double value) {
    final clamped = _clamp(value);
    if (widget.divisions <= 0) return clamped;
    final rank = (clamped * widget.divisions).round().clamp(
      0,
      widget.divisions,
    );
    return rank / widget.divisions;
  }

  double _thumbCenterX(double width, double thumbWidth) {
    final halfThumb = thumbWidth / 2;
    if (width <= thumbWidth) return width / 2;
    return halfThumb + (width - thumbWidth) * _display;
  }

  double _dxToNormalized(double dx, double width) {
    const idleThumb = CuSlider.thumbWidthIdle;
    final span = width - idleThumb;
    if (span <= 0) return 0;
    return _clamp((dx - idleThumb / 2) / span);
  }

  void _emit(double normalized) {
    if (!widget.enabled) return;
    widget.onChanged(_clamp(normalized));
  }

  void _emitEnd(double normalized) {
    if (!widget.enabled) return;
    widget.onChangeEnd?.call(_clamp(normalized));
  }

  void _stopSlide() {
    _slideGeneration++;
    _sliding = false;
    if (_slideController.isAnimating) {
      _slideController.stop();
    }
  }

  /// 从当前精确的 [_display] 平滑滑向 [target]；中途被打断时代数自动作废旧回调
  void _animateDisplayTo(double target, Duration duration) {
    final clampedTarget = _clamp(target);
    _stopSlide();
    if ((clampedTarget - _display).abs() < 0.0001) {
      if (_display != clampedTarget) {
        setState(() => _display = clampedTarget);
      }
      _syncNumberInputText();
      return;
    }
    final generation = ++_slideGeneration;
    _slideFrom = _display;
    _slideTo = clampedTarget;
    _sliding = true;
    _slideController.duration = duration;
    _slideController.forward(from: 0).whenCompleteOrCancel(() {
      if (!mounted || generation != _slideGeneration) return;
      _sliding = false;
      if (_slideController.status == AnimationStatus.completed &&
          _display != _slideTo) {
        setState(() => _display = _slideTo);
        _syncNumberInputText();
      }
    });
  }

  void _syncMergeState() {
    if (_isActivelyAdjusting) {
      _mergeController.forward();
    } else {
      _mergeController.reverse();
    }
  }

  void _openValueHint() {
    if (!widget.enabled || _isAdjustmentPanelOpen) return;
    if (!_valueHintOverlay.isShowing) {
      _valueHintOverlay.open();
    }
  }

  void _dismissValueHint({bool immediate = false}) {
    if (_valueHintOverlay.isShowing) {
      unawaited(_valueHintOverlay.dismiss(immediate: immediate));
    }
  }

  void _openAdjustmentPanel() {
    if (!widget.enabled || !mounted) return;
    _dismissValueHint(immediate: true);
    _syncNumberInputText(force: true);
    if (!_isAdjustmentPanelOpen) {
      setState(() => _isAdjustmentPanelOpen = true);
    }
    if (!_adjustmentOverlay.isShowing) {
      _adjustmentOverlay.open();
    }
  }

  Future<void> _closeAdjustmentPanel({bool immediate = false}) async {
    if (_isAdjustmentPanelOpen && mounted) {
      setState(() => _isAdjustmentPanelOpen = false);
    }
    if (_adjustmentOverlay.isShowing) {
      await _adjustmentOverlay.dismiss(immediate: immediate);
    }
  }

  void _toggleAdjustmentPanel() {
    if (_isAdjustmentPanelOpen || _adjustmentOverlay.isShowing) {
      unawaited(_closeAdjustmentPanel());
    } else {
      _openAdjustmentPanel();
    }
  }

  void _handleAdjustmentDismissStart() {
    if (_numberFocusNode.hasFocus) {
      _numberFocusNode.unfocus();
    }
    if (_isAdjustmentPanelOpen && mounted) {
      setState(() => _isAdjustmentPanelOpen = false);
    }
  }

  void _handleAdjustmentClosed() {
    if (_isAdjustmentPanelOpen && mounted) {
      setState(() => _isAdjustmentPanelOpen = false);
    }
    widget.onAdjustmentPanelClosed?.call();
  }

  void _cancelActiveInteractions() {
    _stopSlide();
    _dragging = false;
    _longPressing = false;
    _longPressMoved = false;
    _syncMergeState();
    _dismissValueHint(immediate: true);
  }

  /// 按档位（或连续步长）增减
  void _stepBy(int delta) {
    if (!widget.enabled) return;
    final base = _snap(_display);
    final target = _snap(base + delta * _stepSize);
    _emit(target);
    _emitEnd(target);
    _animateDisplayTo(target, CuSlider.keyAnimation);
    if (_numberFocusNode.hasFocus) {
      _numberFocusNode.unfocus();
    }
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncNumberInputText(force: true);
    });
  }

  void _handleTapTrack(double dx, double width) {
    if (!widget.enabled || width <= 0 || _isActivelyAdjusting) return;
    _focusNode.requestFocus();
    final target = _snap(_dxToNormalized(dx, width));
    _emit(target);
    _emitEnd(target);
    _animateDisplayTo(target, CuSlider.tapAnimation);
  }

  void _handleDragStart(DragStartDetails details, double width) {
    if (!widget.enabled || width <= 0) return;
    _stopSlide();
    _focusNode.requestFocus();
    final next = _dxToNormalized(details.localPosition.dx, width);
    setState(() {
      _dragging = true;
      _display = next;
    });
    _syncMergeState();
    _emit(next);
    _syncNumberInputText();
    _openValueHint();
  }

  void _handleDragUpdate(DragUpdateDetails details, double width) {
    if (!widget.enabled || !_dragging || width <= 0) return;
    final next = _dxToNormalized(details.localPosition.dx, width);
    setState(() => _display = next);
    _emit(next);
    _syncNumberInputText();
  }

  void _handleDragEnd() {
    if (!_dragging) return;
    _dragging = false;
    _syncMergeState();
    final snapped = _snap(_display);
    _emit(snapped);
    _emitEnd(snapped);
    _animateDisplayTo(snapped, CuSlider.snapAnimation);
    if (!_isActivelyAdjusting) {
      _dismissValueHint();
    }
  }

  void _handleLongPressStart(LongPressStartDetails details, double width) {
    if (!widget.enabled || width <= 0) return;
    _stopSlide();
    _focusNode.requestFocus();
    final thumbX = _thumbCenterX(width, CuSlider.thumbWidthIdle);
    final dx = details.localPosition.dx;
    final nearThumb = (dx - thumbX).abs() <= CuSlider.thumbLongPressHitRadius;

    _longPressing = true;
    _longPressMoved = false;
    _longPressOriginDx = dx;
    if (nearThumb) {
      _longPressOriginValue = _display;
    } else {
      final target = _snap(_dxToNormalized(dx, width));
      _longPressOriginValue = target;
      _emit(target);
      _animateDisplayTo(target, CuSlider.tapAnimation);
    }

    _syncMergeState();
    _openValueHint();
  }

  void _handleLongPressMove(LongPressMoveUpdateDetails details, double width) {
    if (!widget.enabled || !_longPressing || width <= 0) return;
    final deltaDx = details.localPosition.dx - _longPressOriginDx;
    if (!_longPressMoved && deltaDx.abs() <= 3.0) return;
    if (!_longPressMoved) {
      _longPressMoved = true;
      _stopSlide();
    }
    final span = math.max(1.0, width - CuSlider.thumbWidthIdle);
    final next = _clamp(_longPressOriginValue + deltaDx / span);
    setState(() => _display = next);
    _emit(next);
    _syncNumberInputText();
  }

  void _handleLongPressEnd() {
    if (!_longPressing) return;
    final moved = _longPressMoved;
    _longPressing = false;
    _longPressMoved = false;
    _syncMergeState();

    if (moved) {
      final snapped = _snap(_display);
      _emit(snapped);
      _emitEnd(snapped);
      _animateDisplayTo(snapped, CuSlider.snapAnimation);
    }
    if (!_isActivelyAdjusting) {
      _dismissValueHint();
    }
  }

  void _handleLongPressCancel() {
    if (!_longPressing) return;
    _longPressing = false;
    _longPressMoved = false;
    _syncMergeState();
    if (!_isActivelyAdjusting) {
      _dismissValueHint();
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (!widget.enabled) return KeyEventResult.ignored;
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape && _isAdjustmentPanelOpen) {
      unawaited(_closeAdjustmentPanel());
      return KeyEventResult.handled;
    }
    // 数字输入框获焦时，方向键留给输入框移动光标，不抢走
    if (_numberFocusNode.hasFocus) return KeyEventResult.ignored;

    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowDown) {
      _stepBy(-1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.arrowUp) {
      _stepBy(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.home) {
      _emit(0);
      _emitEnd(0);
      _animateDisplayTo(0, CuSlider.keyAnimation);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.end) {
      _emit(1);
      _emitEnd(1);
      _animateDisplayTo(1, CuSlider.keyAnimation);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final hasHeader = widget.title != null || widget.valueLabel != null;
    final hasFooter = widget.minLabel != null || widget.maxLabel != null;

    return Focus(
      focusNode: _focusNode,
      onKeyEvent: _handleKeyEvent,
      child: Column(
        key: CuSlider.sliderKey,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.tight,
        children: [
          if (hasHeader) _buildHeader(context),
          PopupOverlay(
            controller: _adjustmentOverlay,
            positionDelegate: const _CenterAboveTrackPopupDelegate(
              gap: CuSlider.popupGap,
            ),
            animation: _buildPopupAnimation,
            animationDuration: CuSlider.popupAnimation,
            dismissOnTapOutside: true,
            dismissOnAnchorTap: false,
            dismissOnEsc: true,
            dismissOnScrollOutside: true,
            onDismissStart: _handleAdjustmentDismissStart,
            onClose: _handleAdjustmentClosed,
            screenPadding: const EdgeInsets.all(AppSpacing.related),
            overlayChildBuilder: (context, anchorRect) =>
                _buildAdjustmentPanel(context),
            child: PopupOverlay(
              controller: _valueHintOverlay,
              positionDelegate: _ThumbValuePopupDelegate(
                ratio: _display,
                gap: CuSlider.popupGap,
              ),
              animation: _buildPopupAnimation,
              animationDuration: CuSlider.popupAnimation,
              dismissOnTapOutside: false,
              dismissOnAnchorTap: false,
              dismissOnEsc: false,
              dismissOnScrollOutside: false,
              screenPadding: const EdgeInsets.all(AppSpacing.related),
              overlayChildBuilder: (context, anchorRect) =>
                  _buildValueHintPopup(context),
              child: ListenableBuilder(
                listenable: _mergeController,
                builder: (context, _) => LayoutBuilder(
                  builder: (context, constraints) =>
                      _buildTrack(context, constraints.maxWidth),
                ),
              ),
            ),
          ),
          if (hasFooter) _buildFooter(context),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final titleColor = widget.enabled ? colors.itemPrimary : colors.itemHint;

    return Row(
      spacing: AppSpacing.related,
      children: [
        if (widget.title != null)
          Expanded(
            child: Text(
              widget.title!,
              style: textTheme.bodyMedium?.copyWith(color: titleColor),
            ),
          )
        else
          const Spacer(),
        if (widget.valueLabel != null)
          Text(
            widget.valueLabel!,
            key: CuSlider.valueKey,
            style: textTheme.bodySmall?.copyWith(
              color: titleColor,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
      ],
    );
  }

  Widget _buildTrack(BuildContext context, double width) {
    final colors = AppColors.of(context);
    final mergeT = Curves.easeOutCubic.transform(_mergeController.value);
    final thumbWidth = lerpDouble(
      CuSlider.thumbWidthIdle,
      CuSlider.thumbWidthMerged,
      mergeT,
    )!;
    final thumbHeight = lerpDouble(
      CuSlider.thumbHeightIdle,
      CuSlider.thumbHeightMerged,
      mergeT,
    )!;

    // 竖杠中心始终落在轨宽内，左右留缝在 0 和 1 两端也保持对称
    final centerX = _thumbCenterX(width, CuSlider.thumbWidthIdle);
    // 常态横条距中心为 halfIdle + gapIdle；长按 / 拖动时向中心聚拢到 0，被加粗竖杠完整覆盖
    final edgeOffset = lerpDouble(
      CuSlider.thumbWidthIdle / 2 + CuSlider.gapIdle,
      CuSlider.gapMerged,
      mergeT,
    )!;
    final leftEnd = (centerX - edgeOffset).clamp(0.0, width);
    final rightStart = (centerX + edgeOffset).clamp(0.0, width);
    final centerY = CuSlider.trackBandHeight / 2;
    final outerRadius = Radius.circular(CuSlider.trackHeight / 2);
    final innerRadius = Radius.circular(
      lerpDouble(AppRadius.control, 0.0, mergeT)!,
    );

    final activeColor = widget.enabled
        ? colors.interactive
        : colors.itemHint.withValues(alpha: 0.35);
    final inactiveColor = colors.lowBackgroundOnCard;

    return MouseRegion(
      cursor: widget.enabled
          ? (_isActivelyAdjusting
                ? SystemMouseCursors.grabbing
                : SystemMouseCursors.click)
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) => _handleTapTrack(details.localPosition.dx, width),
        onHorizontalDragStart: (details) => _handleDragStart(details, width),
        onHorizontalDragUpdate: (details) => _handleDragUpdate(details, width),
        onHorizontalDragEnd: (_) => _handleDragEnd(),
        onHorizontalDragCancel: _handleDragEnd,
        onLongPressStart: (details) => _handleLongPressStart(details, width),
        onLongPressMoveUpdate: (details) =>
            _handleLongPressMove(details, width),
        onLongPressEnd: (_) => _handleLongPressEnd(),
        onLongPressCancel: _handleLongPressCancel,
        child: SizedBox(
          key: CuSlider.trackKey,
          height: CuSlider.trackBandHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // 左侧：激活粗横条
              Positioned(
                left: 0,
                top: centerY - CuSlider.trackHeight / 2,
                width: leftEnd,
                height: CuSlider.trackHeight,
                child: DecoratedBox(
                  key: CuSlider.fillKey,
                  decoration: BoxDecoration(
                    color: activeColor,
                    borderRadius: BorderRadius.horizontal(
                      left: outerRadius,
                      right: innerRadius,
                    ),
                  ),
                ),
              ),
              // 右侧：未激活粗横条
              Positioned(
                left: rightStart,
                right: 0,
                top: centerY - CuSlider.trackHeight / 2,
                height: CuSlider.trackHeight,
                child: DecoratedBox(
                  key: CuSlider.inactiveTrackKey,
                  decoration: BoxDecoration(
                    color: inactiveColor,
                    borderRadius: BorderRadius.horizontal(
                      left: innerRadius,
                      right: outerRadius,
                    ),
                  ),
                ),
              ),
              ..._buildStopDots(context, width, rightStart, centerY),
              _buildThumb(
                context,
                width: width,
                centerX: centerX,
                centerY: centerY,
                thumbWidth: thumbWidth,
                thumbHeight: thumbHeight,
                mergeT: mergeT,
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildStopDots(
    BuildContext context,
    double width,
    double rightStart,
    double centerY,
  ) {
    if (widget.divisions <= 0 || width <= 0) return const [];
    final span = width - CuSlider.thumbWidthIdle;
    final spacing = span / widget.divisions;
    if (spacing < CuSlider.stopMinSpacing) return const [];

    final colors = AppColors.of(context);
    final dotSize = CuSlider.stopDotSize;
    final minVisibleX = rightStart + CuSlider.trackHeight / 2;
    final maxVisibleX = width - CuSlider.trackHeight / 2;
    final dots = <Widget>[];

    for (var index = 0; index <= widget.divisions; index++) {
      final dotCenterX = CuSlider.thumbWidthIdle / 2 + spacing * index;
      if (dotCenterX < minVisibleX || dotCenterX > maxVisibleX) continue;
      dots.add(
        Positioned(
          left: (dotCenterX - dotSize / 2).clamp(0.0, width - dotSize),
          top: centerY - dotSize / 2,
          child: IgnorePointer(
            child: Container(
              key: CuSlider.stopDotKey(index),
              width: dotSize,
              height: dotSize,
              decoration: BoxDecoration(
                color: colors.itemHint,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      );
    }
    return dots;
  }

  Widget _buildThumb(
    BuildContext context, {
    required double width,
    required double centerX,
    required double centerY,
    required double thumbWidth,
    required double thumbHeight,
    required double mergeT,
  }) {
    final colors = AppColors.of(context);
    final baseColor = widget.enabled ? colors.interactive : colors.itemHint;
    final highlightT = _hovered && !_isActivelyAdjusting ? 0.35 : mergeT;
    final thumbColor = widget.enabled
        ? Color.lerp(baseColor, colors.interactiveHigh, highlightT)!
        : baseColor;
    final clampedLeft = (centerX - thumbWidth / 2)
        .clamp(0.0, math.max(0.0, width - thumbWidth))
        .toDouble();

    return Positioned(
      left: clampedLeft,
      top: centerY - thumbHeight / 2,
      width: thumbWidth,
      height: thumbHeight,
      child: IgnorePointer(
        child: DecoratedBox(
          key: CuSlider.handleKey,
          decoration: BoxDecoration(
            color: thumbColor,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            boxShadow: mergeT > 0.01
                ? [
                    BoxShadow(
                      color: colors.shadow.withValues(
                        alpha: colors.shadow.a * mergeT,
                      ),
                      blurRadius: 6 * mergeT,
                      offset: Offset(0, 2 * mergeT),
                    ),
                  ]
                : null,
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final labelStyle = textTheme.bodySmall?.copyWith(color: colors.itemHint);

    return Row(
      children: [
        if (widget.minLabel != null) Text(widget.minLabel!, style: labelStyle),
        const Spacer(),
        if (widget.maxLabel != null) Text(widget.maxLabel!, style: labelStyle),
      ],
    );
  }

  /// 拖动 / 长按期间的纯数值跟手浮窗（无正负按钮、不拦事件、松手即收）
  Widget _buildValueHintPopup(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return IgnorePointer(
      child: CuFrostedPanel(
        key: CuSlider.valuePopupKey,
        style: CuFrostedStyle.standard,
        borderRadius: AppRadius.itemShape,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.group,
          vertical: AppSpacing.tight,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44),
          child: Text(
            _effectiveValueLabel,
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: colors.itemPrimary,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }

  /// 外露控制器 / 参数打开的居中调整浮窗面板（含正负微调按钮与可选数字编辑）
  Widget _buildAdjustmentPanel(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final canDecrease = widget.enabled && _display > 0.0001;
    final canIncrease = widget.enabled && _display < 0.9999;

    return Focus(
      onKeyEvent: _handleKeyEvent,
      child: CuFrostedPanel(
        key: CuSlider.adjustmentPanelKey,
        style: CuFrostedStyle.standard,
        borderRadius: AppRadius.panelShape,
        padding: const EdgeInsets.all(AppSpacing.tight),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.tight,
          children: [
            _buildPopupStepButton(
              context,
              key: CuSlider.decreaseButtonKey,
              icon: Icons.remove_rounded,
              enabled: canDecrease,
              onTap: () => _stepBy(-1),
            ),
            if (widget.editable)
              _buildEditableNumberField(context)
            else
              SizedBox(
                height: AppControlHeight.compact,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 60),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.related,
                    ),
                    child: Align(
                      alignment: Alignment.center,
                      widthFactor: 1,
                      child: Text(
                        _effectiveValueLabel,
                        textAlign: TextAlign.center,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.itemPrimary,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            _buildPopupStepButton(
              context,
              key: CuSlider.increaseButtonKey,
              icon: Icons.add_rounded,
              enabled: canIncrease,
              onTap: () => _stepBy(1),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEditableNumberField(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final allowDecimal = widget.decimalPlaces > 0;
    final allowNegative = widget.min < 0;
    final pattern = switch ((allowDecimal, allowNegative)) {
      (true, true) => RegExp(r'[\d.\-]'),
      (true, false) => RegExp(r'[\d.]'),
      (false, true) => RegExp(r'[\d\-]'),
      (false, false) => RegExp(r'\d'),
    };
    final hasUnit = widget.unit != null && widget.unit!.isNotEmpty;

    return SizedBox(
      width: hasUnit ? 112 : 84,
      child: CuTextField(
        key: CuSlider.numberInputKey,
        controller: _numberController,
        focusNode: _numberFocusNode,
        enabled: widget.enabled,
        height: AppControlHeight.compact,
        keyboardType: TextInputType.numberWithOptions(
          decimal: allowDecimal,
          signed: allowNegative,
        ),
        inputFormatters: [FilteringTextInputFormatter.allow(pattern)],
        textStyle: textTheme.bodySmall?.copyWith(
          color: colors.itemPrimary,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        suffix: hasUnit
            ? Padding(
                padding: const EdgeInsets.only(right: AppSpacing.related),
                child: Text(
                  widget.unit!,
                  style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
                ),
              )
            : null,
        onSubmitted: (_) => _commitNumberInput(),
      ),
    );
  }

  Widget _buildPopupStepButton(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    final colors = AppColors.of(context);

    return CuPressable(
      key: key,
      enabled: enabled,
      onTap: onTap,
      borderRadius: AppRadius.itemShape,
      backgroundColor: colors.lowBackgroundOnCard.withValues(alpha: 0.45),
      child: SizedBox(
        width: AppControlHeight.compact,
        height: AppControlHeight.compact,
        child: Center(
          child: Icon(
            icon,
            size: AppIconSize.inline,
            color: enabled ? colors.itemPrimary : colors.itemHint,
          ),
        ),
      ),
    );
  }

  /// 浮窗入场 / 退场动画：按实际落位方向（轨上 / 轨下）轻微位移动效 + 缩放 + 淡入
  static Widget _buildPopupAnimation(
    BuildContext context,
    Animation<double> animation,
    Widget child,
    PopupOverlayPlacement? placement,
  ) {
    final belowAnchor =
        placement != null &&
        placement.position.dy >= placement.anchorRect.center.dy;
    final alignment = belowAnchor
        ? Alignment.topCenter
        : Alignment.bottomCenter;
    final direction = belowAnchor ? -1.0 : 1.0;

    return FadeTransition(
      opacity: animation,
      child: AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, child) {
          final progress = Curves.easeOutCubic.transform(animation.value);
          return Transform.translate(
            offset: Offset(0, (1 - progress) * 6 * direction),
            child: Transform.scale(
              scale: 0.92 + 0.08 * progress,
              alignment: alignment,
              child: child,
            ),
          );
        },
      ),
    );
  }
}

/// 拖动 / 长按纯数值浮窗定位：水平跟随竖杠中心并夹在安全区内，优先轨上、空间不足翻至轨下
class _ThumbValuePopupDelegate extends PopupOverlayPositionDelegate {
  const _ThumbValuePopupDelegate({required this.ratio, required this.gap});

  final double ratio;
  final double gap;

  @override
  Offset getPosition({
    required Rect anchorRect,
    required Offset? position,
    required Size overlaySize,
    required Size childSize,
    required EdgeInsets padding,
  }) {
    const idleThumb = CuSlider.thumbWidthIdle;
    final span = math.max(0.0, anchorRect.width - idleThumb);
    final thumbCenterX = anchorRect.left + idleThumb / 2 + span * ratio;

    return _placeHorizontallyAndVertically(
      anchorRect: anchorRect,
      targetCenterX: thumbCenterX,
      overlaySize: overlaySize,
      childSize: childSize,
      padding: padding,
      gap: gap,
    );
  }

  @override
  bool shouldReposition(PopupOverlayPositionDelegate oldDelegate) =>
      oldDelegate is! _ThumbValuePopupDelegate ||
      (oldDelegate.ratio - ratio).abs() > 0.0001 ||
      oldDelegate.gap != gap;
}

/// 外露控制器 / 参数打开的调整浮窗面板定位：固定在滑动条正上方水平居中，空间不足翻至轨下
class _CenterAboveTrackPopupDelegate extends PopupOverlayPositionDelegate {
  const _CenterAboveTrackPopupDelegate({required this.gap});

  final double gap;

  @override
  Offset getPosition({
    required Rect anchorRect,
    required Offset? position,
    required Size overlaySize,
    required Size childSize,
    required EdgeInsets padding,
  }) {
    return _placeHorizontallyAndVertically(
      anchorRect: anchorRect,
      targetCenterX: anchorRect.center.dx,
      overlaySize: overlaySize,
      childSize: childSize,
      padding: padding,
      gap: gap,
    );
  }

  @override
  bool shouldReposition(PopupOverlayPositionDelegate oldDelegate) =>
      oldDelegate is! _CenterAboveTrackPopupDelegate || oldDelegate.gap != gap;
}

Offset _placeHorizontallyAndVertically({
  required Rect anchorRect,
  required double targetCenterX,
  required Size overlaySize,
  required Size childSize,
  required EdgeInsets padding,
  required double gap,
}) {
  final maxLeft = math.max(
    padding.left,
    overlaySize.width - padding.right - childSize.width,
  );
  final left = (targetCenterX - childSize.width / 2)
      .clamp(padding.left, maxLeft)
      .toDouble();

  final aboveTop = anchorRect.top - gap - childSize.height;
  final belowTop = anchorRect.bottom + gap;
  final maxTop = math.max(
    padding.top,
    overlaySize.height - padding.bottom - childSize.height,
  );

  final double top;
  if (aboveTop >= padding.top) {
    top = aboveTop;
  } else if (belowTop + childSize.height <=
      overlaySize.height - padding.bottom) {
    top = belowTop;
  } else {
    top = aboveTop.clamp(padding.top, maxTop).toDouble();
  }

  return Offset(left, top);
}
