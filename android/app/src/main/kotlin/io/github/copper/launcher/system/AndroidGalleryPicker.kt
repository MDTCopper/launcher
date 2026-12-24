package io.github.copper.launcher.system

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ContentResolver
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.ext.SdkExtensions
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.webkit.MimeTypeMap
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.lang.ref.WeakReference

/**
 * 手机端原生图库图片选择器（用于实例自定义图标等场景）。
 *
 * 优先走系统 Photo Picker（`MediaStore.ACTION_PICK_IMAGES`，Android 13+ 或 R 扩展 >= 2，无需存储权限），
 * 不可用时依次回退到 `ACTION_PICK`（系统图库）与 `ACTION_GET_CONTENT`。
 * 选中后将 `content://` 流复制到应用缓存目录，返回本地文件路径给 Dart 侧落盘。
 */
object AndroidGalleryPicker {
    private const val CHANNEL = "io.github.copper.launcher/android_gallery_picker"
    private const val REQUEST_CODE_GALLERY_PICK = 0x4750 // 'GP'

    private val allowedExtensions = setOf("png", "jpg", "jpeg", "webp", "gif", "bmp")

    private val mainHandler = Handler(Looper.getMainLooper())
    private var activityRef: WeakReference<Activity>? = null
    private var pendingResult: MethodChannel.Result? = null

    fun register(messenger: BinaryMessenger, activity: Activity) {
        activityRef = WeakReference(activity)
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickImage" -> launchGalleryPicker(result)
                else -> result.notImplemented()
            }
        }
    }

    fun clear(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(null)
        pendingResult?.success(null)
        pendingResult = null
        activityRef = null
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_CODE_GALLERY_PICK) return false
        val callback = pendingResult
        pendingResult = null
        if (callback == null) return true

        val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
        val activity = activityRef?.get()
        if (uri == null || activity == null) {
            callback.success(null)
            return true
        }

        val appContext = activity.applicationContext
        Thread {
            try {
                val outFile = copyImageUriToCache(appContext.contentResolver, appContext.cacheDir, uri)
                mainHandler.post { callback.success(outFile.absolutePath) }
            } catch (e: Exception) {
                mainHandler.post {
                    callback.error(
                        "GALLERY_COPY_FAILED",
                        e.message ?: "Failed to read picked image",
                        null,
                    )
                }
            }
        }.start()
        return true
    }

    private fun launchGalleryPicker(result: MethodChannel.Result) {
        val activity = activityRef?.get()
        if (activity == null || activity.isFinishing) {
            result.error("NO_ACTIVITY", "Activity is not available", null)
            return
        }
        if (pendingResult != null) {
            result.error("ALREADY_PICKING", "An image picker request is already active", null)
            return
        }

        val candidates = buildCandidateIntents()
        pendingResult = result
        for (intent in candidates) {
            try {
                @Suppress("DEPRECATION")
                activity.startActivityForResult(intent, REQUEST_CODE_GALLERY_PICK)
                return
            } catch (_: ActivityNotFoundException) {
                // 当前 ROM 未提供该入口，尝试下一候选项
            } catch (e: Exception) {
                pendingResult = null
                result.error("PICK_LAUNCH_FAILED", e.message ?: "Failed to launch gallery picker", null)
                return
            }
        }
        pendingResult = null
        result.error("NO_GALLERY_APP", "No gallery or image picker activity found", null)
    }

    private fun buildCandidateIntents(): List<Intent> {
        val intents = mutableListOf<Intent>()
        if (supportsPhotoPicker()) {
            intents.add(
                Intent(MediaStore.ACTION_PICK_IMAGES).apply {
                    type = "image/*"
                },
            )
        }
        intents.add(
            Intent(Intent.ACTION_PICK, MediaStore.Images.Media.EXTERNAL_CONTENT_URI).apply {
                type = "image/*"
            },
        )
        intents.add(
            Intent(Intent.ACTION_GET_CONTENT).apply {
                type = "image/*"
                addCategory(Intent.CATEGORY_OPENABLE)
            },
        )
        return intents
    }

    private fun supportsPhotoPicker(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) return true
        return SdkExtensions.getExtensionVersion(Build.VERSION_CODES.R) >= 2
    }

    private fun copyImageUriToCache(
        resolver: ContentResolver,
        cacheDir: File,
        uri: Uri,
    ): File {
        val stagingDir = File(cacheDir, "picked_images")
        stagingDir.mkdirs()
        // 清理上一次残留的临时选图，避免缓存目录累积
        stagingDir.listFiles()?.forEach { old ->
            try {
                old.delete()
            } catch (_: Exception) {
            }
        }

        val ext = resolveExtension(resolver, uri)
        val outFile = File(stagingDir, "icon_${System.currentTimeMillis()}.$ext")
        val input = resolver.openInputStream(uri)
            ?: throw IllegalStateException("Cannot open input stream for $uri")
        input.use { src ->
            outFile.outputStream().use { dst ->
                src.copyTo(dst)
            }
        }
        return outFile
    }

    private fun resolveExtension(resolver: ContentResolver, uri: Uri): String {
        val displayName = runCatching {
            resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) cursor.getString(0) else null
            }
        }.getOrNull()
        val fromName = displayName
            ?.substringAfterLast('.', missingDelimiterValue = "")
            ?.lowercase()
        if (fromName != null && fromName in allowedExtensions) {
            return if (fromName == "jpeg") "jpg" else fromName
        }

        val mime = resolver.getType(uri)
        val fromMime = mime?.let { MimeTypeMap.getSingleton().getExtensionFromMimeType(it) }?.lowercase()
        if (fromMime != null && fromMime in allowedExtensions) {
            return if (fromMime == "jpeg") "jpg" else fromMime
        }
        return "png"
    }
}
