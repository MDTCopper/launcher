import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_list_tile.dart';
import 'package:copper_launcher/ui/components/core/cu_menu.dart';
import 'package:copper_launcher/ui/feature/version_icon.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

/// 版本行高度：图标槽 + 两行文字 + 上下内衬，取 48（触控下限）+ 12
///
/// 骨架行与真实行共用这一个常量，读取完成时列表不会跳
const double kVersionRowHeight = AppControlHeight.item + AppSpacing.group;

/// 版本来源：徽标文案与语气由它决定
enum VersionSource {
  copper('Copper', CuBadgeTone.accent),
  vanilla('原版', CuBadgeTone.neutral),
  be('测试', CuBadgeTone.danger),
  steam('Steam', CuBadgeTone.note),
  local('本地', CuBadgeTone.neutral);

  const VersionSource(this.label, this.tone);

  final String label;
  final CuBadgeTone tone;

  String localizedLabel(BuildContext context) {
    final l10n = context.maybeL10n ?? AppL10n.current;
    return switch (this) {
      VersionSource.copper => 'Copper',
      VersionSource.vanilla => l10n.verRowSourceVanilla,
      VersionSource.be => l10n.verRowSourceBe,
      VersionSource.steam => 'Steam',
      VersionSource.local => l10n.verRowSourceLocal,
    };
  }
}

/// 从版本记录推出来源：Steam > 用户本体（导入 / 扫描）> BE > Copper 加载器 > 原版
VersionSource versionSourceOf(Mindustry version) {
  if (version.steam) return VersionSource.steam;
  if (version.bodyIsUserFile) return VersionSource.local;
  if (version.isBe) return VersionSource.be;
  if (version.launcher == LauncherType.copper) return VersionSource.copper;
  return VersionSource.vanilla;
}

/// 手机端（Android）是否给该版本展示 `JAR` 标签：
/// 手机默认推荐 APK（ART 直跑），仅 `.jar`（安卓桥）版本需要显眼区分；桌面端全为 `.jar` 不额外打标
bool isMobileJarBadgeVisible(Mindustry version) =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android && !version.isApk;

/// 统一的本体文件类型徽标（`JAR` 偏琥珀警示 / `APK` 偏绿推荐）
Widget buildBodyFormatBadge(GameBodyFormat format) => CuBadge(
  label: format.label,
  tone: format == GameBodyFormat.apk
      ? CuBadgeTone.success
      : CuBadgeTone.warning,
);

/// jar 路径的后两段：宽行上够认出版本，又不至于把行撑乱
String versionJarLabel(String jarPath) {
  final segments = jarPath
      .split(RegExp(r'[\\/]'))
      .where((segment) => segment.isNotEmpty)
      .toList();
  if (segments.length <= 2) return segments.join(r'\');
  return segments.sublist(segments.length - 2).join(r'\');
}

/// 版本行：图标 / 版本名 / 版本号 + 来源徽标（+ jar 路径）/ 当前徽标 / 收藏 / 更多
///
/// 行只负责画，选中、收藏、菜单动作都由调用方给；[pathLabel] 可传调用方预先算好的
/// 路径标签，不传时按 [version] 自己的路径现算
class VersionRow extends StatelessWidget {
  const VersionRow({
    super.key,
    required this.version,
    required this.current,
    required this.selected,
    required this.showPath,
    this.pathLabel,
    this.cloudSave = false,
    this.showDivider = true,
    this.onTap,
    this.onToggleLike,
    this.menuItems = const [],
  });

  final Mindustry version;

  /// 是否是启动器当前选中的版本（行内「当前」徽标）
  final bool current;

  /// 是否是列表里被指到的那一行（选中底色）
  final bool selected;

  /// 宽布局才有位置放安装路径
  final bool showPath;

  /// jar 路径标签；不传时按 [version] 的路径现算
  final String? pathLabel;

  /// 是否已开启云存档或存在本地云存档绑定
  final bool cloudSave;

  final bool showDivider;

  final VoidCallback? onTap;
  final VoidCallback? onToggleLike;

  /// 行尾「⋯」的菜单项；为空时不显示菜单按钮
  final List<CuMenuItem> menuItems;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return SizedBox(
      height: kVersionRowHeight,
      child: CuListTile(
        // 选中态走半透明强调底（indicatorBackground 太实，压在磨砂面板上发闷）
        backgroundColor: selected ? colors.selectedBackground : null,
        borderRadius: BorderRadius.zero,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.section,
          vertical: AppSpacing.tight,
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
        onTap: onTap,
        leading: _buildIcon(colors),
        title: Text(
          version.tag,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodyMedium?.copyWith(
            color: colors.itemPrimary,
            fontWeight: current ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
        subtitle: _buildMeta(context, colors, textTheme),
        trailing: _buildActions(context, colors, textTheme),
      ),
    );
  }

  Widget _buildIcon(AppColors colors) {
    return Container(
      width: AppIconSize.large,
      height: AppIconSize.large,
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: AppRadius.itemShape,
        border: Border.all(
          color: colors.border,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: VersionIcon(
        version: version,
        height: AppIconSize.large,
        fallbackScale: 1.0,
        fit: BoxFit.cover,
        borderRadius: AppRadius.itemShape,
      ),
    );
  }

  Widget _buildMeta(
    BuildContext context,
    AppColors colors,
    TextTheme textTheme,
  ) {
    final l10n = context.maybeL10n ?? AppL10n.current;
    final source = versionSourceOf(version);
    final jarLabel = pathLabel ?? versionJarLabel(version.resolvedJarPath);
    final pathStyle = textTheme.bodySmall?.copyWith(
      color: colors.itemHint,
      fontFamily: 'Consolas',
      fontFamilyFallback: const ['Courier New', 'monospace'],
    );

    final badges = <Widget>[
      CuBadge(label: source.localizedLabel(context), tone: source.tone),
      if (isMobileJarBadgeVisible(version))
        buildBodyFormatBadge(GameBodyFormat.jar),
      if (version.isolation)
        CuBadge(label: l10n.verRowBadgeIsolated, tone: CuBadgeTone.neutral),
      if (cloudSave)
        CuBadge(label: l10n.verRowBadgeCloudSave, tone: CuBadgeTone.note),
    ];

    if (!showPath) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        primary: false,
        physics: const ClampingScrollPhysics(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.tight,
          children: [
            Text(
              version.displayRelease,
              maxLines: 1,
              style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
            ),
            ...badges,
          ],
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.tight,
      children: [
        Flexible(
          child: Text(
            version.displayRelease,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
          ),
        ),
        ...badges,
        Flexible(
          child: Text(
            jarLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: pathStyle,
          ),
        ),
      ],
    );
  }

  Widget _buildActions(
    BuildContext context,
    AppColors colors,
    TextTheme textTheme,
  ) {
    final l10n = context.maybeL10n ?? AppL10n.current;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.tight,
      children: [
        if (current) _buildCurrentBadge(context, colors, textTheme),
        CuIconButton.compact(
          icon: version.like ? CuIcons.starFilled : CuIcons.star,
          selected: version.like,
          hint: version.like
              ? l10n.verRowUnfavoriteHint
              : l10n.verRowFavoriteHint,
          onTap: onToggleLike,
        ),
        if (menuItems.isNotEmpty) CuMenuButton(items: menuItems),
      ],
    );
  }

  Widget _buildCurrentBadge(
    BuildContext context,
    AppColors colors,
    TextTheme textTheme,
  ) {
    final l10n = context.maybeL10n ?? AppL10n.current;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.related,
        vertical: AppSpacing.inline,
      ),
      decoration: BoxDecoration(
        color: colors.indicatorBackground,
        borderRadius: AppRadius.controlShape,
      ),
      child: Text(
        l10n.commonCurrent,
        style: textTheme.labelSmall?.copyWith(
          color: colors.onAccentTint,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// 骨架行：与 [VersionRow] 同高同内衬，块状占位随 [pulse] 呼吸
///
/// 只做「读取中」的形体，不做假数据；块宽用比例而不是固定值，窄窗也不会挤爆
class VersionRowSkeleton extends StatelessWidget {
  const VersionRowSkeleton({
    super.key,
    required this.pulse,
    this.showDivider = true,
    this.showPath = false,
  });

  /// 0~1 呼吸相位
  final double pulse;

  final bool showDivider;
  final bool showPath;

  Color _blockColor(AppColors colors) =>
      colors.highBackgroundOnCard.withValues(alpha: 0.45 + 0.45 * pulse);

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final block = _blockColor(colors);

    return SizedBox(
      height: kVersionRowHeight,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.section,
          vertical: AppSpacing.tight,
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
          spacing: AppSpacing.related,
          children: [
            _bar(block, width: AppIconSize.large, height: AppIconSize.large),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.related,
                children: [
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: 0.42,
                    child: _bar(block, height: 10),
                  ),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: showPath ? 0.34 : 0.26,
                    child: _bar(block, height: 8),
                  ),
                ],
              ),
            ),
            _bar(block, width: 36, height: 16),
            _bar(
              block,
              width: AppControlHeight.iconButton,
              height: AppControlHeight.iconButton,
            ),
          ],
        ),
      ),
    );
  }

  Widget _bar(Color color, {double? width, required double height}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: AppRadius.controlShape,
      ),
    );
  }
}

/// 骨架列表：一整个读取阶段的占位，呼吸节奏由自己的一条控制器驱动
///
/// 循环动画跟着组件走：读完时整个骨架被换下，[AnimationController.dispose]
/// 在 dispose 里把 ticker 一起收掉，不会留在读完之后的页面上空转出帧
class VersionSkeletonList extends StatefulWidget {
  const VersionSkeletonList({
    super.key,
    required this.count,
    this.showPath = false,
  });

  final int count;
  final bool showPath;

  @override
  State<VersionSkeletonList> createState() => _VersionSkeletonListState();
}

class _VersionSkeletonListState extends State<VersionSkeletonList>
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
            for (var i = 0; i < widget.count; i++)
              VersionRowSkeleton(
                pulse: pulse,
                showPath: widget.showPath,
                showDivider: i < widget.count - 1,
              ),
          ],
        );
      },
    );
  }
}
