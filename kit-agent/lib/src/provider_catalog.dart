import 'model_provider.dart';

/// 服务商凭据形态。目录层先定抽象，运行时实现随后：
/// - [apiKey]：云端服务商，用户填 key（当前全部预设）；
/// - [localModel]：端侧本地模型，无 key、需下载模型资产（批次 F 预留，
///   本地运行时尖峰结论出来前不提供任何预设条目，不造假选项）。
enum ProviderCredentialKind { apiKey, localModel }

/// 一个可选服务商预设：协议 + 端点 + 模型目录 + 拿 key 入口。
///
/// app 设置页只消费目录，不再各自硬编码服务商列表；新增服务商 = 目录加一条。
class ProviderPreset {
  const ProviderPreset({
    required this.id,
    required this.label,
    required this.protocol,
    required this.baseUrl,
    required this.models,
    required this.consoleHost,
    this.credentialKind = ProviderCredentialKind.apiKey,
  });

  /// 稳定 id（落配置 / key 分槽用），小写短横线。
  final String id;

  /// 显示名（品牌名，不随语言翻译）。
  final String label;

  /// 底层协议栈。
  final ModelProvider protocol;

  /// 官方端点根（含 /v1 等路径段时按官方文档）；自定义端点条目为空串，
  /// 由用户填写。
  final String baseUrl;

  /// 常用模型目录（首个为推荐默认）；空表示必须用户手填。
  final List<String> models;

  /// 官方 API Key 控制台域名（引导文案展示）。
  final String consoleHost;

  final ProviderCredentialKind credentialKind;

  String get defaultModel => models.isEmpty ? '' : models.first;

  bool get isCustomEndpoint => id == customEndpointPresetId;
}

const String customEndpointPresetId = 'custom-endpoint';

/// 内置服务商目录：国际三家 + 国内五家（OpenAI 兼容协议）+ 自定义端点。
///
/// 国内五家的 baseUrl / 模型名为各家官方 OpenAI 兼容端点口径；
/// 兼容程度（工具调用 / 流式）需逐家连通性验证后才算验收通过，
/// 目录存在不等于已验证。
const List<ProviderPreset> providerCatalog = [
  ProviderPreset(
    id: 'anthropic',
    label: 'Anthropic',
    protocol: ModelProvider.anthropic,
    baseUrl: 'https://api.anthropic.com',
    models: ['claude-opus-5-5', 'claude-sonnet-5-5', 'claude-haiku-5-5'],
    consoleHost: 'console.anthropic.com',
  ),
  ProviderPreset(
    id: 'openai',
    label: 'OpenAI',
    protocol: ModelProvider.openAi,
    baseUrl: 'https://api.openai.com',
    models: ['gpt-5', 'gpt-5-mini', 'gpt-4.1', 'gpt-4o-mini'],
    consoleHost: 'platform.openai.com/api-keys',
  ),
  ProviderPreset(
    id: 'gemini',
    label: 'Google Gemini',
    protocol: ModelProvider.gemini,
    baseUrl: 'https://generativelanguage.googleapis.com',
    models: ['gemini-2.5-flash', 'gemini-2.5-pro', 'gemini-2.0-flash'],
    consoleHost: 'aistudio.google.com/apikey',
  ),
  ProviderPreset(
    id: 'deepseek',
    label: 'DeepSeek',
    protocol: ModelProvider.openAiCompatible,
    baseUrl: 'https://api.deepseek.com',
    models: ['deepseek-chat', 'deepseek-reasoner'],
    consoleHost: 'platform.deepseek.com',
  ),
  ProviderPreset(
    id: 'minimax',
    label: 'MiniMax',
    protocol: ModelProvider.openAiCompatible,
    baseUrl: 'https://api.minimaxi.com/v1',
    models: ['MiniMax-M2', 'MiniMax-Text-01'],
    consoleHost: 'platform.minimaxi.com',
  ),
  ProviderPreset(
    id: 'qwen',
    label: '通义千问',
    protocol: ModelProvider.openAiCompatible,
    baseUrl: 'https://dashscope.aliyuncs.com/compatible-mode/v1',
    models: ['qwen-plus', 'qwen-max', 'qwen-turbo'],
    consoleHost: 'bailian.console.aliyun.com',
  ),
  ProviderPreset(
    id: 'zhipu',
    label: '智谱 GLM',
    protocol: ModelProvider.openAiCompatible,
    baseUrl: 'https://open.bigmodel.cn/api/paas/v4',
    models: ['glm-4.6', 'glm-4.5-air'],
    consoleHost: 'open.bigmodel.cn',
  ),
  ProviderPreset(
    id: 'kimi',
    label: 'Kimi',
    protocol: ModelProvider.openAiCompatible,
    baseUrl: 'https://api.moonshot.cn/v1',
    models: ['kimi-k2-0711-preview', 'moonshot-v1-8k'],
    consoleHost: 'platform.moonshot.cn',
  ),
  ProviderPreset(
    id: customEndpointPresetId,
    label: '自定义端点',
    protocol: ModelProvider.openAiCompatible,
    baseUrl: '',
    models: [],
    consoleHost: '',
  ),
];

/// 按 id 查预设；未知 id 返回 null（调用方回退默认，不猜）。
ProviderPreset? providerPresetById(String? id) {
  final value = id?.trim().toLowerCase() ?? '';
  for (final preset in providerCatalog) {
    if (preset.id == value) return preset;
  }
  return null;
}
