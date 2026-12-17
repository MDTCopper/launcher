import 'dart:math' as math;

import 'package:copper_launcher/ui/components/core/cu_skin.dart';
import 'package:copper_launcher/ui/components/core/cu_text_field.dart';
import 'package:copper_launcher/ui/components/overlay_layer/dropdown_layer.dart';
import 'package:copper_launcher/ui/pages/design/template_skin.dart';
import 'package:copper_launcher/ui/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:copper_launcher/ui/theme/cu_icons.dart';
import 'package:copper_launcher/ui/l10n/l10n.dart';

/// 搜索下拉的选项：label 参与检索，[keywords] 放别名 / 缩写等额外检索词
class CuSearchSelectOption<T> {
  const CuSearchSelectOption({
    required this.value,
    required this.label,
    this.keywords = const <String>[],
    this.icon,
  });

  final T value;
  final String label;
  final List<String> keywords;
  final IconData? icon;
}

/// 搜索下拉：输入内容过滤条目，适合备选很多、需要搜索辅助选择的场景
///
/// 复用 [CuTextField] 作头部、[DropdownLayer] 作浮层与条目：
/// - 聚焦 / 输入即展开，菜单只显示前 [maxResults] 条
/// - [recommended] 里的值在未检索与检索后都优先排在最前
/// - 上下键移动指向、Enter 选中当前指向、Esc 收起（输入框保持焦点，边打边选）
/// - 没有匹配时显示 [emptyText]
class CuSearchSelect<T> extends StatefulWidget {
  const CuSearchSelect({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.recommended = const [],
    this.hint,
    this.emptyText,
    this.enabled = true,
    this.maxResults = 8,
    this.width = 240,
    this.focusNode,
  });

  final List<CuSearchSelectOption<T>> options;
  final T? value;
  final ValueChanged<T> onChanged;

  /// 推荐值的顺序；推荐项在检索前后都优先展示
  final List<T> recommended;

  final String? hint;
  final String? emptyText;
  final bool enabled;

  /// 结果数量上限：备选很多时只显示最相关的这些条
  final int maxResults;

  final double width;

  /// 输入框焦点；不给时内部自建
  final FocusNode? focusNode;

  @override
  State<CuSearchSelect<T>> createState() => _CuSearchSelectState<T>();
}

class _CuSearchSelectState<T> extends State<CuSearchSelect<T>> {
  final DropdownController<T> _dropdown = DropdownController<T>();
  late final TextEditingController _query = TextEditingController();
  late final FocusNode _focusNode =
      widget.focusNode ?? FocusNode(debugLabel: 'cuSearchSelect');
  late final bool _ownsFocusNode = widget.focusNode == null;

  @override
  void initState() {
    super.initState();
    _query.text = _labelOf(widget.value) ?? '';
    _focusNode.addListener(_handleFocusChanged);
  }

  @override
  void didUpdateWidget(covariant CuSearchSelect<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      final label = _labelOf(widget.value) ?? '';
      if (_query.text != label) {
        _query.value = TextEditingValue(
          text: label,
          selection: TextSelection.collapsed(offset: label.length),
        );
      }
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChanged);
    if (_ownsFocusNode) _focusNode.dispose();
    _query.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------
  // 交互
  // ------------------------------------------------------------------

  void _handleFocusChanged() {
    if (_focusNode.hasFocus) {
      _open();
    } else {
      _dropdown.close();
    }
  }

  void _open() {
    if (!widget.enabled || _dropdown.isExpanded) return;
    _dropdown.open();
    // 已选中时先全选：接着输入即替换，不会把旧 label 拼进检索词
    final label = _labelOf(widget.value);
    if (label != null && _query.text == label) {
      _query.selection = TextSelection(
        baseOffset: 0,
        extentOffset: label.length,
      );
    }
    setState(() {});
  }

  void _handleQueryChanged(String _) {
    setState(() {});
    if (!_dropdown.isExpanded) _dropdown.open();
  }

  void _handleArrow(int delta) {
    if (!widget.enabled) return;
    if (!_dropdown.isExpanded) _dropdown.open();
    _dropdown.moveActive(delta);
  }

  void _activateActive() {
    if (!widget.enabled || !_dropdown.isExpanded) return;
    _dropdown.activateActive();
  }

  void _onSelect(T value) {
    widget.onChanged(value);
    final label = _labelOf(value) ?? '';
    _query.value = TextEditingValue(
      text: label,
      selection: TextSelection(baseOffset: 0, extentOffset: label.length),
    );
    // 选完保持焦点，接着输入就覆盖
    _focusNode.requestFocus();
    setState(() {});
  }

  // ------------------------------------------------------------------
  // 过滤与排序
  // ------------------------------------------------------------------

  String? _labelOf(T? value) {
    if (value == null) return null;
    for (final option in widget.options) {
      if (option.value == value) return option.label;
    }
    return null;
  }

  /// 当前检索词：输入框里只剩已选 label 时按「空检索」处理
  String get _effectiveQuery {
    final text = _query.text.trim();
    if (text.isEmpty) return '';
    return text == _labelOf(widget.value) ? '' : text;
  }

  bool _matches(CuSearchSelectOption<T> option, String query) {
    final lower = query.toLowerCase();
    if (option.label.toLowerCase().contains(lower)) return true;
    return option.keywords.any((word) => word.toLowerCase().contains(lower));
  }

  /// 检索 + 推荐优先 + 数量上限
  List<CuSearchSelectOption<T>> _visibleOptions() {
    final query = _effectiveQuery;
    final matched = <CuSearchSelectOption<T>>[
      for (final option in widget.options)
        if (query.isEmpty || _matches(option, query)) option,
    ];
    final limit = math.max(1, widget.maxResults);
    final visible = <CuSearchSelectOption<T>>[];
    final picked = <T>{};
    // 推荐项按传进来的顺序排在最前
    for (final value in widget.recommended) {
      if (visible.length >= limit) break;
      final option = matched
          .where((item) => item.value == value)
          .firstOrNull;
      if (option == null || !picked.add(option.value)) continue;
      visible.add(option);
    }
    for (final option in matched) {
      if (visible.length >= limit) break;
      if (picked.contains(option.value)) continue;
      visible.add(option);
    }
    return visible;
  }

  // ------------------------------------------------------------------
  // Build
  // ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final skin = cuSkinOf(context);
    final visible = _visibleOptions();
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            _handleArrow(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
            _handleArrow(-1),
        const SingleActivator(LogicalKeyboardKey.enter): _activateActive,
        const SingleActivator(LogicalKeyboardKey.numpadEnter): _activateActive,
        const SingleActivator(LogicalKeyboardKey.escape): _dropdown.close,
      },
      child: DropdownLayer<T>(
        controller: _dropdown,
        takeMenuFocus: false,
        initialValue: widget.value,
        hintText: widget.hint ?? (context.maybeL10n ?? AppL10n.current).commonSearchEllipsis,
        onSelect: _onSelect,
        width: widget.width,
        menuHeight: (math.max(1, widget.maxResults) * 40.0).clamp(80.0, 280.0),
        options: [
          for (final option in visible)
            DropdownOption(
              value: option.value,
              label: option.label,
              leading: option.icon == null
                  ? null
                  : Icon(
                      option.icon,
                      size: AppIconSize.inline,
                      color: skin.textSecondary,
                    ),
            ),
        ],
        emptyWidget: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: TemplateSpace.sm,
            vertical: TemplateSpace.sm,
          ),
          child: Text(
            widget.emptyText ?? (context.maybeL10n ?? AppL10n.current).commonNoMatches,
            textAlign: TextAlign.center,
            style: TemplateType.caption.copyWith(color: skin.textTertiary),
          ),
        ),
        headBuilder: (context, controller) => SizedBox(
          width: widget.width,
          child: CuTextField(
            controller: _query,
            focusNode: _focusNode,
            hint: widget.hint ?? (context.maybeL10n ?? AppL10n.current).commonSearchEllipsis,
            enabled: widget.enabled,
            onChanged: _handleQueryChanged,
            onSubmitted: (_) => _activateActive(),
            onTap: _open,
            suffix: Icon(
              CuIcons.search,
              size: AppIconSize.inline,
              color: skin.textTertiary,
            ),
          ),
        ),
      ),
    );
  }
}
