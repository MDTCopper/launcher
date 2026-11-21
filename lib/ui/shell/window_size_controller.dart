import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../../core/app_config.dart';
import '../../util/io/log.dart';
import '../../util/io/os.dart';
import '../theme/app_colors.dart';
import '../theme/design_system.dart';

/// 异常尺寸遮罩的提示：从横屏方向拖小
const String _toPortraitMessage = '再缩小后松开转到竖屏模式';

/// 异常尺寸遮罩的提示：从竖屏方向拖大
///
/// 松手后实际是放大到横屏，文案跟行为对齐，不再写「松开回到竖屏」
const String _toLandscapeMessage = '再放大后松开转到横屏模式';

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
    _lastDpr = _readDpr();
    _syncPortraitLimit();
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
  /// 字段，只能自己插值再调 setBounds。时长只决定「走多少步、每步多远」，
  /// 真正的开销在窗口变更次数上，见 [_snapSteps]
  static const Duration snapDuration = Duration(milliseconds: 400);

  /// 吸附动画的步数：400ms 走 12 步，约 33ms 一步
  ///
  /// 曾经按 vsync 每帧调一次 setBounds，400ms 内改窗口 ~24 次；Windows 每次都要
  /// DWM 重排 + 引擎重建 rendering surface，真机明显卡顿。降到 12 步既保住缓动观感，
  /// 又把窗口变更次数压掉一半以上
  static const int _snapSteps = 12;

  /// 拿不到「松开边框」事件时的兜底延迟
  ///
  /// Windows / macOS 的原生层会在 `WM_EXITSIZEMOVE` 发 `onWindowResized`，那是
  /// 真正的松手信号；靠「尺寸静默多久」猜松手会在用户按住不动时提前把窗口吸走
  /// （真机实测：拖到禁区停住就自己跳走了）。所以只有拿不到该事件的平台才用这个
  /// 长延迟兜底，防止永远卡在异常区
  static const Duration _releaseFallbackDelay = Duration(milliseconds: 2500);

  /// 本平台是否真的会送 `onWindowResized`（`WM_EXITSIZEMOVE`）
  bool get _hasResizeReleaseEvent =>
      _debugHasResizeReleaseEvent ??
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS);

  /// 覆盖「本平台是否送松手事件」（测试用）
  ///
  /// `flutter test` 默认平台是 android，走不到真实分支；探针要分别验证
  /// 「有事件时只认事件」与「没事件时长兜底」两条路径
  bool? _debugHasResizeReleaseEvent;

  @visibleForTesting
  set debugHasResizeReleaseEvent(bool? value) {
    _debugHasResizeReleaseEvent = value;
  }

  /// 逻辑尺寸对比容差
  ///
  /// 窗口按物理像素落、再按 DPI 折回逻辑值，吸附到 360 宽时视图可能只有 359.2；
  /// 差这一点不算「尺寸变了」，否则刚吸附完又会被判成异常区，来回弹
  static const double _sizeTolerance = 2;

  /// 屏幕工作区底部留出的估算余量
  ///
  /// Flutter 拿不到任务栏 / Dock 的实际高度（`Display` 只给整块屏幕尺寸），
  /// 这里按 80 逻辑像素估算：够 Windows 任务栏 + 一点边距，宁可少用一点也不让
  /// 窗口底边压到任务栏下面去
  static const double _workAreaBottomGap = 80;

  /// 解除最大化后等窗口稳定多久再改尺寸
  ///
  /// unmaximize 之后窗口会有一段还原动画，紧接着 setBounds 会被系统还原动画吞掉，
  /// 等一小段让 metrics 先稳定
  static const Duration _restoreSettleDelay = Duration(milliseconds: 60);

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

  /// 窗口外框比 Flutter 视图多出来的部分，存**物理像素**
  ///
  /// 隐藏标题栏的窗口仍有不可见的边框占位，物理恒定（实测左右各 8、底部 9），
  /// 逻辑值却随 DPI 变。只存逻辑值的话，从 150% 显示器挪到 100% 就偏了：
  /// 吸附到 360 宽会落到 354.7，之后碰一下窗口又被判成异常区
  Size _frameSizePhysical = Size.zero;

  /// 上次测外框时的设备像素比：变化说明换了缩放不同的显示器
  double _lastDpr = 1;

  /// 窗口当前的位置与尺寸（窗口坐标，含不可见边框），吸附时用来钳制回屏幕内
  Rect _lastBounds = Rect.zero;

  Timer? _releaseTimer;
  Timer? _maskTimer;

  /// 吸附动画的定时器：固定步长推进，不跟 vsync（见 [WindowSizeController._snapSteps]）
  Timer? _snapTimer;

  /// 吸附动画已经走到第几步
  int _snapStep = 0;

  Size _snapFrom = Size.zero;
  Size _snapTo = Size.zero;
  Offset _snapFromPos = Offset.zero;
  Offset _snapToPos = Offset.zero;

  /// 本机竖屏高度下限：屏幕太矮时不能死守 720
  ///
  /// 720p 屏扣掉任务栏只剩约 640，若仍按 720 判，吸附到 640 高会被立刻判回
  /// 异常区、再吸附一次，形成自锁
  double _portraitMinHeight = AppBreakpoints.portraitMinHeight;

  /// 正在解除最大化 / 等窗口稳定，挡住重入
  bool _busy = false;

  bool _disposed = false;

  /// 工作区覆盖（测试用）：为 null 时按当前显示器估算
  Rect? _debugWorkArea;

  /// 工作区覆盖（测试用）：设置时同步刷新竖屏下限
  @visibleForTesting
  Rect? get debugWorkAreaOverride => _debugWorkArea;

  @visibleForTesting
  set debugWorkAreaOverride(Rect? area) {
    _debugWorkArea = area;
    _syncPortraitLimit();
  }

  /// 接管中的 FlutterError 处理器，及其之前的那一个
  FlutterExceptionHandler? _errorShield;
  FlutterExceptionHandler? _previousErrorHandler;

  // ── 对外入口 ──

  /// 顶栏双击：在标准横屏与标准竖屏之间切换
  ///
  /// 标准横屏 880×495 走横屏布局、标准竖屏 360×720 走竖屏布局，按当前布局模式
  /// 判定就同时覆盖了「已在标准尺寸」与「已在别的尺寸」两种情况
  void toggleLayout() {
    if (!isDesktop) return;
    if (!config.setting.personalizationOptions.topBarDoubleClickResize) return;
    // 吸附动画还在跑：这一下当误触。从半路尺寸起跳会让窗口明显顿一下
    if (_phase == _WindowSizePhase.snapping) return;
    if (_busy) return;
    _returnToNormal();
    unawaited(_toggleAfterRestore());
  }

  /// 双击切换的异步壳：先解除最大化，再决定目标尺寸
  ///
  /// 最大化状态下直接逐帧改尺寸并不成立：系统还压着最大化，setBounds 会被忽略，
  /// 而状态机已经以为到了目标尺寸，两边脱节（内部尺寸与真实窗口对不上）
  Future<void> _toggleAfterRestore() async {
    _busy = true;
    var wasMaximized = false;
    try {
      wasMaximized = await windowManager.isMaximized();
      if (wasMaximized) {
        await windowManager.unmaximize();
        await Future<void>.delayed(_restoreSettleDelay);
      }
    } on Object catch (_) {
      // 问不到就按没最大化处理，至少还能走正常吸附
    } finally {
      _busy = false;
    }
    if (_disposed) return;
    // 解除最大化后视图尺寸变了，重新读一次再算目标
    final size = _readWindowSize();
    if (size != null) _currentSize = size;
    await _measureWindowFrame();
    if (_disposed) return;
    // 刚从最大化还原：窗口还在系统还原动画里，逐帧 setBounds 会被吞，
    // 直接硬设到目标更稳（用户看到的是「还原 + 落位」两步，不是 400ms 空白）
    _startSnap(
      _clampToWorkArea(_toggleTarget),
      waitMask: false,
      hideContent: true,
      instant: wasMaximized,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _releaseTimer?.cancel();
    _releaseTimer = null;
    _maskTimer?.cancel();
    _maskTimer = null;
    _stopSnapTicking();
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
    // 挪到缩放不同的显示器：物理尺寸没变、只是 DPR 变了，逻辑尺寸随之跳一截
    // 这不是用户改窗口，判异常会把窗口强制改掉
    final dpr = _readDpr();
    if ((dpr - _lastDpr).abs() > 0.01) {
      _lastDpr = dpr;
      _syncPortraitLimit();
      unawaited(_measureWindowFrame());
      final rescaled = _readWindowSize();
      if (rescaled != null) _currentSize = rescaled;
      _returnToNormal();
      return;
    }
    final size = _readWindowSize();
    if (size == null) return;
    if (_sameSize(size, _currentSize)) return;
    _currentSize = size;
    _evaluate();
  }

  /// 用户松开窗口边框（原生 WM_EXITSIZEMOVE）
  ///
  /// 比「尺寸静默 350ms」可靠得多：拖到边界停一下再接着拖，静默法会误判成松手、
  /// 提前把窗口吸走。这个事件只在松手时发
  @override
  void onWindowResized() {
    if (!isDesktop) return;
    if (_phase != _WindowSizePhase.warning &&
        _phase != _WindowSizePhase.masked) {
      return;
    }
    _onRelease();
  }

  /// 窗口被最大化：尺寸交给系统，先收掉遮罩与动画，别跟系统抢
  @override
  void onWindowMaximize() {
    _releaseTimer?.cancel();
    _releaseTimer = null;
    _stopSnapTicking();
    _returnToNormal();
    final size = _readWindowSize();
    if (size != null) _currentSize = size;
    notifyListeners();
  }

  /// 解除最大化：外框与尺寸都变了，重新量
  @override
  void onWindowUnmaximize() {
    _stopSnapTicking();
    _returnToNormal();
    final size = _readWindowSize();
    if (size != null) _currentSize = size;
    unawaited(_measureWindowFrame());
    notifyListeners();
  }

  /// 用户开始拖边框：动画让位，按用户拖到的尺寸重新判定
  @override
  void onWindowResize() {
    if (_phase != _WindowSizePhase.snapping) return;
    _stopSnapTicking();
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
    _stopSnapTicking();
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
    if (_isInAnyLayoutRange(size)) return true;
    return _sameSize(
          size,
          _clampToWorkArea(AppBreakpoints.standardPortraitSize),
        ) ||
        _sameSize(size, _clampToWorkArea(AppBreakpoints.standardLandscapeSize));
  }

  /// 竖屏区间：高度下限取本机实际可用值，屏幕太矮时跟着放宽
  bool _isInPortraitRange(Size size) =>
      size.width >= AppBreakpoints.portraitMinWidth &&
      size.width <= AppBreakpoints.portraitMaxWidth &&
      size.height >= _portraitMinHeight;

  bool _isInAnyLayoutRange(Size size) =>
      AppBreakpoints.isInLandscapeRange(size) || _isInPortraitRange(size);

  /// 顶栏双击的目标尺寸
  Size get _toggleTarget => AppBreakpoints.isPortraitLayout(_currentSize)
      ? AppBreakpoints.standardLandscapeSize
      : AppBreakpoints.standardPortraitSize;

  void _rememberLayoutMode() {
    final mode =
        _modeOf(_currentSize) ??
        (_sameSize(
              _currentSize,
              _clampToWorkArea(AppBreakpoints.standardPortraitSize),
            )
            ? _WindowLayoutMode.portrait
            : _sameSize(
                _currentSize,
                _clampToWorkArea(AppBreakpoints.standardLandscapeSize),
              )
            ? _WindowLayoutMode.landscape
            : null);
    if (mode != null) _layoutMode = mode;
  }

  _WindowLayoutMode? _modeOf(Size size) {
    if (AppBreakpoints.isInLandscapeRange(size)) {
      return _WindowLayoutMode.landscape;
    }
    if (_isInPortraitRange(size)) {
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

  /// 尺寸变化后重新起兜底计时
  ///
  /// 有 `onWindowResized` 的平台**不装定时器**：松手只认那个事件，用户按住不动
  /// 多久都不会被吸走；没有该事件的平台（Linux）才用长延迟兜底，避免永远卡住
  void _restartReleaseTimer() {
    _releaseTimer?.cancel();
    _releaseTimer = null;
    if (_hasResizeReleaseEvent) return;
    _releaseTimer = Timer(_releaseFallbackDelay, _onRelease);
  }

  /// 松手：从横屏方向拖小去竖屏，从竖屏方向拖大去横屏
  void _onRelease() {
    _releaseTimer?.cancel();
    _releaseTimer = null;
    _startSnap(
      _clampToWorkArea(
        _layoutMode == _WindowLayoutMode.landscape
            ? AppBreakpoints.standardPortraitSize
            : AppBreakpoints.standardLandscapeSize,
      ),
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
    bool instant = false,
  }) {
    // 目标就是新的布局方向：吸附完成后 didChangeMetrics 会因容差提前 return，
    // 这里不补的话，下一次拖拽的文案与吸附目标会整个反过来
    _layoutMode = _modeOf(target) ?? _layoutMode;
    final clamped = _clampToWorkArea(target);
    if (instant ||
        !config.setting.personalizationOptions.windowSizeTransitionAnimation) {
      _currentSize = clamped;
      unawaited(_applyTarget(clamped));
      _returnToNormal();
      return;
    }
    if (waitMask && !_contentOffstage) {
      _pendingSnapTarget = clamped;
      return;
    }
    if (hideContent) _setContentOffstage(true);
    _snapFrom = _currentSize;
    _snapTo = clamped;
    _snapFromPos = _lastBounds.topLeft;
    // 尺寸大了可能顶出屏幕右 / 下边缘，先把窗口位置收回来再动
    _snapToPos = _clampPosition(
      _snapFromPos,
      Size(
        clamped.width + _frameLogical.width,
        clamped.height + _frameLogical.height,
      ),
    );
    _phase = _WindowSizePhase.snapping;
    _startSnapTicking();
    notifyListeners();
  }

  /// 按固定步长推进吸附
  ///
  /// 不用 Ticker：它跟着 vsync 走，120Hz 屏上步数会翻倍、每次都调 setBounds，
  /// 正是卡顿的来源；固定 33ms 一步在什么刷新率下都是 12 次窗口变更
  void _startSnapTicking() {
    _stopSnapTicking();
    _snapStep = 0;
    final stepMs = math.max(
      1,
      (snapDuration.inMilliseconds / _snapSteps).round(),
    );
    _snapTimer = Timer.periodic(
      Duration(milliseconds: stepMs),
      (_) => _onSnapStep(),
    );
  }

  void _onSnapStep() {
    if (_disposed) {
      _stopSnapTicking();
      return;
    }
    _snapStep++;
    final progress = (_snapStep / _snapSteps).clamp(0.0, 1.0);
    final eased = Curves.easeInOutCubic.transform(progress);
    final size = Size(
      _snapFrom.width + (_snapTo.width - _snapFrom.width) * eased,
      _snapFrom.height + (_snapTo.height - _snapFrom.height) * eased,
    );
    final position = Offset(
      _snapFromPos.dx + (_snapToPos.dx - _snapFromPos.dx) * eased,
      _snapFromPos.dy + (_snapToPos.dy - _snapFromPos.dy) * eased,
    );
    unawaited(_applyBounds(position, size));
    if (progress < 1) {
      return;
    }
    _currentSize = _snapTo;
    _stopSnapTicking();
    _returnToNormal();
  }

  /// 回到正常：收掉遮罩与让位，恢复错误处理器
  void _returnToNormal() {
    _releaseTimer?.cancel();
    _releaseTimer = null;
    _maskTimer?.cancel();
    _maskTimer = null;
    _pendingSnapTarget = null;
    _stopSnapTicking();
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

  /// 目标尺寸钳到工作区内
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

  /// 竖屏高度下限跟随屏幕：屏幕太矮时不能死守 720，否则吸附完立刻又判异常
  void _syncPortraitLimit() {
    final area = _workAreaLogical();
    _portraitMinHeight = area == null
        ? AppBreakpoints.portraitMinHeight
        : math.min(AppBreakpoints.portraitMinHeight, area.height);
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

  /// 吸附 / 切换时把窗口带到目标位置与视图尺寸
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

  /// 不走动画的硬设：保持当前位置，只换尺寸（越界才拉回）
  Future<void> _applyTarget(Size viewSize) async {
    await _applyBounds(_lastBounds.topLeft, viewSize);
  }

  void _stopSnapTicking() {
    _snapTimer?.cancel();
    _snapTimer = null;
    _snapStep = 0;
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
