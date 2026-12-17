import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 通用翻页器：首页 / 上一页 / 可点击快捷输入页码 / 下一页 / 末页
///
/// 点击中间页码会原地切换为内置数字输入框，回车或点确认即可跳转到目标页码（自动裁剪到 `1..totalPages`）。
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
  bool _editing = false;
  late final TextEditingController _inputController;
  late final FocusNode _focusNode;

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
    if (widget.totalPages <= 1) return;
    final text = '${widget.page}';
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
    final clamped = parsed.clamp(1, widget.totalPages);
    if (clamped != widget.page) {
      widget.onPageChanged(clamped);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.maybeL10n ?? AppL10n.current;
    final page = widget.page.clamp(1, widget.totalPages < 1 ? 1 : widget.totalPages);
    final total = widget.totalPages < 1 ? 1 : widget.totalPages;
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
              : _buildPagePill(colors, textTheme, l10n.commonPageOf(page, total), total),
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
    return CuPressable(
      key: const ValueKey('cu_pager_pill'),
      onTap: total > 1 ? _enterEdit : null,
      borderRadius: AppRadius.controlShape,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.related,
        vertical: 5,
      ),
      child: Text(
        label,
        style: textTheme.bodySmall?.copyWith(
          color: colors.itemSecondary,
          fontFeatures: const [FontFeature.tabularFigures()],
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
      child: Container(
        height: AppControlHeight.compact,
        padding: const EdgeInsets.only(left: 8, right: 2),
        decoration: BoxDecoration(
          color: colors.inputBackground,
          borderRadius: AppRadius.controlShape,
          border: Border.all(
            color: colors.interactive,
            width: AppBorderWidth.hairline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            SizedBox(
              width: 44,
              child: TextField(
                controller: _inputController,
                focusNode: _focusNode,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.go,
                textAlign: TextAlign.center,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: textTheme.bodySmall?.copyWith(
                  color: colors.itemPrimary,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 4),
                ),
                onSubmitted: (_) => _submitEdit(),
              ),
            ),
            Text(
              '/ $total',
              style: textTheme.labelSmall?.copyWith(
                color: colors.itemHint,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            CuIconButton(
              icon: CuIcons.check,
              size: 24,
              iconSize: 14,
              onTap: _submitEdit,
            ),
          ],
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
