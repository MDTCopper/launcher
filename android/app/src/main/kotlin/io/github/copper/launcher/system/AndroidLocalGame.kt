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
import java.security.MessageDigest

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
                "listInstalledMindustryApps" -> {
                    val includeAll = call.argument<Boolean>("includeAllUserApps") == true
                    Thread {
                        try {
                            val apps = listInstalledApps(appContext, includeAllUserApps = includeAll)
                            mainHandler.post { result.success(apps) }
                        } catch (error: Exception) {
                            mainHandler.post {
                                result.error(
                                    "LIST_APPS_FAILED",
                                    error.message ?: "Failed to list installed apps",
                                    null,
                                )
                            }
                        }
                    }.start()
                }
                "extractInstalledApk" -> {
                    val pkg = call.argument<String>("packageName")?.trim().orEmpty()
                    val destPath = call.argument<String>("destPath")?.trim().orEmpty()
                    if (pkg.isEmpty() || destPath.isEmpty()) {
                        result.error("INVALID_ARGS", "packageName and destPath are required", null)
                    } else {
                        extractInstalledApkAsync(appContext, pkg, destPath, result)
                    }
                }
                "verifyApkSignature" -> {
                    val apkPath = call.argument<String>("apkPath")?.trim().orEmpty()
                    if (apkPath.isEmpty()) {
                        result.error("INVALID_ARGS", "apkPath is required", null)
                    } else {
                        verifyApkSignatureAsync(appContext, apkPath, result)
                    }
                }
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
            return buildAppMap(pm, pkg, info)
        }
        return null
    }

    /**
     * 列出手机上已安装的 Mindustry 及第三方客户端（如 MindustryX / X 端等）。
     *
     * 默认仅返回官方包名与包名/应用名含 Mindustry / Anuke / 像素工厂 特征的应用；
     * 若 [includeAllUserApps] 为 true，则返回全部可启动的非系统应用，供自定义改名客户端兜底选择。
     */
    private fun listInstalledApps(
        context: Context,
        includeAllUserApps: Boolean,
    ): List<Map<String, Any?>> {
        val pm = context.packageManager
        val selfPkg = context.packageName
        val seen = LinkedHashSet<String>()
        val results = ArrayList<Map<String, Any?>>()

        fun tryAdd(pkg: String, mustMatchKeyword: Boolean) {
            if (pkg == selfPkg || !seen.add(pkg)) return
            val info = getPackageInfoCompat(pm, pkg) ?: return
            val appInfo = info.applicationInfo ?: return
            if (mustMatchKeyword) {
                val label = pm.getApplicationLabel(appInfo)?.toString().orEmpty()
                if (!looksLikeMindustryApp(pkg, label)) return
            }
            results.add(buildAppMap(pm, pkg, info))
        }

        // 1. 优先把官方原版 / BE 排在前面
        for (pkg in candidatePackages) {
            tryAdd(pkg, mustMatchKeyword = false)
        }

        // 2. 通过 LAUNCHER intent 查询第三方 Mindustry / X 端（无需 QUERY_ALL_PACKAGES）
        val launcherIntent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val resolved = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.queryIntentActivities(
                    launcherIntent,
                    PackageManager.ResolveInfoFlags.of(0),
                )
            } else {
                @Suppress("DEPRECATION")
                pm.queryIntentActivities(launcherIntent, 0)
            }
        } catch (_: Exception) {
            emptyList()
        }

        for (item in resolved) {
            val pkg = item.activityInfo?.packageName ?: continue
            val isSystem = (item.activityInfo?.applicationInfo?.flags ?: 0) and
                android.content.pm.ApplicationInfo.FLAG_SYSTEM != 0
            if (includeAllUserApps && isSystem && pkg !in candidatePackages) continue
            tryAdd(pkg, mustMatchKeyword = !includeAllUserApps)
        }

        return results
    }

    private fun looksLikeMindustryApp(pkg: String, label: String): Boolean {
        val p = pkg.lowercase()
        val l = label.lowercase()
        return p.contains("mindustry") ||
            p.contains("anuke") ||
            l.contains("mindustry") ||
            l.contains("像素工厂")
    }

    private fun buildAppMap(
        pm: PackageManager,
        pkg: String,
        info: PackageInfo,
    ): Map<String, Any?> {
        val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            info.versionCode.toLong()
        }
        val appInfo = info.applicationInfo
        val appName = appInfo?.let { pm.getApplicationLabel(it)?.toString() }?.takeIf { it.isNotBlank() } ?: pkg
        val apkPath = appInfo?.publicSourceDir?.takeIf { it.isNotBlank() }
            ?: appInfo?.sourceDir?.takeIf { it.isNotBlank() }
        val isSplitApk = !(appInfo?.splitPublicSourceDirs.isNullOrEmpty())
        return mapOf(
            "packageName" to pkg,
            "appName" to appName,
            "versionName" to info.versionName,
            "versionCode" to versionCode,
            "apkPath" to apkPath,
            "isSplitApk" to isSplitApk,
            "dataDir" to "/storage/emulated/0/Android/data/$pkg/files",
            "sdkInt" to Build.VERSION.SDK_INT,
        )
    }

    private fun extractInstalledApkAsync(
        context: Context,
        packageName: String,
        destPath: String,
        result: MethodChannel.Result,
    ) {
        Thread {
            try {
                val info = getPackageInfoCompat(context.packageManager, packageName)
                val appInfo = info?.applicationInfo
                val sourcePath = appInfo?.publicSourceDir?.takeIf { it.isNotBlank() }
                    ?: appInfo?.sourceDir?.takeIf { it.isNotBlank() }
                if (sourcePath == null) {
                    mainHandler.post {
                        result.error("APK_NOT_FOUND", "Cannot locate APK for $packageName", null)
                    }
                    return@Thread
                }
                val srcFile = File(sourcePath)
                if (!srcFile.exists() || !srcFile.canRead()) {
                    mainHandler.post {
                        result.error("APK_UNREADABLE", "Cannot read APK: $sourcePath", null)
                    }
                    return@Thread
                }
                val destFile = File(destPath)
                destFile.parentFile?.mkdirs()
                val partFile = File("$destPath.part")
                srcFile.inputStream().use { input ->
                    partFile.outputStream().use { output ->
                        input.copyTo(output)
                    }
                }
                if (destFile.exists()) destFile.delete()
                if (!partFile.renameTo(destFile)) {
                    partFile.copyTo(destFile, overwrite = true)
                    partFile.delete()
                }
                mainHandler.post { result.success(destFile.absolutePath) }
            } catch (e: Exception) {
                mainHandler.post {
                    result.error("APK_EXTRACT_FAILED", e.message ?: "Failed to copy APK", null)
                }
            }
        }.start()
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
    /**
     * 使用 Android 系统 PackageManager 校验 APK 签名完整性（覆盖 v1 / v2 / v3 / v3.1）。
     *
     * 签名损坏、文件被篡改或未签名时，getPackageArchiveInfo(GET_SIGNING_CERTIFICATES)
     * 会返回 null 或空证书列表。
     */
    private fun verifyApkSignatureAsync(
        context: Context,
        apkPath: String,
        result: MethodChannel.Result,
    ) {
        Thread {
            try {
                val apkFile = File(apkPath)
                if (!apkFile.exists() || !apkFile.isFile || !apkFile.canRead()) {
                    mainHandler.post {
                        result.success(
                            mapOf(
                                "valid" to false,
                                "reason" to "missing",
                                "detail" to "APK file not found or unreadable",
                            ),
                        )
                    }
                    return@Thread
                }

                val pm = context.packageManager
                val signedInfo = getArchiveInfoCompat(pm, apkPath, withSignatures = true)
                if (signedInfo == null) {
                    // 无签名标志能解析出包信息说明 ZIP/清单可读，但签名校验未通过或未签名
                    val basicInfo = getArchiveInfoCompat(pm, apkPath, withSignatures = false)
                    val reason = if (basicInfo != null) "tampered" else "unreadable"
                    val detail = if (basicInfo != null) {
                        "PackageManager rejected APK signature"
                    } else {
                        "PackageManager could not parse APK archive"
                    }
                    mainHandler.post {
                        result.success(
                            mapOf(
                                "valid" to false,
                                "reason" to reason,
                                "detail" to detail,
                                "packageName" to basicInfo?.packageName,
                            ),
                        )
                    }
                    return@Thread
                }

                val signers = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    val info = signedInfo.signingInfo
                    if (info == null) {
                        emptyArray()
                    } else if (info.hasMultipleSigners()) {
                        info.apkContentsSigners ?: emptyArray()
                    } else {
                        info.signingCertificateHistory ?: emptyArray()
                    }
                } else {
                    @Suppress("DEPRECATION")
                    signedInfo.signatures ?: emptyArray()
                }

                if (signers.isEmpty()) {
                    mainHandler.post {
                        result.success(
                            mapOf(
                                "valid" to false,
                                "reason" to "unsigned",
                                "detail" to "APK has no signing certificates",
                                "packageName" to signedInfo.packageName,
                            ),
                        )
                    }
                    return@Thread
                }

                val digest = MessageDigest.getInstance("SHA-256")
                    .digest(signers[0].toByteArray())
                val sha256Hex = digest.joinToString("") { "%02x".format(it) }

                mainHandler.post {
                    result.success(
                        mapOf(
                            "valid" to true,
                            "reason" to "ok",
                            "detail" to "verified by Android PackageManager",
                            "packageName" to signedInfo.packageName,
                            "sha256" to sha256Hex,
                            "scheme" to "android-pm",
                        ),
                    )
                }
            } catch (e: Exception) {
                mainHandler.post {
                    result.success(
                        mapOf(
                            "valid" to false,
                            "reason" to "tampered",
                            "detail" to (e.message ?: "APK signature verification error"),
                        ),
                    )
                }
            }
        }.start()
    }

    private fun getArchiveInfoCompat(
        pm: PackageManager,
        apkPath: String,
        withSignatures: Boolean,
    ): PackageInfo? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                val flags = if (withSignatures) {
                    PackageManager.GET_SIGNING_CERTIFICATES.toLong()
                } else {
                    0L
                }
                pm.getPackageArchiveInfo(apkPath, PackageManager.PackageInfoFlags.of(flags))
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val flags = if (withSignatures) PackageManager.GET_SIGNING_CERTIFICATES else 0
                @Suppress("DEPRECATION")
                pm.getPackageArchiveInfo(apkPath, flags)
            } else {
                @Suppress("DEPRECATION")
                val flags = if (withSignatures) PackageManager.GET_SIGNATURES else 0
                @Suppress("DEPRECATION")
                pm.getPackageArchiveInfo(apkPath, flags)
            }
        } catch (_: Exception) {
            null
        }
    }

}
