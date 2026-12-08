package crashlab;

import arc.Core;
import arc.Events;
import arc.files.Fi;
import arc.util.Log;
import mindustry.Vars;
import mindustry.game.EventType.ClientLoadEvent;
import mindustry.mod.Mod;
import mindustry.net.CrashHandler;
import mindustry.ui.Styles;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/// 崩溃诊断测试模组
///
/// 默认不触发；主菜单 → 设置 里多一个「崩溃测试」分类，点一条用例就让游戏崩一次。
/// 也可以免点击自动触发：启动参数 `-Dcrashlab.target=<id>`（JVM 参数）或游戏参数
/// `--crashlab=<id>`；mods\copper-crash-lab\crash-target.txt 作为第三个备选入口
public class CrashLabMod extends Mod {
    private static final String TAG = "[crash-lab]";
    private static final String TARGET_FILE_NAME = "crash-target.txt";
    private static final String CURSOR_FILE_NAME = "cursor.txt";
    private static final String TARGET_PROPERTY = "crashlab.target";
    private static final String SETTINGS_CATEGORY = "崩溃测试";
    private static final String TARGET_FILE_TEMPLATE =
        "# 崩溃诊断测试：写规则 id 自动触发；off 不自动触发；cycle 每次启动跑下一条；selftest 只写报告\n"
            + "# 启动参数 -Dcrashlab.target=<id> 优先级高于本文件；也可以点主菜单「设置 → 崩溃测试」里的按钮\n"
            + "off\n";
    private static final Pattern GAME_ARG_PATTERN = Pattern.compile("--crashlab=([\\w-]+)");

    @Override
    public void init() {
        Events.on(ClientLoadEvent.class, event -> onClientLoad());
    }

    private void onClientLoad() {
        installSettingsEntry();

        Fi targetFile = configTargetFile();
        String target = launchTarget();
        if (target == null) {
            target = readTargetFile(targetFile);
        }
        if (target == null || target.equals("OFF") || target.equals("NONE")) {
            Log.info("@ 默认不触发；进「设置 → 崩溃测试」点按钮，或用 -Dcrashlab.target=<id> 启动", TAG);
            return;
        }
        if (target.equals("SELFTEST")) {
            selftest();
            return;
        }
        if (target.equals("CYCLE")) {
            target = nextInCycle();
            if (target == null) {
                return;
            }
        }
        if (!CrashTargets.ALL.containsKey(target)) {
            Log.err("@ 未知用例 @；可选：@", TAG, target, String.join(", ", CrashTargets.ids()));
            return;
        }
        Log.info("@ 启动参数触发 @（@）", TAG, target, CrashTargets.ALL.get(target).note);
        crash(target);
    }

    // ---------- 游戏内入口 ----------

    /// 往设置对话框里加一个「崩溃测试」分类，每条用例一个按钮
    private void installSettingsEntry() {
        if (Vars.ui == null || Vars.ui.settings == null) {
            Log.err("@ 设置对话框还没就绪，崩溃测试入口没装上", TAG);
            return;
        }
        Vars.ui.settings.addCategory(SETTINGS_CATEGORY, table -> {
            table.add("点一条用例立刻让游戏崩掉；报告写进 crashes，启动器会按规则给出诊断").left().padBottom(10f).row();
            for (CrashTargets.Target target : CrashTargets.ALL.values()) {
                table.button(target.id + "  " + target.note, Styles.flatt, () -> crash(target.id))
                    .growX().left().height(48f).pad(3f).row();
            }
        });
        rebuildSettingsMenu();
    }

    /// 分类列表是设置对话框构造时建的；加完分类后刷新一次左侧菜单
    private static void rebuildSettingsMenu() {
        try {
            java.lang.reflect.Method method = Vars.ui.settings.getClass().getDeclaredMethod("rebuildMenu");
            method.setAccessible(true);
            method.invoke(Vars.ui.settings);
        } catch (Throwable error) {
            Log.err("@ 设置菜单刷新失败，重开设置页后可见：@", TAG, error.toString());
        }
    }

    // ---------- 触发来源 ----------

    /// JVM 参数优先，其次游戏参数，最后 sun.java.command 兜底
    private String launchTarget() {
        String property = System.getProperty(TARGET_PROPERTY);
        if (property != null && !property.trim().isEmpty()) {
            return property.trim().toUpperCase(Locale.ROOT);
        }
        String[] args = platformArgs();
        if (args != null) {
            for (String arg : args) {
                if (arg == null) {
                    continue;
                }
                if (arg.startsWith("--crashlab=")) {
                    return arg.substring("--crashlab=".length()).trim().toUpperCase(Locale.ROOT);
                }
            }
        }
        Matcher matcher = GAME_ARG_PATTERN.matcher(
            String.valueOf(System.getProperty("sun.java.command", "")));
        if (matcher.find()) {
            return matcher.group(1).toUpperCase(Locale.ROOT);
        }
        return null;
    }

    /// 桌面端的 DesktopLauncher 把游戏参数存在 args 字段里；桥 / 其它端拿不到就返回空
    private static String[] platformArgs() {
        try {
            Object platform = Vars.platform;
            if (platform == null) {
                return null;
            }
            Object value = platform.getClass().getField("args").get(platform);
            return value instanceof String[] ? (String[]) value : null;
        } catch (Throwable ignored) {
            return null;
        }
    }

    private Fi configTargetFile() {
        Fi folder = getConfigFolder();
        Fi file = folder.child(TARGET_FILE_NAME);
        if (!file.exists()) {
            file.writeString(TARGET_FILE_TEMPLATE);
        }
        return file;
    }

    private static String readTargetFile(Fi file) {
        return firstLineOf(file.readString());
    }

    /// 取第一行有效内容，忽略空行与 # 注释，转成大写
    private static String firstLineOf(String text) {
        for (String line : text.split("\n")) {
            String trimmed = line.trim();
            if (trimmed.isEmpty() || trimmed.startsWith("#")) {
                continue;
            }
            return trimmed.toUpperCase(Locale.ROOT);
        }
        return "";
    }

    /// 循环模式：按 cursor.txt 取下一个用例，跑完就停在原地
    private String nextInCycle() {
        Fi cursorFile = getConfigFolder().child(CURSOR_FILE_NAME);
        int cursor = 0;
        if (cursorFile.exists()) {
            try {
                cursor = Integer.parseInt(cursorFile.readString().trim());
            } catch (NumberFormatException ignored) {
                cursor = 0;
            }
        }
        if (cursor >= CrashTargets.ALL.size()) {
            cursorFile.writeString(String.valueOf(cursor));
            Log.info(
                "@ 已跑完全部 @ 个用例；删掉 @ 可从头再来",
                TAG,
                CrashTargets.ALL.size(),
                cursorFile.absolutePath());
            return null;
        }
        String target = CrashTargets.ids().get(cursor);
        cursorFile.writeString(String.valueOf(cursor + 1));
        return target;
    }

    // ---------- 出报告并退出 ----------

    private void crash(String target) {
        CrashTargets.Target entry = CrashTargets.ALL.get(target);
        Log.info("@ 触发用例 @（@）", TAG, target, entry.note);

        String report = CrashHandler.createReport(entry.make.get());
        Fi reportsDir = Core.settings.getDataDirectory().child("crashes");
        reportsDir.mkdirs();
        Fi reportFile = reportsDir.child(
            "crash-report-" + new SimpleDateFormat("MM_dd_yyyy_HH_mm_ss", Locale.US).format(new Date()) + ".txt");
        reportFile.writeString(report);

        clearLaunchSentinel();
        Log.info("@ 报告写到 @；随后以退出码 1 退出", TAG, reportFile.absolutePath());
        System.out.flush();
        System.exit(1);
    }

    /// 自检模式：把全部用例的报告都写出来，不按崩溃退出
    ///
    /// 用来离线核对规则匹配；别在真实版本数据目录里跑，报告会留在 crashes 里
    private void selftest() {
        Fi reportsDir = Core.settings.getDataDirectory().child("crashes");
        reportsDir.mkdirs();
        for (CrashTargets.Target entry : CrashTargets.ALL.values()) {
            Fi reportFile = reportsDir.child(
                "crash-report-selftest-" + entry.id.toLowerCase(Locale.ROOT) + ".txt");
            reportFile.writeString(CrashHandler.createReport(entry.make.get()));
        }
        clearLaunchSentinel();
        Log.info(
            "@ 自检：写了 @ 份报告到 @，不按崩溃退出",
            TAG,
            CrashTargets.ALL.size(),
            reportsDir.absolutePath());
        System.out.flush();
        System.exit(0);
    }

    /// 正常退出才删的启动哨兵；这里提前删掉，免得下次启动被当成上次崩溃而跳过模组
    private static void clearLaunchSentinel() {
        if (Vars.launchIDFile != null) {
            Vars.launchIDFile.delete();
        }
    }
}
