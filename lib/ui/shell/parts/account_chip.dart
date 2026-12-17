import 'package:copper_launcher/ui/components/avatar/user_avatar.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';

/// 账户入口：头像 + 名字 | 1px 分隔 | 未读角标或进入箭头，点开左侧账户抽屉
///
/// 高 30、占宽约 108；[compact] 省掉名字，只留头像与角标，给竖屏居中的页名让位
class AccountChip extends StatelessWidget {
  const AccountChip({
    super.key,
    required this.name,
    required this.avatarUrl,
    required this.unread,
    required this.onTap,
    this.compact = false,
  });

  /// 名字区最宽；超出省略，长用户名不至于把顶栏撑开
  static const double _maxNameWidth = 56;

  /// 分隔线高：比名字矮一截，不与文字基线抢视觉重量
  static const double _dividerHeight = 14;

  /// 未读角标边长：顶栏这一档取 14；条目级的 CuCountBadge 是 18，会盖过顶栏按钮
  static const double _badgeSize = 14;

  /// 没有未读时显示的进入箭头
  static const double _chevronSize = 12;

  final String name;
  final String? avatarUrl;
  final int unread;
  final VoidCallback onTap;

  /// 窄屏档：只留头像与状态段
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return HintLayer(
      hint: (context.maybeL10n ?? AppL10n.current).routeAccount,
      preferPosition: HintPosition.top,
      waitDuration: const Duration(milliseconds: 500),
      child: CuPressable(
        onTap: onTap,
        borderRadius: AppRadius.itemShape,
        backgroundColor: colors.lowBackgroundOnCard,
        decoration: BoxDecoration(
          borderRadius: AppRadius.itemShape,
          border: Border.all(
            color: colors.border,
            width: AppBorderWidth.hairline,
          ),
        ),
        child: SizedBox(
          // 28 + 上下各 1px 描边 = 顶栏里实际占 30 高
          height: 28,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildIdentity(context),
              _buildDivider(context),
              _buildStatus(context),
            ],
          ),
        ),
      ),
    );
  }

  /// 左段：头像 + 名字；未登录时头像退成 account 图标
  Widget _buildIdentity(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.tight),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.tight,
        children: [
          UserAvatar(
            url: avatarUrl,
            size: AppIconSize.item,
            fallbackIcon: CuIcons.accountCircle,
          ),
          if (!compact)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxNameWidth),
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(color: colors.itemPrimary),
              ),
            ),
        ],
      ),
    );
  }

  /// 分段线：只有 1px 宽、比名字矮一截，不与名字基线的视觉重量打架
  Widget _buildDivider(BuildContext context) {
    final colors = AppColors.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.tight),
      child: Container(
        width: AppBorderWidth.hairline,
        height: _dividerHeight,
        color: colors.border,
      ),
    );
  }

  /// 右段：有未读给角标，没有就给「点开有东西」的箭头
  Widget _buildStatus(BuildContext context) {
    final colors = AppColors.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.tight),
      child: unread > 0
          ? _buildUnreadBadge(context)
          : Icon(
              CuIcons.chevronRight,
              size: _chevronSize,
              color: colors.itemHint,
            ),
    );
  }

  /// 计数角标：圆底上是 [AppColors.onError]，暗色白字、亮色近黑
  Widget _buildUnreadBadge(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Container(
      height: _badgeSize,
      constraints: const BoxConstraints(minWidth: _badgeSize),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.tight),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.error,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        '$unread',
        maxLines: 1,
        style: textTheme.labelSmall?.copyWith(color: colors.onError, height: 1),
      ),
    );
  }
}
