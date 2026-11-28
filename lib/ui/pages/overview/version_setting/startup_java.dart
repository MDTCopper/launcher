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

/// 路径第二行：固定可用宽度做头尾省略（头部 / 选项共用同一份文字）
///
/// [CuSelect] 的第二行是纯文本（没有 LayoutBuilder），这里按控件宽度——桌面 300，
/// 扣掉头部内衬与箭头 / 选项内衬——取一个保守值，保证盘符开头与 java.exe 结尾保留
String _javaPathLine(
  String fullPath,
  TextStyle style,
  TextScaler textScaler,
) {
  return _middleEllipsis(fullPath, style, 236, textScaler);
}

/// 游戏 Java 下拉：直接用 [CuSelect]（项目标准下拉组件），不再自绘头部/面板
///
/// 两行内容走 CuSelect 的最小扩展：头部 [CuSelect.headSubtitle] /
/// [CuSelect.headHint]，选项 [CuSelectOption.subtitle] / [CuSelectOption.hint]；
/// 面板圆角 / 描边 / 阴影 / 行内衬 / 悬停 / 选中态全部是 CuSelect = DropdownLayer
/// 的标准口径，页面里不再直接使用 DropdownLayer。
/// 移动端不显示第二行与悬停提示（由这里按平台传 null 控制）。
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

  /// 第一行：版本号 +（判断得出时）类型
  String _labelOf(_JavaChoice choice) {
    final type = choice.type;
    return type == null ? choice.title : '${choice.title} · $type';
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final showPath = _javaShowPathRow;
    final pathStyle = DefaultTextStyle.of(
      context,
    ).style.merge(const TextStyle(fontSize: 12, height: 16 / 12));
    final textScaler = MediaQuery.textScalerOf(context);
    String? pathLine(_JavaChoice choice) {
      if (!showPath || choice.fullPath.isEmpty) return null;
      return _javaPathLine(choice.fullPath, pathStyle, textScaler);
    }

    return KeyedSubtree(
      key: const ValueKey('version-setting-java-head'),
      child: CuSelect<String>(
        expanded: true,
        value: selected.path,
        hint: '跟随系统',
        headSubtitle: pathLine(selected),
        headHint: showPath && selected.fullPath.isNotEmpty
            ? selected.fullPath
            : null,
        options: [
          for (final choice in choices)
            CuSelectOption<String>(
              value: choice.path,
              label: _labelOf(choice),
              subtitle: pathLine(choice),
              hint: showPath && choice.fullPath.isNotEmpty
                  ? choice.fullPath
                  : null,
            ),
        ],
        onChanged: (path) => onChanged(path.isEmpty ? null : path),
      ),
    );
  }
}
