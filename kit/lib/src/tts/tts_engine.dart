/// 播客级 TTS 引擎接口 + 平台原始回调适配（纯 Dart）。
///
/// 分层：
/// - 平台通道（iOS `AVSpeechSynthesizer` / Android `TextToSpeech`）发上来的是
///   **原始回调** [TtsRawEvent]（start/finish/cancel/pause/word/queueDone/…）；
/// - [TtsRawCallbackGate] 把原始回调规整成干净事件 [TtsEngineEvent]，并在这里
///   统一挡掉两个系统坑（2026-12-31 spike 实测）：
///   1. **cancel 终态**：`stopSpeaking` 对队列每句先 `didCancel` 再 `didFinish`；
///      cancel 之后同一句的 finish/pause/word 全部抑制；
///   2. **pause 多 idx**：暂停回调对当前句 + 所有排队句都会触发；本层不把
///      pause 当句子开始/结尾，**当前句只认 start（didStart）**。
/// - [TtsQueueEngine] 是控制器看到的引擎接口；云端 TTS 二期实现同一接口。
library;

import 'dart:async';

import 'tts_types.dart';

/// 句子结束原因。
enum TtsSentenceFinishReason { completed, cancelled }

/// 引擎发出的干净事件（控制器消费）。
sealed class TtsEngineEvent {
  const TtsEngineEvent();
}

final class TtsEngineSentenceStart extends TtsEngineEvent {
  const TtsEngineSentenceStart(this.index);
  final int index;
}

final class TtsEngineSentenceFinish extends TtsEngineEvent {
  const TtsEngineSentenceFinish(this.index, this.reason);
  final int index;
  final TtsSentenceFinishReason reason;
}

/// 词级范围回调（UTF-16 偏移，相对该句朗读文本）。
final class TtsEngineWordRange extends TtsEngineEvent {
  const TtsEngineWordRange(this.index, this.start, this.end);
  final int index;
  final int start;
  final int end;
}

final class TtsEngineQueueFinished extends TtsEngineEvent {
  const TtsEngineQueueFinished();
}

final class TtsEngineErrorEvent extends TtsEngineEvent {
  const TtsEngineErrorEvent(this.error);
  final TtsError error;
}

/// 打断事件：began=true 表示被系统打断（来电/闹钟/Siri/音频焦点抢占，暂停）；
/// began=false 表示打断结束，[shouldResume] 为 true 时系统允许恢复播放。
final class TtsEngineInterruptionEvent extends TtsEngineEvent {
  const TtsEngineInterruptionEvent({required this.began, this.shouldResume = false});
  final bool began;
  final bool shouldResume;
}

/// 音频路由离开（耳机拔出）导致的暂停。与 [TtsEngineInterruptionEvent]
/// 分开：路由暂停不记「打断暂停」，之后即使收到
/// `interruptionEnded(shouldResume: true)` 也不会自动恢复——与 iOS 原生
/// 「拔耳机暂停、不自动续播」的口径一致（原生 route 分支不置
/// `ttsPausedByInterruption`）。
final class TtsEngineRouteUnavailableEvent extends TtsEngineEvent {
  const TtsEngineRouteUnavailableEvent();
}

final class TtsEngineRemoteCommandEvent extends TtsEngineEvent {
  const TtsEngineRemoteCommandEvent(this.command);
  final TtsRemoteCommand command;
}

/// 平台原始回调类型（原生侧通过 `kit/tts` 通道回传）。
enum TtsRawEventKind {
  start,
  finish,
  cancel,
  pause,
  word,
  queueDone,
  error,
  interruptionBegan,
  interruptionEnded,
  routeUnavailable,
  remote,
}

/// 平台原始回调（未经过滤）。
class TtsRawEvent {
  const TtsRawEvent({
    required this.kind,
    this.generation,
    this.index,
    this.start,
    this.end,
    this.code,
    this.message,
    this.shouldResume = false,
    this.command,
    this.positionMs,
  });

  final TtsRawEventKind kind;

  /// 队列代号：原生侧回传，与当前队列不一致的回调直接丢弃（防旧队列串台）。
  final int? generation;

  final int? index;
  final int? start;
  final int? end;
  final String? code;
  final String? message;
  final bool shouldResume;
  final String? command;
  final int? positionMs;

  /// 从通道 map 解析；未知类型返回 null（忽略，不抛错）。
  static TtsRawEvent? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final type = raw['type'];
    final kind = switch (type) {
      'start' => TtsRawEventKind.start,
      'finish' => TtsRawEventKind.finish,
      'cancel' => TtsRawEventKind.cancel,
      'pause' => TtsRawEventKind.pause,
      'word' => TtsRawEventKind.word,
      'queueDone' => TtsRawEventKind.queueDone,
      'error' => TtsRawEventKind.error,
      'interruptionBegan' => TtsRawEventKind.interruptionBegan,
      'interruptionEnded' => TtsRawEventKind.interruptionEnded,
      'routeUnavailable' => TtsRawEventKind.routeUnavailable,
      'remote' => TtsRawEventKind.remote,
      _ => null,
    };
    if (kind == null) return null;
    int? asInt(Object? v) => v is num ? v.toInt() : null;
    return TtsRawEvent(
      kind: kind,
      generation: asInt(raw['generation']),
      index: asInt(raw['index']),
      start: asInt(raw['start']),
      end: asInt(raw['end']),
      code: raw['code'] is String ? raw['code']! as String : null,
      message: raw['message'] is String ? raw['message']! as String : null,
      shouldResume: raw['shouldResume'] == true,
      command: raw['command'] is String ? raw['command']! as String : null,
      positionMs: asInt(raw['positionMs']),
    );
  }
}

/// 原始回调过滤器：一次队列播放对应一个 gate，把系统坑挡在引擎边界。
class TtsRawCallbackGate {
  TtsRawCallbackGate({
    required this.generation,
    required List<int> indices,
  }) : _expected = Set<int>.of(indices),
       _lastIndex = indices.isEmpty ? -1 : indices.last;

  /// 按连续区间 [startIndex, endInclusive] 建 gate。
  factory TtsRawCallbackGate.forRange(
    int generation, {
    required int startIndex,
    required int endInclusive,
  }) {
    return TtsRawCallbackGate(
      generation: generation,
      indices: [for (var i = startIndex; i <= endInclusive; i++) i],
    );
  }

  final int generation;
  Set<int> _expected;
  int _lastIndex;
  bool _active = true;
  bool _queueFinishedEmitted = false;
  int _currentIndex = -1;
  final Set<int> _cancelled = <int>{};
  final Set<int> _finished = <int>{};

  /// 当前句只认 didStart（pause 不改变它）。
  int get currentIndex => _currentIndex;

  bool get isActive => _active;

  /// 换成新队列（同一 gate 复用）并清空状态。
  void beginQueue(List<int> indices) {
    _expected = Set<int>.of(indices);
    _lastIndex = indices.isEmpty ? -1 : indices.last;
    _active = true;
    _queueFinishedEmitted = false;
    _currentIndex = -1;
    _cancelled.clear();
    _finished.clear();
  }

  void endQueue() {
    _active = false;
  }

  /// 处理一条原始回调，返回规整后的事件（可能为空）。
  List<TtsEngineEvent> handle(TtsRawEvent raw) {
    if (raw.generation != null && raw.generation != generation) {
      return const <TtsEngineEvent>[];
    }
    if (!_active) return const <TtsEngineEvent>[];
    switch (raw.kind) {
      case TtsRawEventKind.start:
        final idx = raw.index;
        if (idx == null || !_expected.contains(idx)) {
          return const <TtsEngineEvent>[];
        }
        if (_cancelled.contains(idx) || _finished.contains(idx)) {
          return const <TtsEngineEvent>[];
        }
        _currentIndex = idx;
        return <TtsEngineEvent>[TtsEngineSentenceStart(idx)];

      case TtsRawEventKind.finish:
        final idx = raw.index;
        if (idx == null || !_expected.contains(idx)) {
          return const <TtsEngineEvent>[];
        }
        // 坑 1：cancel 是终态，cancel 之后的 finish 必须抑制。
        if (_cancelled.contains(idx) || _finished.contains(idx)) {
          return const <TtsEngineEvent>[];
        }
        _finished.add(idx);
        final events = <TtsEngineEvent>[
          TtsEngineSentenceFinish(idx, TtsSentenceFinishReason.completed),
        ];
        if (idx == _lastIndex && !_queueFinishedEmitted) {
          _queueFinishedEmitted = true;
          events.add(const TtsEngineQueueFinished());
        }
        return events;

      case TtsRawEventKind.cancel:
        final idx = raw.index;
        if (idx == null || !_expected.contains(idx)) {
          return const <TtsEngineEvent>[];
        }
        if (_cancelled.contains(idx) || _finished.contains(idx)) {
          return const <TtsEngineEvent>[];
        }
        _cancelled.add(idx);
        _finished.add(idx);
        if (_currentIndex == idx) _currentIndex = -1;
        return <TtsEngineEvent>[
          TtsEngineSentenceFinish(idx, TtsSentenceFinishReason.cancelled),
        ];

      case TtsRawEventKind.pause:
        // 坑 2：pause 对当前句 + 所有排队句都触发；不采信为句子起止。
        return const <TtsEngineEvent>[];

      case TtsRawEventKind.word:
        final idx = raw.index;
        final start = raw.start;
        final end = raw.end;
        if (idx == null ||
            start == null ||
            end == null ||
            start < 0 ||
            end < start) {
          return const <TtsEngineEvent>[];
        }
        if (idx != _currentIndex ||
            _cancelled.contains(idx) ||
            _finished.contains(idx)) {
          return const <TtsEngineEvent>[];
        }
        return <TtsEngineEvent>[TtsEngineWordRange(idx, start, end)];

      case TtsRawEventKind.queueDone:
        if (_queueFinishedEmitted) return const <TtsEngineEvent>[];
        // 整队都被取消（stop）时 queueDone 不算「自然播完」。
        if (_expected.isNotEmpty && _cancelled.containsAll(_expected)) {
          return const <TtsEngineEvent>[];
        }
        _queueFinishedEmitted = true;
        return const <TtsEngineEvent>[TtsEngineQueueFinished()];

      case TtsRawEventKind.error:
        _active = false;
        return <TtsEngineEvent>[
          TtsEngineErrorEvent(
            TtsError.fromPlatformCode(raw.code, message: raw.message),
          ),
        ];

      case TtsRawEventKind.interruptionBegan:
        return const <TtsEngineEvent>[
          TtsEngineInterruptionEvent(began: true),
        ];

      case TtsRawEventKind.routeUnavailable:
        // 路由离开（拔耳机）单列：不参与「打断暂停 → 打断结束自动恢复」。
        return const <TtsEngineEvent>[TtsEngineRouteUnavailableEvent()];

      case TtsRawEventKind.interruptionEnded:
        return <TtsEngineEvent>[
          TtsEngineInterruptionEvent(
            began: false,
            shouldResume: raw.shouldResume,
          ),
        ];

      case TtsRawEventKind.remote:
        final kind = switch (raw.command) {
          'play' => TtsRemoteCommandKind.play,
          'pause' => TtsRemoteCommandKind.pause,
          'toggle' => TtsRemoteCommandKind.toggle,
          'next' => TtsRemoteCommandKind.next,
          'previous' => TtsRemoteCommandKind.previous,
          'seek' => TtsRemoteCommandKind.seek,
          _ => null,
        };
        if (kind == null) return const <TtsEngineEvent>[];
        return <TtsEngineEvent>[
          TtsEngineRemoteCommandEvent(
            TtsRemoteCommand(kind, positionMs: raw.positionMs),
          ),
        ];
    }
  }
}

/// 交给引擎的一次队列条目（对应文档里的一句）。
class TtsEngineUtterance {
  const TtsEngineUtterance({
    required this.index,
    required this.text,
    this.postDelayMs = 0,
    this.startOffsetMs = 0,
  });

  /// 文档里的绝对句下标（入队可能从句中间开始，index 仍是绝对下标）。
  final int index;

  /// 朗读文本（已规范化）。
  final String text;

  /// 本句播完后的停顿毫秒（句间/段落延迟；最后一句为 0）。
  final int postDelayMs;

  /// 本句在整篇时间轴上的预计起始毫秒（Now Playing elapsed / seek 定位）。
  final int startOffsetMs;

  factory TtsEngineUtterance.fromJson(Map<Object?, Object?> json) =>
      TtsEngineUtterance(
        index: json['index'] is num ? (json['index']! as num).toInt() : 0,
        text: '${json['text'] ?? ''}',
        postDelayMs: json['postDelayMs'] is num
            ? (json['postDelayMs']! as num).toInt()
            : 0,
        startOffsetMs: json['startOffsetMs'] is num
            ? (json['startOffsetMs']! as num).toInt()
            : 0,
      );

  Map<String, Object?> toJson() => {
    'index': index,
    'text': text,
    'postDelayMs': postDelayMs,
    'startOffsetMs': startOffsetMs,
  };
}

/// 一次排队播放的参数（标题/总时长给 Now Playing / MediaSession 用）。
class TtsQueueRequest {
  const TtsQueueRequest({
    required this.generation,
    required this.utterances,
    required this.rate,
    this.voice,
    this.languageTag,
    this.title,
    this.engineRate = 0.5,
    this.estimatedDurationMs = 0,
    this.startPaused = false,
  });

  final int generation;
  final List<TtsEngineUtterance> utterances;
  final TtsRate rate;
  final TtsVoice? voice;
  final String? languageTag;
  final String? title;
  final double engineRate;
  final int estimatedDurationMs;

  /// 以暂停态入队（暂停中切倍速 / 暂停态重建队列）：原生在同一个
  /// `engine.queue` 调用内直接把队列停在暂停态，不再先起播再等
  /// `engine.pause`（避免暂停态切倍速时极短起音）。
  final bool startPaused;
}

/// 平台 TTS 队列引擎接口（系统 TTS 先行；云端 TTS 二期实现同一接口）。
abstract interface class TtsQueueEngine {
  /// 能力声明（句级/词级回调、后台、倍速档位、是否真暂停）。
  TtsCapabilities get capabilities;

  /// 规整后的事件流（广播）。
  Stream<TtsEngineEvent> get events;

  /// 列出可用音色；引擎不可用时抛 [TtsEngineException]。
  Future<List<TtsVoice>> listVoices();

  /// 把 [utterances] 排队播完；调用返回后引擎开始播（事件经 [events] 发出）。
  Future<void> speakQueue(TtsQueueRequest request);

  Future<void> pause();

  Future<void> resume();

  Future<void> stop();

  /// 更新倍速（控制器负责 stop + 从句首重入队；引擎侧只记参数）。
  Future<void> setRate(TtsRate rate);

  Future<void> dispose();
}

/// 测试 / 降级用假引擎：不发声，由测试手动 emit 事件。
class FakeTtsQueueEngine implements TtsQueueEngine {
  FakeTtsQueueEngine({
    this.capabilities = const TtsCapabilities(
      sentenceCallbacks: true,
      wordCallbacks: true,
      backgroundPlayback: true,
      supportsPauseResume: true,
      engine: 'fake',
    ),
    List<TtsVoice>? voices,
  }) : _voices = voices ?? const <TtsVoice>[
         TtsVoice(
           id: 'fake-zh',
           name: 'Fake Chinese',
           languageTag: 'zh-CN',
           quality: TtsVoiceQuality.enhanced,
         ),
       ];

  @override
  final TtsCapabilities capabilities;

  final List<TtsVoice> _voices;

  final StreamController<TtsEngineEvent> _events =
      StreamController<TtsEngineEvent>.broadcast();

  /// 每次 speakQueue 的请求（顺序）。
  final List<TtsQueueRequest> queues = <TtsQueueRequest>[];

  final List<TtsRate> rateChanges = <TtsRate>[];
  int pauseCalls = 0;
  int resumeCalls = 0;
  int stopCalls = 0;
  int disposeCalls = 0;
  int listVoicesCalls = 0;

  /// 设成非 null 时 speakQueue 抛 [TtsEngineException]。
  TtsError? failSpeakWith;

  @override
  Stream<TtsEngineEvent> get events => _events.stream;

  @override
  Future<List<TtsVoice>> listVoices() async {
    listVoicesCalls++;
    return List<TtsVoice>.of(_voices);
  }

  @override
  Future<void> speakQueue(TtsQueueRequest request) async {
    queues.add(request);
    final failure = failSpeakWith;
    if (failure != null) throw TtsEngineException(failure);
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
  }

  @override
  Future<void> resume() async {
    resumeCalls++;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }

  @override
  Future<void> setRate(TtsRate rate) async {
    rateChanges.add(rate);
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
    await _events.close();
  }

  void emit(TtsEngineEvent event) {
    if (!_events.isClosed) _events.add(event);
  }

  void emitStart(int index) => emit(TtsEngineSentenceStart(index));

  void emitFinish(
    int index, {
    TtsSentenceFinishReason reason = TtsSentenceFinishReason.completed,
  }) => emit(TtsEngineSentenceFinish(index, reason));

  void emitWord(int index, int start, int end) =>
      emit(TtsEngineWordRange(index, start, end));

  void emitQueueFinished() => emit(const TtsEngineQueueFinished());

  void emitError(TtsError error) => emit(TtsEngineErrorEvent(error));

  void emitInterruption({required bool began, bool shouldResume = false}) =>
      emit(
        TtsEngineInterruptionEvent(began: began, shouldResume: shouldResume),
      );

  void emitRemote(TtsRemoteCommand command) =>
      emit(TtsEngineRemoteCommandEvent(command));
}
