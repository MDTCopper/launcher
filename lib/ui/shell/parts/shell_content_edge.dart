import 'package:flutter/material.dart';

import 'package:copper_launcher/ui/theme/app_colors.dart';

/// 内容容器描边：1px 线，沿圆角走
///
/// 默认构造只圆左上角，横屏用，画左边 + 上边两条；竖屏四角都圆时用
/// [ShellContentEdge.shape] 传整份圆角，上边带左上 / 右上两段圆角弧，下边一条
/// 直横线，左右竖边不画
class ShellContentEdge extends StatelessWidget {
  const ShellContentEdge({super.key, required this.cornerRadius})
    : _shape = null;

  /// 四角都圆时传完整圆角
  const ShellContentEdge.shape({super.key, required BorderRadius borderRadius})
    : _shape = borderRadius,
      cornerRadius = 0;

  /// 左上角半径，默认构造用
  final double cornerRadius;

  final BorderRadius? _shape;

  /// 描边要跟的圆角；默认构造只有左上角
  BorderRadius get borderRadius =>
      _shape ?? BorderRadius.only(topLeft: Radius.circular(cornerRadius));

  /// 竖屏四角圆角：描边取上（带左上 / 右上圆角弧）/ 下两条路径
  bool get _horizontalOnly => _shape != null;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _ContentEdgePainter(
        color: AppColors.of(context).border,
        borderRadius: borderRadius,
        horizontalOnly: _horizontalOnly,
      ),
    );
  }

  /// 描边路径（默认构造）：沿左 / 上两条边走，只有圆角处才转弯
  @visibleForTesting
  static Path buildPath(Size size, BorderRadius borderRadius) {
    final topLeft = borderRadius.topLeft;
    final topRight = borderRadius.topRight;
    final bottomLeft = borderRadius.bottomLeft;

    // 0.5 内缩让 1px 线落在像素上，不糊成两像素；起笔从下边切点沿左下圆角上扬
    final path = Path();
    if (bottomLeft.x > 0 && bottomLeft.y > 0) {
      path
        ..moveTo(bottomLeft.x + 0.5, size.height - 0.5)
        ..arcToPoint(
          Offset(0.5, size.height - bottomLeft.y - 0.5),
          radius: bottomLeft,
          clockwise: true,
        );
    } else {
      path.moveTo(0.5, size.height);
    }
    path.lineTo(0.5, topLeft.y + 0.5);
    if (topLeft.x > 0 && topLeft.y > 0) {
      path.arcToPoint(
        Offset(topLeft.x + 0.5, 0.5),
        radius: topLeft,
        clockwise: true,
      );
    } else {
      path.lineTo(0.5, 0.5);
    }
    if (topRight.x > 0 && topRight.y > 0) {
      path
        ..lineTo(size.width - topRight.x - 0.5, 0.5)
        ..arcToPoint(
          Offset(size.width - 0.5, topRight.y + 0.5),
          radius: topRight,
          clockwise: true,
        );
    } else {
      path.lineTo(size.width, 0.5);
    }
    return path;
  }

  /// 描边路径（[ShellContentEdge.shape]）：上边带左上 / 右上圆角弧 + 下边一条直横线
  ///
  /// 上边从左侧切点沿左上圆角绕上来，横过上边，再沿右上圆角绕到右侧切点收住；
  /// 左右两条竖边不画。下边仍是直横线，两端收在左右圆角切点内侧，不沿弧走
  @visibleForTesting
  static Path buildHorizontalPath(Size size, BorderRadius borderRadius) {
    final topLeft = borderRadius.topLeft;
    final topRight = borderRadius.topRight;
    final bottomLeft = borderRadius.bottomLeft;
    final bottomRight = borderRadius.bottomRight;

    // 0.5 内缩让 1px 线落在像素上，不糊成两像素
    return Path()
      ..moveTo(0.5, topLeft.y + 0.5)
      ..arcToPoint(
        Offset(topLeft.x + 0.5, 0.5),
        radius: topLeft,
        clockwise: true,
      )
      ..lineTo(size.width - topRight.x - 0.5, 0.5)
      ..arcToPoint(
        Offset(size.width - 0.5, topRight.y + 0.5),
        radius: topRight,
        clockwise: true,
      )
      ..moveTo(bottomLeft.x + 0.5, size.height - 0.5)
      ..lineTo(size.width - bottomRight.x - 0.5, size.height - 0.5);
  }
}

class _ContentEdgePainter extends CustomPainter {
  _ContentEdgePainter({
    required this.color,
    required this.borderRadius,
    required this.horizontalOnly,
  });

  final Color color;
  final BorderRadius borderRadius;
  final bool horizontalOnly;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      horizontalOnly
          ? ShellContentEdge.buildHorizontalPath(size, borderRadius)
          : ShellContentEdge.buildPath(size, borderRadius),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _ContentEdgePainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.borderRadius != borderRadius ||
        oldDelegate.horizontalOnly != horizontalOnly;
  }
}
