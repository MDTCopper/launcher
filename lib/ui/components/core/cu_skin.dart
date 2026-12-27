import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/seed_tones.dart';
import 'package:flutter/material.dart';
import 'package:material_color_utilities/hct/hct.dart';

/// 内核控件统一高度：按钮 / 输入框 / 下拉头共用
///
/// 取 `CuButton` 的实测内容高度：文字行 20 + 上下内衬 9；同一行的控件都按它对齐
const double kCuControlHeight = 38;

/// 将 [CuSkin] 挂载为 [ThemeExtension]，让 `MaterialApp` 的 `AnimatedTheme`
/// 在切换亮暗或主题色时按帧与 [AppColors] 同步插值，避免每次 build 重跑 HCT 解算或
/// 因 `brightness` 在 t=0.5 才翻转导致内容卡等内核组件慢半拍
@immutable
class CuSkinTheme extends ThemeExtension<CuSkinTheme> {
  const CuSkinTheme(this.skin);

  final CuSkin skin;

  @override
  CuSkinTheme copyWith({CuSkin? skin}) => CuSkinTheme(skin ?? this.skin);

  @override
  CuSkinTheme lerp(ThemeExtension<CuSkinTheme>? other, double t) {
    if (other is! CuSkinTheme) return this;
    return CuSkinTheme(CuSkin.lerp(skin, other.skin, t));
  }
}

/// 内核组件取皮肤：优先读取随主题同步插值的 [CuSkinTheme]，
/// 仅在测试等未挂载扩展的局部 Theme 下回退为现场由 [AppColors] 推导。
CuSkin cuSkinOf(BuildContext context) {
  final theme = Theme.of(context);
  final ext = theme.extension<CuSkinTheme>();
  if (ext != null) return ext.skin;
  final colors = AppColors.of(context);
  return CuSkin.fromAppColors(
    colors: colors,
    dark: theme.brightness == Brightness.dark,
  );
}

/// 参考模版的皮肤层：**这一层就是将来要套进 Copper 的东西**
///
/// 色值本身全部由 [TemplateTones]（A 路线：HCT tone 档 + 按目标对比度二分反解）算出来，
/// 这里只做三件事：① 包成 Flutter 的 [Color] ② 给出叠层（hover / pressed / 选中 / 阴影
/// ——这几样业界也都是手写）③ 提供按底色算状态色的 [hoverOn] / [pressedOn]
class CuSkin {
  const CuSkin({
    required this.dark,
    required ToneRamp neutral,
    required this.page,
    required this.surface,
    required this.raised,
    required this.sunken,
    required this.border,
    required this.borderStrong,
    required this.controlBorder,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.accent,
    required this.accentText,
    required this.onAccent,
    required this.accentTint,
    required this.onAccentTint,
    required this.danger,
    required this.dangerText,
    required this.onDanger,
    required this.success,
    required this.warning,
    required this.note,
    required this.noteText,
    required this.hover,
    required this.pressed,
    required this.splash,
    required this.selected,
    required this.shadow,
    required this.segmentHighlightTop,
    required this.segmentHighlightBottom,
    required this.segmentHighlightFace,
    required this.standardDisabledSurface,
    required this.barrier,
  }) : _neutral = neutral;


  /// 以 Copper **现在的主题色**为种子，按 **A 路线**（第 6 版那套）重新生成整套皮肤
  ///
  /// 与 `AppColors.seeded` 同一组参数：中性色度 2.6、实心按模式挪 −5、与卡面留 2
  factory CuSkin.fromAppColors({
    required AppColors colors,
    required bool dark,
  }) {
    final seed = Hct.fromInt(colors.interactive.toARGB32());
    return CuSkin.of(
      hue: seed.hue,
      dark: dark,
      chroma: seed.chroma,
      neutralChroma: 2.6,
      accentTone: seed.tone,
      accentCardContrast: 2,
      accentModeShift: -5,
      splash: colors.splash,
    );
  }

  /// [accentCardContrast] 是实心与卡面的最小对比度（默认 3，调小让高亮色保持更亮）；
  /// [accentModeShift] 实心在亮色下加亮几档、暗色下压暗几档（实验用，默认 6）
  /// [splash] 水波叠层色，默认与 [pressed] 同源；[fromAppColors] 会传入 `AppColors.splash`
  factory CuSkin.of({
    required double hue,
    required bool dark,
    double? chroma,
    double neutralChroma = 3,
    double? accentTone,
    double accentCardContrast = 3,
    double accentModeShift = 6,
    Color? splash,
  }) {
    final seedChroma = chroma ?? 37.0;
    final tones = TemplateTones.of(
      hue: hue,
      chroma: seedChroma,
      dark: dark,
      neutralChroma: neutralChroma,
      accentTone: accentTone,
      accentCardContrast: accentCardContrast,
      accentModeShift: accentModeShift,
    );
    // 阴影与选中态要一点色度：用一个低色度的色阶，别用主题色的满色度
    final shadowRamp = ToneRamp(hue, 12);
    final neutral = ToneRamp(hue, neutralChroma);
    final accent = Color(tones.accent);
    final highlightTopTone = dark ? 44.0 : 98.0;
    final highlightBottomTone = dark ? 38.0 : 96.0;

    return CuSkin(
      dark: dark,
      neutral: neutral,
      page: Color(tones.page),
      surface: Color(tones.surface),
      raised: Color(tones.raised),
      sunken: Color(tones.sunken),
      border: Color(tones.border),
      borderStrong: Color(tones.borderStrong),
      controlBorder: Color(tones.controlBorder),
      textPrimary: Color(tones.textPrimary),
      textSecondary: Color(tones.textSecondary),
      textTertiary: Color(tones.textTertiary),
      accent: accent,
      accentText: Color(tones.accentText),
      onAccent: Color(tones.onAccent),
      accentTint: Color(tones.accentTint),
      onAccentTint: Color(tones.onAccentTint),
      danger: Color(tones.danger),
      dangerText: Color(tones.dangerText),
      onDanger: Color(tones.onDanger),
      success: Color(tones.success),
      warning: Color(tones.warning),
      note: Color(tones.note),
      noteText: Color(tones.noteText),
      // ── 叠层：手写（业界也如此），方向按主题 ──
      hover: dark ? const Color(0x14FFFFFF) : const Color(0x0F000000),
      pressed: dark ? const Color(0x1FFFFFFF) : const Color(0x1A000000),
      splash: splash ?? (dark ? const Color(0x1FFFFFFF) : const Color(0x1A000000)),
      // 选中态就是强调色的一层底；用户 2026-11-03「再加入一点点主题色」→ 亮 0.26 / 暗 0.23
      selected: accent.withAlpha(((dark ? 0.23 : 0.26) * 255).round()),
      shadow: dark
          ? const Color(0x66000000)
          : Color(shadowRamp.at(25)).withAlpha((0.10 * 255).round()),
      segmentHighlightTop: Color(neutral.at(highlightTopTone)),
      segmentHighlightBottom: Color(neutral.at(highlightBottomTone)),
      segmentHighlightFace: Color(
        neutral.at((highlightTopTone + highlightBottomTone) / 2),
      ),
      standardDisabledSurface: Color(neutral.at(dark ? 16 : 84)),
      barrier: dark ? const Color(0x99000000) : const Color(0x66000000),
    );
  }

  final Color page;
  final Color surface;
  final Color raised;
  final Color sunken;
  final Color border;
  final Color borderStrong;

  /// 控件（输入框 / 分段 / 开关轨道）的边界：按 1.4.11 解到 3:1
  final Color controlBorder;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;

  /// 实心强调：只用来铺底，白字必须压得住
  final Color accent;

  /// 强调色的文字 / 图标形态：与实心分开取值，浅暗各一支
  final Color accentText;
  final Color onAccent;

  /// 软底形态（待定用）：淡主题色底 + 深主题色字，块感更轻
  final Color accentTint;
  final Color onAccentTint;

  /// 破坏性：同样是「实心」与「文字」两种形态
  final Color danger;
  final Color dangerText;
  final Color onDanger;
  final Color success;
  final Color warning;

  /// 提示 / 说明（蓝调）：实心形态与文字形态
  final Color note;
  final Color noteText;
  final Color hover;
  final Color pressed;

  /// 水波（点击墨层）的叠层色：设计层不直接读 `AppColors`，由 [fromAppColors]
  /// 从 `AppColors.splash` 映射进来；其余皮肤工厂按与 [pressed] 同源的写法兜底
  final Color splash;
  final Color selected;
  final Color shadow;

  /// 分段选中高亮块上/下渐变与中点底色：随主题平滑插值，避免暗亮切换时在 t=0.5 瞬切
  final Color segmentHighlightTop;
  final Color segmentHighlightBottom;
  final Color segmentHighlightFace;

  /// 禁用的标准按钮底面：随主题平滑插值
  final Color standardDisabledSurface;

  /// 对话框 / 抽屉后面的遮罩（亮色 40%、暗色 60% 黑）：随主题平滑插值
  final Color barrier;

  /// 亮 / 暗：状态叠层的方向与幅度要按它算（见 [hoverOn]）
  final bool dark;

  /// 中性色阶：需要「取某一档」的控件（分段的渐变、细描边）用它，别自己写色值
  final ToneRamp _neutral;

  /// 取中性色阶的任意一档 tone（0 黑 ~ 100 白）
  Color neutralTone(double tone) => Color(_neutral.at(tone));

  /// 在两套皮肤之间逐色槽线性插值，供主题过渡期间与 [AppColors.lerp] 同步跟帧，
  /// 避免 `cuSkinOf` 依赖 `brightness` 在 t=0.5 处才切暗/亮导致「慢半拍」跳变
  static CuSkin lerp(CuSkin a, CuSkin b, double t) {
    if (t <= 0) return a;
    if (t >= 1) return b;
    return CuSkin(
      dark: t < 0.5 ? a.dark : b.dark,
      neutral: t < 0.5 ? a._neutral : b._neutral,
      page: Color.lerp(a.page, b.page, t)!,
      surface: Color.lerp(a.surface, b.surface, t)!,
      raised: Color.lerp(a.raised, b.raised, t)!,
      sunken: Color.lerp(a.sunken, b.sunken, t)!,
      border: Color.lerp(a.border, b.border, t)!,
      borderStrong: Color.lerp(a.borderStrong, b.borderStrong, t)!,
      controlBorder: Color.lerp(a.controlBorder, b.controlBorder, t)!,
      textPrimary: Color.lerp(a.textPrimary, b.textPrimary, t)!,
      textSecondary: Color.lerp(a.textSecondary, b.textSecondary, t)!,
      textTertiary: Color.lerp(a.textTertiary, b.textTertiary, t)!,
      accent: Color.lerp(a.accent, b.accent, t)!,
      accentText: Color.lerp(a.accentText, b.accentText, t)!,
      onAccent: Color.lerp(a.onAccent, b.onAccent, t)!,
      accentTint: Color.lerp(a.accentTint, b.accentTint, t)!,
      onAccentTint: Color.lerp(a.onAccentTint, b.onAccentTint, t)!,
      danger: Color.lerp(a.danger, b.danger, t)!,
      dangerText: Color.lerp(a.dangerText, b.dangerText, t)!,
      onDanger: Color.lerp(a.onDanger, b.onDanger, t)!,
      success: Color.lerp(a.success, b.success, t)!,
      warning: Color.lerp(a.warning, b.warning, t)!,
      note: Color.lerp(a.note, b.note, t)!,
      noteText: Color.lerp(a.noteText, b.noteText, t)!,
      hover: Color.lerp(a.hover, b.hover, t)!,
      pressed: Color.lerp(a.pressed, b.pressed, t)!,
      splash: Color.lerp(a.splash, b.splash, t)!,
      selected: Color.lerp(a.selected, b.selected, t)!,
      shadow: Color.lerp(a.shadow, b.shadow, t)!,
      segmentHighlightTop: Color.lerp(
        a.segmentHighlightTop,
        b.segmentHighlightTop,
        t,
      )!,
      segmentHighlightBottom: Color.lerp(
        a.segmentHighlightBottom,
        b.segmentHighlightBottom,
        t,
      )!,
      segmentHighlightFace: Color.lerp(
        a.segmentHighlightFace,
        b.segmentHighlightFace,
        t,
      )!,
      standardDisabledSurface: Color.lerp(
        a.standardDisabledSurface,
        b.standardDisabledSurface,
        t,
      )!,
      barrier: Color.lerp(a.barrier, b.barrier, t)!,
    );
  }

  /// 禁用态前景：正文的 38%（Fluent 与 M3 的禁用字口径）
  ///
  /// 禁用态不参与对比度校验，但它必须一眼看出「不能点」而不是「坏掉了」，
  /// 所以只降不染色：保住中性色相的明度关系，危险 / 强调这些语义色在禁用时一律退成它
  Color get textDisabled => textPrimary.withAlpha((0.38 * 255).round());

  /// 禁用态的控件边界：常态的一半，形状还在但不再抢眼
  Color get controlBorderDisabled =>
      controlBorder.withAlpha((0.5 * 255).round());

  // ── 外壳用的派生色（2026-11-04 覆盖度审计后补，AppColors 里有、皮肤里原先没有）──

  /// 滚动条：槽 = 凹槽面，拇指 = 强边界，悬停提到三级字色
  Color get scrollbarTrack => sunken;
  Color get scrollbarThumb => borderStrong;
  Color get scrollbarThumbHover => textTertiary;

  /// 禁用的实心：主题色只留 12%（用户 2026-10-24「实心变的颜色更透明一点」）
  ///
  /// 换成中性灰会让「主行动不可用」和「标准不可用」长得一模一样；留一层淡主题色，
  /// 既看得出它原本是主行动，又不会跟可用态抢
  Color get solidDisabledSurface => accent.withAlpha((0.12 * 255).round());

  /// 悬停 / 按下：压在**控件自己的底色**上算出来的一层
  ///
  /// 四条规则（前三条都是踩出来的）：
  /// ① **必须是半透明的一层** —— `ReboundContainer` 的悬浮层是 `Positioned.fill`
  ///    画在**内容之上**的，给不透明色会直接把字盖掉（用户 2026-10-05「部分按钮悬停字会消失」）
  /// ② **方向按「离开它坐着的那个面」**，不是一律按主题：同一个主题里，控件可能坐在卡面上、
  ///    也可能坐在分段的凹槽底上，一律叠白/黑会让其中一种撞上它的底
  /// ③ **推不动就反向推**：亮色下分段的选中格已经接近白色（tone 98），再提亮几乎没有
  ///    变化，而叠一层黑又会落到凹槽底（tone 90）上 —— 看着像选中格在悬停时消失
  ///    （用户 2026-10-05「激活按钮在悬停时会与背景融合」）。
  ///    反向推的幅度**按状态分**：悬停只推一半，留在自己这一侧（离底还有 1.1 以上）；
  ///    按下推满，**直接压到另一侧** —— 只推一半时按下会比悬停更贴近那个底，反而更糊
  ///    （用户 2026-10-05「激活的按钮的点击效果的融合现象更严重」）
  /// ④ 透明底：它显示的就是坐着的那个面，按主题方向给
  ///
  /// [on] 是控件实际坐着的面，默认卡面；分段里传它的凹槽底
  Color hoverOn(Color base, {Color? on}) =>
      _stateOn(base, on ?? surface, dark ? 0.10 : 0.08, flipped: 0.5);

  Color pressedOn(Color base, {Color? on}) =>
      _stateOn(base, on ?? surface, dark ? 0.16 : 0.13, flipped: 1);

  /// 实心按钮的状态：**朝远离其上文字的方向**走 —— 文字是近白，所以两个主题都压暗，
  /// 幅度再大一档（饱和实心上 6~8% 的叠层几乎看不出，用户 2026-10-05
  /// 「在主题色按钮上的悬停不够亮，几乎没感觉」）。
  /// 压暗同时把白字对比度**抬高**（实测 4.94 → 6.24），不会为了「有感觉」把可读性做掉；
  /// 反过来说，暗色下若为了「更亮」而提亮实心，白字会掉到 3.6 不达标 —— 这是**不能**走的方向
  Color solidHoverOn(Color base) =>
      _overlayOn(base, dark ? 0.16 : 0.14, Colors.black);

  Color solidPressedOn(Color base) =>
      _overlayOn(base, dark ? 0.24 : 0.22, Colors.black);

  Color _stateOn(
    Color base,
    Color backdrop,
    double amount, {
    required double flipped,
  }) {
    if (base.a < 1) {
      return _overlayOn(base, amount, dark ? Colors.white : Colors.black);
    }
    final lighter =
        toneLuminance(base.toARGB32()) > toneLuminance(backdrop.toARGB32());
    var overlay = lighter ? Colors.white : Colors.black;
    var applied = amount;
    if (_shift(base, overlay, applied) < 3) {
      overlay = lighter ? Colors.black : Colors.white;
      applied = amount * flipped;
    }
    return _overlayOn(base, applied, overlay);
  }

  /// 叠一层之后通道最大的位移（用来判断「这个方向还推得动吗」）
  double _shift(Color base, Color overlay, double amount) {
    final channels = [
      (base.r * 255, overlay.r * 255),
      (base.g * 255, overlay.g * 255),
      (base.b * 255, overlay.b * 255),
    ];
    var shift = 0.0;
    for (final (b, o) in channels) {
      final moved = (o * amount + b * (1 - amount) - b).abs();
      if (moved > shift) shift = moved;
    }
    return shift;
  }

  Color _overlayOn(Color base, double amount, Color overlay) =>
      overlay.withAlpha((amount * 255).round());
}

/// 文字层级：桌面密度，靠字重不靠把尺寸吹大
///
/// **卡片标题 16 w600**（2026-10-05 用户看完样张：「标题是否有些小了」）。
/// 原来按 Fluent 的「空间紧时才用 Body Strong 14 w600」定成 14，但样张的卡里
/// 留白是足的（组间 24 / 内衬 16），14 的标题跟 14 的正文只差字重、压不住卡；
/// 16 w600 正好是项目里 `titleLarge` 那一档 ⇒ 与旧页面同尺寸，只把 bold 降成 w600、
/// 主题色换成中性主色
class CuType {
  static const page = TextStyle(
    fontSize: 20,
    height: 28 / 20,
    fontWeight: FontWeight.w600,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const section = TextStyle(
    fontSize: 16,
    height: 22 / 16,
    fontWeight: FontWeight.w600,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const item = TextStyle(
    fontSize: 14,
    height: 20 / 14,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const caption = TextStyle(
    fontSize: 12,
    height: 16 / 12,
    leadingDistribution: TextLeadingDistribution.even,
  );
  static const micro = TextStyle(
    fontSize: 11,
    height: 14 / 11,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.3,
    leadingDistribution: TextLeadingDistribution.even,
  );
}

/// 几何：4 的倍数，4 / 8 / 12 / 16 / 24 / 32
class CuSpace {
  ///2
  static const xxs = 2.0;

  ///4
  static const xs = 4.0;

  ///8
  static const sm = 8.0;

  ///12
  static const md = 12.0;

  ///16
  static const lg = 16.0;

  ///24
  static const xl = 24.0;

  ///32
  static const xxl = 32.0;
}

class CuRadius {
  /// 控件圆角：全仓按钮 / 图标按钮 / 分段高亮块 / 菜单项统一 8px（对齐 AppRadius.control）
  static const control = 8.0;

  /// 控件外框圆角：输入框 / 下拉头部 / 分段凹槽统一 8px，与按钮齐平
  static const controlOuter = 8.0;

  /// 卡片与浮层圆角：12px（对齐 AppRadius.panel）
  static const card = 12.0;
  static const pill = 999.0;
}
