import 'package:flutter/material.dart';

/// 窄屏底部导航收纳球停靠的侧边
enum ShellBottomNavDockSide { left, right }

/// 窄屏底部导航的全局占位快照
///
/// 由 [ShellBottomNav] 实时更新，通过 [ShellBottomNavScope] 向下广播给所有页面：
/// - 展开态与长按拖动中（C 方案）：[docked] 为 false，[bottomReserve] 保留浮岛高度，
///   底部固定控件不会在手未松开时突然往下掉
/// - 收纳贴边后（B 方案）：[docked] 为 true，[bottomReserve] 回落到仅底部安全区，
///   同时在停靠侧给出 [leftObstacle] / [rightObstacle]，供通栏底部控件平滑让开圆球
@immutable
class ShellBottomNavState {
  const ShellBottomNavState({
    required this.active,
    required this.docked,
    required this.dockSide,
    required this.bottomReserve,
    required this.leftObstacle,
    required this.rightObstacle,
  });

  /// 无底部导航（横屏或脱离外壳环境）
  static const ShellBottomNavState none = ShellBottomNavState(
    active: false,
    docked: false,
    dockSide: null,
    bottomReserve: 0,
    leftObstacle: 0,
    rightObstacle: 0,
  );

  /// 当前是否处于存在窄屏底部导航的布局
  final bool active;

  /// 是否已松手确认收纳为侧边圆球
  final bool docked;

  /// 收纳态圆球贴靠的侧边；未收纳时为 null
  final ShellBottomNavDockSide? dockSide;

  /// 底部应避让的高度（含底部安全区）
  final double bottomReserve;

  /// 收纳态圆球在左侧占用的水平避让宽度
  final double leftObstacle;

  /// 收纳态圆球在右侧占用的水平避让宽度
  final double rightObstacle;

  /// 浮岛当前是否展开（占底）
  bool get isIslandExpanded => active && !docked;

  @override
  bool operator ==(Object other) {
    return other is ShellBottomNavState &&
        other.active == active &&
        other.docked == docked &&
        other.dockSide == dockSide &&
        other.bottomReserve == bottomReserve &&
        other.leftObstacle == leftObstacle &&
        other.rightObstacle == rightObstacle;
  }

  @override
  int get hashCode => Object.hash(
    active,
    docked,
    dockSide,
    bottomReserve,
    leftObstacle,
    rightObstacle,
  );
}

/// 全局底部导航占位控制器：外壳持有，[ShellBottomNav] 写入
class ShellBottomNavController extends ValueNotifier<ShellBottomNavState> {
  ShellBottomNavController() : super(ShellBottomNavState.none);

  void update(ShellBottomNavState next) {
    if (value == next) return;
    value = next;
  }

  void clear() => update(ShellBottomNavState.none);
}

/// 将 [ShellBottomNavController] 注入页面树
class ShellBottomNavScope extends InheritedNotifier<ShellBottomNavController> {
  const ShellBottomNavScope({
    super.key,
    required ShellBottomNavController controller,
    required super.child,
  }) : super(notifier: controller);
}

/// 读取当前底部导航占位状态的门面
abstract final class ShellBottomNavInsets {
  static ShellBottomNavState of(BuildContext context) {
    return maybeOf(context) ?? ShellBottomNavState.none;
  }

  static ShellBottomNavState? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<ShellBottomNavScope>()
        ?.notifier
        ?.value;
  }
}

/// 滚动列表末尾用的全局占位器：随浮岛展开 / 收纳平滑伸缩高度
///
/// 滚动类页面（如版本选择页）内容直接铺到磨砂浮岛下方，只需把本组件放在列表末尾，
/// 滚到底时末条不会压在浮岛后面；收纳成圆球后底部多余留白自动收回
class ShellBottomNavSpacer extends StatelessWidget {
  const ShellBottomNavSpacer({
    super.key,
    this.extra = 0,
    this.duration = const Duration(milliseconds: 260),
    this.curve = Curves.easeOutCubic,
  });

  /// 额外保留的底部间距
  final double extra;
  final Duration duration;
  final Curve curve;

  @override
  Widget build(BuildContext context) {
    final state = ShellBottomNavInsets.of(context);
    final height = (state.active ? state.bottomReserve : 0.0) + extra;
    return AnimatedContainer(
      duration: duration,
      curve: curve,
      height: height,
    );
  }
}

/// 底部固定控件用的全局避让包装（如主页启动舱）
///
/// - 浮岛展开与长按拖动中：底部平滑抬升至浮岛上方
/// - 松手收纳贴边后：平滑落回窗口底部，并在 [avoidDockedSide] 为 true 时
///   在圆球停靠一侧平滑让出水平空间，避免圆球遮挡启动舱边角
class ShellBottomNavAvoidance extends StatelessWidget {
  const ShellBottomNavAvoidance({
    super.key,
    required this.child,
    this.avoidDockedSide = true,
    this.duration = const Duration(milliseconds: 260),
    this.curve = Curves.easeOutCubic,
  });

  final Widget child;
  final bool avoidDockedSide;
  final Duration duration;
  final Curve curve;

  @override
  Widget build(BuildContext context) {
    final state = ShellBottomNavInsets.of(context);
    final padding = state.active
        ? EdgeInsets.only(
            bottom: state.bottomReserve,
            left: avoidDockedSide ? state.leftObstacle : 0,
            right: avoidDockedSide ? state.rightObstacle : 0,
          )
        : EdgeInsets.zero;

    return AnimatedPadding(
      duration: duration,
      curve: curve,
      padding: padding,
      child: child,
    );
  }
}
