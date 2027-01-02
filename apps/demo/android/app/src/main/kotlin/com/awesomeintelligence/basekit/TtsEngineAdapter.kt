package com.awesomeintelligence.basekit

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.speech.tts.Voice
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/// 底座 `kit/tts` 通道的 Android 系统 TTS 适配器（demo Runner = 底座活文档）。
///
/// - 整答朗读旧协议 `speak` / `stop` 行为保持；
/// - 播客级队列 `engine.*`：AudioAttributes(USAGE_MEDIA/CONTENT_TYPE_SPEECH)、
///   音频焦点、MediaSession + 前台服务（TtsPlaybackService）、逐句队列与
///   句间/段落延迟（TextToSpeech 无原生停顿，用 Handler 串联）；
/// - 已知平台限制（见 `docs/TTS.md`）：Android TextToSpeech 没有暂停 API，
///   `engine.pause` 停掉当前句、`engine.resume` 从当前句句首重播（能力声明
///   `supportsPauseResume=false`）；句内词级回调系统不提供（`wordCallbacks=false`）；
///   锁屏/打断真机表现待复测（spike Android 证据较薄）。
class TtsEngineAdapter(
    private val context: Context,
    messenger: BinaryMessenger,
) {
    private data class QItem(
        val index: Int,
        val text: String,
        val postDelayMs: Int,
        val startOffsetMs: Int,
    )

    private val channel = MethodChannel(messenger, "kit/tts")
    private val mainHandler = Handler(Looper.getMainLooper())
    private val delayHandler = Handler(Looper.getMainLooper())
    private val audioManager =
        context.getSystemService(Context.AUDIO_SERVICE) as AudioManager

    private val audioAttributes: AudioAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()

    private var tts: TextToSpeech? = null
    private var ready = false
    private var initFailed = false
    private var pendingStarter: (() -> Unit)? = null
    private var pendingQueueResult: MethodChannel.Result? = null
    private var pendingVoicesResult: MethodChannel.Result? = null
    private var legacyResult: MethodChannel.Result? = null
    private var legacyUtteranceId: String? = null
    private var legacySpeechRate = 1.0f

    // 队列状态
    private var generation = 0
    private var items: List<QItem> = emptyList()
    private var position = 0
    private var active = false
    private var paused = false
    private var pausedByFocus = false
    private var currentUtteranceId: String? = null
    private var queuePrefix = ""
    private var utteranceCounter = 0
    private var title = "Podcast"
    private var totalDurationMs = 0

    // 音频焦点
    private var focusRequest: AudioFocusRequest? = null
    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        mainHandler.post {
            when (change) {
                AudioManager.AUDIOFOCUS_LOSS_TRANSIENT,
                AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> {
                    if (active && !paused) {
                        pausedByFocus = true
                        pauseInternal()
                        sendEvent(
                            mapOf(
                                "type" to "interruptionBegan",
                                "generation" to generation,
                            )
                        )
                    }
                }
                AudioManager.AUDIOFOCUS_GAIN -> {
                    if (pausedByFocus && paused) {
                        pausedByFocus = false
                        resumeInternal()
                        sendEvent(
                            mapOf(
                                "type" to "interruptionEnded",
                                "generation" to generation,
                                "shouldResume" to true,
                            )
                        )
                    }
                }
                AudioManager.AUDIOFOCUS_LOSS -> {
                    if (active && !paused) {
                        pausedByFocus = true
                        pauseInternal()
                        sendEvent(
                            mapOf(
                                "type" to "interruptionBegan",
                                "generation" to generation,
                            )
                        )
                    }
                }
            }
        }
    }

    // 系统媒体控制（锁屏 / 耳机 / 控制中心）
    private val mediaSession = MediaSession(context, "basekit-tts").apply {
        setCallback(object : MediaSession.Callback() {
            override fun onPlay() = sendRemote("play")
            override fun onPause() = sendRemote("pause")
            override fun onSkipToNext() = sendRemote("next")
            override fun onSkipToPrevious() = sendRemote("previous")
            override fun onSeekTo(pos: Long) = sendRemote("seek", pos)
        })
        isActive = true
    }

    private val progressListener = object : UtteranceProgressListener() {
        override fun onStart(utteranceId: String?) {
            mainHandler.post {
                if (utteranceId == null) return@post
                if (utteranceId.startsWith("legacy-")) return@post
                if (!active || paused) return@post
                if (utteranceId != currentUtteranceId) return@post
                val item = items.getOrNull(position) ?: return@post
                updatePlaybackState(PlaybackState.STATE_PLAYING, item.startOffsetMs)
                sendEvent(
                    mapOf(
                        "type" to "start",
                        "generation" to generation,
                        "index" to item.index,
                    )
                )
            }
        }

        override fun onDone(utteranceId: String?) {
            mainHandler.post {
                if (utteranceId == null) return@post
                if (utteranceId.startsWith("legacy-")) {
                    // 只认当前这次 speak 的 utteranceId：连续两次 speak 时旧句
                    // 迟到的 onDone 不能提前完成新请求。
                    if (utteranceId != legacyUtteranceId) return@post
                    legacyUtteranceId = null
                    legacyResult?.success(null)
                    legacyResult = null
                    return@post
                }
                if (!active || paused) return@post
                if (utteranceId != currentUtteranceId) return@post
                val item = items.getOrNull(position) ?: return@post
                sendEvent(
                    mapOf(
                        "type" to "finish",
                        "generation" to generation,
                        "index" to item.index,
                    )
                )
                if (position >= items.lastIndex) {
                    finishQueue()
                } else {
                    val delay = item.postDelayMs.toLong().coerceAtLeast(0L)
                    position += 1
                    delayHandler.postDelayed({ speakCurrent() }, delay)
                }
            }
        }

        @Deprecated("Deprecated in Java")
        override fun onError(utteranceId: String?) {
            onError(utteranceId, TextToSpeech.ERROR)
        }

        override fun onError(utteranceId: String?, errorCode: Int) {
            mainHandler.post {
                if (utteranceId == null || utteranceId.startsWith("legacy-")) return@post
                if (!active || paused) return@post
                if (utteranceId != currentUtteranceId) return@post
                sendEvent(
                    mapOf(
                        "type" to "error",
                        "generation" to generation,
                        "code" to "unknown",
                        "message" to "tts onError($errorCode)",
                    )
                )
                stopInternal()
            }
        }

        override fun onStop(utteranceId: String?, interrupted: Boolean) {
            // 主动 stop / pause / 换队列时的系统回调：静默（状态由 Dart 控制器维护）。
        }
    }

    init {
        activeMediaSessionToken = mediaSession.sessionToken
        channel.setMethodCallHandler { call, result ->
            val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any?>()
            when (call.method) {
                "speak" -> legacySpeak(
                    args["text"] as? String ?: "",
                    args["language"] as? String,
                    result,
                )
                "stop" -> {
                    legacyResult?.success(null)
                    legacyResult = null
                    legacyUtteranceId = null
                    tts?.stop()
                    result.success(null)
                }
                "engine.listVoices" -> listVoices(result)
                "engine.queue" -> handleQueue(args, result)
                "engine.pause" -> {
                    pauseForUser()
                    result.success(null)
                }
                "engine.resume" -> {
                    resumeForUser()
                    result.success(null)
                }
                "engine.stop" -> {
                    stopInternal()
                    result.success(null)
                }
                "engine.setRate" -> {
                    (args["rate"] as? Number)?.let { tts?.setSpeechRate(it.toFloat()) }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        tts = TextToSpeech(context.applicationContext) { status ->
            mainHandler.post {
                if (status == TextToSpeech.SUCCESS) {
                    ready = true
                    tts?.setAudioAttributes(audioAttributes)
                    tts?.setOnUtteranceProgressListener(progressListener)
                    val starter = pendingStarter
                    pendingStarter = null
                    pendingQueueResult = null
                    starter?.invoke()
                    pendingVoicesResult?.let { r ->
                        pendingVoicesResult = null
                        r.success(readVoices())
                    }
                } else {
                    initFailed = true
                    pendingStarter = null
                    pendingQueueResult?.error("tts_init_failed", "TextToSpeech init failed", null)
                    pendingQueueResult = null
                    pendingVoicesResult?.error("tts_init_failed", "TextToSpeech init failed", null)
                    pendingVoicesResult = null
                }
            }
        }
    }

    // ── 整答朗读（旧协议） ────────────────────────────────────────

    private fun legacySpeak(text: String, language: String?, result: MethodChannel.Result) {
        if (text.isEmpty()) {
            result.success(null)
            return
        }
        val engine = tts
        if (initFailed || engine == null) {
            result.error("tts_init_failed", "TextToSpeech unavailable", null)
            return
        }
        if (!ready) {
            pendingStarter = { legacySpeak(text, language, result) }
            return
        }
        legacyResult?.success(null)
        if (!language.isNullOrEmpty()) {
            engine.language = Locale.forLanguageTag(language)
        }
        engine.setSpeechRate(legacySpeechRate)
        utteranceCounter += 1
        val utteranceId = "legacy-$utteranceCounter"
        legacyResult = result
        legacyUtteranceId = utteranceId
        val status = engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, utteranceId)
        if (status != TextToSpeech.SUCCESS) {
            legacyResult = null
            legacyUtteranceId = null
            result.error("tts_speak_failed", "TextToSpeech.speak failed ($status)", null)
        }
    }

    // ── 播客级队列 ─────────────────────────────────────────────────

    private fun readVoices(): List<Map<String, Any?>> {
        val voices = tts?.voices ?: return emptyList()
        return voices.map { voice ->
            val quality = if (voice.quality >= Voice.QUALITY_HIGH) "enhanced" else "compact"
            mapOf(
                "id" to voice.name,
                "name" to voice.name,
                "languageTag" to voice.locale.toLanguageTag(),
                "quality" to quality,
                "isOffline" to !voice.isNetworkConnectionRequired,
            )
        }
    }

    private fun listVoices(result: MethodChannel.Result) {
        if (initFailed) {
            result.error("engine_unavailable", "TextToSpeech unavailable", null)
            return
        }
        if (!ready) {
            pendingVoicesResult = result
            return
        }
        result.success(readVoices())
    }

    private fun handleQueue(args: Map<*, *>, result: MethodChannel.Result) {
        val rawItems = args["items"] as? List<*> ?: emptyList<Any?>()
        val queueItems = rawItems.mapNotNull { entry ->
            val map = entry as? Map<*, *> ?: return@mapNotNull null
            val text = map["text"] as? String
            if (text.isNullOrEmpty()) return@mapNotNull null
            QItem(
                index = (map["index"] as? Number)?.toInt() ?: 0,
                text = text,
                postDelayMs = (map["postDelayMs"] as? Number)?.toInt() ?: 0,
                startOffsetMs = (map["startOffsetMs"] as? Number)?.toInt() ?: 0,
            )
        }
        if (queueItems.isEmpty()) {
            result.error("text_empty", "empty queue", null)
            return
        }
        val qgeneration = (args["generation"] as? Number)?.toInt() ?: 0
        val rate = (args["rate"] as? Number)?.toFloat() ?: 1.0f
        val language = args["language"] as? String ?: ""
        val voiceId = args["voiceId"] as? String ?: ""
        val requestedTitle = args["title"] as? String ?: ""
        val durationMs = (args["estimatedDurationMs"] as? Number)?.toInt() ?: 0
        val startPaused = args["startPaused"] as? Boolean ?: false
        if (initFailed) {
            result.error("engine_unavailable", "TextToSpeech unavailable", null)
            return
        }
        val start = {
            if (!applyVoice(language, voiceId)) {
                result.error("engine_unavailable", "no matching voice pack", null)
            } else {
                startQueue(qgeneration, queueItems, rate, requestedTitle, durationMs, startPaused)
                result.success(null)
            }
        }
        if (!ready) {
            pendingStarter = start
            pendingQueueResult = result
            return
        }
        start()
    }

    private fun applyVoice(language: String, voiceId: String): Boolean {
        val engine = tts ?: return false
        if (voiceId.isNotEmpty()) {
            val matched = engine.voices?.firstOrNull { it.name == voiceId }
            if (matched != null) {
                engine.voice = matched
                return true
            }
        }
        val tag = if (language.isNotEmpty()) language else "zh-CN"
        val locale = Locale.forLanguageTag(tag)
        val avail = engine.setLanguage(locale)
        if (avail >= TextToSpeech.LANG_AVAILABLE) return true
        // 指定语言缺失时退回系统默认语言；仍不可用则交给上层提示安装语音包。
        val fallback = engine.setLanguage(Locale.getDefault())
        return fallback >= TextToSpeech.LANG_AVAILABLE
    }

    private fun startQueue(
        qgeneration: Int,
        queueItems: List<QItem>,
        rate: Float,
        requestedTitle: String,
        durationMs: Int,
        startPaused: Boolean,
    ) {
        stopInternal()
        generation = qgeneration
        items = queueItems
        position = 0
        active = true
        paused = false
        pausedByFocus = false
        title = if (requestedTitle.isNotEmpty()) requestedTitle else "Podcast"
        totalDurationMs = durationMs
        queuePrefix = "g$qgeneration-"
        tts?.setSpeechRate(rate)
        updateMetadata()
        requestAudioFocus()
        if (startPaused) {
            // 暂停态入队（暂停中切倍速 / 暂停态重建）：不调 speakCurrent，直接
            // 以暂停态挂前台通知（文案 Paused、非 ongoing），恢复时再起播。
            paused = true
            val startOffset = items.firstOrNull()?.startOffsetMs?.toLong() ?: 0L
            updatePlaybackState(PlaybackState.STATE_PAUSED, startOffset.toInt())
            TtsPlaybackService.start(context, title, playing = false)
            return
        }
        TtsPlaybackService.start(context, title)
        speakCurrent()
    }

    private fun speakCurrent() {
        if (!active || paused) return
        if (position !in items.indices) {
            finishQueue()
            return
        }
        val engine = tts ?: return
        val item = items[position]
        utteranceCounter += 1
        val utteranceId = "$queuePrefix${utteranceCounter}"
        currentUtteranceId = utteranceId
        updatePlaybackState(PlaybackState.STATE_PLAYING, item.startOffsetMs)
        val status = engine.speak(item.text, TextToSpeech.QUEUE_FLUSH, null, utteranceId)
        if (status != TextToSpeech.SUCCESS) {
            sendEvent(
                mapOf(
                    "type" to "error",
                    "generation" to generation,
                    "code" to "sentence_too_long",
                    "message" to "TextToSpeech.speak failed ($status)",
                )
            )
            stopInternal()
        }
    }

    private fun pauseForUser() {
        if (!active || paused) return
        pausedByFocus = false
        pauseInternal()
    }

    private fun pauseInternal() {
        if (!active) return
        paused = true
        currentUtteranceId = null
        delayHandler.removeCallbacksAndMessages(null)
        tts?.stop()
        val item = items.getOrNull(position)
        updatePlaybackState(PlaybackState.STATE_PAUSED, item?.startOffsetMs ?: 0)
        TtsPlaybackService.update(context, title, playing = false)
    }

    private fun resumeForUser() {
        if (!active || !paused) return
        pausedByFocus = false
        resumeInternal()
    }

    private fun resumeInternal() {
        if (!active) return
        paused = false
        pausedByFocus = false
        // Android 系统 TTS 无暂停 API：恢复时从当前句句首重播（能力声明写明）。
        currentUtteranceId = null
        TtsPlaybackService.update(context, title, playing = true)
        speakCurrent()
    }

    /** Android 13+ 通知授权后补发一次当前队列通知（播放中/暂停态同口径）。 */
    fun refreshPlaybackNotification() {
        if (!active) return
        TtsPlaybackService.update(context, title, playing = !paused)
    }

    private fun finishQueue() {
        if (!active) return
        active = false
        paused = false
        pausedByFocus = false
        currentUtteranceId = null
        delayHandler.removeCallbacksAndMessages(null)
        sendEvent(mapOf("type" to "queueDone", "generation" to generation))
        updatePlaybackState(PlaybackState.STATE_STOPPED, 0)
        abandonAudioFocus()
        TtsPlaybackService.stop(context)
    }

    private fun stopInternal() {
        active = false
        paused = false
        pausedByFocus = false
        currentUtteranceId = null
        delayHandler.removeCallbacksAndMessages(null)
        tts?.stop()
        updatePlaybackState(PlaybackState.STATE_STOPPED, 0)
        abandonAudioFocus()
        TtsPlaybackService.stop(context)
    }

    private fun requestAudioFocus() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                .setAudioAttributes(audioAttributes)
                .setOnAudioFocusChangeListener(focusListener)
                .build()
            focusRequest = request
            audioManager.requestAudioFocus(request)
        } else {
            @Suppress("DEPRECATION")
            audioManager.requestAudioFocus(
                focusListener,
                AudioManager.STREAM_MUSIC,
                AudioManager.AUDIOFOCUS_GAIN,
            )
        }
    }

    private fun abandonAudioFocus() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focusRequest?.let { audioManager.abandonAudioFocusRequest(it) }
            focusRequest = null
        } else {
            @Suppress("DEPRECATION")
            audioManager.abandonAudioFocus(focusListener)
        }
    }

    private fun updateMetadata() {
        mediaSession.setMetadata(
            MediaMetadata.Builder()
                .putString(MediaMetadata.METADATA_KEY_TITLE, title)
                .putLong(MediaMetadata.METADATA_KEY_DURATION, totalDurationMs.toLong())
                .build()
        )
    }

    private fun updatePlaybackState(state: Int, positionMs: Int) {
        mediaSession.setPlaybackState(
            PlaybackState.Builder()
                .setActions(
                    PlaybackState.ACTION_PLAY or
                        PlaybackState.ACTION_PAUSE or
                        PlaybackState.ACTION_PLAY_PAUSE or
                        PlaybackState.ACTION_SKIP_TO_NEXT or
                        PlaybackState.ACTION_SKIP_TO_PREVIOUS or
                        PlaybackState.ACTION_SEEK_TO
                )
                .setState(state, positionMs.toLong(), if (state == PlaybackState.STATE_PLAYING) 1f else 0f)
                .build()
        )
    }

    private fun sendRemote(command: String, positionMs: Long? = null) {
        val payload = HashMap<String, Any?>()
        payload["type"] = "remote"
        payload["command"] = command
        if (positionMs != null) payload["positionMs"] = positionMs.toInt()
        sendEvent(payload)
    }

    private fun sendEvent(payload: Map<String, Any?>) {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            channel.invokeMethod("event", payload)
        } else {
            mainHandler.post { channel.invokeMethod("event", payload) }
        }
    }

    companion object {
        /// 前台服务通知里的 MediaStyle 需要 MediaSession token（同进程共享）。
        @Volatile
        var activeMediaSessionToken: MediaSession.Token? = null
    }
}
