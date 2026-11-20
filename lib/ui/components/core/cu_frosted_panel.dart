import 'dart:ui' as ui;

import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 磨砂浮层强度档位
enum CuFrostedStyle {
  /// 标准浮层：底部启动浮岛与启动舱
  standard,

  /// 极轻浮层：看板卡片与角落轻量工具栏
  subtle,
}

/// 磨砂浮层面板：在流光或自定义背景之上保持稳定可读性
///
/// 仅对自身圆角范围启用 [BackdropFilter]，避免全屏高斯模糊带来开销；
/// 颜色与描边全部取自 [AppColors]，圆角与模糊半径取自 `design_system.dart`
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
  final double? blur;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final effectiveRadius = borderRadius ?? AppRadius.panelShape;
    final effectiveBlur =
        blur ??
        switch (style) {
          CuFrostedStyle.standard => AppBlur.overlay,
          CuFrostedStyle.subtle => AppBlur.panel,
        };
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

    if (effectiveBlur > 0) {
      panel = BackdropFilter(
        filter: ui.ImageFilter.blur(
          sigmaX: effectiveBlur,
          sigmaY: effectiveBlur,
        ),
        child: panel,
      );
    }

    panel = ClipRRect(borderRadius: effectiveRadius, child: panel);

    if (!shadow) return panel;
    // 用 CustomPaint 绘制 outer-only 阴影，避免透明磨砂玻璃下方透出实心投影底灰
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
