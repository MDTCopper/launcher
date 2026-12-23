import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

/// 内核开关：52×32 轨道、2px 描边、球体拉伸、弹簧回弹、拖动切换、球内 叉→勾 形变
class CuSwitch extends StatelessWidget {
  const CuSwitch({
    super.key,
    required this.value,
    this.onChanged,
    this.enabled = true,
  });

  /// 原生开关的默认热区高度（单行设置 tile 也按它对齐）
  static const double height = _CuSwitchTrack.height;

  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final canTap = enabled && onChanged != null;
    return CuPressableHoverGuard(
      active: canTap,
      child: _CuSwitchTrack(
        skin: cuSkinOf(context),
        value: value,
        onTap: () => onChanged?.call(!value),
        enabled: canTap,
      ),
    );
  }
}

class _CuSwitchTrack extends StatefulWidget {
  const _CuSwitchTrack({
    required this.skin,
    required this.value,
    required this.onTap,
    this.enabled = true,
  });

  /// 原生开关的默认高度（含点按热区），单行设置 tile 也按它对齐
  static const double height = kMinInteractiveDimension;

  final CuSkin skin;
  final bool value;
  final VoidCallback onTap;
  final bool enabled;

  @override
  State<_CuSwitchTrack> createState() => _CuSwitchTrackState();
}

class _CuSwitchTrackState extends State<_CuSwitchTrack>
    with TickerProviderStateMixin {
  static const double _trackWidth = 52;
  static const double _trackHeight = 32;
  static const double _thumbSize = 24;
  static const double _pad = 4;

  /// 按住 / 拖动时球被拉长到多少（M3 的「球被拉伸」）
  static const double _stretchExtra = 12;

  /// 松手回弹用弹簧（阻尼比 ≈ 0.6，会有一点点过冲，看起来像回弹）
  static const SpringDescription _spring = SpringDescription(
    mass: 1,
    stiffness: 550,
    damping: 28,
  );

  /// 允许一点越界，过冲才画得出来（画的时候再夹回 0~1）
  late final AnimationController _position = AnimationController(
    vsync: this,
    lowerBound: -0.04,
    upperBound: 1.04,
    duration: const Duration(milliseconds: 220),
    value: widget.value ? 1 : 0,
  );
  late final AnimationController _stretch = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 140),
  );

  bool _dragging = false;
  double _velocity = 0;
  double _lastT = 0;
  Duration _lastStamp = Duration.zero;

  @override
  void didUpdateWidget(covariant _CuSwitchTrack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value && !_dragging) {
      _settle(widget.value ? 1 : 0);
    }
  }

  @override
  void dispose() {
    _position.dispose();
    _stretch.dispose();
    super.dispose();
  }

  /// 用弹簧把 t 落到目标值（回弹动画）
  void _settle(double target) {
    _position.animateWith(
      SpringSimulation(_spring, _position.value, target, 0),
    );
  }

  /// 把拖动横坐标换算成 0~1 的 t（球心跟着指针）
  double _tForDx(double dx) {
    final thumb = _thumbSize + _stretchExtra * _stretch.value;
    final travel = _trackWidth - _pad * 2 - thumb;
    if (travel <= 0) return 0;
    return ((dx - _pad - thumb / 2) / travel).clamp(0.0, 1.0);
  }

  void _onDragStart(DragStartDetails details) {
    _dragging = true;
    _position.stop();
    _stretch.animateTo(1, duration: const Duration(milliseconds: 120));
    _lastT = _position.value;
    _lastStamp = Duration.zero;
    _velocity = 0;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final t = _tForDx(details.localPosition.dx);
    _position.value = t;
    final stamp = details.sourceTimeStamp;
    if (stamp != null && _lastStamp != Duration.zero) {
      final dt = (stamp - _lastStamp).inMicroseconds / 1e6;
      if (dt > 0) _velocity = ((t - _lastT) / dt).clamp(-6.0, 6.0);
    }
    _lastStamp = stamp ?? _lastStamp;
    _lastT = t;
  }

  void _onDragEnd(DragEndDetails details) {
    _dragging = false;
    _stretch.animateTo(0, duration: const Duration(milliseconds: 160));
    // 惯性：往哪边甩就翻到哪边，否则看位置过半没有
    final target = (_position.value + _velocity * 0.05) >= 0.5 ? 1.0 : 0.0;
    _position.animateWith(
      SpringSimulation(_spring, _position.value, target, _velocity),
    );
    if ((target > 0.5) != widget.value) widget.onTap();
    _velocity = 0;
  }

  @override
  Widget build(BuildContext context) {
    final skin = widget.skin;
    final enabled = widget.enabled;
    // 暗色圆球掺主题色（用户 2026-11-04「圆球主题色再明显一点」）：22% → 38%
    final thumbOn = skin.dark
        ? Color.lerp(skin.sunken, skin.accent, 0.38)!
        : skin.surface;
    return SizedBox(
      width: _trackWidth,
      height: _CuSwitchTrack.height,
      child: Center(
        child: MouseRegion(
          cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // 点按：按下先拉长球，松手弹回
            onTapDown: enabled
                ? (_) => _stretch.animateTo(
                    1,
                    duration: const Duration(milliseconds: 110),
                  )
                : null,
            onTapUp: enabled
                ? (_) => _stretch.animateTo(
                    0,
                    duration: const Duration(milliseconds: 160),
                  )
                : null,
            onTapCancel: enabled
                ? () => _stretch.animateTo(
                    0,
                    duration: const Duration(milliseconds: 160),
                  )
                : null,
            onTap: enabled
                ? () {
                    final target = widget.value ? 0.0 : 1.0;
                    _settle(target);
                    widget.onTap();
                  }
                : null,
            // 横向拖动：球跟手、松手回弹到最近的一边
            onHorizontalDragStart: enabled ? _onDragStart : null,
            onHorizontalDragUpdate: enabled ? _onDragUpdate : null,
            onHorizontalDragEnd: enabled ? _onDragEnd : null,
            child: Semantics(
              toggled: widget.value,
              enabled: enabled,
              child: AnimatedBuilder(
                animation: Listenable.merge([_position, _stretch]),
                builder: (context, _) {
                  // 过冲夹回来再画，位置与颜色仍按夹过的 t
                  final t = _position.value.clamp(0.0, 1.0);
                  final stretch = Curves.easeOutCubic.transform(_stretch.value);
                  final thumbWidth = _thumbSize + _stretchExtra * stretch;
                  // 禁用时不保留强调色（与 M3 一致）：轨道回到凹槽面，球退成 38% 的字色
                  final trackColor = enabled
                      ? Color.lerp(skin.sunken, skin.accent, t)!
                      : skin.sunken;
                  // 淡出用「同色零透明」：和 `Colors.transparent`（透明黑）插值时，
                  // 中间帧是半透明黑 ⇒ 开关切换时描边会先发一瞬暗边
                  final borderColor = enabled
                      ? Color.lerp(
                          skin.controlBorder,
                          skin.controlBorder.withAlpha(0),
                          t,
                        )!
                      : skin.controlBorderDisabled;
                  final thumbColor = enabled
                      ? Color.lerp(skin.textTertiary, thumbOn, t)!
                      : skin.textDisabled;
                  return Stack(
                    children: [
                      Container(
                        width: _trackWidth,
                        height: _trackHeight,
                        decoration: BoxDecoration(
                          color: trackColor,
                          borderRadius: BorderRadius.circular(_trackHeight / 2),
                          // 自研就把边缘加厚：常态 2px（原生是 1px），开态一起淡出
                          border: Border.all(color: borderColor, width: 2),
                        ),
                      ),
                      Positioned(
                        left: _pad + (_trackWidth - thumbWidth - _pad * 2) * t,
                        top: (_trackHeight - _thumbSize) / 2,
                        width: thumbWidth,
                        height: _thumbSize,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: thumbColor,
                            borderRadius: BorderRadius.circular(_thumbSize / 2),
                          ),
                          child: enabled
                              ? Center(
                                  child: CustomPaint(
                                    size: const Size.square(15),
                                    painter: _SwitchGlyphPainter(
                                      t: t,
                                      onColor: skin.accent,
                                      offColor: skin.dark
                                          ? skin.page
                                          : skin.surface,
                                    ),
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 叉 → 勾的形变：两条笔画各自的端点线性插值（叉的两条对角线正好滑成勾的两段折线）
class _SwitchGlyphPainter extends CustomPainter {
  const _SwitchGlyphPainter({
    required this.t,
    required this.onColor,
    required this.offColor,
  });

  final double t;
  final Color onColor;
  final Color offColor;

  @override
  void paint(Canvas canvas, Size size) {
    Offset p(double x, double y) => Offset(x * size.width, y * size.height);
    final paint = Paint()
      ..color = Color.lerp(offColor, onColor, t)!
      // 加厚：笔画取边长 17%（16 的球里约 2.7）
      ..strokeWidth = size.width * 0.17
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    // 笔画一：叉的左上一笔 → 勾的短边
    canvas.drawLine(
      Offset.lerp(p(0.28, 0.28), p(0.26, 0.56), t)!,
      Offset.lerp(p(0.72, 0.72), p(0.45, 0.74), t)!,
      paint,
    );
    // 笔画二：叉的右上一笔 → 勾的长边（终点重合在勾的拐点上）
    canvas.drawLine(
      Offset.lerp(p(0.72, 0.28), p(0.45, 0.74), t)!,
      Offset.lerp(p(0.28, 0.72), p(0.77, 0.28), t)!,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _SwitchGlyphPainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.onColor != onColor ||
      oldDelegate.offColor != offColor;
}

/// 一条独立设置：单行标题 + 右侧控件，**高度取原生开关的默认高度**
///
/// 这样「一个开关 = 一条设置」在一列里高度一致，接下去设置页都按这个规格排
