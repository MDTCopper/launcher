import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/ui/feature/images.dart';
import 'package:flutter/material.dart';

/// 版本图标：玩家换过的图优先，没换过回落品牌图（Copper / Mindustry）
///
/// 传 [borderRadius] 时按圆角裁剪并铺满图标槽（不传则保持原始贴合）
class VersionIcon extends StatelessWidget {
  const VersionIcon({
    super.key,
    required this.version,
    this.height = 64,
    this.width,
    this.fallbackScale = 0.66,
    this.fit = BoxFit.contain,
    this.borderRadius,
  });

  final Mindustry version;
  final double height;
  final double? width;
  final double fallbackScale;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final resolvedWidth = width ?? height;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cacheWidth = (resolvedWidth * dpr).round().clamp(1, 512);
    final iconPath = version.resolvedIconPath;
    final file = iconPath == null ? null : File(iconPath);

    Widget icon;
    if (file != null && file.existsSync()) {
      icon = Image.file(
        file,
        height: height,
        width: resolvedWidth,
        cacheWidth: cacheWidth,
        fit: fit,
        errorBuilder: (_, _, _) => _brandIcon(resolvedWidth),
      );
    } else {
      icon = _brandIcon(resolvedWidth);
    }

    if (borderRadius == null) return icon;
    return ClipRRect(
      borderRadius: borderRadius!,
      child: SizedBox(height: height, width: resolvedWidth, child: icon),
    );
  }

  Widget _brandIcon(double resolvedWidth) {
    final icon = Image.asset(
      version.launcher == LauncherType.copper
          ? Images.copper
          : Images.mindustry,
      height: height * fallbackScale,
      width: resolvedWidth * fallbackScale,
      fit: fit,
    );
    if (fallbackScale == 1.0) return icon;
    return SizedBox(
      height: height,
      width: resolvedWidth,
      child: Center(child: icon),
    );
  }
}
