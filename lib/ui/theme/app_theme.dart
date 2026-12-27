import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/core/app_locale.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/launcher_icon.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'app_colors.dart';
import 'palette.dart';
import 'system_theme_color.dart';

/// 主题字体与回落链解析结果
typedef ThemeFontSpec = ({String? fontFamily, List<String> fontFamilyFallback});

/// 按目标语言与操作系统常见字体包选主字与回落链
///
/// 候选字体均未命中时：Windows / Android / macOS 交由系统默认或当前正在使用的字体，
/// Linux 末尾用 `sans-serif` 交由 fontconfig 落回桌面当前默认无衬线字体
ThemeFontSpec resolveThemeFont(ui.Locale locale, {TargetPlatform? platform}) {
  final effectivePlatform = platform ?? _currentHostPlatform();
  final languageCode = locale.languageCode.toLowerCase();
  final countryCode = locale.countryCode?.toUpperCase();
  final isTraditionalChinese =
      countryCode == 'TW' || countryCode == 'HK' || countryCode == 'MO';

  switch (effectivePlatform) {
    case TargetPlatform.windows:
      if (languageCode == 'zh') {
        if (isTraditionalChinese) {
          return (
            fontFamily: 'Microsoft JhengHei UI',
            fontFamilyFallback: const <String>[
              'Microsoft JhengHei',
              'Microsoft YaHei UI',
              'Segoe UI Variable Display',
              'Segoe UI',
            ],
          );
        }
        return (
          fontFamily: 'Microsoft YaHei UI',
          fontFamilyFallback: const <String>[
            'Microsoft YaHei',
            'Segoe UI Variable Display',
            'Segoe UI',
            'SimHei',
          ],
        );
      }
      return (
        fontFamily: 'Segoe UI',
        fontFamilyFallback: const <String>[
          'Segoe UI Variable Text',
          'Microsoft YaHei UI',
          'Microsoft YaHei',
        ],
      );

    case TargetPlatform.linux:
      if (languageCode == 'zh') {
        if (isTraditionalChinese) {
          return (
            fontFamily: 'Noto Sans CJK TC',
            fontFamilyFallback: const <String>[
              'Source Han Sans TC',
              'Noto Sans CJK SC',
              'WenQuanYi Micro Hei',
              'WenQuanYi Zen Hei',
              'Noto Sans',
              'Ubuntu',
              'Cantarell',
              'DejaVu Sans',
              'sans-serif',
            ],
          );
        }
        return (
          fontFamily: 'Noto Sans CJK SC',
          fontFamilyFallback: const <String>[
            'Source Han Sans SC',
            'WenQuanYi Micro Hei',
            'WenQuanYi Zen Hei',
            'Noto Sans',
            'Ubuntu',
            'Cantarell',
            'DejaVu Sans',
            'sans-serif',
          ],
        );
      }
      return (
        fontFamily: 'Noto Sans',
        fontFamilyFallback: const <String>[
          'Ubuntu',
          'Cantarell',
          'Liberation Sans',
          'DejaVu Sans',
          'Noto Sans CJK SC',
          'Source Han Sans SC',
          'WenQuanYi Micro Hei',
          'WenQuanYi Zen Hei',
          'sans-serif',
        ],
      );

    case TargetPlatform.android:
      // 保留系统当前正在使用的字体，只补跨语种回落避免中英混排缺字
      if (languageCode == 'zh') {
        return (
          fontFamily: null,
          fontFamilyFallback: const <String>['Noto Sans CJK SC', 'Roboto'],
        );
      }
      return (
        fontFamily: null,
        fontFamilyFallback: const <String>['Roboto', 'Noto Sans CJK SC'],
      );

    case TargetPlatform.macOS:
    case TargetPlatform.iOS:
    case TargetPlatform.fuchsia:
      return (fontFamily: null, fontFamilyFallback: const <String>[]);
  }
}

TargetPlatform _currentHostPlatform() {
  if (Platform.isWindows) return TargetPlatform.windows;
  if (Platform.isLinux) return TargetPlatform.linux;
  if (Platform.isAndroid) return TargetPlatform.android;
  if (Platform.isMacOS) return TargetPlatform.macOS;
  if (Platform.isIOS) return TargetPlatform.iOS;
  return defaultTargetPlatform;
}

///依靠`GlobalKey<CopperLauncherState>`直接调用`CopperLauncherState`的`updateState`更新整个应用主题配置
void themeSwitchTo(ThemeMode mode, ThemeColor color) {
  final setting = config.setting.personalizationOptions;
  final prevColor = setting.themeColor;
  final key = PageKeyProvider.themeKey;
  setting.themeMode = mode;
  setting.themeColor = color;
  key.currentState?.updateTheme();
  config.save();
  if (color != prevColor) {
    unawaited(applyLauncherIcon(color));
  }
  addLog(.info, '切换主题：${mode.name} / ${color.name}', tag: 'Setting');
}

/// 用 [AppColors] 构建完整的 [ThemeData]，同时将AppColors作为[ThemeData.extension]
///
/// [brightness] / [color] 决定色板方向；[locale] 决定字体与回落链，未传时按系统语言与地区解析
ThemeData buildTheme(
  Brightness brightness,
  ThemeColor color, {
  ui.Locale? locale,
}) {
  final isDark = brightness == Brightness.dark;
  // 种子色板：一个主题色只给一个种子，其余 token 由 HCT 解出来
  final seed = switch (color) {
    ThemeColor.copper => const Color(0xFFD89148),
    ThemeColor.titanium => Palette.titanium500,
    ThemeColor.thorium => Palette.thorium500,
    ThemeColor.plastanium => Palette.plastanium500,
    ThemeColor.system => SystemThemeColor.accent ?? const Color(0xFFD89148),
  };
  final colors = AppColors.seeded(seed: seed, dark: isDark);

  final effectiveLocale =
      locale ??
      AppLocalePolicy.resolveDisplayLocale(
        storedLocaleCode: '',
        systemLocales: AppLocalePolicy.currentSystemLocales(),
      );
  final font = resolveThemeFont(effectiveLocale);

  return ThemeData(
    brightness: brightness,
    fontFamily: font.fontFamily,
    fontFamilyFallback: font.fontFamilyFallback.isEmpty
        ? null
        : font.fontFamilyFallback,

    colorScheme: ColorScheme(
      brightness: brightness,
      primary: colors.interactiveLow,
      onPrimary: colors.itemOnInteractive,
      primaryContainer: colors.elevatedBackground,
      secondary: colors.interactive,
      onSecondary: colors.itemOnInteractive,
      secondaryContainer: colors.cardBackground,
      surface: colors.cardBackground,
      onSurface: colors.itemPrimary,
      surfaceContainerHighest: colors.elevatedBackground,
      error: colors.error,
      onError: colors.itemOnInteractive,
      outline: colors.border,
    ),

    // ─────────────────────────────────────────────
    // 页面
    // ─────────────────────────────────────────────
    scaffoldBackgroundColor: colors.pageBackground,
    canvasColor: colors.pageBackground,

    textTheme: TextTheme(
      // ── Display: 超大标题，强调色(interactive)，用于页面主标题、英雄文字 ──
      displayLarge: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.bold,
        color: colors.interactive,
        height: 1.2,
        leadingDistribution: TextLeadingDistribution.even,
      ),
      displayMedium: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.bold,
        color: colors.interactive,
        height: 1.2,
        leadingDistribution: TextLeadingDistribution.even,
      ),
      displaySmall: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: colors.interactive,
        height: 1.2,
        leadingDistribution: TextLeadingDistribution.even,
      ),

      // ── Headline: 区块标题、模块名称 ──
      headlineLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: colors.itemPrimary,
        leadingDistribution: TextLeadingDistribution.even,
      ),
      headlineMedium: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: colors.itemPrimary,
        leadingDistribution: TextLeadingDistribution.even,
      ),
      headlineSmall: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.bold,
        color: colors.itemPrimary,
        leadingDistribution: TextLeadingDistribution.even,
      ),

      // ── Title: 卡片标题、列表项标题、次级标题 ──
      titleLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: colors.itemPrimary,
        leadingDistribution: TextLeadingDistribution.even,
      ),
      titleMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: colors.itemPrimary,
        leadingDistribution: TextLeadingDistribution.even,
      ),
      titleSmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: colors.itemPrimary,
        leadingDistribution: TextLeadingDistribution.even,
      ),

      // ── Body: 正文、说明、注释 ──
      bodyLarge: TextStyle(
        fontSize: 16,
        color: colors.itemSecondary,
        height: 1.5,
        leadingDistribution: TextLeadingDistribution.even,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        color: colors.itemSecondary,
        height: 1.5,
        leadingDistribution: TextLeadingDistribution.even,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        color: colors.itemSecondary,
        height: 1.4,
        leadingDistribution: TextLeadingDistribution.even,
      ),

      // ── Label: 按钮文字、标签、徽标 ──
      labelLarge: TextStyle(
        fontSize: 14,
        color: colors.itemHint,
        leadingDistribution: TextLeadingDistribution.even,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        color: colors.itemHint,
        leadingDistribution: TextLeadingDistribution.even,
      ),
      labelSmall: TextStyle(
        fontSize: 10,
        color: colors.itemHint,
        leadingDistribution: TextLeadingDistribution.even,
      ),
    ),

    // ─────────────────────────────────────────────
    // 图标
    // ─────────────────────────────────────────────
    iconTheme: IconThemeData(color: colors.interactive, size: 24),

    // ─────────────────────────────────────────────
    // 卡片
    // ─────────────────────────────────────────────
    cardTheme: CardThemeData(
      color: colors.cardBackground,
      elevation: 1,
      shadowColor: colors.barrier,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    ),

    // ─────────────────────────────────────────────
    // 输入框
    // ─────────────────────────────────────────────
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      border: OutlineInputBorder(
        borderSide: BorderSide(color: colors.contentBorder),
        borderRadius: BorderRadius.circular(4),
      ),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: colors.contentBorder, width: 2),
        borderRadius: BorderRadius.circular(4),
      ),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: colors.contentBorderFocus, width: 2),
        borderRadius: BorderRadius.circular(12),
      ),
      errorBorder: OutlineInputBorder(
        borderSide: BorderSide(color: colors.error),
        borderRadius: BorderRadius.circular(4),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderSide: BorderSide(color: colors.error, width: 2),
        borderRadius: BorderRadius.circular(12),
      ),
      hintStyle: TextStyle(color: colors.itemHint, fontSize: 14),
      labelStyle: TextStyle(color: colors.itemSecondary, fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
    ),

    // ─────────────────────────────────────────────
    // 交互反馈
    // ─────────────────────────────────────────────
    hoverColor: colors.splash,
    highlightColor: colors.splash,
    splashColor: colors.splash,
    focusColor: colors.splash,

    // ─────────────────────────────────────────────
    // AppBar
    // ─────────────────────────────────────────────
    appBarTheme: AppBarTheme(
      backgroundColor: colors.interactive,
      elevation: 1,
      titleTextStyle: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: colors.itemOnInteractive,
      ),
      toolbarTextStyle: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.bold,
        color: colors.itemOnInteractive,
      ),
      iconTheme: IconThemeData(color: colors.itemOnInteractive),
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      ),
    ),

    // ─────────────────────────────────────────────
    // 分割线
    // ─────────────────────────────────────────────
    dividerTheme: DividerThemeData(
      color: colors.border,
      space: 1,
      thickness: 1,
    ),

    // ─────────────────────────────────────────────
    // 进度条
    // ─────────────────────────────────────────────
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: colors.indicator,
      linearTrackColor: colors.indicator.withAlpha(85),
    ),

    // ─────────────────────────────────────────────
    // 滚动条
    // ─────────────────────────────────────────────
    scrollbarTheme: ScrollbarThemeData(
      radius: const Radius.circular(8),
      // 滑块：hover 微亮 / 按压更亮（暗色）或更暗（亮色）
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed) ||
            states.contains(WidgetState.dragged)) {
          return colors.scrollbarThumbPressed;
        }
        if (states.contains(WidgetState.hovered)) {
          return colors.scrollbarThumbHover;
        }
        return colors.scrollbarThumb;
      }),
      // 槽：hover / 交互时更明显
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.hovered) ||
            states.contains(WidgetState.pressed) ||
            states.contains(WidgetState.dragged)) {
          return colors.scrollbarTrackHover;
        }
        return colors.scrollbarTrack;
      }),
    ),

    // ─────────────────────────────────────────────
    // 滑块
    // ─────────────────────────────────────────────
    sliderTheme: SliderThemeData(
      trackHeight: 8,
      activeTrackColor: colors.interactive,
      inactiveTrackColor: colors.interactive.withAlpha(85),
      disabledActiveTrackColor: colors.interactive.withAlpha(100),
      disabledInactiveTrackColor: colors.interactive.withAlpha(30),
      disabledThumbColor: colors.interactive.withAlpha(185),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
      overlayColor: colors.splash,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
    ),

    // ─────────────────────────────────────────────
    // 开关
    // ─────────────────────────────────────────────
    switchTheme: SwitchThemeData(
      padding: EdgeInsets.zero,
      overlayColor: WidgetStatePropertyAll(colors.splash),
      thumbColor: WidgetStatePropertyAll(colors.interactive),
      trackOutlineColor: WidgetStatePropertyAll(colors.border),
      trackColor: WidgetStatePropertyAll(colors.interactive.withAlpha(55)),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),

    // ─────────────────────────────────────────────
    // 挂载自定义 Token
    // ─────────────────────────────────────────────
    extensions: [
      colors,
      CuSkinTheme(CuSkin.fromAppColors(colors: colors, dark: isDark)),
    ],
  );
}
