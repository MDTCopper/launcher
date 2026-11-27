import 'dart:async';
import 'dart:math' as math;

import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/popup_overlay.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 对话框种类
///
/// [warning] 危险确认：主按钮走危险色，点遮罩默认不关闭
/// [confirm] 普通确认：主按钮走强调色
/// [content] 自由内容：标题 + 任意 body + 底部动作
/// [customBackground] 自定义背景卡片：底图 / 任意背景 widget 垫在卡片里
enum CuDialogKind { warning, confirm, content, customBackground }

/// 动作按钮的语义
///
/// [secondary] 次要动作，排在左侧，点击后对话框返回 false
/// [primary] 主行动，强调色实心，排在右侧，点击后返回 true
/// [danger] 危险主动作，危险色实心，排在右侧，点击后返回 true
enum CuDialogActionStyle { secondary, primary, danger }

/// 对话框底部动作按钮的描述
class CuDialogAction {
  const CuDialogAction({
    required this.label,
    this.style = CuDialogActionStyle.secondary,
    this.icon,
    this.hint,
    this.onTap,
  });

  final String label;
  final CuDialogActionStyle style;
  final IconData? icon;

  /// 危险动作悬停确认气泡里的后果说明（只对 [CuDialogActionStyle.danger] 生效）
  ///
  /// 空时用通用的「确认后立即执行」
  final String? hint;

  /// 点击后执行；对话框已经先一步关闭，回调里可以安全地再开新弹层
  final VoidCallback? onTap;
}

/// 统一对话框模板：标题区 + 内容区 + 动作区
///
/// 用 [CuDialog.show] 弹出，不要直接塞进页面；卡片宽度自适应，桌面封顶
/// [defaultMaxWidth]，窄屏按屏幕内衬收满；颜色 / 圆角 / 描边 / 阴影全部走
/// [TemplateSkin] 令牌
///
/// 出入场：从下方划入（起始下移 [defaultEnterOffsetY] + 透明），入场
/// [enterDuration] / easeOutCubic，出场反向向下淡出 [exitDuration] / easeIn；
/// 遮罩随路由动画淡入
///
/// 键盘：Esc 关闭（可配）、Tab 在对话框内循环、焦点初始落在主动作（危险种类
/// 落在取消）；**不接受 Enter 快捷提交**（Enter 不触发动作，空格仍可激活焦点按钮）
///
/// 危险动作悬停 [hoverConfirmDelay] 后浮出气泡：一句后果说明 + 「确认xx」按钮，
/// 点气泡里的按钮才执行；移开 / 点空白只收起气泡，不执行
class CuDialog extends StatefulWidget {
  const CuDialog({
    super.key,
    required this.kind,
    required this.title,
    this.icon,
    this.message,
    this.content,
    this.actions,
    this.background,
    this.backgroundScrim = true,
    this.maxWidth = defaultMaxWidth,
    this.contentMaxHeight,
    this.showCloseButton = true,
    this.closeOnEsc = true,
  });

  /// 卡片最大宽度；窄屏会被屏幕内衬收窄
  static const double defaultMaxWidth = 420;

  /// 入场 / 出场时长
  static const Duration enterDuration = Duration(milliseconds: 240);
  static const Duration exitDuration = Duration(milliseconds: 140);

  /// 入场 / 出场曲线
  static const Curve enterCurve = Curves.easeOutCubic;
  static const Curve exitCurve = Curves.easeIn;

  /// 入场从下方划入的起始位移：候选 16 / 24 / 32，默认取中间值
  static const double defaultEnterOffsetY = 24;

  /// 入场位移候选（样张对比用，定稿后只留选中的那档）
  static const List<double> enterOffsetCandidates = [16, 24, 32];

  /// 危险动作悬停确认气泡：出现延迟与移出后的收起宽限
  static const Duration hoverConfirmDelay = Duration(milliseconds: 320);
  static const Duration hoverConfirmHideGrace = Duration(milliseconds: 180);

  /// 探针 / 样张用的结构 key
  static const Key cardKey = ValueKey('cuDialogCard');
  static const Key titleAreaKey = ValueKey('cuDialogTitleArea');
  static const Key contentAreaKey = ValueKey('cuDialogContentArea');
  static const Key actionsAreaKey = ValueKey('cuDialogActionsArea');
  static const Key backgroundKey = ValueKey('cuDialogBackground');

  final CuDialogKind kind;

  /// 标题文案；警告种类的标题与图标用危险色
  final String title;

  /// 标题图标；警告种类不传时用警告图标
  final IconData? icon;

  /// 正文说明，可空；和 [content] 一起放在可滚动的内容区
  final String? message;

  /// 任意 body；内容区只在内容超高时滚动
  final Widget? content;

  /// 底部动作，最多两个：次要动作在左，主 / 危险动作在右
  ///
  /// 为空时按种类给默认动作；非空时顺序会被重排成「次要 → 主要」
  final List<CuDialogAction>? actions;

  /// 自定义背景 widget（底层被卡片圆角裁住）；只有 [customBackground] 用
  final Widget? background;

  /// 自定义背景上是否垫一层皮肤面纱
  ///
  /// 开着才能保证正文对比度；背景本身已经按深 / 浅色设计过时可以关掉
  final bool backgroundScrim;

  final double maxWidth;

  /// 内容区最大高度；空 = 用卡片剩余高度
  final double? contentMaxHeight;

  final bool showCloseButton;

  /// Esc 是否关闭；关闭时按「取消」处理
  final bool closeOnEsc;

  /// 弹出对话框，返回 true = 点了主 / 危险动作
  ///
  /// [barrierDismissible] 为空时按种类取默认：危险种类不响应点遮罩；
  /// [enterOffsetY] 是入场起始下移像素，默认 [defaultEnterOffsetY]
  static Future<bool> show(
    BuildContext context, {
    required CuDialogKind kind,
    required String title,
    IconData? icon,
    String? message,
    Widget? content,
    List<CuDialogAction>? actions,
    Widget? background,
    bool backgroundScrim = true,
    bool? barrierDismissible,
    bool closeOnEsc = true,
    bool showCloseButton = true,
    double maxWidth = defaultMaxWidth,
    double? contentMaxHeight,
    double enterOffsetY = defaultEnterOffsetY,
    bool useRootNavigator = true,
    RouteSettings? routeSettings,
  }) async {
    assert(
      kind != CuDialogKind.customBackground || background != null,
      'customBackground 种类要传 background',
    );
    assert(
      actions == null || actions.isNotEmpty,
      'actions 为空时没有可键盘操作的动作；要单按钮就传一个',
    );
    final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
    final dismissible = barrierDismissible ?? kind != CuDialogKind.warning;
    final route = _CuDialogRoute(
      settings: routeSettings,
      barrierColor: cuSkinOf(context).barrier,
      barrierDismissible: dismissible,
      barrierLabel: dismissible
          ? MaterialLocalizations.of(context).modalBarrierDismissLabel
          : null,
      traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
      enterOffsetY: enterOffsetY,
      page: (routeContext) => CuDialog(
        kind: kind,
        title: title,
        icon: icon,
        message: message,
        content: content,
        actions: actions,
        background: background,
        backgroundScrim: backgroundScrim,
        maxWidth: maxWidth,
        contentMaxHeight: contentMaxHeight,
        showCloseButton: showCloseButton,
        closeOnEsc: closeOnEsc,
      ),
    );
    final result = await navigator.push<bool>(route);
    return result ?? false;
  }

  @override
  State<CuDialog> createState() => _CuDialogState();
}

class _CuDialogState extends State<CuDialog> {
  /// 按「次要 → 主要」排好的动作；键盘顺序与之一致
  late final List<CuDialogAction> _actions;

  /// 每个动作一个焦点节点：空格自己激活，Enter 被吞掉（不做快捷提交），
  /// Tab 只在这几个按钮间走
  late final List<FocusNode> _actionNodes;

  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _actions = _orderActions(widget.actions ?? _defaultActions(widget.kind));
    _actionNodes = [
      for (final action in _actions)
        FocusNode(
          debugLabel: action.style == CuDialogActionStyle.secondary
              ? 'cuDialogCancel'
              : 'cuDialogPrimary',
        ),
    ];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _initialFocusNode()?.requestFocus();
    });
  }

  @override
  void dispose() {
    for (final node in _actionNodes) {
      node.dispose();
    }
    super.dispose();
  }

  /// 默认动作：确认 / 警告给「取消 + 确定」，内容 / 自定义背景给单个「关闭」
  List<CuDialogAction> _defaultActions(CuDialogKind kind) {
    if (kind == CuDialogKind.content || kind == CuDialogKind.customBackground) {
      return const [CuDialogAction(label: '关闭')];
    }
    final primaryStyle = kind == CuDialogKind.warning
        ? CuDialogActionStyle.danger
        : CuDialogActionStyle.primary;
    return [
      const CuDialogAction(label: '取消'),
      CuDialogAction(label: '确定', style: primaryStyle),
    ];
  }

  /// 固定「次要在左、主要 / 危险在右」，同时兜住最多两个按钮
  List<CuDialogAction> _orderActions(List<CuDialogAction> actions) {
    assert(actions.length <= 2, '动作区最多两个按钮');
    final secondary = <CuDialogAction>[];
    final primary = <CuDialogAction>[];
    for (final action in actions) {
      if (action.style == CuDialogActionStyle.secondary) {
        secondary.add(action);
      } else {
        primary.add(action);
      }
    }
    assert(primary.length <= 1, '主 / 危险动作最多一个');
    return [...secondary, ...primary];
  }

  /// 初始焦点：危险种类落在取消，其余落在主动作
  FocusNode? _initialFocusNode() {
    if (_actionNodes.isEmpty) return null;
    if (widget.kind == CuDialogKind.warning) {
      final cancelIndex = _actions.indexWhere(
        (action) => action.style == CuDialogActionStyle.secondary,
      );
      return _actionNodes[cancelIndex < 0 ? 0 : cancelIndex];
    }
    return _actionNodes.last;
  }

  void _activate(CuDialogAction action) {
    if (_closing) return;
    _closing = true;
    final navigator = Navigator.of(context);
    final confirmed = action.style != CuDialogActionStyle.secondary;
    // 先关再跑回调：回调里推新弹层不会被这次 pop 一并带走
    navigator.pop(confirmed);
    action.onTap?.call();
  }

  void _dismiss() {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).pop(false);
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.escape && widget.closeOnEsc) {
      _dismiss();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    // 对话框挂在路由 Overlay 上，没有页面里的 Material 祖先；补一份主题正文样式，
    // 否则标题 / 正文会落回平台默认字体，换语言时字族与页面不一致
    return Semantics(
      namesRoute: true,
      label: widget.title,
      child: DefaultTextStyle.merge(
        style: Theme.of(context).textTheme.bodyMedium,
        child: Focus(
          canRequestFocus: false,
          onKeyEvent: _handleKey,
          child: _buildCard(skin),
        ),
      ),
    );
  }

  Widget _buildCard(TemplateSkin skin) {
    final radius = BorderRadius.circular(TemplateRadius.card);
    final background = widget.background;
    return ConstrainedBox(
      key: CuDialog.cardKey,
      constraints: BoxConstraints(maxWidth: widget.maxWidth),
      child: SizedBox(
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: background == null ? skin.surface : Colors.transparent,
            borderRadius: radius,
            border: Border.all(color: skin.border),
            boxShadow: [
              BoxShadow(
                color: skin.shadow,
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Stack(
              children: [
                if (background != null)
                  Positioned.fill(
                    child: KeyedSubtree(
                      key: CuDialog.backgroundKey,
                      child: background,
                    ),
                  ),
                if (background != null && widget.backgroundScrim)
                  Positioned.fill(
                    child: ColoredBox(
                      color: skin.surface.withAlpha((0.72 * 255).round()),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(TemplateSpace.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: TemplateSpace.md,
                    children: [
                      _buildTitleArea(skin),
                      _buildContentArea(skin),
                      _buildActionsArea(skin),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTitleArea(TemplateSkin skin) {
    final warning = widget.kind == CuDialogKind.warning;
    final icon = widget.icon ?? (warning ? Icons.warning_amber_rounded : null);
    final titleColor = warning ? skin.dangerText : skin.textPrimary;
    return Row(
      key: CuDialog.titleAreaKey,
      spacing: TemplateSpace.md,
      children: [
        if (icon != null)
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: warning
                  ? skin.danger.withAlpha((0.14 * 255).round())
                  : skin.accentTint,
              borderRadius: BorderRadius.circular(TemplateRadius.control),
            ),
            child: Icon(
              icon,
              size: 20,
              color: warning ? skin.dangerText : skin.onAccentTint,
            ),
          ),
        Expanded(
          child: Text(
            widget.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TemplateType.section.copyWith(color: titleColor),
          ),
        ),
        if (widget.showCloseButton)
          // X 不占键盘 Tab 位：键盘关闭走 Esc / 取消，避免"焦点停在看不见的 X 上"
          ExcludeFocus(
            child: CuIconButton(
              icon: Icons.close_rounded,
              size: 28,
              iconSize: 16,
              hint: '关闭',
              onTap: _dismiss,
            ),
          ),
      ],
    );
  }

  Widget _buildContentArea(TemplateSkin skin) {
    final message = widget.message;
    final content = widget.content;
    return Flexible(
      key: CuDialog.contentAreaKey,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: widget.contentMaxHeight ?? double.infinity,
        ),
        child: CuSingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TemplateSpace.sm,
            children: [
              if (message != null)
                Text(
                  message,
                  style: TemplateType.item.copyWith(
                    color: skin.textSecondary,
                    height: 20 / 14,
                  ),
                ),
              ?content,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionsArea(TemplateSkin skin) {
    return Wrap(
      key: CuDialog.actionsAreaKey,
      alignment: WrapAlignment.end,
      spacing: TemplateSpace.sm,
      runSpacing: TemplateSpace.sm,
      children: [
        for (var index = 0; index < _actions.length; index++)
          _DialogActionButton(
            skin: skin,
            action: _actions[index],
            focusNode: _actionNodes[index],
            onActivate: () => _activate(_actions[index]),
          ),
      ],
    );
  }
}

/// 动作按钮：外层 Focus 负责键盘与初始焦点，内层复用 [CuButton] 的视觉
///
/// 内部 InkWell 不再单独进 Tab 序（[Focus.descendantsAreFocusable] 关掉），
/// 键盘焦点画一圈令牌描边；鼠标点击仍走按钮自身的水波与悬停
class _DialogActionButton extends StatefulWidget {
  const _DialogActionButton({
    required this.skin,
    required this.action,
    required this.focusNode,
    required this.onActivate,
  });

  final TemplateSkin skin;
  final CuDialogAction action;
  final FocusNode focusNode;
  final VoidCallback onActivate;

  @override
  State<_DialogActionButton> createState() => _DialogActionButtonState();
}

class _DialogActionButtonState extends State<_DialogActionButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final skin = widget.skin;
    final action = widget.action;
    final danger = action.style == CuDialogActionStyle.danger;
    final solid = action.style != CuDialogActionStyle.secondary;
    final icon =
        action.icon ??
        switch (action.style) {
          CuDialogActionStyle.secondary => Icons.close_rounded,
          CuDialogActionStyle.primary => Icons.check_rounded,
          CuDialogActionStyle.danger => Icons.delete_outline_rounded,
        };
    final ringColor = !solid
        ? skin.accentText
        : danger
        ? skin.onDanger
        : skin.onAccent;

    final button = Focus(
      focusNode: widget.focusNode,
      descendantsAreFocusable: false,
      onFocusChange: (focused) => setState(() => _focused = focused),
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        final key = event.logicalKey;
        // 危险操作不接受 Enter 快捷提交：吞掉，不让它落到别处的默认动作上
        if (key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter) {
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.space) {
          widget.onActivate();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          CuButton(
            label: action.label,
            icon: icon,
            kind: solid ? CuButtonKind.solid : CuButtonKind.plain,
            danger: danger,
            onTap: widget.onActivate,
          ),
          if (_focused)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(TemplateRadius.control),
                    border: Border.all(
                      color: ringColor,
                      width: AppBorderWidth.emphasis,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    // 危险动作：悬停出带「确认xx」按钮的气泡；普通动作不出
    if (!danger) return button;
    return _HoverConfirmBubble(
      action: action,
      onConfirmed: widget.onActivate,
      child: button,
    );
  }
}

/// 对话框路由：遮罩淡入、卡片从下方划入（下移 → 归位 + 淡入），出场反向向下淡出
class _CuDialogRoute extends PopupRoute<bool> {
  _CuDialogRoute({
    required this.page,
    required this.enterOffsetY,
    required Color barrierColor,
    required bool barrierDismissible,
    required String? barrierLabel,
    super.settings,
    super.traversalEdgeBehavior,
  }) : _barrierColor = barrierColor,
       _barrierDismissible = barrierDismissible,
       _barrierLabel = barrierLabel;

  final WidgetBuilder page;
  final double enterOffsetY;
  final Color _barrierColor;
  final bool _barrierDismissible;
  final String? _barrierLabel;

  /// 曲线挂在路由上，dispose 时一起释放
  CurvedAnimation? _transition;

  /// 入场位移补间，和曲线一起懒建
  Animation<Offset>? _enterOffset;

  @override
  Duration get transitionDuration => CuDialog.enterDuration;

  @override
  Duration get reverseTransitionDuration => CuDialog.exitDuration;

  @override
  Color? get barrierColor => _barrierColor;

  @override
  bool get barrierDismissible => _barrierDismissible;

  @override
  String? get barrierLabel => _barrierLabel;

  @override
  Curve get barrierCurve => CuDialog.enterCurve;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final size = MediaQuery.sizeOf(context);
    final insets = MediaQuery.viewInsetsOf(context);
    final horizontalInset = size.width < 600
        ? TemplateSpace.lg
        : TemplateSpace.xl;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalInset,
        TemplateSpace.xl,
        horizontalInset,
        TemplateSpace.xl + insets.bottom,
      ),
      child: Center(child: page(context)),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = _transition ??= CurvedAnimation(
      parent: animation,
      curve: CuDialog.enterCurve,
      reverseCurve: CuDialog.exitCurve,
    );
    final enterOffset = _enterOffset ??= Tween<Offset>(
      begin: Offset(0, enterOffsetY),
      end: Offset.zero,
    ).animate(curved);
    return FadeTransition(
      opacity: curved,
      child: AnimatedBuilder(
        animation: enterOffset,
        // 只做绘制位移：位置补间每帧只重建这一层 Transform，不改布局
        builder: (context, child) =>
            Transform.translate(offset: enterOffset.value, child: child),
        child: child,
      ),
    );
  }

  @override
  void dispose() {
    _transition?.dispose();
    super.dispose();
  }
}

/// 危险动作的悬停二次确认气泡
///
/// 悬停 [CuDialog.hoverConfirmDelay] 后浮出：一句后果说明 + 「确认xx」按钮；
/// 点气泡里的按钮才执行动作，移开鼠标 / 点空白只收起气泡、不执行
///
/// 视觉口径照 `HintLayer`（卡面 + 1px 边 + labelMedium），交互自己管：
/// HintLayer 的 hover 提示移出即消失，承载不了可点内容
class _HoverConfirmBubble extends StatefulWidget {
  const _HoverConfirmBubble({
    required this.action,
    required this.onConfirmed,
    required this.child,
  });

  final CuDialogAction action;
  final VoidCallback onConfirmed;
  final Widget child;

  @override
  State<_HoverConfirmBubble> createState() => _HoverConfirmBubbleState();
}

class _HoverConfirmBubbleState extends State<_HoverConfirmBubble> {
  static const Duration _animationDuration = Duration(milliseconds: 140);

  final PopupOverlayController _controller = PopupOverlayController();
  Timer? _showTimer;
  Timer? _hideTimer;
  bool _open = false;

  @override
  void dispose() {
    _showTimer?.cancel();
    _hideTimer?.cancel();
    super.dispose();
  }

  void _scheduleShow() {
    _cancelHide();
    if (_open || _showTimer != null) return;
    _showTimer = Timer(CuDialog.hoverConfirmDelay, () {
      _showTimer = null;
      if (!mounted) return;
      _open = true;
      _controller.open();
    });
  }

  void _scheduleHide() {
    _showTimer?.cancel();
    _showTimer = null;
    if (!_open || _hideTimer != null) return;
    _hideTimer = Timer(CuDialog.hoverConfirmHideGrace, () {
      _hideTimer = null;
      _dismiss();
    });
  }

  void _cancelHide() {
    _hideTimer?.cancel();
    _hideTimer = null;
  }

  void _dismiss() {
    _showTimer?.cancel();
    _showTimer = null;
    _cancelHide();
    if (!_open) return;
    _open = false;
    _controller.dismiss();
  }

  void _confirm() {
    _dismiss();
    widget.onConfirmed();
  }

  String get _confirmLabel {
    final label = widget.action.label;
    if (label.startsWith('确认')) return label;
    if (label == '确定') return '确认执行';
    return '确认$label';
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => _scheduleShow(),
      onExit: (_) => _scheduleHide(),
      child: PopupOverlay(
        controller: _controller,
        animation: _buildAnimation,
        positionDelegate: const _HoverConfirmPositionDelegate(gap: 8),
        animationDuration: _animationDuration,
        // 点空白收起气泡但不执行；通过按钮自身点击仍走原动作
        dismissOnTapOutside: true,
        dismissOnEsc: false,
        onClose: () {
          if (!mounted) return;
          _open = false;
        },
        overlayChildBuilder: (context, anchorRect) => _buildBubble(context),
        child: widget.child,
      ),
    );
  }

  Widget _buildAnimation(
    BuildContext context,
    Animation<double> animation,
    Widget child,
    PopupOverlayPlacement? placement,
  ) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final curve = animation.status == AnimationStatus.reverse
            ? Curves.easeIn
            : Curves.easeOutCubic;
        final t = curve.transform(animation.value.clamp(0.0, 1.0));
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 6 * (1 - t)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }

  Widget _buildBubble(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return MouseRegion(
      // 鼠标从按钮移进气泡时取消收起，气泡才点得到
      onEnter: (_) => _cancelHide(),
      onExit: (_) => _scheduleHide(),
      child: Container(
        width: 232,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.group,
          vertical: AppSpacing.related,
        ),
        decoration: BoxDecoration(
          color: colors.cardBackground,
          borderRadius: BorderRadius.circular(AppRadius.item),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.related,
          children: [
            Text(
              widget.action.hint ?? '确认后立即执行',
              style: textTheme.labelMedium?.copyWith(
                color: colors.itemSecondary,
                height: 1.5,
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: CuButton(
                label: _confirmLabel,
                icon: Icons.check_rounded,
                kind: CuButtonKind.solid,
                danger: true,
                onTap: _confirm,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 悬停气泡定位：优先放按钮上方（不遮挡按钮），上方不够再翻到下方
class _HoverConfirmPositionDelegate extends PopupOverlayPositionDelegate {
  const _HoverConfirmPositionDelegate({required this.gap});

  final double gap;

  @override
  Offset getPosition({
    required Rect anchorRect,
    required Offset? position,
    required Size overlaySize,
    required Size childSize,
    required EdgeInsets padding,
  }) {
    var top = anchorRect.top - childSize.height - gap;
    if (top < padding.top) top = anchorRect.bottom + gap;
    var left = anchorRect.center.dx - childSize.width / 2;
    left = left
        .clamp(
          padding.left,
          math.max(
            padding.left,
            overlaySize.width - padding.right - childSize.width,
          ),
        )
        .toDouble();
    top = top
        .clamp(
          padding.top,
          math.max(
            padding.top,
            overlaySize.height - padding.bottom - childSize.height,
          ),
        )
        .toDouble();
    return Offset(left, top);
  }

  @override
  bool shouldReposition(PopupOverlayPositionDelegate oldDelegate) =>
      oldDelegate is! _HoverConfirmPositionDelegate || oldDelegate.gap != gap;
}
