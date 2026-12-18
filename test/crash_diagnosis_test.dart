import 'dart:io';

import 'package:copper_launcher/domain/crash/crash_diagnosis.dart';
import 'package:copper_launcher/domain/crash/crash_diagnoser.dart';
import 'package:copper_launcher/domain/crash/crash_evidence.dart';
import 'package:copper_launcher/domain/crash/crash_rules.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// 按 id 取规则，用例直接断言「命中 / 不命中」
CrashRule _ruleById(String id) =>
    kCrashRules.firstWhere((rule) => rule.id == id);

/// 崩溃诊断的用例：样本都取自真实崩溃报告与 logs 里的原样行
void main() {
  test('模组与游戏版本不匹配：符号缺失 + 点名 mod → fatal', () {
    final diagnosis = diagnose(
      CrashEvidence(
        exitCode: 1,
        versionTag: 'v8 Build 160.3',
        versionRelease: 'v160.3',
        crashReport: _modMismatchReport,
      ),
    )!;

    expect(diagnosis.code, 'MOD_GAME_VERSION_MISMATCH');
    expect(diagnosis.matchedRuleId, 'MOD_GAME_VERSION_MISMATCH');
    expect(diagnosis.severity, CrashSeverity.fatal);
    expect(diagnosis.fatal, isTrue);
    expect(diagnosis.title, '模组与游戏版本不匹配');
    expect(diagnosis.suggestions, isNotEmpty);
    expect(diagnosis.detail, contains('被点名的模组：BetaMindy'));
    expect(diagnosis.evidenceExcerpt, contains('NoSuchMethodException'));
    expect(diagnosis.action, CrashAction.disableMod);
  });

  test('模组自身异常：NPE 且栈里能定位到 mod → fatal', () {
    final diagnosis = diagnose(
      CrashEvidence(exitCode: -1073741819, crashReport: _modRuntimeReport),
    )!;

    expect(diagnosis.code, 'MOD_RUNTIME_ERROR');
    expect(diagnosis.fatal, isTrue);
    expect(diagnosis.detail, contains('被点名的模组：Reindustrialization'));
    expect(diagnosis.evidenceExcerpt, contains('NullPointerException'));
  });

  test('堆内存不足：Java heap space → fatal，并带上本次堆', () {
    final diagnosis = diagnose(
      CrashEvidence(
        exitCode: 1,
        memoryMb: 4015,
        crashReport: _outOfMemoryReport,
      ),
    )!;

    expect(diagnosis.code, 'OUT_OF_MEMORY');
    expect(diagnosis.fatal, isTrue);
    expect(diagnosis.detail, contains('堆 4015 MB'));
    expect(diagnosis.action, CrashAction.raiseMemory);
  });

  test('非致命：退出码 0 只有社区服务器报错 → 不诊断', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 0,
        logTail:
            '[E] Failed to fetch community servers: '
            'java.net.SocketException: Connection reset',
      ),
    );

    expect(diagnosis, isNull);
  });

  test('非致命：崩了但日志只有网络错误 → info，不弹致命', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        logTail:
            '[E] Failed to fetch community servers: '
            'arc.util.Http\$HttpStatusException: HTTP request failed with '
            'error: 404',
      ),
    )!;

    expect(diagnosis.code, 'NON_FATAL_NETWORK');
    expect(diagnosis.severity, CrashSeverity.info);
    expect(diagnosis.fatal, isFalse);
  });

  test('非致命：Intel 核显禁用 GL3 + 着色器告警 → info', () {
    final diagnosis = diagnose(
      CrashEvidence(exitCode: -1073741819, lastLog: _glFallbackLog),
    )!;

    expect(diagnosis.code, 'NON_FATAL_GL_FALLBACK');
    expect(diagnosis.fatal, isFalse);
  });

  test('缺 Java：选过的 Java 路径用不了 → fatal，动作是换 Java', () {
    final diagnosis = diagnose(
      const CrashEvidence(javaReady: false, javaPath: '/opt/jdk/bin/java'),
    )!;

    expect(diagnosis.code, 'JAVA_MISSING');
    expect(diagnosis.fatal, isTrue);
    expect(diagnosis.action, CrashAction.pickJava);
  });

  test('缺 Java 反例：只有 javaReady=false、没路径也没日志 → 不判致命', () {
    const evidence = CrashEvidence(javaReady: false);

    expect(_ruleById('JAVA_MISSING').matches(evidence), isFalse);
    expect(diagnose(evidence), isNull);
  });

  test('缺 Java 真信号：日志明说没有 Java → 命中', () {
    const evidence = CrashEvidence(
      exitCode: 1,
      logTail:
          'java.io.IOException: Cannot run program "java": '
          'error=2, No such file or directory',
    );

    expect(_ruleById('JAVA_MISSING').matches(evidence), isTrue);
  });

  test('Java 版本不匹配：UnsupportedClassVersionError → fatal', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        lastLog:
            'java.lang.UnsupportedClassVersionError: '
            'mindustry/desktop/DesktopLauncher has been compiled by a more '
            'recent version of the Java Runtime',
      ),
    )!;

    expect(diagnosis.code, 'JAVA_VERSION_MISMATCH');
    expect(diagnosis.action, CrashAction.pickJava);
  });

  test('GL 驱动：建不起上下文 → fatal', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        logTail: 'org.lwjgl.LWJGLException: Could not create GL context',
      ),
    )!;

    expect(diagnosis.code, 'GL_DRIVER');
    expect(diagnosis.fatal, isTrue);
    expect(diagnosis.action, CrashAction.openVersionSettings);
  });

  test('GL 降级不算崩溃：降级行压在崩溃行上时不给 fatal', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        lastLog:
            'Failed to create window\n'
            '[W] [GL] Intel GPU detected on previous launch',
      ),
    )!;

    expect(diagnosis.code, 'NON_FATAL_GL_FALLBACK');
    expect(diagnosis.fatal, isFalse);
  });

  test('arc 原生库缺失：GL20 类找不到 → fatal', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        lastLog:
            'java.lang.NoClassDefFoundError: arc/graphics/GL20\n'
            'Caused by: java.lang.UnsatisfiedLinkError: '
            'Failed to locate library: liblwjgl.so',
      ),
    )!;

    expect(diagnosis.code, 'ARC_NATIVE_MISSING');
    expect(diagnosis.fatal, isTrue);
    expect(diagnosis.action, CrashAction.reinstallBridge);
  });

  test('设置损坏：NumberFormatException → fatal', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        logTail: 'java.lang.NumberFormatException: For input string: "−"',
      ),
    )!;

    expect(diagnosis.code, 'SETTINGS_OR_SAVE_CORRUPT');
    expect(diagnosis.fatal, isTrue);
  });

  test('数据目录不可写：Error writing file launchid.dat → fatal', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        logTail:
            'arc.util.ArcRuntimeException: Error writing file: '
            r'"C:\Users\asus\versions\saves"\launchid.dat (absolute)',
      ),
    )!;

    expect(diagnosis.code, 'DATA_DIR_NOT_WRITABLE');
    expect(diagnosis.fatal, isTrue);
  });

  test('数据目录反例：只有一句 Permission denied → 不命中', () {
    const evidence = CrashEvidence(
      exitCode: 1,
      logTail: '[W] [Audio] Permission denied (OS error 13)',
    );

    expect(_ruleById('DATA_DIR_NOT_WRITABLE').matches(evidence), isFalse);
    expect(diagnose(evidence)?.code, 'UNKNOWN');
  });

  test('数据目录真信号：权限报错落在存档路径上 → fatal', () {
    const evidence = CrashEvidence(
      exitCode: 1,
      logTail:
          r'java.io.FileNotFoundException: C:\Users\asus\share\Mindustry'
          r'\saves\1.msav (Access is denied)',
    );

    expect(_ruleById('DATA_DIR_NOT_WRITABLE').matches(evidence), isTrue);
    expect(diagnose(evidence)?.code, 'DATA_DIR_NOT_WRITABLE');
  });

  test('端口占用：只影响联机 → info', () {
    final diagnosis = diagnose(
      const CrashEvidence(exitCode: 1, logTail: '本机端口 6567 起不来（游戏或别的程序占着？）'),
    )!;

    expect(diagnosis.code, 'PORT_IN_USE');
    expect(diagnosis.severity, CrashSeverity.info);
    expect(diagnosis.fatal, isFalse);
  });

  test('同一区块两份存档：游戏自己会处理 → info', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        lastLog:
            '[W] Sector serpulo#170 (零号地区) has two corresponding '
            'saves: sector-serpulo-170.msav and -cloud-aeef5428.msav',
      ),
    )!;

    expect(diagnosis.code, 'NON_FATAL_SAVE_DUPLICATE');
    expect(diagnosis.fatal, isFalse);
  });

  test('摘录最多 12 行', () {
    final diagnosis = diagnose(
      CrashEvidence(
        exitCode: 1,
        crashReport: [
          for (var i = 0; i < 30; i++) 'stack line $i',
          _modMismatchReport,
        ].join('\n'),
      ),
    )!;

    final excerpt = diagnosis.evidenceExcerpt!;
    expect(excerpt.split('\n').length, lessThanOrEqualTo(12));
  });

  test('Mixin 注入失败：MixinTransformerError + 报告归因 → fatal', () {
    final diagnosis = diagnose(
      const CrashEvidence(exitCode: 1, crashReport: _mixinReport),
    )!;

    expect(diagnosis.code, 'MIXIN_FAILED');
    expect(diagnosis.fatal, isTrue);
    expect(diagnosis.action, CrashAction.disableMod);
    expect(diagnosis.detail, contains('被点名的模组：finalCampaign'));
  });

  test('模组资源缺失：读 properties 失败 → 模组资源规则', () {
    final diagnosis = diagnose(
      const CrashEvidence(exitCode: 1, crashReport: _modAssetReport),
    )!;

    expect(diagnosis.code, 'MOD_ASSET_MISSING');
    expect(diagnosis.code, isNot('SETTINGS_OR_SAVE_CORRUPT'));
    expect(diagnosis.action, CrashAction.disableMod);
  });

  test('设置损坏反例：模组资源读取失败不命中设置损坏', () {
    const evidence = CrashEvidence(
      exitCode: 1,
      crashReport: r'arc.util.ArcRuntimeException: Error reading file: '
          r'fcBundle\en_US.properties (absolute)',
    );

    expect(_ruleById('SETTINGS_OR_SAVE_CORRUPT').matches(evidence), isFalse);
  });

  test('内容初始化失败：contentinit 资源加载报错 → fatal', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        lastLog:
            'arc.util.ArcRuntimeException: arc.util.ArcRuntimeException: '
            "Couldn't load dependencies of asset: contentinit",
      ),
    )!;

    expect(diagnosis.code, 'CONTENT_INIT_FAILED');
    expect(diagnosis.fatal, isTrue);
  });

  test('没归类的模组崩溃：报告归因走兜底规则', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        crashReport:
            "The mod 'x' (x) has caused Mindustry to crash.\n"
            'Likely Cause: x (x v1)\n\n'
            'java.lang.RuntimeException: Cannot find center\n'
            '\tat x.Mod.foo(Mod.java:1)',
      ),
    )!;

    expect(diagnosis.code, 'MOD_ATTRIBUTED_CRASH');
    expect(diagnosis.detail, contains('被点名的模组：x'));
    expect(diagnosis.action, CrashAction.disableMod);
  });

  test('兜底规则不抢非致命：模组归因的端口占用仍给 info', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        crashReport:
            "The mod 'x' (x) has caused Mindustry to crash.\n"
            'java.net.BindException: Address already in use: bind',
      ),
    )!;

    expect(diagnosis.code, 'PORT_IN_USE');
    expect(diagnosis.fatal, isFalse);
  });

  test('JVM 参数起不来：堆上限非法 → fatal，动作是打开版本设置', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        logTail:
            'Error occurred during initialization of VM\n'
            'Invalid maximum heap size: -Xmx999g\n'
            'The specified size exceeds the maximum representable size.',
      ),
    )!;

    expect(diagnosis.code, 'JVM_START_FAILED');
    expect(diagnosis.action, CrashAction.openVersionSettings);
  });

  test('版本不匹配：arc 方法签名缺失也算', () {
    final diagnosis = diagnose(
      const CrashEvidence(exitCode: 1, crashReport: _arcMismatchReport),
    )!;

    expect(diagnosis.code, 'MOD_GAME_VERSION_MISMATCH');
  });

  test('模组运行时异常：反射取字段失败也算', () {
    final diagnosis = diagnose(
      const CrashEvidence(exitCode: 1, crashReport: _noSuchFieldReport),
    )!;

    expect(diagnosis.code, 'MOD_RUNTIME_ERROR');
  });

  test('GL 驱动：帧缓冲建不起来也算驱动问题', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        lastLog:
            "java.lang.IllegalStateException: Frame buffer couldn't be "
            'constructed: missing attachment',
      ),
    )!;

    expect(diagnosis.code, 'GL_DRIVER');
  });

  test('空证据 → null', () {
    expect(diagnose(const CrashEvidence()), isNull);
  });

  test('用户主动停止 → null，哪怕崩溃报告还在', () {
    expect(
      diagnose(
        CrashEvidence(
          exitCode: -1073741819,
          canceledByUser: true,
          crashReport: _modMismatchReport,
        ),
      ),
      isNull,
    );
  });

  test('崩溃目录候选：版本数据目录两种形态都在默认目录之前', () {
    final paths = crashReportDirPaths(
      dataDirPath: p.join('root', 'data'),
      defaultCrashesPath: p.join('appdata', 'crashes'),
    );

    expect(paths, [
      p.join('root', 'data', 'crashes'),
      p.join('root', 'data', 'Mindustry', 'crashes'),
      p.join('appdata', 'crashes'),
    ]);
  });

  test('磁盘证据：两处崩溃目录取最新一份，last_log 只留尾部', () {
    final root = Directory.systemTemp.createTempSync('crash_evidence');
    addTearDown(() => root.deleteSync(recursive: true));

    final dataDirPath = p.join(root.path, 'data');
    final versionCrashes = Directory(
      p.join(dataDirPath, 'Mindustry', 'crashes'),
    )..createSync(recursive: true);
    final defaultCrashes = Directory(p.join(root.path, 'appdata', 'crashes'))
      ..createSync(recursive: true);

    File(p.join(versionCrashes.path, 'crash-report-01_01_2026_00_00_00.txt'))
      ..writeAsStringSync('old report')
      ..setLastModifiedSync(DateTime(2026, 1, 1));
    final newest =
        File(
            p.join(defaultCrashes.path, 'crash-report-02_02_2026_00_00_00.txt'),
          )
          ..writeAsStringSync('new report')
          ..setLastModifiedSync(DateTime(2026, 2, 2));

    File(
      p.join(dataDirPath, 'last_log.txt'),
    ).writeAsStringSync([for (var i = 0; i < 400; i++) 'line $i'].join('\n'));

    final evidence = readEvidenceFiles(
      evidence: const CrashEvidence(exitCode: 1),
      dataDirPath: dataDirPath,
      defaultCrashesPath: defaultCrashes.path,
    );

    expect(evidence.crashReportPath, newest.path);
    expect(evidence.crashReport, 'new report');
    expect(evidence.lastLog, contains('line 399'));
    expect(evidence.lastLog, isNot(contains('line 0\n')));
  });
  test('Android 桥与模组 ART 反射冲突（如 DeepSpace / UniverseCore accessFlags）→ fatal', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        versionTag: 'v160.8',
        crashReport: _bridgeAndroidVmConflictReport,
      ),
    )!;

    expect(diagnosis.code, 'BRIDGE_MOD_ANDROID_VM_CONFLICT');
    expect(diagnosis.matchedRuleId, 'BRIDGE_MOD_ANDROID_VM_CONFLICT');
    expect(diagnosis.severity, CrashSeverity.fatal);
    expect(diagnosis.fatal, isTrue);
    expect(diagnosis.action, CrashAction.disableMod);
    expect(diagnosis.evidenceExcerpt, contains('accessFlags'));
  });

  test('加载器不可用：viaLoader 且 loaderReady=false → fatal', () {
    final diagnosis = diagnose(
      const CrashEvidence(viaLoader: true, loaderReady: false),
    )!;

    expect(diagnosis.code, 'LOADER_UNAVAILABLE');
    expect(diagnosis.fatal, isTrue);
    expect(diagnosis.action, CrashAction.openVersionSettings);
  });

  test('游戏本体损坏：Invalid or corrupt jarfile → fatal', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        logTail: 'Error: Invalid or corrupt jarfile Mindustry-v160.jar',
      ),
    )!;

    expect(diagnosis.code, 'GAME_JAR_CORRUPT');
    expect(diagnosis.fatal, isTrue);
  });

  test('高版本 Java 模块访问受限：InaccessibleObjectException → pickJava', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        crashReport:
            "The mod 'OldMod' (oldmod) has caused Mindustry to crash.\n"
            'java.lang.reflect.InaccessibleObjectException: Unable to make '
            'field private final int java.lang.String.coder accessible: '
            'module java.base does not "opens java.lang" to unnamed module',
      ),
    )!;

    expect(diagnosis.code, 'JAVA_MODULE_ACCESS_DENIED');
    expect(diagnosis.action, CrashAction.pickJava);
    expect(diagnosis.detail, contains('被点名的模组：OldMod'));
  });

  test('模组前置缺失：Missing dependency → disableMod', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        lastLog:
            "Error loading mod 'foo-mod': Missing dependency 'universe-core'",
      ),
    )!;

    expect(diagnosis.code, 'MOD_DEPENDENCY_MISSING');
    expect(diagnosis.action, CrashAction.disableMod);
    expect(diagnosis.detail, contains('被点名的模组：foo-mod'));
  });

  test('模组前置反例：已被游戏自动禁用时不判为崩溃规则命中', () {
    const evidence = CrashEvidence(
      exitCode: 1,
      lastLog:
          "Mod 'foo-mod' has been disabled due to missing dependency: core",
    );

    expect(_ruleById('MOD_DEPENDENCY_MISSING').matches(evidence), isFalse);
  });

  test('贴图图集超限：PixmapPacker 最大尺寸超限 → fatal', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        crashReport:
            "The mod 'MegaPack' (megapack) has caused Mindustry to crash.\n"
            "arc.util.ArcRuntimeException: Image can't be packed with the max size: 4096",
      ),
    )!;

    expect(diagnosis.code, 'GPU_TEXTURE_ATLAS_OVERFLOW');
    expect(diagnosis.action, CrashAction.disableMod);
    expect(diagnosis.detail, contains('被点名的模组：MegaPack'));
  });

  test('模组配置解析出错：HJSON / SerializationException → MOD_PARSE_ERROR', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        crashReport:
            "The mod 'BrokenContent' (broken) has caused Mindustry to crash.\n"
            'arc.util.serialization.SerializationException: Error parsing mod.hjson',
      ),
    )!;

    expect(diagnosis.code, 'MOD_PARSE_ERROR');
    expect(diagnosis.action, CrashAction.disableMod);
    expect(diagnosis.detail, contains('被点名的模组：BrokenContent'));
  });

  test('模组配置反例：无关网络 SerializationException 不命中 MOD_PARSE_ERROR', () {
    const evidence = CrashEvidence(
      exitCode: 1,
      lastLog: 'arc.util.serialization.SerializationException: unexpected EOF',
    );

    expect(_ruleById('MOD_PARSE_ERROR').matches(evidence), isFalse);
  });

  test('模组压缩包损坏：mods 目录 ZipException → MOD_PACKAGE_CORRUPT', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        lastLog:
            'java.util.zip.ZipException: zip END header not found reading mods/bad-mod.zip',
      ),
    )!;

    expect(diagnosis.code, 'MOD_PACKAGE_CORRUPT');
    expect(diagnosis.code, isNot('GAME_JAR_CORRUPT'));
    expect(diagnosis.action, CrashAction.disableMod);
  });

  test('调用栈溢出：StackOverflowError → STACK_OVERFLOW', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        crashReport:
            "The mod 'LoopMod' (loopmod) has caused Mindustry to crash.\n"
            'java.lang.StackOverflowError\n'
            '\tat loopmod.world.LoopBlock.update(LoopBlock.java:19)',
      ),
    )!;

    expect(diagnosis.code, 'STACK_OVERFLOW');
    expect(diagnosis.action, CrashAction.disableMod);
    expect(diagnosis.detail, contains('被点名的模组：LoopMod'));
  });

  test('Steam 初始化失败：SteamAPI.init() failed → STEAM_API_FAILED', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        lastLog: 'com.codedisaster.steamworks.SteamException: SteamAPI.init() failed',
      ),
    )!;

    expect(diagnosis.code, 'STEAM_API_FAILED');
    expect(diagnosis.fatal, isTrue);
  });

  test('音频初始化失败：ALC_INVALID_DEVICE → AUDIO_INIT_FAILED', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        lastLog: 'arc.util.ArcRuntimeException: Error initializing audio: ALC_INVALID_DEVICE',
      ),
    )!;

    expect(diagnosis.code, 'AUDIO_INIT_FAILED');
    expect(diagnosis.fatal, isTrue);
  });

  test('存档版本不兼容：Unsupported save version → SAVE_OR_MAP_INCOMPATIBLE', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: 1,
        lastLog:
            'mindustry.io.SaveIO\$SaveException: Unsupported save version: 11',
      ),
    )!;

    expect(diagnosis.code, 'SAVE_OR_MAP_INCOMPATIBLE');
    expect(diagnosis.fatal, isTrue);
  });

  test('底层原生崩溃：EXCEPTION_ACCESS_VIOLATION → NATIVE_JVM_CRASH', () {
    final diagnosis = diagnose(
      const CrashEvidence(
        exitCode: -1073741819,
        logTail:
            '# A fatal error has been detected by the Java Runtime Environment:\n'
            '#  EXCEPTION_ACCESS_VIOLATION (0xc0000005) at pc=0x00007ff9',
      ),
    )!;

    expect(diagnosis.code, 'NATIVE_JVM_CRASH');
    expect(diagnosis.action, CrashAction.openCrashFolder);
  });

  test('系统强杀：exitCode 137 且无其它崩溃日志 → PROCESS_KILLED_OOM', () {
    final diagnosis = diagnose(
      const CrashEvidence(exitCode: 137, launchSentinelLeft: true),
    )!;

    expect(diagnosis.code, 'PROCESS_KILLED_OOM');
    expect(diagnosis.action, CrashAction.raiseMemory);
  });

  test('扩展既有规则：unable to create native thread / AbstractMethodError / settings EOF', () {
    expect(
      diagnose(
        const CrashEvidence(
          exitCode: 1,
          logTail: 'java.lang.OutOfMemoryError: unable to create native thread',
        ),
      )?.code,
      'OUT_OF_MEMORY',
    );
    expect(
      diagnose(
        const CrashEvidence(
          exitCode: 1,
          crashReport:
              'java.lang.AbstractMethodError: Receiver class mod.Foo does not define '
              'method mindustry.world.Block.draw()',
        ),
      )?.code,
      'MOD_GAME_VERSION_MISMATCH',
    );
    expect(
      diagnose(
        const CrashEvidence(
          exitCode: 1,
          lastLog: 'java.io.EOFException while reading settings.bin',
        ),
      )?.code,
      'SETTINGS_OR_SAVE_CORRUPT',
    );
  });
}

const _bridgeAndroidVmConflictReport =
    'Mindustry has crashed. How unfortunate.\n'
    'Version: release build 160.8\n'
    'OS: Linux x64 (aarch64)\n'
    'Android API level: 36\n'
    'Java Version: 25.0.4.1-internal\n'
    'Mods: ice:Alpha-14375\n\n'
    'arc.util.ArcRuntimeException: java.lang.ExceptionInInitializerError\n'
    '\tat copper.bridge.v8.BridgeApplication.loop(BridgeApplication.java:113)\n'
    'Caused by: java.lang.RuntimeException: java.lang.NoSuchFieldException: accessFlags\n'
    '\tat universecore.platform.android.AndroidFieldAccessHelper.getField(AndroidFieldAccessHelper.java:51)\n'
    '\tat ice.world.meta.bundle.LocalizedText.<init>(LocalizedText.kt:18)\n'
    'Caused by: java.lang.NoSuchFieldException: accessFlags\n'
    '\tat java.base/java.lang.Class.getDeclaredField(Class.java:2382)\n'
    '\tat universecore.platform.android.AndroidFieldAccessHelper.getField(AndroidFieldAccessHelper.java:44)';

const _modMismatchReport =
    "The mod '[accent]Beta[][white]Mindy[]' (betamindy) has caused Mindustry "
    'to crash.\n'
    'Version: release build 160.3\n'
    'Java Version: 23.0.1\n'
    'Likely Cause: [accent]Beta[][white]Mindy[] (betamindy v1.25)\n'
    'Mods: betamindy:1.25\n'
    '\n'
    'java.lang.RuntimeException: java.lang.NoSuchMethodException: '
    'mindustry.ui.dialogs.ModsDialog.githubImportMod'
    '(java.lang.String,boolean)\n'
    '\tat betamindy.ui.MindyUILoader.lambda\$init\$6(MindyUILoader.java:97)';

const _modRuntimeReport =
    "The mod 'Reindustrialization' (reind) has caused Mindustry to crash.\n"
    'Likely Cause: Reindustrialization (reind vt25022301)\n'
    '\n'
    'java.lang.NullPointerException: Cannot invoke '
    '"mindustry.world.modules.LiquidModule.current()" because '
    '"building.liquids" is null\n'
    '\tat mindustry.world.blocks.production.GenericCrafter.update'
    '(GenericCrafter.java:88)\n'
    '\tat reind.world.ReindBlock.update(ReindBlock.java:42)';

const _outOfMemoryReport =
    'Mindustry has crashed. How unfortunate.\n'
    'Version: bleeding-edge build 104\n'
    '\n'
    'arc.util.ArcRuntimeException: java.lang.OutOfMemoryError: Java heap space\n'
    '\tat io.anuke.arc.collection.Array.<init>(Array.java:59)';

const _glFallbackLog =
    '[I] [GL] Version: OpenGL 4.6.0 / Intel / Intel(R) RaptorLake-S\n'
    '[I] [GL] Using OpenGL 2 API.\n'
    '[W] [GL] Intel GPU detected on previous launch. Due to memory corruption '
    'issues, OpenGL 3 support has been disabled for Intel GPUs.\n'
    "WARNING: 0:2: '' :  #version directive missing";

const _mixinReport =
    "The mod 'finalCampaign' (final-campaign) has caused Mindustry to crash.\n"
    'Likely Cause: finalCampaign (final-campaign v0.0.1)\n\n'
    'org.spongepowered.asm.mixin.transformer.throwables.MixinTransformerError: '
    'An unexpected critical error was encountered\n'
    '\tat org.spongepowered.asm.mixin.transformer.MixinProcessor.applyMixins'
    '(MixinProcessor.java:392)';

const _modAssetReport =
    "The mod 'finalCampaign' (final-campaign) has caused Mindustry to crash.\n"
    'Likely Cause: finalCampaign (final-campaign v0.0.1)\n\n'
    r'arc.util.ArcRuntimeException: Error reading file: '
    r'fcBundle\en_US.properties (absolute)';

const _arcMismatchReport =
    "The mod 'Game Info Imager' (game-info-imager) has caused Mindustry to "
    'crash.\n'
    'Likely Cause: Game Info Imager (game-info-imager v1.3)\n\n'
    "java.lang.NoSuchMethodError: 'arc.struct.Seq arc.struct.Seq.filter"
    "(arc.func.Boolf)'\n"
    '\tat imager.expand.GII_EventListeners.lambda\$load\$35'
    '(GII_EventListeners.java:290)';

const _noSuchFieldReport =
    "The mod 'finalCampaign' (final-campaign) has caused Mindustry to crash.\n"
    'Likely Cause: finalCampaign (final-campaign v0.0.1)\n\n'
    'java.lang.RuntimeException: java.lang.NoSuchFieldException: fraction\n'
    '\tat arc.util.Reflect.get(Reflect.java:56)\n'
    '\tat finalCampaign.feature.basicInfo.lambda\$buildUI\$8'
    '(basicInfo.java:51)';
