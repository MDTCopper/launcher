part of '../version_setting_page.dart';

/// 40×40 模组图标：内层圆角裁剪 + 前景描边，桌面悬停时高亮边框提示可点击直入多选
class _ModIconAvatar extends StatefulWidget {
  const _ModIconAvatar({
    required this.iconBytes,
    required this.enabled,
    required this.selectable,
    required this.selectionMode,
    this.onTap,
  });

  final Uint8List? iconBytes;
  final bool enabled;
  final bool selectable;
  final bool selectionMode;
  final VoidCallback? onTap;

  @override
  State<_ModIconAvatar> createState() => _ModIconAvatarState();
}

class _ModIconAvatarState extends State<_ModIconAvatar> {
  static const ColorFilter _grayscaleFilter = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0,
  ]);

  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final canInteract = widget.selectable && widget.onTap != null;
    final showHoverAccent = _hovered && canInteract && !widget.selectionMode;
    final iconBytes = widget.iconBytes;

    Widget graphic;
    if (iconBytes != null) {
      final image = Image.memory(
        iconBytes,
        width: _modIconSize,
        height: _modIconSize,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Icon(
          CuIcons.mod,
          size: 22,
          color: widget.enabled ? colors.itemSecondary : colors.itemHint,
        ),
      );
      graphic = widget.enabled
          ? image
          : ColorFiltered(colorFilter: _grayscaleFilter, child: image);
    } else {
      graphic = Icon(
        CuIcons.mod,
        size: 22,
        color: widget.enabled ? colors.itemSecondary : colors.itemHint,
      );
    }

    final borderWidth = showHoverAccent
        ? AppBorderWidth.emphasis
        : AppBorderWidth.hairline;
    final innerRadius = BorderRadius.circular(AppRadius.item - borderWidth);

    Widget box = Container(
      width: _modIconSize,
      height: _modIconSize,
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: showHoverAccent ? colors.interactive : colors.border,
          width: borderWidth,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: ClipRRect(borderRadius: innerRadius, child: graphic),
    );

    if (!canInteract) return box;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: box,
      ),
    );
  }
}

/// 桌面鼠标左键拖拽检测：移动超过阈值即触发 Windows 原生文件拖出，不干扰点击与触控滚动
class _ModDragOutDetector extends StatefulWidget {
  const _ModDragOutDetector({required this.onDragStart, required this.child});

  final ValueChanged<Offset> onDragStart;
  final Widget child;

  @override
  State<_ModDragOutDetector> createState() => _ModDragOutDetectorState();
}

class _ModDragOutDetectorState extends State<_ModDragOutDetector> {
  static const double _dragThreshold = 10;

  Offset? _downPosition;
  bool _triggered = false;

  void _onPointerDown(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.mouse) return;
    if ((event.buttons & kPrimaryButton) == 0) return;
    _downPosition = event.position;
    _triggered = false;
  }

  void _onPointerMove(PointerMoveEvent event) {
    final start = _downPosition;
    if (start == null || _triggered) return;
    if ((event.buttons & kPrimaryButton) == 0) {
      _reset();
      return;
    }
    if ((event.position - start).distance >= _dragThreshold) {
      _triggered = true;
      widget.onDragStart(event.position);
    }
  }

  void _reset() {
    _downPosition = null;
    _triggered = false;
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: (_) => _reset(),
      onPointerCancel: (_) => _reset(),
      child: widget.child,
    );
  }
}

/// 模组行图标与高度基准：40×40 图标 + 上下各 12 内衬 = 64 行高，骨架与真实行对齐不跳动
const double _modIconSize = 40;
const double _modRowHeight = _modIconSize + AppSpacing.group * 2;

/// 骨架行：与 `_buildModRow` 同高同内衬，块色随 [pulse] 呼吸
class _ModRowSkeleton extends StatelessWidget {
  const _ModRowSkeleton({required this.pulse, this.showDivider = true});

  /// 0~1 呼吸相位
  final double pulse;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final block = colors.highBackgroundOnCard.withValues(
      alpha: 0.45 + 0.45 * pulse,
    );

    return SizedBox(
      height: _modRowHeight,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.section,
          vertical: AppSpacing.group,
        ),
        decoration: showDivider
            ? BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: colors.border,
                    width: AppBorderWidth.hairline,
                  ),
                ),
              )
            : null,
        child: Row(
          spacing: AppSpacing.group,
          children: [
            _buildBar(
              block,
              width: _modIconSize,
              height: _modIconSize,
              radius: AppRadius.item,
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.tight,
                children: [
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: 0.36,
                    child: _buildBar(block, height: 12),
                  ),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: 0.24,
                    child: _buildBar(block, height: 9),
                  ),
                ],
              ),
            ),
            _buildBar(block, width: 40, height: 22, radius: 11),
          ],
        ),
      ),
    );
  }

  Widget _buildBar(
    Color color, {
    double? width,
    required double height,
    double radius = AppRadius.item,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// 列表骨架：读取阶段的占位，1100ms 呼吸由独立控制器驱动，换下即 dispose 停掉 ticker
class _ModSkeletonList extends StatefulWidget {
  const _ModSkeletonList({required this.count});

  final int count;

  @override
  State<_ModSkeletonList> createState() => _ModSkeletonListState();
}

class _ModSkeletonListState extends State<_ModSkeletonList>
    with SingleTickerProviderStateMixin {
  static const Duration _pulseDuration = Duration(milliseconds: 1100);

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: _pulseDuration,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final pulse = Curves.easeInOut.transform(_pulse.value);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var index = 0; index < widget.count; index++)
              _ModRowSkeleton(
                pulse: pulse,
                showDivider: index < widget.count - 1,
              ),
          ],
        );
      },
    );
  }
}

/// 卡片模式骨架网格：与 [CuCollectionView] 同列数同间距
class _ModCardSkeletonGrid extends StatefulWidget {
  const _ModCardSkeletonGrid({required this.count, required this.columns});

  final int count;
  final int columns;

  @override
  State<_ModCardSkeletonGrid> createState() => _ModCardSkeletonGridState();
}

class _ModCardSkeletonGridState extends State<_ModCardSkeletonGrid>
    with SingleTickerProviderStateMixin {
  static const Duration _pulseDuration = Duration(milliseconds: 1100);

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: _pulseDuration,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final rows = <List<int>>[];
    for (var start = 0; start < widget.count; start += widget.columns) {
      rows.add([
        for (
          var idx = start;
          idx < start + widget.columns && idx < widget.count;
          idx++
        )
          idx,
      ]);
    }

    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final pulse = Curves.easeInOut.transform(_pulse.value);
        final block = colors.highBackgroundOnCard.withValues(
          alpha: 0.45 + 0.45 * pulse,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.related,
          children: [
            for (final rowIndices in rows)
              Row(
                spacing: AppSpacing.related,
                children: [
                  for (final _ in rowIndices)
                    Expanded(
                      child: Container(
                        height: 116,
                        padding: const EdgeInsets.all(AppSpacing.group),
                        decoration: BoxDecoration(
                          color: colors.cardBackground,
                          borderRadius: AppRadius.panelShape,
                          border: Border.all(
                            color: colors.border,
                            width: AppBorderWidth.hairline,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              spacing: AppSpacing.related,
                              children: [
                                Container(
                                  width: _modIconSize,
                                  height: _modIconSize,
                                  decoration: BoxDecoration(
                                    color: block,
                                    borderRadius: AppRadius.itemShape,
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    spacing: AppSpacing.tight,
                                    children: [
                                      FractionallySizedBox(
                                        widthFactor: 0.65,
                                        child: Container(
                                          height: 12,
                                          decoration: BoxDecoration(
                                            color: block,
                                            borderRadius: AppRadius.controlShape,
                                          ),
                                        ),
                                      ),
                                      FractionallySizedBox(
                                        widthFactor: 0.42,
                                        child: Container(
                                          height: 9,
                                          decoration: BoxDecoration(
                                            color: block,
                                            borderRadius: AppRadius.controlShape,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            FractionallySizedBox(
                              widthFactor: 0.85,
                              child: Container(
                                height: 9,
                                decoration: BoxDecoration(
                                  color: block,
                                  borderRadius: AppRadius.controlShape,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  for (var pad = rowIndices.length; pad < widget.columns; pad++)
                    const Expanded(child: SizedBox.shrink()),
                ],
              ),
          ],
        );
      },
    );
  }
}
