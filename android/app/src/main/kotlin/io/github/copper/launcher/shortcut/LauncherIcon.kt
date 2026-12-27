package io.github.copper.launcher.shortcut

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.util.Log
import io.github.copper.launcher.channel.DartCall

/**
 * 桌面图标跟随 App 内主题。
 *
 * 四个主题各有一个启用了 LAUNCHER 入口的 activity-alias（清单里 .IconXxx）。
 * 前台直接禁用当前活跃的 activity-alias 在不少 Android 系统/ROM 上会立刻杀掉或退出进程，
 * 因此 [setLauncherIcon] 仅记录待切换的目标主题，延后到 Activity 进入后台（onStop，非配置变更）
 * 或销毁（onDestroy）时再调用 [applyPendingIfNeeded] 落盘。
 */
object LauncherIcon {
    private const val TAG = "LauncherIcon"

    /** 主题名（ThemeColor.name）→ (清单里的 activity-alias 简单名, 清单默认是否启用) */
    private data class AliasSpec(
        val theme: String,
        val alias: String,
        val defaultEnabled: Boolean,
    )

    private val themeAliases = listOf(
        AliasSpec("copper", ".IconCopper", defaultEnabled = true),
        AliasSpec("titanium", ".IconTitanium", defaultEnabled = false),
        AliasSpec("thorium", ".IconThorium", defaultEnabled = false),
        AliasSpec("plastanium", ".IconPlastanium", defaultEnabled = false),
    )

    @Volatile
    private var pendingTheme: String? = null

    @DartCall
    fun setLauncherIcon(applicationContext: Context, theme: String) {
        val target = themeAliases.firstOrNull { it.theme == theme } ?: themeAliases.first()
        val manager = applicationContext.packageManager
        val packageName = applicationContext.packageName

        if (isAlreadyActive(manager, packageName, target)) {
            pendingTheme = null
            return
        }

        // 不在前台直接切 activity-alias，避免触发系统杀进程 / 退出软件；
        // 延后到 Activity 退到后台或销毁时统一生效。
        pendingTheme = target.theme
        Log.i(TAG, "已记录待切换桌面图标：${target.theme}（退到后台后生效）")
    }

    /**
     * 在 Activity 退到后台（且非横竖屏/深浅色配置变更）或销毁时应用挂起的图标切换。
     */
    fun applyPendingIfNeeded(applicationContext: Context) {
        val theme = pendingTheme ?: return
        pendingTheme = null

        val packageName = applicationContext.packageName
        val target = themeAliases.firstOrNull { it.theme == theme } ?: themeAliases.first()
        val manager = applicationContext.packageManager

        if (isAlreadyActive(manager, packageName, target)) return

        // debug / profile 的清单移除了这 4 个 alias（见 android/app/src/debug|profile/
        // AndroidManifest.xml），Dart 侧也只在 release 调用；这里仍兜一层：对不存在的组件
        // 调用 setComponentEnabledSetting 会抛 IllegalArgumentException，不让它打断流程。
        try {
            // 先启用目标再禁用其余：中间不出现「桌面没有启动入口」的时刻
            if (!isAliasEnabled(manager, packageName, target)) {
                setEnabled(manager, packageName, target.alias, true)
            }
            for (spec in themeAliases) {
                if (spec.alias == target.alias) continue
                if (isAliasEnabled(manager, packageName, spec)) {
                    setEnabled(manager, packageName, spec.alias, false)
                }
            }
            Log.i(TAG, "桌面图标已切到 ${target.theme}")
        } catch (error: IllegalArgumentException) {
            Log.w(TAG, "图标 alias 不存在（debug/profile 构建），跳过桌面图标切换", error)
        }
    }

    private fun isAlreadyActive(
        manager: PackageManager,
        packageName: String,
        target: AliasSpec,
    ): Boolean {
        return try {
            themeAliases.all { spec ->
                val enabled = isAliasEnabled(manager, packageName, spec)
                if (spec.alias == target.alias) enabled else !enabled
            }
        } catch (_: IllegalArgumentException) {
            // debug / profile 构建下 alias 不存在，按已就绪处理
            true
        }
    }

    private fun isAliasEnabled(
        manager: PackageManager,
        packageName: String,
        spec: AliasSpec,
    ): Boolean {
        val state = manager.getComponentEnabledSetting(
            ComponentName(packageName, packageName + spec.alias),
        )
        return when (state) {
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
            PackageManager.COMPONENT_ENABLED_STATE_DISABLED -> false
            else -> spec.defaultEnabled
        }
    }

    private fun setEnabled(
        manager: PackageManager,
        packageName: String,
        alias: String,
        enabled: Boolean,
    ) {
        val state = if (enabled) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
        else PackageManager.COMPONENT_ENABLED_STATE_DISABLED
        manager.setComponentEnabledSetting(
            ComponentName(packageName, packageName + alias),
            state,
            PackageManager.DONT_KILL_APP,
        )
    }
}
