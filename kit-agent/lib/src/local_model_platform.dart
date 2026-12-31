import 'agent_event.dart';
import 'local_generation_options.dart';
import 'local_model_provider.dart';
import 'local_model_spec.dart';

/// 平台桥返回的探测快照：设备支持 + 文件是否已就绪 + 当前是否发热。
class LocalPlatformStatus {
  const LocalPlatformStatus({
    required this.support,
    this.installed = false,
    this.thermalThrottled = false,
  });

  final LocalDeviceSupport support;

  /// 本地模型文件是否完整（已下载、已校验）。
  final bool installed;

  /// 设备热状态是否处于 serious / critical。
  final bool thermalThrottled;

  @override
  bool operator ==(Object other) =>
      other is LocalPlatformStatus &&
      other.support == support &&
      other.installed == installed &&
      other.thermalThrottled == thermalThrottled;

  @override
  int get hashCode => Object.hash(support, installed, thermalThrottled);
}

/// 平台桥 → Dart 层的事件（下载进度 / 完成 / 取消 / 失败 / 删除 / 发热）。
sealed class LocalPlatformEvent {
  const LocalPlatformEvent();
}

final class LocalPlatformDownloadProgress extends LocalPlatformEvent {
  const LocalPlatformDownloadProgress(this.progress);

  final double progress;
}

final class LocalPlatformDownloadCompleted extends LocalPlatformEvent {
  const LocalPlatformDownloadCompleted();
}

final class LocalPlatformDownloadCancelled extends LocalPlatformEvent {
  const LocalPlatformDownloadCancelled();
}

final class LocalPlatformDownloadFailed extends LocalPlatformEvent {
  const LocalPlatformDownloadFailed(this.message);

  final String message;
}

final class LocalPlatformModelDeleted extends LocalPlatformEvent {
  const LocalPlatformModelDeleted();
}

/// 设备发热状态变化（true = serious / critical，暂停推理；false = 恢复）。
final class LocalPlatformThermalChanged extends LocalPlatformEvent {
  const LocalPlatformThermalChanged(this.throttled);

  final bool throttled;
}

/// 平台桥抽象 —— 原生端（检查点 2：iOS MLX）与假实现（测试 / demo）都实现它。
///
/// 平台通道契约（检查点 2 按同一份实现）见 `docs/LOCAL_AI.md`：
/// 通道名 `kit/local_model`，方法 `checkSupport` / `download` / `cancelDownload` /
/// `deleteModel` / `generate`，回调事件流对应 [LocalPlatformEvent] 与
/// `AgentEventText` / `AgentEventResult` / `AgentEventError`。
abstract class LocalModelPlatform {
  /// 探测设备支持、模型文件是否齐全、是否发热。
  Future<LocalPlatformStatus> checkSupport(LocalModelSpec spec);

  /// 平台事件流（广播；下载进度、完成、取消、失败、删除、发热）。
  Stream<LocalPlatformEvent> get events;

  /// 开始下载并校验；进度 / 结果经 [events] 回报。
  Future<void> download(LocalModelSpec spec);

  /// 取消当前下载。
  Future<void> cancelDownload(LocalModelSpec spec);

  /// 删除本地模型文件。
  Future<void> deleteModel(LocalModelSpec spec);

  /// 执行一轮本地推理，事件对齐 [AgentEvent]。
  Stream<AgentEvent> generate(LocalGenerationRequest request);

  /// 释放资源。
  void dispose();
}

/// 默认平台：未接入原生桥（非 iOS / 检查点 2 之前）时使用。
///
/// 不崩溃：`checkSupport` 返回 `noBridge`，下载 / 删除是无害的空操作，
/// `generate` 返回一条 `AgentEventError`。
class UnsupportedLocalModelPlatform implements LocalModelPlatform {
  const UnsupportedLocalModelPlatform();

  static const String reasonCode = 'noBridge';

  @override
  Future<LocalPlatformStatus> checkSupport(LocalModelSpec spec) async =>
      const LocalPlatformStatus(
        support: LocalDeviceSupport.unsupported(reasonCode),
      );

  @override
  Stream<LocalPlatformEvent> get events =>
      const Stream<LocalPlatformEvent>.empty();

  @override
  Future<void> download(LocalModelSpec spec) async {}

  @override
  Future<void> cancelDownload(LocalModelSpec spec) async {}

  @override
  Future<void> deleteModel(LocalModelSpec spec) async {}

  @override
  Stream<AgentEvent> generate(LocalGenerationRequest request) async* {
    yield const AgentEventError('本地模型不可用：未接入原生平台（noBridge）');
  }

  @override
  void dispose() {}
}

/// 把请求里的场景参数原样带到错误信息里用的辅助说明（平台实现可复用）。
String describeLocalGenerationOptions(LocalGenerationOptions options) =>
    'maxOutputTokens=${options.maxOutputTokens}, '
    'timeoutMs=${options.timeout.inMilliseconds}, '
    'maxInputChars=${options.maxInputChars}';
