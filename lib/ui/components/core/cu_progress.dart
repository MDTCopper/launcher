import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:flutter/material.dart';

/// 进度条（细轨 + 实心填充，默认高 12；支持不确定态与双段「已分配 / 已用」）
class CuProgress extends StatelessWidget {
  const CuProgress({
    super.key,
    required this.value,
    this.label,
    this.height = 12,
    this.enabled = true,
    this.indeterminate = false,
    this.secondary,
  });

  /// 0~1
  final double value;

  /// 右侧文字（如「42%」），为 null 时不显示
  final String? label;

  final double height;
  final bool enabled;
  final bool indeterminate;
  final double? secondary;

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final bar = _CuProgressBar(
      skin: skin,
      value: value,
      height: height,
      enabled: enabled,
      indeterminate: indeterminate,
      secondary: secondary,
    );

    if (label == null) return bar;
    return Row(
      spacing: CuSpace.sm,
      children: [
        Expanded(child: bar),
        Text(
          label!,
          style: CuType.caption.copyWith(color: skin.textSecondary),
        ),
      ],
    );
  }
}

class _CuProgressBar extends StatelessWidget {
  const _CuProgressBar({
    required this.skin,
    required this.value,
    this.height = 12,
    this.enabled = true,
    this.indeterminate = false,
    this.secondary,
  });

  final CuSkin skin;
  final double value;
  final double height;
  final bool enabled;

  /// 总量未知时用不确定态：一条色块来回滑，比恒为 0 的进度条诚实
  final bool indeterminate;

  /// 第二段（0~1）：内存「已分配」这类底量，画成淡主题色，[value] 再叠在上面
  final double? secondary;

  @override
  Widget build(BuildContext context) {
    if (indeterminate) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(CuRadius.pill),
        child: SizedBox(
          height: height,
          child: _IndeterminateBar(skin: skin),
        ),
      );
    }
    if (secondary != null) {
      // 双段：淡底（已分配）+ 实心（已用）；宽度按分数直接算，不依赖 Flex
      final filled = value.clamp(0.0, 1.0);
      final reserved = secondary!.clamp(0.0, 1.0);
      return ClipRRect(
        borderRadius: BorderRadius.circular(CuRadius.pill),
        child: SizedBox(
          height: height,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              Widget band(double fraction, Color color) => Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: width * fraction,
                child: ColoredBox(color: color),
              );
              return Stack(
                children: [
                  Positioned.fill(child: ColoredBox(color: skin.sunken)),
                  if (reserved > 0)
                    band(
                      reserved,
                      // 淡主题色：用强调色加透明度，暗色下也看得见（accentTint 在暗色里与凹槽底太接近）
                      enabled
                          ? skin.accent.withAlpha(
                              (skin.dark ? 0.30 : 0.32) * 255 ~/ 1,
                            )
                          : skin.standardDisabledSurface,
                    ),
                  if (filled > 0)
                    band(filled, enabled ? skin.accent : skin.textDisabled),
                ],
              );
            },
          ),
        ),
      );
    }
    // 用两段 Expanded 拼出来：FractionallySizedBox 里的 ColoredBox 没有子节点时会量成 0 宽，
    // 填充段在样张里根本画不出来（2026-10-24 渲染时发现）
    final clamped = value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(CuRadius.pill),
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            if (clamped > 0)
              Expanded(
                flex: (clamped * 1000).round(),
                child: ColoredBox(
                  color: enabled ? skin.accent : skin.textDisabled,
                  child: const SizedBox.expand(),
                ),
              ),
            if (clamped < 1)
              Expanded(
                flex: ((1 - clamped) * 1000).round(),
                child: ColoredBox(
                  color: skin.sunken,
                  child: const SizedBox.expand(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 不确定进度：槽底 + 一段 35% 宽的色块来回滑动
class _IndeterminateBar extends StatefulWidget {
  const _IndeterminateBar({required this.skin});

  final CuSkin skin;

  @override
  State<_IndeterminateBar> createState() => _IndeterminateBarState();
}

class _IndeterminateBarState extends State<_IndeterminateBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = widget.skin;
    return ColoredBox(
      color: skin.sunken,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return FractionallySizedBox(
            alignment: Alignment.centerLeft,
            child: LayoutBuilder(
              builder: (context, constraints) {
                // 色块从左侧滑出、到右侧完全出去：位置 = -0.35 → 1.0
                final position = -0.35 + _controller.value * 1.35;
                return Stack(
                  children: [
                    Positioned(
                      left: constraints.maxWidth * position,
                      width: constraints.maxWidth * 0.35,
                      top: 0,
                      bottom: 0,
                      child: ColoredBox(color: skin.accent),
                    ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}

