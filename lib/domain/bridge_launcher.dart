import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:copper_launcher/data/models.dart';
import 'package:copper_launcher/core/app_paths.dart';
import 'package:copper_launcher/domain/launch_arg_guard.dart';
import 'package:copper_launcher/util/format/string_cleaner.dart';
import 'package:copper_launcher/util/io/copper_io.dart';
import 'package:copper_launcher/util/io/log.dart';
import 'package:path/path.dart' as p;

import '../core/app_config.dart';
import 'bridge_payload.dart';
import 'bridge_runtime_options.dart';

/// Android 桥（android-bridge）的载荷位置与启动参数
///
/// 桥在 Android 上起一个**真 JVM** 跑桌面版游戏 jar：Flutter 侧只做两件事 ——
/// 准备载荷、把参数交给生成的宿主通道（见 `lib/generated/android_call.g.dart`）。
/// 参数口径对齐《android-bridge 使用文档》§4.3 / §5 / §7，三条硬规则：
/// `--bridge-jar` 由组件工厂追加（别自己传）、`--abi` 不用传（桥按设备认）、
/// `--arc-lib` / `--angle-path` 的目录必须可写（桥要在里面把 `.so` 改成可执行 + 只读）
class BridgeLauncher {
  BridgeLauncher._();

  /// 这次版本自己的桥运行期目录（参数 `-C`）：每版本一份，桥在里面摆原生库与 `tmp`
  ///
  /// Android 上必须放**应用内部目录**：外部存储（`/storage/emulated/0/...`）里的 `.so`
  /// 会被 `classloader-namespace` 拒绝 dlopen
  static String cacheDirPathFor(Mindustry version) {
    if (Platform.isAndroid) {
      return p.join(AppPaths.bridgeRoot, 'bridge-cache', version.id);
    }
    return p.join(version.foldPath, 'bridge', 'cache');
  }

  /// 组装桥的命令行（纯函数，方便用例覆盖「带 / 不带 loader」两种）
  ///
  /// 桥自己的选项必须写在**第一个 `--` 之前**；位置参数先给桥，注入 loader 时由
  /// loader 再吃掉一层 `--`，剩下的才轮到游戏。
  ///
  /// [arcDirPath] 给 null 就不带 `--arc-lib`（查不到该版本的 arc 时按「性能下降」照起，
  /// 别把「起不来」变成「点一下没反应」）
  ///
  /// [extraBridgeArgs] 是版本「安卓桥参数」里玩家填的额外桥参数，原样追加在桥选项
  /// 末尾（仍在第一个 `--` 之前）；不要包含 `--`，否则会把位置参数口径拆坏
  static List<String> buildArguments({
    required String gameJar,
    required String dataPath,
    required String cacheDirPath,
    required String jreDirPath,
    String? arcDirPath,
    bool angle = false,
    String? angleDirPath,
    bool gl3 = true,
    BridgeGlMode? glMode,
    bool noJvmArgs = false,
    BridgeLogLevel logLevel = BridgeLogLevel.normal,
    bool logcat = true,
    List<String> jvmArgs = const [],
    List<String> loaderJars = const [],
    String? loaderMainClass,
    List<String> loaderArgs = const [],
    List<String> gameArgs = const [],
    List<String> extraBridgeArgs = const [],
  }) {
    final hasAngleDir = angleDirPath != null && angleDirPath.isNotEmpty;
    final glFlag = switch (glMode) {
      BridgeGlMode.auto => null,
      BridgeGlMode.gl3 => '--gl3',
      BridgeGlMode.gl2 => '--gl2',
      null => gl3 ? '--gl3' : '--gl2',
    };
    final logFlag = switch (logLevel) {
      BridgeLogLevel.normal => null,
      BridgeLogLevel.debug => '-d',
      BridgeLogLevel.verbose => '--verbose',
    };
    final bridgeOptions = <String>[
      '-G',
      gameJar,
      '-D',
      dataPath,
      '-C',
      cacheDirPath,
      '--java',
      p.join(jreDirPath, 'bin', 'java'),
      if (arcDirPath != null) ...['--arc-lib', arcDirPath],
      if (hasAngleDir)
        ...['--angle-path', angleDirPath]
      else if (angle)
        '--angle',
      if (glFlag != null) glFlag,
      if (noJvmArgs) '--no-jvm-args',
      if (logFlag != null) logFlag,
      for (final arg in jvmArgs) ...['-J', arg],
      if (logcat) '--logcat',
      // `-L` 的顺序就是 classpath 顺序：集成适配入口的 Copper loader jar 在前，
      // loader 的桌面 jar 在后
      for (final jar in loaderJars) ...['-L', jar],
      if (loaderMainClass != null) ...['--main', loaderMainClass],
      // 玩家自定义的额外桥参数放最后（同一选项以桥的解析顺序为准，不覆盖 -L 的
      // classpath 顺序）
      ...extraBridgeArgs,
    ];

    final positional = <String>[];
    if (loaderJars.isEmpty) {
      // 不注入 loader：位置参数直接给游戏，一层 `--` 就够
      if (gameArgs.isNotEmpty) positional.addAll(['--', ...gameArgs]);
    } else {
      // 注入 loader：套两层 `--`（桥认第一层、loader 认第二层），
      // 给游戏的参数放第二个之后
      if (loaderArgs.isNotEmpty || gameArgs.isNotEmpty) {
        positional.addAll(['--', ...loaderArgs, '--', ...gameArgs]);
      }
    }

    return [...bridgeOptions, ...positional];
  }

  /// 把启动器现有设置搬成桥的 `-J`（JVM）参数
  ///
  /// 桌面上的窗口参数（`-width` / `-height` / `-maximized`）与 `-Dmindustry.data.dir`
  /// **不要带**：桥不读窗口参数，数据目录由 `-D` 交给它，多传会被当成未知选项报错
  static List<String> jvmArgsFrom({Memory? maxMemory, String? jvmParameter}) {
    return [
      if (maxMemory != null && maxMemory.inGB > 0.1) '-Xmx${maxMemory.mb}m',
      ...LaunchArgGuard.guardJvmArgs(jvmParameter).args,
    ];
  }

  /// 32 位 ARM 上 JDK 25 的 G1 不可用：桥默认注入的 `-XX:+UseG1GC` 会让 JVM 直接崩，
  /// 这个 ABI 要显式换成 SerialGC —— 一句话既选了 GC、又让桥的 G1 那组不再注入
  static List<String> gcSafetyArgsFor(String abi) =>
      abi == 'armeabi-v7a' ? const ['-XX:+UseSerialGC'] : const [];

  /// 桌面专属的 JVM 参数：数据目录由桥的 `-D` 交给游戏，自己再塞一份会让游戏认错目录
  /// （文档 §5.3；窗口参数是位置参数，本来就不在这条路上）
  static bool isDesktopOnlyJvmArg(String arg) =>
      arg.startsWith('-Dmindustry.data.dir');

  /// 这个版本自己的桥目录：`-C` 在里面，也放「这个版本用了哪份 arc」的记录
  static String bridgeDirPathFor(Mindustry version) =>
      p.join(version.foldPath, 'bridge');

  /// 记「这个版本用哪份 arc」的文件（查一次落盘，之后启动不再联网）
  static String arcRefFileFor(Mindustry version) =>
      p.join(bridgeDirPathFor(version), 'arc-ref');

  /// 这个版本该用哪份 arc
  ///
  /// 顺序：版本目录里的记录 → 本体 jar `version.properties` 的 `commitHash` 去查
  /// Mindustry 的 `gradle.properties` → 拿 `release` 当 tag 再查一次。
  /// **commit 那条是主路**：BE（自构建）版本没有 Mindustry tag（`release` 记的是构建号），
  /// 而官方版本的 jar 里同样有 `commitHash` —— 一份本体由哪个提交编出来，就查哪个提交。
  ///
  /// v8 及以前那份文件里有 `archash`，得到的是 Anuken/Arc 的提交；v9 起 arc 并进本体仓库，
  /// 没有 `archash`，ref 记成 `mindustry-<提交或 tag>`（原生库也从本体仓库取）。
  /// 查到就落盘；都查不到返回 null（调用方按「不带 arc 原生库启动」处理）
  static Future<String?> arcRefOf(
    Mindustry version, {
    void Function(String status)? onStatus,
  }) async {
    final cacheFile = File(arcRefFileFor(version));
    final jar = File(version.resolvedJarPath);
    final commit = jar.existsSync() ? await commitHashOfJar(jar.path) : null;

    if (cacheFile.existsSync()) {
      final cached = cacheFile.readAsStringSync().trim();
      if (cached.isNotEmpty) {
        // BE 会原地换本体：合并形态的 ref 钉的是提交，换了就要重新解
        final stale =
            BridgePayload.isMergedArcRef(cached) &&
            commit != null &&
            BridgePayload.mergedArcRevision(cached) != commit;
        if (!stale) return cached;
        addLogAndPrint(
          .info,
          'Android 桥：本体已换成提交 $commit，重新确认 arc',
          tag: 'Bridge',
        );
      }
    }

    if (!jar.existsSync()) return null;

    onStatus?.call('正在确认这个版本用的 arc…');
    String? ref;
    if (commit != null) {
      ref = await _resolveArcRef(
        BridgePayload.arcRefUrlForCommit(commit),
        commit,
      );
    }
    ref ??= await _resolveArcRef(
      BridgePayload.arcRefUrlForTag(version.release),
      version.release,
    );
    if (ref == null) return null;

    await cacheFile.parent.create(recursive: true);
    await cacheFile.writeAsString(ref);
    addLogAndPrint(.info, 'Android 桥：这个版本用 arc $ref', tag: 'Bridge');
    return ref;
  }

  /// 这个版本该从哪取原生库
  ///
  /// 先按版本号判定 GDX 时代（v33–v104.6 / BE 4975–8090）—— 这些版本的原生库
  /// 不在 Arc 仓库里，直接下 `android-gdx` 的 Android zip。其余版本仍按
  /// [arcRefOf] 查 arc；v105–v126.2 额外带 box2d。
  static Future<NativeLibPlan?> nativePlanOf(
    Mindustry version, {
    void Function(String status)? onStatus,
  }) async {
    final gdxVersion = BridgePayload.gdxVersionFor(
      build: version.releaseDouble,
      isBe: version.isBe,
    );
    if (gdxVersion != null) {
      addLogAndPrint(
        .info,
        'Android 桥：这个版本用 GDX $gdxVersion 原生库（${version.release}）',
        tag: 'Bridge',
      );
      return NativeLibPlan.gdx(gdxVersion);
    }

    // GDX 1.9.9 没有可用的 BE 归档：BE 4975 之前不用再白跑一次 arc 查询，
    // 那些构建本来就不属于 arc 仓库，按「没有原生库」启动
    if (version.isBe &&
        version.releaseDouble > 0 &&
        version.releaseDouble < 4975) {
      addLogAndPrint(
        .warning,
        'BE ${version.release} 早于 GDX 原生库归档范围（4975），不带原生库启动',
        tag: 'Bridge',
      );
      return null;
    }

    final arcRef = await arcRefOf(version, onStatus: onStatus);
    if (arcRef == null) return null;
    return NativeLibPlan.arc(
      arcRef,
      includeBox2d: BridgePayload.arcNeedsBox2d(
        build: version.releaseDouble,
        isBe: version.isBe,
      ),
    );
  }

  /// 读 Mindustry 的 `gradle.properties` 判 arc 从哪来
  ///
  /// 有 `archash` 就是 v8 及以前；没有就是 v9 起（arc 并进本体仓库），ref 记本体提交 / tag。
  /// 读不到返回 null；不是 properties 的响应（镜像回 HTML 之类）也按读不到处理
  static Future<String?> _resolveArcRef(String url, String revision) async {
    final String content;
    try {
      final response = await cio.get<String>(
        url,
        responseType: ResponseType.plain,
      );
      content = '${response.data}';
    } catch (error) {
      addLogAndPrint(
        .warning,
        '查 arc 版本失败：${removeNewlines('$error')}',
        tag: 'Bridge',
      );
      return null;
    }

    final archash = BridgePayload.parseArchash(content);
    if (archash != null) return archash;
    if (!content.contains('=')) return null;
    return BridgePayload.mergedArcRef(revision);
  }

  /// 本体 jar 里 `version.properties` 的 `commitHash`；读不到返回 null
  ///
  /// （官方构建在 jar 里写的就是 `commitHash=unknown`，自构建才写得出真提交 —— 当没有处理）
  static Future<String?> commitHashOfJar(String jarPath) async {
    final commit = await jarPropertyOf(jarPath, 'commitHash');
    if (commit == null || commit.toLowerCase() == 'unknown') return null;
    return commit;
  }

  /// 从 jar 里读某个 properties 条目的值；读不到返回 null
  ///
  /// 用 zip 的流式解码只读这几个小条目（本体几十 MB，别整包读进内存）。
  /// **文件句柄必须自己关**：解码失败时 `ZipDecoder` 不会替我们关（Windows 上会
  /// 让「删这个 jar」直接失败），所以流要在 `finally` 里 `closeSync()`
  static Future<String?> jarPropertyOf(String jarPath, String key) async {
    Archive? archive;
    InputFileStream? stream;
    try {
      stream = InputFileStream(jarPath);
      archive = ZipDecoder().decodeStream(stream);
      for (final entryName in _propertiesEntries) {
        final entry = archive.findFile(entryName);
        final bytes = entry?.readBytes();
        if (bytes == null) continue;
        final value = BridgePayload.propertyValue(
          utf8.decode(bytes, allowMalformed: true),
          key,
        );
        if (value != null) return value;
      }
      return null;
    } catch (error) {
      addLogAndPrint(
        .warning,
        '读 jar 里的 $key 失败：${removeNewlines('$error')}',
        tag: 'Bridge',
      );
      return null;
    } finally {
      archive?.clearSync();
      stream?.closeSync();
    }
  }

  /// 版本信息落在本体的 `version.properties`
  static const _propertiesEntries = ['version.properties'];
}
