import 'dart:math' as math;

import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_icon_button.dart';
import 'package:copper_launcher/ui/components/core/cu_menu.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/overlay_layer/hint_layer.dart';
import 'package:copper_launcher/ui/components/scroll/single_child_scroll_view.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/util/route/page_key_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

/// 无需传入 `context` 的全局布尔确认弹窗入口（默认走 [PageKeyProvider.shellKey] + root Navigator）
Future<bool> showCuDialog({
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
  double maxWidth = CuDialog.defaultMaxWidth,
  bool? showCloseButton,
  bool? tintedFooter,
  BuildContext? context,
}) => CuDialog.show(
  context,
  kind: kind,
  title: title,
  icon: icon,
  message: message,
  content: content,
  actions: actions,
  leadingAction: leadingAction,
  background: background,
  barrierDismissible: barrierDismissible,
  closeOnEsc: closeOnEsc,
  contentMaxHeight: contentMaxHeight,
  maxWidth: maxWidth,
  showCloseButton: showCloseButton,
  tintedFooter: tintedFooter,
);

/// 无需传入 `context` 的全局泛型选择弹窗入口（默认走 [PageKeyProvider.shellKey] + root Navigator）
Future<T?> showCuDialogValue<T>({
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
  double maxWidth = CuDialog.defaultMaxWidth,
  bool? showCloseButton,
  bool? tintedFooter,
  BuildContext? context,
}) => CuDialog.showValue<T>(
  context,
  kind: kind,
  title: title,
  icon: icon,
  message: message,
  content: content,
  actions: actions,
  leadingAction: leadingAction,
  background: background,
  barrierDismissible: barrierDismissible,
  closeOnEsc: closeOnEsc,
  contentMaxHeight: contentMaxHeight,
  maxWidth: maxWidth,
  showCloseButton: showCloseButton,
  tintedFooter: tintedFooter,
);

/// 无需传入 `context` 的全局自定义面板弹窗入口（默认走 [PageKeyProvider.shellKey] + root Navigator）
Future<T?> showCuDialogPanel<T>({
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
  double maxWidth = CuDialog.defaultMaxWidth,
  bool? showCloseButton,
  bool? tintedFooter,
  BuildContext? context,
}) => CuDialog.showPanel<T>(
  context,
  title: title,
  kind: kind,
  icon: icon,
  message: message,
  builder: builder,
  footerBuilder: footerBuilder,
  leadingAction: leadingAction,
  actions: actions,
  background: background,
  barrierDismissible: barrierDismissible,
  closeOnEsc: closeOnEsc,
  contentMaxHeight: contentMaxHeight,
  maxWidth: maxWidth,
  showCloseButton: showCloseButton,
  tintedFooter: tintedFooter,
);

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
/// [danger] 危险主动作，全红实心，排在右侧；在 [CuDialog.show] 中返回 true
enum CuDialogActionStyle { secondary, primary, danger }

/// 对话框底部动作按钮的描述
///
/// 泛型 [T] 用于 [CuDialog.showValue] 与 [CuDialog.showPanel]，指定点击该动作时
/// 弹窗返回的 [value]；[CuDialog.show] 中可省略类型参数直接写 `CuDialogAction(...)`。
class CuDialogAction<T> {
  const CuDialogAction({
    required this.label,
    this.shortLabel,
    this.iconOnlyOnNarrow = false,
    this.hint,
    this.style = CuDialogActionStyle.secondary,
    this.icon,
    this.value,
    this.enabled = true,
    this.onTap,
  });

  final String label;

  /// 窄屏空间不足时优先使用的简短文案（四级降级①）
  final String? shortLabel;

  /// 窄屏空间仍不足且图标含义明确时，退化为纯图标 + [HintLayer]（四级降级②）
  final bool iconOnlyOnNarrow;

  /// 悬停 / 长按提示；纯图标态下若未显式传入，自动回落到 [label]
  final String? hint;

  final CuDialogActionStyle style;
  final IconData? icon;

  /// 点击后作为路由返回值返回的值（用于 [CuDialog.showValue] / [CuDialog.showPanel]）
  final T? value;

  /// 是否可点击；false 时呈禁用态
  final bool enabled;

  /// 点击后执行；对话框已经先一步关闭，回调里可以安全地再开新弹层
  final VoidCallback? onTap;
}

/// 统一对话框模板：横向标题区 + 简洁内容区 + 自适应底部操作栏
///
/// 融合方案：
/// - 内容克制紧凑（13px / 行高 1.5，次要文字色，无多余副标题/技术微标/装饰彩条）
/// - 横向顶部标题行，**无横线分隔**，桌面端默认显示右上角关闭按钮、移动端默认不显示
/// - 底部操作栏在简短确认弹窗（内容高度 <= 140px）下与主体同色，内容超过 140px 时
///   自动切换为 `sunken` 色面分隔，支持 `tintedFooter` 显式覆盖
/// - 窄屏操作栏支持四级降级（简化文案 → 纯图标+HintLayer → 二级菜单），最多两排
///
/// 键盘：Esc 关闭（可配），打开时不自动聚焦按钮、无焦点外框描边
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
    this.tintedFooter,
    this.background,
    this.contentMaxHeight,
    this.maxWidth = defaultMaxWidth,
    this.showCloseButton,
    this.closeOnEsc = true,
    this.returnBoolFromStyle = false,
  });

  /// 卡片默认最大宽度；窄屏会被屏幕内衬收窄
  static const double defaultMaxWidth = 420;

  /// 自动启用 `sunken` 色面底条的内容高度阈值
  static const double tintedFooterHeightThreshold = 140;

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
  static const Key moreActionsButtonKey = ValueKey('cuDialogMoreActions');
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

  /// 是否使用 `sunken` 色面分隔底部操作栏；为 null 时根据内容高度自动判定（> 140px 启用）
  final bool? tintedFooter;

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

  static BuildContext _resolveRootContext(BuildContext? context) {
    final resolved = PageKeyProvider.shellKey.currentContext ?? context;
    if (resolved == null) {
      throw StateError('Context没有找到，请提供Context或在AppShell中使用');
    }
    return resolved;
  }

  /// 弹出布尔确认对话框，返回 true = 点了主 / 危险动作
  ///
  /// [context] 可传 null，默认从 [PageKeyProvider.shellKey] 解析全局最顶层上下文并挂载到 root Navigator；
  /// [barrierDismissible] 为空时按种类取默认：危险种类不响应点遮罩
  static Future<bool> show(
    BuildContext? context, {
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
    bool? tintedFooter,
  }) async {
    assert(
      kind != CuDialogKind.customBackground || background != null,
      'customBackground 种类要传 background',
    );
    assert(
      actions == null || actions.isNotEmpty,
      'actions 为空时没有可键盘操作的动作；要单按钮就传一个',
    );
    final resolvedContext = _resolveRootContext(context);
    final navigator = Navigator.of(resolvedContext, rootNavigator: true);
    final dismissible = barrierDismissible ?? kind != CuDialogKind.warning;
    final route = _CuDialogRoute<bool>(
      barrierColor: cuSkinOf(resolvedContext).barrier,
      barrierDismissible: dismissible,
      barrierLabel: dismissible
          ? MaterialLocalizations.of(resolvedContext).modalBarrierDismissLabel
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
        tintedFooter: tintedFooter,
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
    BuildContext? context, {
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
    bool? tintedFooter,
  }) {
    assert(
      kind != CuDialogKind.customBackground || background != null,
      'customBackground 种类要传 background',
    );
    assert(
      actions == null || actions.isNotEmpty,
      'actions 为空时没有可键盘操作的动作；要单按钮就传一个',
    );
    final resolvedContext = _resolveRootContext(context);
    final navigator = Navigator.of(resolvedContext, rootNavigator: true);
    final dismissible = barrierDismissible ?? kind != CuDialogKind.warning;
    final route = _CuDialogRoute<T>(
      barrierColor: cuSkinOf(resolvedContext).barrier,
      barrierDismissible: dismissible,
      barrierLabel: dismissible
          ? MaterialLocalizations.of(resolvedContext).modalBarrierDismissLabel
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
        tintedFooter: tintedFooter,
        background: background,
        contentMaxHeight: contentMaxHeight,
        maxWidth: maxWidth,
        showCloseButton: showCloseButton,
        closeOnEsc: closeOnEsc,
      ),
    );
    return navigator.push<T>(route);
  }

  /// 弹出自定义面板 / 复杂表单对话框，复用 Copper 对话框外壳、动画、Esc 闭环与
  /// 桌面关闭按钮；[builder] 内可直接调用 `Navigator.of(context).pop<T>(result)`。
  ///
  /// 仅当传入 [footerBuilder]、[actions] 或 [leadingAction] 时渲染底部操作栏。
  static Future<T?> showPanel<T>(
    BuildContext? context, {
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
    bool? tintedFooter,
  }) {
    assert(
      kind != CuDialogKind.customBackground || background != null,
      'customBackground 种类要传 background',
    );
    final hasFooter =
        footerBuilder != null || actions != null || leadingAction != null;
    final resolvedContext = _resolveRootContext(context);
    final navigator = Navigator.of(resolvedContext, rootNavigator: true);
    final dismissible = barrierDismissible ?? kind != CuDialogKind.warning;
    final route = _CuDialogRoute<T>(
      barrierColor: cuSkinOf(resolvedContext).barrier,
      barrierDismissible: dismissible,
      barrierLabel: dismissible
          ? MaterialLocalizations.of(resolvedContext).modalBarrierDismissLabel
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
        tintedFooter: tintedFooter,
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
  bool _closing = false;
  late bool _measuredTintedFooter;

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

  bool get _effectiveTintedFooter =>
      widget.tintedFooter ?? _measuredTintedFooter;

  @override
  void initState() {
    super.initState();
    _measuredTintedFooter = _estimateTintedFooter();
  }

  @override
  void didUpdateWidget(covariant CuDialog<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tintedFooter != oldWidget.tintedFooter ||
        widget.message != oldWidget.message ||
        widget.content != oldWidget.content ||
        widget.bodyBuilder != oldWidget.bodyBuilder) {
      _measuredTintedFooter = _estimateTintedFooter();
    }
  }

  bool _estimateTintedFooter() {
    if (widget.tintedFooter != null) return widget.tintedFooter!;
    if (widget.content != null || widget.bodyBuilder != null) return true;
    final message = widget.message;
    if (message != null && message.length > 120) return true;
    return false;
  }

  void _onContentSizeChanged(Size size) {
    if (widget.tintedFooter != null) return;
    final next = size.height > CuDialog.tintedFooterHeightThreshold;
    if (next != _measuredTintedFooter && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && next != _measuredTintedFooter) {
          setState(() => _measuredTintedFooter = next);
        }
      });
    }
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
        child: FocusScope(
          autofocus: true,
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
      child: _MeasureSize(
        onChange: _onContentSizeChanged,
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
      ),
    );
  }

  Widget _buildActionsBar(BuildContext context, TemplateSkin skin) {
    final tinted = _effectiveTintedFooter;
    final barColor = tinted
        ? (widget.background == null
              ? skin.sunken
              : skin.sunken.withAlpha((0.88 * 255).round()))
        : (widget.background == null ? skin.surface : Colors.transparent);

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

  static const double _iconOnlyWidth = 36.0;

  double _measureButtonWidth(BuildContext context, String label) {
    final baseStyle = Theme.of(context).textTheme.bodyMedium;
    final textStyle = (baseStyle ?? const TextStyle()).merge(
      TemplateType.item.copyWith(fontWeight: FontWeight.w600),
    );
    final painter = TextPainter(
      text: TextSpan(text: label, style: textStyle),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    // TemplateButton: 水平内边距 16*2 + 图标 18 + 间距 8 + 文字 + 2px 余量
    return TemplateSpace.lg * 2 + 18 + TemplateSpace.sm + painter.width + 2;
  }

  int _countWrapRows(List<double> widths, double maxWidth, double spacing) {
    if (widths.isEmpty) return 0;
    var rows = 1;
    var lineWidth = 0.0;
    for (final w in widths) {
      final itemW = math.min(w, maxWidth);
      if (lineWidth == 0) {
        lineWidth = itemW;
      } else if (lineWidth + spacing + itemW <= maxWidth) {
        lineWidth += spacing + itemW;
      } else {
        rows++;
        lineWidth = itemW;
      }
    }
    return rows;
  }

  double _singleLineWidth(List<double> widths, double spacing) {
    if (widths.isEmpty) return 0;
    var total = 0.0;
    for (var i = 0; i < widths.length; i++) {
      if (i > 0) total += spacing;
      total += widths[i];
    }
    return total;
  }

  /// 确保视觉上最多只有 1 个 primary/danger 实心主按钮
  List<CuDialogActionStyle> _resolveVisualStyles(
    List<CuDialogAction<T>> actions,
  ) {
    final styles = [for (final a in actions) a.style];
    var lastPrimaryIndex = -1;
    for (var i = 0; i < styles.length; i++) {
      if (styles[i] != CuDialogActionStyle.secondary) {
        lastPrimaryIndex = i;
      }
    }
    for (var i = 0; i < styles.length; i++) {
      if (i != lastPrimaryIndex && styles[i] != CuDialogActionStyle.secondary) {
        styles[i] = CuDialogActionStyle.secondary;
      }
    }
    return styles;
  }

  Widget _buildActionButtons(BuildContext context, TemplateSkin skin) {
    final actions = _resolveActions(context);
    final visualStyles = _resolveVisualStyles(actions);
    final leading = widget.leadingAction;
    const spacing = TemplateSpace.sm;

    return LayoutBuilder(
      key: CuDialog.actionsAreaKey,
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : widget.maxWidth;

        List<_ActionRenderSpec<T>> buildSpecs({
          required bool useShortLabel,
          required bool allowIconOnly,
        }) {
          return [
            for (var i = 0; i < actions.length; i++)
              _makeSpec(
                context,
                action: actions[i],
                visualStyle: visualStyles[i],
                useShortLabel: useShortLabel,
                allowIconOnly: allowIconOnly,
              ),
          ];
        }

        bool fitsWithoutMenu(
          _ActionRenderSpec<T>? leadingSpec,
          List<_ActionRenderSpec<T>> rightSpecs,
        ) {
          final rightWidths = [for (final s in rightSpecs) s.width];
          if (leadingSpec == null) {
            return _countWrapRows(rightWidths, maxWidth, spacing) <= 2;
          }
          final rightSingle = _singleLineWidth(rightWidths, spacing);
          if (leadingSpec.width + spacing + rightSingle <= maxWidth) {
            return true;
          }
          return leadingSpec.width <= maxWidth &&
              _countWrapRows(rightWidths, maxWidth, spacing) <= 1;
        }

        // 四级降级①：完整文案
        var leadingSpec = leading == null
            ? null
            : _makeSpec(
                context,
                action: leading,
                visualStyle: CuDialogActionStyle.secondary,
                useShortLabel: false,
                allowIconOnly: false,
                isLeading: true,
              );
        var rightSpecs = buildSpecs(useShortLabel: false, allowIconOnly: false);

        if (!fitsWithoutMenu(leadingSpec, rightSpecs)) {
          // 四级降级①：简化文案 shortLabel
          leadingSpec = leading == null
              ? null
              : _makeSpec(
                  context,
                  action: leading,
                  visualStyle: CuDialogActionStyle.secondary,
                  useShortLabel: true,
                  allowIconOnly: false,
                  isLeading: true,
                );
          rightSpecs = buildSpecs(useShortLabel: true, allowIconOnly: false);
        }

        if (!fitsWithoutMenu(leadingSpec, rightSpecs)) {
          // 四级降级②：纯图标 + HintLayer
          leadingSpec = leading == null
              ? null
              : _makeSpec(
                  context,
                  action: leading,
                  visualStyle: CuDialogActionStyle.secondary,
                  useShortLabel: true,
                  allowIconOnly: true,
                  isLeading: true,
                );
          rightSpecs = buildSpecs(useShortLabel: true, allowIconOnly: true);
        }

        if (fitsWithoutMenu(leadingSpec, rightSpecs)) {
          return _buildStandardLayout(
            skin: skin,
            maxWidth: maxWidth,
            spacing: spacing,
            leadingSpec: leadingSpec,
            rightSpecs: rightSpecs,
          );
        }

        // 四级降级③：多余次要动作收入 CuMenuButton「更多」，硬底线 <= 2 排
        final allSpecs = [
          ...rightSpecs,
          ?leadingSpec,
        ];
        final primaryIndex = allSpecs.lastIndexWhere(
          (s) => s.visualStyle != CuDialogActionStyle.secondary,
        );
        final primarySpec = primaryIndex >= 0
            ? allSpecs[primaryIndex]
            : allSpecs.last;
        final secondarySpecs = [
          for (var i = 0; i < allSpecs.length; i++)
            if (allSpecs[i] != primarySpec) allSpecs[i],
        ];

        final kept = List<_ActionRenderSpec<T>>.of(secondarySpecs);
        final folded = <_ActionRenderSpec<T>>[];

        // 优先折叠排在后面的次要动作 / leadingAction，尽量保留最前面的「取消」
        while (kept.isNotEmpty) {
          folded.add(kept.removeLast());
          final widths = <double>[
            _iconOnlyWidth,
            for (final s in kept) s.width,
            primarySpec.width,
          ];
          if (_countWrapRows(widths, maxWidth, spacing) <= 2) {
            break;
          }
        }

        return Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: spacing,
            runSpacing: spacing,
            children: [
              CuMenuButton(
                key: CuDialog.moreActionsButtonKey,
                hint: '更多操作',
                items: [
                  for (final s in folded.reversed)
                    CuMenuItem(
                      label: s.action.label,
                      icon: s.action.icon,
                      danger: s.action.style == CuDialogActionStyle.danger,
                      onSelected: () => _activate(s.action),
                    ),
                ],
              ),
              for (final s in kept)
                _DialogActionButton<T>(
                  skin: skin,
                  spec: s,
                  onActivate: () => _activate(s.action),
                ),
              _DialogActionButton<T>(
                skin: skin,
                spec: primarySpec,
                onActivate: () => _activate(primarySpec.action),
              ),
            ],
          ),
        );
      },
    );
  }

  _ActionRenderSpec<T> _makeSpec(
    BuildContext context, {
    required CuDialogAction<T> action,
    required CuDialogActionStyle visualStyle,
    required bool useShortLabel,
    required bool allowIconOnly,
    bool isLeading = false,
  }) {
    final label = useShortLabel ? (action.shortLabel ?? action.label) : action.label;
    final iconOnly =
        allowIconOnly &&
        action.iconOnlyOnNarrow &&
        visualStyle == CuDialogActionStyle.secondary;
    final width = iconOnly
        ? _iconOnlyWidth
        : _measureButtonWidth(context, label);
    return _ActionRenderSpec<T>(
      action: action,
      visualStyle: visualStyle,
      label: label,
      iconOnly: iconOnly,
      isLeadingAuxiliary: isLeading,
      width: width,
    );
  }

  Widget _buildStandardLayout({
    required TemplateSkin skin,
    required double maxWidth,
    required double spacing,
    required _ActionRenderSpec<T>? leadingSpec,
    required List<_ActionRenderSpec<T>> rightSpecs,
  }) {
    final rightButtons = [
      for (final spec in rightSpecs)
        _DialogActionButton<T>(
          skin: skin,
          spec: spec,
          onActivate: () => _activate(spec.action),
        ),
    ];

    if (leadingSpec == null) {
      return Align(
        alignment: Alignment.centerRight,
        child: Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: spacing,
          runSpacing: spacing,
          children: rightButtons,
        ),
      );
    }

    final leadingButton = _DialogActionButton<T>(
      skin: skin,
      spec: leadingSpec,
      onActivate: () => _activate(leadingSpec.action),
    );
    final rightSingle = _singleLineWidth(
      [for (final s in rightSpecs) s.width],
      spacing,
    );
    final fitsOneRow = leadingSpec.width + spacing + rightSingle <= maxWidth;

    if (!fitsOneRow) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: spacing,
        children: [
          Align(alignment: Alignment.centerLeft, child: leadingButton),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: spacing,
              runSpacing: spacing,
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
        SizedBox(width: spacing),
        Expanded(
          child: Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: spacing,
            runSpacing: spacing,
            children: rightButtons,
          ),
        ),
      ],
    );
  }
}

class _ActionRenderSpec<T> {
  const _ActionRenderSpec({
    required this.action,
    required this.visualStyle,
    required this.label,
    required this.iconOnly,
    required this.isLeadingAuxiliary,
    required this.width,
  });

  final CuDialogAction<T> action;
  final CuDialogActionStyle visualStyle;
  final String label;
  final bool iconOnly;
  final bool isLeadingAuxiliary;
  final double width;
}

/// 动作按钮：复用 [CuButton]（危险走全红 solid），纯图标降级态复用 [CuIconButton] + [HintLayer]
class _DialogActionButton<T> extends StatelessWidget {
  const _DialogActionButton({
    required this.skin,
    required this.spec,
    required this.onActivate,
  });

  final TemplateSkin skin;
  final _ActionRenderSpec<T> spec;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    final action = spec.action;
    final enabled = action.enabled;
    final danger = spec.visualStyle == CuDialogActionStyle.danger;
    final solid = spec.visualStyle == CuDialogActionStyle.primary;
    final icon =
        action.icon ??
        switch (spec.visualStyle) {
          CuDialogActionStyle.secondary => Icons.close_rounded,
          CuDialogActionStyle.primary => Icons.check_rounded,
          CuDialogActionStyle.danger => Icons.delete_outline_rounded,
        };

    if (spec.iconOnly) {
      return CuIconButton(
        icon: icon,
        plain: true,
        size: 36,
        iconSize: 18,
        enabled: enabled,
        hint: action.hint ?? action.label,
        onTap: enabled ? onActivate : null,
      );
    }

    final button = CuButton(
      label: spec.label,
      icon: icon,
      kind: danger || solid
          ? CuButtonKind.solid
          : (spec.isLeadingAuxiliary ? CuButtonKind.quiet : CuButtonKind.plain),
      danger: danger,
      enabled: enabled,
      onTap: enabled ? onActivate : null,
    );

    final hintText = action.hint;
    if (hintText != null && hintText.isNotEmpty) {
      return HintLayer(hint: hintText, child: button);
    }
    return button;
  }
}

/// 测量内容区实际高度以自动决定底部操作栏是否使用 sunken 色面分隔
class _MeasureSize extends SingleChildRenderObjectWidget {
  const _MeasureSize({required this.onChange, required super.child});

  final ValueChanged<Size> onChange;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasureSize(onChange);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderMeasureSize renderObject,
  ) {
    renderObject.onChange = onChange;
  }
}

class _RenderMeasureSize extends RenderProxyBox {
  _RenderMeasureSize(this.onChange);

  ValueChanged<Size> onChange;
  Size? _oldSize;

  @override
  void performLayout() {
    super.performLayout();
    final newSize = child?.size ?? Size.zero;
    if (_oldSize != newSize) {
      _oldSize = newSize;
      onChange(newSize);
    }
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
