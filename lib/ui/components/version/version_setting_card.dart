import 'package:copper_launcher/ui/components/animation/appear_item.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 版本设置页的分组卡：沿用设计层 `TemplateSection` 的口径
///
/// 标题在卡外、卡面底 + 圆角 + 1px 描边 + 轻投影；卡内多条设置之间画一条
/// 1px 分隔线，线上下各留 [dividerPadding]，让分割线在视觉上占一段高度
///
/// 卡与卡之间留 [cardSpacing]（模板口径的 24），比旧版 12 拉大一档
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
    this.trailing,
    this.order = 0,
    this.animate = true,
    this.enterEpoch = 0,
  });

  /// 分区入场基准延迟（与版本选择页同一套 24 / 42）
  static const int enterBaseDelayMs = 24;

  /// 相邻卡片的错峰步长
  static const int enterStepDelayMs = 42;

  static const Duration enterDuration = Duration(milliseconds: 260);
  static const Offset enterOffset = Offset(0, 0.06);

  /// 卡片之间的间距（模板口径的组间距离）
  static const double cardSpacing = AppSpacing.block;

  /// 行间分隔线上下各留的内衬
  static const double dividerPadding = AppSpacing.tight;

  /// 行间分隔线占用高度：1px 线 + 上下各 [dividerPadding]
  static const double dividerOccupiedHeight =
      AppBorderWidth.hairline + dividerPadding * 2;

  final String title;

  /// 卡在页面内的稳定标识：拼进入场 Key，换段时靠 [enterEpoch] 区分
  final String enterKey;

  final List<Widget> children;
  final String? subtitle;
  final String? trailing;

  /// 同段内的序号：延迟 = 24 + 42 × order
  final int order;

  final bool animate;

  final int enterEpoch;

  /// 在每条设置之间插入带内衬的分隔线（不是 CuContentPanel 自带的 1px 线）
  List<Widget> _withDividers() {
    final decorated = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) decorated.add(const _CardDivider());
      decorated.add(children[i]);
    }
    return decorated;
  }

  @override
  Widget build(BuildContext context) {
    final card = CuContentPanel(
      title: title,
      subtitle: subtitle,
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
    return AppearItem(
      key: ValueKey('version-setting-card-$enterKey-$enterEpoch'),
      onceKey: 'version-setting-card-$enterKey-$enterEpoch',
      duration: enterDuration,
      delayMs: enterBaseDelayMs + order * enterStepDelayMs,
      offset: enterOffset,
      curve: Curves.easeOutCubic,
      child: spaced,
    );
  }
}

/// 卡内行间分隔线：1px 线 + 上下内衬，整体占 [VersionSettingCard.dividerOccupiedHeight]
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
