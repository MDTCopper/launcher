import 'package:copper_launcher/ui/components/core/cu_button.dart';
import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/context_menu/context_menu_host.dart';
import 'package:copper_launcher/ui/theme/app_colors.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';

/// 输入法上方那条全局辅助输入条
///
/// 启动器在 Android 上不让输入法改动自己的尺寸，输入改由这条承接：
/// 哪个输入框聚焦，条里显示的就是哪个框的内容，在条里打字等于在那个框里打字
/// 条浮在键盘上沿，原输入框被键盘盖住也能看清自己在输什么；
/// 原输入框的标签 / 占位提示 / 校验错误也会带动画浮在辅助条上方，输入时实时反馈
class AuxiliaryInputBar extends StatefulWidget {
  const AuxiliaryInputBar({super.key, required this.child});

  final Widget child;

  /// 密码框与只读框不接管：前者的内容不能镜像到这条公开的条上
  static bool accepts(EditableTextState state) =>
      !state.widget.obscureText && !state.widget.readOnly;

  @override
  State<AuxiliaryInputBar> createState() => _AuxiliaryInputBarState();
}

/// 被接管输入框的提示元信息
typedef _FieldMeta = ({
  String? label,
  String hint,
  String? error,
  int? maxLength,
});

const _FieldMeta _emptyMeta = (
  label: null,
  hint: '',
  error: null,
  maxLength: null,
);

/// 条的显隐、落点与提示元信息：接管到了输入框、且输入法真在屏上时才浮出来
typedef _BarState = ({bool visible, double keyboardInset, _FieldMeta meta});

class _AuxiliaryInputBarState extends State<AuxiliaryInputBar> {
  final inputController = TextEditingController();
  final inputFocusNode = FocusNode(debugLabel: '辅助输入条');

  final barState = ValueNotifier<_BarState>((
    visible: false,
    keyboardInset: 0,
    meta: _emptyMeta,
  ));

  /// 收起 / 弹出的动画时长
  static const barAnimationDuration = Duration(milliseconds: 180);

  /// 提示条出现 / 切换 / 收起的动画时长
  static const promptAnimationDuration = Duration(milliseconds: 180);

  /// 当前接管的输入框
  EditableTextState? holder;

  /// 双向同步的互触发保护：两边写的是同一份内容，回调会互相触发
  bool syncing = false;

  /// 焦点或元信息可能在 build / dispose 途中变化，刷新统一挪到帧后
  bool refreshScheduled = false;

  /// 上一帧条是不是可见：用来抓「键盘被系统收起」那一瞬
  bool wasVisible = false;

  /// 条要浮在 navigator 之上（弹窗里的输入框也得接管），
  /// 而 EditableText 的选区把手 / 菜单要一个 Overlay 祖先，
  /// 所以自带一个只装这条的 Overlay，挂在 navigator 的旁边而不是里面
  late final OverlayEntry barEntry = OverlayEntry(builder: _buildBarHost);

  /// 条这份 Overlay：菜单要提到这一层（应用自己的 Overlay 在条下面，会被盖住）
  final barOverlayKey = GlobalKey<OverlayState>();

  /// 量条的高度，登记给菜单当底部禁区
  final barKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_handleFocusChanged);
    CuTextField.metadataRevision.addListener(_handleMetadataChanged);
    inputController.addListener(_pushToHolder);
    ContextMenuHost.overlayResolver = _resolveOverlay;
    _handleFocusChanged();
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_handleFocusChanged);
    CuTextField.metadataRevision.removeListener(_handleMetadataChanged);
    if (ContextMenuHost.overlayResolver == _resolveOverlay) {
      ContextMenuHost.overlayResolver = null;
    }
    ContextMenuHost.bottomObstruction.value = 0;
    _detachHolder();
    inputController.dispose();
    inputFocusNode.dispose();
    barState.dispose();
    super.dispose();
  }

  OverlayState? _resolveOverlay(BuildContext context) =>
      barOverlayKey.currentState ?? Overlay.of(context, rootOverlay: true);

  /// 把「条占住的底部高度」登记给菜单，键盘收起时清 0
  void _schedulePublishObstruction() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = barKey.currentContext?.findRenderObject();
      final height = box is RenderBox && box.hasSize ? box.size.height : 0.0;
      ContextMenuHost.bottomObstruction.value = barState.value.visible
          ? height
          : 0;
    });
  }

  /// 接管对象已经销毁时拿不到内容，别去碰它那份控制器
  TextEditingController? get holderController =>
      holder != null && holder!.mounted ? holder!.widget.controller : null;

  /// 读取被接管输入框的标签 / 占位提示 / 校验错误 / 字数上限
  _FieldMeta _readHolderMeta() {
    final active = holder;
    if (active == null || !active.mounted) return _emptyMeta;

    final cuField = active.context.findAncestorWidgetOfExactType<CuTextField>();
    if (cuField != null) {
      return (
        label: cuField.label,
        hint: cuField.hint,
        error: cuField.error,
        maxLength: cuField.maxLength,
      );
    }

    final materialField = active.context
        .findAncestorWidgetOfExactType<TextField>();
    if (materialField != null) {
      final dec = materialField.decoration;
      final label = dec?.labelText;
      final hint = dec?.hintText ?? '';
      final error = dec?.errorText;
      final helper = dec?.helperText;
      return (
        label: (label != null && label.trim().isNotEmpty)
            ? label
            : (helper != null && helper.trim().isNotEmpty ? helper : null),
        hint: hint,
        error: error,
        maxLength: materialField.maxLength,
      );
    }

    return _emptyMeta;
  }

  // ── 接管 ──

  void _handleMetadataChanged() {
    if (holder == null) return;
    _scheduleRefresh();
  }

  void _handleFocusChanged() {
    // 条自己拿到焦点：接管对象不变，不然点条的那一瞬就丢目标了
    if (FocusManager.instance.primaryFocus == inputFocusNode) return;

    final next = _editableOf(FocusManager.instance.primaryFocus);
    if (next == holder) return;

    _detachHolder();
    holder = next;
    if (next != null) {
      next.widget.controller.addListener(_pullFromHolder);
      _pullFromHolder();
    }
    _scheduleRefresh();
  }

  EditableTextState? _editableOf(FocusNode? node) {
    final state = node?.context?.findAncestorStateOfType<EditableTextState>();
    return state != null && AuxiliaryInputBar.accepts(state) ? state : null;
  }

  void _detachHolder() {
    // removeListener 允许对已销毁的控制器调用，正好用来兜住「输入框先销毁」那一档
    holder?.widget.controller.removeListener(_pullFromHolder);
    holder = null;
  }

  // ── 双向同步 ──

  void _pullFromHolder() {
    if (syncing) return;
    final value = holderController?.value;
    if (value == null) return;

    syncing = true;
    inputController.value = value;
    syncing = false;
    _scheduleRefresh();
  }

  void _pushToHolder() {
    if (syncing) return;
    final controller = holderController;
    if (controller == null) return;

    syncing = true;
    // 组字范围只属于各自那条输入连接，别带给对方
    controller.value = inputController.value.copyWith(
      composing: TextRange.empty,
    );
    syncing = false;
    // 普通 TextField 校验变化不走 CuTextField.metadataRevision，帧后补一次元信息同步
    _scheduleRefresh();
  }

  // ── 交互 ──

  /// 收起输入：两边焦点一起放掉
  ///
  /// 只放条自己的不够 —— 原输入框还握着焦点时会自己把输入法再请求回来
  void _finish() => _releaseFocus();

  /// 放掉条与原输入框的焦点
  ///
  /// 键盘被系统收起（输入法自己的退出键 / 返回）时不放焦点的话，
  /// 条被摘掉那一刻焦点会甩回原输入框，输入法又被拉起来
  void _releaseFocus() {
    if (inputFocusNode.hasFocus) inputFocusNode.unfocus();
    final primary = FocusManager.instance.primaryFocus;
    if (primary != null && primary != inputFocusNode) primary.unfocus();
  }

  /// 键盘自己收起了：等这一帧走完再放焦点
  ///
  /// 现在放的话条还在树上、动画也还没播，放到帧后正好赶在条被摘掉之前
  void _scheduleFocusRelease() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _releaseFocus();
    });
  }

  void _scheduleRefresh() {
    if (refreshScheduled) return;
    refreshScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      refreshScheduled = false;
      if (mounted) setState(() {});
    });
  }

  // ── 构建 ──

  @override
  Widget build(BuildContext context) {
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    // 条只借键盘上方那块地方，启动器自己的布局一动不动
    final visible = holder != null && keyboardInset > 0;
    final meta = visible ? _readHolderMeta() : _emptyMeta;
    // 键盘被系统收起（输入法自己的退出键 / 返回）时，趁条还在树上先把焦点放掉
    if (wasVisible && !visible) _scheduleFocusRelease();
    wasVisible = visible;
    barState.value = (
      visible: visible,
      keyboardInset: keyboardInset,
      meta: meta,
    );
    if (visible) _schedulePublishObstruction();

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Positioned.fill(
          child: Overlay(key: barOverlayKey, initialEntries: [barEntry]),
        ),
      ],
    );
  }

  Widget _buildBarHost(BuildContext context) {
    return ValueListenableBuilder<_BarState>(
      valueListenable: barState,
      builder: (context, state, _) {
        // 用 AnimatedSwitcher 而不是直接换成 SizedBox：收起要滑下去、淡出去，
        // 而且退场那几帧条还挂在树上（焦点正好在这段时间里被放掉）
        final disableAnimations =
            MediaQuery.maybeDisableAnimationsOf(context) ?? false;
        return AnimatedSwitcher(
          duration: disableAnimations ? Duration.zero : barAnimationDuration,
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, 0.25),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
          child: state.visible
              ? Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: state.keyboardInset),
                    child: KeyedSubtree(
                      key: barKey,
                      child: _buildInputArea(
                        meta: state.meta,
                        disableAnimations: disableAnimations,
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        );
      },
    );
  }

  /// 辅助条整体：上方浮动提示条（带进出与切换动画）+ 下方输入条本体
  Widget _buildInputArea({
    required _FieldMeta meta,
    required bool disableAnimations,
  }) {
    final safe = MediaQuery.viewPaddingOf(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildPromptBanner(
          meta: meta,
          safe: safe,
          disableAnimations: disableAnimations,
        ),
        _buildInputBar(meta: meta, safe: safe),
      ],
    );
  }

  /// 浮在辅助输入条上方的提示语胶囊：展示原输入框的校验错误、标签或占位提示，带展开与文字切换动画
  Widget _buildPromptBanner({
    required _FieldMeta meta,
    required EdgeInsets safe,
    required bool disableAnimations,
  }) {
    final colors = AppColors.of(context);
    final skin = cuSkinOf(context);
    final error = meta.error?.trim();
    final hasError = error != null && error.isNotEmpty;
    final label = meta.label?.trim();
    final hint = meta.hint.trim();
    final promptText = hasError
        ? error
        : (label != null && label.isNotEmpty
              ? label
              : (hint.isNotEmpty ? hint : null));
    final hasContent = promptText != null || meta.maxLength != null;
    final duration = disableAnimations
        ? Duration.zero
        : promptAnimationDuration;

    final backgroundColor = hasError
        ? Color.alphaBlend(skin.danger.withAlpha(30), colors.cardBackground)
        : colors.cardBackground;
    final borderColor = hasError ? skin.danger.withAlpha(150) : colors.border;

    return AnimatedSize(
      duration: duration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.bottomCenter,
      child: AnimatedSwitcher(
        duration: duration,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.25),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        child: !hasContent
            ? const SizedBox.shrink(key: ValueKey('auxiliary_prompt_empty'))
            : Padding(
                key: const ValueKey('auxiliary_input_prompt'),
                padding: EdgeInsets.fromLTRB(
                  safe.left + AppSpacing.related,
                  0,
                  safe.right + AppSpacing.related,
                  AppSpacing.tight,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Material(
                    type: MaterialType.transparency,
                    child: AnimatedContainer(
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.related,
                        vertical: AppSpacing.inline + 2,
                      ),
                      decoration: BoxDecoration(
                        color: backgroundColor,
                        borderRadius: BorderRadius.circular(AppRadius.control),
                        border: Border.all(
                          color: borderColor,
                          width: AppBorderWidth.hairline,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: colors.shadow,
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: AppSpacing.tight,
                        children: [
                          Icon(
                            hasError ? CuIcons.error : CuIcons.info,
                            size: 14,
                            color: hasError
                                ? skin.dangerText
                                : skin.textTertiary,
                          ),
                          if (promptText != null)
                            Flexible(
                              child: AnimatedSwitcher(
                                duration: duration,
                                switchInCurve: Curves.easeOutCubic,
                                switchOutCurve: Curves.easeInCubic,
                                layoutBuilder:
                                    (currentChild, previousChildren) => Stack(
                                      alignment: Alignment.centerLeft,
                                      children: [
                                        ...previousChildren,
                                        ?currentChild,
                                      ],
                                    ),
                                transitionBuilder: (child, animation) =>
                                    FadeTransition(
                                      opacity: animation,
                                      child: SlideTransition(
                                        position: Tween<Offset>(
                                          begin: const Offset(0, 0.2),
                                          end: Offset.zero,
                                        ).animate(animation),
                                        child: child,
                                      ),
                                    ),
                                child: Text(
                                  promptText,
                                  key: ValueKey(
                                    '${hasError ? 'err' : 'hint'}_$promptText',
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: CuType.caption.copyWith(
                                    color: hasError
                                        ? skin.dangerText
                                        : skin.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          if (meta.maxLength != null)
                            ValueListenableBuilder<TextEditingValue>(
                              valueListenable: inputController,
                              builder: (context, value, _) => Text(
                                '${value.text.characters.length} / ${meta.maxLength}',
                                style: CuType.micro.copyWith(
                                  color: skin.textTertiary,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildInputBar({required _FieldMeta meta, required EdgeInsets safe}) {
    final colors = AppColors.of(context);

    return Material(
      animationDuration: Duration.zero,
      color: colors.cardBackground,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadius.panel),
      ),
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.panel),
          ),
          border: Border(
            top: BorderSide(
              color: colors.border,
              width: AppBorderWidth.hairline,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: colors.shadow,
              blurRadius: 12,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        padding: EdgeInsets.only(
          left: safe.left + AppSpacing.related,
          right: safe.right + AppSpacing.related,
          top: AppSpacing.tight,
          bottom: AppSpacing.tight,
        ),
        child: Row(
          spacing: AppSpacing.related,
          children: [
            Expanded(
              child: CuTextField(
                controller: inputController,
                focusNode: inputFocusNode,
                hint: meta.hint,
                error: meta.error,
                showFootNote: false,
                onSubmitted: (_) => _finish(),
              ),
            ),
            CuButton(
              label: (context.maybeL10n ?? AppL10n.current).commonDone,
              icon: CuIcons.check,
              kind: CuButtonKind.solid,
              onTap: _finish,
            ),
          ],
        ),
      ),
    );
  }
}
