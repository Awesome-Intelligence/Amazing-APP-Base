package com.awesomeintelligence.basekit

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.IBinder

/// 播客朗读前台服务：只在队列播放期间存活（mediaPlayback 类型），
/// 让切后台/锁屏时系统不回收进程；通知挂 MediaSession token 走系统媒体控件。
///
/// 权限/声明口径（下游 app 批 3 同步）：
/// - `<uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>`
/// - `<uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK"/>`
/// - `<service android:name=".TtsPlaybackService"
///     android:exported="false" android:foregroundServiceType="mediaPlayback"/>`
/// - `<queries><intent><action android:name="android.intent.action.TTS_SERVICE"/></intent></queries>`
class TtsPlaybackService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        createChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val title = intent?.getStringExtra(EXTRA_TITLE) ?: "Podcast"
        val playing = intent?.getBooleanExtra(EXTRA_PLAYING, true) ?: true
        startForeground(NOTIFICATION_ID, buildNotification(title, playing))
        return START_NOT_STICKY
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

        fun start(context: Context, title: String) {
            val intent = Intent(context, TtsPlaybackService::class.java).apply {
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_PLAYING, true)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, TtsPlaybackService::class.java))
        }
    }
}
