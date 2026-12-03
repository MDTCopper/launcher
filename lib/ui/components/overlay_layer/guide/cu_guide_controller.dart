import 'dart:async';

import 'package:flutter/widgets.dart';

/// 引导气泡相对高亮目标的偏好方位
enum CuGuidePlacement { auto, top, bottom, left, right }

/// 引导会话结束的原因
enum CuGuideFinishReason {
  /// 走完所有有效步骤并正常结束
  completed,

  /// 用户主动关闭或跳过
  dismissed,

  /// 引导过程中切去无关路由等外部原因中止
  aborted,
}

/// 单个引导目标在浮层坐标系中的测量结果
@immutable
class CuGuideTargetMetrics {
  const CuGuideTargetMetrics({
    required this.rect,
    required this.borderRadius,
    required this.spotlightPadding,
    required this.context,
  });

  final Rect rect;
  final double borderRadius;
  final EdgeInsets spotlightPadding;
  final BuildContext context;

  /// 镂空外扩矩形
  Rect get holeRect => spotlightPadding.inflateRect(rect);

  /// 同心圆角镂空框
  RRect get holeRRect => RRect.fromRectAndRadius(
    holeRect,
    Radius.circular(borderRadius + 4),
  );
}

/// 锚点注册句柄，由 [CuGuideTarget] 内部实现
abstract interface class CuGuideTargetHandle {
  bool get isMounted;
  CuGuideTargetMetrics? measureRelativeTo(RenderObject ancestor);
}

/// 单步引导配置
class CuGuideStep {
  const CuGuideStep({
    required this.title,
    required this.description,
    this.targetIds = const [],
    this.requiredRoute,
    this.badgeText,
    this.preferredPlacement = CuGuidePlacement.auto,
    this.allowTargetInteraction = false,
    this.softFollow = false,
    this.completeActionId,
    this.skipIf,
    this.primaryLabel,
    this.onPrimaryAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  });

  final String title;
  final String description;

  /// 按优先级排列的锚点标识列表；空列表表示居中说明卡
  final List<String> targetIds;

  /// 本步期望所在的路由名；不在该路由时由控制器触发切换
  final String? requiredRoute;

  /// 可选操作提示微徽标，如「右键 / 长按」
  final String? badgeText;

  /// 气泡偏好方位，默认自动挑选空间最充裕一侧
  final CuGuidePlacement preferredPlacement;

  /// 镂空区域是否放行真实点击到底层控件
  final bool allowTargetInteraction;

  /// 无暗罩浮标模式：不锁定页面，只高亮目标描边并展示角落轻提示条
  final bool softFollow;

  /// 收到同标识的 [CuGuideController.notifyAction] 后自动进下一步
  final String? completeActionId;

  /// 返回 true 时动态跳过该步骤
  final bool Function()? skipIf;

  /// 覆盖默认主按钮文案
  final String? primaryLabel;

  /// 点击主按钮时附带执行的动作
  final Future<void> Function()? onPrimaryAction;

  /// 末步可选附加行动按钮文案
  final String? secondaryActionLabel;

  /// 点击附加行动按钮时触发，同时按完成收尾
  final VoidCallback? onSecondaryAction;
}

/// 一次完整的引导流程
class CuGuideFlow {
  const CuGuideFlow({
    required this.id,
    required this.steps,
    this.lightScrim = false,
    this.onFinished,
  });

  /// 流程唯一标识，供业务层做持久化记录
  final String id;
  final List<CuGuideStep> steps;

  /// 单步轻提示可启用更浅的暗罩，降低视觉打断感
  final bool lightScrim;

  /// 会话结束回调，区分完成、跳过与中止
  final void Function(CuGuideFinishReason reason)? onFinished;
}

/// 引导会话控制器与锚点注册表
class CuGuideController extends ChangeNotifier {
  CuGuideController({
    this.routeNavigator,
    this.currentRouteProvider,
  });

  /// 全局默认控制器，供外壳与业务页面直接使用
  static final CuGuideController instance = CuGuideController();

  /// 跨页切路由回调，业务壳接入时注入
  Future<void> Function(String route)? routeNavigator;

  /// 查询当前路由名，用于判断是否需要跳转与检测用户中途切页
  String? Function()? currentRouteProvider;

  final Map<String, List<CuGuideTargetHandle>> _targets = {};

  CuGuideFlow? _flow;
  int _stepIndex = -1;
  int _sessionId = 0;
  bool _navigatingForGuide = false;

  /// 引导是否正在展示
  bool get isActive =>
      _flow != null && _stepIndex >= 0 && _stepIndex < _flow!.steps.length;

  /// 当前运行中的流程
  CuGuideFlow? get currentFlow => _flow;

  /// 当前步骤
  CuGuideStep? get currentStep => isActive ? _flow!.steps[_stepIndex] : null;

  /// 当前步骤在原始列表中的下标
  int get currentStepIndex => _stepIndex;

  /// 每次启动会话递增，用于取消过期异步回调
  int get sessionId => _sessionId;

  /// 当前流程中未被 [CuGuideStep.skipIf] 跳过的步骤下标列表
  List<int> get visibleStepIndices {
    final flow = _flow;
    if (flow == null) return const [];
    final indices = <int>[];
    for (var index = 0; index < flow.steps.length; index++) {
      final step = flow.steps[index];
      if (index == _stepIndex || !(step.skipIf?.call() ?? false)) {
        indices.add(index);
      }
    }
    return indices;
  }

  /// 当前步骤在可见步骤中的序号，从 0 开始
  int get visibleStepPosition {
    if (!isActive) return -1;
    return visibleStepIndices.indexOf(_stepIndex);
  }

  /// 当前可见步骤总数
  int get visibleStepCount => visibleStepIndices.length;

  bool get isFirstStep => visibleStepPosition <= 0;

  bool get isLastStep {
    final indices = visibleStepIndices;
    return indices.isEmpty || _stepIndex == indices.last;
  }

  /// 注册页面或外壳上的引导锚点
  void registerTarget(String id, CuGuideTargetHandle handle) {
    final list = _targets.putIfAbsent(id, () => <CuGuideTargetHandle>[]);
    list.remove(handle);
    list.add(handle);
    if (isActive && (currentStep?.targetIds.contains(id) ?? false)) {
      notifyListeners();
    }
  }

  /// 注销锚点
  void unregisterTarget(String id, CuGuideTargetHandle handle) {
    final list = _targets[id];
    if (list == null) return;
    list.remove(handle);
    if (list.isEmpty) {
      _targets.remove(id);
    }
  }

  /// 按优先级列表解析首个已挂载且有尺寸的目标
  CuGuideTargetMetrics? resolveTarget(
    List<String> targetIds,
    RenderObject ancestor,
  ) {
    for (final id in targetIds) {
      final list = _targets[id];
      if (list == null || list.isEmpty) continue;
      // 倒序取最新挂载实例，兼容转场期间双页同台
      for (var index = list.length - 1; index >= 0; index--) {
        final handle = list[index];
        if (!handle.isMounted) continue;
        final metrics = handle.measureRelativeTo(ancestor);
        if (metrics != null) return metrics;
      }
    }
    return null;
  }

  /// 启动一段引导流程；已有进行中流程时会先中止旧流程
  void start(CuGuideFlow flow) {
    if (isActive) {
      dismiss(reason: CuGuideFinishReason.aborted);
    }
    final firstIndex = _findNextValidIndex(flow.steps, 0);
    if (firstIndex == -1) {
      flow.onFinished?.call(CuGuideFinishReason.completed);
      return;
    }
    _sessionId++;
    _flow = flow;
    _stepIndex = firstIndex;
    notifyListeners();
    unawaited(_ensureStepRoute(_sessionId, flow.steps[firstIndex]));
  }

  /// 推进到下一步；已在末步则按完成收尾
  Future<void> next() async {
    if (!isActive) return;
    final flow = _flow!;
    final step = flow.steps[_stepIndex];
    final activeSession = _sessionId;

    if (step.onPrimaryAction != null) {
      await step.onPrimaryAction!();
      if (_sessionId != activeSession || !isActive) return;
    }

    final nextIndex = _findNextValidIndex(flow.steps, _stepIndex + 1);
    if (nextIndex == -1) {
      _finish(CuGuideFinishReason.completed);
      return;
    }
    _stepIndex = nextIndex;
    notifyListeners();
    unawaited(_ensureStepRoute(activeSession, flow.steps[nextIndex]));
  }

  /// 返回上一条有效步骤
  void previous() {
    if (!isActive) return;
    final flow = _flow!;
    final prevIndex = _findPreviousValidIndex(flow.steps, _stepIndex - 1);
    if (prevIndex == -1) return;
    _stepIndex = prevIndex;
    notifyListeners();
    unawaited(_ensureStepRoute(_sessionId, flow.steps[prevIndex]));
  }

  /// 执行末步附加行动并按完成收尾
  void triggerSecondaryAction() {
    if (!isActive) return;
    final action = currentStep?.onSecondaryAction;
    _finish(CuGuideFinishReason.completed);
    action?.call();
  }

  /// 主动关闭或中止引导
  void dismiss({CuGuideFinishReason reason = CuGuideFinishReason.dismissed}) {
    if (!isActive) return;
    _finish(reason);
  }

  /// 实操步完成通知：命中当前步骤的 [CuGuideStep.completeActionId] 时自动推进
  void notifyAction(String actionId) {
    if (!isActive) return;
    final expected = currentStep?.completeActionId;
    if (expected == null || expected != actionId) return;
    final activeSession = _sessionId;
    // 延迟到微任务队列，让底层按钮自身的回调先完成
    Future<void>.microtask(() {
      if (_sessionId != activeSession || !isActive) return;
      if (currentStep?.completeActionId == actionId) {
        unawaited(next());
      }
    });
  }

  /// 外部路由变化通知：切到与当前步骤无关的页面时安全中止引导
  void onRouteChanged(String? routeName) {
    if (!isActive || _navigatingForGuide) return;
    final requiredRoute = currentStep?.requiredRoute;
    if (requiredRoute == null || routeName == null) return;
    if (routeName == requiredRoute) return;

    // 允许用户亲自点目标进入下一步所在路由
    final flow = _flow!;
    final nextIndex = _findNextValidIndex(flow.steps, _stepIndex + 1);
    if (nextIndex != -1 && flow.steps[nextIndex].requiredRoute == routeName) {
      _stepIndex = nextIndex;
      notifyListeners();
      return;
    }
    dismiss(reason: CuGuideFinishReason.aborted);
  }

  int _findNextValidIndex(List<CuGuideStep> steps, int startIndex) {
    for (var index = startIndex; index < steps.length; index++) {
      if (!(steps[index].skipIf?.call() ?? false)) return index;
    }
    return -1;
  }

  int _findPreviousValidIndex(List<CuGuideStep> steps, int startIndex) {
    for (var index = startIndex; index >= 0; index--) {
      if (!(steps[index].skipIf?.call() ?? false)) return index;
    }
    return -1;
  }

  Future<void> _ensureStepRoute(int activeSession, CuGuideStep step) async {
    final targetRoute = step.requiredRoute;
    final navigator = routeNavigator;
    if (targetRoute == null || navigator == null) return;
    if (currentRouteProvider?.call() == targetRoute) return;

    _navigatingForGuide = true;
    try {
      await navigator(targetRoute);
    } finally {
      _navigatingForGuide = false;
    }
    if (_sessionId == activeSession && isActive) {
      notifyListeners();
    }
  }

  void _finish(CuGuideFinishReason reason) {
    final finishedFlow = _flow;
    _flow = null;
    _stepIndex = -1;
    notifyListeners();
    finishedFlow?.onFinished?.call(reason);
  }
}
