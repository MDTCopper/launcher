package io.github.copper.launcher.launch

import android.app.Activity
import android.content.Context
import android.content.Intent
import dalvik.system.DelegateLastClassLoader
import io.github.copper.launcher.channel.DartAsyncCall
import io.github.copper.launcher.channel.DartCall
import io.github.copper.launcher.game.GameProcess
import io.github.copper.launcher.game.MindustryActivity
import java.io.File
import java.lang.reflect.InvocationTargetException

/**
 * `android-wrapper` 的入口：在 ART 上直接运行未修改的 Mindustry 安卓 APK。
 *
 * 分两步调用：[buildWrapper] 在后台线程准备 overlay DEX 与原生库缓存；
 * [launchWrapper] 把 wrapper jar 和参数交给占位 Activity，由组件工厂在 `:mdt_process` 里启动。
 */
object Wrapper {
    /**
     * 在后台线程调用 `copper.wrapper.Wrapper.build(args)`，构建或校验缓存。
     *
     * 标为异步：生成器放进独立 `Thread`，结果回主线程，不阻塞平台通道。
     */
    @DartAsyncCall
    fun buildWrapper(wrapperPath: String, args: Array<String>) {
        val jar = File(wrapperPath)
        if (!jar.exists()) {
            throw RuntimeException("wrapper jar not existed: ${jar.absolutePath}")
        }

        // Android 14+ DCL 要求动态加载的 jar 为只读，否则抛 SecurityException
        jar.setReadOnly()
        val classLoader = DelegateLastClassLoader(jar.absolutePath, Wrapper::class.java.classLoader)
        try {
            classLoader
                .loadClass(ENTRY)
                .getDeclaredMethod("build", Array<String>::class.java)
                .invoke(null, args as Any)
        } catch (error: InvocationTargetException) {
            val cause = error.targetException ?: error
            throw RuntimeException("failed to build wrapper: ${cause.message}", cause)
        } catch (error: Throwable) {
            throw RuntimeException("failed to build wrapper: ${error.message}", error)
        }
    }

    /** 通过 [MindustryActivity] 启动 wrapper，传入 wrapper jar 与参数。 */
    @DartCall
    @Suppress("DEPRECATION")
    fun launchWrapper(wrapperPath: String, activityContext: Context, args: Array<String>) {
        val jar = File(wrapperPath)
        if (!jar.exists()) {
            throw RuntimeException("wrapper jar not existed: ${jar.absolutePath}")
        }

        jar.setReadOnly()
        // 上一局可能留下占位进程；清理后再启动新的 :mdt_process
        GameProcess.killGameProcess(activityContext.applicationContext)
        val intent = Intent(activityContext, MindustryActivity::class.java)
        intent.putExtra(EXTRA_WRAPPER_JAR, jar.absolutePath)
        intent.putExtra(EXTRA_WRAPPER_ARGS, args)
        activityContext.startActivity(intent)
        if (activityContext is Activity) {
            activityContext.overridePendingTransition(
                android.R.anim.fade_in,
                android.R.anim.fade_out,
            )
        }
    }

    internal const val ENTRY = "copper.wrapper.Wrapper"
    internal const val EXTRA_WRAPPER_JAR = "copper_wrapper_jar"
    internal const val EXTRA_WRAPPER_ARGS = "copper_wrapper_args"
}
