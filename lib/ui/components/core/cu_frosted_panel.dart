import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 浮层面板强度档位
enum CuFrostedStyle {
  /// 标准浮层：底部启动浮岛与启动舱
  standard,

  /// 极轻浮层：看板卡片与角落轻量工具栏
  subtle,
}

/// 半透明浮层面板：通过半透明底色、1px 描边与外阴影区分层次
///
/// 不启用 [BackdropFilter] 实时高斯模糊，避免全屏大面积读回与离屏重绘开销
class CuFrostedPanel extends StatelessWidget {
  const CuFrostedPanel({
    super.key,
    required this.child,
    this.style = CuFrostedStyle.standard,
    this.borderRadius,
    this.padding = EdgeInsets.zero,
    this.blur,
    this.shadow = true,
  });

  final Widget child;
  final CuFrostedStyle style;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry padding;

  /// 保留参数以兼容既有调用方；当前版本使用纯半透明底色，不做实时高斯模糊
  final double? blur;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final effectiveRadius = borderRadius ?? AppRadius.panelShape;
    final fillColor = switch (style) {
      CuFrostedStyle.standard => colors.frostedBackground,
      CuFrostedStyle.subtle => colors.frostedSubtleBackground,
    };

    Widget panel = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: effectiveRadius,
        border: Border.all(
          color: colors.frostedBorder,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: child,
    );

    panel = ClipRRect(borderRadius: effectiveRadius, child: panel);

    if (!shadow) return panel;
    // 用 CustomPaint 绘制 outer-only 阴影，避免半透明面板下方透出实心投影底灰
    return CustomPaint(
      painter: _FrostedOuterShadowPainter(
        color: colors.shadow,
        borderRadius: effectiveRadius,
      ),
      child: panel,
    );
  }
}

class _FrostedOuterShadowPainter extends CustomPainter {
  const _FrostedOuterShadowPainter({
    required this.color,
    required this.borderRadius,
  });

  final Color color;
  final BorderRadius borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || color.a == 0) return;
    final rect = Offset.zero & size;
    final rrect = borderRadius.toRRect(rect);
    final shifted = borderRadius.toRRect(rect.shift(const Offset(0, 4)));
    final shadowPaint = Paint()
      ..color = color
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

    // 裁掉控件自身区域，只保留外侧投影，避免半透明磨砂底下泛黑
    canvas.save();
    canvas.clipPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(rect.inflate(32)),
        Path()..addRRect(rrect),
      ),
    );
    canvas.drawRRect(shifted, shadowPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FrostedOuterShadowPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.borderRadius != borderRadius;
}
