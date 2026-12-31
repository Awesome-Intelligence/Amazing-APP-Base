import 'dart:async';

import 'agent_event.dart';
import 'local_model_platform.dart';
import 'local_model_provider.dart';
import 'local_model_spec.dart';

/// 演示 / 测试用示例规格 —— 数值是示例，不是可下载的真实模型。
const LocalModelSpec fakeLocalModelSpec = LocalModelSpec(
  id: 'demo-local-1.7b-4bit',
  displayName: 'Demo Local 1.7B · 4-bit',
  version: 'sample-2026-12',
  quantization: '4bit',
  sizeBytes: 984 * 1024 * 1024,
  sha256: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
  downloadUrl: 'https://example.com/models/demo-local-1.7b-4bit',
  estimatedRuntimeMemoryBytes: 1200 * 1024 * 1024,
  minimumPhysicalMemoryBytes: 4500000000,
  minimumOsVersion: 'iOS 17.0',
  licenseName: 'Apache-2.0',
);

/// 假本地模型回复脚本（与 `FakeReply` 同形，但走 [LocalModelPlatform]）。
sealed class FakeLocalReply {
  const FakeLocalReply();

  /// 正常流式文本；[delay] 用于模拟慢响应 / 超时。
  const factory FakeLocalReply.text(
    String text, {
    int chunkSize,
    Duration delay,
  }) = _FakeLocalTextReply;

  /// 失败：可先吐 [partialText] 再报错（验证「首字前 / 首字后失败」分支）。
  const factory FakeLocalReply.failure(
    String message, {
    String partialText,
    Duration delay,
  }) = _FakeLocalFailureReply;

  /// 静默一段时间（用于触发 Dart 侧超时），之后返回 [text]。
  const factory FakeLocalReply.hang({Duration delay, String text}) =
      _FakeLocalHangReply;
}

final class _FakeLocalTextReply extends FakeLocalReply {
  const _FakeLocalTextReply(
    this.text, {
    this.chunkSize = 6,
    this.delay = Duration.zero,
  });

  final String text;
  final int chunkSize;
  final Duration delay;
}

final class _FakeLocalFailureReply extends FakeLocalReply {
  const _FakeLocalFailureReply(
    this.message, {
    this.partialText = '',
    this.delay = Duration.zero,
  });

  final String message;
  final String partialText;
  final Duration delay;
}

final class _FakeLocalHangReply extends FakeLocalReply {
  const _FakeLocalHangReply({
    this.delay = const Duration(milliseconds: 300),
    this.text = '',
  });

  final Duration delay;
  final String text;
}

/// 假本地模型平台：不联网、不下载、不推理，按脚本驱动全部状态与流式事件。
///
/// 三种用法：
/// - 单测：自动下载（`autoDownload: true`）或手动驱动（`emitProgress` /
///   `completeDownload` / `failDownload`），以及脚本化回复；
/// - demo：`autoDownload: false`，由设置页手动触发状态迁移演示；
/// - 超时 / 失败 / 发热 / 设备不支持：用 `FakeLocalReply` 与 `set*` 方法控制。
class FakeLocalModelPlatform implements LocalModelPlatform {
  FakeLocalModelPlatform({
    this.spec = fakeLocalModelSpec,
    bool deviceSupported = true,
    String unsupportedReason = 'lowMemory',
    bool installed = false,
    bool thermalThrottled = false,
    bool autoDownload = true,
    List<double> downloadSteps = const [0.25, 0.5, 0.75, 1.0],
    Duration downloadStepDelay = Duration.zero,
    List<FakeLocalReply>? replies,
    this.chunkDelay = Duration.zero,
    this.responseDelay = Duration.zero,
  }) : _deviceSupported = deviceSupported,
       _unsupportedReason = unsupportedReason,
       _installed = installed,
       _thermalThrottled = thermalThrottled,
       _autoDownload = autoDownload,
       _downloadSteps = List.unmodifiable(downloadSteps),
       _downloadStepDelay = downloadStepDelay,
       _replies = List.of(replies ?? const <FakeLocalReply>[]);

  static const String defaultReplyText = '（演示模式）这是一条本地假模型的回复，没有调用真实模型。';

  final LocalModelSpec spec;
  final Duration chunkDelay;
  final Duration responseDelay;

  final StreamController<LocalPlatformEvent> _events =
      StreamController<LocalPlatformEvent>.broadcast();
  final List<LocalGenerationRequest> _requests = [];
  final List<FakeLocalReply> _replies;
  final List<double> _downloadSteps;
  final Duration _downloadStepDelay;

  bool _deviceSupported;
  String _unsupportedReason;
  bool _installed;
  bool _thermalThrottled;
  bool _autoDownload;
  bool _downloading = false;
  int _downloadRunId = 0;
  int _replyIndex = 0;
  bool _disposed = false;

  /// 收到的所有推理请求（用于断言输入截断 / 输出上限透传）。
  List<LocalGenerationRequest> get requests => List.unmodifiable(_requests);

  bool get isInstalled => _installed;
  bool get isThermalThrottled => _thermalThrottled;
  bool get isDeviceSupported => _deviceSupported;

  @override
  Future<LocalPlatformStatus> checkSupport(LocalModelSpec spec) async =>
      LocalPlatformStatus(
        support: _deviceSupported
            ? const LocalDeviceSupport.supported()
            : LocalDeviceSupport.unsupported(_unsupportedReason),
        installed: _installed,
        thermalThrottled: _thermalThrottled,
      );

  @override
  Stream<LocalPlatformEvent> get events => _events.stream;

  @override
  Future<void> download(LocalModelSpec spec) async {
    if (_disposed || !_deviceSupported) return;
    _downloading = true;
    final run = ++_downloadRunId;
    if (!_autoDownload) return;
    for (final step in _downloadSteps) {
      if (run != _downloadRunId) return;
      if (_downloadStepDelay > Duration.zero) {
        await Future<void>.delayed(_downloadStepDelay);
      }
      if (run != _downloadRunId || _disposed) return;
      _emit(LocalPlatformDownloadProgress(step.clamp(0.0, 1.0).toDouble()));
    }
    if (run != _downloadRunId || _disposed) return;
    _downloading = false;
    _installed = true;
    _emit(const LocalPlatformDownloadCompleted());
  }

  @override
  Future<void> cancelDownload(LocalModelSpec spec) async {
    if (_disposed) return;
    _downloadRunId++;
    _downloading = false;
    _emit(const LocalPlatformDownloadCancelled());
  }

  @override
  Future<void> deleteModel(LocalModelSpec spec) async {
    if (_disposed) return;
    _downloadRunId++;
    _downloading = false;
    _installed = false;
    _emit(const LocalPlatformModelDeleted());
  }

  @override
  Stream<AgentEvent> generate(LocalGenerationRequest request) async* {
    _requests.add(request);
    if (_thermalThrottled) {
      yield const AgentEventError('设备发热，暂停本地推理');
      return;
    }
    if (!_installed) {
      yield const AgentEventError('本地模型尚未下载');
      return;
    }
    final reply = _replies.isEmpty
        ? const FakeLocalReply.text(defaultReplyText)
        : _replies[_replyIndex.clamp(0, _replies.length - 1)];
    _replyIndex++;
    switch (reply) {
      case _FakeLocalTextReply(:final text, :final chunkSize, :final delay):
        await _wait(delay + responseDelay);
        yield* _emitChunks(text, chunkSize);
        yield AgentEventResult(text);
      case _FakeLocalFailureReply(
        :final message,
        :final partialText,
        :final delay,
      ):
        await _wait(delay + responseDelay);
        yield* _emitChunks(partialText, 6);
        yield AgentEventError(message);
      case _FakeLocalHangReply(:final delay, :final text):
        await _wait(delay);
        if (text.isNotEmpty) {
          yield* _emitChunks(text, 6);
          yield AgentEventResult(text);
        } else {
          yield const AgentEventResult('');
        }
    }
  }

  Future<void> _wait(Duration duration) async {
    if (duration > Duration.zero) await Future<void>.delayed(duration);
  }

  Stream<AgentEvent> _emitChunks(String text, int chunkSize) async* {
    if (text.isEmpty) return;
    final size = chunkSize < 1 ? 1 : chunkSize;
    final runes = text.runes.toList();
    var index = 0;
    while (index < runes.length) {
      final end = (index + size).clamp(0, runes.length);
      final chunk = String.fromCharCodes(runes.sublist(index, end));
      index = end;
      if (chunkDelay > Duration.zero) await Future<void>.delayed(chunkDelay);
      yield AgentEventText(chunk);
    }
  }

  // ── 手动驱动（demo / 单测）──────────────────────────────────────

  /// 手动推进下载进度（`autoDownload: false` 时用）。
  void emitProgress(double progress) {
    _emit(LocalPlatformDownloadProgress(progress.clamp(0.0, 1.0).toDouble()));
  }

  /// 手动置为下载完成（需先处于下载中，状态机才迁移到 ready）。
  void completeDownload() {
    _downloading = false;
    _installed = true;
    _emit(const LocalPlatformDownloadCompleted());
  }

  /// 手动置为下载失败。
  void failDownload(String message) {
    _downloading = false;
    _emit(LocalPlatformDownloadFailed(message));
  }

  /// 设置发热状态并推事件。
  void setThermalThrottled(bool throttled) {
    if (_thermalThrottled == throttled) return;
    _thermalThrottled = throttled;
    _emit(LocalPlatformThermalChanged(throttled));
  }

  /// 设置设备支持状态（改完由调用方触发 `provider.checkSupport()` 重探测）。
  void setDeviceSupported(bool supported, {String? reason}) {
    _deviceSupported = supported;
    if (reason != null) _unsupportedReason = reason;
  }

  /// 直接设置文件是否已安装（改完由调用方触发 `provider.checkSupport()`）。
  void setInstalled(bool installed) {
    _installed = installed;
  }

  void setAutoDownload(bool value) => _autoDownload = value;

  bool get isDownloading => _downloading;

  /// 追加回复脚本（追加到队尾）。
  void queueReply(FakeLocalReply reply) => _replies.add(reply);

  /// 清空并替换回复脚本。
  void setReplies(List<FakeLocalReply> replies) {
    _replies
      ..clear()
      ..addAll(replies);
    _replyIndex = 0;
  }

  void _emit(LocalPlatformEvent event) {
    if (!_events.isClosed) _events.add(event);
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _downloadRunId++;
    unawaited(_events.close());
  }
}
