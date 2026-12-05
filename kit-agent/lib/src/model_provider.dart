/// 模型提供方：区分「用哪家协议栈调用」，不是某个具体模型名。
///
/// 端上运行时用这个枚举选 `dart_agent_core` 的 LLMClient；skill 可以只写
/// [SkillDefinition.model]，也可以顺带用 [SkillDefinition.provider] 覆盖运行时默认值。
/// 网关侧另有一份同名配置，见 `backend/src/model_provider.ts`。
enum ModelProvider {
  /// Anthropic Messages API（`https://api.anthropic.com` 或 Anthropic 兼容代理）。
  anthropic,

  /// AWS Bedrock 上的 Claude（SigV4 签名，走 AWS 凭据）。
  bedrock,

  /// OpenAI Chat Completions API（也适用于官方 OpenAI 端点）。
  openAi,

  /// OpenAI Responses API（推理模型 / previous_response_id 场景）。
  openAiResponses,

  /// 任意 OpenAI Chat Completions 兼容端点（DeepSeek / Qwen / Moonshot /
  /// vLLM / Ollama / 自建网关……）。必须显式给 baseUrl。
  openAiCompatible,

  /// Google Gemini generateContent API。
  gemini;

  /// 配置里写的字符串（小写短横线）。
  String get id => switch (this) {
        anthropic => 'anthropic',
        bedrock => 'bedrock',
        openAi => 'openai',
        openAiResponses => 'openai-responses',
        openAiCompatible => 'openai-compatible',
        gemini => 'gemini',
      };

  /// 不配置 model 时用的默认值；null 表示必须显式指定模型名。
  String? get defaultModel => switch (this) {
        anthropic || bedrock => 'claude-opus-5-5',
        _ => null,
      };

  /// baseUrl 没配时的默认值；空串表示该 provider 没有可推断的默认端点。
  String get defaultBaseUrl => switch (this) {
        anthropic => 'https://api.anthropic.com',
        openAi || openAiResponses => 'https://api.openai.com',
        gemini => 'https://generativelanguage.googleapis.com',
        _ => '',
      };

  /// 把配置字符串解析成 provider。空值按 Anthropic 处理（向后兼容）。
  static ModelProvider fromId(String? id) {
    final value = id?.trim().toLowerCase() ?? '';
    if (value.isEmpty) return anthropic;
    for (final p in values) {
      if (p.id == value) return p;
    }
    switch (value) {
      case 'claude':
        return anthropic;
      case 'responses':
        return openAiResponses;
      case 'compat':
      case 'compatible':
        return openAiCompatible;
      case 'google':
        return gemini;
    }
    throw ArgumentError(
      '未知模型 provider: $id（可选：${values.map((p) => p.id).join(' / ')}）',
    );
  }
}

/// 全项目统一默认模型：local / gateway / demo 必须对齐，别各写各的。
const String defaultModelId = 'claude-opus-5-5';

/// 解析最终模型名：skill / 环境变量显式指定优先，否则用 provider 默认值。
String resolveModelId(ModelProvider provider, String? model) {
  final explicit = model?.trim();
  if (explicit != null && explicit.isNotEmpty) return explicit;
  final fallback = provider.defaultModel;
  if (fallback != null) return fallback;
  throw ArgumentError(
    'provider ${provider.id} 没有默认模型，请显式指定 model',
  );
}
