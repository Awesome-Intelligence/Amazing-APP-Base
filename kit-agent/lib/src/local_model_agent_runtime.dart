import 'dart:async';

import 'agent_event.dart';
import 'agent_history.dart';
import 'agent_runtime.dart';
import 'ai_availability.dart';
import 'ai_controllers.dart';
import 'local_generation_options.dart';
import 'local_model_provider.dart';
import 'skill_definition.dart';
import 'tool_approval.dart';

/// 「仅本地」运行时：把 [LocalModelProvider] 适配成现有 [AgentRuntime]。
///
/// 与 `AgentMode.local`（端上直连云端 API）无关；下游原本 `session.send` 的事件
/// 契约不变（[AgentEventText] 增量 → [AgentEventResult] / [AgentEventError]）。
///
/// 门控复用现有底座，不绕过：
/// - 传 [availability] 时，发送前检查 `controller.current.isAvailable`；
/// - 传 [ensureConsent] 时，发送前征求同意（已同意直接放行，UI 可接同意弹窗）；
/// - [availabilityMessage] 把原因映射成下游本地化文案（如
///   `KitStrings.aiUnavailableMessage`），不传时回退原因枚举名。
class LocalModelAgentRuntime implements AgentRuntime {
  LocalModelAgentRuntime({
    required this.provider,
    this.options = const LocalGenerationOptions(),
    this.availability,
    this.ensureConsent,
    this.availabilityMessage,
  });

  final LocalModelProvider provider;

  /// 运行级默认场景参数；`SkillDefinition.localOptions` 可单 skill 覆盖。
  final LocalGenerationOptions options;

  final AiAvailabilityController? availability;
  final Future<bool> Function()? ensureConsent;
  final String Function(AiAvailabilityReason reason)? availabilityMessage;

  @override
  AgentSession session(SkillDefinition skill, {ToolApprover? approver}) =>
      _LocalModelAgentSession(runtime: this, skill: skill);

  String _availabilityMessage(AiAvailabilityReason reason) =>
      availabilityMessage?.call(reason) ?? 'AI 不可用：${reason.name}';
}

class _LocalModelAgentSession implements AgentSession {
  _LocalModelAgentSession({required this.runtime, required this.skill});

  final LocalModelAgentRuntime runtime;
  final SkillDefinition skill;
  List<AgentTurn> _history = const [];
  bool _disposed = false;

  @override
  Stream<AgentEvent> send(String input, {List<AgentTurn>? history}) async* {
    if (_disposed) return;
    final prior = normalizeAgentHistory(history ?? _history);

    final ensureConsent = runtime.ensureConsent;
    if (ensureConsent != null) {
      final agreed = await ensureConsent();
      if (!agreed) {
        yield const AgentEventError('未同意 AI 使用条款，本地推理未执行');
        return;
      }
    }
    final availability = runtime.availability;
    if (availability != null && !availability.current.isAvailable) {
      yield AgentEventError(
        runtime._availabilityMessage(availability.current.reason),
      );
      return;
    }

    final options = skill.localOptions ?? runtime.options;
    final invalid = options.validationErrors();
    if (invalid.isNotEmpty) {
      yield AgentEventError('本地推理参数非法：${invalid.join('；')}');
      return;
    }

    final buffer = StringBuffer();
    String? resultText;
    var failed = false;
    final request = LocalGenerationRequest(
      input: input,
      systemPrompt: skill.systemPrompt,
      options: options,
      history: prior,
    );
    await for (final event in runtime.provider.generate(request)) {
      if (_disposed) return;
      if (event is AgentEventText) {
        buffer.write(event.text);
        yield event;
      } else if (event is AgentEventResult) {
        resultText = event.text;
        yield event;
      } else {
        if (event is AgentEventError) failed = true;
        yield event;
      }
    }
    if (!failed) {
      final assistant = resultText ?? buffer.toString();
      _history = [
        ...prior,
        AgentTurn.user(input),
        AgentTurn.assistant(assistant),
      ];
    }
  }

  @override
  void dispose() {
    _disposed = true;
  }
}
