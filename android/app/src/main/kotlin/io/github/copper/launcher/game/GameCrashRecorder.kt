package io.github.copper.launcher.game

import android.app.Application
import android.content.Context
import android.os.Build
import android.util.Log
import io.github.copper.launcher.channel.DartCall
import java.io.File
import java.io.PrintWriter
import java.io.StringWriter
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.atomic.AtomicInteger

/**
 * `:mdt_process` 游戏进程的崩溃日志兜底落盘器。
 *
 * `android-wrapper`（ART 直跑 APK）或 `android-bridge` 在游戏 `CrashSender` 接管前
 * 抛出的未捕获异常、以及组件工厂启动阶段异常，原本不会写入实例数据目录下的
 * `crashes/crash-report-*.txt`。本类在 `:mdt_process` 挂载未捕获异常处理器并接住
 * 启动期失败，将完整堆栈落盘到 `<dataDir>/crashes/`，同时通过跨进程标记把路径带回
 * 主进程供崩溃诊断直接读取。
 */
object GameCrashRecorder {
    private const val TAG = "CopperCrash"
    private const val LAST_CRASH_MARKER = "game-crash-report.marker"

    @Volatile
    private var appContext: Context? = null

    @Volatile
    private var activeDataDir: String? = null

    @Volatile
    private var activeMode: String = "unknown"

    @Volatile
    private var installed: Boolean = false

    private val writeLock = Any()
    private val reportSequence = AtomicInteger(0)
    private val recordingInProgress = object : ThreadLocal<Boolean>() {
        override fun initialValue(): Boolean = false
    }

    /** 在 `:mdt_process` 启动时安装未捕获异常兜底处理器，并清掉上一局残留标记。 */
    internal fun install(application: Application) {
        val ctx = application.applicationContext
        appContext = ctx
        clearLastCrashMarker(ctx)
        if (installed) return
        installed = true

        val previous = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, throwable ->
            val alreadyRecording = recordingInProgress.get() == true
            if (!alreadyRecording) {
                recordingInProgress.set(true)
                try {
                    recordCrash(
                        context = appContext,
                        mode = activeMode,
                        error = throwable,
                        dataDir = activeDataDir,
                        threadName = thread.name,
                    )
                } catch (ignored: Throwable) {
                    Log.w(TAG, "failed to persist uncaught game crash", ignored)
                } finally {
                    recordingInProgress.set(false)
                }
            }
            previous?.uncaughtException(thread, throwable)
        }
    }

    /** 记录当前这局游戏的数据目录与运行模式（`android-wrapper` / `android-bridge`）。 */
    internal fun setActiveLaunch(dataDir: String?, mode: String) {
        activeDataDir = dataDir?.takeIf { it.isNotBlank() }
        activeMode = mode
    }

    /** 从桥或 wrapper 参数里提取 `-D` / `--data` / `--data-dir` 指向的数据目录。 */
    internal fun extractDataDirFromArgs(args: Array<String>?): String? {
        if (args == null || args.isEmpty()) return null
        for (i in 0 until args.size - 1) {
            val flag = args[i]
            if (flag == "-D" || flag == "--data" || flag == "--data-dir" || flag == "--game-data") {
                val value = args[i + 1].trim()
                if (value.isNotEmpty()) return value
            }
        }
        return null
    }

    /**
     * 将崩溃堆栈写入 `<dataDir>/crashes/crash-report-<时间>.txt`，并把绝对路径记进
     * `filesDir/game-crash-report.marker` 供主进程读取。
     *
     * 首选目录不可写时依次回退至应用外部存储与内部存储的 `crashes/` 目录。
     */
    internal fun recordCrash(
        context: Context? = null,
        mode: String = activeMode,
        error: Throwable,
        dataDir: String? = activeDataDir,
        threadName: String? = null,
    ): File? {
        val ctx = context ?: appContext
        val candidateDirs = resolveCandidateCrashesDirs(ctx, dataDir)
        if (candidateDirs.isEmpty()) return null

        val now = Date()
        val stamp = SimpleDateFormat("MM_dd_yyyy_HH_mm_ss_SSS", Locale.US).format(now)
        val seq = reportSequence.incrementAndGet()
        val trace = StringWriter()
        PrintWriter(trace).use { error.printStackTrace(it) }
        val content = buildString {
            appendLine("Mindustry has crashed. How unfortunate.")
            appendLine("Mode: $mode")
            appendLine("Thread: ${threadName ?: Thread.currentThread().name}")
            appendLine(
                "Android: ${Build.VERSION.RELEASE} (SDK ${Build.VERSION.SDK_INT}), " +
                    "ABI: ${Build.SUPPORTED_ABIS.joinToString(",")}",
            )
            appendLine(
                "Time: ${SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ssZ", Locale.US).format(now)}",
            )
            appendLine()
            append(trace.toString())
        }

        synchronized(writeLock) {
            for (crashesDir in candidateDirs) {
                try {
                    if (!crashesDir.exists() && !crashesDir.mkdirs() && !crashesDir.isDirectory) {
                        Log.w(TAG, "cannot create crash dir $crashesDir")
                        continue
                    }
                    val reportFile = File(crashesDir, "crash-report-${stamp}_$seq.txt")
                    reportFile.writeText(content)
                    if (ctx != null) {
                        writeLastCrashMarker(ctx, reportFile.absolutePath)
                    }
                    Log.e(TAG, "recorded game crash ($mode) -> ${reportFile.absolutePath}", error)
                    return reportFile
                } catch (ioError: Throwable) {
                    Log.w(TAG, "cannot write crash report into $crashesDir", ioError)
                }
            }
        }
        return null
    }

    /** 读取并清除 `:mdt_process` 写下的最近一份崩溃报告路径；没有时返回 null。 */
    @DartCall
    fun consumeLastGameCrashReportPath(applicationContext: Context): String? {
        val marker = crashMarker(applicationContext)
        if (!marker.exists()) return null
        val path = try {
            marker.readText().trim().takeIf { it.isNotEmpty() }
        } catch (error: Throwable) {
            Log.w(TAG, "cannot read crash marker", error)
            null
        }
        if (!marker.delete()) {
            Log.w(TAG, "cannot delete crash marker")
        }
        return path
    }

    private fun resolveCandidateCrashesDirs(context: Context?, dataDir: String?): List<File> {
        val dirs = LinkedHashSet<File>()
        val explicit = dataDir?.trim()?.takeIf { it.isNotEmpty() }
        if (explicit != null) dirs.add(File(explicit, "crashes"))
        val external = context?.getExternalFilesDir(null)
        if (external != null) dirs.add(File(external, "crashes"))
        val internal = context?.filesDir
        if (internal != null) dirs.add(File(internal, "crashes"))
        return dirs.toList()
    }

    private fun writeLastCrashMarker(context: Context, reportPath: String) {
        try {
            val marker = crashMarker(context)
            val parent = marker.parentFile
            if (parent != null && !parent.exists()) {
                parent.mkdirs()
            }
            val tmp = File(
                parent ?: context.filesDir,
                "$LAST_CRASH_MARKER.tmp.${android.os.Process.myPid()}.${reportSequence.get()}",
            )
            tmp.writeText(reportPath)
            if (!tmp.renameTo(marker)) {
                marker.writeText(reportPath)
                tmp.delete()
            }
        } catch (error: Throwable) {
            Log.w(TAG, "cannot write crash marker", error)
        }
    }

    private fun clearLastCrashMarker(context: Context) {
        val marker = crashMarker(context)
        if (marker.exists() && !marker.delete()) {
            Log.w(TAG, "cannot clear crash marker")
        }
    }

    private fun crashMarker(context: Context): File =
        File(context.filesDir, LAST_CRASH_MARKER)
}
