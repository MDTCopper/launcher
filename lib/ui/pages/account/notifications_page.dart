import 'dart:async';

import 'package:copper_launcher/data/net/mdtbbs/mdtbbs_friends_api.dart';
import 'package:copper_launcher/domain/account/account_manager.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_multiplayer_service.dart';
import 'package:copper_launcher/domain/mdtbbs/mdtbbs_notification_service.dart';
import 'package:copper_launcher/ui/components/animation/stage_item.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_states.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/shell/app_navigation.dart';
import 'package:copper_launcher/ui/pages/online/online_page.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/format/date_time_format.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/l10n/app_localizations.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/components/animation/loop/dot_matrix_loading.dart';

const notificationsPageRouteKey = '/notifications';

/// 账户通知页：好友请求、联机邀请与系统提示都堆在这里
///
/// 数据来自 [MdtbbsNotificationService]（实时事件优先、轮询兜底），
/// 每条都带「就地处理」的按钮：好友请求可以同意 / 拒绝，联机邀请可以直接接受
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, this.embeddedInDrawer = false});

  /// 是否内嵌在左抽屉中：内嵌时不自带滚动容器与大外边距，由抽屉统一滚动
  final bool embeddedInDrawer;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  MdtbbsNotificationService get _notifications =>
      MdtbbsNotificationService.instance;

  /// 正在处理某条通知（按钮转圈、防重复点）
  String? _busyId;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _notifications.items,
      builder: (context, _) {
        final items = _notifications.items.value;
        final panel = CuContentPanel(
          title: AppLocalizations.of(context).notifyTitle,
          subtitle: items.isEmpty ? null : AppLocalizations.of(context).notifyUnreadCount(_notifications.unreadCount),
          trailing: items.isEmpty
              ? null
              : CuButton(
                  key: const ValueKey('notifications-mark-all-read'),
                  label: AppLocalizations.of(context).notifyMarkAllRead,
                  icon: CuIcons.mail,
                  kind: CuButtonKind.quiet,
                  enabled: _notifications.unreadCount > 0,
                  onTap: _notifications.markAllRead,
                ),
          divider: false,
          flush: true,
          margin: EdgeInsets.zero,
          children: [
            if (items.isEmpty)
              StageItem(
                slot: 1,
                transitionBuilder: StageTransitions.depthSlide(distance: 18),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.group),
                  child: CuEmptyState(
                    icon: CuIcons.bell,
                    title: AppLocalizations.of(context).notifyEmptyTitle,
                    message: AppLocalizations.of(context).notifyEmptyMsg,
                  ),
                ),
              )
            else
              for (var i = 0; i < items.length; i++)
                StageItem(
                  key: ValueKey('notify_stage_${items[i].id}'),
                  slot: i < 10 ? i + 1 : 10,
                  transitionBuilder: StageTransitions.depthSlide(distance: 18),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.group,
                      vertical: AppSpacing.related,
                    ),
                    child: _buildRow(context, items[i]),
                  ),
                ),
          ],
        );
        final stagedPanel = StageItem(
          slot: 0,
          transitionBuilder: StageTransitions.depthSlide(distance: 16),
          child: panel,
        );
        return CuSingleChildScrollView(
          padding: widget.embeddedInDrawer
              ? const EdgeInsets.fromLTRB(
                  AppSpacing.group,
                  AppSpacing.group,
                  AppSpacing.group,
                  AppSpacing.section,
                )
              : const EdgeInsets.all(AppSpacing.block),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              stagedPanel,
              // 独立页在竖屏滚到底时给底部浮岛让位
              if (!widget.embeddedInDrawer) const ShellBottomNavSpacer(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRow(BuildContext context, MdtbbsNoticeItem item) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final busy = _busyId == item.id;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.related,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(
            resolveFeedbackIcon(item.icon),
            size: AppIconSize.item,
            color: item.read ? colors.itemHint : colors.interactive,
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.inline,
            children: [
              Row(
                spacing: AppSpacing.tight,
                children: [
                  Expanded(
                    child: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: item.read
                            ? colors.itemSecondary
                            : colors.itemPrimary,
                        fontWeight: item.read ? null : FontWeight.w600,
                      ),
                    ),
                  ),
                  if (!item.read)
                    CuBadge(label: AppLocalizations.of(context).notifyUnreadBadge, tone: CuBadgeTone.accent),
                ],
              ),
              Text(
                item.body,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.itemSecondary,
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: busy
                    ? Row(
                        key: const ValueKey('notify_busy'),
                        spacing: AppSpacing.tight,
                        children: [
                          DotMatrixLoading(size: 14),
                          Flexible(
                            child: Text(
                              AppLocalizations.of(context).notifyProcessing,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.itemHint,
                              ),
                            ),
                          ),
                        ],
                      )
                    : KeyedSubtree(
                        key: const ValueKey('notify_actions'),
                        child: _buildActions(context, item),
                      ),
              ),
            ],
          ),
        ),
        Text(
          item.time.toTimeString(),
          style: theme.textTheme.labelSmall?.copyWith(color: colors.itemHint),
        ),
      ],
    );
  }

  /// 就地处理：好友请求能同意 / 拒绝，联机邀请能直接接受
  Widget _buildActions(BuildContext context, MdtbbsNoticeItem item) {
    final target = item.id.split(':');
    if (target.length != 2) return const SizedBox.shrink();
    final kind = target.first;
    final targetId = target.last;
    final actions = <Widget>[];
    if (kind == 'friend') {
      actions.add(
        CuButton(
          label: AppLocalizations.of(context).commonAccept,
          icon: CuIcons.check,
          kind: CuButtonKind.plain,
          onTap: () => unawaited(_acceptFriend(targetId)),
        ),
      );
      actions.add(
        CuButton(
          label: AppLocalizations.of(context).commonDecline,
          icon: CuIcons.close,
          kind: CuButtonKind.quiet,
          danger: true,
          onTap: () => unawaited(_rejectFriend(targetId)),
        ),
      );
    } else if (kind == 'invite') {
      actions.add(
        CuButton(
          label: AppLocalizations.of(context).notifyAcceptInvite,
          icon: CuIcons.login,
          kind: CuButtonKind.plain,
          onTap: () => unawaited(_acceptInvite(targetId)),
        ),
      );
      actions.add(
        CuButton(
          label: AppLocalizations.of(context).commonIgnore,
          icon: CuIcons.eyeOff,
          kind: CuButtonKind.quiet,
          onTap: () => unawaited(_ignoreInvite(targetId)),
        ),
      );
    }
    if (actions.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: AppSpacing.tight,
      runSpacing: AppSpacing.tight,
      children: actions,
    );
  }

  Future<void> _acceptFriend(String requestId) async {
    await _run(requestId, 'friend:$requestId', () async {
      final token = await AccountManager.instance.ensureAccessToken();
      if (token == null) throw _NoticeActionError(AppL10n.current.notifyNotLoggedIn);
      await MdtbbsFriendsApi.acceptRequest(
        accessToken: token,
        requestId: requestId,
      );
      return AppL10n.current.notifyFriendAccepted;
    });
  }

  Future<void> _rejectFriend(String requestId) async {
    await _run(requestId, 'friend:$requestId', () async {
      final token = await AccountManager.instance.ensureAccessToken();
      if (token == null) throw _NoticeActionError(AppL10n.current.notifyNotLoggedIn);
      await MdtbbsFriendsApi.rejectRequest(
        accessToken: token,
        requestId: requestId,
      );
      return AppL10n.current.notifyFriendDeclined;
    });
  }

  Future<void> _acceptInvite(String inviteId) async {
    await _run(inviteId, 'invite:$inviteId', () async {
      final joined = await MdtbbsMultiplayerService.instance.acceptInvite(
        inviteId,
      );
      if (!joined) {
        // 失败原因由联机服务弹过提示了，这里只把这条留在未读里
        throw _NoticeActionError(AppL10n.current.notifyJoinFailed);
      }
      // 进房了就跳到联机页，顺手把抽屉收起来（通知是抽屉里的一页）
      AppNavigation.goTo(onlinePageRouteKey);
      return AppL10n.current.notifyJoinedRoom;
    });
  }

  Future<void> _ignoreInvite(String inviteId) async {
    await _run(inviteId, 'invite:$inviteId', () async {
      final declined = await MdtbbsMultiplayerService.instance.declineInvite(
        inviteId,
      );
      if (!declined) throw _NoticeActionError(AppL10n.current.notifyIgnoreFailed);
      return AppL10n.current.notifyIgnoredInvite;
    });
  }

  /// 统一的执行壳：转圈 → 调接口 → 打日志 / 提示 → 标记已读
  Future<void> _run(
    String targetId,
    String noticeId,
    Future<String> Function() action,
  ) async {
    if (_busyId != null) return;
    setState(() => _busyId = noticeId);
    try {
      final message = await action();
      if (mounted) {
        showToast(
          context: context,
          text: message,
          icon: CuIcons.check,
          tone: CuNoticeTone.success,
        );
      }
      addLog(.info, '通知处理：$message（$targetId）', tag: 'Notify');
      // 已经处理掉了，别再把这条留在列表里
      _notifications.removeNotice(noticeId);
    } on Object catch (error) {
      final text = removeNewlines('$error');
      showFeedbackNotice(
        context: mounted ? context : null,
        title: AppL10n.current.notifyActionFailedTitle,
        content: text,
        tone: CuNoticeTone.danger,
      );
      addLog(.warning, '通知处理失败：$text', tag: 'Notify');
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }
}

class _NoticeActionError implements Exception {
  const _NoticeActionError(this.message);

  final String message;

  @override
  String toString() => message;
}
