import 'dart:async';

import 'tts_text.dart';

/// 平台系统 TTS 能力契约（纯 Dart，无平台依赖）。
///
/// 底座只定接口与播放状态机（[TtsPlayer]），平台实现由 app / Flutter 层注入：
/// - Flutter 层通用通道实现见 `kit_ui.dart` 的 `MethodChannelTtsService`
///   （通道名 `kit/tts`，原生侧 `speak {text, language}` / `stop`）；
/// - 测试 / 降级用 [MemoryTtsService]。
///
/// 约定：同一时刻只播一条；[speak] 返回的 Future 在该段播完、被 [stop] 打断
/// 或平台出错时完成 / 抛错。分段（长文本切段）由 [TtsPlayer] 负责，实现方
/// 每次只处理一段文本。
abstract interface class TtsService {
  /// 朗读一段文本；播完（或被 [stop] 打断）后 Future 才完成。
  /// 平台不可用 / 初始化失败时抛 [TtsUnavailableException]。
  Future<void> speak(String text, {String? languageTag});

  /// 停止当前朗读（幂等；没有在播也算成功）。
  Future<void> stop();
}

/// 系统 TTS 不可用（通道未注册、引擎初始化失败等）。
///
/// 调用方据此给出「当前设备不支持朗读」之类的明确提示，不假装在播。
class TtsUnavailableException implements Exception {
  const TtsUnavailableException([this.message = 'tts unavailable']);

  final String message;

  @override
  String toString() => 'TtsUnavailableException: $message';
}

/// 一次朗读的状态快照。
class TtsPlaybackState {
  const TtsPlaybackState.idle()
    : itemId = null,
      chunkIndex = 0,
      chunkCount = 0;

  const TtsPlaybackState.speaking({
    required this.itemId,
    required this.chunkIndex,
    required this.chunkCount,
  });

  /// 正在朗读的条目 id（如消息 id）；空闲为 null。
  final String? itemId;

  /// 当前段下标（从 0 起）。
  final int chunkIndex;

  /// 本次朗读总段数。
  final int chunkCount;

  bool get isSpeaking => itemId != null;

  bool isSpeakingItem(String id) => itemId == id;

  @override
  bool operator ==(Object other) =>
      other is TtsPlaybackState &&
      other.itemId == itemId &&
      other.chunkIndex == chunkIndex &&
      other.chunkCount == chunkCount;

  @override
  int get hashCode => Object.hash(itemId, chunkIndex, chunkCount);

  @override
  String toString() =>
      'TtsPlaybackState(itemId: $itemId, chunk: $chunkIndex/$chunkCount)';
}

/// 朗读播放器：整条回答的「播放 / 停止 / 状态回调 / 同一时刻只播一条」。
///
/// 职责：
/// - 开始读新的一条前先停掉正在读的（天然单条）；
/// - 用 [TtsText.prepare] 去 Markdown 记号、跳围栏代码块，再用 [TtsText.chunk]
///   分段，顺序交给 [TtsService] 播，长回答不超系统 TTS 单次输入限制；
/// - 状态变化同步回调监听者（UI 据此切「朗读中 / 停止」态）；
/// - 平台不可用（[TtsUnavailableException] 等）时复位为空闲并把错误抛给调用方，
///   让 UI 明确提示而不是卡在朗读态。
///
/// 纯 Dart：监听回调与 Flutter `ChangeNotifier.addListener` 同形，无 Flutter 依赖。
class TtsPlayer {
  TtsPlayer(this._service, {int maxChunkChars = TtsText.defaultMaxChunkChars})
    : _maxChunkChars = maxChunkChars < 1 ? 1 : maxChunkChars;

  final TtsService _service;
  final int _maxChunkChars;
  final List<void Function()> _listeners = <void Function()>[];

  TtsPlaybackState _state = const TtsPlaybackState.idle();
  int _token = 0;
  bool _disposed = false;

  TtsPlaybackState get state => _state;

  bool get isSpeaking => _state.isSpeaking;

  bool isSpeakingItem(String itemId) => _state.isSpeakingItem(itemId);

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

  void _setState(TtsPlaybackState next) {
    if (_state == next) return;
    _state = next;
    _notify();
  }

  /// 开始朗读 [text]（整段回答的 Markdown 原文），用 [itemId] 标识来源。
  ///
  /// 正在读别的（或同一条）会先停掉再从头读；没有可朗读文字（如整条只有
  /// 代码块）时停止当前朗读并返回 `false`。平台出错时复位为空闲并抛错。
  Future<bool> speak({
    required String itemId,
    required String text,
    String? languageTag,
  }) async {
    if (_disposed) return false;
    _token++;
    final token = _token;
    final wasSpeaking = _state.isSpeaking;
    final prepared = TtsText.prepare(text);
    final chunks = TtsText.chunk(prepared, maxChars: _maxChunkChars);
    if (chunks.isEmpty) {
      _setState(const TtsPlaybackState.idle());
      await _safeStop();
      return false;
    }
    if (wasSpeaking) {
      // 先让平台停掉上一条（其 speak Future 随之完成；旧循环见 token 变化退出）。
      await _safeStop();
      if (token != _token || _disposed) return true;
    }
    _setState(
      TtsPlaybackState.speaking(
        itemId: itemId,
        chunkIndex: 0,
        chunkCount: chunks.length,
      ),
    );
    try {
      for (var i = 0; i < chunks.length; i++) {
        if (token != _token || _disposed) return true;
        if (_state.chunkIndex != i) {
          _setState(
            TtsPlaybackState.speaking(
              itemId: itemId,
              chunkIndex: i,
              chunkCount: chunks.length,
            ),
          );
        }
        await _service.speak(chunks[i], languageTag: languageTag);
      }
    } catch (_) {
      if (token == _token && !_disposed) {
        _setState(const TtsPlaybackState.idle());
      }
      rethrow;
    }
    if (token == _token && !_disposed) {
      _setState(const TtsPlaybackState.idle());
    }
    return true;
  }

  /// 点同一条已朗读的回答时切换：在播就停，没播就开始读。
  Future<bool> toggle({
    required String itemId,
    required String text,
    String? languageTag,
  }) async {
    if (isSpeakingItem(itemId)) {
      await stop();
      return true;
    }
    return speak(itemId: itemId, text: text, languageTag: languageTag);
  }

  /// 停止朗读（幂等）；状态立刻回到空闲，再通知平台停。
  Future<void> stop() async {
    _token++;
    _setState(const TtsPlaybackState.idle());
    await _safeStop();
  }

  Future<void> _safeStop() async {
    try {
      await _service.stop();
    } catch (_) {
      // 停止失败不拦 UI：状态已归空闲。
    }
  }

  /// 释放：停止平台朗读并清空监听。之后 [speak] 直接返回 false。
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _token++;
    _state = const TtsPlaybackState.idle();
    _listeners.clear();
    unawaited(_safeStop());
  }
}

/// 内存 / 假 TTS 服务：测试与降级用（不发声）。
///
/// 默认 [autoComplete] = true：[speak] 立刻完成（等价「秒读完」）。
/// 状态机测试里传 `autoComplete: false`，由测试调用 [finishCurrent] 让当前段
/// 播完；记录每次朗读的文本与语言标签供断言。
class MemoryTtsService implements TtsService {
  MemoryTtsService({this.autoComplete = true, this.unavailable = false});

  /// 为 true：每段立即播完；false：挂起直到 [finishCurrent] / [stop]。
  bool autoComplete;

  /// 为 true：[speak] 抛 [TtsUnavailableException]（模拟缺少原生通道）。
  bool unavailable;

  /// 已收到的朗读请求（顺序）。
  final List<({String text, String? languageTag})> spoken =
      <({String text, String? languageTag})>[];

  /// 被调用 [stop] 的次数。
  int stopCalls = 0;

  /// 正在挂起的那段。
  Completer<void>? _current;

  /// 已完成 / 被打断的段数。
  int completedCount = 0;

  bool get hasPending => _current != null && !_current!.isCompleted;

  @override
  Future<void> speak(String text, {String? languageTag}) {
    spoken.add((text: text, languageTag: languageTag));
    if (unavailable) {
      return Future<void>.error(const TtsUnavailableException());
    }
    if (autoComplete) {
      completedCount++;
      return Future<void>.value();
    }
    if (_current != null && !_current!.isCompleted) {
      // 平台语义：新一段会打断上一段。
      _current!.complete();
      completedCount++;
    }
    final completer = Completer<void>();
    _current = completer;
    return completer.future.then((_) {
      if (identical(_current, completer) && completer.isCompleted) {
        _current = null;
      }
    });
  }

  /// 让当前挂起的那段正常播完（状态机测试用）。
  void finishCurrent() {
    final current = _current;
    if (current == null || current.isCompleted) return;
    completedCount++;
    current.complete();
    _current = null;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    final current = _current;
    if (current != null && !current.isCompleted) {
      completedCount++;
      current.complete();
    }
    _current = null;
  }
}
