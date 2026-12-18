package io.github.copper.launcher.system

import android.app.Activity
import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.lang.ref.WeakReference

/**
 * 手机本地独立版 Mindustry 探测与 SAF 存档目录读取。
 *
 * 单独挂在轻量 [MethodChannel] 上，不改动 pubspec 依赖：
 * - `getInstalledMindustryInfo`：查询已安装的包名、版本信息、默认数据路径与系统 SDK 版本。
 * - `pickDataDirViaSaf`：拉起带 `EXTRA_INITIAL_URI` 的 `ACTION_OPEN_DOCUMENT_TREE`，
 *   直达 `Android/data/<pkg>/files`（绕过 Android 11+ 默认目录选择器停在 `Android/` 看不到 `data/` 的限制），
 *   授权后将可读存档复制到应用缓存目录，返回给 Dart 做后续导入。
 */
object AndroidLocalGame {
    private const val CHANNEL = "io.github.copper.launcher/android_local_game"
    private const val REQUEST_CODE_SAF_PICK = 0x4D49 // 'MI'
    private const val EXTERNAL_STORAGE_AUTHORITY = "com.android.externalstorage.documents"
    private const val MAX_COPY_DEPTH = 16

    private val candidatePackages = listOf(
        "io.anuke.mindustry",
        "io.anuke.mindustry.be",
    )

    private val skippedDirNames = setOf("cache", "tmp", ".tmp")

    private val mainHandler = Handler(Looper.getMainLooper())
    private var activityRef: WeakReference<Activity>? = null
    private var pendingSafResult: MethodChannel.Result? = null

    fun register(messenger: BinaryMessenger, activity: Activity) {
        activityRef = WeakReference(activity)
        val appContext = activity.applicationContext
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getInstalledMindustryInfo" -> result.success(readInstalledInfo(appContext))
                "pickDataDirViaSaf" -> {
                    val pkg = call.argument<String>("packageName")
                        ?.trim()
                        ?.takeIf { it.isNotEmpty() }
                        ?: candidatePackages.first()
                    launchSafDirectoryPicker(pkg, result)
                }
                else -> result.notImplemented()
            }
        }
    }

    fun clear(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(null)
        pendingSafResult?.success(null)
        pendingSafResult = null
        activityRef = null
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_CODE_SAF_PICK) return false
        val callback = pendingSafResult
        pendingSafResult = null
        if (callback == null) return true

        val treeUri = if (resultCode == Activity.RESULT_OK) data?.data else null
        val activity = activityRef?.get()
        if (treeUri == null || activity == null) {
            callback.success(null)
            return true
        }

        val appContext = activity.applicationContext
        Thread {
            try {
                val stagingDir = File(
                    appContext.cacheDir,
                    "android_local_import/${System.currentTimeMillis()}",
                )
                stagingDir.mkdirs()
                val copied = copyDocumentTreeToDir(
                    resolver = appContext.contentResolver,
                    treeUri = treeUri,
                    targetDir = stagingDir,
                )
                mainHandler.post {
                    if (copied > 0) {
                        callback.success(stagingDir.absolutePath)
                    } else {
                        stagingDir.deleteRecursively()
                        callback.success(null)
                    }
                }
            } catch (e: Exception) {
                mainHandler.post {
                    callback.error(
                        "SAF_COPY_FAILED",
                        e.message ?: "Failed to read SAF directory",
                        null,
                    )
                }
            }
        }.start()
        return true
    }

    private fun launchSafDirectoryPicker(packageName: String, result: MethodChannel.Result) {
        val activity = activityRef?.get()
        if (activity == null || activity.isFinishing) {
            result.error("NO_ACTIVITY", "Activity is not available", null)
            return
        }
        if (pendingSafResult != null) {
            result.error("ALREADY_PICKING", "A folder picker request is already active", null)
            return
        }

        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val initialDocUri = DocumentsContract.buildDocumentUri(
                    EXTERNAL_STORAGE_AUTHORITY,
                    "primary:Android/data/$packageName/files",
                )
                putExtra(DocumentsContract.EXTRA_INITIAL_URI, initialDocUri)
            }
        }

        pendingSafResult = result
        try {
            @Suppress("DEPRECATION")
            activity.startActivityForResult(intent, REQUEST_CODE_SAF_PICK)
        } catch (e: Exception) {
            pendingSafResult = null
            result.error("SAF_LAUNCH_FAILED", e.message ?: "Failed to open folder picker", null)
        }
    }

    private fun copyDocumentTreeToDir(
        resolver: ContentResolver,
        treeUri: Uri,
        targetDir: File,
    ): Int {
        val rootDocId = DocumentsContract.getTreeDocumentId(treeUri)
        return copyDocumentChildren(
            resolver = resolver,
            treeUri = treeUri,
            parentDocId = rootDocId,
            destDir = targetDir,
            depth = 0,
        )
    }

    private fun copyDocumentChildren(
        resolver: ContentResolver,
        treeUri: Uri,
        parentDocId: String,
        destDir: File,
        depth: Int,
    ): Int {
        if (depth > MAX_COPY_DEPTH) return 0
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentDocId)
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
        )

        var copiedCount = 0
        resolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
            while (cursor.moveToNext()) {
                val docId = cursor.getString(0) ?: continue
                val rawName = cursor.getString(1)?.trim() ?: continue
                val mimeType = cursor.getString(2)
                if (rawName.isEmpty() ||
                    rawName == "." ||
                    rawName == ".." ||
                    rawName.contains('/') ||
                    rawName.contains('\\')
                ) {
                    continue
                }

                if (mimeType == DocumentsContract.Document.MIME_TYPE_DIR) {
                    if (rawName.lowercase() in skippedDirNames) continue
                    val childDir = File(destDir, rawName)
                    childDir.mkdirs()
                    copiedCount += copyDocumentChildren(
                        resolver = resolver,
                        treeUri = treeUri,
                        parentDocId = docId,
                        destDir = childDir,
                        depth = depth + 1,
                    )
                } else {
                    val fileUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                    val destFile = File(destDir, rawName)
                    try {
                        resolver.openInputStream(fileUri)?.use { input ->
                            destFile.outputStream().use { output ->
                                input.copyTo(output)
                            }
                            copiedCount++
                        }
                    } catch (_: Exception) {
                        // 单个文件不可读时跳过，不中断整次导入
                    }
                }
            }
        }
        return copiedCount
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
                "sdkInt" to Build.VERSION.SDK_INT,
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
