import 'dart:io' show Platform;

import 'package:kit_agent/kit_agent.dart';

import 'now_tool.dart';

/// 从环境变量建会话；`fake = true` 时用本地假运行时（不联网、不需要 key）。
///
/// 返回 null = 没找到当前 provider 的凭据 / 必填配置，UI 会提示怎么配。
AgentSession? createSession(bool fake) {
  if (fake) {
    return FakeAgentRuntime(
      replies: const [
        FakeReply.text('（假运行时）我在。这一轮没有联网，也没有花 token。', chunkSize: 6),
        FakeReply.toolCall('now', then: '（假运行时）工具调用事件已经发给你了，但工具本身不会执行。'),
      ],
    ).session(demoSkill(), approver: const AllowAllApprover());
  }

  final provider = ModelProvider.fromId(_env('MODEL_PROVIDER'));
  final model = _env('MODEL_NAME') ??
      _env('ANTHROPIC_MODEL') ??
      _env('ANTHROPIC_DEFAULT_SONNET_MODEL');
  final baseUrl = _env('MODEL_BASE_URL') ?? _env('ANTHROPIC_BASE_URL');

  // 通用 key 名放前面，各家原名兜底 —— 一套代码能接 Anthropic / OpenAI /
  // Gemini / 任意 OpenAI 兼容端点；Bedrock 走下面那组 AWS 凭据。
  final apiKey = _env('MODEL_API_KEY') ??
      _env('ANTHROPIC_API_KEY') ??
      _env('ANTHROPIC_AUTH_TOKEN') ??
      _env('OPENAI_API_KEY') ??
      _env('GEMINI_API_KEY') ??
      _env('GOOGLE_API_KEY');
  final region = _env('MODEL_REGION') ?? _env('AWS_REGION');
  final accessKeyId = _env('MODEL_ACCESS_KEY_ID') ?? _env('AWS_ACCESS_KEY_ID');
  final secretAccessKey =
      _env('MODEL_SECRET_ACCESS_KEY') ?? _env('AWS_SECRET_ACCESS_KEY');
  final sessionToken = _env('MODEL_SESSION_TOKEN') ?? _env('AWS_SESSION_TOKEN');

  final hasCredentials = provider == ModelProvider.bedrock
      ? region != null && accessKeyId != null && secretAccessKey != null
      : apiKey != null;
  final hasModel = model != null ||
      provider.defaultModel != null; // openai/gemini 等必须显式给 MODEL_NAME
  if (!hasCredentials || !hasModel) return null;

  return DartAgentRuntime(
    apiKey: apiKey ?? '',
    baseUrl: baseUrl,
    provider: provider,
    region: region,
    accessKeyId: accessKeyId,
    secretAccessKey: secretAccessKey,
    sessionToken: sessionToken,
  ).session(
    demoSkill(model: model, provider: provider),
    approver: const AllowAllApprover(),
  );
}

/// demo 的 skill：验证 agent 对话链路。
SkillDefinition demoSkill({String? model, ModelProvider? provider}) => SkillDefinition(
      id: 'chat_demo',
      name: '对话演示',
      description: '验证 agent 对话链路',
      systemPrompt:
          '你是一个用于验证 agent 框架的对话助手。回答简短。需要当前时间时调用 now 工具。',
      tools: [NowTool()],
      provider: provider,
      model: model,
    );

String? _env(String name) {
  final v = Platform.environment[name];
  return (v == null || v.trim().isEmpty) ? null : v.trim();
}
