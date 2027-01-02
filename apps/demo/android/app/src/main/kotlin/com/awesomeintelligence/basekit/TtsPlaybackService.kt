package com.awesomeintelligence.basekit

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper

/// 播客朗读前台服务：只在队列播放期间存活（mediaPlayback 类型），
/// 让切后台/锁屏时系统不回收进程；通知挂 MediaSession token 走系统媒体控件。
///
/// 权限/声明口径（下游 app 批 3 同步，批 4 补 POST_NOTIFICATIONS）：
/// - `<uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>`
/// - `<uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK"/>`
/// - `<uses-permission android:name="android.permission.WAKE_LOCK"/>`
/// - `<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>`
///   （Android 13+ 运行时权限：未授权时前台服务照常跑、播放不受影响，
///   只是通知栏/锁屏媒体控件不显示；下游 app 首次开播时自行请求）
/// - `<service android:name=".TtsPlaybackService"
///     android:exported="false" android:foregroundServiceType="mediaPlayback"/>`
/// - `<queries><intent><action android:name="android.intent.action.TTS_SERVICE"/></intent></queries>`
class TtsPlaybackService : Service() {
    private var currentTitle = "Podcast"
    private var currentPlaying = true
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        instance = this
        createChannel()
    }

    override fun onDestroy() {
        if (instance === this) instance = null
        super.onDestroy()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        currentTitle = intent?.getStringExtra(EXTRA_TITLE) ?: currentTitle
        currentPlaying = intent?.getBooleanExtra(EXTRA_PLAYING, true) ?: true
        startForeground(NOTIFICATION_ID, buildNotification(currentTitle, currentPlaying))
        return START_NOT_STICKY
    }

    /// 暂停/恢复时原地刷新通知文案与 ongoing（不重启服务）。
    private fun applyState(title: String, playing: Boolean) {
        currentTitle = title
        currentPlaying = playing
        startForeground(NOTIFICATION_ID, buildNotification(title, playing))
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (manager.getNotificationChannel(CHANNEL_ID) == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "TTS playback",
                    NotificationManager.IMPORTANCE_LOW,
                )
                manager.createNotificationChannel(channel)
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun buildNotification(title: String, playing: Boolean): Notification {
        val launch = packageManager.getLaunchIntentForPackage(packageName)
        val pending = if (launch != null) {
            PendingIntent.getActivity(
                this,
                0,
                launch,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        } else {
            null
        }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            Notification.Builder(this)
        }
        builder.setContentTitle(title)
            .setContentText(if (playing) "Playing" else "Paused")
            .setSmallIcon(android.R.drawable.ic_media_play)
            .setOngoing(playing)
        if (pending != null) builder.setContentIntent(pending)
        val style = Notification.MediaStyle()
        TtsEngineAdapter.activeMediaSessionToken?.let { style.setMediaSession(it) }
        builder.setStyle(style)
        return builder.build()
    }

    companion object {
        const val CHANNEL_ID = "kit_tts_playback"
        const val NOTIFICATION_ID = 4201
        const val EXTRA_TITLE = "title"
        const val EXTRA_PLAYING = "playing"

        @Volatile
        private var instance: TtsPlaybackService? = null

        fun start(context: Context, title: String) {
            start(context, title, playing = true)
        }

        fun start(context: Context, title: String, playing: Boolean) {
            val intent = Intent(context, TtsPlaybackService::class.java).apply {
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_PLAYING, playing)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        /// 更新正在播放的队列通知（播放/暂停文案与 ongoing、授权补发）。
        /// 服务还在时直接原地重发通知，不经过 startService（后台调用安全）。
        fun update(context: Context, title: String, playing: Boolean) {
            val service = instance
            if (service == null) {
                start(context, title, playing)
                return
            }
            service.mainHandler.post { service.applyState(title, playing) }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, TtsPlaybackService::class.java))
        }
    }
}
