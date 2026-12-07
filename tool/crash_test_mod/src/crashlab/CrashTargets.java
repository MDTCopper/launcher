package crashlab;

import arc.Core;
import arc.files.Fi;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.function.Supplier;

/// 模组可能导致的问题
///
/// 每条用例对应 `lib/domain/crash/crash_rules.dart` 里的一个模组相关规则 id；能真出的就真出，
/// 需要加载器或更高 Java 才能复现的按典型报错文案模拟。环境类崩溃（Java 缺失、数据目录不可写、
/// 显卡驱动等）不是模组的问题，本模组不伪造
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
        put("MOD_GAME_VERSION_MISMATCH", "反射调用已被移除的游戏方法，真拿 NoSuchMethodException", CrashTargets::modVersionMismatch);
        put("JAVA_VERSION_MISMATCH", "模拟：模组按更高 Java 版本编译", CrashTargets::javaVersionMismatch);
        put("MOD_RUNTIME_ERROR", "在模组代码里真解引用 null，拿到真 NPE", CrashTargets::modRuntime);
        put("MIXIN_FAILED", "模拟：模组 Mixin 注入失败", CrashTargets::mixinFailed);
        put("CONTENT_INIT_FAILED", "模拟：模组内容初始化失败", CrashTargets::contentInitFailed);
        put("MOD_ASSET_MISSING", "真读模组自己缺失的资源文件", CrashTargets::modAssetMissing);
        put("OUT_OF_MEMORY", "模组真吃满堆内存", CrashTargets::outOfMemory);
        put("MOD_ATTRIBUTED_CRASH", "模组抛一个没归类的 RuntimeException", CrashTargets::modAttributedCrash);
        put("NON_FATAL_MOD_NOISE", "模拟：模组元数据 / 资源提示类噪声", CrashTargets::nonFatalModNoise);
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

    /// 模组按老版本游戏编的，调了一个这版已经不存在的方法；用反射让它真的失败
    private static Throwable modVersionMismatch() {
        try {
            Class<?> dialogs = Class.forName("mindustry.ui.dialogs.ModsDialog");
            dialogs.getMethod("githubImportMod", String.class, boolean.class);
        } catch (Throwable error) {
            return error;
        }
        return runtime(
            "java.lang.NoSuchMethodException: "
                + "mindustry.ui.dialogs.ModsDialog.githubImportMod(java.lang.String,boolean)");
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

    private static Throwable mixinFailed() {
        return runtime(
            "org.spongepowered.asm.mixin.transformer.throwables.MixinTransformerError: "
                + "An unexpected critical error was encountered");
    }

    private static Throwable contentInitFailed() {
        return runtime("arc.util.ArcRuntimeException: Couldn't load dependencies of asset: contentinit");
    }

    /// 模组包里少了资源，读的时候真的失败；Arc 的报错行自带文件路径
    private static Throwable modAssetMissing() {
        try {
            getConfigFolderOfMod().child("assets").child("definitely-missing.png").readString();
        } catch (Throwable error) {
            return error;
        }
        return runtime("arc.util.ArcRuntimeException: Error reading file: definitely-missing.png");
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

    private static Throwable modAttributedCrash() {
        return runtime("Cannot find center");
    }

    private static Throwable nonFatalModNoise() {
        return runtime("Incompatible mods detected: copper-crash-lab");
    }

    /// 模组自己的配置目录（`<数据目录>/mods/copper-crash-lab`）
    private static Fi getConfigFolderOfMod() {
        return Core.settings.getDataDirectory().child("mods").child("copper-crash-lab");
    }
}
