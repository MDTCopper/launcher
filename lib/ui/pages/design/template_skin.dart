import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:material_color_utilities/hct/hct.dart';

import 'radix_colors.dart';
import 'package:copper_launcher/ui/theme/seed_tones.dart';

/// Copper 四个主题色：**换一个种子，整套皮肤重算**
///
/// 2026-10-05 换到 A 路线（HCT）：这四个数是**旧 HSL 色相在 CAM16 刻度上的坐标**
/// ——用一次性探针把 `HSL 33 / 210 / 305 / 97 @ S .5 L .5` 换算过来，色度按各主题
/// 原有的浓度保留，所以观感与之前一致，只是坐标系换成了**感知均匀**的那个。
/// 与 M3 一样：种子给「色相 + 色度」，其余全部推出来
abstract final class TemplateHues {
  static const named = <({String name, double hue, double chroma})>[
    (name: '铜', hue: 68.7, chroma: 37),
    (name: '钛', hue: 253.4, chroma: 46),
    (name: '钍', hue: 336.2, chroma: 74),
    (name: '塑钢', hue: 136.9, chroma: 67),
  ];

  static const copper = 68.7;
  static const titanium = 253.4;
  static const thorium = 336.2;
  static const plastanium = 136.9;

  /// 每个色相自带的色度（种子浓度）；认不出来就给铜的
  static double chromaOf(double hue) => named
      .firstWhere((item) => item.hue == hue, orElse: () => named.first)
      .chroma;
}

/// 参考模版的皮肤层：**这一层就是将来要套进 Copper 的东西**
///
/// 色值本身全部由 [TemplateTones]（A 路线：HCT tone 档 + 按目标对比度二分反解）算出来，
/// 这里只做三件事：① 包成 Flutter 的 [Color] ② 给出叠层（hover / pressed / 选中 / 阴影
/// ——这几样业界也都是手写）③ 提供按底色算状态色的 [hoverOn] / [pressedOn]
class TemplateSkin {
  const TemplateSkin({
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
  }) : _neutral = neutral;

  /// 用户在「种子配色」页里调出来的那一组，固化成默认皮肤（2026-11-03）
  ///
  /// 种子 #D89148（hue 63.2 / chroma 41.1）、表面色度 2.6、实心偏移 −5——
  /// 比第 21 代多一点点主题色：页面底色的铜调加了一档、选中底也加重
  factory TemplateSkin.tuned({required bool dark}) {
    final seed = Hct.fromInt(0xFFD89148);
    return TemplateSkin.of(
      hue: seed.hue,
      chroma: seed.chroma,
      dark: dark,
      neutralChroma: 2.6,
      accentTone: seed.tone,
      accentCardContrast: 2,
      accentModeShift: -5,
    );
  }

  /// 取当前 App 主题的皮肤：以 [AppColors] 里由种子解出的强调色为种子重算整套
  /// 这样设计层组件与正式界面同源（换主题色 / 调色板参数时一起变）
  static TemplateSkin ofContext(BuildContext context) => TemplateSkin.fromAppColors(
    colors: AppColors.of(context),
    dark: Theme.of(context).brightness == Brightness.dark,
  );

  /// 以 Copper **现在的主题色**为种子，按 **A 路线**（第 6 版那套）重新生成整套皮肤
  ///
  /// 与 `AppColors.seeded` 同一组参数：中性色度 2.6、实心按模式挪 −5、与卡面留 2
  factory TemplateSkin.fromAppColors({
    required AppColors colors,
    required bool dark,
  }) {
    final seed = Hct.fromInt(colors.interactive.toARGB32());
    return TemplateSkin.of(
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

  /// 直接用 **Radix Colors** 的 12 档色阶拼一套（2026-11-03 用户要求试试 Radix）
  ///
  /// 不做解色：中性走 sand，实心 / 浅底走 accent 那支（默认 amber，可传 bronze / yellow 等），
  /// 危险 red、成功 green、警告 yellow；字色按 Radix 语义取 11（次要）/ 12（正文）档，
  /// 实心上的字白字够 4.5 就用白字，否则用该色阶的 12 档（Radix 给高对比字用的深色）
  factory TemplateSkin.radix({required bool dark, List<int>? accent}) {
    final accentScale = accent ?? (dark ? amberDark : amberLight);
    final sand = dark ? sandDark : sandLight;
    final red = dark ? redDark : redLight;
    final green = dark ? greenDark : greenLight;
    final yellow = dark ? yellowDark : yellowLight;
    // 提示（note）用蓝调：Radix 沙色系里没有蓝色，直接按 HCT 解一档
    final noteRamp = ToneRamp(250.5, 55);
    const white = 0xFFFFFFFF;

    Color pick(List<int> scale, int step) => Color(scale[step - 1]);
    int onSolid(List<int> scale) =>
        toneContrast(white, scale[8]) >= 4.5 ? white : scale[11];

    return TemplateSkin(
      dark: dark,
      // 分段渐变只要一条中性档：Radix 的沙色没有 tone 曲线，用同位相的纯灰色阶顶着
      neutral: ToneRamp(Hct.fromInt(accentScale[8]).hue, 0),
      page: pick(sand, 1),
      surface: pick(sand, 2),
      raised: pick(sand, dark ? 3 : 1),
      sunken: pick(sand, 3),
      border: pick(sand, 6),
      borderStrong: pick(sand, 7),
      controlBorder: pick(sand, 7),
      textPrimary: pick(sand, 12),
      textSecondary: pick(sand, 11),
      textTertiary: pick(sand, 11),
      accent: pick(accentScale, 9),
      accentText: pick(accentScale, 11),
      onAccent: Color(onSolid(accentScale)),
      accentTint: pick(accentScale, 3),
      onAccentTint: pick(accentScale, 12),
      danger: pick(red, 9),
      dangerText: pick(red, 11),
      onDanger: Color(onSolid(red)),
      success: pick(green, dark ? 11 : 9),
      warning: pick(yellow, dark ? 11 : 9),
      note: Color(noteRamp.solveOn(sand[1], dark ? 5.5 : 5, lighter: dark)),
      noteText: Color(noteRamp.solveOn(sand[1], dark ? 5.5 : 5, lighter: dark)),
      hover: dark ? const Color(0x14FFFFFF) : const Color(0x0F000000),
      pressed: dark ? const Color(0x1FFFFFFF) : const Color(0x1A000000),
      splash: dark ? const Color(0x1FFFFFFF) : const Color(0x1A000000),
      selected: pick(
        accentScale,
        9,
      ).withAlpha(((dark ? 0.10 : 0.12) * 255).round()),
      shadow: dark ? const Color(0x66000000) : const Color(0x22000000),
    );
  }

  /// 从一个主题种子（色相 + 色度）生成整套皮肤；不给色度就按命名色相查表
  ///
  /// [neutralChroma] 传 0 只影响表面：表面变纯灰，铜色仍由种子决定；
  /// [accentTone] 是种子自己的明度，给了实心就照原样渲染（不再压暗），其上文字自动换深色；
  /// [accentCardContrast] 是实心与卡面的最小对比度（默认 3，调小让高亮色保持更亮）；
  /// [accentModeShift] 实心在亮色下加亮几档、暗色下压暗几档（实验用，默认 6）
  /// [splash] 水波叠层色，默认与 [pressed] 同源；[fromAppColors] 会传入 `AppColors.splash`
  factory TemplateSkin.of({
    required double hue,
    required bool dark,
    double? chroma,
    double neutralChroma = 3,
    double? accentTone,
    double accentCardContrast = 3,
    double accentModeShift = 6,
    Color? splash,
  }) {
    final seedChroma = chroma ?? TemplateHues.chromaOf(hue);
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
    final accent = Color(tones.accent);

    return TemplateSkin(
      dark: dark,
      neutral: ToneRamp(hue, neutralChroma),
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

  /// 亮 / 暗：状态叠层的方向与幅度要按它算（见 [hoverOn]）
  final bool dark;

  /// 中性色阶：需要「取某一档」的控件（分段的渐变、细描边）用它，别自己写色值
  final ToneRamp _neutral;

  /// 取中性色阶的任意一档 tone（0 黑 ~ 100 白）
  Color neutralTone(double tone) => Color(_neutral.at(tone));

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

  /// 对话框 / 抽屉后面的遮罩（亮色 40%、暗色 60% 黑）
  Color get barrier => dark ? const Color(0x99000000) : const Color(0x66000000);

  /// 禁用的实心：主题色只留 12%（用户 2026-10-24「实心变的颜色更透明一点」）
  ///
  /// 换成中性灰会让「主行动不可用」和「标准不可用」长得一模一样；留一层淡主题色，
  /// 既看得出它原本是主行动，又不会跟可用态抢
  Color get solidDisabledSurface => accent.withAlpha((0.12 * 255).round());

  /// 禁用的标准：比控件面再暗一档（同一次口径「标准更暗一点」）
  Color get standardDisabledSurface => neutralTone(dark ? 16 : 84);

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
class TemplateType {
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
class TemplateSpace {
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

class TemplateRadius {
  /// 控件圆角：全仓按钮 / 图标按钮 / 分段高亮块 / 菜单项统一 8px（对齐 AppRadius.control）
  static const control = 8.0;

  /// 控件外框圆角：输入框 / 下拉头部 / 分段凹槽统一 8px，与按钮齐平
  static const controlOuter = 8.0;

  /// 卡片与浮层圆角：12px（对齐 AppRadius.panel）
  static const card = 12.0;
  static const pill = 999.0;
}

/// 标准设计尺寸与断点（用户 2026-11-06 定）
///
/// **标准尺寸 = 桌面端允许的最小窗口 `760 × 450`**（`lib/main.dart` 的 `minimumSize`），
/// 也就是手机横屏那个量级（≈ 780×360）。所有页面**以这个尺寸为「正常态」**设计，
/// 再往上适配宽屏（≥ [wide]）、往下适配窄屏（< [designWidth]，例如抽屉 360）。
///
/// 注意：基准尺寸本身**不触发窄屏排布**（用户 2026-11-06 明确），
/// 判定用 `<`（[isCompact]），不是 `<=`。
abstract final class TemplateBreakpoints {
  /// 基准宽（最小窗口）＝正常态：表格用固定列、头卡横排
  static const designWidth = 760.0;

  /// 基准高（最小窗口）
  static const designHeight = 450.0;

  /// 窄屏上界（不含）：比基准再窄才换成紧凑间距、隐藏表头、按钮通栏
  static const compact = designWidth;

  /// ≥ 这个宽度按宽屏排：内容区可以分栏、列表可以双列
  static const wide = 1100.0;

  /// 右侧抽屉的内容宽度（任务卡 / 日志卡按它判断）
  static const drawerWidth = 360.0;

  /// 左侧导航栏展开宽度：**默认布局要按「侧栏都打开」算内容宽**（用户 2026-11-07）
  static const navRailWidth = 180.0;

  /// 右侧抽屉宽度（覆盖式打开，不占内容宽；留常量给将来做推挤式）
  static const sidePanelWidth = 320.0;

  /// 给定窗口宽，默认布局可用的内容宽（减掉展开的左侧导航）
  ///
  /// 用户 2026-11-07：「设计默认布局时，按照左右都打开侧边栏的尺寸计算」——
  /// 现在的右侧抽屉是覆盖式的（`endDrawer`），所以只减左侧导航；
  /// 若将来改成推挤式，把 [sidePanelWidth] 一起减掉即可
  static double contentWidth(double windowWidth) => windowWidth - navRailWidth;

  /// 窗口是否该走窄屏排布：**看窗口宽，不看组件自身宽度**（用户 2026-11-07）
  ///
  /// 组件放在 180 侧栏右边时自身只有 ~580 宽，但窗口仍是基准尺寸，不该触发窄屏
  static bool isCompactWindow(double windowWidth) => windowWidth < compact;

  /// 给定宽度是否按窄屏排（`< compact`：基准宽度走正常排布）
  static bool isCompact(double width) => width < compact;

  /// 给定宽度是否按宽屏排（`>= wide`）
  static bool isWide(double width) => width >= wide;
}

/// WCAG 2.x 对比度（判定函数只能用它；APCA 仍是草案，只当诊断）
/// 计算本身在纯 Dart 的 `seed_tones.dart` 里，这里只是给 Flutter 的 [Color] 用
double templateContrast(Color a, Color b) =>
    toneContrast(a.toARGB32(), b.toARGB32());

double templateLuminance(Color color) => toneLuminance(color.toARGB32());
