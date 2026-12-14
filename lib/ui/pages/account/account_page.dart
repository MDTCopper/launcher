import 'dart:async';

import 'package:copper_launcher/core/app_config.dart';
import 'package:copper_launcher/data/mindustry/player_colors.dart';
import 'package:copper_launcher/domain/account/account_manager.dart';
import 'package:copper_launcher/ui/components/avatar/user_avatar.dart';
import 'package:copper_launcher/ui/components/core/cu_badges.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_content_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_frosted_panel.dart';
import 'package:copper_launcher/ui/components/core/cu_notice.dart';
import 'package:copper_launcher/ui/components/core/cu_pressable.dart';
import 'package:copper_launcher/ui/components/core/cu_setting_row.dart';
import 'package:copper_launcher/ui/components/core/cu_switch.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/input/color_picker.dart';
import 'package:copper_launcher/ui/components/overlay_layer/cu_dialog.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/shell/bottom_nav_insets.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:copper_launcher/ui/util/notification.dart';
import 'package:copper_launcher/ui/util/toast.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:copper_launcher/util/launcher_tray.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';

const accountPageRouteKey = '/account';

/// 账户抽屉的「账户」页签：我是谁 + 我现在该做什么
///
/// 只留三块：身份卡（头像 / 昵称 / 登录态 / 一个主行动）、游戏内身份、
/// 社区账号；好友 / 云存档 / 通知在抽屉顶部各自是独立页签，不在这里重复
class AccountPage extends StatefulWidget {
  const AccountPage({super.key, this.embeddedInDrawer = false});

  /// 是否内嵌在左抽屉中：内嵌时不自带滚动容器与大外边距，由抽屉统一滚动
  final bool embeddedInDrawer;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final _nameController = TextEditingController();
  final _nameFocusNode = FocusNode();
  String? _nameError;
  bool _nameEdited = false;

  int _color = defaultPlayerColor;
  bool _override = true;
  bool _busy = false;

  /// 本次登录生成的授权链接：**不自动写剪贴板**，只在用户点「复制」时复制
  String? _authorizeUrl;

  AccountManager get _accounts => AccountManager.instance;
  AccountSnapshot get _account => _accounts.snapshot.value;
  bool get _loggedIn => _account.loggedIn;

  String? get _bbsDefaultName {
    if (!_loggedIn) return null;
    final name = _account.username?.trim();
    if (name == null || name.isEmpty) return null;
    return name;
  }

  bool get _hasCustomGameName {
    final saved = config.setting.currentGameUser?.name.trim();
    return saved != null && saved.isNotEmpty;
  }

  @override
  void initState() {
    super.initState();
    _loadIdentity();
    _accounts.snapshot.addListener(_onAccountSnapshotChanged);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(_ensureAccountLoaded()),
    );
  }

  @override
  void dispose() {
    _accounts.snapshot.removeListener(_onAccountSnapshotChanged);
    _nameController.dispose();
    _nameFocusNode.dispose();
    super.dispose();
  }

  void _onAccountSnapshotChanged() {
    if (!mounted) return;
    if (!_nameEdited &&
        !_hasCustomGameName &&
        _nameController.text.trim().isEmpty &&
        _bbsDefaultName != null) {
      _nameController.text = _bbsDefaultName!;
    }
  }

  // ── 游戏内身份 ──

  void _loadIdentity() {
    final user = config.setting.currentGameUser;
    final savedName = user?.name.trim() ?? '';
    _nameController.text =
        savedName.isNotEmpty ? user!.name : (_bbsDefaultName ?? '');
    _color = resolvePlayerColor(user?.color ?? 0);
    _override =
        config.setting.getCustomSetting('game_user_override', true) == true;
  }

  void _saveIdentity() {
    final rawName = _nameController.text.trim();
    final fallbackName = _bbsDefaultName;
    final name = rawName.isNotEmpty ? rawName : (fallbackName ?? '');
    if (name.isEmpty) {
      setState(() => _nameError = '游戏内名称不能为空');
      _nameFocusNode.requestFocus();
      return;
    }
    if (rawName.isEmpty && fallbackName != null) {
      _nameController.text = fallbackName;
      _nameEdited = false;
    }
    if (_nameError != null) {
      setState(() => _nameError = null);
    }

    // 全局一份身份：没有就建一条并选中
    var user = config.setting.currentGameUser;
    if (user == null) {
      user = GameUser(
        id: 'account_${DateTime.now().microsecondsSinceEpoch}',
        name: name,
        uuid: '',
        color: _color,
      );
      config.setting.gameUsers.add(user);
    }
    user.name = name;
    user.color = _color;
    config.setting.selectGameUser(user);
    config.save();

    addLog(
      .info,
      '游戏内身份：$name（颜色 ${_color.toRadixString(16)}）',
      tag: 'Account',
    );
    showToast(
      context: context,
      text: '已保存游戏内身份：$name',
      icon: CuIcons.check,
      tone: CuNoticeTone.success,
    );
    if (mounted) setState(() {});
  }

  void _setOverride(bool value) {
    config.setting.customSetting['game_user_override'] = value;
    config.save();
    setState(() => _override = value);
  }

  /// 名字颜色：预设色 + 自定义取色，都在一个弹窗里
  Future<void> _pickColor() async {
    final current = resolvePlayerColor(_color);
    final picked = await CuDialog.showPanel<int>(
      context,
      title: '名字颜色',
      icon: CuIcons.palette,
      maxWidth: 380,
      builder: (dialogContext) => Wrap(
        spacing: AppSpacing.related,
        runSpacing: AppSpacing.related,
        children: [
          for (final preset in playerColors)
            _ColorDot(
              color: arcToColor(preset),
              selected: preset == current,
              onTap: () => Navigator.pop(dialogContext, preset),
            ),
        ],
      ),
      footerBuilder: (dialogContext) => Align(
        alignment: Alignment.centerRight,
        child: Wrap(
          alignment: WrapAlignment.end,
          spacing: TemplateSpace.sm,
          runSpacing: TemplateSpace.sm,
          children: [
            CuButton(
              label: '自定义',
              icon: Icons.colorize,
              kind: CuButtonKind.plain,
              onTap: () async {
                final custom = await showColorPickerDialog(
                  context: dialogContext,
                  initialColor: arcToColor(current),
                );
                if (custom == null || !dialogContext.mounted) return;
                Navigator.pop(dialogContext, colorToArc(custom));
              },
            ),
            CuButton(
              label: '游戏默认',
              icon: Icons.restart_alt,
              kind: CuButtonKind.plain,
              onTap: () => Navigator.pop(dialogContext, defaultPlayerColor),
            ),
            CuButton(
              label: '取消',
              icon: CuIcons.close,
              kind: CuButtonKind.plain,
              onTap: () => Navigator.pop(dialogContext),
            ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _color = picked);
  }

  // ── 社区账号 ──

  /// 进抽屉时补一次账号态：冷启动直接开抽屉时盘上账号还没读
  Future<void> _ensureAccountLoaded() async {
    try {
      await _accounts.ensureRestored();
    } on Object catch (error) {
      addLog(
        .warning,
        '账户页恢复账号态失败：${removeNewlines('$error')}',
        tag: 'Account',
      );
    }
    if (!mounted || !_loggedIn) return;
    final username = _account.username;
    if (username != null && username.isNotEmpty) return;
    try {
      await _accounts.loadAccount();
    } on Object catch (error) {
      addLog(.debug, '账户页读资料失败：${removeNewlines('$error')}', tag: 'Account');
    }
  }

  /// 登录在系统浏览器里完成，回来时把启动器拉回前台
  Future<void> _login() async {
    setState(() {
      _busy = true;
      // 新的一次登录换新的 PKCE 值，上一条链接已经作废
      _authorizeUrl = null;
    });
    try {
      await _accounts.login(
        onAuthorizeUrl: (url) {
          if (!mounted) return;
          setState(() => _authorizeUrl = url);
        },
      );
      if (!mounted) return;
      setState(() => _authorizeUrl = null);
      await LauncherTray.instance.showMainWindow();
      if (!mounted) return;
      showToast(
        context: context,
        text: '已登录 BBS',
        icon: CuIcons.check,
        tone: CuNoticeTone.success,
      );
    } catch (error) {
      if (!mounted) return;
      addLog(.warning, 'BBS 登录失败：${removeNewlines('$error')}', tag: 'Account');
      showFeedbackNotice(
        context: context,
        title: '登录没成功',
        content: removeNewlines('$error'),
        tone: CuNoticeTone.danger,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 浏览器没弹出来时的退路：登录地址不自动写剪贴板，用户点了才复制
  Future<void> _copyAuthorizeUrl() async {
    final url = _authorizeUrl;
    if (url == null) return;
    addLog(.info, '复制授权链接', tag: 'Account');
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    showToast(
      context: context,
      text: '已复制登录链接',
      icon: CuIcons.link,
      tone: CuNoticeTone.success,
    );
  }

  Future<void> _refreshProfile() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _accounts.loadAccount(force: true);
    } on Object catch (error) {
      addLog(.debug, '账户页刷新资料失败：${removeNewlines('$error')}', tag: 'Account');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 退出登录：二次确认后清掉账号态
  Future<void> _confirmLogout() async {
    if (!_loggedIn || _busy) return;
    final confirmed = await CuDialog.show(
      context,
      kind: CuDialogKind.warning,
      title: '退出 BBS 账号？',
      message: '会撤销这个启动器的登录凭证并清掉本地账号信息；云端存档不受影响',
      actions: const [
        CuDialogAction(label: '取消'),
        CuDialogAction(label: '退出登录', style: CuDialogActionStyle.danger),
      ],
    );
    if (!confirmed || !mounted) return;
    unawaited(_logout());
  }

  Future<void> _logout() async {
    setState(() => _busy = true);
    try {
      await _accounts.logout();
    } on Object catch (error) {
      addLog(.warning, '退出登录失败：${removeNewlines('$error')}', tag: 'Account');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ── 构建 ──

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _accounts.snapshot,
      builder: (context, _) {
        final content = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.group,
          children: [
            _buildIdentityCard(),
            _buildGameIdentityCard(),
            _buildAccountCard(),
            // 独立页（非抽屉内嵌）在竖屏滚到底时给底部浮岛让位
            if (!widget.embeddedInDrawer) const ShellBottomNavSpacer(),
          ],
        );
        if (widget.embeddedInDrawer) {
          return content;
        }
        return CuSingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.block),
            child: content,
          ),
        );
      },
    );
  }

  /// 身份卡：头像 / 昵称 / 登录态 / 一个主行动，别的都不放
  Widget _buildIdentityCard() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final account = _account;
    final gameUser = config.setting.currentGameUser;
    final nickname = _loggedIn
        ? (account.username?.trim().isNotEmpty == true
              ? account.username!
              : '社区账号')
        : (gameUser?.name.trim().isNotEmpty == true ? gameUser!.name : '未登录');
    final stateTone = !_accounts.isConfigured
        ? CuBadgeTone.neutral
        : _loggedIn
        ? CuBadgeTone.success
        : CuBadgeTone.neutral;

    final action = !_accounts.isConfigured
        ? null
        : _loggedIn
        ? CuButton(
            key: const ValueKey('account-identity-logout'),
            label: '退出登录',
            icon: CuIcons.logout,
            kind: CuButtonKind.quiet,
            danger: true,
            enabled: !_busy,
            onTap: _confirmLogout,
          )
        : CuButton(
            key: const ValueKey('account-identity-login'),
            label: _busy ? '登录中…' : '登录 BBS',
            icon: CuIcons.login,
            enabled: !_busy,
            onTap: () => unawaited(_login()),
          );

    return CuFrostedPanel(
      key: const ValueKey('account-identity-card'),
      style: CuFrostedStyle.subtle,
      borderRadius: AppRadius.panelShape,
      padding: EdgeInsets.all(
        widget.embeddedInDrawer ? AppSpacing.group : AppSpacing.section,
      ),
      child: Row(
        spacing: AppSpacing.group,
        children: [
          UserAvatar(
            url: account.avatarUrl,
            size: 40,
            fallbackIcon: CuIcons.accountCircle,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.inline,
              children: [
                Text(
                  nickname,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(
                    color: colors.itemPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                CuBadge(
                  label: !_accounts.isConfigured
                      ? '社区功能未配置'
                      : _loggedIn
                      ? '已登录'
                      : '未登录',
                  tone: stateTone,
                ),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }

  /// 游戏内身份：名称 / 颜色 / 启动前覆写，保存放卡标题行
  Widget _buildGameIdentityCard() {
    final bbsName = _bbsDefaultName;
    final hasCustom = _hasCustomGameName;
    final subtitle = !_override
        ? '不覆写：按游戏内设置'
        : (!hasCustom && bbsName != null)
        ? '启动前覆写 settings.bin（默认使用 BBS 用户名）'
        : '启动前覆写 settings.bin';
    return CuContentPanel(
      key: const ValueKey('account-game-identity'),
      title: '游戏内身份',
      subtitle: subtitle,
      trailing: CuButton(
        key: const ValueKey('account-identity-save'),
        label: '保存',
        icon: Icons.save_outlined,
        kind: CuButtonKind.quiet,
        onTap: _saveIdentity,
      ),
      divider: false,
      flush: true,
      margin: EdgeInsets.zero,
      children: [
        _buildSettingRow(
          '游戏内名称',
          CuTextField(
            controller: _nameController,
            focusNode: _nameFocusNode,
            hint: bbsName != null ? '默认使用 BBS 用户名（$bbsName）' : '游戏内名称',
            error: _nameError,
            onChanged: (_) {
              _nameEdited = true;
              if (_nameError != null) {
                setState(() => _nameError = null);
              }
            },
          ),
        ),
        _buildSettingRow('名字颜色', _buildColorControl()),
        _buildSettingRow(
          '启动前覆写',
          Align(
            alignment: Alignment.centerRight,
            child: CuSwitch(value: _override, onChanged: _setOverride),
          ),
        ),
      ],
    );
  }

  /// 社区账号：只放登录态相关的一两行，好友 / 云存档 / 通知在顶部页签
  Widget _buildAccountCard() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final account = _account;
    final configured = _accounts.isConfigured;
    final children = <Widget>[];

    if (!configured) {
      children.add(_buildHintRow('这个构建没配 BBS client_id，社区功能不可用'));
    } else if (!_loggedIn) {
      children.add(
        _buildSettingRow(
          '登录方式',
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '系统浏览器授权',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
            ),
          ),
        ),
      );
      if (_authorizeUrl != null) {
        children.add(
          _buildSettingRow(
            '登录链接',
            Align(
              alignment: Alignment.centerRight,
              child: CuButton(
                key: const ValueKey('account-copy-authorize-url'),
                label: '复制',
                icon: CuIcons.copy,
                kind: CuButtonKind.quiet,
                onTap: _copyAuthorizeUrl,
              ),
            ),
          ),
        );
      }
    } else {
      children.add(
        _buildSettingRow(
          '手机号',
          Align(
            alignment: Alignment.centerRight,
            child: CuBadge(
              label: account.phoneVerified ? '已验证' : '未验证',
              tone: account.phoneVerified
                  ? CuBadgeTone.success
                  : CuBadgeTone.warning,
            ),
          ),
        ),
      );
      children.add(
        _buildSettingRow(
          '账号资料',
          Align(
            alignment: Alignment.centerRight,
            child: CuButton(
              key: const ValueKey('account-refresh-profile'),
              label: '刷新',
              icon: CuIcons.refresh,
              kind: CuButtonKind.quiet,
              enabled: !_busy,
              onTap: () => unawaited(_refreshProfile()),
            ),
          ),
        ),
      );
      if (!account.phoneVerified) {
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.group,
              vertical: AppSpacing.related,
            ),
            child: const CuNotice(
              text: '手机号未验证时云端写操作会被拒，去 BBS 完成验证',
              tone: CuNoticeTone.warning,
            ),
          ),
        );
      }
    }

    return CuContentPanel(
      key: const ValueKey('account-community-card'),
      title: '社区账号',
      subtitle: configured
          ? (_loggedIn ? '云存档、联机与好友都用这个账号' : '登录后可同步云存档、联机与加好友')
          : null,
      divider: false,
      flush: true,
      margin: EdgeInsets.zero,
      children: children,
    );
  }

  /// 设置行：左标题 + 右控件，不写说明文字
  Widget _buildSettingRow(String title, Widget control) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.group,
        vertical: AppSpacing.related,
      ),
      child: CuSettingRow(
        title: title,
        titleWide: 88,
        controlMinWidth: 120,
        control: control,
      ),
    );
  }

  /// 卡内提示行：只保留一句必须说的话
  Widget _buildHintRow(String text) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.group,
        vertical: AppSpacing.related,
      ),
      child: Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
      ),
    );
  }

  /// 名字颜色行右侧：色点 + 十六进制值 + 选择入口
  Widget _buildColorControl() {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final color = arcToColor(_color);
    final hex = color
        .toARGB32()
        .toRadixString(16)
        .padLeft(8, '0')
        .substring(2)
        .toUpperCase();

    return Row(
      spacing: AppSpacing.related,
      children: [
        Container(
          width: AppIconSize.item,
          height: AppIconSize.item,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: colors.border,
              width: AppBorderWidth.hairline,
            ),
          ),
        ),
        Expanded(
          child: Text(
            '#$hex',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelMedium?.copyWith(color: colors.itemSecondary),
          ),
        ),
        CuButton(
          key: const ValueKey('account-pick-color'),
          label: '选择',
          icon: CuIcons.palette,
          kind: CuButtonKind.quiet,
          onTap: _pickColor,
        ),
      ],
    );
  }
}

/// 色点：选中态靠外环标出，不写死黑白对比色
class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.color, this.selected = false, this.onTap});

  final Color color;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return CuPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      padding: const EdgeInsets.all(AppSpacing.inline),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? colors.itemPrimary : colors.border,
            width: selected ? AppBorderWidth.emphasis : AppBorderWidth.hairline,
          ),
        ),
      ),
    );
  }
}
