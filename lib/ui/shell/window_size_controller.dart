import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:window_manager/window_manager.dart';

import '../../util/io/log.dart';
import '../../util/io/os.dart';
import '../theme/design_system.dart';

/// 窗口形态：顶栏右键菜单可在窄屏 / 标准 / 宽屏三档标准窗口间切换
enum WindowForm {
  /// 360×720，紧凑外壳
  narrow,

  /// 880×495，桌面默认
  standard,

  /// 1280×720，侧栏展开
  wide,
}

/// 标准窗口形态切换：顶栏右键菜单在 360×720 / 880×495 / 1280×720 之间跳
///
/// 只做「一次到位」的切换，不参与用户拖窗口：拖到任意中间尺寸都不弹遮罩、不吸附、
/// 不改位置，Windows 的 Aero Snap（贴顶 / 贴边）也就不会被抢。拖拽全程不需要反应，
/// 所以不再监听 `didChangeMetrics`，切换时直接读一次当前视图尺寸当判据
class WindowSizeController {
  WindowSizeController() {
    _currentSize = _readWindowSize() ?? AppBreakpoints.standardLandscapeSize;
  }

  /// 解除最大化后等窗口稳定多久再改尺寸
  ///
  /// unmaximize 之后窗口会有一段还原动画，紧接着 setBounds 会被系统还原动画吞掉，
  /// 等一小段让系统先把窗口还回来
  static const Duration _restoreSettleDelay = Duration(milliseconds: 60);

  /// 屏幕工作区底部留出的估算余量
  ///
  /// Flutter 拿不到任务栏 / Dock 的实际高度（`Display` 只给整块屏幕尺寸），
  /// 这里按 80 逻辑像素估算：够 Windows 任务栏 + 一点边距，宁可少用一点也不让
  /// 窗口底边压到任务栏下面去
  static const double _workAreaBottomGap = 80;

  /// 当前布局尺寸，逻辑像素（启动时读一次，之后每次切换前重读）
  Size _currentSize = AppBreakpoints.standardLandscapeSize;

  /// 窗口外框比 Flutter 视图多出来的部分，存**物理像素**
  ///
  /// 隐藏标题栏的窗口仍有不可见的边框占位，物理恒定（实测左右各 8、底部 9），
  /// 逻辑值却随 DPI 变。只存逻辑值的话，从 150% 显示器挪到 100% 就偏了：
  /// 切到 360 宽会落到 354.7
  Size _frameSizePhysical = Size.zero;

  /// 窗口当前的位置与尺寸（窗口坐标，含不可见边框），切换时用来钳制回屏幕内
  Rect _lastBounds = Rect.zero;

  /// 正在解除最大化 / 正在改窗口，挡住重入
  bool _busy = false;

  bool _disposed = false;

  /// 工作区覆盖（测试用）：为 null 时按当前显示器估算
  Rect? _debugWorkArea;

  @visibleForTesting
  Rect? get debugWorkAreaOverride => _debugWorkArea;

  @visibleForTesting
  set debugWorkAreaOverride(Rect? area) => _debugWorkArea = area;

  // ── 对外入口 ──

  /// 按窗口宽度判定当前形态：<600 窄屏；>=1280 宽屏；其余标准
  ///
  /// 只作菜单勾选用，以现场窗口宽度为准
  static WindowForm formFor(Size size) {
    if (size.width < AppBreakpoints.desktopCompactWidth) {
      return WindowForm.narrow;
    }
    if (size.width >= AppBreakpoints.wideWindowWidth) return WindowForm.wide;
    return WindowForm.standard;
  }

  /// 现场窗口尺寸对应的形态
  WindowForm get form => formFor(_readWindowSize() ?? _currentSize);

  @visibleForTesting
  Size get debugCurrentSize => _currentSize;

  @visibleForTesting
  bool get debugBusy => _busy;

  /// 顶栏右键菜单：切到指定标准形态；目标尺寸仍要钳在屏幕工作区内
  Future<void> switchTo({required WindowForm form}) async {
    if (!isDesktop || _busy) return;
    await _switchToSize(switch (form) {
      WindowForm.narrow => AppBreakpoints.standardPortraitSize,
      WindowForm.standard => AppBreakpoints.standardLandscapeSize,
      WindowForm.wide => AppBreakpoints.standardWideSize,
    });
  }

  /// 切换流程：解除最大化 → 重读尺寸与外框 → 一次到位
  ///
  /// 最大化状态下直接 setBounds 并不成立：系统还压着最大化，setBounds 会被忽略，
  /// 所以先 unmaximize
  Future<void> _switchToSize(Size target) async {
    _busy = true;
    try {
      try {
        final wasMaximized = await windowManager.isMaximized();
        if (wasMaximized) {
          await windowManager.unmaximize();
          await Future<void>.delayed(_restoreSettleDelay);
        }
      } on Object catch (_) {
        // 问不到就按没最大化处理，至少还能正常切尺寸
      }
      if (_disposed) return;
      // 解除最大化后视图尺寸变了，重新读一次外框
      final size = _readWindowSize();
      if (size != null) _currentSize = size;
      await _measureWindowFrame();
      if (_disposed) return;
      final clamped = _clampToWorkArea(target);
      _currentSize = clamped;
      // 位置保持左上角不动，越界才由 _applyBounds 拉回
      await _applyBounds(_lastBounds.topLeft, clamped);
    } finally {
      _busy = false;
    }
  }

  void dispose() {
    _disposed = true;
  }

  // ── 工具 ──

  Size? _readWindowSize() {
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    if (view == null) return null;
    final size = view.physicalSize / view.devicePixelRatio;
    // 最小化时视图尺寸会归零
    if (size.isEmpty) return null;
    return size;
  }

  double _readDpr() =>
      WidgetsBinding
          .instance
          .platformDispatcher
          .implicitView
          ?.devicePixelRatio ??
      1;

  /// 外框的逻辑尺寸：物理值按当前 DPR 折算，换显示器才不会偏
  Size get _frameLogical {
    final dpr = _readDpr();
    if (dpr <= 0) return Size.zero;
    return Size(
      _frameSizePhysical.width / dpr,
      _frameSizePhysical.height / dpr,
    );
  }

  /// 当前窗口所在显示器的逻辑工作区（扣掉估算的任务栏）
  Rect? _workAreaLogical() {
    final override = _debugWorkArea;
    if (override != null) return override;
    final display =
        WidgetsBinding.instance.platformDispatcher.implicitView?.display;
    if (display == null) return null;
    final dpr = display.devicePixelRatio;
    if (dpr <= 0) return null;
    final logical = display.size / dpr;
    final height = logical.height - _workAreaBottomGap;
    if (height <= 0 || logical.width <= 0) return null;
    return Rect.fromLTWH(0, 0, logical.width, height);
  }

  /// 目标尺寸钳到工作区内：360×720 在小屏上不能超出可用高度
  Size _clampToWorkArea(Size size) {
    final area = _workAreaLogical();
    if (area == null) return size;
    return Size(
      math.min(size.width, area.width),
      math.min(size.height, area.height),
    );
  }

  /// 窗口位置钳到工作区内：不越界就不动，越界才拉回
  Offset _clampPosition(Offset position, Size windowSize) {
    final area = _workAreaLogical();
    if (area == null) return position;
    final maxX = math.max(area.left, area.right - windowSize.width);
    final maxY = math.max(area.top, area.bottom - windowSize.height);
    return Offset(
      position.dx.clamp(area.left, maxX),
      position.dy.clamp(area.top, maxY),
    );
  }

  /// 量外框（存物理像素）与窗口位置；窗口刚建好时才拿得到
  Future<void> _measureWindowFrame() async {
    try {
      final bounds = await windowManager.getBounds();
      final viewSize = _readWindowSize();
      if (viewSize == null) return;
      final dpr = _readDpr();
      final frameLogical = Size(
        bounds.width - viewSize.width,
        bounds.height - viewSize.height,
      );
      if (frameLogical.width >= 0 && frameLogical.height >= 0) {
        _frameSizePhysical = Size(
          frameLogical.width * dpr,
          frameLogical.height * dpr,
        );
      }
      _lastBounds = bounds;
    } on Object catch (_) {
      // 量不到就按没有外框处理，至少不会把尺寸带偏
    }
  }

  /// 把窗口一次带到目标位置与视图尺寸
  ///
  /// 用 setBounds 而不是 setSize：只改尺寸不改位置的话，窗口靠右 / 靠下时放大方向
  /// 会顶出屏幕，底边压到任务栏下面
  Future<void> _applyBounds(Offset position, Size viewSize) async {
    final frame = _frameLogical;
    final windowSize = Size(
      viewSize.width + frame.width,
      viewSize.height + frame.height,
    );
    final clamped = _clampPosition(position, windowSize);
    final bounds = clamped & windowSize;
    _lastBounds = bounds;
    try {
      await windowManager.setBounds(bounds);
    } on Object catch (error) {
      addLog(RunTimeLogType.warning, '窗口尺寸应用失败：$error', tag: 'WindowSize');
    }
  }
}
