import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';

import 'tts_engine.dart';
import 'tts_types.dart';

/// 播客级系统 TTS 队列引擎的平台通道实现（通道名仍是 `kit/tts`）。
///
/// 与整答朗读的 [MethodChannelTtsService]（`speak` / `stop`）共用同一条
/// `kit/tts` 通道，方法名分命名空间：
///
/// Dart → 原生：
/// - `engine.listVoices` → `List<Map>`（`{id,name,languageTag,quality,isOffline}`）
/// - `engine.queue` `{generation, items:[{index,text,postDelayMs,startOffsetMs}],
///   rate: double(已校准引擎值), ratePreset: String, title, language, voiceId,
///   estimatedDurationMs, startPaused: bool}`：队列播完/被 stop 前原生按顺序回传事件
///   （`startPaused=true` 时原生在本次调用内直接把队列停在暂停态，不先起音）
/// - `engine.pause` / `engine.resume` / `engine.stop` / `engine.setRate {rate,
///   ratePreset}`（`setRate` 只更新后续入队参数；控制器负责 stop + 重入队）
///
/// 原生 → Dart（原生通过同一 channel 调 `event`）：
/// `{type: start|finish|cancel|pause|word|queueDone|error|interruptionBegan|
/// interruptionEnded|routeUnavailable|remote, generation, index, start, end,
/// code, message, shouldResume, command, positionMs}`
///
/// 平台原始回调统一过 [TtsRawCallbackGate]：cancel 终态抑制后续 finish、
/// pause 多 idx 不采信、当前句只认 start —— 两个 spike 坑在这里和原生两侧
/// 双保险。
class MethodChannelTtsQueueEngine implements TtsQueueEngine {
  MethodChannelTtsQueueEngine({
    MethodChannel? channel,
    TtsCapabilities? capabilities,
  }) : _channel = channel ?? const MethodChannel('kit/tts'),
       _capabilities = capabilities ?? defaultSystemTtsCapabilities() {
    _channel.setMethodCallHandler(_handleNativeCall);
    _liveEngines[_channel.name] = this;
  }

  /// 同通道名当前活跃的引擎：原生事件处理器在通道上只有一份（按通道名注册），
  /// 新建引擎会接管；旧引擎随后 dispose 时不得再清掉新引擎的处理器，也不得
  /// 再向原生发 `engine.stop`（否则会停掉新队列——切节目/重建页面的串播坑）。
  static final Map<String, MethodChannelTtsQueueEngine> _liveEngines =
      <String, MethodChannelTtsQueueEngine>{};

  /// 按当前平台给默认能力声明（原生可另经 `engine.capabilities` 覆盖，二期）。
  static TtsCapabilities defaultSystemTtsCapabilities() {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return const TtsCapabilities(
          sentenceCallbacks: true,
          wordCallbacks: false,
          backgroundPlayback: true,
          supportsPauseResume: false,
          engine: 'system-android',
        );
      case TargetPlatform.iOS:
        return const TtsCapabilities(
          sentenceCallbacks: true,
          wordCallbacks: true,
          backgroundPlayback: true,
          supportsPauseResume: true,
          engine: 'system-ios',
        );
      case TargetPlatform.macOS:
        return const TtsCapabilities(
          sentenceCallbacks: true,
          wordCallbacks: true,
          backgroundPlayback: false,
          supportsPauseResume: true,
          engine: 'system-macos',
        );
      case TargetPlatform.fuchsia:
      case TargetPlatform.linux:
      case TargetPlatform.windows:
        return const TtsCapabilities(
          sentenceCallbacks: false,
          wordCallbacks: false,
          backgroundPlayback: false,
          supportsPauseResume: false,
          engine: 'system-other',
        );
    }
  }

  final MethodChannel _channel;
  final TtsCapabilities _capabilities;
  final StreamController<TtsEngineEvent> _events =
      StreamController<TtsEngineEvent>.broadcast();

  TtsRawCallbackGate? _gate;
  int _generation = 0;
  bool _disposed = false;

  @override
  TtsCapabilities get capabilities => _capabilities;

  @override
  Stream<TtsEngineEvent> get events => _events.stream;

  Future<Object?> _handleNativeCall(MethodCall call) async {
    if (call.method == 'event' || call.method == 'onTtsEvent') {
      final raw = TtsRawEvent.tryParse(call.arguments);
      if (raw != null) _handleRaw(raw);
      return null;
    }
    throw MissingPluginException();
  }

  void _handleRaw(TtsRawEvent raw) {
    if (_disposed) return;
    if (raw.generation != null && raw.generation != _generation) return;
    final gate = _gate;
    if (gate == null) return;
    for (final event in gate.handle(raw)) {
      if (!_events.isClosed) _events.add(event);
    }
  }

  TtsEngineException _unavailable(Object error) {
    if (error is TtsEngineException) return error;
    if (error is MissingPluginException) {
      return TtsEngineException(
        TtsError.fromCategory(
          TtsErrorCategory.engineUnavailable,
          code: 'channel_missing',
          debugDetail: error.message,
        ),
      );
    }
    if (error is PlatformException) {
      return TtsEngineException(
        TtsError.fromPlatformCode(error.code, message: error.message),
      );
    }
    return TtsEngineException(
      TtsError.fromCategory(
        TtsErrorCategory.unknown,
        code: 'platform_error',
        debugDetail: '$error',
      ),
    );
  }

  @override
  Future<List<TtsVoice>> listVoices() async {
    if (_disposed) return const <TtsVoice>[];
    try {
      final raw = await _channel.invokeMethod<Object?>('engine.listVoices');
      if (raw is! List) return const <TtsVoice>[];
      final voices = <TtsVoice>[];
      for (final item in raw) {
        if (item is Map) voices.add(TtsVoice.fromJson(item));
      }
      return voices;
    } catch (error) {
      throw _unavailable(error);
    }
  }

  @override
  Future<void> speakQueue(TtsQueueRequest request) async {
    if (_disposed) {
      throw TtsEngineException(
        TtsError.fromCategory(TtsErrorCategory.cancelled, code: 'disposed'),
      );
    }
    _generation = request.generation;
    _gate = TtsRawCallbackGate(
      generation: request.generation,
      indices: [for (final u in request.utterances) u.index],
    );
    try {
      await _channel.invokeMethod<void>('engine.queue', <String, Object?>{
        'generation': request.generation,
        'items': [for (final u in request.utterances) u.toJson()],
        'rate': request.engineRate,
        'ratePreset': request.rate.name,
        if (request.title != null && request.title!.isNotEmpty)
          'title': request.title,
        if (request.languageTag != null && request.languageTag!.isNotEmpty)
          'language': request.languageTag,
        if (request.voice != null && request.voice!.id.isNotEmpty)
          'voiceId': request.voice!.id,
        'estimatedDurationMs': request.estimatedDurationMs,
        'startPaused': request.startPaused,
      });
    } catch (error) {
      throw _unavailable(error);
    }
  }

  @override
  Future<void> pause() async {
    if (_disposed) return;
    try {
      await _channel.invokeMethod<void>('engine.pause');
    } catch (error) {
      throw _unavailable(error);
    }
  }

  @override
  Future<void> resume() async {
    if (_disposed) return;
    try {
      await _channel.invokeMethod<void>('engine.resume');
    } catch (error) {
      throw _unavailable(error);
    }
  }

  @override
  Future<void> stop() async {
    if (_disposed) return;
    try {
      await _channel.invokeMethod<void>('engine.stop');
    } catch (_) {
      // 停止失败不拦 UI：控制器状态已经复位。
    }
  }

  @override
  Future<void> setRate(TtsRate rate) async {
    if (_disposed) return;
    final engineRate = TtsRateCalibration.engineRateFor(
      _platformOf(_capabilities),
      rate,
    );
    try {
      await _channel.invokeMethod<void>('engine.setRate', <String, Object?>{
        'rate': engineRate,
        'ratePreset': rate.name,
      });
    } catch (_) {
      // 引擎不支持运行时改速不拦；下一次 `engine.queue` 会带新档位。
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _gate?.endQueue();
    _gate = null;
    final name = _channel.name;
    if (identical(_liveEngines[name], this)) {
      _liveEngines.remove(name);
      try {
        await _channel.invokeMethod<void>('engine.stop');
      } catch (_) {
        // 没有原生实现也正常退出。
      }
      _channel.setMethodCallHandler(null);
    }
    await _events.close();
  }

  static TtsPlatform _platformOf(TtsCapabilities capabilities) {
    final engine = capabilities.engine.toLowerCase();
    if (engine.contains('android')) return TtsPlatform.android;
    if (engine.contains('ios')) return TtsPlatform.ios;
    if (engine.contains('macos') || engine.contains('mac')) {
      return TtsPlatform.macos;
    }
    return TtsPlatform.other;
  }
}
