/// 播客朗读队列控制器：状态机 + 队列操作 + 事件流（纯 Dart）。
///
/// 状态机：
/// ```
/// idle → loading → playing ⇄ paused → stopped | finished | error
///                    ↑  │
///                    └ restarting（jumpTo / next / previous / setRate 过渡态）
/// ```
/// 语义口径：
/// - [play] 从容错后的 `startIndex` 起把「该句到文末」整队交给引擎；
/// - [jumpTo] / [next] / [previous] 在播放中/暂停中都是「停掉引擎 → 从目标句
///   重新入队 → 播放」（restarting 过渡态）；未在播时等价于 [play]；
/// - [setRate] 播放中切换：**stop 后从当前句重入队**，因此**当前句从句首
///   重播**（不是句中无缝变速；引擎不支持句中改 rate 时这是最稳的语义）。
///   暂停中切倍速：同样从当前句重新入队并保持暂停（入队请求带
///   `startPaused: true`，原生在入队调用内直接停在暂停态、不先起音），恢复时
///   也从该句句首开始；
/// - [stop] 会为正在播的那句补发 `onSentenceFinish(cancelled)`，之后迟到的平台
///   取消/结束回调一律忽略（防串台）；
/// - 打断：系统打断开始 → `playing` 自动转 `paused`；打断结束且系统允许恢复
///   `shouldResume` 且不是用户主动暂停 → 转回 `playing`；
/// - 路由离开（拔耳机）：转 `paused` 但不记打断暂停，不参与打断结束的自动恢复。
library;

import 'dart:async';

import 'tts_document.dart';
import 'tts_engine.dart';
import 'tts_progress.dart';
import 'tts_types.dart';

/// 播放状态机的相位。
enum TtsPlaybackPhase {
  idle,
  loading,
  playing,
  paused,
  stopped,
  finished,
  error,
  restarting,
}

extension TtsPlaybackPhaseX on TtsPlaybackPhase {
  bool get isActive =>
      this == TtsPlaybackPhase.loading ||
      this == TtsPlaybackPhase.playing ||
      this == TtsPlaybackPhase.paused ||
      this == TtsPlaybackPhase.restarting;
}

/// 控制器对外事件（UI / 日志消费）。
sealed class TtsQueueEvent {
  const TtsQueueEvent();
}

final class TtsStateChangedEvent extends TtsQueueEvent {
  const TtsStateChangedEvent(this.previous, this.current);
  final TtsPlaybackPhase previous;
  final TtsPlaybackPhase current;
}

final class TtsSentenceStartEvent extends TtsQueueEvent {
  const TtsSentenceStartEvent(this.sentenceIndex);
  final int sentenceIndex;
}

final class TtsSentenceFinishEvent extends TtsQueueEvent {
  const TtsSentenceFinishEvent(this.sentenceIndex, this.reason);
  final int sentenceIndex;
  final TtsSentenceFinishReason reason;
}

final class TtsWordRangeEvent extends TtsQueueEvent {
  const TtsWordRangeEvent(this.sentenceIndex, this.start, this.end);
  final int sentenceIndex;
  final int start;
  final int end;
}

final class TtsQueueFinishedEvent extends TtsQueueEvent {
  const TtsQueueFinishedEvent();
}

final class TtsErrorEvent extends TtsQueueEvent {
  const TtsErrorEvent(this.error);
  final TtsError error;
}

/// 播客朗读队列控制器。
class TtsQueueController {
  TtsQueueController(
    this._engine, {
    TtsPlaybackOptions options = const TtsPlaybackOptions(),
  }) : _options = options {
    _sub = _engine.events.listen(_onEngineEvent);
  }

  final TtsQueueEngine _engine;
  TtsPlaybackOptions _options;
  StreamSubscription<TtsEngineEvent>? _sub;

  final StreamController<TtsQueueEvent> _events =
      StreamController<TtsQueueEvent>.broadcast();
  final List<void Function()> _listeners = <void Function()>[];

  TtsPlaybackPhase _phase = TtsPlaybackPhase.idle;
  TtsDocument? _document;
  int? _currentIndex;
  int? _lastIndex;
  TtsRate _rate = TtsRate.x100;
  TtsVoice? _voice;
  TtsError? _error;
  bool _sentenceActive = false;
  bool _pausedByInterruption = false;
  int _generation = 0;
  int _opSeq = 0;
  bool _disposed = false;

  TtsPlaybackPhase get phase => _phase;
  TtsDocument? get document => _document;
  TtsRate get rate => _rate;
  TtsVoice? get voice => _voice;
  TtsError? get error => _error;
  TtsCapabilities get capabilities => _engine.capabilities;
  Stream<TtsQueueEvent> get events => _events.stream;

  /// 当前句下标（只在播放/暂停/过渡中有值；停止后为 null）。
  int? get currentSentenceIndex => _currentIndex;

  /// 最近一次所在的句（停止/播完后仍保留，用于进度记忆/远程 play）。
  int? get lastSentenceIndex => _lastIndex ?? _currentIndex;

  bool get isPlaying => _phase == TtsPlaybackPhase.playing;
  bool get isPaused => _phase == TtsPlaybackPhase.paused;
  bool get isActive => _phase.isActive;

  void addListener(void Function() listener) {
    if (!_listeners.contains(listener)) _listeners.add(listener);
  }

  void removeListener(void Function() listener) {
    _listeners.remove(listener);
  }

  void _notify() {
    for (final listener in List<void Function()>.of(_listeners)) {
      listener();
    }
  }

  void _emit(TtsQueueEvent event) {
    if (!_events.isClosed) _events.add(event);
    _notify();
  }

  void _setPhase(TtsPlaybackPhase next) {
    if (_phase == next) return;
    final previous = _phase;
    _phase = next;
    _emit(TtsStateChangedEvent(previous, next));
  }

  void updateOptions(TtsPlaybackOptions options) {
    _options = options;
  }

  /// 装载文档（会先停掉正在播的）。
  Future<void> load(
    TtsDocument document, {
    TtsRate? rate,
    TtsVoice? voice,
  }) async {
    if (_disposed) return;
    _opSeq++;
    if (_phase.isActive) {
      await _engine.stop().catchError((_) {});
      if (_disposed) return;
    }
    _document = document;
    if (rate != null) _rate = rate;
    _voice = voice;
    _currentIndex = document.isEmpty ? null : 0;
    _lastIndex = null;
    _error = null;
    _sentenceActive = false;
    _pausedByInterruption = false;
    _setPhase(TtsPlaybackPhase.idle);
    _notify();
  }

  /// 从容错后的 [startIndex] 开始播放到文末。
  ///
  /// 返回是否成功入队；文档为空时进入 error（textEmpty）并返回 false。
  Future<bool> play({int startIndex = 0}) async {
    if (_disposed) return false;
    final document = _document;
    if (document == null) return false;
    if (document.isEmpty) {
      _fail(TtsError.fromCategory(TtsErrorCategory.textEmpty, code: 'text_empty'));
      return false;
    }
    final start = startIndex.clamp(0, document.length - 1);
    final token = ++_opSeq;
    final wasActive = _phase.isActive;
    if (_sentenceActive && _currentIndex != null) {
      _emit(
        TtsSentenceFinishEvent(
          _currentIndex!,
          TtsSentenceFinishReason.cancelled,
        ),
      );
      _sentenceActive = false;
    }
    _error = null;
    _pausedByInterruption = false;
    _currentIndex = start;
    _lastIndex = null;
    if (wasActive) {
      try {
        await _engine.stop();
      } catch (_) {
        // 停旧队列失败也继续入新队列。
      }
      if (token != _opSeq || _disposed) return false;
    }
    _setPhase(TtsPlaybackPhase.loading);
    return _startQueue(start, token, after: TtsPlaybackPhase.playing);
  }

  /// 暂停（仅 playing 有效）。
  Future<void> pause() async {
    if (_disposed || _phase != TtsPlaybackPhase.playing) return;
    final token = _opSeq;
    try {
      await _engine.pause();
    } on TtsEngineException catch (e) {
      if (token == _opSeq) _fail(e.error);
      return;
    } catch (e) {
      if (token == _opSeq) {
        _fail(
          TtsError.fromCategory(
            TtsErrorCategory.unknown,
            code: 'pause_failed',
            debugDetail: '$e',
          ),
        );
      }
      return;
    }
    if (token != _opSeq || _disposed) return;
    if (_phase == TtsPlaybackPhase.playing) {
      _pausedByInterruption = false;
      _setPhase(TtsPlaybackPhase.paused);
    }
  }

  /// 恢复（仅 paused 有效）。
  Future<void> resume() async {
    if (_disposed || _phase != TtsPlaybackPhase.paused) return;
    final token = _opSeq;
    try {
      await _engine.resume();
    } on TtsEngineException catch (e) {
      if (token == _opSeq) _fail(e.error);
      return;
    } catch (e) {
      if (token == _opSeq) {
        _fail(
          TtsError.fromCategory(
            TtsErrorCategory.unknown,
            code: 'resume_failed',
            debugDetail: '$e',
          ),
        );
      }
      return;
    }
    if (token != _opSeq || _disposed) return;
    if (_phase == TtsPlaybackPhase.paused) {
      _pausedByInterruption = false;
      _setPhase(TtsPlaybackPhase.playing);
    }
  }

  /// 停止（幂等）。正在播的句子补发 `finish(cancelled)`，状态进 stopped。
  Future<void> stop() async {
    if (_disposed) return;
    if (!_phase.isActive) return;
    _opSeq++;
    if (_sentenceActive && _currentIndex != null) {
      _emit(
        TtsSentenceFinishEvent(
          _currentIndex!,
          TtsSentenceFinishReason.cancelled,
        ),
      );
    }
    _sentenceActive = false;
    _lastIndex = _currentIndex ?? _lastIndex;
    _currentIndex = null;
    _pausedByInterruption = false;
    _setPhase(TtsPlaybackPhase.stopped);
    try {
      await _engine.stop();
    } catch (_) {
      // 停止失败不拦 UI：状态已是 stopped。
    }
  }

  /// 跳到第 [sentenceIndex] 句起播（播放中/暂停中走 restarting）。
  Future<void> jumpTo(int sentenceIndex) async {
    if (_disposed) return;
    final document = _document;
    if (document == null || document.isEmpty) return;
    final target = sentenceIndex.clamp(0, document.length - 1);
    if (!_phase.isActive) {
      await play(startIndex: target);
      return;
    }
    await _restartFrom(target, after: TtsPlaybackPhase.playing);
  }

  /// 下一句（已在最后一句则不动）。
  Future<void> next() async {
    if (_disposed) return;
    final document = _document;
    if (document == null || document.isEmpty) return;
    final base = _currentIndex ?? _lastIndex;
    if (base == null) {
      await play(startIndex: 0);
      return;
    }
    if (base + 1 >= document.length) return;
    await jumpTo(base + 1);
  }

  /// 上一句（第一句时从头重播该句）。
  Future<void> previous() async {
    if (_disposed) return;
    final document = _document;
    if (document == null || document.isEmpty) return;
    final base = _currentIndex ?? _lastIndex;
    if (base == null) {
      await play(startIndex: 0);
      return;
    }
    await jumpTo(base > 0 ? base - 1 : 0);
  }

  /// 切倍速。播放中：restarting → 当前句从句首重播；暂停中：保持暂停、
  /// 更新速度并从当前句重新入队。
  Future<void> setRate(TtsRate rate) async {
    if (_disposed) return;
    if (rate == _rate) return;
    _rate = rate;
    try {
      await _engine.setRate(rate);
    } catch (_) {
      // 引擎不支持运行时改速也不拦；下一次入队请求里带新档位。
    }
    if (_disposed || !_phase.isActive) {
      _notify();
      return;
    }
    final target = _currentIndex ?? _lastIndex ?? 0;
    final after = _phase == TtsPlaybackPhase.paused
        ? TtsPlaybackPhase.paused
        : TtsPlaybackPhase.playing;
    await _restartFrom(target, after: after);
  }

  /// 处理系统媒体控制远程命令（播放器锁屏 / 耳机 / 控制中心）。
  Future<void> handleRemoteCommand(TtsRemoteCommand command) async {
    if (_disposed) return;
    switch (command.kind) {
      case TtsRemoteCommandKind.play:
        if (_phase == TtsPlaybackPhase.paused) {
          await resume();
        } else if (!_phase.isActive) {
          await play(startIndex: _lastIndex ?? _currentIndex ?? 0);
        }
      case TtsRemoteCommandKind.pause:
        await pause();
      case TtsRemoteCommandKind.toggle:
        if (_phase == TtsPlaybackPhase.playing) {
          await pause();
        } else if (_phase == TtsPlaybackPhase.paused) {
          await resume();
        } else {
          await play(startIndex: _lastIndex ?? _currentIndex ?? 0);
        }
      case TtsRemoteCommandKind.next:
        await next();
      case TtsRemoteCommandKind.previous:
        await previous();
      case TtsRemoteCommandKind.seek:
        final document = _document;
        final positionMs = command.positionMs;
        if (document == null || document.isEmpty || positionMs == null) {
          return;
        }
        final offsets = document.sentenceStartOffsetsMs;
        var target = 0;
        for (var i = 0; i < offsets.length; i++) {
          if (offsets[i] <= positionMs) {
            target = i;
          } else {
            break;
          }
        }
        await jumpTo(target);
    }
  }

  /// 当前进度快照（app 层拿去落盘）。
  TtsProgress? snapshotProgress({DateTime? now}) {
    final document = _document;
    if (document == null || document.isEmpty) return null;
    final index = _lastIndex ?? _currentIndex ?? 0;
    return TtsProgress.capture(document, sentenceIndex: index, now: now);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _opSeq++;
    unawaited(_sub?.cancel());
    _listeners.clear();
    unawaited(_events.close());
    unawaited(_engine.stop().then((_) {}, onError: (_) {}));
  }

  // ── 内部 ────────────────────────────────────────────────────────

  Future<void> _restartFrom(
    int target,
    {required TtsPlaybackPhase after}
  ) async {
    final document = _document;
    if (document == null || document.isEmpty) return;
    final clamped = target.clamp(0, document.length - 1);
    final token = ++_opSeq;
    if (_sentenceActive && _currentIndex != null) {
      _emit(
        TtsSentenceFinishEvent(
          _currentIndex!,
          TtsSentenceFinishReason.cancelled,
        ),
      );
      _sentenceActive = false;
    }
    _error = null;
    _pausedByInterruption = false;
    _currentIndex = clamped;
    _lastIndex = null;
    _setPhase(TtsPlaybackPhase.restarting);
    try {
      await _engine.stop();
    } catch (_) {
      // 停旧队列失败也继续入新队列。
    }
    if (token != _opSeq || _disposed) return;
    await _startQueue(clamped, token, after: after);
  }

  Future<bool> _startQueue(
    int startIndex,
    int token, {
    required TtsPlaybackPhase after,
  }) async {
    final document = _document;
    if (document == null || document.isEmpty) return false;
    final generation = ++_generation;
    final offsets = document.sentenceStartOffsetsMs;
    final utterances = <TtsEngineUtterance>[];
    for (var i = startIndex; i < document.length; i++) {
      final sentence = document.sentences[i];
      final next = i + 1 < document.length ? document.sentences[i + 1] : null;
      utterances.add(
        TtsEngineUtterance(
          index: i,
          text: sentence.text,
          postDelayMs: _options.postDelayMsFor(sentence, next),
          startOffsetMs: offsets[i],
        ),
      );
    }
    final request = TtsQueueRequest(
      generation: generation,
      utterances: utterances,
      rate: _rate,
      voice: _voice,
      languageTag: document.languageTag,
      title: document.title ?? document.id,
      engineRate: TtsRateCalibration.engineRateFor(
        _platformOf(_engine.capabilities),
        _rate,
      ),
      estimatedDurationMs: document.estimatedDurationMs,
      startPaused: after == TtsPlaybackPhase.paused,
    );
    try {
      await _engine.speakQueue(request);
    } on TtsEngineException catch (e) {
      if (token == _opSeq && !_disposed) _fail(e.error);
      return false;
    } catch (e) {
      if (token == _opSeq && !_disposed) {
        _fail(
          TtsError.fromCategory(
            TtsErrorCategory.unknown,
            code: 'speak_failed',
            debugDetail: '$e',
          ),
        );
      }
      return false;
    }
    if (token != _opSeq || _disposed) return true;
    if (after == TtsPlaybackPhase.paused) {
      try {
        await _engine.pause();
      } catch (_) {
        // 暂停失败退化为播放态，避免卡在 restarting。
      }
      if (token != _opSeq || _disposed) return true;
    }
    _setPhase(after);
    return true;
  }

  void _fail(TtsError error) {
    if (_disposed) return;
    _error = error;
    _sentenceActive = false;
    _setPhase(TtsPlaybackPhase.error);
    _emit(TtsErrorEvent(error));
    unawaited(_engine.stop().then((_) {}, onError: (_) {}));
  }

  void _onEngineEvent(TtsEngineEvent event) {
    if (_disposed) return;
    switch (event) {
      case TtsEngineSentenceStart(:final index):
        if (!_phase.isActive) return;
        final document = _document;
        if (document == null || index < 0 || index >= document.length) {
          return;
        }
        _currentIndex = index;
        _lastIndex = null;
        _sentenceActive = true;
        if (_phase == TtsPlaybackPhase.loading) {
          _setPhase(TtsPlaybackPhase.playing);
        }
        _emit(TtsSentenceStartEvent(index));

      case TtsEngineSentenceFinish(:final index, :final reason):
        if (!_phase.isActive) return;
        // 重新入队时旧队列迟到的 cancel 已由控制器补发过，不重复。
        if (_phase == TtsPlaybackPhase.restarting &&
            reason == TtsSentenceFinishReason.cancelled) {
          return;
        }
        _sentenceActive = false;
        _emit(TtsSentenceFinishEvent(index, reason));

      case TtsEngineWordRange(:final index, :final start, :final end):
        if (_phase != TtsPlaybackPhase.playing) return;
        _emit(TtsWordRangeEvent(index, start, end));

      case TtsEngineQueueFinished():
        if (!_phase.isActive) return;
        if (_phase == TtsPlaybackPhase.restarting) return;
        _sentenceActive = false;
        _lastIndex = _currentIndex ?? _lastIndex;
        _currentIndex = null;
        _emit(const TtsQueueFinishedEvent());
        _setPhase(TtsPlaybackPhase.finished);

      case TtsEngineErrorEvent(:final error):
        _fail(error);

      case TtsEngineInterruptionEvent(:final began, :final shouldResume):
        if (began) {
          if (_phase == TtsPlaybackPhase.playing) {
            _pausedByInterruption = true;
            _setPhase(TtsPlaybackPhase.paused);
          }
        } else if (shouldResume &&
            _phase == TtsPlaybackPhase.paused &&
            _pausedByInterruption) {
          _pausedByInterruption = false;
          _setPhase(TtsPlaybackPhase.playing);
        }

      case TtsEngineRouteUnavailableEvent():
        // 耳机拔出等路由离开：暂停但不记「打断暂停」（与原生 route 分支
        // 不置位对齐），之后打断结束带 shouldResume 也不会自动恢复。
        if (_phase == TtsPlaybackPhase.playing) {
          _pausedByInterruption = false;
          _setPhase(TtsPlaybackPhase.paused);
        }

      case TtsEngineRemoteCommandEvent(:final command):
        unawaited(handleRemoteCommand(command));
    }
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
