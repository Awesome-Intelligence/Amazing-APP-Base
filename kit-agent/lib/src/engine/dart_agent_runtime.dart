import 'dart:async';
import 'dart:convert';

import 'package:dart_agent_core/dart_agent_core.dart' as dac;
import '../agent_event.dart';
import '../agent_history.dart';
import '../agent_runtime.dart';
import '../model_provider.dart';
import '../skill_definition.dart';
import '../skill_tool.dart';
import '../tool_approval.dart';
import 'model_client_factory.dart';

/// 把工具调用参数（JSON 字符串）解码成 Map；失败/空返回空 Map。
Map<String, Object?> _decodeArgs(String arguments) {
  if (arguments.trim().isEmpty) return {};
  try {
    final decoded = jsonDecode(arguments);
    return decoded is Map ? Map<String, Object?>.from(decoded) : {};
  } catch (_) {
    return {};
  }
}

/// 本机 agent 运行时：用 dart_agent_core 在端上跑 loop。
///
/// 框架耦合集中在此文件。已对照 dart_agent_core 2.1.9 源码对齐：
/// - [dac.StatefulAgent] 构造（name/systemPrompts/client/modelConfig/state/tools/hooks/maxTurns）
/// - 工具执行前审批用 [dac.AgentHook.beforeToolCall] 返回 [dac.ToolCallHookResult]
/// - [dac.StatefulAgent.runStream] 返回 [dac.StreamingEvent]，按 [dac.StreamingEventType] 区分
/// - [dac.Tool] 用 object 模式，executable 收 Map 并返回 String（框架包成文本结果）
class DartAgentRuntime implements AgentRuntime {
  final String apiKey;
  final String? baseUrl;

  /// 用哪家协议栈：Anthropic / OpenAI / Gemini / Bedrock / OpenAI 兼容端点。
  final ModelProvider provider;

  /// Bedrock 专用凭据（其余 provider 忽略）。
  final String? region;
  final String? accessKeyId;
  final String? secretAccessKey;
  final String? sessionToken;

  /// 测试注入点：非空时直接用它当 LLM client，跳过真实客户端。
  /// 生产路径传 null，由 [createModelClient] 按 provider 建真实客户端。
  final dac.LLMClient? client;

  DartAgentRuntime({
    required this.apiKey,
    this.baseUrl,
    this.provider = ModelProvider.anthropic,
    this.region,
    this.accessKeyId,
    this.secretAccessKey,
    this.sessionToken,
    this.client,
  });

  @override
  AgentSession session(SkillDefinition skill, {ToolApprover? approver}) {
    final p = skill.provider ?? provider;
    final c = client ??
        createModelClient(
          provider: p,
          apiKey: apiKey,
          baseUrl: baseUrl,
          region: region,
          accessKeyId: accessKeyId,
          secretAccessKey: secretAccessKey,
          sessionToken: sessionToken,
        );
    return _DartAgentSession(
      skill: skill,
      client: c,
      approver: approver,
      provider: p,
    );
  }
}

class _DartAgentSession implements AgentSession {
  final SkillDefinition skill;
  final dac.LLMClient client;
  final ToolApprover? approver;
  final ModelProvider provider;

  /// 本会话已完成的轮次（供下一轮自动带上上下文）。
  List<AgentTurn> _history = const [];

  _DartAgentSession({
    required this.skill,
    required this.client,
    required this.provider,
    this.approver,
  });

  @override
  Stream<AgentEvent> send(String input, {List<AgentTurn>? history}) async* {
    final tools = skill.tools.map(_toDacTool).toList();
    final hook = _ApprovalHook(approver, skill.tools);
    final modelId = resolveModelId(provider, skill.model);
    final prior = normalizeAgentHistory(history ?? _history);
    final messages = <dac.LLMMessage>[
      for (final turn in prior)
        if (turn.role == AgentTurnRole.user)
          dac.UserMessage.text(turn.text)
        else
          dac.ModelMessage(model: modelId, textOutput: turn.text),
      dac.UserMessage.text(input),
    ];

    final agent = dac.StatefulAgent(
      name: skill.id,
      systemPrompts: [skill.systemPrompt],
      client: client,
      modelConfig: dac.ModelConfig(model: modelId),
      state: dac.AgentState.empty(),
      tools: tools,
      hooks: [hook],
      maxTurns: skill.maxTurns,
      withGeneralPrinciples: false,
    );

    String? completedReply;
    await for (final ev in agent.runStream(messages)) {
      for (final mapped in _mapEvent(ev)) {
        if (mapped is AgentEventResult) completedReply = mapped.text;
        yield mapped;
      }
    }
    // 只有成功出结果才把这一轮记进上下文；出错/中断不污染下一轮。
    if (completedReply != null) {
      _history = [
        ...prior,
        AgentTurn.user(input),
        AgentTurn.assistant(completedReply),
      ];
    }
  }

  dac.Tool _toDacTool(SkillTool t) {
    return dac.Tool(
      name: t.name,
      description: t.description,
      // Tool.parameters 类型 Map<String, dynamic>；SkillTool.jsonSchema 是
      // Map<String, Object?>，这里 cast 一下。
      parameters: t.jsonSchema.cast<String, dynamic>(),
      parameterMode: dac.ToolParameterMode.object,
      executable: (Map<String, dynamic> args) async {
        final out = await t.execute(args);
        // 框架对 String 返回值用 TextPart(toString()) 包成工具结果文本。
        return out.text;
      },
    );
  }

  List<AgentEvent> _mapEvent(dac.StreamingEvent ev) {
    switch (ev.eventType) {
      case dac.StreamingEventType.modelChunkMessage:
        final m = ev.data as dac.ModelMessage;
        return [AgentEventText(m.textOutput ?? '')];
      case dac.StreamingEventType.functionCallRequest:
        // 注意：StatefulAgent 在此事件的 data 里塞的是 List<FunctionCall>，
        // 不是单个 FunctionCall（和 fullModelMessage 不同）。
        final calls = (ev.data as List<dac.FunctionCall>);
        return calls
            .map((c) => AgentEventToolUse(c.name, _decodeArgs(c.arguments)))
            .toList();
      case dac.StreamingEventType.functionCallResult:
        // 注意：data 是 FunctionExecutionResultMessage（含 results 列表），
        // 不是单个 FunctionExecutionResult。
        final msg = ev.data as dac.FunctionExecutionResultMessage;
        return msg.results.map((r) {
          final text = r.content
              .whereType<dac.TextPart>()
              .map((c) => c.text)
              .join('\n');
          return r.isError
              ? AgentEventToolFailed(r.name, text)
              : AgentEventToolDone(r.name, text);
        }).toList();
      case dac.StreamingEventType.fullModelMessage:
        final m = ev.data as dac.ModelMessage;
        return [AgentEventResult(m.textOutput ?? '')];
      case dac.StreamingEventType.beforeCallModel:
      case dac.StreamingEventType.modelRetrying:
        return const [];
    }
  }

  @override
  void dispose() {
    // StatefulAgent 无需显式释放。
  }
}

/// 把 [ToolApprover] 接到 dart_agent_core 的工具执行前拦截点。
///
/// [dac.AgentHook.beforeToolCall] 在工具真正执行前被调用：返回 `proceed()` 放行，
/// 返回 `deny(reason:)` 则不执行，且理由会作为**错误工具结果**回给模型（让它改道）——这正
/// 是"执行前拦截"闸门的语义，而不是 UI 上弹个提示就放行。
class _ApprovalHook extends dac.AgentHook {
  final ToolApprover? approver;
  final List<SkillTool> tools;
  final Set<String> _allowAlways = {};

  _ApprovalHook(this.approver, this.tools);

  SkillTool? _tool(String name) =>
      tools.where((t) => t.name == name).firstOrNull;

  @override
  FutureOr<dac.ToolCallHookResult> beforeToolCall(
    dac.ToolCallHookContext context,
  ) {
    final toolName = context.call.name;
    final tool = _tool(toolName);
    if (approver == null || tool == null || !tool.requiresApproval) {
      return const dac.ToolCallHookResult.proceed();
    }
    if (_allowAlways.contains(toolName)) {
      return const dac.ToolCallHookResult.proceed();
    }

    final args = _decodeArgs(context.call.arguments);
    // approve 是 async；返回 Future 即可（beforeToolCall 允许 FutureOr）。
    return (() async {
      final decision = await approver!.approve(toolName, args);
      return switch (decision) {
        Allow() => const dac.ToolCallHookResult.proceed(),
        AllowAlways() => () {
          _allowAlways.add(toolName);
          return const dac.ToolCallHookResult.proceed();
        }(),
        Deny(:final reason) => dac.ToolCallHookResult.deny(reason: reason),
      };
    })();
  }
}
