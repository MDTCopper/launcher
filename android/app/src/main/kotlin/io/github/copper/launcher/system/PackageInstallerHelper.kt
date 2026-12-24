package io.github.copper.launcher.system

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Log
import io.github.copper.launcher.channel.DartCall

/** Android 应用内 APK 更新所需的「安装未知应用」权限查询与系统设置页跳转。 */
object PackageInstallerHelper {
    private const val TAG = "CopperInstaller"

    /** 当前应用是否已获准拉起系统安装器安装 APK（Android 8.0 以下默认允许）。 */
    @DartCall
    fun canRequestPackageInstalls(applicationContext: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return true
        return try {
            applicationContext.packageManager.canRequestPackageInstalls()
        } catch (error: Throwable) {
            Log.w(TAG, "cannot query canRequestPackageInstalls", error)
            false
        }
    }

    /** 打开本应用的「安装未知应用」授权页，便于用户授权后返回重新安装。 */
    @DartCall
    fun openUnknownAppSourcesSettings(activityContext: Activity): Boolean {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:${activityContext.packageName}"),
            )
        } else {
            Intent(Settings.ACTION_SECURITY_SETTINGS)
        }
        return try {
            activityContext.startActivity(intent)
            true
        } catch (error: Throwable) {
            Log.w(TAG, "cannot open unknown app sources settings", error)
            false
        }
    }
}
