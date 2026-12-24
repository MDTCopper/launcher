import 'dart:math' as math;

import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 翻页器排布方式
enum CuPagerLayout {
  /// 经典居中排布：[首页] 上一页 [页码] 下一页 [末页]
  centered,

  /// 页码前置排布：[页码] [首页] 上一页 下一页 [末页]（适合顶栏右上角）
  leadingIndicator,
}

/// 通用翻页器：首页 / 上一页 / 可交互页码 / 下一页 / 末页
///
/// - **单击页码**：弹出紧凑型内置数字键盘浮窗（同时支持实体键盘输入），点确认或回车即可跳转（自动裁剪到 `1..totalPages`）。
/// - **长按页码并左右滑动**：弹出快捷调页浮窗，左右滑动实时预览目标页码，松手跳转。
class CuPager extends StatefulWidget {
  const CuPager({
    super.key,
    required this.page,
    required this.totalPages,
    required this.onPageChanged,
    this.showEdgeButtons = true,
    this.mainAxisSize = MainAxisSize.max,
    this.layout = CuPagerLayout.centered,
  });

  final int page;
  final int totalPages;
  final ValueChanged<int> onPageChanged;
  final bool showEdgeButtons;
  final MainAxisSize mainAxisSize;
  final CuPagerLayout layout;

  @override
  State<CuPager> createState() => _CuPagerState();
}

class _CuPagerState extends State<CuPager> {
  static const double _kPixelsPerPage = 22.0;
  static const double _kKeypadWidth = 196.0;
  static const double _kKeypadEstimatedHeight = 216.0;

  bool _editing = false;
  bool _pristine = true;
  bool _scrubbing = false;
  int _scrubBasePage = 1;
  int _previewPage = 1;

  late final TextEditingController _inputController;
  late final FocusNode _focusNode;
  final LayerLink _pillLink = LayerLink();
  final GlobalKey _pillKey = GlobalKey();
  OverlayEntry? _scrubOverlay;
  OverlayEntry? _keypadOverlay;

  int get _safeTotal => widget.totalPages < 1 ? 1 : widget.totalPages;
  int get _safePage => widget.page.clamp(1, _safeTotal);

  @override
  void initState() {
    super.initState();
    _inputController = TextEditingController()..addListener(_handleTextChanged);
    _focusNode = FocusNode();
  }

  @override
  void didUpdateWidget(covariant CuPager oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page != widget.page && _editing) {
      _closeKeypad();
    }
  }

  @override
  void dispose() {
    _removeScrubOverlay();
    _removeKeypadOverlay();
    _focusNode.dispose();
    _inputController
      ..removeListener(_handleTextChanged)
      ..dispose();
    super.dispose();
  }

  void _handleTextChanged() {
    if (_editing) {
      _keypadOverlay?.markNeedsBuild();
    }
  }

  void _toggleKeypad() {
    if (_editing) {
      _closeKeypad();
    } else {
      _enterEdit();
    }
  }

  void _enterEdit() {
    if (_safeTotal <= 1 || _scrubbing) return;
    final text = '$_safePage';
    _pristine = true;
    _inputController.value = TextEditingValue(
      text: text,
      selection: TextSelection(baseOffset: 0, extentOffset: text.length),
    );
    setState(() => _editing = true);
    _insertKeypadOverlay();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editing) {
        _focusNode.requestFocus();
      }
    });
  }

  void _closeKeypad() {
    _removeKeypadOverlay();
    _focusNode.unfocus();
    if (_editing && mounted) {
      setState(() => _editing = false);
    } else {
      _editing = false;
    }
  }

  void _submitEdit() {
    final parsed = int.tryParse(_inputController.text.trim());
    _closeKeypad();
    if (parsed == null) return;
    final clamped = parsed.clamp(1, _safeTotal);
    if (clamped != _safePage) {
      widget.onPageChanged(clamped);
    }
  }

  void _tapDigit(String digit) {
    HapticFeedback.selectionClick();
    final maxDigits = math.max(_safeTotal.toString().length + 1, 4);
    final current = _inputController.text;
    String next;
    if (_pristine) {
      _pristine = false;
      next = digit;
    } else if (current == '0') {
      next = digit;
    } else {
      if (current.length >= maxDigits) return;
      next = '$current$digit';
    }
    _inputController.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    _keypadOverlay?.markNeedsBuild();
  }

  void _tapBackspace() {
    HapticFeedback.selectionClick();
    final current = _inputController.text;
    String next;
    if (_pristine || current.length <= 1) {
      _pristine = false;
      next = '';
    } else {
      next = current.substring(0, current.length - 1);
    }
    _inputController.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    _keypadOverlay?.markNeedsBuild();
  }

  void _insertKeypadOverlay() {
    _removeKeypadOverlay();
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    final overlayBox = overlay.context.findRenderObject() as RenderBox?;
    final pillBox = _pillKey.currentContext?.findRenderObject() as RenderBox?;
    final media = MediaQuery.of(overlay.context);
    final bounds = (overlayBox != null && overlayBox.hasSize)
        ? overlayBox.size
        : media.size;
    final safePadding = media.padding;

    double left = (bounds.width - _kKeypadWidth) / 2;
    double top = (bounds.height - _kKeypadEstimatedHeight) / 2;
    if (pillBox != null && pillBox.hasSize) {
      final origin = pillBox.localToGlobal(Offset.zero, ancestor: overlayBox);
      final size = pillBox.size;
      final pillCenterX = origin.dx + size.width / 2;
      final minLeft = safePadding.left + 12.0;
      final maxLeft = math.max(
        minLeft,
        bounds.width - safePadding.right - _kKeypadWidth - 12.0,
      );
      left = (pillCenterX - _kKeypadWidth / 2).clamp(minLeft, maxLeft);

      final spaceBelow =
          bounds.height - safePadding.bottom - (origin.dy + size.height);
      final minTop = safePadding.top + 8.0;
      final maxTop = math.max(
        minTop,
        bounds.height - safePadding.bottom - _kKeypadEstimatedHeight - 8.0,
      );
      if (spaceBelow >= _kKeypadEstimatedHeight + 12.0) {
        top = (origin.dy + size.height + 6.0).clamp(minTop, maxTop);
      } else {
        top = (origin.dy - _kKeypadEstimatedHeight - 6.0).clamp(minTop, maxTop);
      }
    }

    final entry = OverlayEntry(
      builder: (overlayContext) {
        final colors = AppColors.of(overlayContext);
        final textTheme = Theme.of(overlayContext).textTheme;
        final total = _safeTotal;
        final canSubmit = _inputController.text.trim().isNotEmpty;
        final onAccent =
            ThemeData.estimateBrightnessForColor(colors.interactive) ==
                Brightness.dark
            ? Colors.white
            : Colors.black87;

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeKeypad,
              ),
            ),
            Positioned(
              left: left,
              top: top,
              width: _kKeypadWidth,
              child: Material(
                color: Colors.transparent,
                child: Focus(
                  onKeyEvent: (_, event) {
                    if (event is KeyDownEvent &&
                        event.logicalKey == LogicalKeyboardKey.escape) {
                      _closeKeypad();
                      return KeyEventResult.handled;
                    }
                    return KeyEventResult.ignored;
                  },
                  child: Container(
                    key: const ValueKey('cu_pager_keypad'),
                    padding: const EdgeInsets.all(AppSpacing.related),
                    decoration: BoxDecoration(
                      color: colors.cardBackground,
                      borderRadius: AppRadius.panelShape,
                      border: Border.all(
                        color: colors.border,
                        width: AppBorderWidth.hairline,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: colors.shadow,
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: AppSpacing.tight,
                      children: [
                        SizedBox(
                          key: const ValueKey('cu_pager_input'),
                          width: double.infinity,
                          child: CuTextField(
                            controller: _inputController,
                            focusNode: _focusNode,
                            height: AppControlHeight.compact,
                            keyboardType: TextInputType.none,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            textStyle: textTheme.bodySmall?.copyWith(
                              color: colors.itemPrimary,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                            suffix: Padding(
                              padding: const EdgeInsets.only(
                                right: AppSpacing.related,
                              ),
                              child: Text(
                                '/ $total',
                                style: textTheme.labelSmall?.copyWith(
                                  color: colors.itemHint,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            onChanged: (_) => _pristine = false,
                            onSubmitted: (_) => _submitEdit(),
                          ),
                        ),
                        for (final row in const [
                          ['1', '2', '3'],
                          ['4', '5', '6'],
                          ['7', '8', '9'],
                        ])
                          Row(
                            spacing: AppSpacing.inline,
                            children: [
                              for (final digit in row)
                                Expanded(
                                  child: _buildKeypadButton(
                                    key: ValueKey('cu_pager_key_$digit'),
                                    colors: colors,
                                    onTap: () => _tapDigit(digit),
                                    child: Text(
                                      digit,
                                      style: textTheme.bodyMedium?.copyWith(
                                        color: colors.itemPrimary,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        Row(
                          spacing: AppSpacing.inline,
                          children: [
                            Expanded(
                              child: _buildKeypadButton(
                                key: const ValueKey('cu_pager_key_backspace'),
                                colors: colors,
                                onTap: _tapBackspace,
                                child: Icon(
                                  CuIcons.arrowBack,
                                  size: AppIconSize.inline,
                                  color: colors.itemSecondary,
                                ),
                              ),
                            ),
                            Expanded(
                              child: _buildKeypadButton(
                                key: const ValueKey('cu_pager_key_0'),
                                colors: colors,
                                onTap: () => _tapDigit('0'),
                                child: Text(
                                  '0',
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: colors.itemPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: _buildKeypadButton(
                                key: const ValueKey('cu_pager_key_submit'),
                                colors: colors,
                                backgroundColor: canSubmit
                                    ? colors.interactive
                                    : colors.highBackgroundOnCard,
                                onTap: canSubmit ? _submitEdit : null,
                                child: Icon(
                                  CuIcons.check,
                                  size: AppIconSize.inline,
                                  color: canSubmit
                                      ? onAccent
                                      : colors.itemHint,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
    _keypadOverlay = entry;
    overlay.insert(entry);
  }

  Widget _buildKeypadButton({
    Key? key,
    required AppColors colors,
    required Widget child,
    Color? backgroundColor,
    VoidCallback? onTap,
  }) {
    final fill = backgroundColor ?? colors.highBackgroundOnCard;
    return CuPressable(
      key: key,
      onTap: onTap,
      backgroundColor: fill,
      borderRadius: AppRadius.controlShape,
      decoration: backgroundColor == null
          ? BoxDecoration(
              borderRadius: AppRadius.controlShape,
              border: Border.all(
                color: colors.border.withAlpha(110),
                width: AppBorderWidth.hairline,
              ),
            )
          : null,
      child: SizedBox(
        height: 32,
        child: Center(child: child),
      ),
    );
  }

  void _removeKeypadOverlay() {
    final entry = _keypadOverlay;
    _keypadOverlay = null;
    if (entry != null && entry.mounted) {
      entry.remove();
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
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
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

    final firstBtn = widget.showEdgeButtons
        ? CuIconButton(
            icon: CuIcons.chevronsLeft,
            size: AppControlHeight.compact,
            iconSize: AppIconSize.inline,
            hint: l10n.commonFirstPage,
            enabled: page > 1,
            onTap: page > 1 ? () => widget.onPageChanged(1) : null,
          )
        : null;
    final prevBtn = CuIconButton(
      icon: CuIcons.chevronLeft,
      size: AppControlHeight.compact,
      iconSize: AppIconSize.inline,
      hint: l10n.commonPrevPage,
      enabled: page > 1,
      onTap: page > 1 ? () => widget.onPageChanged(page - 1) : null,
    );
    final pill = _buildPagePill(
      colors,
      textTheme,
      l10n.commonPageOf(_scrubbing ? _previewPage : page, total),
      total,
    );
    final nextBtn = CuIconButton(
      icon: CuIcons.chevronRight,
      size: AppControlHeight.compact,
      iconSize: AppIconSize.inline,
      hint: l10n.commonNextPage,
      enabled: page < total,
      onTap: page < total ? () => widget.onPageChanged(page + 1) : null,
    );
    final lastBtn = widget.showEdgeButtons
        ? CuIconButton(
            icon: CuIcons.chevronsRight,
            size: AppControlHeight.compact,
            iconSize: AppIconSize.inline,
            hint: l10n.commonLastPage,
            enabled: page < total,
            onTap: page < total ? () => widget.onPageChanged(total) : null,
          )
        : null;

    final children = switch (widget.layout) {
      CuPagerLayout.centered => [
        ?firstBtn,
        prevBtn,
        pill,
        nextBtn,
        ?lastBtn,
      ],
      CuPagerLayout.leadingIndicator => [
        pill,
        ?firstBtn,
        prevBtn,
        nextBtn,
        ?lastBtn,
      ],
    };

    return Row(
      mainAxisSize: widget.mainAxisSize,
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: AppSpacing.tight,
      children: children,
    );
  }

  Widget _buildPagePill(
    AppColors colors,
    TextTheme textTheme,
    String label,
    int total,
  ) {
    final canInteract = total > 1;
    final active = _scrubbing || _editing;
    return CompositedTransformTarget(
      key: const ValueKey('cu_pager_pill'),
      link: _pillLink,
      child: KeyedSubtree(
        key: _pillKey,
        child: GestureDetector(
          onLongPressStart: canInteract ? _onLongPressStart : null,
          onLongPressMoveUpdate: canInteract ? _onLongPressMoveUpdate : null,
          onLongPressEnd: canInteract ? _onLongPressEnd : null,
          onLongPressCancel: canInteract ? _onLongPressCancel : null,
          child: CuPressable(
            onTap: canInteract ? _toggleKeypad : null,
            borderRadius: AppRadius.controlShape,
            decoration: active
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
                color: active ? colors.interactive : colors.itemSecondary,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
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
        ? iconButton(CuIcons.chevronsLeft, goHome)
        : null;
    final onDownButton = index != 1
        ? iconButton(CuIcons.chevronLeft, onDown)
        : null;
    final onUpButton = !(endPage ?? false)
        ? iconButton(CuIcons.chevronRight, onUp)
        : null;
    final goEndButton = endIndex != null && index != endIndex
        ? iconButton(CuIcons.chevronsRight, goEnd)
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
