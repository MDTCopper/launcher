import 'package:copper_launcher/ui/components/animation/appear_item.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 版本设置页的分组卡：沿用设计层 `TemplateSection` 的口径
///
/// 标题在卡外、卡面底 + 圆角 + 1px 描边 + 轻投影；卡内多条设置由
/// [CuContentPanel] 画行间分隔线，与外层「标题 - 内容」的节奏一起对齐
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

  @override
  Widget build(BuildContext context) {
    final card = CuContentPanel(
      title: title,
      subtitle: subtitle,
      trailing: trailing == null ? null : Text(trailing!),
      divider: true,
      margin: const EdgeInsets.only(bottom: AppSpacing.group),
      children: children,
    );

    if (!animate) return card;
    return AppearItem(
      key: ValueKey('version-setting-card-$enterKey-$enterEpoch'),
      onceKey: 'version-setting-card-$enterKey-$enterEpoch',
      duration: enterDuration,
      delayMs: enterBaseDelayMs + order * enterStepDelayMs,
      offset: enterOffset,
      curve: Curves.easeOutCubic,
      child: card,
    );
  }
}
