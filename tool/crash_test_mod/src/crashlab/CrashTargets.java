package crashlab;

import arc.Core;
import arc.util.ArcRuntimeException;

import java.io.FileNotFoundException;
import java.net.InetSocketAddress;
import java.net.ServerSocket;
import java.net.SocketException;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.function.Supplier;

/// 全部崩溃用例
///
/// 每条用例对应 `lib/domain/crash/crash_rules.dart` 里的一个规则 id；能真实抛出的就
/// 真抛，环境类错误用真实异常类型带上典型报错文案，只为让诊断规则有文本可认
final class CrashTargets {
    /// 一条用例：id、触发方式说明、构造异常
    static final class Target {
        final String id;
        final String note;
        final Supplier<Throwable> make;

        Target(String id, String note, Supplier<Throwable> make) {
            this.id = id;
            this.note = note;
            this.make = make;
        }
    }

    static final Map<String, Target> ALL = new LinkedHashMap<>();

    static {
        put("JAVA_MISSING", "抛出「找不到 java 可执行文件」的 IOException", CrashTargets::javaMissing);
        put("JVM_START_FAILED", "伪造 JVM 启动参数报错（真实场景进程根本起不来）", CrashTargets::jvmStartFailed);
        put("OUT_OF_MEMORY", "真分配一个堆大小的数组，拿到真的 Java heap space", CrashTargets::outOfMemory);
        put("MOD_GAME_VERSION_MISMATCH", "抛出游戏端已不存在的方法 NoSuchMethodError", CrashTargets::modVersionMismatch);
        put("MIXIN_FAILED", "伪造 Mixin 注入失败报错", CrashTargets::mixinFailed);
        put("JAVA_VERSION_MISMATCH", "抛出 UnsupportedClassVersionError", CrashTargets::javaVersionMismatch);
        put("MOD_RUNTIME_ERROR", "在模组代码里真解引用一个 null，拿到真 NPE", CrashTargets::modRuntime);
        put("ARC_NATIVE_MISSING", "抛出 arc 类找不到的 NoClassDefFoundError", CrashTargets::arcNativeMissing);
        put("DATA_DIR_NOT_WRITABLE", "抛出「写 launchid.dat 失败」的 ArcRuntimeException", CrashTargets::dataDirNotWritable);
        put("BRIDGE_RUNTIME_FAILED", "伪造桥原生库 dlopen / ABI 不匹配", CrashTargets::bridgeRuntime);
        put("CONTENT_INIT_FAILED", "伪造内容初始化资源加载失败", CrashTargets::contentInitFailed);
        put("SETTINGS_OR_SAVE_CORRUPT", "真解析一个非法数字，拿到真 NumberFormatException", CrashTargets::settingsCorrupt);
        put("MOD_ASSET_MISSING", "抛出模组语言文件缺失的 FileNotFoundException", CrashTargets::modAssetMissing);
        put("GL_DRIVER", "伪造建不起 OpenGL 上下文", CrashTargets::glDriver);
        put("PORT_IN_USE", "真把 6567 端口绑定两次，拿到真 BindException", CrashTargets::portInUse);
        put("NON_FATAL_NETWORK", "抛出连接被重置的 SocketException", CrashTargets::nonFatalNetwork);
        put("NON_FATAL_GL_FALLBACK", "伪造走了 OpenGL 2 降级", CrashTargets::nonFatalGlFallback);
        put("NON_FATAL_SAVE_DUPLICATE", "伪造同区块两份存档", CrashTargets::nonFatalSaveDuplicate);
        put("NON_FATAL_MOD_NOISE", "伪造模组不兼容提示", CrashTargets::nonFatalModNoise);
        put("MOD_ATTRIBUTED_CRASH", "抛一个没归类的 RuntimeException，只靠报告归因", CrashTargets::modAttributedCrash);
    }

    private static void put(String id, String note, Supplier<Throwable> make) {
        ALL.put(id, new Target(id, note, make));
    }

    static List<String> ids() {
        return new ArrayList<>(ALL.keySet());
    }

    /// 把异常真的抛一次再抓回来，让栈里带模组帧
    ///
    /// 崩溃报告靠栈帧判断是哪个模组干的；直接 new 出来的异常没有栈，报告不会归因
    static Throwable capture(Throwable error) {
        try {
            throw error;
        } catch (Throwable caught) {
            return caught;
        }
    }

    private static Throwable runtime(String message) {
        return capture(new RuntimeException(message));
    }

    private static Throwable javaMissing() {
        return capture(new java.io.IOException("Cannot run program \"java\": error=2, No such file or directory"));
    }

    private static Throwable jvmStartFailed() {
        return runtime("Error occurred during initialization of VM: Invalid maximum heap size: -Xmx999g");
    }

    private static Throwable outOfMemory() {
        try {
            long max = Runtime.getRuntime().maxMemory();
            int size = (int) Math.min(max, Integer.MAX_VALUE - 8);
            byte[] hog = new byte[size];
            hog[0] = 1;
        } catch (OutOfMemoryError error) {
            System.gc();
            return capture(error);
        }
        return runtime("OutOfMemoryError: Java heap space");
    }

    private static Throwable modVersionMismatch() {
        return capture(new NoSuchMethodError("'mindustry.net.Net registerPacket(arc.struct.Seq)'"));
    }

    private static Throwable mixinFailed() {
        return runtime(
            "org.spongepowered.asm.mixin.transformer.throwables.MixinTransformerError: "
                + "An unexpected critical error was encountered");
    }

    private static Throwable javaVersionMismatch() {
        return capture(new UnsupportedClassVersionError(
            "mindustry/desktop/DesktopLauncher has been compiled by a more recent version "
                + "of the Java Runtime (class file version 65.0)"));
    }

    private static Throwable modRuntime() {
        try {
            Object value = null;
            value.toString();
        } catch (Throwable error) {
            return error;
        }
        return runtime("unreachable");
    }

    private static Throwable arcNativeMissing() {
        return capture(new NoClassDefFoundError("arc/graphics/GL20"));
    }

    private static Throwable dataDirNotWritable() {
        String path = Core.settings.getDataDirectory().child("launchid.dat").absolutePath();
        return capture(new ArcRuntimeException("Error writing file: \"" + path + "\" (absolute)"));
    }

    private static Throwable bridgeRuntime() {
        return capture(new UnsatisfiedLinkError(
            "dlopen failed: library \"libcopperbridge.so\" not found: no matching abi"));
    }

    private static Throwable contentInitFailed() {
        return runtime("arc.util.ArcRuntimeException: Couldn't load dependencies of asset: contentinit");
    }

    private static Throwable settingsCorrupt() {
        try {
            Integer.parseInt("\u2212");
        } catch (Throwable error) {
            return error;
        }
        return runtime("NumberFormatException: For input string: \"-\"");
    }

    private static Throwable modAssetMissing() {
        return capture(new FileNotFoundException("fcBundle\\en_US.properties"));
    }

    private static Throwable glDriver() {
        return runtime("Could not create GL context: GLFW error 65542");
    }

    private static Throwable portInUse() {
        try {
            ServerSocket first = new ServerSocket();
            first.setReuseAddress(false);
            first.bind(new InetSocketAddress(6567));
            try (ServerSocket second = new ServerSocket(6567)) {
                return runtime("Address already in use: bind");
            }
        } catch (Throwable error) {
            return error;
        }
    }

    private static Throwable nonFatalNetwork() {
        return capture(new SocketException("Connection reset"));
    }

    private static Throwable nonFatalGlFallback() {
        return runtime("Using OpenGL 2 API.");
    }

    private static Throwable nonFatalSaveDuplicate() {
        return runtime(
            "Sector serpulo#170 has two corresponding saves: "
                + "sector-serpulo-170.msav and -cloud-aeef5428.msav");
    }

    private static Throwable nonFatalModNoise() {
        return runtime("Incompatible mods detected: crash-lab");
    }

    private static Throwable modAttributedCrash() {
        return runtime("Cannot find center");
    }
}
