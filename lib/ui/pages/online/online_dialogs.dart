part of 'online_page.dart';

/// 邀请好友：从好友列表里点，或者手填用户 ID 兜底
Future<void> _showInviteFriendDialog(
  BuildContext context, {
  required String? roomCode,
  required Future<void> Function(int userId) onInvite,
  VoidCallback? onCopyCode,
}) async {
  final state = _InviteFriendState(onInvite: onInvite);
  unawaited(MdtbbsFriendsService.instance.load());
  try {
    await CuDialog.showPanel<void>(
      context,
      title: AppL10n.current.onlineInviteDialogTitle,
      icon: CuIcons.personAdd,
      maxWidth: 440,
      builder: (dialogContext) =>
          _InviteFriendBody(dialogContext: dialogContext, state: state),
      footerBuilder: (dialogContext) => _InviteFriendFooter(
        dialogContext: dialogContext,
        state: state,
        onCopyCode: onCopyCode,
      ),
    );
  } finally {
    state.dispose();
  }
}

class _InviteFriendState extends ChangeNotifier {
  _InviteFriendState({required this.onInvite});

  final Future<void> Function(int userId) onInvite;
  String input = '';
  bool busy = false;
  int? busyUserId;
  String? error;
  bool _disposed = false;

  void updateInput(String value) {
    input = value;
    if (error != null) {
      error = null;
      notifyListeners();
    }
  }

  Future<void> send(BuildContext dialogContext, int userId) async {
    if (busy) return;
    busy = true;
    busyUserId = userId;
    error = null;
    notifyListeners();
    try {
      await onInvite(userId);
      if (!_disposed && dialogContext.mounted) {
        Navigator.of(dialogContext).pop();
      }
    } on Object catch (err) {
      if (!_disposed) {
        error = '$err';
        notifyListeners();
      }
    } finally {
      if (!_disposed) {
        busy = false;
        busyUserId = null;
        notifyListeners();
      }
    }
  }

  Future<void> sendTyped(BuildContext dialogContext) async {
    final userId = int.tryParse(input.trim());
    if (userId == null || userId <= 0) {
      error = AppL10n.current.onlineInviteIdErr;
      notifyListeners();
      return;
    }
    await send(dialogContext, userId);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class _InviteFriendBody extends StatefulWidget {
  const _InviteFriendBody({required this.dialogContext, required this.state});

  final BuildContext dialogContext;
  final _InviteFriendState state;

  @override
  State<_InviteFriendBody> createState() => _InviteFriendBodyState();
}

class _InviteFriendBodyState extends State<_InviteFriendBody> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.state.input,
  );

  MdtbbsFriendsService get _friends => MdtbbsFriendsService.instance;
  MdtbbsMultiplayerService get _mp => MdtbbsMultiplayerService.instance;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => widget.state.updateInput(_controller.text));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    return AnimatedBuilder(
      animation: Listenable.merge([widget.state, _friends.state, _mp.state]),
      builder: (context, _) {
        final friends = _friends.state.value;
        final mpState = _mp.state.value;
        return Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.related,
            children: [
              Text(
                friends.friends.isEmpty
                    ? AppLocalizations.of(context).onlineInviteNoFriendsHint
                    : AppLocalizations.of(context).onlineInviteFriendsHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.itemHint,
                ),
              ),
              for (final entry in friends.sortedFriends)
                _buildFriendTile(entry, mpState),
              CuTextField(
                controller: _controller,
                label: AppLocalizations.of(context).onlineInviteUserIdLabel,
                error: widget.state.error,
                enabled: !widget.state.busy,
                onSubmitted: (_) =>
                    unawaited(widget.state.sendTyped(widget.dialogContext)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFriendTile(MdtbbsFriendEntry entry, MultiplayerState mpState) {
    final theme = Theme.of(context);
    final userId = entry.user.userId;
    final inRoom = mpState.peers.any((peer) => peer.userId == '$userId');
    final invited = mpState.sentInvites.any(
      (invite) => invite.targetUserId == '$userId',
    );
    final busy = widget.state.busyUserId == userId;
    final label = inRoom
        ? AppLocalizations.of(context).friendsInRoom
        : invited
        ? AppLocalizations.of(context).friendsInvited
        : busy
        ? AppLocalizations.of(context).onlineInviting
        : AppLocalizations.of(context).friendsInvite;
    return Row(
      spacing: AppSpacing.related,
      children: [
        UserAvatar(url: entry.user.avatarUrl, size: 24),
        CuStatusDot(
          tone: entry.isOnline ? CuStatusTone.online : CuStatusTone.offline,
          size: 8,
        ),
        Expanded(
          child: Text(
            entry.user.username.isEmpty ? AppLocalizations.of(context).friendsUserFallback('$userId') : entry.user.username,
            style: theme.textTheme.bodyMedium,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        CuButton(
          label: label,
          icon: Icons.send,
          kind: CuButtonKind.plain,
          size: CuButtonSize.compact,
          enabled: !(widget.state.busy || invited || inRoom),
          onTap: () =>
              unawaited(widget.state.send(widget.dialogContext, userId)),
        ),
      ],
    );
  }
}

class _InviteFriendFooter extends StatelessWidget {
  const _InviteFriendFooter({
    required this.dialogContext,
    required this.state,
    this.onCopyCode,
  });

  final BuildContext dialogContext;
  final _InviteFriendState state;
  final VoidCallback? onCopyCode;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.related,
            runSpacing: AppSpacing.related,
            children: [
              CuButton(
                label: AppLocalizations.of(context).onlineCopyRoomCode,
                icon: CuIcons.copy,
                kind: CuButtonKind.plain,
                enabled: onCopyCode != null,
                onTap: () {
                  onCopyCode!();
                  Navigator.of(dialogContext).pop();
                },
              ),
              CuButton(
                label: AppLocalizations.of(context).commonCancel,
                icon: CuIcons.close,
                kind: CuButtonKind.plain,
                enabled: !state.busy,
                onTap: () => Navigator.of(dialogContext).pop(),
              ),
              CuButton(
                label: state.busy ? AppLocalizations.of(context).onlineSendingInvite : AppLocalizations.of(context).onlineSendInvite,
                icon: CuIcons.personAdd,
                kind: CuButtonKind.solid,
                enabled: !state.busy,
                onTap: () => unawaited(state.sendTyped(dialogContext)),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// LanLink 加入：填 `MDT-XXXXXX`，解析房间后起本机桥
Future<LanLinkRoom?> _showLanLinkJoinDialog(BuildContext context) async {
  final state = _LanLinkJoinState();
  try {
    return await CuDialog.showPanel<LanLinkRoom>(
      context,
      title: AppL10n.current.onlineLanLinkJoin,
      icon: Icons.cable_rounded,
      message: AppL10n.current.onlineLanLinkDialogMsg,
      maxWidth: 420,
      builder: (dialogContext) =>
          _LanLinkJoinBody(dialogContext: dialogContext, state: state),
      footerBuilder: (dialogContext) =>
          _LanLinkJoinFooter(dialogContext: dialogContext, state: state),
    );
  } finally {
    state.dispose();
  }
}

class _LanLinkJoinState extends ChangeNotifier {
  String input = '';
  bool busy = false;
  String? error;
  bool _disposed = false;

  void updateInput(String value) {
    input = value;
    if (error != null) {
      error = null;
      notifyListeners();
    }
  }

  Future<void> join(BuildContext dialogContext) async {
    final code = LanLinkRoomCode.tryParse(input);
    if (code == null) {
      error = AppL10n.current.onlineLanLinkCodeFormatErr;
      notifyListeners();
      return;
    }
    busy = true;
    error = null;
    notifyListeners();
    try {
      final room = await LanLinkService.instance.resolve(code);
      if (room == null) {
        if (!_disposed) {
          error = AppL10n.current.onlineLanLinkNotFoundErr;
          notifyListeners();
        }
        return;
      }
      await LanLinkService.instance.join(room);
      if (!_disposed && dialogContext.mounted) {
        Navigator.of(dialogContext).pop(room);
      }
    } on LanLinkException catch (err) {
      if (_disposed) return;
      error = err.message.isEmpty
          ? (err.code.isEmpty ? AppL10n.current.onlineJoinFailedGeneric : AppL10n.current.onlineJoinFailedCode(err.code))
          : err.message;
      notifyListeners();
    } on Object catch (err) {
      if (_disposed) return;
      error = AppL10n.current.onlineJoinFailedErr('$err');
      notifyListeners();
    } finally {
      if (!_disposed) {
        busy = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class _LanLinkJoinBody extends StatefulWidget {
  const _LanLinkJoinBody({required this.dialogContext, required this.state});

  final BuildContext dialogContext;
  final _LanLinkJoinState state;

  @override
  State<_LanLinkJoinBody> createState() => _LanLinkJoinBodyState();
}

class _LanLinkJoinBodyState extends State<_LanLinkJoinBody> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.state.input,
  );

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => widget.state.updateInput(_controller.text));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        return Material(
          type: MaterialType.transparency,
          child: CuTextField(
            controller: _controller,
            label: AppLocalizations.of(context).onlineLanLinkCodeLabel,
            error: widget.state.error,
            enabled: !widget.state.busy,
            autofocus: true,
            onSubmitted: (_) =>
                unawaited(widget.state.join(widget.dialogContext)),
          ),
        );
      },
    );
  }
}

class _LanLinkJoinFooter extends StatelessWidget {
  const _LanLinkJoinFooter({required this.dialogContext, required this.state});

  final BuildContext dialogContext;
  final _LanLinkJoinState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.related,
            runSpacing: AppSpacing.related,
            children: [
              CuButton(
                label: AppLocalizations.of(context).commonCancel,
                icon: CuIcons.close,
                kind: CuButtonKind.plain,
                enabled: !state.busy,
                onTap: () => Navigator.of(dialogContext).pop(),
              ),
              CuButton(
                label: state.busy ? AppLocalizations.of(context).onlineJoiningRoom : AppLocalizations.of(context).onlineTabJoin,
                icon: CuIcons.login,
                kind: CuButtonKind.solid,
                enabled: !state.busy,
                onTap: () => unawaited(state.join(dialogContext)),
              ),
            ],
          ),
        );
      },
    );
  }
}
