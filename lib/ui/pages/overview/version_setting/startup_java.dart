part of '../version_setting.dart';

/// 启动设置 Java 下拉：选项模型、头尾省略路径、类型标签与浮层面板

/// Java 下拉的一个选项：跟随系统 / 具体一份 Java
class _JavaChoice {
  const _JavaChoice({
    required this.path,
    required this.title,
    required this.type,
    required this.fullPath,
  });

  /// 记录形态路径（与 `_mindustry.java` 同形态）；空串 = 跟随系统
  final String path;

  /// 第一行：`Java 21.0.2` / `跟随系统` / `未知版本`
  final String title;

  /// 类型标签：JDK / JRE / 跟随系统；判断不了为 null
  final String? type;

  /// 完整可执行文件路径（悬停 / 下拉条目第二行展示）
  final String fullPath;

  bool get isFollowSystem => path.isEmpty;

  const _JavaChoice.followSystem()
    : path = '',
      title = '跟随系统',
      type = null,
      fullPath = '';

  factory _JavaChoice.of(JavaInfo java) {
    final full = java.resolvedPath;
    return _JavaChoice(
      path: java.path,
      title: _javaVersionText(full, java.version),
      type: _javaTypeLabel(full),
      fullPath: full,
    );
  }
}

/// 移动端：只显示第一行（版本号 + 类型），不显示路径行、悬停也不出现
bool get _javaShowPathRow {
  if (kIsWeb) return false;
  return defaultTargetPlatform != TargetPlatform.android &&
      defaultTargetPlatform != TargetPlatform.iOS;
}

String _javaVersionText(String resolvedPath, int? major) {
  // 路径里常带完整版本（temurin-21.0.2+13 / jdk-21.0.2 / jre1.8.0_402）；
  // 拿不到就回落到主版本号。补丁号 `_402` 也保留，避免 8u 系列丢信息
  final match = RegExp(r'(\d+\.\d+(?:\.\d+)?(?:_\d+)?)').firstMatch(resolvedPath);
  if (match != null) return 'Java ${match.group(1)}';
  if (major != null) return 'Java $major';
  return '未知版本';
}

/// 类型判断：只按路径能确定的信息判断，判断不了返回 null（只显示版本号）
String? _javaTypeLabel(String resolvedPath) {
  final lower = resolvedPath.toLowerCase().replaceAll(r'\', '/');
  final segments = lower.split('/');
  final hasJre = segments.any(
    (s) => s == 'jre' || s.startsWith('jre-') || RegExp(r'^jre\d').hasMatch(s),
  );
  final hasJdk =
      lower.contains('jdk') ||
      segments.any((s) => s.startsWith('jdk')) ||
      lower.contains('temurin') ||
      lower.contains('adoptium') ||
      lower.contains('zulu') ||
      lower.contains('corretto') ||
      lower.contains('liberica') ||
      lower.contains('graalvm');
  if (hasJre && !hasJdk) return 'JRE';
  if (hasJdk) return 'JDK';
  return null;
}

/// 头尾省略：保留开头与结尾（文件名 / 盘符都在），中间用单个省略号
String _middleEllipsis(
  String text,
  TextStyle style,
  double maxWidth,
  TextScaler textScaler,
) {
  if (text.isEmpty) return text;
  double widthOf(String value) {
    final painter = TextPainter(
      text: TextSpan(text: value, style: style),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  if (maxWidth <= 0 || widthOf(text) <= maxWidth) return text;
  const ellipsis = '…';

  // 尾部优先保住文件名；放得下就连上一级目录（bin\\java.exe）一起保留
  final separators = <int>[
    for (var i = 0; i < text.length; i++)
      if (text[i] == r'\' || text[i] == '/') i,
  ];
  final basenameIndex = separators.isEmpty ? -1 : separators.last;
  var tail = basenameIndex >= 0 ? text.substring(basenameIndex + 1) : text;
  if (separators.length >= 2) {
    final withParent = text.substring(separators[separators.length - 2] + 1);
    if (widthOf('$ellipsis$withParent') <= maxWidth * 0.65) {
      tail = withParent;
    }
  }
  if (tail.isEmpty) tail = text.substring(text.length - 1);

  var best = '$ellipsis$tail';
  var lo = 1;
  var hi = text.length - tail.length - 1;
  while (lo <= hi) {
    final head = (lo + hi) ~/ 2;
    final candidate = '${text.substring(0, head)}$ellipsis$tail';
    if (widthOf(candidate) <= maxWidth) {
      best = candidate;
      lo = head + 1;
    } else {
      hi = head - 1;
    }
  }
  return best;
}

/// 单行头尾省略文本（宽度由 LayoutBuilder 量）
class _MiddleEllipsisText extends StatelessWidget {
  const _MiddleEllipsisText(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveStyle = style ?? DefaultTextStyle.of(context).style;
        final content = _middleEllipsis(
          text,
          effectiveStyle,
          constraints.maxWidth,
          MediaQuery.textScalerOf(context),
        );
        return Text(
          content,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.clip,
          style: effectiveStyle,
        );
      },
    );
  }
}

/// 类型标签（JDK / JRE）：小胶囊，不抢第一行版本号
class _JavaTypeChip extends StatelessWidget {
  const _JavaTypeChip(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: colors.lowBackgroundOnCard,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: textTheme.labelSmall?.copyWith(color: colors.itemSecondary),
      ),
    );
  }
}

/// 游戏 Java 下拉：头部两行（版本号 + 类型 / 路径），移动端只第一行
///
/// 菜单是锚在头部下方的 [PopupOverlay] 浮层：不参与正文布局，打开不会撑高
/// 所在行 / 卡片；点外部、Esc、鼠标滚轮或页面滚动（锚点位移）会自动收起；
/// 条目也是两行：第一行版本号 + 类型标签，第二行路径（桌面）+ 悬停完整路径
class _JavaSelectField extends StatefulWidget {
  const _JavaSelectField({
    super.key,
    required this.choices,
    required this.value,
    required this.onChanged,
  });

  final List<_JavaChoice> choices;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  State<_JavaSelectField> createState() => _JavaSelectFieldState();
}

class _JavaSelectFieldState extends State<_JavaSelectField> {
  @override
  void dispose() {
    super.dispose();
  }
  final PopupOverlayController _controller = PopupOverlayController();
  bool _open = false;

  _JavaChoice get _selected => widget.choices.firstWhere(
    (choice) => choice.path == (widget.value ?? ''),
    orElse: () => widget.choices.first,
  );

  void _toggle() {
    if (_open) {
      _close();
    } else {
      _openMenu();
    }
  }

  void _openMenu() {
    if (_open) return;
    setState(() => _open = true);
    _controller.open();
  }

  void _close() {
    if (!_open) return;
    setState(() => _open = false);
    _controller.dismiss();
  }

  void _pick(_JavaChoice choice) {
    _close();
    widget.onChanged(choice.isFollowSystem ? null : choice.path);
  }

  Widget _buildMenu(BuildContext context, double anchorWidth) {
    final colors = AppColors.of(context);
    return Material(
      type: MaterialType.transparency,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 320),
        child: Container(
          key: const ValueKey('version-setting-java-menu'),
          width: anchorWidth,
          decoration: BoxDecoration(
            color: colors.cardBackground,
            borderRadius: AppRadius.panelShape,
            border: Border.all(
              color: colors.border,
              width: AppBorderWidth.hairline,
            ),
            boxShadow: [
              BoxShadow(
                color: colors.shadow,
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          padding: const EdgeInsets.all(AppSpacing.tight),
          child: CuSingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 2,
              children: [
                for (var i = 0; i < widget.choices.length; i++)
                  _buildOption(i),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOption(int index) {
    final colors = AppColors.of(context);
    final choice = widget.choices[index];
    final selected = choice.path == _selected.path;
    return CuPressable(
      key: ValueKey('version-setting-java-option-$index'),
      backgroundColor: selected
          ? colors.interactive.withAlpha(28)
          : Colors.transparent,
      hoverColor: colors.highBackgroundOnCard,
      borderRadius: BorderRadius.circular(AppRadius.control),
      onTap: () => _pick(choice),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.related,
        vertical: AppSpacing.tight,
      ),
      child: _JavaOptionItem(
        choice: choice,
        showPath: _javaShowPathRow,
        selected: selected,
      ),
    );
  }

  Widget _menuAnimation(
    BuildContext context,
    Animation<double> animation,
    Widget child,
    PopupOverlayPlacement? placement,
  ) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final t = Curves.easeOutCubic.transform(animation.value.clamp(0.0, 1.0));
        return Opacity(
          opacity: t,
          child: Transform.scale(
            scaleY: t,
            alignment: Alignment.topCenter,
            child: child,
          ),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopupOverlay(
      controller: _controller,
      animation: _menuAnimation,
      positionDelegate: const _JavaMenuPositionDelegate(gap: 4),
      animationDuration: const Duration(milliseconds: 160),
      dismissOnScrollOutside: true,
      onDismissStart: () {
        if (mounted && _open) setState(() => _open = false);
      },
      onClose: () {
        if (mounted && _open) setState(() => _open = false);
      },
      overlayChildBuilder: (context, anchorRect) =>
          _buildMenu(context, anchorRect.width),
      child: _JavaSelectHead(
        choice: _selected,
        expanded: _open,
        showPath: _javaShowPathRow,
        onTap: _toggle,
      ),
    );
  }
}

/// Java 菜单定位：优先在头部下方展开，放不下翻到上方；宽度对齐头部
class _JavaMenuPositionDelegate extends PopupOverlayPositionDelegate {
  const _JavaMenuPositionDelegate({required this.gap});

  final double gap;

  @override
  Offset getPosition({
    required Rect anchorRect,
    required Offset? position,
    required Size overlaySize,
    required Size childSize,
    required EdgeInsets padding,
  }) {
    var top = anchorRect.bottom + gap;
    if (top + childSize.height > overlaySize.height - padding.bottom) {
      final above = anchorRect.top - gap - childSize.height;
      if (above >= padding.top) top = above;
    }
    top = top
        .clamp(
          padding.top,
          max(
            padding.top,
            overlaySize.height - padding.bottom - childSize.height,
          ),
        )
        .toDouble();
    final left = anchorRect.left
        .clamp(
          padding.left,
          max(
            padding.left,
            overlaySize.width - padding.right - childSize.width,
          ),
        )
        .toDouble();
    return Offset(left, top);
  }

  @override
  bool shouldReposition(PopupOverlayPositionDelegate oldDelegate) =>
      oldDelegate is! _JavaMenuPositionDelegate || oldDelegate.gap != gap;
}
class _JavaSelectHead extends StatefulWidget {
  const _JavaSelectHead({
    required this.choice,
    required this.expanded,
    required this.showPath,
    required this.onTap,
  });

  final _JavaChoice choice;
  final bool expanded;
  final bool showPath;
  final VoidCallback onTap;

  @override
  State<_JavaSelectHead> createState() => _JavaSelectHeadState();
}

class _JavaSelectHeadState extends State<_JavaSelectHead> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final showPath = widget.showPath && widget.choice.fullPath.isNotEmpty;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          key: const ValueKey('version-setting-java-head'),
          duration: const Duration(milliseconds: 140),
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.group,
            vertical: showPath ? 6 : 7,
          ),
          decoration: BoxDecoration(
            color: widget.expanded
                ? colors.lowBackgroundOnCard
                : _hover
                ? colors.highBackgroundOnCard
                : colors.lowBackgroundOnCard,
            borderRadius: BorderRadius.circular(AppRadius.control),
            border: Border.all(
              color: widget.expanded ? colors.interactive : colors.border,
              width: AppBorderWidth.hairline,
            ),
          ),
          child: Row(
            spacing: AppSpacing.related,
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Row(
                      spacing: AppSpacing.tight,
                      children: [
                        Flexible(
                          child: Text(
                            widget.choice.title,
                            key: const ValueKey('version-setting-java-title'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium?.copyWith(
                              color: colors.itemPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (widget.choice.type != null)
                          _JavaTypeChip(
                            widget.choice.type!,
                            key: const ValueKey('version-setting-java-type'),
                          ),
                      ],
                    ),
                    if (showPath)
                      HintLayer(
                        hint: widget.choice.fullPath,
                        child: _MiddleEllipsisText(
                          widget.choice.fullPath,
                          key: const ValueKey('version-setting-java-path'),
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.itemHint,
                          ),
                        ),
                      )
                    else
                      const SizedBox.shrink(),
                  ],
                ),
              ),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: AppIconSize.inline,
                color: colors.itemHint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 下拉菜单条目：两行（版本号 + 类型 / 路径），路径只在桌面显示
class _JavaOptionItem extends StatelessWidget {
  const _JavaOptionItem({
    required this.choice,
    required this.showPath,
    this.selected = false,
  });

  final _JavaChoice choice;
  final bool showPath;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final showPath = this.showPath && choice.fullPath.isNotEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 1,
      children: [
        Row(
          spacing: AppSpacing.tight,
          children: [
            Flexible(
              child: Text(
                choice.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium?.copyWith(
                  color: selected ? colors.interactive : colors.itemPrimary,
                  fontWeight: selected ? FontWeight.w600 : null,
                ),
              ),
            ),
            if (choice.type != null) _JavaTypeChip(choice.type!),
          ],
        ),
        if (showPath)
          HintLayer(
            hint: choice.fullPath,
            child: _MiddleEllipsisText(
              choice.fullPath,
              style: textTheme.bodySmall?.copyWith(color: colors.itemHint),
            ),
          )
        else
          const SizedBox.shrink(),
      ],
    );
  }
}
