import 'dart:convert';
import 'dart:io';

import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:path/path.dart' as p;

import 'bridge_launcher.dart';

/// 单个版本的安卓桥启动参数
///
/// 版本设置页「安卓桥参数」按版本落盘到 `<版本 fold>/bridge/launch-params.json`，
/// 键名以页面代码为准：
/// - `gl3`（bool，默认 true）：渲染后端，映射成桥的 `--gl3` / `--gl2`
/// - `logcat`（bool，默认 true）：映射成桥的 `--logcat`（false 就不带）
/// - `extraArgs`（字符串，默认空）：额外**桥**参数，按 shell 习惯拆成多段后
///   追加在第一个 `--` 之前的桥选项末尾
///
/// 这里只读不写；文件不存在 / 读盘异常 / 非法 JSON / 字段类型不对一律退回默认，
/// 绝不抛异常、不拦启动。非 Android 平台不看文件（桥只在 Android 上跑）
class BridgeLaunchParams {
  const BridgeLaunchParams({
    this.gl3 = true,
    this.logcat = true,
    this.extraArgs = '',
    this.sourcePath,
    this.readError,
    this.fromFile = false,
  });

  /// 页面保存的文件名（与 `version_setting.dart` 的 `_BridgeParams.filePathFor` 一致）
  static const String fileName = 'launch-params.json';

  /// 页面默认值：GL3 + logcat 开 + 无附加参数
  static const BridgeLaunchParams defaults = BridgeLaunchParams();

  final bool gl3;
  final bool logcat;
  final String extraArgs;

  /// 参数文件路径（日志 / 排查用；非 Android 没找过文件时为 null）
  final String? sourcePath;

  /// 读盘 / 解析失败的原因（原文只进运行日志；此时已回退默认值）
  final String? readError;

  /// 是否真的从文件读到了参数（false = 非 Android / 没配置 / 读失败）
  final bool fromFile;

  /// 参数文件落点：`<版本 fold>/bridge/launch-params.json`
  static String filePathFor(Mindustry version) =>
      p.join(BridgeLauncher.bridgeDirPathFor(version), fileName);

  /// 读某个版本的桥参数
  ///
  /// [android] 只给用例注入平台；生产不传。非 Android 直接返回默认值，**不碰文件**
  static BridgeLaunchParams loadFor(Mindustry version, {bool? android}) {
    if (!(android ?? Platform.isAndroid)) return defaults;

    final path = filePathFor(version);
    try {
      final file = File(path);
      if (!file.existsSync()) {
        // 没配置过：默认值（但不带 readError，日志里区分「未配置」与「读失败」）
        return BridgeLaunchParams(sourcePath: path);
      }
      return BridgeLaunchParams.fromJson(
        jsonDecode(file.readAsStringSync()),
        sourcePath: path,
      );
    } catch (error) {
      return BridgeLaunchParams(
        sourcePath: path,
        readError: removeNewlines('$error'),
      );
    }
  }

  /// 已解析 JSON 的映射（纯函数，非法结构 / 字段类型不对按默认）
  factory BridgeLaunchParams.fromJson(Object? decoded, {String? sourcePath}) {
    if (decoded is! Map) {
      return BridgeLaunchParams(sourcePath: sourcePath, readError: 'JSON 不是对象');
    }
    return BridgeLaunchParams(
      gl3: decoded['gl3'] is bool ? decoded['gl3'] as bool : true,
      logcat: decoded['logcat'] is bool ? decoded['logcat'] as bool : true,
      extraArgs: decoded['extraArgs'] is String
          ? (decoded['extraArgs'] as String).trim()
          : '',
      sourcePath: sourcePath,
      fromFile: true,
    );
  }

  /// 生效的渲染后端
  ///
  /// 页面配置了就用页面的值；没配置 / 读失败 / 非 Android 时沿用「使用高性能显卡」
  /// 开关（桌面与 Android 共用同一个三态设置）
  bool resolveGl3({required bool highPerformanceFallback}) =>
      fromFile ? gl3 : highPerformanceFallback;

  /// 附加参数拆成一段段命令行 token（空格分隔，支持单 / 双引号与反斜杠转义）
  ///
  /// 只把 `\` 当转义符处理引号 / 空白 / 反斜杠，其余位置原样保留（Android 路径是
  /// `/` 开头，不会受影响；`C:\xxx` 这种也能原样透传）
  List<String> get extraArguments => splitExtraArgs(extraArgs);

  /// 拆附加参数文本；空文本返回空列表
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

  /// 启动日志的一行：读自哪里、渲染后端、logcat、附加参数
  ///
  /// [renderGl3] 传生效值（没配置时是「高性能显卡」兜底出来的），不传用文件里的值；
  /// 读失败的原始异常只留给运行日志，这里只写「读取失败」
  String describeForLaunch({bool? renderGl3}) {
    final source = fromFile
        ? (sourcePath ?? '参数文件')
        : readError != null
        ? '默认（读取失败，详情见运行日志）'
        : '默认（未配置）';
    final arguments = extraArguments;
    return '桥参数：读自 $source；渲染后端=${(renderGl3 ?? gl3) ? 'GL3' : 'GL2'}；'
        'logcat=${logcat ? '开' : '关'}；'
        '附加参数=${arguments.isEmpty ? '无' : arguments.join(' ')}';
  }
}
