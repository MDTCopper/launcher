import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 滚动回顶浮层：监听 [ScrollController]，滚动超过 [showThreshold] 时浮现
/// 回顶按钮，低于 [hideThreshold] 时隐藏；点击滚动到顶部。
///
/// 当提供分页参数（[currentPage] / [totalPages] / [onPageSelected] 且总页数 > 1）时，
/// **长按回顶按钮并左右滑动**可快捷调整并松手跳转目标页码。
class BackToTopLayer extends StatefulWidget {
  final ScrollController controller;
  final Widget child;
  final double showThreshold; // 滚动超过此值显示按钮
  final double hideThreshold; // 滚动低于此值隐藏按钮
  final Alignment alignment; // 按钮位置
  final EdgeInsets padding;

  /// 可选分页联动：传入后支持长按左右滑动快捷调页
  final int? currentPage;
  final int? totalPages;
  final ValueChanged<int>? onPageSelected;

  const BackToTopLayer({
    super.key,
    required this.controller,
    required this.child,
    this.showThreshold = 1200,
    this.hideThreshold = 600,
    this.alignment = .bottomRight,
    this.padding = const EdgeInsets.fromLTRB(0, 0, 40, 20),
    this.currentPage,
    this.totalPages,
    this.onPageSelected,
  });

  @override
  State<StatefulWidget> createState() => _BackToTopLayerState();
}

class _BackToTopLayerState extends State<BackToTopLayer> {
  static const double _kPixelsPerPage = 24.0;

  bool _show = false;
  bool _scrubbing = false;
  int _scrubBasePage = 1;
  int _previewPage = 1;

  bool get _canScrubPages =>
      widget.currentPage != null &&
      widget.totalPages != null &&
      widget.totalPages! > 1 &&
      widget.onPageSelected != null;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant BackToTopLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onScroll);
      widget.controller.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    if (!widget.controller.hasClients) return;
    final offset = widget.controller.offset;
    final show = offset > widget.showThreshold;
    final hide = offset < widget.hideThreshold;
    if (show && !_show) {
      setState(() => _show = true);
    } else if (hide && _show && !_scrubbing) {
      setState(() => _show = false);
    }
  }

  void _onLongPressStart(LongPressStartDetails details) {
    if (!_canScrubPages) return;
    final total = widget.totalPages!;
    final current = widget.currentPage!.clamp(1, total);
    HapticFeedback.selectionClick();
    setState(() {
      _scrubbing = true;
      _scrubBasePage = current;
      _previewPage = current;
    });
  }

  void _onLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    if (!_scrubbing || !_canScrubPages) return;
    final total = widget.totalPages!;
    final deltaPages = (details.localOffsetFromOrigin.dx / _kPixelsPerPage)
        .round();
    final next = (_scrubBasePage + deltaPages).clamp(1, total);
    if (next != _previewPage) {
      HapticFeedback.selectionClick();
      setState(() => _previewPage = next);
    }
  }

  void _onLongPressEnd(LongPressEndDetails details) {
    if (!_scrubbing) return;
    final target = _previewPage;
    final current = widget.currentPage;
    setState(() => _scrubbing = false);
    if (_canScrubPages && target != current) {
      widget.onPageSelected!(target);
    }
  }

  void _onLongPressCancel() {
    if (!_scrubbing) return;
    setState(() => _scrubbing = false);
  }

  @override
  Widget build(BuildContext context) {
    final color = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.maybeL10n ?? AppL10n.current;
    final total = widget.totalPages ?? 1;
    final progress = total > 1 ? (_previewPage - 1) / (total - 1) : 0.0;

    return Stack(
      children: [
        widget.child,
        Align(
          alignment: widget.alignment,
          child: Padding(
            padding: widget.padding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: AppSpacing.tight,
              children: [
                if (_canScrubPages)
                  IgnorePointer(
                    ignoring: true,
                    child: AnimatedOpacity(
                      opacity: _scrubbing ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 140),
                      curve: Curves.easeOutCubic,
                      child: AnimatedScale(
                        scale: _scrubbing ? 1.0 : 0.92,
                        alignment: Alignment.bottomRight,
                        duration: const Duration(milliseconds: 160),
                        curve: Curves.easeOutCubic,
                        child: Container(
                          key: const ValueKey('back_to_top_page_scrub_pill'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: color.cardBackground,
                            borderRadius: AppRadius.panelShape,
                            border: Border.all(
                              color: color.interactive,
                              width: AppBorderWidth.hairline,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: color.shadow,
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 6,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                spacing: 6,
                                children: [
                                  Icon(
                                    CuIcons.chevronLeft,
                                    size: 14,
                                    color: _previewPage > 1
                                        ? color.interactive
                                        : color.itemHint,
                                  ),
                                  Text(
                                    l10n.commonPageOf(_previewPage, total),
                                    style: textTheme.bodySmall?.copyWith(
                                      color: color.itemPrimary,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    CuIcons.chevronRight,
                                    size: 14,
                                    color: _previewPage < total
                                        ? color.interactive
                                        : color.itemHint,
                                  ),
                                ],
                              ),
                              SizedBox(
                                width: 104,
                                height: 3,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(2),
                                  child: Stack(
                                    children: [
                                      ColoredBox(
                                        color: color.highBackgroundOnCard,
                                        child: const SizedBox.expand(),
                                      ),
                                      FractionallySizedBox(
                                        widthFactor: progress.clamp(0.05, 1.0),
                                        child: ColoredBox(
                                          color: color.interactive,
                                          child: const SizedBox.expand(),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                IgnorePointer(
                  ignoring: !_show && !_scrubbing,
                  child: AnimatedOpacity(
                    opacity: _show || _scrubbing ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeIn,
                    child: AnimatedScale(
                      scale: _show || _scrubbing ? 1.0 : 0.0,
                      curve: Curves.easeOutBack,
                      duration: const Duration(milliseconds: 200),
                      child: GestureDetector(
                        onLongPressStart: _canScrubPages
                            ? _onLongPressStart
                            : null,
                        onLongPressMoveUpdate: _canScrubPages
                            ? _onLongPressMoveUpdate
                            : null,
                        onLongPressEnd: _canScrubPages
                            ? _onLongPressEnd
                            : null,
                        onLongPressCancel: _canScrubPages
                            ? _onLongPressCancel
                            : null,
                        child: CuPressable(
                          key: const ValueKey('back_to_top_button'),
                          borderRadius: const BorderRadius.all(
                            Radius.circular(50),
                          ),
                          backgroundColor: color.cardBackground,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            borderRadius: const BorderRadius.all(
                              Radius.circular(50),
                            ),
                            border: Border.all(
                              color: _scrubbing
                                  ? color.interactive
                                  : color.border,
                              width: _scrubbing ? 1.5 : AppBorderWidth.hairline,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: color.shadow,
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          onTap: () {
                            if (!widget.controller.hasClients) return;
                            widget.controller.animateTo(
                              0,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                            );
                          },
                          child: Icon(
                            CuIcons.arrowUp,
                            color: _scrubbing
                                ? color.interactive
                                : color.itemPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
