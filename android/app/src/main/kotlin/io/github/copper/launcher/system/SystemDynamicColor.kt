package io.github.copper.launcher.system

import android.content.Context
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * 读取系统动态主题色（Android 12+ Material You / Monet，如 OriginOS / Pixel）。
 *
 * 单独挂在轻量 [MethodChannel] 上，避免为了单次取色改动 pubspec 依赖或重跑通道生成器。
 */
object SystemDynamicColor {
    private const val CHANNEL = "io.github.copper.launcher/dynamic_color"

    fun register(messenger: BinaryMessenger, applicationContext: Context) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAccentColor" -> result.success(readSystemAccentColor(applicationContext))
                else -> result.notImplemented()
            }
        }
    }

    fun clear(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(null)
    }

    private fun readSystemAccentColor(context: Context): Int? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return null
        return try {
            context.getColor(android.R.color.system_accent1_500)
        } catch (_: Exception) {
            null
        }
    }
}
