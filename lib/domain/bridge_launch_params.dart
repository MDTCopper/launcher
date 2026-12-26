import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:path/path.dart' as p;

import 'bridge_launcher.dart';
import 'bridge_runtime_options.dart';

/// 单个版本的安卓桥启动参数（`<版本 fold>/bridge/launch-params.json`）
///
/// 对齐 `android-bridge` (`copper.bridge.art.Main`) 的真实命令行选项：
/// - `glMode`：`auto` / `gl3` (`--gl3`) / `gl2` (`--gl2`)，null = 跟随全局
/// - `angle`：`--angle`，null = 跟随全局
/// - `anglePath`：`--angle-path <path>`，空串 = 跟随全局
/// - `noJvmArgs`：`--no-jvm-args`，null = 跟随全局
/// - `logLevel`：`normal` / `debug` (`-d`) / `verbose` (`--verbose`)，null = 跟随全局
/// - `logcat`：`--logcat`，null = 跟随全局
/// - `extraArgs`：追加在桥选项末尾的额外参数，空串 = 跟随全局
class BridgeLaunchParams {
  const BridgeLaunchParams({
    this.gl3 = true,
    this.logcat = true,
    this.extraArgs = '',
    this.gl3Override,
    this.glModeOverride,
    this.angleOverride,
    this.anglePath = '',
    this.noJvmArgsOverride,
    this.logLevelOverride,
    this.logcatOverride,
    this.bridgeTagOverride,
    this.sourcePath,
    this.readError,
    this.fromFile = false,
  });

  /// 参数文件在版本桥目录下的固定文件名
  static const String fileName = 'launch-params.json';

  /// 文件不存在 / 桌面平台 / 读失败时的默认参数
  static const BridgeLaunchParams defaults = BridgeLaunchParams();

  /// 向后兼容字段：历史布尔渲染模式
  final bool gl3;

  /// 向后兼容字段：历史布尔 logcat
  final bool logcat;

  /// 玩家填的额外桥参数（原始串，消费时经 [splitExtraArgs] 拆词）
  final String extraArgs;

  /// 历史两态覆盖值（仅用于兼容旧 JSON 中的 `gl3: bool`）
  final bool? gl3Override;

  /// 单版本 OpenGL ES 模式覆盖（null = 跟随全局）
  final BridgeGlMode? glModeOverride;

  /// 单版本 ANGLE 覆盖（null = 跟随全局）
  final bool? angleOverride;

  /// 单版本自定义 ANGLE 库目录（空串 = 跟随全局）
  final String anglePath;

  /// 单版本 `--no-jvm-args` 覆盖（null = 跟随全局）
  final bool? noJvmArgsOverride;

  /// 单版本日志级别覆盖（null = 跟随全局）
  final BridgeLogLevel? logLevelOverride;

  /// 单版本 logcat 覆盖（null = 跟随全局）
  final bool? logcatOverride;

  /// 单版本 android-bridge 标签覆盖（null = 跟随全局）
  final String? bridgeTagOverride;

  /// 读取到的参数文件绝对路径；没落盘过或桌面平台时为 null
  final String? sourcePath;

  /// 读取/解析出错时的原因；成功或文件不存在时为 null
  final String? readError;

  /// 是否真的从文件读到了参数（false = 非 Android / 没配置 / 读失败）
  final bool fromFile;

  static String filePathFor(Mindustry version) =>
      p.join(BridgeLauncher.bridgeDirPathFor(version), fileName);

  /// 读单个版本的桥参数：桌面平台一律返回 [defaults]
  static BridgeLaunchParams loadFor(Mindustry version, {bool? android}) {
    if (!(android ?? Platform.isAndroid)) return defaults;
    final path = filePathFor(version);
    try {
      final file = File(path);
      if (!file.existsSync()) {
        return BridgeLaunchParams(sourcePath: path);
      }
      final decoded = jsonDecode(file.readAsStringSync());
      return BridgeLaunchParams.fromJson(decoded, sourcePath: path);
    } catch (error) {
      return BridgeLaunchParams(
        sourcePath: path,
        readError: removeNewlines('$error'),
      );
    }
  }

  /// 保存单个版本的桥参数；全为「跟随全局 / 空」时删掉参数文件以保持整洁
  static Future<void> saveFor(
    Mindustry version, {
    bool? gl3,
    BridgeGlMode? glMode,
    bool? angle,
    String anglePath = '',
    bool? noJvmArgs,
    BridgeLogLevel? logLevel,
    bool? logcat,
    String extraArgs = '',
    String? bridgeTag,
  }) async {
    final file = File(filePathFor(version));
    final trimmedExtra = extraArgs.trim();
    final trimmedAnglePath = anglePath.trim();
    final trimmedBridgeTag = bridgeTag?.trim() ?? '';
    final effectiveGlMode =
        glMode ?? (gl3 == null ? null : (gl3 ? BridgeGlMode.gl3 : BridgeGlMode.gl2));
    if (effectiveGlMode == null &&
        angle == null &&
        trimmedAnglePath.isEmpty &&
        noJvmArgs == null &&
        logLevel == null &&
        logcat == null &&
        trimmedExtra.isEmpty &&
        trimmedBridgeTag.isEmpty) {
      if (file.existsSync()) {
        await file.delete();
      }
      return;
    }
    await file.parent.create(recursive: true);
    final payload = <String, dynamic>{
      if (effectiveGlMode != null) 'glMode': effectiveGlMode.name,
      if (angle != null) 'angle': angle,
      if (trimmedAnglePath.isNotEmpty) 'anglePath': trimmedAnglePath,
      if (noJvmArgs != null) 'noJvmArgs': noJvmArgs,
      if (logLevel != null) 'logLevel': logLevel.name,
      if (logcat != null) 'logcat': logcat,
      if (trimmedExtra.isNotEmpty) 'extraArgs': trimmedExtra,
      if (trimmedBridgeTag.isNotEmpty) 'bridgeTag': trimmedBridgeTag,
    };
    await file.writeAsString(jsonEncode(payload));
  }

  /// 已解析 JSON 的映射（纯函数，非法结构 / 字段类型不对按默认）
  factory BridgeLaunchParams.fromJson(Object? decoded, {String? sourcePath}) {
    if (decoded is! Map) {
      return BridgeLaunchParams(sourcePath: sourcePath, readError: 'JSON 不是对象');
    }
    final gl3Override = decoded['gl3'] is bool ? decoded['gl3'] as bool : null;
    final parsedGlMode = BridgeGlMode.tryParse(decoded['glMode']);
    final glModeOverride =
        parsedGlMode ??
        (gl3Override == null
            ? null
            : (gl3Override ? BridgeGlMode.gl3 : BridgeGlMode.gl2));
    final angleOverride =
        decoded['angle'] is bool ? decoded['angle'] as bool : null;
    final anglePath = decoded['anglePath'] is String
        ? (decoded['anglePath'] as String).trim()
        : '';
    final noJvmArgsOverride =
        decoded['noJvmArgs'] is bool ? decoded['noJvmArgs'] as bool : null;
    final logLevelOverride = BridgeLogLevel.tryParse(decoded['logLevel']);
    final logcatOverride =
        decoded['logcat'] is bool ? decoded['logcat'] as bool : null;
    final rawBridgeTag = decoded['bridgeTag'] is String
        ? (decoded['bridgeTag'] as String).trim()
        : '';
    final bridgeTagOverride = rawBridgeTag.isEmpty ? null : rawBridgeTag;

    return BridgeLaunchParams(
      gl3: glModeOverride != null ? glModeOverride != BridgeGlMode.gl2 : true,
      logcat: logcatOverride ?? true,
      extraArgs: decoded['extraArgs'] is String
          ? (decoded['extraArgs'] as String).trim()
          : '',
      gl3Override: gl3Override,
      glModeOverride: glModeOverride,
      angleOverride: angleOverride,
      anglePath: anglePath,
      noJvmArgsOverride: noJvmArgsOverride,
      logLevelOverride: logLevelOverride,
      logcatOverride: logcatOverride,
      bridgeTagOverride: bridgeTagOverride,
      sourcePath: sourcePath,
      fromFile: true,
    );
  }

  /// 解析最终生效的 OpenGL ES 模式：单版本覆盖优先，否则跟随全局
  BridgeGlMode resolveGlMode({required BridgeGlMode globalDefault}) =>
      glModeOverride ?? globalDefault;

  /// 向后兼容旧测试接口
  bool resolveGl3({required bool highPerformanceFallback}) {
    if (glModeOverride != null) return glModeOverride != BridgeGlMode.gl2;
    if (gl3Override != null) return gl3Override!;
    return fromFile ? gl3 : highPerformanceFallback;
  }

  bool resolveAngle({required bool globalDefault}) =>
      angleOverride ?? globalDefault;

  String? resolveAnglePath({required String globalDefault}) {
    if (anglePath.isNotEmpty) return anglePath;
    final trimmed = globalDefault.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  bool resolveNoJvmArgs({required bool globalDefault}) =>
      noJvmArgsOverride ?? globalDefault;

  BridgeLogLevel resolveLogLevel({required BridgeLogLevel globalDefault}) =>
      logLevelOverride ?? globalDefault;

  bool resolveLogcat({required bool globalDefault}) =>
      logcatOverride ?? globalDefault;

  String resolveExtraArgs({required String globalDefault}) =>
      extraArgs.isNotEmpty ? extraArgs : globalDefault.trim();

  static List<String> splitExtraArgs(String text) {
    final tokens = <String>[];
    final current = StringBuffer();
    var inToken = false;
    String? quote;
    for (var index = 0; index < text.length; index++) {
      final char = text[index];
      if (char == '\\' && index + 1 < text.length) {
        final next = text[index + 1];
        if (next == '"' || next == "'" || next == '\\' || next.trim().isEmpty) {
          current.write(next);
          inToken = true;
          index++;
          continue;
        }
      }
      if (quote != null) {
        if (char == quote) {
          quote = null;
        } else {
          current.write(char);
        }
        inToken = true;
        continue;
      }
      if (char == '"' || char == "'") {
        quote = char;
        inToken = true;
        continue;
      }
      if (char.trim().isEmpty) {
        if (inToken) {
          tokens.add(current.toString());
          current.clear();
          inToken = false;
        }
        continue;
      }
      current.write(char);
      inToken = true;
    }
    if (inToken) tokens.add(current.toString());
    return tokens;
  }

  List<String> get extraArgTokens => splitExtraArgs(extraArgs);

  List<String> get extraArguments => splitExtraArgs(extraArgs);

  String describeForLaunch({
    bool? renderGl3,
    BridgeGlMode? glMode,
    bool? angle,
    String? anglePath,
    bool? noJvmArgs,
    BridgeLogLevel? logLevel,
    bool? logcatEnabled,
    String? extraText,
  }) {
    final source = fromFile
        ? (sourcePath ?? '参数文件')
        : readError != null
        ? '默认（读取失败，详情见运行日志）'
        : '默认（未配置）';
    final glLabel = glMode != null
        ? switch (glMode) {
            BridgeGlMode.auto => 'GL自动',
            BridgeGlMode.gl3 => 'GL3',
            BridgeGlMode.gl2 => 'GL2',
          }
        : ((renderGl3 ?? gl3) ? 'GL3' : 'GL2');
    final logcatFlag = logcatEnabled ?? logcat;
    final arguments =
        extraText != null ? splitExtraArgs(extraText) : extraArguments;
    final extras = <String>[
      if (anglePath != null && anglePath.isNotEmpty)
        'ANGLE=$anglePath'
      else if (angle == true)
        'ANGLE=开',
      if (noJvmArgs == true) 'no-jvm-args=开',
      if (logLevel == BridgeLogLevel.debug)
        '日志=debug'
      else if (logLevel == BridgeLogLevel.verbose)
        '日志=verbose',
    ];
    final extraSuffix = extras.isEmpty ? '' : '；${extras.join('；')}';
    return '桥参数：读自 $source；渲染后端=$glLabel；'
        'logcat=${logcatFlag ? '开' : '关'}；'
        '附加参数=${arguments.isEmpty ? '无' : arguments.join(' ')}$extraSuffix';
  }
}
