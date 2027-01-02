package com.awesomeintelligence.basekit

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    private var pendingSaveResult: MethodChannel.Result? = null
    private var pendingSaveContent: String? = null
    private var pendingPickResult: MethodChannel.Result? = null
    private var ttsAdapter: TtsEngineAdapter? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // 底座系统朗读通道（整答朗读 + 播客级逐句队列）。
        ttsAdapter = TtsEngineAdapter(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        // 给 Dart 侧提醒调度提供 IANA 时区标识（DST 规则靠它算对）。
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "demo/timezone")
            .setMethodCallHandler { call, result ->
                if (call.method == "getLocalTimezone") {
                    result.success(TimeZone.getDefault().id)
                } else {
                    result.notImplemented()
                }
            }
        // 备份导出 / 导入走 SAF：用户自选保存位置与文件，不需要存储权限。
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "demo/backup")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveFile" -> {
                        val fileName = call.argument<String>("fileName") ?: "backup.json"
                        val content = call.argument<String>("content") ?: ""
                        pendingSaveContent = content
                        pendingSaveResult = result
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "application/json"
                            putExtra(Intent.EXTRA_TITLE, fileName)
                        }
                        startActivityForResult(intent, REQUEST_SAVE)
                    }
                    "pickFile" -> {
                        pendingPickResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            putExtra(
                                Intent.EXTRA_MIME_TYPES,
                                arrayOf("application/json", "text/plain"),
                            )
                        }
                        startActivityForResult(intent, REQUEST_PICK)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            REQUEST_SAVE -> {
                val result = pendingSaveResult
                val content = pendingSaveContent
                pendingSaveResult = null
                pendingSaveContent = null
                val uri = data?.data
                if (resultCode != Activity.RESULT_OK || uri == null) {
                    result?.success(null)
                    return
                }
                try {
                    contentResolver.openOutputStream(uri)?.use { out ->
                        out.write((content ?: "").toByteArray(Charsets.UTF_8))
                    }
                    result?.success(uri.toString())
                } catch (e: Exception) {
                    result?.error("save_failed", e.message, null)
                }
            }
            REQUEST_PICK -> {
                val result = pendingPickResult
                pendingPickResult = null
                val uri = data?.data
                if (resultCode != Activity.RESULT_OK || uri == null) {
                    result?.success(null)
                    return
                }
                try {
                    val text = contentResolver.openInputStream(uri)?.use { input ->
                        input.readBytes().toString(Charsets.UTF_8)
                    }
                    if (text == null) {
                        result?.error("read_failed", "无法读取文件", null)
                    } else {
                        result?.success(text)
                    }
                } catch (e: Exception) {
                    result?.error("read_failed", e.message, null)
                }
            }
        }
    }

    companion object {
        private const val REQUEST_SAVE = 1001
        private const val REQUEST_PICK = 1002
    }
}
