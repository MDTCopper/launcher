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
/// 展开面板复用项目既有的 [DropdownLayer]（与版本选择页的排序下拉同一套定位逻辑）：
/// 优先在头部下方展开，下方空间不足自动翻到头部上方、锚点贴住头部顶边，
/// 宽度对齐头部；点外部 / Esc / 滚动页面收起也由它统一处理，不再自写定位代理。
/// 打开是浮层，不参与正文布局，不会撑高所在行 / 卡片。
/// 条目也是两行：第一行版本号 + 类型标签，第二行路径（桌面）+ 悬停完整路径
class _JavaSelectField extends StatelessWidget {
  const _JavaSelectField({
    super.key,
    required this.choices,
    required this.value,
    required this.onChanged,
  });

  final List<_JavaChoice> choices;
  final String? value;
  final ValueChanged<String?> onChanged;

  _JavaChoice get _selected => choices.firstWhere(
    (choice) => choice.path == (value ?? ''),
    orElse: () => choices.first,
  );

  @override
  Widget build(BuildContext context) {
    final selectedPath = value ?? '';
    return DropdownLayer<_JavaChoice>(
      initialValue: _selected,
      options: [
        for (var i = 0; i < choices.length; i++)
          DropdownOption(
            value: choices[i],
            label: choices[i].title,
            labelWidget: KeyedSubtree(
              key: ValueKey('version-setting-java-option-$i'),
              child: _JavaOptionItem(
                choice: choices[i],
                showPath: _javaShowPathRow,
                selected: choices[i].path == selectedPath,
              ),
            ),
          ),
      ],
      onSelect: (choice) =>
          onChanged(choice.isFollowSystem ? null : choice.path),
      // 与原来的自定义菜单同档上限；条目两行，320 内可完整展示
      menuHeight: 320,
      headBuilder: (context, controller) => _JavaSelectHead(
        choice: _selected,
        expanded: controller.isExpanded,
        showPath: _javaShowPathRow,
        onTap: () =>
            controller.isExpanded ? controller.close() : controller.open(),
      ),
    );
  }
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
