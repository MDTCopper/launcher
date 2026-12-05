/// 启动参数解析、错误格式容错与安全风控检测（纯逻辑、零 UI 依赖）
///
/// 职责：
/// 1. 健壮分词：兼容空格、换行、制表符、全角空格、单/双引号包裹含空格值及反斜杠转义；
/// 2. 错误格式容错：安全忽略引号未闭合、空键（`-D=` / `-XX:`）、孤立非 `-` token、
///    悬空双 token 选项等残缺/非法参数并记入 [LaunchArgGuardResult.ignoredArgs]，避免拉起进程崩溃；
/// 3. 安全风控检测：识别高危 JVM 参数与命令注入特征，返回结构化 [LaunchArgRisk]。
class LaunchArgGuard {
  LaunchArgGuard._();

  /// 需要成对消费的常见双 token JVM 选项
  static const Set<String> twoTokenJvmOptions = {
    '--add-opens',
    '--add-exports',
    '--add-modules',
    '--add-reads',
    '-cp',
    '-classpath',
    '-p',
    '--module-path',
    '--patch-module',
    '--upgrade-module-path',
    '--limit-modules',
    '--enable-native-access',
  };

  /// 允许使用 `=` 连接值的模块化双 token JVM 选项
  static const Set<String> _equalsCapableTwoTokenOptions = {
    '--add-opens',
    '--add-exports',
    '--add-modules',
    '--add-reads',
    '--module-path',
    '--patch-module',
    '--upgrade-module-path',
    '--limit-modules',
    '--enable-native-access',
  };

  /// 合法路径列表选项（Windows 下路径分隔符允许包含 `;`）
  static const Set<String> _pathListPrefixes = {
    '-cp',
    '-classpath',
    '-p',
    '--module-path',
    '--upgrade-module-path',
    '-djava.library.path=',
  };

  static final RegExp _memoryArgPattern = RegExp(
    r'^-X(?:mx|ms|ss|mn)\d+[kKmMgG]?$',
  );
  static final RegExp _memoryArgPrefixPattern = RegExp(r'^-X(?:mx|ms|ss|mn)');
  static final RegExp _controlCharPattern = RegExp(r'[\r\n\x00]');
  static final RegExp _shellCommandSubPattern = RegExp(r'\$\([^)]*\)');
  static final RegExp _shellRedirectPattern = RegExp(
    r'(?:>>|2>&1|>/dev/|<\()',
  );

  /// 清洗并检测 JVM 参数文本
  static LaunchArgGuardResult guardJvmArgs(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return const LaunchArgGuardResult.empty();
    }
    return _guardJvmTokens(_tokenize(raw));
  }

  /// 清洗并检测已经拆好的 JVM 参数列表
  static LaunchArgGuardResult guardJvmArgList(List<String> args) {
    if (args.isEmpty) return const LaunchArgGuardResult.empty();
    final tokens = [
      for (final arg in args)
        if (arg.isNotEmpty) _ParsedToken(text: arg, raw: arg),
    ];
    return _guardJvmTokens(tokens);
  }

  /// 清洗并检测 Copper Loader 参数文本（按 `--key value` / `-flag` 容错）
  static LaunchArgGuardResult guardLoaderArgs(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return const LaunchArgGuardResult.empty();
    }
    return _guardOptionValueTokens(
      _tokenize(raw),
      source: LaunchArgSource.loader,
      allowJvmPrefixStrip: false,
    );
  }

  /// 清洗并检测 Android 桥附加参数文本
  static LaunchArgGuardResult guardBridgeArgs(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return const LaunchArgGuardResult.empty();
    }
    return _guardOptionValueTokens(
      _tokenize(raw),
      source: LaunchArgSource.bridge,
      allowJvmPrefixStrip: true,
    );
  }

  /// 一次性检查本次启动涉及的所有自定义参数区
  static LaunchArgInspection inspectAll({
    String? jvmParameter,
    String? loaderArgs,
    String? bridgeExtraArgs,
  }) {
    return LaunchArgInspection(
      jvm: guardJvmArgs(jvmParameter),
      loader: guardLoaderArgs(loaderArgs),
      bridge: guardBridgeArgs(bridgeExtraArgs),
    );
  }

  static LaunchArgGuardResult _guardJvmTokens(List<_ParsedToken> tokens) {
    final cleaned = <String>[];
    final ignored = <IgnoredLaunchArg>[];
    final risks = <LaunchArgRisk>[];

    var index = 0;
    while (index < tokens.length) {
      final token = tokens[index];
      if (token.errorReason != null) {
        ignored.add(
          IgnoredLaunchArg(
            arg: token.raw,
            reason: token.errorReason!,
            source: LaunchArgSource.jvm,
          ),
        );
        index++;
        continue;
      }

      final value = token.text;
      if (_controlCharPattern.hasMatch(value)) {
        ignored.add(
          IgnoredLaunchArg(
            arg: token.raw,
            reason: '参数包含非法控制字符',
            source: LaunchArgSource.jvm,
          ),
        );
        index++;
        continue;
      }

      if (!value.startsWith('-')) {
        ignored.add(
          IgnoredLaunchArg(
            arg: token.raw,
            reason: 'JVM 参数必须以 - 开头（孤立无效参数）',
            source: LaunchArgSource.jvm,
          ),
        );
        index++;
        continue;
      }

      // 常见双 token JVM 选项（如 --add-opens <v>、-cp <v>、--patch-module <v>）
      if (twoTokenJvmOptions.contains(value)) {
        if (index + 1 >= tokens.length) {
          ignored.add(
            IgnoredLaunchArg(
              arg: token.raw,
              reason: '选项缺少参数值',
              source: LaunchArgSource.jvm,
            ),
          );
          index++;
          continue;
        }
        final next = tokens[index + 1];
        if (next.errorReason != null || next.text.startsWith('-')) {
          ignored.add(
            IgnoredLaunchArg(
              arg: token.raw,
              reason: '选项缺少有效参数值',
              source: LaunchArgSource.jvm,
            ),
          );
          index++;
          continue;
        }
        if (_controlCharPattern.hasMatch(next.text)) {
          ignored.add(
            IgnoredLaunchArg(
              arg: '${token.raw} ${next.raw}',
              reason: '选项值包含非法控制字符',
              source: LaunchArgSource.jvm,
            ),
          );
          index += 2;
          continue;
        }

        cleaned.add(value);
        cleaned.add(next.text);
        final pairText = '$value ${next.text}';
        final risk = _detectJvmRisk(
          pairText,
          optionName: value,
          optionValue: next.text,
          source: LaunchArgSource.jvm,
        );
        if (risk != null) risks.add(risk);
        index += 2;
        continue;
      }

      // 校验单 token JVM 参数格式
      final invalidReason = _validateSingleJvmArg(value);
      if (invalidReason != null) {
        ignored.add(
          IgnoredLaunchArg(
            arg: token.raw,
            reason: invalidReason,
            source: LaunchArgSource.jvm,
          ),
        );
        index++;
        continue;
      }

      cleaned.add(value);
      final risk = _detectJvmRisk(
        value,
        optionName: _extractOptionName(value),
        optionValue: _extractOptionValue(value),
        source: LaunchArgSource.jvm,
      );
      if (risk != null) risks.add(risk);
      index++;
    }

    return LaunchArgGuardResult(
      args: List.unmodifiable(cleaned),
      ignoredArgs: List.unmodifiable(ignored),
      risks: List.unmodifiable(risks),
    );
  }

  static LaunchArgGuardResult _guardOptionValueTokens(
    List<_ParsedToken> tokens, {
    required LaunchArgSource source,
    required bool allowJvmPrefixStrip,
  }) {
    final cleaned = <String>[];
    final ignored = <IgnoredLaunchArg>[];
    final risks = <LaunchArgRisk>[];

    var index = 0;
    while (index < tokens.length) {
      final token = tokens[index];
      if (token.errorReason != null) {
        ignored.add(
          IgnoredLaunchArg(
            arg: token.raw,
            reason: token.errorReason!,
            source: source,
          ),
        );
        index++;
        continue;
      }

      final value = token.text;
      if (_controlCharPattern.hasMatch(value)) {
        ignored.add(
          IgnoredLaunchArg(
            arg: token.raw,
            reason: '参数包含非法控制字符',
            source: source,
          ),
        );
        index++;
        continue;
      }

      if (!value.startsWith('-')) {
        ignored.add(
          IgnoredLaunchArg(
            arg: token.raw,
            reason: '孤立无效参数（缺少选项名）',
            source: source,
          ),
        );
        index++;
        continue;
      }

      if (value == '-' || value == '--') {
        ignored.add(
          IgnoredLaunchArg(
            arg: token.raw,
            reason: '参数不完整（单独的 $value 会破坏参数边界）',
            source: source,
          ),
        );
        index++;
        continue;
      }

      if (value.startsWith('--=') || value.startsWith('-=')) {
        ignored.add(
          IgnoredLaunchArg(
            arg: token.raw,
            reason: '选项键名为空',
            source: source,
          ),
        );
        index++;
        continue;
      }

      cleaned.add(value);
      _maybeAddOptionRisk(
        value,
        source: source,
        allowJvmPrefixStrip: allowJvmPrefixStrip,
        risks: risks,
      );

      // 不带 `=` 的 `--key` / `-k` 可以跟一个非 `-` 值（如 `--mods-dir /path`）
      if (!value.contains('=') &&
          index + 1 < tokens.length &&
          tokens[index + 1].errorReason == null &&
          !tokens[index + 1].text.startsWith('-')) {
        final next = tokens[index + 1];
        if (_controlCharPattern.hasMatch(next.text)) {
          ignored.add(
            IgnoredLaunchArg(
              arg: next.raw,
              reason: '参数值包含非法控制字符',
              source: source,
            ),
          );
        } else {
          cleaned.add(next.text);
          final injectionReason = _detectCommandInjection(
            next.text,
            isPathList: false,
          );
          if (injectionReason != null) {
            risks.add(
              LaunchArgRisk(
                arg: '$value ${next.text}',
                reason: injectionReason,
                source: source,
              ),
            );
          }
        }
        index += 2;
        continue;
      }

      index++;
    }

    return LaunchArgGuardResult(
      args: List.unmodifiable(cleaned),
      ignoredArgs: List.unmodifiable(ignored),
      risks: List.unmodifiable(risks),
    );
  }

  static void _maybeAddOptionRisk(
    String value, {
    required LaunchArgSource source,
    required bool allowJvmPrefixStrip,
    required List<LaunchArgRisk> risks,
  }) {
    final normalized = allowJvmPrefixStrip && value.startsWith('-J')
        ? value.substring(2)
        : value;
    if (normalized.startsWith('-')) {
      final jvmRisk = _detectJvmRisk(
        value,
        probeArg: normalized,
        optionName: _extractOptionName(normalized),
        optionValue: _extractOptionValue(normalized),
        source: source,
      );
      if (jvmRisk != null) {
        risks.add(jvmRisk);
        return;
      }
    }
    final injectionReason = _detectCommandInjection(value, isPathList: false);
    if (injectionReason != null) {
      risks.add(
        LaunchArgRisk(arg: value, reason: injectionReason, source: source),
      );
    }
  }

  static String? _validateSingleJvmArg(String arg) {
    if (arg == '-' || arg == '--' || arg == '-X') {
      return '参数不完整';
    }

    // `-D` 系统属性
    if (arg == '-D') {
      return '系统属性 -D 缺少键名';
    }
    if (arg.startsWith('-D=')) {
      return '系统属性 -D 键名为空';
    }

    // `-XX:` 扩展选项
    if (arg == '-XX:' || arg == '-XX:+' || arg == '-XX:-') {
      return '-XX: 选项名为空';
    }
    if (arg.startsWith('-XX:=')) {
      return '-XX: 选项名为空';
    }

    // `--add-opens=` 等带 `=` 写法：等号后不能为空
    final eqIndex = arg.indexOf('=');
    if (eqIndex > 0) {
      final key = arg.substring(0, eqIndex);
      if (_equalsCapableTwoTokenOptions.contains(key) &&
          arg.substring(eqIndex + 1).isEmpty) {
        return '选项 $key 值为空';
      }
    }

    // `-Xmx` / `-Xms` / `-Xss` / `-Xmn` 必须带合法数字和单位
    if (_memoryArgPrefixPattern.hasMatch(arg) &&
        !_memoryArgPattern.hasMatch(arg)) {
      return '内存参数格式无效（示例：-Xmx2G 或 -Xms512M）';
    }

    return null;
  }

  static LaunchArgRisk? _detectJvmRisk(
    String displayArg, {
    String? probeArg,
    required String optionName,
    required String optionValue,
    required LaunchArgSource source,
  }) {
    final target = probeArg ?? displayArg;
    final lower = target.toLowerCase();

    if (lower == '-javaagent' || lower.startsWith('-javaagent:')) {
      return LaunchArgRisk(
        arg: displayArg,
        reason: '可能注入外部 Java Agent 代码，存在恶意代码执行风险',
        source: source,
      );
    }
    if (lower == '-agentlib' || lower.startsWith('-agentlib:')) {
      return LaunchArgRisk(
        arg: displayArg,
        reason: '可能加载原生调试或代理库，存在远程调试或代码注入风险',
        source: source,
      );
    }
    if (lower == '-agentpath' || lower.startsWith('-agentpath:')) {
      return LaunchArgRisk(
        arg: displayArg,
        reason: '可能加载本地动态链接库，存在原生代码执行风险',
        source: source,
      );
    }
    if (lower.startsWith('-xbootclasspath')) {
      return LaunchArgRisk(
        arg: displayArg,
        reason: '可能替换或劫持 JVM 启动类路径，存在系统类篡改风险',
        source: source,
      );
    }
    if (lower == '--patch-module' ||
        lower.startsWith('--patch-module ') ||
        lower.startsWith('--patch-module=')) {
      return LaunchArgRisk(
        arg: displayArg,
        reason: '可能覆盖或篡改 JDK 模块内部类，存在安全限制绕过风险',
        source: source,
      );
    }
    if (lower.startsWith('-xx:onoutofmemoryerror')) {
      return LaunchArgRisk(
        arg: displayArg,
        reason: '会在内存溢出时自动执行系统命令，存在命令执行风险',
        source: source,
      );
    }
    if (lower.startsWith('-xx:onerror')) {
      return LaunchArgRisk(
        arg: displayArg,
        reason: '会在 JVM 崩溃时自动执行系统命令，存在命令执行风险',
        source: source,
      );
    }
    if (lower.startsWith('-djava.rmi.server.codebase')) {
      return LaunchArgRisk(
        arg: displayArg,
        reason: '可能允许从远程地址加载 RMI 类，存在远程代码执行风险',
        source: source,
      );
    }
    if (lower.startsWith('-dcom.sun.jndi.')) {
      return LaunchArgRisk(
        arg: displayArg,
        reason: '可能开启 JNDI 远程类加载或信任配置，存在远程代码执行风险',
        source: source,
      );
    }
    if (lower.startsWith('-djavax.net.ssl.truststore')) {
      return LaunchArgRisk(
        arg: displayArg,
        reason: '可能替换受信任的 TLS/SSL 证书库，存在网络中间人劫持风险',
        source: source,
      );
    }

    final lowerOption = optionName.toLowerCase();
    final isPathList = _pathListPrefixes.any(
      (prefix) => lowerOption == prefix || lower.startsWith(prefix),
    );
    final injectionReason = _detectCommandInjection(
      optionValue.isEmpty ? target : optionValue,
      isPathList: isPathList,
    );
    if (injectionReason != null) {
      return LaunchArgRisk(
        arg: displayArg,
        reason: injectionReason,
        source: source,
      );
    }
    return null;
  }

  static String? _detectCommandInjection(
    String value, {
    required bool isPathList,
  }) {
    if (_shellCommandSubPattern.hasMatch(value) || value.contains('`')) {
      return '参数值包含 Shell 命令替换特征（\$() 或反引号），存在命令注入风险';
    }
    if (value.contains('&&') || value.contains('||') || value.contains('|')) {
      return '参数值包含 Shell 管道或命令连接符（&& / || / |），存在命令注入风险';
    }
    if (_shellRedirectPattern.hasMatch(value)) {
      return '参数值包含 Shell 重定向特征，存在命令注入风险';
    }
    if (!isPathList && value.contains(';')) {
      return '参数值包含命令分隔符（;），存在命令注入风险';
    }
    return null;
  }

  static String _extractOptionName(String arg) {
    final eqIndex = arg.indexOf('=');
    return eqIndex > 0 ? arg.substring(0, eqIndex) : arg;
  }

  static String _extractOptionValue(String arg) {
    final eqIndex = arg.indexOf('=');
    return eqIndex > 0 ? arg.substring(eqIndex + 1) : '';
  }

  /// 健壮命令行分词：支持空格/换行/制表符/全角空格、单双引号与反斜杠转义。
  /// 引号未闭合或空引号片段会被标记为错误格式，避免把残缺参数塞进进程命令行。
  static List<_ParsedToken> _tokenize(String input) {
    final tokens = <_ParsedToken>[];
    final parsed = StringBuffer();
    final raw = StringBuffer();
    var inToken = false;
    var hadQuotes = false;
    String? quote;

    void flush() {
      if (!inToken) return;
      final rawText = raw.toString();
      final parsedText = parsed.toString();
      if (quote != null) {
        tokens.add(
          _ParsedToken(
            text: parsedText,
            raw: rawText,
            errorReason: '引号未闭合',
          ),
        );
      } else if (parsedText.isEmpty && hadQuotes) {
        tokens.add(
          _ParsedToken(
            text: parsedText,
            raw: rawText,
            errorReason: '空引号参数',
          ),
        );
      } else if (parsedText.isNotEmpty) {
        tokens.add(_ParsedToken(text: parsedText, raw: rawText));
      }
      parsed.clear();
      raw.clear();
      inToken = false;
      hadQuotes = false;
      quote = null;
    }

    for (var i = 0; i < input.length; i++) {
      final char = input[i];

      if (quote == null && _isWhitespace(char)) {
        flush();
        continue;
      }

      raw.write(char);
      inToken = true;

      // 仅对引号、反斜杠与空白做转义，避免破坏 Windows 路径 `C:\foo\bar`
      if (char == '\\' && i + 1 < input.length && quote != "'") {
        final next = input[i + 1];
        if (next == '"' || next == "'" || next == '\\' || _isWhitespace(next)) {
          parsed.write(next);
          raw.write(next);
          i++;
          continue;
        }
      }

      if (quote != null) {
        if (char == quote) {
          quote = null;
        } else {
          parsed.write(char);
        }
        continue;
      }

      if (char == '"' || char == "'") {
        quote = char;
        hadQuotes = true;
        continue;
      }

      parsed.write(char);
    }

    flush();
    return tokens;
  }

  static bool _isWhitespace(String char) {
    switch (char) {
      case ' ':
      case '\t':
      case '\n':
      case '\r':
      case '\v':
      case '\f':
      case '\u00A0':
      case '\u3000':
        return true;
      default:
        return false;
    }
  }
}

/// 参数来源区域
enum LaunchArgSource {
  jvm('JVM 参数'),
  loader('Copper Loader 参数'),
  bridge('安卓桥附加参数');

  const LaunchArgSource(this.label);
  final String label;
}

/// 被安全忽略的错误格式参数
class IgnoredLaunchArg {
  const IgnoredLaunchArg({
    required this.arg,
    required this.reason,
    required this.source,
  });

  final String arg;
  final String reason;
  final LaunchArgSource source;

  String get summary => '[$arg]（$reason）';
}

/// 检出的高危启动参数
class LaunchArgRisk {
  const LaunchArgRisk({
    required this.arg,
    required this.reason,
    required this.source,
  });

  final String arg;
  final String reason;
  final LaunchArgSource source;
}

/// 单个参数区的清洗与风控结果
class LaunchArgGuardResult {
  const LaunchArgGuardResult({
    required this.args,
    required this.ignoredArgs,
    required this.risks,
  });

  const LaunchArgGuardResult.empty()
      : args = const [],
        ignoredArgs = const [],
        risks = const [];

  final List<String> args;
  final List<IgnoredLaunchArg> ignoredArgs;
  final List<LaunchArgRisk> risks;

  bool get hasIgnored => ignoredArgs.isNotEmpty;
  bool get hasRisks => risks.isNotEmpty;
}

/// 整次启动的综合检查结果
class LaunchArgInspection {
  const LaunchArgInspection({
    required this.jvm,
    required this.loader,
    required this.bridge,
  });

  final LaunchArgGuardResult jvm;
  final LaunchArgGuardResult loader;
  final LaunchArgGuardResult bridge;

  List<IgnoredLaunchArg> get allIgnored => [
        ...jvm.ignoredArgs,
        ...loader.ignoredArgs,
        ...bridge.ignoredArgs,
      ];

  List<LaunchArgRisk> get allRisks => [
        ...jvm.risks,
        ...loader.risks,
        ...bridge.risks,
      ];

  bool get hasIgnored =>
      jvm.hasIgnored || loader.hasIgnored || bridge.hasIgnored;

  bool get hasRisks => jvm.hasRisks || loader.hasRisks || bridge.hasRisks;

  /// 生成写入任务日志的「已忽略异常参数」提示
  String formatIgnoredSummary() {
    final items = allIgnored;
    if (items.isEmpty) return '';
    final detail = items.map((e) => e.summary).join('、');
    return '已忽略 ${items.length} 项格式异常的启动参数：$detail';
  }

  /// 生成风控弹窗或无界面报错日志中的危险参数清单
  String formatRisksSummary() {
    final items = allRisks;
    if (items.isEmpty) return '';
    return items
        .map((r) => '• ${r.arg}\n  风险：${r.reason}（来源：${r.source.label}）')
        .join('\n');
  }
}

class _ParsedToken {
  const _ParsedToken({
    required this.text,
    required this.raw,
    this.errorReason,
  });

  final String text;
  final String raw;
  final String? errorReason;
}
