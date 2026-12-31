import 'dart:async';

import 'agent_event.dart';
import 'agent_history.dart';
import 'agent_runtime.dart';
import 'ai_availability.dart';
import 'ai_controllers.dart';
import 'local_generation_options.dart';
import 'local_model_agent_runtime.dart';
import 'local_model_provider.dart';
import 'local_routing_policy.dart';
import 'skill_definition.dart';
import 'tool_approval.dart';

/// 路由运行时：持有本地 provider + 既有云端 / 网关 [AgentRuntime]，按
/// [policy] 分流（下游只换一行构造）。
///
/// 回退规则（与 docs/LOCAL_AI.md 的表格一致）：
/// - `cloudOnly`：完全走 [cloud]，行为与现有 runtime 一致（默认保守值）。
/// - `localOnly`：只走本地；本地不可用 / 失败 → [AgentEventError] 说明原因，
///   **绝不静默走云端**。
/// - `localPreferred`：本地就绪 → 走本地；本地未就绪 / 设备不支持 / 发热 /
///   门控未过 → 走 [cloud]；本地在**尚未输出任何文本前**失败 → 回退 [cloud]；
///   已输出部分文本后失败 → 报错，不拼接两段回答。
class LocalFirstAgentRuntime implements AgentRuntime {
  LocalFirstAgentRuntime({
    required this.local,
    required this.cloud,
    this.policy = LocalRoutingPolicy.cloudOnly,
    LocalGenerationOptions localOptions = const LocalGenerationOptions(),
    this.availability,
    this.ensureConsent,
    this.availabilityMessage,
  }) : _localRuntime = LocalModelAgentRuntime(
         provider: local,
         options: localOptions,
         availability: availability,
         ensureConsent: ensureConsent,
         availabilityMessage: availabilityMessage,
       );

  final LocalModelProvider local;

  /// 既有云端 / 网关运行时（`DartAgentRuntime` / `GatewayAgentRuntime` / `FakeAgentRuntime`）。
  final AgentRuntime cloud;

  /// 当前策略（可变：设置页 / demo 切换后下一次 send 生效）。
  LocalRoutingPolicy policy;

  final AiAvailabilityController? availability;
  final Future<bool> Function()? ensureConsent;
  final String Function(AiAvailabilityReason reason)? availabilityMessage;

  final LocalModelAgentRuntime _localRuntime;

  LocalModelAgentRuntime get localRuntime => _localRuntime;

  @override
  AgentSession session(SkillDefinition skill, {ToolApprover? approver}) =>
      _LocalFirstAgentSession(runtime: this, skill: skill, approver: approver);
}

class _LocalFirstAgentSession implements AgentSession {
  _LocalFirstAgentSession({
    required this.runtime,
    required this.skill,
    required this.approver,
  });

  final LocalFirstAgentRuntime runtime;
  final SkillDefinition skill;
  final ToolApprover? approver;
  AgentSession? _localSession;
  AgentSession? _cloudSession;
  List<AgentTurn> _history = const [];
  bool _disposed = false;

  AgentSession get _local => _localSession ??= runtime._localRuntime.session(
    skill,
    approver: approver,
  );

  AgentSession get _cloud =>
      _cloudSession ??= runtime.cloud.session(skill, approver: approver);

  @override
  Stream<AgentEvent> send(String input, {List<AgentTurn>? history}) async* {
    if (_disposed) return;
    final prior = normalizeAgentHistory(history ?? _history);
    final ensureConsent = runtime.ensureConsent;
    if (ensureConsent != null) {
      final agreed = await ensureConsent();
      if (!agreed) {
        yield const AgentEventError('未同意 AI 使用条款，AI 未执行');
        return;
      }
    }
    // 全局门控（地区 / 远程关停 / 用户关闭 / 同意 / 配置）对本地与云端都生效，
    // 不因为选了 localPreferred 就绕过；仅本地专属原因（deviceUnsupported /
    // modelNotReady）交给下面的路由规则决定是否回退云端。
    final availability = runtime.availability;
    if (availability != null) {
      final reason = availability.current.reason;
      switch (reason) {
        case AiAvailabilityReason.regionUnavailable:
        case AiAvailabilityReason.remotelyDisabled:
        case AiAvailabilityReason.userDisabled:
        case AiAvailabilityReason.consentRequired:
        case AiAvailabilityReason.notConfigured:
          yield AgentEventError(
            runtime.availabilityMessage?.call(reason) ??
                'AI 不可用：${reason.name}',
          );
          return;
        case AiAvailabilityReason.deviceUnsupported:
        case AiAvailabilityReason.modelNotReady:
        case AiAvailabilityReason.available:
          break;
      }
    }
    switch (runtime.policy) {
      case LocalRoutingPolicy.cloudOnly:
        yield* _relayCloud(input, prior);
      case LocalRoutingPolicy.localOnly:
        yield* _relayLocal(input, prior);
      case LocalRoutingPolicy.localPreferred:
        if (!runtime.local.state.isReady) {
          yield* _relayCloud(input, prior);
          return;
        }
        yield* _localPreferred(input, prior);
    }
  }

  /// 本地优先：首字前失败回退云端；首字后失败只报错。
  Stream<AgentEvent> _localPreferred(
    String input,
    List<AgentTurn> prior,
  ) async* {
    var emittedText = false;
    String? resultText;
    var fallback = false;
    await for (final event in _local.send(input, history: prior)) {
      if (_disposed) return;
      if (event is AgentEventText) {
        emittedText = true;
        yield event;
      } else if (event is AgentEventResult) {
        resultText = event.text;
        yield event;
      } else if (event is AgentEventError) {
        if (emittedText) {
          // 已吐字后失败：不拼接云端回答，直接报错。
          yield event;
          return;
        }
        fallback = true;
        break;
      } else {
        yield event;
      }
    }
    if (fallback) {
      yield* _relayCloud(input, prior);
      return;
    }
    if (resultText != null) {
      _history = [
        ...prior,
        AgentTurn.user(input),
        AgentTurn.assistant(resultText),
      ];
    }
  }

  Stream<AgentEvent> _relayLocal(String input, List<AgentTurn> prior) async* {
    String? resultText;
    var failed = false;
    await for (final event in _local.send(input, history: prior)) {
      if (_disposed) return;
      if (event is AgentEventResult) resultText = event.text;
      if (event is AgentEventError) failed = true;
      yield event;
    }
    if (!failed && resultText != null) {
      _history = [
        ...prior,
        AgentTurn.user(input),
        AgentTurn.assistant(resultText),
      ];
    }
  }

  Stream<AgentEvent> _relayCloud(String input, List<AgentTurn> prior) async* {
    String? resultText;
    var failed = false;
    await for (final event in _cloud.send(input, history: prior)) {
      if (_disposed) return;
      if (event is AgentEventResult) resultText = event.text;
      if (event is AgentEventError) failed = true;
      yield event;
    }
    if (!failed && resultText != null) {
      _history = [
        ...prior,
        AgentTurn.user(input),
        AgentTurn.assistant(resultText),
      ];
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _localSession?.dispose();
    _cloudSession?.dispose();
  }
}
