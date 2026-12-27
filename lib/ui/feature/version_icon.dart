import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/domain/update/version_conversion_lock.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/feature/images.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:flutter/material.dart';

/// 版本图标：玩家换过的图优先，没换过回落品牌图（Copper / Mindustry）
///
/// 传 [borderRadius] 时按圆角裁剪并铺满图标槽（不传则保持原始贴合）；
/// 当实例正处于版本更新 / 转换锁定时，自动在图标上覆盖「更新中」动态遮罩。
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

    final effectiveRadius =
        borderRadius ?? BorderRadius.circular((height * 0.22).clamp(4.0, 14.0));

    return ListenableBuilder(
      listenable: VersionConversionLock.instance,
      builder: (context, _) {
        final isUpdating = VersionConversionLock.instance.isLocked(version.id);
        Widget content = SizedBox(
          height: height,
          width: resolvedWidth,
          child: Stack(
            fit: StackFit.expand,
            children: [
              icon,
              if (isUpdating)
                _UpdatingIconOverlay(
                  iconSize: (height * 0.44).clamp(14.0, 28.0),
                  borderRadius: effectiveRadius,
                ),
            ],
          ),
        );

        if (borderRadius != null) {
          content = ClipRRect(borderRadius: borderRadius!, child: content);
        }
        return content;
      },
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

/// 版本更新 / 转换期间覆盖在图标上的「更新中」遮罩层
class _UpdatingIconOverlay extends StatefulWidget {
  const _UpdatingIconOverlay({
    required this.iconSize,
    required this.borderRadius,
  });

  final double iconSize;
  final BorderRadius borderRadius;

  @override
  State<_UpdatingIconOverlay> createState() => _UpdatingIconOverlayState();
}

class _UpdatingIconOverlayState extends State<_UpdatingIconOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final skin = theme.extension<CuSkinTheme>()?.skin;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final glyph = Icon(
      CuIcons.refresh,
      size: widget.iconSize,
      color: skin?.onAccent ?? Colors.white,
    );
    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: ColoredBox(
        color: skin?.barrier ?? Colors.black.withValues(alpha: 0.56),
        child: Center(
          child: disableAnim
              ? glyph
              : RotationTransition(turns: _controller, child: glyph),
        ),
      ),
    );
  }
}
