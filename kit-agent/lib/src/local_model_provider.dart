import 'agent_event.dart';
import 'agent_history.dart';
import 'local_generation_options.dart';
import 'local_model_spec.dart';
import 'local_model_state.dart';

/// 一次本地推理请求。
class LocalGenerationRequest {
  const LocalGenerationRequest({
    required this.input,
    this.systemPrompt,
    this.options = const LocalGenerationOptions(),
    this.history = const [],
  });

  /// 本轮用户输入（可能已被 maxInputChars 截断）。
  final String input;

  /// skill 的系统提示词（可空）。
  final String? systemPrompt;

  /// 本轮生效的场景参数。
  final LocalGenerationOptions options;

  /// 之前轮次的历史（旧 → 新，不含 [input]）。
  final List<AgentTurn> history;

  LocalGenerationRequest copyWith({
    String? input,
    String? systemPrompt,
    LocalGenerationOptions? options,
    List<AgentTurn>? history,
  }) => LocalGenerationRequest(
    input: input ?? this.input,
    systemPrompt: systemPrompt ?? this.systemPrompt,
    options: options ?? this.options,
    history: history ?? this.history,
  );
}

/// 设备 / 平台支持检查结果。
class LocalDeviceSupport {
  const LocalDeviceSupport.supported() : supported = true, reason = null;

  const LocalDeviceSupport.unsupported(String reason)
    : supported = false,
      reason = reason;

  final bool supported;

  /// 不支持原因码（如 `noBridge`、`lowMemory`、`osVersion`）。
  final String? reason;

  @override
  bool operator ==(Object other) =>
      other is LocalDeviceSupport &&
      other.supported == supported &&
      other.reason == reason;

  @override
  int get hashCode => Object.hash(supported, reason);

  @override
  String toString() => supported
      ? 'LocalDeviceSupport.supported()'
      : 'LocalDeviceSupport.unsupported($reason)';
}

/// 本地模型提供方 —— 纯 Dart 抽象，不依赖 Flutter / 平台通道。
///
/// 下游面向这个接口（或由它包出的 `LocalModelAgentRuntime` /
/// `LocalFirstAgentRuntime`）写 UI 和业务；原生实现藏在 [LocalModelPlatform]
/// 后面（检查点 2 的 iOS Swift 实现），测试与 demo 用 `FakeLocalModelPlatform`。
abstract class LocalModelProvider {
  /// 当前模型规格。
  LocalModelSpec get spec;

  /// 当前状态快照（同步读）。
  LocalModelState get state;

  /// 状态变更流（广播；订阅时不会重放当前值，先读 [state]）。
  Stream<LocalModelState> get stateChanges;

  /// 重新探测设备支持 / 本地文件 / 发热，并更新 [state]。
  Future<LocalDeviceSupport> checkSupport();

  /// 开始下载（仅设备支持时有效）。
  Future<void> download();

  /// 取消下载（回到未下载态）。
  Future<void> cancelDownload();

  /// 删除本地模型文件（回到未下载态）。
  Future<void> deleteModel();

  /// 执行一轮本地推理，事件对齐 [AgentEvent]：
  /// `AgentEventText` 增量 → `AgentEventResult` 整轮完成 / `AgentEventError` 失败。
  Stream<AgentEvent> generate(LocalGenerationRequest request);

  /// 释放订阅与资源。
  void dispose();
}
