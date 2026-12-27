package io.github.copper.launcher.system

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.net.wifi.WifiManager
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.util.Log
import io.github.copper.launcher.MainActivity
import io.github.copper.launcher.R
import io.github.copper.launcher.channel.DartCall
import io.github.copper.launcher.generated.AndroidEvent

/**
 * Dart 侧后台下载保活与系统通知桥。
 *
 * 有下载 / 同步任务进行中时拉起 [DownloadForegroundService]（`dataSync` 前台服务），
 * 防止应用退到后台或锁屏后被系统冻结网络与进程；全部结束时自动撤掉常驻通知并释放锁。
 */
object DownloadNotificationBridge {
    @DartCall
    fun updateDownloadNotification(
        applicationContext: Context,
        title: String,
        subtitle: String,
        progressPermille: Int,
    ) {
        DownloadForegroundService.startOrUpdate(
            context = applicationContext,
            title = title,
            subtitle = subtitle,
            progressPermille = progressPermille,
        )
    }

    @DartCall
    fun stopDownloadNotification(
        applicationContext: Context,
        summaryTitle: String?,
        summaryText: String?,
    ) {
        DownloadForegroundService.stop(
            context = applicationContext,
            summaryTitle = summaryTitle,
            summaryText = summaryText,
        )
    }
}

/**
 * 后台下载前台服务。
 *
 * 只在主进程持有部分唤醒锁与 Wi-Fi 锁并挂出进度通知；真正传输仍在 Dart Isolate 里跑。
 */
class DownloadForegroundService : Service() {
    private var wakeLock: PowerManager.WakeLock? = null
    private var wifiLock: WifiManager.WifiLock? = null
    private var foregroundStarted = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        ensureChannel(this)
        acquireLocks()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action
        if (action == ACTION_CANCEL || action == ACTION_STOP) {
            if (action == ACTION_CANCEL) {
                AndroidEvent.sendDownloadNotificationCancel()
            }
            if (!foregroundStarted) {
                // 通过 startForegroundService 拉起后必须先进入前台再停止，避免 Android 11+ 抛超时异常
                val fallback = buildOngoingNotification(
                    getString(R.string.download_channel_name),
                    "",
                    -1,
                )
                promoteToForeground(fallback)
            }
            stopForegroundCompat()
            stopSelf()
            return START_NOT_STICKY
        }

        val title = intent?.getStringExtra(EXTRA_TITLE)?.takeIf { it.isNotBlank() }
            ?: getString(R.string.download_channel_name)
        val subtitle = intent?.getStringExtra(EXTRA_SUBTITLE).orEmpty()
        val progressPermille = intent?.getIntExtra(EXTRA_PROGRESS_PERMILLE, -1) ?: -1

        val notification = buildOngoingNotification(title, subtitle, progressPermille)
        if (!foregroundStarted) {
            if (!promoteToForeground(notification)) {
                stopSelf()
                return START_NOT_STICKY
            }
        } else {
            val manager = getSystemService(NotificationManager::class.java)
            manager?.notify(NOTIFICATION_ID_ONGOING, notification)
        }
        return START_NOT_STICKY
    }

    private fun promoteToForeground(notification: Notification): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID_ONGOING,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
                )
            } else {
                startForeground(NOTIFICATION_ID_ONGOING, notification)
            }
            foregroundStarted = true
            isForegroundActive = true
            true
        } catch (error: Exception) {
            Log.w(TAG, "启动后台下载前台服务失败：${error.message}")
            false
        }
    }

    override fun onDestroy() {
        foregroundStarted = false
        isForegroundActive = false
        releaseLocks()
        super.onDestroy()
    }

    private fun stopForegroundCompat() {
        if (foregroundStarted) {
            stopForeground(STOP_FOREGROUND_REMOVE)
            foregroundStarted = false
        }
        isForegroundActive = false
        getSystemService(NotificationManager::class.java)?.cancel(NOTIFICATION_ID_ONGOING)
    }

    private fun buildOngoingNotification(
        title: String,
        subtitle: String,
        progressPermille: Int,
    ): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val openPending = PendingIntent.getActivity(
            this,
            REQ_OPEN,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val cancelIntent = Intent(this, DownloadForegroundService::class.java).apply {
            action = ACTION_CANCEL
        }
        val cancelPending = PendingIntent.getService(
            this,
            REQ_CANCEL,
            cancelIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val cancelAction = Notification.Action.Builder(
            Icon.createWithResource(this, android.R.drawable.ic_menu_close_clear_cancel),
            getString(R.string.download_action_cancel),
            cancelPending,
        ).build()

        val indeterminate = progressPermille < 0
        val progress = progressPermille.coerceIn(0, 1000)

        return Notification.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle(title)
            .apply {
                if (subtitle.isNotBlank()) setContentText(subtitle)
            }
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setProgress(1000, progress, indeterminate)
            .setContentIntent(openPending)
            .addAction(cancelAction)
            .build()
    }

    private fun acquireLocks() {
        try {
            val power = getSystemService(PowerManager::class.java)
            wakeLock = power?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, WAKE_LOCK_TAG)?.apply {
                setReferenceCounted(false)
                acquire(MAX_LOCK_MS)
            }
        } catch (error: Exception) {
            Log.w(TAG, "获取下载唤醒锁失败：${error.message}")
        }
        try {
            val wifi = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
            val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                WifiManager.WIFI_MODE_FULL_LOW_LATENCY
            } else {
                @Suppress("DEPRECATION")
                WifiManager.WIFI_MODE_FULL_HIGH_PERF
            }
            wifiLock = wifi?.createWifiLock(mode, WIFI_LOCK_TAG)?.apply {
                setReferenceCounted(false)
                acquire()
            }
        } catch (error: Exception) {
            Log.w(TAG, "获取下载 Wi-Fi 锁失败：${error.message}")
        }
    }

    private fun releaseLocks() {
        try {
            wakeLock?.let { if (it.isHeld) it.release() }
        } catch (_: Exception) {
        }
        wakeLock = null
        try {
            wifiLock?.let { if (it.isHeld) it.release() }
        } catch (_: Exception) {
        }
        wifiLock = null
    }

    companion object {
        private const val TAG = "DownloadFgService"
        private const val CHANNEL_ID = "copper_download"
        private const val NOTIFICATION_ID_ONGOING = 2001
        private const val NOTIFICATION_ID_SUMMARY = 2002
        private const val REQ_OPEN = 101
        private const val REQ_CANCEL = 102

        private const val ACTION_UPDATE = "io.github.copper.launcher.DOWNLOAD_UPDATE"
        private const val ACTION_STOP = "io.github.copper.launcher.DOWNLOAD_STOP"
        private const val ACTION_CANCEL = "io.github.copper.launcher.DOWNLOAD_CANCEL"

        private const val EXTRA_TITLE = "title"
        private const val EXTRA_SUBTITLE = "subtitle"
        private const val EXTRA_PROGRESS_PERMILLE = "progress_permille"

        private const val WAKE_LOCK_TAG = "copper:download_wake"
        private const val WIFI_LOCK_TAG = "copper:download_wifi"
        private const val MAX_LOCK_MS = 4 * 60 * 60 * 1000L

        @Volatile
        private var isForegroundActive = false

        fun startOrUpdate(
            context: Context,
            title: String,
            subtitle: String,
            progressPermille: Int,
        ) {
            val app = context.applicationContext
            ensureChannel(app)
            val intent = Intent(app, DownloadForegroundService::class.java).apply {
                action = ACTION_UPDATE
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_SUBTITLE, subtitle)
                putExtra(EXTRA_PROGRESS_PERMILLE, progressPermille)
            }
            try {
                if (isForegroundActive) {
                    app.startService(intent)
                } else {
                    app.startForegroundService(intent)
                }
            } catch (error: Exception) {
                Log.w(TAG, "拉起后台下载服务失败：${error.message}")
            }
        }

        fun stop(
            context: Context,
            summaryTitle: String?,
            summaryText: String?,
        ) {
            val app = context.applicationContext
            if (isForegroundActive) {
                val stopIntent = Intent(app, DownloadForegroundService::class.java).apply {
                    action = ACTION_STOP
                }
                try {
                    app.startService(stopIntent)
                } catch (_: Exception) {
                    try {
                        app.stopService(Intent(app, DownloadForegroundService::class.java))
                    } catch (_: Exception) {
                    }
                }
            } else {
                try {
                    app.stopService(Intent(app, DownloadForegroundService::class.java))
                } catch (_: Exception) {
                }
            }
            val manager = app.getSystemService(NotificationManager::class.java)
            manager?.cancel(NOTIFICATION_ID_ONGOING)
            if (!summaryTitle.isNullOrBlank()) {
                postSummary(app, manager, summaryTitle, summaryText.orEmpty())
            }
        }

        private fun postSummary(
            context: Context,
            manager: NotificationManager?,
            title: String,
            text: String,
        ) {
            if (manager == null) return
            ensureChannel(context)
            val openIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val openPending = PendingIntent.getActivity(
                context,
                REQ_OPEN,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val notification = Notification.Builder(context, CHANNEL_ID)
                .setSmallIcon(android.R.drawable.stat_sys_download_done)
                .setContentTitle(title)
                .apply {
                    if (text.isNotBlank()) setContentText(text)
                }
                .setAutoCancel(true)
                .setContentIntent(openPending)
                .build()
            try {
                manager.notify(NOTIFICATION_ID_SUMMARY, notification)
            } catch (_: Exception) {
            }
        }

        private fun ensureChannel(context: Context) {
            val manager = context.getSystemService(NotificationManager::class.java) ?: return
            if (manager.getNotificationChannel(CHANNEL_ID) != null) return
            val channel = NotificationChannel(
                CHANNEL_ID,
                context.getString(R.string.download_channel_name),
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = context.getString(R.string.download_channel_description)
                setShowBadge(false)
            }
            manager.createNotificationChannel(channel)
        }
    }
}
