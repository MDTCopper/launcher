part of 'version_setting_page.dart';

/// 启动设置 Java 下拉：选项模型、头尾省略路径、类型标签与浮层面板

/// Java 下拉的一个选项：跟随系统 / 具体一份 Java
class _JavaChoice {
  const _JavaChoice({
    required this.path,
    required this.title,
    required this.type,
    required this.fullPath,
  });

  /// 记录形态路径（与 `_mindustry.java` 同形态）；空串 = 跟随全局，'auto' = 自动选择
  final String path;

  /// 第一行：`Java 21.0.2` / `跟随全局` / `自动选择` / `未知版本`
  final String title;

  /// 类型标签：JDK / JRE / 跟随全局；判断不了为 null
  final String? type;

  /// 完整可执行文件路径（悬停 / 下拉条目第二行展示）
  final String fullPath;

  bool get isFollowSystem => path.isEmpty;

  _JavaChoice.followSystem()
    : path = '',
      title = AppL10n.current.javaFollowGlobal,
      type = null,
      fullPath = '';

  _JavaChoice.auto()
    : path = 'auto',
      title = AppL10n.current.javaAutoSelect,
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
  return AppL10n.current.launchSettingJavaUnknown;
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

/// Java 类型标签：JDK / JRE（项目 CuBadge 口径，尺寸 / 语气按标签规范）
class _JavaTypeBadge extends StatelessWidget {
  const _JavaTypeBadge(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return CuBadge(label: label, tone: CuBadgeTone.neutral);
  }
}

/// 游戏 Java 下拉：直接用 [CuSelect]（项目标准下拉组件）
///
/// 第一行 = 版本号 + 类型标签（[CuBadge] 紧跟版本号，长版本号先省略、标签保留）；
/// 第二行 = 完整路径原样交给 CuSelect，由 `DropdownLayer` 按真实可用宽度动态决定
/// 是否省略（放得下显示完整路径，放不下才头尾省略并保留盘符 / java.exe）；悬停显示完整路径。
/// 移动端不显示第二行与悬停提示（只留版本号 + 标签）。
class _JavaSelectField extends StatelessWidget {
  const _JavaSelectField({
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

  /// 类型标签；跟随系统 / 判断不出类型时不贴标签（标题本身就是语义）
  Widget? _badgeOf(_JavaChoice choice) {
    final type = choice.type;
    return type == null ? null : _JavaTypeBadge(type);
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final showPath = _javaShowPathRow;
    return CuSelect<String>(
      expanded: true,
      value: selected.path,
      hint: (context.maybeL10n ?? AppL10n.current).javaFollowGlobal,
      headTrailing: _badgeOf(selected),
      headSubtitle: showPath && selected.fullPath.isNotEmpty
          ? selected.fullPath
          : null,
      headHint: showPath && selected.fullPath.isNotEmpty
          ? selected.fullPath
          : null,
      options: [
        for (final choice in choices)
          CuSelectOption<String>(
            value: choice.path,
            label: choice.title,
            labelTrailing: _badgeOf(choice),
            subtitle: showPath && choice.fullPath.isNotEmpty
                ? choice.fullPath
                : null,
            hint: showPath && choice.fullPath.isNotEmpty
                ? choice.fullPath
                : null,
          ),
      ],
      onChanged: (path) => onChanged(path.isEmpty ? null : path),
    );
  }
}
