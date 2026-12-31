import 'dart:async';

import 'agent_event.dart';
import 'ai_output_cleaner.dart';
import 'local_model_platform.dart';
import 'local_model_provider.dart';
import 'local_model_spec.dart';
import 'local_model_state.dart';
import 'local_model_state_machine.dart';

/// 按 maxInputChars 截断输入（按 Unicode code points 计，避免切坏代理对）。
///
/// Trace 用 Swift `String.prefix(4000)` 按字素簇计；Dart 侧无内置字素簇库，
/// 这里按 code points 截断——对中文 / 英文等价，对 emoji 组合序列计数略有差异。
String truncateLocalInput(String input, int maxInputChars) {
  if (maxInputChars <= 0) return '';
  final runes = input.runes;
  if (runes.length <= maxInputChars) return input;
  return String.fromCharCodes(runes.take(maxInputChars));
}

/// 把 [LocalModelPlatform] 包成 [LocalModelProvider]（纯 Dart，零平台依赖）。
///
/// 职责：维护状态机（探测 / 下载 / 取消 / 删除 / 发热）、截断输入、施加超时、
/// 用 [AIOutputCleaner.clean] 清洗整轮结果（与云端 runtime 同口径）。
class PlatformLocalModelProvider implements LocalModelProvider {
  PlatformLocalModelProvider({required this.spec, required this.platform})
    : _machine = LocalModelStateMachine() {
    _eventsSub = platform.events.listen(_onPlatformEvent);
  }

  @override
  final LocalModelSpec spec;
  final LocalModelPlatform platform;
  final LocalModelStateMachine _machine;
  late final StreamSubscription<LocalPlatformEvent> _eventsSub;
  bool _disposed = false;

  @override
  LocalModelState get state => _machine.state;

  @override
  Stream<LocalModelState> get stateChanges => _machine.changes;

  @override
  Future<LocalDeviceSupport> checkSupport() async {
    final status = await platform.checkSupport(spec);
    _machine.apply(
      LocalSupportChecked(
        supported: status.support.supported,
        reason: status.support.reason,
        installed: status.installed,
        thermalThrottled: status.thermalThrottled,
      ),
    );
    return status.support;
  }

  @override
  Future<void> download() async {
    if (_disposed) return;
    if (_machine.state is LocalModelDeviceUnsupported ||
        _machine.state.isReady) {
      return;
    }
    _machine.apply(const LocalDownloadStarted());
    if (_machine.state is! LocalModelDownloading) return;
    try {
      await platform.download(spec);
    } catch (e) {
      _machine.apply(LocalDownloadFailed('$e'));
    }
  }

  @override
  Future<void> cancelDownload() async {
    if (_disposed) return;
    if (!_machine.state.isDownloading) return;
    try {
      await platform.cancelDownload(spec);
    } catch (_) {
      // 取消失败也要让状态回到未下载，否则用户被卡在下载中。
    }
    _machine.apply(const LocalDownloadCancelled());
  }

  @override
  Future<void> deleteModel() async {
    if (_disposed) return;
    try {
      await platform.deleteModel(spec);
    } catch (_) {
      // 删除失败保持原状，由上层重试 / 提示。
      return;
    }
    _machine.apply(const LocalDeleted());
  }

  @override
  Stream<AgentEvent> generate(LocalGenerationRequest request) async* {
    final gateError = _stateError();
    if (gateError != null) {
      yield AgentEventError(gateError);
      return;
    }
    final options = request.options;
    final effective = request.copyWith(
      input: truncateLocalInput(request.input, options.maxInputChars),
    );
    final buffer = StringBuffer();
    final source = platform
        .generate(effective)
        .timeout(
          options.timeout,
          onTimeout: (sink) {
            sink.add(
              AgentEventError('本地推理超时（${options.timeout.inMilliseconds}ms）'),
            );
            sink.close();
          },
        );
    await for (final event in source) {
      if (event is AgentEventText) {
        buffer.write(event.text);
        yield event;
      } else if (event is AgentEventResult) {
        final full = event.text.isEmpty ? buffer.toString() : event.text;
        yield AgentEventResult(AIOutputCleaner.clean(full));
      } else {
        yield event;
      }
    }
  }

  String? _stateError() {
    return switch (_machine.state) {
      LocalModelReady() => null,
      LocalModelDeviceUnsupported(:final reason) => '本地模型不可用：设备不支持（$reason）',
      LocalModelNotDownloaded() => '本地模型尚未下载',
      LocalModelDownloading() => '本地模型下载中，请稍候',
      LocalModelThermalThrottled() => '设备发热，暂停本地推理',
      LocalModelError(:final message) => '本地模型不可用：$message',
    };
  }

  void _onPlatformEvent(LocalPlatformEvent event) {
    if (_disposed) return;
    switch (event) {
      case LocalPlatformDownloadProgress(:final progress):
        _machine.apply(LocalDownloadProgressed(progress));
      case LocalPlatformDownloadCompleted():
        _machine.apply(const LocalDownloadFinished());
      case LocalPlatformDownloadCancelled():
        _machine.apply(const LocalDownloadCancelled());
      case LocalPlatformDownloadFailed(:final message):
        _machine.apply(LocalDownloadFailed(message));
      case LocalPlatformModelDeleted():
        _machine.apply(const LocalDeleted());
      case LocalPlatformThermalChanged(:final throttled):
        _machine.apply(LocalThermalUpdated(throttled));
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(_eventsSub.cancel());
    unawaited(_machine.dispose());
  }
}
