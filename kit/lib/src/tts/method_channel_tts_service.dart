import 'package:flutter/services.dart';

import 'tts_service.dart';

/// 系统 TTS 的平台通道实现（通道名 `kit/tts`）。
///
/// 通道协议（原生侧按 app 平台接线，iOS `AVSpeechSynthesizer` /
/// Android `TextToSpeech` / macOS `AVSpeechSynthesizer` 等）：
/// - `speak`：参数 `{text: String, language?: String}`（`language` 为 BCP-47
///   标签，如 `zh-CN` / `en-US`）；该段播完或被 `stop` 打断后 `result` 完成。
/// - `stop`：无参数；停止当前朗读并让挂起的 `speak` 结果完成。
///
/// 缺通道 / 引擎初始化失败时 [speak] 抛 [TtsUnavailableException]，由调用方
/// 明确提示「朗读不可用」，不假装在播；[stop] 静默容错。
class MethodChannelTtsService implements TtsService {
  const MethodChannelTtsService([
    this._channel = const MethodChannel('kit/tts'),
  ]);

  final MethodChannel _channel;

  @override
  Future<void> speak(String text, {String? languageTag}) async {
    try {
      await _channel.invokeMethod<void>('speak', <String, Object?>{
        'text': text,
        if (languageTag != null && languageTag.isNotEmpty)
          'language': languageTag,
      });
    } on MissingPluginException {
      throw const TtsUnavailableException('tts channel missing');
    } on PlatformException catch (e) {
      throw TtsUnavailableException(e.message ?? e.code);
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } on MissingPluginException {
      // 没有原生实现（测试 / 桌面无通道）时无需停。
    } on PlatformException {
      // 停止失败不拦 UI：状态机已复位为空闲。
    }
  }
}
