/// agent_core —— Flutter 版的 agent 运行时底座。
///
/// 核心契约：SkillDefinition / SkillTool / AgentRuntime /
/// AgentEvent / ToolApprover / ChatLog / SkillContract / SkillSamples。
/// 底层框架（dart_agent_core）的耦合集中在 `engine/`，便于换版本或换框架。
export 'src/agent_event.dart';
export 'src/tool_output.dart';
export 'src/tool_approval.dart';
export 'src/skill_tool.dart';
export 'src/model_provider.dart';
export 'src/local_model_spec.dart';
export 'src/local_model_state.dart';
export 'src/local_generation_options.dart';
export 'src/local_model_provider.dart';
export 'src/local_model_platform.dart';
export 'src/local_routing_policy.dart';
export 'src/local_model_state_machine.dart';
export 'src/local_model_availability.dart';
export 'src/local_model_manager.dart';
export 'src/local_model_agent_runtime.dart';
export 'src/local_first_agent_runtime.dart';
export 'src/fake_local_model_platform.dart';
export 'src/provider_catalog.dart';
export 'src/secure_key_store.dart';
export 'src/ai_connection_test.dart';
export 'src/ai_provider_settings.dart';
export 'src/skill_definition.dart';
export 'src/agent_runtime.dart';
export 'src/agent_history.dart';
export 'src/chat_log.dart';
export 'src/chat_content.dart';
export 'src/chat_log_persistence.dart';
export 'src/ai_output_cleaner.dart';
export 'src/ai_consent_gate.dart';
export 'src/ai_availability.dart';
export 'src/ai_controllers.dart';
export 'src/skill_contract.dart';
export 'src/skill_samples.dart';
export 'src/fake_agent_runtime.dart';
export 'src/engine/dart_agent_runtime.dart';
export 'src/engine/model_client_factory.dart';
export 'src/engine/gateway_agent_runtime.dart';
