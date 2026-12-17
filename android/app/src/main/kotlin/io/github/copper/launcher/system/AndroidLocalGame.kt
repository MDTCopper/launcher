package io.github.copper.launcher.system

import android.content.Context
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * 查询手机上已安装的独立版 Mindustry 信息（包名、版本名、版本号与默认外部数据目录）。
 *
 * 单独挂在轻量 [MethodChannel] 上，不改动 pubspec 依赖。
 */
object AndroidLocalGame {
    private const val CHANNEL = "io.github.copper.launcher/android_local_game"

    private val candidatePackages = listOf(
        "io.anuke.mindustry",
        "io.anuke.mindustry.be",
    )

    fun register(messenger: BinaryMessenger, applicationContext: Context) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getInstalledMindustryInfo" -> result.success(readInstalledInfo(applicationContext))
                else -> result.notImplemented()
            }
        }
    }

    fun clear(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(null)
    }

    private fun readInstalledInfo(context: Context): Map<String, Any?>? {
        val pm = context.packageManager
        for (pkg in candidatePackages) {
            val info = getPackageInfoCompat(pm, pkg) ?: continue
            val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                info.longVersionCode
            } else {
                @Suppress("DEPRECATION")
                info.versionCode.toLong()
            }
            return mapOf(
                "packageName" to pkg,
                "versionName" to info.versionName,
                "versionCode" to versionCode,
                "dataDir" to "/storage/emulated/0/Android/data/$pkg/files",
            )
        }
        return null
    }

    private fun getPackageInfoCompat(pm: PackageManager, pkg: String): PackageInfo? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.getPackageInfo(pkg, PackageManager.PackageInfoFlags.of(0))
            } else {
                @Suppress("DEPRECATION")
                pm.getPackageInfo(pkg, 0)
            }
        } catch (_: Exception) {
            null
        }
    }
}
