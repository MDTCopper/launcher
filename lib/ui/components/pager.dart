import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 通用翻页器：首页 / 上一页 / 可交互页码 / 下一页 / 末页
///
/// - **单击页码**：原地切换为内置 `CuTextField` 快捷输入页码，回车或点确认即可跳转（自动裁剪到 `1..totalPages`）。
/// - **长按页码并左右滑动**：弹出快捷调页浮窗，左右滑动实时预览目标页码，松手跳转。
class CuPager extends StatefulWidget {
  const CuPager({
    super.key,
    required this.page,
    required this.totalPages,
    required this.onPageChanged,
    this.showEdgeButtons = true,
  });

  final int page;
  final int totalPages;
  final ValueChanged<int> onPageChanged;
  final bool showEdgeButtons;

  @override
  State<CuPager> createState() => _CuPagerState();
}

class _CuPagerState extends State<CuPager> {
  static const double _kPixelsPerPage = 22.0;

  bool _editing = false;
  bool _scrubbing = false;
  int _scrubBasePage = 1;
  int _previewPage = 1;

  late final TextEditingController _inputController;
  late final FocusNode _focusNode;
  final LayerLink _pillLink = LayerLink();
  OverlayEntry? _scrubOverlay;

  int get _safeTotal => widget.totalPages < 1 ? 1 : widget.totalPages;
  int get _safePage => widget.page.clamp(1, _safeTotal);

  @override
  void initState() {
    super.initState();
    _inputController = TextEditingController();
    _focusNode = FocusNode()..addListener(_handleFocusChanged);
  }

  @override
  void didUpdateWidget(covariant CuPager oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page != widget.page && _editing && !_focusNode.hasFocus) {
      setState(() => _editing = false);
    }
  }

  @override
  void dispose() {
    _removeScrubOverlay();
    _focusNode
      ..removeListener(_handleFocusChanged)
      ..dispose();
    _inputController.dispose();
    super.dispose();
  }

  void _handleFocusChanged() {
    if (!_focusNode.hasFocus && _editing && mounted) {
      setState(() => _editing = false);
    }
  }

  void _enterEdit() {
    if (_safeTotal <= 1 || _scrubbing) return;
    final text = '$_safePage';
    _inputController.value = TextEditingValue(
      text: text,
      selection: TextSelection(baseOffset: 0, extentOffset: text.length),
    );
    setState(() => _editing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editing) {
        _focusNode.requestFocus();
      }
    });
  }

  void _cancelEdit() {
    if (!_editing) return;
    _focusNode.unfocus();
    setState(() => _editing = false);
  }

  void _submitEdit() {
    final parsed = int.tryParse(_inputController.text.trim());
    _focusNode.unfocus();
    setState(() => _editing = false);
    if (parsed == null) return;
    final clamped = parsed.clamp(1, _safeTotal);
    if (clamped != _safePage) {
      widget.onPageChanged(clamped);
    }
  }

  void _onLongPressStart(LongPressStartDetails details) {
    if (_safeTotal <= 1 || _editing) return;
    HapticFeedback.selectionClick();
    setState(() {
      _scrubbing = true;
      _scrubBasePage = _safePage;
      _previewPage = _safePage;
    });
    _insertScrubOverlay();
  }

  void _onLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    if (!_scrubbing) return;
    final deltaPages = (details.localOffsetFromOrigin.dx / _kPixelsPerPage)
        .round();
    final next = (_scrubBasePage + deltaPages).clamp(1, _safeTotal);
    if (next != _previewPage) {
      HapticFeedback.selectionClick();
      setState(() => _previewPage = next);
      _scrubOverlay?.markNeedsBuild();
    }
  }

  void _onLongPressEnd(LongPressEndDetails details) {
    if (!_scrubbing) return;
    final target = _previewPage;
    final current = _safePage;
    _removeScrubOverlay();
    setState(() => _scrubbing = false);
    if (target != current) {
      widget.onPageChanged(target);
    }
  }

  void _onLongPressCancel() {
    if (!_scrubbing) return;
    _removeScrubOverlay();
    setState(() => _scrubbing = false);
  }

  void _insertScrubOverlay() {
    _removeScrubOverlay();
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    final entry = OverlayEntry(
      builder: (overlayContext) {
        final colors = AppColors.of(overlayContext);
        final textTheme = Theme.of(overlayContext).textTheme;
        final l10n = overlayContext.maybeL10n ?? AppL10n.current;
        final total = _safeTotal;
        final progress = total > 1 ? (_previewPage - 1) / (total - 1) : 0.0;

        return IgnorePointer(
          child: CompositedTransformFollower(
            link: _pillLink,
            showWhenUnlinked: false,
            targetAnchor: Alignment.topCenter,
            followerAnchor: Alignment.bottomCenter,
            offset: const Offset(0, -10),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Material(
                color: Colors.transparent,
                child: Container(
                  key: const ValueKey('cu_pager_scrub_pill'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: colors.cardBackground,
                    borderRadius: AppRadius.panelShape,
                    border: Border.all(
                      color: colors.interactive,
                      width: AppBorderWidth.hairline,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: colors.shadow,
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
                                ? colors.interactive
                                : colors.itemHint,
                          ),
                          Text(
                            l10n.commonPageOf(_previewPage, total),
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.itemPrimary,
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
                                ? colors.interactive
                                : colors.itemHint,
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
                                color: colors.highBackgroundOnCard,
                                child: const SizedBox.expand(),
                              ),
                              FractionallySizedBox(
                                widthFactor: progress.clamp(0.05, 1.0),
                                child: ColoredBox(
                                  color: colors.interactive,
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
        );
      },
    );
    _scrubOverlay = entry;
    overlay.insert(entry);
  }

  void _removeScrubOverlay() {
    final entry = _scrubOverlay;
    _scrubOverlay = null;
    if (entry != null && entry.mounted) {
      entry.remove();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.maybeL10n ?? AppL10n.current;
    final page = _safePage;
    final total = _safeTotal;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: AppSpacing.tight,
      children: [
        if (widget.showEdgeButtons)
          CuIconButton(
            icon: Icons.keyboard_double_arrow_left_rounded,
            size: AppControlHeight.compact,
            iconSize: AppIconSize.inline,
            hint: l10n.commonFirstPage,
            enabled: page > 1,
            onTap: page > 1 ? () => widget.onPageChanged(1) : null,
          ),
        CuIconButton(
          icon: CuIcons.chevronLeft,
          size: AppControlHeight.compact,
          iconSize: AppIconSize.inline,
          hint: l10n.commonPrevPage,
          enabled: page > 1,
          onTap: page > 1 ? () => widget.onPageChanged(page - 1) : null,
        ),
        AnimatedSwitcher(
          duration: disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 160),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: _editing
              ? _buildInlineJumpInput(colors, textTheme, total)
              : _buildPagePill(
                  colors,
                  textTheme,
                  l10n.commonPageOf(_scrubbing ? _previewPage : page, total),
                  total,
                ),
        ),
        CuIconButton(
          icon: CuIcons.chevronRight,
          size: AppControlHeight.compact,
          iconSize: AppIconSize.inline,
          hint: l10n.commonNextPage,
          enabled: page < total,
          onTap: page < total ? () => widget.onPageChanged(page + 1) : null,
        ),
        if (widget.showEdgeButtons)
          CuIconButton(
            icon: Icons.keyboard_double_arrow_right_rounded,
            size: AppControlHeight.compact,
            iconSize: AppIconSize.inline,
            hint: l10n.commonLastPage,
            enabled: page < total,
            onTap: page < total ? () => widget.onPageChanged(total) : null,
          ),
      ],
    );
  }

  Widget _buildPagePill(
    AppColors colors,
    TextTheme textTheme,
    String label,
    int total,
  ) {
    final canInteract = total > 1;
    return CompositedTransformTarget(
      key: const ValueKey('cu_pager_pill'),
      link: _pillLink,
      child: GestureDetector(
        onLongPressStart: canInteract ? _onLongPressStart : null,
        onLongPressMoveUpdate: canInteract ? _onLongPressMoveUpdate : null,
        onLongPressEnd: canInteract ? _onLongPressEnd : null,
        onLongPressCancel: canInteract ? _onLongPressCancel : null,
        child: CuPressable(
          onTap: canInteract ? _enterEdit : null,
          borderRadius: AppRadius.controlShape,
          decoration: _scrubbing
              ? BoxDecoration(
                  borderRadius: AppRadius.controlShape,
                  border: Border.all(
                    color: colors.interactive,
                    width: AppBorderWidth.hairline,
                  ),
                )
              : null,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.related,
            vertical: 5,
          ),
          child: Text(
            label,
            style: textTheme.bodySmall?.copyWith(
              color: _scrubbing ? colors.interactive : colors.itemSecondary,
              fontWeight: _scrubbing ? FontWeight.w600 : FontWeight.w400,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInlineJumpInput(
    AppColors colors,
    TextTheme textTheme,
    int total,
  ) {
    return Focus(
      key: const ValueKey('cu_pager_input'),
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          _cancelEdit();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.inline,
        children: [
          SizedBox(
            width: 96,
            child: CuTextField(
              controller: _inputController,
              focusNode: _focusNode,
              height: AppControlHeight.compact,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textStyle: textTheme.bodySmall?.copyWith(
                color: colors.itemPrimary,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              suffix: Padding(
                padding: const EdgeInsets.only(right: AppSpacing.related),
                child: Text(
                  '/ $total',
                  style: textTheme.labelSmall?.copyWith(
                    color: colors.itemHint,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              onSubmitted: (_) => _submitEdit(),
            ),
          ),
          CuIconButton(
            icon: CuIcons.check,
            size: AppControlHeight.compact,
            iconSize: AppIconSize.inline,
            onTap: _submitEdit,
          ),
        ],
      ),
    );
  }
}

class Pager extends StatelessWidget {
  const Pager(
    this.index, {
    super.key,
    this.endIndex,
    this.endPage,
    this.onDown,
    this.onUp,
    this.goHome,
    this.goEnd,
    this.onPageChanged,
  }) : assert(
         (endIndex == null && goEnd == null) ||
             (endIndex != null) && (goEnd != null),
         index > 0,
       );
  final int index;
  final int? endIndex;
  final bool? endPage;
  final void Function()? onDown;
  final void Function()? onUp;
  final void Function()? goHome;
  final void Function()? goEnd;
  final ValueChanged<int>? onPageChanged;

  @override
  Widget build(BuildContext context) {
    if (endIndex != null && onPageChanged != null) {
      return CuPager(
        page: index,
        totalPages: endIndex!,
        onPageChanged: onPageChanged!,
        showEdgeButtons: goHome != null || goEnd != null,
      );
    }

    final theme = Theme.of(context);
    String text;
    final l10n = context.maybeL10n ?? AppL10n.current;
    if (endIndex != null) {
      text = l10n.pagerPageOf(index, endIndex!);
    } else {
      text = l10n.pagerPage(index);
    }

    Widget iconButton(IconData icon, VoidCallback? onTap) => CuPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(width: 32, height: 32, child: Icon(icon, size: 18)),
    );

    final goHomeButton = index > 2 && goHome != null
        ? iconButton(Icons.keyboard_double_arrow_left, goHome)
        : null;
    final onDownButton = index != 1
        ? iconButton(CuIcons.chevronLeft, onDown)
        : null;
    final onUpButton = !(endPage ?? false)
        ? iconButton(CuIcons.chevronRight, onUp)
        : null;
    final goEndButton = endIndex != null && index != endIndex
        ? iconButton(Icons.keyboard_double_arrow_right, goEnd)
        : null;

    SizedBox occupyBox(Widget? child) => SizedBox(width: 32, child: child);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(4),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          occupyBox(goHomeButton),
          occupyBox(onDownButton),
          Text(text),
          occupyBox(onUpButton),
          occupyBox(goEndButton),
        ],
      ),
    );
  }
}
