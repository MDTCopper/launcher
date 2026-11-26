import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// Material 按钮 / InkWell 的悬停反馈统一到项目 token
///
/// 裸 `IconButton` / `TextButton` / `InkWell` 默认走 M3 的 overlay（`onSurface` 8%
/// 中性灰底）——暗色下就是用户说的「悬停灰底」。项目的悬停语义是
/// `TemplateSkin.hoverOn(base)`：暗色往白推 10%、亮色往黑推 8%，按下再深一档。
///
/// 对摆在任意底色上的按钮，用 `hoverOn(Colors.transparent)` 拿到的**半透明**叠层
/// 直接叠在自己的底色上，就等于 `hoverOn(该处底色)` 的实色结果 —— 与同底
/// [CuPressable] 行的悬停像素完全一致，且不需要知道按钮坐在什么颜色上。
///
/// - [cuHoverButtonStyle]：给 `ButtonStyle` 型按钮（`IconButton` / `TextButton` /
///   `FilledButton` / `OutlinedButton` …）用，覆盖悬停 / 聚焦 / 按下三态并关水波
/// - [cuHoverOverlay] / [cuPressedOverlay]：给 `InkWell` / `InkResponse` 的
///   `hoverColor` / `focusColor` / `highlightColor` 用
///
/// [base] = 按钮实际所在的底色（决定悬停往亮还是往暗推）；不传按卡面
/// [AppColors.cardBackground] 算
ButtonStyle cuHoverButtonStyle(
  BuildContext context, {
  Color? base,
}) {
  final skin = cuSkinOf(context);
  final effectiveBase = base ?? AppColors.of(context).cardBackground;
  return ButtonStyle(
    overlayColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.pressed)) {
        return skin.pressedOn(effectiveBase);
      }
      if (states.contains(WidgetState.hovered) ||
          states.contains(WidgetState.focused)) {
        return skin.hoverOn(effectiveBase);
      }
      return Colors.transparent;
    }),
    splashFactory: NoSplash.splashFactory,
  );
}

/// 悬停叠层：`hoverOn(transparent)`，叠在按钮自己的底色上即与 `hoverOn(底色)` 等值
Color cuHoverOverlay(BuildContext context, {Color? base}) => cuSkinOf(
  context,
).hoverOn(base ?? AppColors.of(context).cardBackground);

/// 按下叠层：`pressedOn(base)`，[base] 不传时按卡面
Color cuPressedOverlay(BuildContext context, {Color? base}) => cuSkinOf(
  context,
).pressedOn(base ?? AppColors.of(context).cardBackground);

/// 水波色：项目 splash token
Color cuSplashOverlay(BuildContext context) => cuSkinOf(context).splash;
