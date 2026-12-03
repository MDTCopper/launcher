import 'dart:math' as math;

import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 气泡尖角所在边
enum CuGuideBeakSide { top, bottom, left, right }

/// 聚光灯遮罩与高亮边框画笔
///
/// 采用 [PathFillType.evenOdd] 单路径挖洞，避免大窗口全屏 saveLayer 带来的光栅开销
class CuGuideSpotlightPainter extends CustomPainter {
  const CuGuideSpotlightPainter({
    required this.scrimColor,
    required this.ringColor,
    required this.drawScrim,
    required this.holeRRect,
    required this.pulseProgress,
    required this.showPulse,
  });

  final Color scrimColor;
  final Color ringColor;
  final bool drawScrim;
  final RRect? holeRRect;
  final double pulseProgress;
  final bool showPulse;

  static const double _pulseExpandMax = 7.0;
  static const double _pulsePeakAlpha = 0.38;
  static const double _pulseStrokeWidth = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final hole = holeRRect;

    if (drawScrim && scrimColor.a > 0) {
      final scrimPath = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size);
      if (hole != null) {
        scrimPath.addRRect(hole);
      }
      canvas.drawPath(scrimPath, Paint()..color = scrimColor);
    }

    if (hole == null || ringColor.a <= 0) return;

    canvas.drawRRect(
      hole,
      Paint()
        ..color = ringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = AppBorderWidth.emphasis,
    );

    if (showPulse && pulseProgress > 0) {
      final expand = _pulseExpandMax * pulseProgress;
      final alpha = (_pulsePeakAlpha * (1.0 - pulseProgress)).clamp(0.0, 1.0);
      if (alpha > 0.005) {
        canvas.drawRRect(
          hole.inflate(expand),
          Paint()
            ..color = ringColor.withValues(alpha: alpha * ringColor.a)
            ..style = PaintingStyle.stroke
            ..strokeWidth = _pulseStrokeWidth,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CuGuideSpotlightPainter oldDelegate) =>
      oldDelegate.scrimColor != scrimColor ||
      oldDelegate.ringColor != ringColor ||
      oldDelegate.drawScrim != drawScrim ||
      oldDelegate.holeRRect != holeRRect ||
      oldDelegate.pulseProgress != pulseProgress ||
      oldDelegate.showPulse != showPulse;
}

/// 一体化气泡卡画笔：将卡片圆角矩形与指向尖角合并为单条闭合路径，消除描边接缝
class CuGuideCardPainter extends CustomPainter {
  const CuGuideCardPainter({
    required this.fillColor,
    required this.borderColor,
    required this.shadowColor,
    required this.cornerRadius,
    this.beakSide,
    this.beakOffset = 0,
    this.beakWidth = 12,
    this.beakHeight = 6,
  });

  final Color fillColor;
  final Color borderColor;
  final Color shadowColor;
  final double cornerRadius;
  final CuGuideBeakSide? beakSide;

  /// 尖角中心沿所在边的局部坐标
  final double beakOffset;
  final double beakWidth;
  final double beakHeight;

  Path _buildBubblePath(Size size) {
    final radius = cornerRadius;
    final halfBeak = beakWidth / 2;
    final top = beakSide == CuGuideBeakSide.top ? beakHeight : 0.0;
    final bottom =
        size.height - (beakSide == CuGuideBeakSide.bottom ? beakHeight : 0.0);
    final left = beakSide == CuGuideBeakSide.left ? beakHeight : 0.0;
    final right =
        size.width - (beakSide == CuGuideBeakSide.right ? beakHeight : 0.0);

    final minHorizontalBeak = left + radius + halfBeak + 2;
    final maxHorizontalBeak = math.max(
      minHorizontalBeak,
      right - radius - halfBeak - 2,
    );
    final minVerticalBeak = top + radius + halfBeak + 2;
    final maxVerticalBeak = math.max(
      minVerticalBeak,
      bottom - radius - halfBeak - 2,
    );

    final path = Path()..moveTo(left + radius, top);

    // 顶边
    if (beakSide == CuGuideBeakSide.top) {
      final center = beakOffset.clamp(minHorizontalBeak, maxHorizontalBeak);
      path
        ..lineTo(center - halfBeak, top)
        ..quadraticBezierTo(center - 2, top - beakHeight, center, top - beakHeight)
        ..quadraticBezierTo(center + 2, top - beakHeight, center + halfBeak, top);
    }
    path
      ..lineTo(right - radius, top)
      ..arcToPoint(
        Offset(right, top + radius),
        radius: Radius.circular(radius),
      );

    // 右边
    if (beakSide == CuGuideBeakSide.right) {
      final center = beakOffset.clamp(minVerticalBeak, maxVerticalBeak);
      path
        ..lineTo(right, center - halfBeak)
        ..quadraticBezierTo(
          right + beakHeight,
          center - 2,
          right + beakHeight,
          center,
        )
        ..quadraticBezierTo(
          right + beakHeight,
          center + 2,
          right,
          center + halfBeak,
        );
    }
    path
      ..lineTo(right, bottom - radius)
      ..arcToPoint(
        Offset(right - radius, bottom),
        radius: Radius.circular(radius),
      );

    // 底边
    if (beakSide == CuGuideBeakSide.bottom) {
      final center = beakOffset.clamp(minHorizontalBeak, maxHorizontalBeak);
      path
        ..lineTo(center + halfBeak, bottom)
        ..quadraticBezierTo(
          center + 2,
          bottom + beakHeight,
          center,
          bottom + beakHeight,
        )
        ..quadraticBezierTo(
          center - 2,
          bottom + beakHeight,
          center - halfBeak,
          bottom,
        );
    }
    path
      ..lineTo(left + radius, bottom)
      ..arcToPoint(
        Offset(left, bottom - radius),
        radius: Radius.circular(radius),
      );

    // 左边
    if (beakSide == CuGuideBeakSide.left) {
      final center = beakOffset.clamp(minVerticalBeak, maxVerticalBeak);
      path
        ..lineTo(left, center + halfBeak)
        ..quadraticBezierTo(
          left - beakHeight,
          center + 2,
          left - beakHeight,
          center,
        )
        ..quadraticBezierTo(
          left - beakHeight,
          center - 2,
          left,
          center - halfBeak,
        );
    }
    path
      ..lineTo(left, top + radius)
      ..arcToPoint(
        Offset(left + radius, top),
        radius: Radius.circular(radius),
      )
      ..close();

    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final bubblePath = _buildBubblePath(size);

    // 卡片级柔和投影，仅作用于气泡路径
    canvas.save();
    canvas.translate(0, 6);
    canvas.drawPath(
      bubblePath,
      Paint()
        ..color = shadowColor
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.restore();

    canvas.drawPath(bubblePath, Paint()..color = fillColor);

    canvas.drawPath(
      bubblePath,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = AppBorderWidth.hairline,
    );
  }

  @override
  bool shouldRepaint(covariant CuGuideCardPainter oldDelegate) =>
      oldDelegate.fillColor != fillColor ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.shadowColor != shadowColor ||
      oldDelegate.cornerRadius != cornerRadius ||
      oldDelegate.beakSide != beakSide ||
      oldDelegate.beakOffset != beakOffset ||
      oldDelegate.beakWidth != beakWidth ||
      oldDelegate.beakHeight != beakHeight;
}
