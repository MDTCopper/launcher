import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';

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

  @override
  Widget build(BuildContext context) {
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
      padding: EdgeInsets.all(4),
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
