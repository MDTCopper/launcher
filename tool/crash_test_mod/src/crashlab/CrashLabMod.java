package crashlab;

import arc.Core;
import arc.Events;
import arc.files.Fi;
import arc.util.Log;
import mindustry.Vars;
import mindustry.game.EventType.ClientLoadEvent;
import mindustry.mod.Mod;
import mindustry.net.CrashHandler;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/// 崩溃诊断测试模组
///
/// 主菜单加载完后读 `<数据目录>/mods/copper-crash-lab/crash-target.txt`：写规则 id 就跑
/// 那一条；写 cycle 按顺序一条条来；写 selftest 只把全部报告写出来；写 off 不做事。
/// 触发时用游戏自己的报告生成器写 crash-report，再以退出码 1 退出，启动器看到的就是一局崩溃
public class CrashLabMod extends Mod {
    private static final String TAG = "[crash-lab]";
    private static final String TARGET_FILE_NAME = "crash-target.txt";
    private static final String CURSOR_FILE_NAME = "cursor.txt";
    private static final String TARGET_FILE_TEMPLATE =
        "# 崩溃诊断测试：写下面任一 id 只跑那一条；cycle 按顺序跑；selftest 只生成报告；off 关闭\n"
            + "cycle\n"
            + "# 可选 id 见 tool/crash_test_mod/README.md 或游戏日志里的列表\n";

    @Override
    public void init() {
        Events.on(ClientLoadEvent.class, event -> run());
    }

    private void run() {
        Fi folder = getConfigFolder();
        Fi targetFile = folder.child(TARGET_FILE_NAME);
        if (!targetFile.exists()) {
            targetFile.writeString(TARGET_FILE_TEMPLATE);
        }

        String target = firstLineOf(targetFile.readString());
        if (target.isEmpty()) {
            target = "cycle";
        }

        if (target.equals("OFF") || target.equals("NONE")) {
            Log.info("@ 已关闭；改 @ 里的内容再启动", TAG, targetFile.absolutePath());
            return;
        }
        if (target.equals("SELFTEST")) {
            selftest();
            return;
        }
        if (target.equals("CYCLE")) {
            target = nextInCycle(folder);
            if (target == null) {
                return;
            }
        }
        if (!CrashTargets.ALL.containsKey(target)) {
            Log.err(
                "@ 未知用例 @；可选：@",
                TAG,
                target,
                String.join(", ", CrashTargets.ids()));
            return;
        }
        crash(target);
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
    private String nextInCycle(Fi folder) {
        Fi cursorFile = folder.child(CURSOR_FILE_NAME);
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
