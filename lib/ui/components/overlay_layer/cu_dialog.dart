import 'package:copper_launcher/ui/components/button/rebound_button.dart';
import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 对话框种类
///
/// [warning] 危险确认：标题与图标走危险语义色，点遮罩默认不关闭
/// [confirm] 普通确认：主按钮走强调色
/// [content] 自由内容：标题 + 任意 body + 底部动作
/// [customBackground] 自定义背景卡片：底图 / 任意背景 widget 垫在卡片里
enum CuDialogKind { warning, confirm, content, customBackground }

/// 动作按钮的语义
///
/// [secondary] 次要动作，排在主动作左侧；在 [CuDialog.show] 中返回 false
/// [primary] 主行动，强调色实心，排在右侧；在 [CuDialog.show] 中返回 true
/// [danger] 危险主动作，柔和 danger tonal，排在右侧；在 [CuDialog.show] 中返回 true
enum CuDialogActionStyle { secondary, primary, danger }

/// 对话框底部动作按钮的描述
///
/// 泛型 [T] 用于 [CuDialog.showValue] 与 [CuDialog.showPanel]，指定点击该动作时
/// 弹窗返回的 [value]；[CuDialog.show] 中可省略类型参数直接写 `CuDialogAction(...)`。
class CuDialogAction<T> {
  const CuDialogAction({
    required this.label,
    this.style = CuDialogActionStyle.secondary,
    this.icon,
    this.value,
    this.enabled = true,
    this.onTap,
  });

  final String label;
  final CuDialogActionStyle style;
  final IconData? icon;

  /// 点击后作为路由返回值返回的值（用于 [CuDialog.showValue] / [CuDialog.showPanel]）
  final T? value;

  /// 是否可点击；false 时呈禁用态且跳过键盘焦点
  final bool enabled;

  /// 点击后执行；对话框已经先一步关闭，回调里可以安全地再开新弹层
  final VoidCallback? onTap;
}

/// 统一对话框模板：横向标题区 + 简洁内容区 + 色面分隔底部操作栏
///
/// 融合方案：
/// - 内容克制紧凑（13px / 行高 1.5，次要文字色，无多余副标题/技术微标/装饰彩条）
/// - 横向顶部标题行，**无横线分隔**，桌面端默认显示右上角关闭按钮、移动端默认不显示
/// - 底部操作栏采用 `sunken` 色面与主体形成温和色差分隔，支持可选左置辅助动作与多按钮换行
///
/// 键盘：Esc 关闭（可配）、Tab 在对话框内循环、焦点初始落在主动作（危险种类
/// 落在取消）；**不接受 Enter 快捷提交**（Enter 不触发动作，空格仍可激活焦点按钮）
class CuDialog<T> extends StatefulWidget {
  const CuDialog({
    super.key,
    required this.kind,
    required this.title,
    this.icon,
    this.message,
    this.content,
    this.bodyBuilder,
    this.actions,
    this.leadingAction,
    this.footerBuilder,
    this.showFooter = true,
    this.background,
    this.contentMaxHeight,
    this.maxWidth = defaultMaxWidth,
    this.showCloseButton,
    this.closeOnEsc = true,
    this.returnBoolFromStyle = false,
  });

  /// 卡片默认最大宽度；窄屏会被屏幕内衬收窄
  static const double defaultMaxWidth = 420;

  /// 入场 / 出场时长
  static const Duration enterDuration = Duration(milliseconds: 240);
  static const Duration exitDuration = Duration(milliseconds: 140);

  /// 入场 / 出场曲线
  static const Curve enterCurve = Curves.easeOutCubic;
  static const Curve exitCurve = Curves.easeIn;

  /// 入场从下方划入的起始位移
  static const double defaultEnterOffsetY = 24;

  /// 测试 / 样张用的结构 key
  static const Key cardKey = ValueKey('cuDialogCard');
  static const Key titleAreaKey = ValueKey('cuDialogTitleArea');
  static const Key closeButtonKey = ValueKey('cuDialogCloseButton');
  static const Key contentAreaKey = ValueKey('cuDialogContentArea');
  static const Key actionsBarKey = ValueKey('cuDialogActionsBar');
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

  /// 动态构建内容区（能拿到对话框内部的 BuildContext，方便调用 `Navigator.pop`）
  final WidgetBuilder? bodyBuilder;

  /// 底部右侧动作列表（支持 1~4+ 个动作，窄屏自动换行）
  ///
  /// 为空且 [showFooter] 为 true 时按种类给默认动作；非空时按「次要 → 主要/危险」排序
  final List<CuDialogAction<T>>? actions;

  /// 底部左置辅助动作（如「打开目录」「重置」），可选
  final CuDialogAction<T>? leadingAction;

  /// 自定义底部操作栏内容（用于 [showPanel] 复杂表单底部）
  final WidgetBuilder? footerBuilder;

  /// 是否显示底部操作栏
  final bool showFooter;

  /// 自定义背景 widget（底层被卡片圆角裁住）；只有 [customBackground] 用
  final Widget? background;

  /// 内容区最大高度；空 = 用卡片剩余高度
  final double? contentMaxHeight;

  /// 卡片最大宽度，默认 [defaultMaxWidth]
  final double maxWidth;

  /// 是否显示右上角关闭按钮；为空时按平台判定（桌面端显示，移动端不显示）
  final bool? showCloseButton;

  /// Esc 是否关闭；关闭时按「取消」处理
  final bool closeOnEsc;

  /// [CuDialog.show] 兼容模式：按动作语义返回 `bool`（非 secondary 返回 true）
  final bool returnBoolFromStyle;

  /// 弹出布尔确认对话框，返回 true = 点了主 / 危险动作
  ///
  /// [barrierDismissible] 为空时按种类取默认：危险种类不响应点遮罩
  static Future<bool> show(
    BuildContext context, {
    required CuDialogKind kind,
    required String title,
    IconData? icon,
    String? message,
    Widget? content,
    List<CuDialogAction<dynamic>>? actions,
    CuDialogAction<dynamic>? leadingAction,
    Widget? background,
    bool? barrierDismissible,
    bool closeOnEsc = true,
    double? contentMaxHeight,
    double maxWidth = defaultMaxWidth,
    bool? showCloseButton,
  }) async {
    assert(
      kind != CuDialogKind.customBackground || background != null,
      'customBackground 种类要传 background',
    );
    assert(
      actions == null || actions.isNotEmpty,
      'actions 为空时没有可键盘操作的动作；要单按钮就传一个',
    );
    final navigator = Navigator.of(context);
    final dismissible = barrierDismissible ?? kind != CuDialogKind.warning;
    final route = _CuDialogRoute<bool>(
      barrierColor: cuSkinOf(context).barrier,
      barrierDismissible: dismissible,
      barrierLabel: dismissible
          ? MaterialLocalizations.of(context).modalBarrierDismissLabel
          : null,
      traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
      page: (routeContext) => CuDialog<dynamic>(
        kind: kind,
        title: title,
        icon: icon,
        message: message,
        content: content,
        actions: actions,
        leadingAction: leadingAction,
        background: background,
        contentMaxHeight: contentMaxHeight,
        maxWidth: maxWidth,
        showCloseButton: showCloseButton,
        closeOnEsc: closeOnEsc,
        returnBoolFromStyle: true,
      ),
    );
    final result = await navigator.push<bool>(route);
    return result ?? false;
  }

  /// 弹出带泛型返回值的决策 / 选择对话框，返回被点击动作的 [CuDialogAction.value]；
  /// 点遮罩、按 Esc 或点右上角 X 关闭时返回 `null`。
  static Future<T?> showValue<T>(
    BuildContext context, {
    required CuDialogKind kind,
    required String title,
    IconData? icon,
    String? message,
    Widget? content,
    List<CuDialogAction<T>>? actions,
    CuDialogAction<T>? leadingAction,
    Widget? background,
    bool? barrierDismissible,
    bool closeOnEsc = true,
    double? contentMaxHeight,
    double maxWidth = defaultMaxWidth,
    bool? showCloseButton,
  }) {
    assert(
      kind != CuDialogKind.customBackground || background != null,
      'customBackground 种类要传 background',
    );
    assert(
      actions == null || actions.isNotEmpty,
      'actions 为空时没有可键盘操作的动作；要单按钮就传一个',
    );
    final navigator = Navigator.of(context);
    final dismissible = barrierDismissible ?? kind != CuDialogKind.warning;
    final route = _CuDialogRoute<T>(
      barrierColor: cuSkinOf(context).barrier,
      barrierDismissible: dismissible,
      barrierLabel: dismissible
          ? MaterialLocalizations.of(context).modalBarrierDismissLabel
          : null,
      traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
      page: (routeContext) => CuDialog<T>(
        kind: kind,
        title: title,
        icon: icon,
        message: message,
        content: content,
        actions: actions,
        leadingAction: leadingAction,
        background: background,
        contentMaxHeight: contentMaxHeight,
        maxWidth: maxWidth,
        showCloseButton: showCloseButton,
        closeOnEsc: closeOnEsc,
      ),
    );
    return navigator.push<T>(route);
  }

  /// 弹出自定义面板 / 复杂表单对话框，复用 Copper 对话框外壳、动画、Esc/Tab 闭环与
  /// 桌面关闭按钮；[builder] 内可直接调用 `Navigator.of(context).pop<T>(result)`。
  ///
  /// 仅当传入 [footerBuilder]、[actions] 或 [leadingAction] 时渲染底部色面操作栏。
  static Future<T?> showPanel<T>(
    BuildContext context, {
    required String title,
    CuDialogKind kind = CuDialogKind.content,
    IconData? icon,
    String? message,
    required WidgetBuilder builder,
    WidgetBuilder? footerBuilder,
    CuDialogAction<T>? leadingAction,
    List<CuDialogAction<T>>? actions,
    Widget? background,
    bool? barrierDismissible,
    bool closeOnEsc = true,
    double? contentMaxHeight,
    double maxWidth = defaultMaxWidth,
    bool? showCloseButton,
  }) {
    assert(
      kind != CuDialogKind.customBackground || background != null,
      'customBackground 种类要传 background',
    );
    final hasFooter =
        footerBuilder != null || actions != null || leadingAction != null;
    final navigator = Navigator.of(context);
    final dismissible = barrierDismissible ?? kind != CuDialogKind.warning;
    final route = _CuDialogRoute<T>(
      barrierColor: cuSkinOf(context).barrier,
      barrierDismissible: dismissible,
      barrierLabel: dismissible
          ? MaterialLocalizations.of(context).modalBarrierDismissLabel
          : null,
      traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
      page: (routeContext) => CuDialog<T>(
        kind: kind,
        title: title,
        icon: icon,
        message: message,
        bodyBuilder: builder,
        footerBuilder: footerBuilder,
        leadingAction: leadingAction,
        actions: actions,
        showFooter: hasFooter,
        background: background,
        contentMaxHeight: contentMaxHeight,
        maxWidth: maxWidth,
        showCloseButton: showCloseButton,
        closeOnEsc: closeOnEsc,
      ),
    );
    return navigator.push<T>(route);
  }

  @override
  State<CuDialog<T>> createState() => _CuDialogState<T>();
}

class _CuDialogState<T> extends State<CuDialog<T>> {
  /// 按「次要 → 主要/危险」排好的动作语义；焦点顺序在 initState 固定
  late final List<CuDialogActionStyle> _actionStyles;
  late final List<bool> _actionEnabled;

  /// 每个动作一个焦点节点：空格自己激活，Enter 被吞掉（不做快捷提交），
  /// Tab 只在可用按钮间走
  late final List<FocusNode> _actionNodes;
  FocusNode? _leadingNode;

  bool _closing = false;

  bool get _effectiveShowCloseButton {
    final explicit = widget.showCloseButton;
    if (explicit != null) return explicit;
    return switch (defaultTargetPlatform) {
      TargetPlatform.windows ||
      TargetPlatform.linux ||
      TargetPlatform.macOS => true,
      _ => false,
    };
  }

  @override
  void initState() {
    super.initState();
    if (!widget.showFooter || widget.footerBuilder != null) {
      _actionStyles = const [];
      _actionEnabled = const [];
      _actionNodes = const [];
    } else if (widget.actions != null) {
      final ordered = _orderActions(widget.actions!);
      _actionStyles = ordered.map((a) => a.style).toList();
      _actionEnabled = ordered.map((a) => a.enabled).toList();
      _actionNodes = [
        for (final style in _actionStyles)
          FocusNode(
            debugLabel: style == CuDialogActionStyle.secondary
                ? 'cuDialogCancel'
                : 'cuDialogPrimary',
          ),
      ];
    } else {
      _actionStyles = _defaultActionStyles(widget.kind);
      _actionEnabled = List.filled(_actionStyles.length, true);
      _actionNodes = [
        for (final style in _actionStyles)
          FocusNode(
            debugLabel: style == CuDialogActionStyle.secondary
                ? 'cuDialogCancel'
                : 'cuDialogPrimary',
          ),
      ];
    }

    if (widget.showFooter &&
        widget.footerBuilder == null &&
        widget.leadingAction != null) {
      _leadingNode = FocusNode(debugLabel: 'cuDialogLeading');
    }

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
    _leadingNode?.dispose();
    super.dispose();
  }

  /// 默认动作的语义顺序，供 initState 建焦点节点（不依赖 BuildContext）
  List<CuDialogActionStyle> _defaultActionStyles(CuDialogKind kind) {
    if (kind == CuDialogKind.content || kind == CuDialogKind.customBackground) {
      return const [CuDialogActionStyle.secondary];
    }
    final primaryStyle = kind == CuDialogKind.warning
        ? CuDialogActionStyle.danger
        : CuDialogActionStyle.primary;
    return [CuDialogActionStyle.secondary, primaryStyle];
  }

  /// 默认动作：确认 / 警告给「取消 + 确定」，内容 / 自定义背景给单个「关闭」
  List<CuDialogAction<T>> _defaultActions(
    BuildContext context,
    CuDialogKind kind,
  ) {
    final l10n = context.maybeL10n;
    if (kind == CuDialogKind.content || kind == CuDialogKind.customBackground) {
      return [CuDialogAction<T>(label: l10n?.commonClose ?? '关闭')];
    }
    final primaryStyle = kind == CuDialogKind.warning
        ? CuDialogActionStyle.danger
        : CuDialogActionStyle.primary;
    return [
      CuDialogAction<T>(label: l10n?.commonCancel ?? '取消'),
      CuDialogAction<T>(
        label: l10n?.commonConfirm ?? '确定',
        style: primaryStyle,
      ),
    ];
  }

  /// 当前渲染用的动作列表：自定义动作沿用调用方传入，默认动作实时跟随界面语言
  List<CuDialogAction<T>> _resolveActions(BuildContext context) {
    final raw = widget.actions;
    if (raw == null) return _defaultActions(context, widget.kind);
    return _orderActions(raw);
  }

  /// 固定「次要在左、主要 / 危险在右」，支持任意数量动作
  List<CuDialogAction<T>> _orderActions(List<CuDialogAction<T>> actions) {
    final secondary = <CuDialogAction<T>>[];
    final primary = <CuDialogAction<T>>[];
    for (final action in actions) {
      if (action.style == CuDialogActionStyle.secondary) {
        secondary.add(action);
      } else {
        primary.add(action);
      }
    }
    return [...secondary, ...primary];
  }

  /// 初始焦点：危险种类落在第一个可用次要动作，其余落在最后一个可用主动作
  FocusNode? _initialFocusNode() {
    if (_actionNodes.isEmpty) return null;
    if (widget.kind == CuDialogKind.warning) {
      for (var i = 0; i < _actionNodes.length; i++) {
        if (_actionEnabled[i] &&
            _actionStyles[i] == CuDialogActionStyle.secondary) {
          return _actionNodes[i];
        }
      }
    }
    for (var i = _actionNodes.length - 1; i >= 0; i--) {
      if (_actionEnabled[i]) return _actionNodes[i];
    }
    return null;
  }

  void _activate(CuDialogAction<T> action) {
    if (!action.enabled || _closing) return;
    _closing = true;
    final navigator = Navigator.of(context);
    if (widget.returnBoolFromStyle) {
      final confirmed = action.style != CuDialogActionStyle.secondary;
      // 先关再跑回调：回调里推新弹层不会被这次 pop 一并带走
      navigator.pop<bool>(confirmed);
    } else {
      navigator.pop<T?>(action.value);
    }
    action.onTap?.call();
  }

  void _dismiss() {
    if (_closing) return;
    _closing = true;
    if (widget.returnBoolFromStyle) {
      Navigator.of(context).pop<bool>(false);
    } else {
      Navigator.of(context).pop<T?>(null);
    }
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
          child: _buildCard(context, skin),
        ),
      ),
    );
  }

  Widget _buildCard(BuildContext context, TemplateSkin skin) {
    final radius = BorderRadius.circular(TemplateRadius.card);
    final background = widget.background;
    final hasFooter = widget.showFooter;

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
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                if (background != null)
                  Positioned.fill(
                    child: KeyedSubtree(
                      key: CuDialog.backgroundKey,
                      child: background,
                    ),
                  ),
                if (background != null)
                  Positioned.fill(
                    child: ColoredBox(
                      color: skin.surface.withAlpha((0.72 * 255).round()),
                    ),
                  ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        18,
                        _effectiveShowCloseButton ? 16 : 20,
                        0,
                      ),
                      child: _buildTitleArea(context, skin),
                    ),
                    _buildContentArea(context, skin, hasFooter: hasFooter),
                    if (hasFooter) _buildActionsBar(context, skin),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTitleArea(BuildContext context, TemplateSkin skin) {
    final warning = widget.kind == CuDialogKind.warning;
    final icon = widget.icon ?? (warning ? Icons.warning_amber_rounded : null);
    final titleColor = warning ? skin.dangerText : skin.textPrimary;
    final showClose = _effectiveShowCloseButton;

    return Row(
      key: CuDialog.titleAreaKey,
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: TemplateSpace.md,
      children: [
        if (icon != null)
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: warning
                  ? skin.danger.withAlpha(((skin.dark ? 0.16 : 0.11) * 255).round())
                  : skin.accentTint,
              borderRadius: BorderRadius.circular(TemplateRadius.control),
              border: Border.all(
                color: (warning ? skin.danger : skin.accent).withAlpha(
                  ((skin.dark ? 0.28 : 0.20) * 255).round(),
                ),
              ),
            ),
            child: Icon(
              icon,
              size: 18,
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
        if (showClose)
          // X 不占键盘 Tab 位：键盘关闭走 Esc / 取消，避免"焦点停在看不见的 X 上"
          ExcludeFocus(
            child: CuIconButton(
              key: CuDialog.closeButtonKey,
              icon: Icons.close_rounded,
              size: 28,
              iconSize: 16,
              hint: context.maybeL10n?.commonClose ?? '关闭',
              onTap: _dismiss,
            ),
          ),
      ],
    );
  }

  Widget _buildContentArea(
    BuildContext context,
    TemplateSkin skin, {
    required bool hasFooter,
  }) {
    final message = widget.message;
    final content = widget.bodyBuilder?.call(context) ?? widget.content;
    final hasBody = message != null || content != null;

    if (!hasBody) {
      return SizedBox(
        key: CuDialog.contentAreaKey,
        height: hasFooter ? TemplateSpace.lg : 20,
      );
    }

    return Flexible(
      key: CuDialog.contentAreaKey,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: widget.contentMaxHeight ?? double.infinity,
        ),
        child: CuSingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            TemplateSpace.md,
            20,
            hasFooter ? TemplateSpace.lg : 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TemplateSpace.md,
            children: [
              if (message != null)
                Text(
                  message,
                  style: TemplateType.caption.copyWith(
                    color: skin.textSecondary,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ?content,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionsBar(BuildContext context, TemplateSkin skin) {
    final barColor = widget.background == null
        ? skin.sunken
        : skin.sunken.withAlpha((0.88 * 255).round());

    return DecoratedBox(
      key: CuDialog.actionsBarKey,
      decoration: BoxDecoration(color: barColor),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: widget.footerBuilder != null
            ? widget.footerBuilder!(context)
            : _buildActionButtons(context, skin),
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context, TemplateSkin skin) {
    final actions = _resolveActions(context);
    final leading = widget.leadingAction;

    final rightButtons = [
      for (var index = 0; index < actions.length; index++)
        _DialogActionButton<T>(
          skin: skin,
          action: actions[index],
          focusNode: _actionNodes[index],
          onActivate: () => _activate(actions[index]),
        ),
    ];

    if (leading == null) {
      return Align(
        key: CuDialog.actionsAreaKey,
        alignment: Alignment.centerRight,
        child: Wrap(
          alignment: WrapAlignment.end,
          spacing: TemplateSpace.sm,
          runSpacing: TemplateSpace.sm,
          children: rightButtons,
        ),
      );
    }

    final leadingButton = _DialogActionButton<T>(
      skin: skin,
      action: leading,
      focusNode: _leadingNode!,
      isLeadingAuxiliary: true,
      onActivate: () => _activate(leading),
    );

    return LayoutBuilder(
      key: CuDialog.actionsAreaKey,
      builder: (context, constraints) {
        if (constraints.maxWidth < 340) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TemplateSpace.sm,
            children: [
              Align(alignment: Alignment.centerLeft, child: leadingButton),
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: TemplateSpace.sm,
                  runSpacing: TemplateSpace.sm,
                  children: rightButtons,
                ),
              ),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            leadingButton,
            const SizedBox(width: TemplateSpace.sm),
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: TemplateSpace.sm,
                runSpacing: TemplateSpace.sm,
                children: rightButtons,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 动作按钮：外层 Focus 负责键盘与初始焦点，内层复用 [CuButton] 或柔和 danger tonal
///
/// 内部 InkWell 不再单独进 Tab 序（[Focus.descendantsAreFocusable] 关掉），
/// 键盘焦点画一圈令牌描边；鼠标点击仍走按钮自身的水波与悬停
class _DialogActionButton<T> extends StatefulWidget {
  const _DialogActionButton({
    required this.skin,
    required this.action,
    required this.focusNode,
    required this.onActivate,
    this.isLeadingAuxiliary = false,
  });

  final TemplateSkin skin;
  final CuDialogAction<T> action;
  final FocusNode focusNode;
  final VoidCallback onActivate;
  final bool isLeadingAuxiliary;

  @override
  State<_DialogActionButton<T>> createState() => _DialogActionButtonState<T>();
}

class _DialogActionButtonState<T> extends State<_DialogActionButton<T>> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final skin = widget.skin;
    final action = widget.action;
    final enabled = action.enabled;
    final danger = action.style == CuDialogActionStyle.danger;
    final solid = action.style == CuDialogActionStyle.primary;
    final icon =
        action.icon ??
        switch (action.style) {
          CuDialogActionStyle.secondary => Icons.close_rounded,
          CuDialogActionStyle.primary => Icons.check_rounded,
          CuDialogActionStyle.danger => Icons.delete_outline_rounded,
        };
    final ringColor = danger
        ? skin.dangerText
        : (solid ? skin.onAccent : skin.accentText);

    final Widget innerButton = danger
        ? _SoftDangerButton(
            skin: skin,
            label: action.label,
            icon: icon,
            enabled: enabled,
            onTap: enabled ? widget.onActivate : null,
          )
        : CuButton(
            label: action.label,
            icon: icon,
            kind: widget.isLeadingAuxiliary &&
                    action.style == CuDialogActionStyle.secondary
                ? CuButtonKind.quiet
                : (solid ? CuButtonKind.solid : CuButtonKind.plain),
            enabled: enabled,
            onTap: enabled ? widget.onActivate : null,
          );

    return Focus(
      focusNode: widget.focusNode,
      canRequestFocus: enabled,
      descendantsAreFocusable: false,
      onFocusChange: (focused) => setState(() => _focused = focused),
      onKeyEvent: (node, event) {
        if (!enabled || event is! KeyDownEvent) return KeyEventResult.ignored;
        final key = event.logicalKey;
        // 不接受 Enter 快捷提交：吞掉，不让它落到别处的默认动作上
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
          innerButton,
          if (_focused && enabled)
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
  }
}

/// 柔和 danger tonal 按钮：淡危险底 + 细危险描边 + 危险文字，放在 sunken 底条上层次清晰
class _SoftDangerButton extends StatelessWidget {
  const _SoftDangerButton({
    required this.skin,
    required this.label,
    required this.icon,
    required this.enabled,
    this.onTap,
  });

  final TemplateSkin skin;
  final String label;
  final IconData icon;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fill = enabled
        ? skin.danger.withAlpha(((skin.dark ? 0.16 : 0.11) * 255).round())
        : skin.danger.withAlpha((0.06 * 255).round());
    final borderColor = enabled
        ? skin.danger.withAlpha(((skin.dark ? 0.42 : 0.36) * 255).round())
        : skin.border;
    final foreground = enabled ? skin.dangerText : skin.textDisabled;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(TemplateRadius.control),
        border: Border.all(
          color: borderColor,
          width: AppBorderWidth.hairline,
        ),
      ),
      child: ReboundButton(
        onTap: enabled ? (onTap ?? () {}) : null,
        backgroundColor: fill,
        hoverColor: enabled ? skin.hoverOn(fill) : Colors.transparent,
        highlightColor: enabled ? skin.pressedOn(fill) : Colors.transparent,
        pressedScale: 0.96,
        borderRadius: BorderRadius.circular(TemplateRadius.control),
        padding: const EdgeInsets.symmetric(
          horizontal: TemplateSpace.lg,
          vertical: TemplateSpace.sm + 1,
        ),
        child: IconTheme(
          data: IconThemeData(color: foreground, size: 18),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: TemplateSpace.sm,
            children: [
              Icon(icon),
              Text(
                label,
                style: TemplateType.item.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 对话框路由：遮罩淡入、卡片从下方划入（下移 → 归位 + 淡入），出场反向向下淡出
class _CuDialogRoute<T> extends PopupRoute<T> {
  _CuDialogRoute({
    required this.page,
    required Color barrierColor,
    required bool barrierDismissible,
    required String? barrierLabel,
    super.traversalEdgeBehavior,
  }) : _barrierColor = barrierColor,
       _barrierDismissible = barrierDismissible,
       _barrierLabel = barrierLabel;

  final WidgetBuilder page;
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
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    final curved = _transition ??= CurvedAnimation(
      parent: animation,
      curve: CuDialog.enterCurve,
      reverseCurve: CuDialog.exitCurve,
    );
    final enterOffset = _enterOffset ??= Tween<Offset>(
      begin: const Offset(0, CuDialog.defaultEnterOffsetY),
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
