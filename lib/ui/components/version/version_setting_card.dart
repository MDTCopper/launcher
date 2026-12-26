import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 版本设置页的分组卡：沿用设计层 `TemplateSection` 的口径
///
/// 标题在卡外、卡面底 + 圆角 + 1px 描边 + 轻投影。
/// 卡内**默认在相邻子项之间渲染细分割线**（[showDividers] 默认为 `true`）；
/// 强相关项组可传 `showDividers: false` 关闭分割线，也可通过 [dividerAfter]
/// 精确指定仅在部分子项之后补一条 1px 线（线上下各留 [dividerPadding]）。
///
/// 卡与卡之间留 [cardSpacing]（模板口径的 24）
///
/// 页面分区入场：基准 [enterBaseDelayMs]，按 [order] 逐卡 +[enterStepDelayMs]；
/// [enterEpoch] 由页面在换段时自增，换段重播、窗口换档不重播
class VersionSettingCard extends StatelessWidget {
  const VersionSettingCard({
    super.key,
    required this.title,
    required this.enterKey,
    required this.children,
    this.subtitle,
    this.titleHelpTooltip,
    this.trailing,
    this.order = 0,
    this.animate = true,
    this.enterEpoch = 0,
    this.showDividers = true,
    this.dividerAfter,
  });

  /// 分区入场基准延迟（与版本选择页同一套 24 / 42）
  static const int enterBaseDelayMs = 24;

  /// 相邻卡片的错峰步长
  static const int enterStepDelayMs = 42;

  static const Duration enterDuration = Duration(milliseconds: 260);
  static const Offset enterOffset = Offset(0, 0.06);

  /// 卡片之间的间距（模板口径的组间距离）
  static const double cardSpacing = AppSpacing.block;

  /// 分割线上下各留的内衬
  static const double dividerPadding = AppSpacing.tight;

  /// 分割线占用高度：1px 线 + 上下各 [dividerPadding]
  static const double dividerOccupiedHeight =
      AppBorderWidth.hairline + dividerPadding * 2;

  final String title;

  /// 卡在页面内的稳定标识：拼进入场 Key，换段时靠 [enterEpoch] 区分
  final String enterKey;

  final List<Widget> children;
  final String? subtitle;
  final String? titleHelpTooltip;
  final String? trailing;

  /// 同段内的序号：延迟 = 24 + 42 × order
  final int order;

  final bool animate;

  final int enterEpoch;

  /// 是否在相邻子项之间默认渲染细分割线（强相关项组可设为 `false`）
  final bool showDividers;

  /// 在**这些子项下标之后**补一条分割线（语义分组；传入非 null 时优先于 [showDividers]）
  ///
  /// 例如 `dividerAfter: {1}` 表示第 0、1 项同组，第 1 项与第 2 项之间有线
  final Set<int>? dividerAfter;

  /// 按 [dividerAfter] 或 [showDividers] 决定是否插入带内衬的分隔线
  List<Widget> _withDividers() {
    final decorated = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      final shouldInsertDivider = i > 0 &&
          (dividerAfter != null
              ? dividerAfter!.contains(i - 1)
              : showDividers);
      if (shouldInsertDivider) {
        decorated.add(const _CardDivider());
      }
      decorated.add(children[i]);
    }
    return decorated;
  }

  @override
  Widget build(BuildContext context) {
    final card = CuContentPanel(
      title: title,
      subtitle: subtitle,
      titleHelpTooltip: titleHelpTooltip,
      trailing: trailing == null ? null : Text(trailing!),
      divider: false,
      margin: EdgeInsets.zero,
      children: _withDividers(),
    );
    // 卡距单独加在外层：测量卡面（CuContentPanel）时能拿到真实间距
    final spaced = Padding(
      padding: const EdgeInsets.only(bottom: cardSpacing),
      child: card,
    );

    if (!animate) return spaced;
    return StageItem(
      key: ValueKey('version-setting-card-$enterKey-$enterEpoch'),
      slot: order,
      transitionBuilder: StageTransitions.depthSlide(
        enterBegin: 0.98,
        exitEnd: 0.985,
      ),
      child: spaced,
    );
  }
}

/// 卡内语义分割线：1px 线 + 上下内衬，整体占 [VersionSettingCard.dividerOccupiedHeight]
class _CardDivider extends StatelessWidget {
  const _CardDivider();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      key: const ValueKey('version-setting-card-divider'),
      padding: const EdgeInsets.symmetric(
        vertical: VersionSettingCard.dividerPadding,
      ),
      child: SizedBox(
        height: AppBorderWidth.hairline,
        width: double.infinity,
        child: ColoredBox(color: colors.border),
      ),
    );
  }
}
