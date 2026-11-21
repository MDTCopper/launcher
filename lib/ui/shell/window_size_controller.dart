import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:window_manager/window_manager.dart';

import '../../core/app_config.dart';
import '../../util/io/os.dart';
import '../theme/app_colors.dart';
import '../theme/design_system.dart';

/// 异常尺寸遮罩的提示：从横屏方向拖小
const String _toPortraitMessage = '再缩小后松开转到竖屏模式';

/// 异常尺寸遮罩的提示：从竖屏方向拖大
const String _toLandscapeMessage = '再放大转到横屏模式，松开回到竖屏模式';

/// 窗口尺寸状态机的阶段
enum _WindowSizePhase {
  /// 尺寸落在有效区间，无遮罩
  normal,

  /// 尺寸落到异常区，遮罩正在渐显
  warning,

  /// 遮罩已铺满，下层内容已让位
  masked,

  /// 正在播放吸附动画
  snapping,
}

/// 最近一次合法区间对应的布局模式，决定遮罩文案与吸附目标
enum _WindowLayoutMode { landscape, portrait }

/// 窗口尺寸控制器：拖到异常区间时罩遮罩，松手后吸附回标准尺寸
///
/// 尺寸来源取 [WidgetsBindingObserver.didChangeMetrics]：窗口每变一次都同步走这里，
/// 拿到的就是布局实际尺寸；window_manager 的 onWindowResize 在 Windows 上只在用户
/// 拖边框时发出（WM_SIZING），这里只用它判断「用户重新接管了窗口」并打断吸附动画
class WindowSizeController extends ChangeNotifier
    with WidgetsBindingObserver, WindowListener {
  WindowSizeController() {
    WidgetsBinding.instance.addObserver(this);
    windowManager.addListener(this);
    _currentSize = _readWindowSize() ?? AppBreakpoints.standardLandscapeSize;
    unawaited(_measureWindowFrame());
    _layoutMode =
        _modeOf(_currentSize) ??
        (AppBreakpoints.isPortraitLayout(_currentSize)
            ? _WindowLayoutMode.portrait
            : _WindowLayoutMode.landscape);
  }

  /// 遮罩渐显时长，[WindowSizeMask] 的 AnimatedOpacity 用同一个值
  static const Duration maskFadeDuration = Duration(milliseconds: 200);

  /// 吸附动画时长
  ///
  /// window_manager 的 setSize(animate: true) 在 Windows 上被原生层丢掉 animate
  /// 字段，只能自己逐帧插值再调用 setSize
  static const Duration snapDuration = Duration(milliseconds: 400);

  /// 异常区尺寸稳定多久算松手
  ///
  /// 窗口管理器没有拖拽结束事件，只能按「尺寸不再变」近似：用户按住拖柄时每帧都在
  /// 改尺寸，350ms 不动基本就是松手了；再短会把「拖到边界停一下接着拖」误判成松手，
  /// 再长则松手后要明显等一截
  static const Duration releaseDelay = Duration(milliseconds: 350);

  /// 逻辑尺寸对比容差
  ///
  /// 窗口按物理像素落、再按 DPI 折回逻辑值，吸附到 360 宽时视图可能只有 359.2；
  /// 差这一点不算「尺寸变了」，否则刚吸附完又会被判成异常区，来回弹
  static const double _sizeTolerance = 2;

  /// 遮罩透明度目标：true 显示、false 隐藏
  bool get maskVisible => _maskVisible;

  /// 遮罩是否已铺满、下层内容是否让位
  bool get contentOffstage => _contentOffstage;

  /// 遮罩提示文案，按最近的布局方向取
  String get maskMessage => _layoutMode == _WindowLayoutMode.landscape
      ? _toPortraitMessage
      : _toLandscapeMessage;

  // ── 状态 ──

  _WindowSizePhase _phase = _WindowSizePhase.normal;
  _WindowLayoutMode _layoutMode = _WindowLayoutMode.landscape;

  /// 布局实际尺寸，逻辑像素
  Size _currentSize = AppBreakpoints.standardLandscapeSize;

  bool _maskVisible = false;
  bool _contentOffstage = false;

  /// 遮罩还没铺满就先松手时记下的吸附目标，铺满后再播
  Size? _pendingSnapTarget;

  /// 窗口外框比 Flutter 视图多出来的部分
  ///
  /// 隐藏标题栏的窗口仍有不可见的边框占位：setSize 给的是外框尺寸，落到视图上会
  /// 少掉这一圈。吸附按视图尺寸算，不给外框补回来，360 宽的竖屏目标落下去视图只有
  /// 347 宽，又掉回异常区来回弹
  Size _windowFrameSize = Size.zero;

  Timer? _releaseTimer;
  Timer? _maskTimer;
  Ticker? _snapTicker;
  Size _snapFrom = Size.zero;
  Size _snapTo = Size.zero;

  /// 接管中的 FlutterError 处理器，及其之前的那一个
  FlutterExceptionHandler? _errorShield;
  FlutterExceptionHandler? _previousErrorHandler;

  // ── 对外入口 ──

  /// 顶栏双击：在标准横屏与标准竖屏之间切换
  ///
  /// 标准横屏 880×495 走横屏布局、标准竖屏 360×800 走竖屏布局，按当前布局模式
  /// 判定就同时覆盖了「已在标准尺寸」与「已在别的尺寸」两种情况
  void toggleLayout() {
    if (!isDesktop) return;
    if (!config.setting.personalizationOptions.topBarDoubleClickResize) return;
    _returnToNormal();
    _startSnap(_toggleTarget, waitMask: false, hideContent: true);
  }

  @override
  void dispose() {
    _releaseTimer?.cancel();
    _releaseTimer = null;
    _maskTimer?.cancel();
    _maskTimer = null;
    _stopTicker();
    _setOverflowShield(false);
    windowManager.removeListener(this);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // ── 尺寸监听 ──

  @override
  void didChangeMetrics() {
    if (!isDesktop) return;
    // 吸附动画自己每帧都在改尺寸，这些回调不是用户意图
    if (_phase == _WindowSizePhase.snapping) return;
    final size = _readWindowSize();
    if (size == null) return;
    if (_sameSize(size, _currentSize)) return;
    _currentSize = size;
    _evaluate();
  }

  /// 用户开始拖边框：动画让位，按用户拖到的尺寸重新判定
  @override
  void onWindowResize() {
    if (_phase != _WindowSizePhase.snapping) return;
    _stopTicker();
    _phase = _contentOffstage
        ? _WindowSizePhase.masked
        : _WindowSizePhase.warning;
    notifyListeners();
    // 尺寸以随后的 didChangeMetrics 为准，这里先按当前尺寸重新等松手
    _evaluate();
  }

  /// 最小化期间没有窗口可吸附，别让松手计时器把窗口尺寸改掉
  @override
  void onWindowMinimize() {
    _releaseTimer?.cancel();
    _releaseTimer = null;
    _stopTicker();
  }

  @override
  void onWindowRestore() {
    if (!isDesktop) return;
    final size = _readWindowSize();
    if (size == null) return;
    _currentSize = size;
    _evaluate();
  }

  // ── 判定与吸附 ──

  /// 按当前尺寸推进状态机：合法就收遮罩，异常就罩遮罩并重新等松手
  void _evaluate() {
    if (_isSettled(_currentSize)) {
      _rememberLayoutMode();
      _returnToNormal();
      return;
    }
    _enterWarning();
    _restartReleaseTimer();
  }

  /// 尺寸是否算「已经停在合法状态」
  ///
  /// 除了落在有效区间，还接受与标准尺寸相差在容差内的值：窗口按物理像素落，
  /// 吸附到 360 宽时视图实际只有 359.2，光按区间硬判会掉出去，用户之后碰一下
  /// 窗口就被当成异常尺寸再吸附一次（真机实测 359.2×800 确实卡在这个边界上）
  bool _isSettled(Size size) {
    if (AppBreakpoints.isInAnyLayoutRange(size)) return true;
    return _sameSize(size, AppBreakpoints.standardPortraitSize) ||
        _sameSize(size, AppBreakpoints.standardLandscapeSize);
  }

  /// 顶栏双击的目标尺寸
  Size get _toggleTarget => AppBreakpoints.isPortraitLayout(_currentSize)
      ? AppBreakpoints.standardLandscapeSize
      : AppBreakpoints.standardPortraitSize;

  void _rememberLayoutMode() {
    final mode =
        _modeOf(_currentSize) ??
        (_sameSize(_currentSize, AppBreakpoints.standardPortraitSize)
            ? _WindowLayoutMode.portrait
            : _sameSize(_currentSize, AppBreakpoints.standardLandscapeSize)
            ? _WindowLayoutMode.landscape
            : null);
    if (mode != null) _layoutMode = mode;
  }

  static _WindowLayoutMode? _modeOf(Size size) {
    if (AppBreakpoints.isInLandscapeRange(size)) {
      return _WindowLayoutMode.landscape;
    }
    if (AppBreakpoints.isInPortraitRange(size)) {
      return _WindowLayoutMode.portrait;
    }
    return null;
  }

  /// 进入异常区：遮罩渐显，铺满后内容让位
  void _enterWarning() {
    if (_maskVisible) return;
    _phase = _WindowSizePhase.warning;
    _setMask(true);
    // 溢出在遮罩渐显期间就已经在刷了，遮罩一露头就得接管
    _setOverflowShield(true);
    _maskTimer = Timer(maskFadeDuration, _onMaskShown);
  }

  /// 遮罩铺满：内容让位，有排队的吸附目标就开始播
  void _onMaskShown() {
    _maskTimer = null;
    if (!_maskVisible) return;
    _phase = _WindowSizePhase.masked;
    _setContentOffstage(true);
    final pending = _pendingSnapTarget;
    if (pending == null) return;
    _pendingSnapTarget = null;
    _startSnap(pending, waitMask: false);
  }

  void _restartReleaseTimer() {
    _releaseTimer?.cancel();
    _releaseTimer = Timer(releaseDelay, _onRelease);
  }

  /// 松手：从横屏方向拖小去竖屏，从竖屏方向拖大去横屏
  void _onRelease() {
    _releaseTimer = null;
    _startSnap(
      _layoutMode == _WindowLayoutMode.landscape
          ? AppBreakpoints.standardPortraitSize
          : AppBreakpoints.standardLandscapeSize,
      waitMask: true,
    );
  }

  /// 把窗口尺寸带到 [target]
  ///
  /// 关掉动画就直接跳变，也不等遮罩那 200ms；开着动画时若遮罩还没铺满，
  /// 先记下目标，等铺满再播。[hideContent] 给不走遮罩的入口用：内容还在画的话
  /// 每帧整棵树都要重绘，400ms 只剩几帧
  void _startSnap(
    Size target, {
    required bool waitMask,
    bool hideContent = false,
  }) {
    if (!config.setting.personalizationOptions.windowSizeTransitionAnimation) {
      _currentSize = target;
      unawaited(_applySize(target));
      _returnToNormal();
      return;
    }
    if (waitMask && !_contentOffstage) {
      _pendingSnapTarget = target;
      return;
    }
    if (hideContent) _setContentOffstage(true);
    _snapFrom = _currentSize;
    _snapTo = target;
    _phase = _WindowSizePhase.snapping;
    _stopTicker();
    _snapTicker = Ticker(_onSnapTick, debugLabel: 'windowSizeSnap')..start();
    notifyListeners();
  }

  void _onSnapTick(Duration elapsed) {
    final progress = (elapsed.inMicroseconds / snapDuration.inMicroseconds)
        .clamp(0.0, 1.0);
    final eased = Curves.easeInOutCubic.transform(progress);
    final size = Size(
      _snapFrom.width + (_snapTo.width - _snapFrom.width) * eased,
      _snapFrom.height + (_snapTo.height - _snapFrom.height) * eased,
    );
    unawaited(_applySize(size));
    if (progress < 1) {
      return;
    }
    _currentSize = _snapTo;
    _stopTicker();
    _returnToNormal();
  }

  /// 回到正常：收掉遮罩与让位，恢复错误处理器
  void _returnToNormal() {
    _releaseTimer?.cancel();
    _releaseTimer = null;
    _maskTimer?.cancel();
    _maskTimer = null;
    _pendingSnapTarget = null;
    _stopTicker();
    _phase = _WindowSizePhase.normal;
    _setMask(false);
    _setContentOffstage(false);
    _setOverflowShield(false);
  }

  // ── 遮罩期接管错误输出 ──

  /// 遮罩期间过滤 overflow：异常尺寸下内容必然溢出，遮罩本身就是遮挡它的
  void _setOverflowShield(bool active) {
    if (active) {
      if (_errorShield != null) return;
      _previousErrorHandler = FlutterError.onError;
      void shield(FlutterErrorDetails details) {
        if (details.exceptionAsString().contains('overflowed')) return;
        (_previousErrorHandler ?? FlutterError.presentError)(details);
      }

      _errorShield = shield;
      FlutterError.onError = shield;
      return;
    }
    final shield = _errorShield;
    if (shield == null) return;
    _errorShield = null;
    // 只还原自己装上的那一个，别盖掉期间别人换的新处理器
    if (FlutterError.onError == shield) {
      FlutterError.onError = _previousErrorHandler;
    }
    _previousErrorHandler = null;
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

  bool _sameSize(Size a, Size b) =>
      (a.width - b.width).abs() < _sizeTolerance &&
      (a.height - b.height).abs() < _sizeTolerance;

  /// 量一次外框与视图的差；窗口刚建好时才拿得到，拿不到就按 0 处理
  Future<void> _measureWindowFrame() async {
    try {
      final windowSize = await windowManager.getSize();
      final viewSize = _readWindowSize();
      if (viewSize == null) return;
      final frameSize = Size(
        windowSize.width - viewSize.width,
        windowSize.height - viewSize.height,
      );
      if (frameSize.width < 0 || frameSize.height < 0) return;
      _windowFrameSize = frameSize;
    } on Object catch (_) {
      // 量不到就按没有外框处理，至少不会把尺寸带偏
    }
  }

  /// 每帧一次 IPC，不能 await，否则帧率被拖慢
  Future<void> _applySize(Size size) async {
    try {
      await windowManager.setSize(
        Size(
          size.width + _windowFrameSize.width,
          size.height + _windowFrameSize.height,
        ),
      );
    } on Object catch (_) {
      // 窗口正在销毁等情况下应用不上，状态机照常走完
    }
  }

  void _stopTicker() {
    _snapTicker?.stop();
    _snapTicker?.dispose();
    _snapTicker = null;
  }

  void _setMask(bool visible) {
    if (_maskVisible == visible) return;
    _maskVisible = visible;
    notifyListeners();
  }

  void _setContentOffstage(bool offstage) {
    if (_contentOffstage == offstage) return;
    _contentOffstage = offstage;
    notifyListeners();
  }
}

/// 异常尺寸遮罩：全屏半透明 + 居中提示
///
/// 不挡鼠标，用户可能还在拖窗口；渐显时长与 [WindowSizeController.maskFadeDuration]
/// 同值，铺满后由控制器把下层内容 Offstage
class WindowSizeMask extends StatelessWidget {
  const WindowSizeMask({
    super.key,
    required this.visible,
    required this.message,
  });

  final bool visible;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final theme = Theme.of(context);
    // 暗色压黑、亮色压白；比 barrier 更实，让底下内容看不清
    final tint = (colors.isDark ? Colors.black : Colors.white).withAlpha(220);
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: WindowSizeController.maskFadeDuration,
        child: ColoredBox(
          color: tint,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.block),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: colors.itemPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
