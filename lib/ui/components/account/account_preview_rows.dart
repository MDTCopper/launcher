import 'package:copper_launcher/ui/components/avatar/user_avatar.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';

/// 账户页预览行的高度：好友、通知与骨架共用这一档
///
/// 骨架必须与真实行同高，否则读完切换时整块内容会跳一下；行内两行文字
/// 加上下内衬正好落在这一档里
const double kAccountPreviewRowHeight = 48;

/// 账户页统计格：上面是数值、下面是说明，用于身份卡的关键统计
class AccountStat extends StatelessWidget {
  const AccountStat({
    super.key,
    required this.value,
    required this.label,
    this.danger = false,
  });

  final String value;
  final String label;

  /// 需要提醒的统计（如未读通知）用错误色
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.inline,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.titleSmall?.copyWith(
            color: danger ? colors.error : colors.itemPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
        ),
      ],
    );
  }
}

/// 同行预览行共用的按压壳：内衬与骨架一致，按压反馈走 Cu 语义色
class AccountRowPressable extends StatelessWidget {
  const AccountRowPressable({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return CuPressable(
      onTap: onTap,
      borderRadius: AppRadius.itemShape,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.group),
      child: child,
    );
  }
}

/// 好友预览行：头像 + 名字 / 在线状态，整行可点进好友页
class AccountFriendRow extends StatelessWidget {
  const AccountFriendRow({
    super.key,
    required this.name,
    required this.status,
    this.avatarUrl,
    this.online = false,
    this.onTap,
  });

  final String name;

  /// 在线 / 离线 / 正在玩某张地图
  final String status;

  final String? avatarUrl;
  final bool online;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return SizedBox(
      height: kAccountPreviewRowHeight,
      child: AccountRowPressable(
        onTap: onTap,
        child: Row(
          spacing: AppSpacing.related,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                UserAvatar(url: avatarUrl, size: 28),
                Positioned(
                  right: -1,
                  bottom: -1,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: online ? colors.success : colors.itemHint,
                      border: Border.all(
                        color: colors.cardBackground,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.inline,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.itemPrimary,
                    ),
                  ),
                  Text(
                    status,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.itemHint,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: AppIconSize.inline,
              color: colors.itemHint,
            ),
          ],
        ),
      ),
    );
  }
}

/// 通知预览行：图标 + 标题 / 正文 + 时间，未读用主题色标出
class AccountNoticeRow extends StatelessWidget {
  const AccountNoticeRow({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.time,
    this.read = false,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String body;

  /// 已格式化的时间文案，由调用方给
  final String time;

  final bool read;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return SizedBox(
      height: kAccountPreviewRowHeight,
      child: AccountRowPressable(
        onTap: onTap,
        child: Row(
          spacing: AppSpacing.related,
          children: [
            Icon(
              icon,
              size: AppIconSize.item,
              color: read ? colors.itemHint : colors.interactive,
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.inline,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      color: read ? colors.itemSecondary : colors.itemPrimary,
                    ),
                  ),
                  Text(
                    body,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.itemSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              time,
              maxLines: 1,
              style: textTheme.labelSmall?.copyWith(color: colors.itemHint),
            ),
          ],
        ),
      ),
    );
  }
}

/// 预览骨架行：与真实行同高同内衬，块宽用比例，窄窗也不会挤爆
class AccountPreviewRowSkeleton extends StatelessWidget {
  const AccountPreviewRowSkeleton({
    super.key,
    required this.pulse,
    this.showDivider = true,
  });

  /// 0~1 呼吸相位
  final double pulse;

  final bool showDivider;

  Color _blockColor(AppColors colors) =>
      colors.highBackgroundOnCard.withValues(alpha: 0.45 + 0.45 * pulse);

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final block = _blockColor(colors);
    return SizedBox(
      height: kAccountPreviewRowHeight,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.group),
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
            _bar(block, width: 28, height: 28, radius: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.related,
                children: [
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: 0.36,
                    child: _bar(block, height: 10),
                  ),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: 0.22,
                    child: _bar(block, height: 8),
                  ),
                ],
              ),
            ),
            _bar(block, width: 36, height: 8),
          ],
        ),
      ),
    );
  }

  Widget _bar(
    Color color, {
    double? width,
    required double height,
    double? radius,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius ?? AppRadius.control),
      ),
    );
  }
}

/// 预览骨架列表：一条控制器驱动整段呼吸，读完随组件一起 dispose
class AccountPreviewSkeletonList extends StatefulWidget {
  const AccountPreviewSkeletonList({super.key, this.count = 3});

  final int count;

  @override
  State<AccountPreviewSkeletonList> createState() =>
      _AccountPreviewSkeletonListState();
}

class _AccountPreviewSkeletonListState extends State<AccountPreviewSkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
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
              AccountPreviewRowSkeleton(
                key: ValueKey('account-preview-skeleton-$i'),
                pulse: pulse,
                showDivider: i < widget.count - 1,
              ),
          ],
        );
      },
    );
  }
}
