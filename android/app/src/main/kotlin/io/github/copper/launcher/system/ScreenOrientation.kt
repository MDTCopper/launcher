package io.github.copper.launcher.system

import android.app.Activity
import android.content.Context
import android.content.pm.ActivityInfo
import android.util.Log
import io.github.copper.launcher.channel.DartCall

/**
 * 启动器屏幕方向。
 *
 * 清单里 MainActivity / SilentLaunchActivity 的方向是 `user`：系统旋转锁打开时遵循锁，
 * 没锁时跟随传感器。用户打开设置里的「横屏锁定」后，这里把当前 Activity 覆盖成
 * `constant_landscape`（`SCREEN_ORIENTATION_LANDSCAPE`），关闭则恢复 `user`。
 *
 * 持久化到 SharedPreferences 是为了赶在 Dart / Flutter 起来之前就能应用方向
 * （[applyTo] 在 Activity.onCreate 早期调用），避免先从系统方向转一下再被纠正。
 *
 * ## 与游戏侧的共享契约（另一 lane 写 settings.bin 时依赖，不能改）
 *
 * - 文件名：[PREFS] = `copper_launcher_orientation`
 * - 键：[KEY_LANDSCAPE_LOCK] = `landscape_lock`（Boolean）
 */
object ScreenOrientation {
    private const val TAG = "ScreenOrientation"

    /** SharedPreferences 文件名：横屏锁定的跨侧共享契约 */
    const val PREFS = "copper_launcher_orientation"

    /** 横屏锁定开关的键：跨侧共享契约 */
    const val KEY_LANDSCAPE_LOCK = "landscape_lock"

    /**
     * Dart 侧切换「横屏锁定」：先同步写盘，再立刻应用当前 Activity 的方向
     *
     * 用 `commit()` 而不是 `apply()`：游戏在独立进程（`:mdt_process`）里读同一份 prefs，
     * 异步落盘会留下「启动器刚写完、游戏进程已经读」的窗口，读到旧值就退化成跟随系统。
     * 这个开关只在用户手动切换时写一次，同步写盘的开销可以忽略。
     *
     * `activityContext` 由生成层注入（见 channel/DartCall.kt），Dart 侧只传 [locked]。
     */
    @DartCall
    fun setLandscapeLock(activityContext: Activity, locked: Boolean) {
        activityContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putBoolean(KEY_LANDSCAPE_LOCK, locked)
            .commit()
        activityContext.requestedOrientation = orientationFor(locked)
        Log.i(TAG, "横屏锁定：${if (locked) "开" else "关"}")
    }

    /**
     * Activity 启动早期按存的偏好设置方向（Dart / Flutter 起来前即可生效）
     *
     * 没写过偏好就是「关」，即 `user` 跟随系统旋转锁。
     */
    fun applyTo(activity: Activity) {
        val locked = activity.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getBoolean(KEY_LANDSCAPE_LOCK, false)
        activity.requestedOrientation = orientationFor(locked)
    }

    /** 锁定 → 横屏（可正反翻转）；不锁 → user（有系统旋转锁时遵循锁，无锁时跟随传感器） */
    private fun orientationFor(locked: Boolean): Int =
        if (locked) ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
        else ActivityInfo.SCREEN_ORIENTATION_USER
}
