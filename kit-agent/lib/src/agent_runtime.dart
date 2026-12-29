import 'agent_event.dart';
import 'agent_history.dart';
import 'model_provider.dart';
import 'skill_definition.dart';
import 'tool_approval.dart';
import 'engine/dart_agent_runtime.dart';
import 'engine/gateway_agent_runtime.dart';

/// agent 运行时的两种部署形态。
enum AgentMode {
  /// 本机 loop：dart_agent_core 跑在端上，模型走云端 API，工具默认跑在用户设备上。
  local,

  /// 后端 loop：调 `backend/` 网关，UI 不用改。
  gateway,
}

/// 契约：创建会话并收发事件流。
abstract class AgentRuntime {
  /// 为某个 skill 建一个会话。[approver] 是危险工具的执行前闸门（可空）。
  AgentSession session(SkillDefinition skill, {ToolApprover? approver});
}

/// 一次会话：发送用户输入，得到 [AgentEvent] 流。
abstract class AgentSession {
  /// 发送一句话，返回事件流（文本增量 / 工具调用 / 结果 / 错误）。
  ///
  /// [history]：本轮之前的对话历史（旧 → 新，不含 [input]）。不传时由会话
  /// 自行累积此前完成的轮次（同一 session 内的多轮追问自动带上上下文）；
  /// 传入时以传入的为准 —— 用于 app 重启后从持久化恢复历史，或显式裁剪上下文。
  Stream<AgentEvent> send(String input, {List<AgentTurn>? history});

  /// 释放资源。
  void dispose();
}

/// 工厂：按形态创建运行时。
///
/// - [apiKey]：云端模型 key（local 模式用；gateway 模式不需要，用 [gatewayToken]）。
///   Bedrock 可传空串，改用 [accessKeyId] / [secretAccessKey]。
/// - [baseUrl]：local 模式是模型端点（可指向自建代理）；gateway 模式指向 backend 网关。
/// - [provider]：模型协议栈；默认 Anthropic，也支持 OpenAI / Gemini / Bedrock 等。
/// - [gatewayToken]：gateway 模式的鉴权 token。
AgentRuntime createAgentRuntime(
  AgentMode mode, {
  required String apiKey,
  String? baseUrl,
  String? gatewayToken,
  ModelProvider provider = ModelProvider.anthropic,
  String? region,
  String? accessKeyId,
  String? secretAccessKey,
  String? sessionToken,
}) {
  return switch (mode) {
    AgentMode.local => DartAgentRuntime(
        apiKey: apiKey,
        baseUrl: baseUrl,
        provider: provider,
        region: region,
        accessKeyId: accessKeyId,
        secretAccessKey: secretAccessKey,
        sessionToken: sessionToken,
      ),
    AgentMode.gateway => GatewayAgentRuntime(
        baseUrl: baseUrl ?? 'http://localhost:8787',
        gatewayToken: gatewayToken ?? '',
      ),
  };
}
