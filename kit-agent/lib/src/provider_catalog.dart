import 'model_provider.dart';

/// 服务商凭据形态。目录层先定抽象，运行时实现随后：
/// - [apiKey]：云端服务商，用户填 key（当前全部预设）；
/// - [localModel]：端侧本地模型，无 key、需下载模型资产（批次 F 预留，
///   本地运行时尖峰结论出来前不提供任何预设条目，不造假选项）。
enum ProviderCredentialKind { apiKey, localModel }

/// 预设声明的鉴权方式（真正发请求仍由 `engine/model_client_factory.dart` 按协议实现；
/// 目录把官方口径写清楚，供设置页提示与连接测试按 Header 组装）。
enum ProviderAuthMethod {
  /// `Authorization: Bearer <API Key>`（OpenAI / OpenAI 兼容端点）。
  bearer,

  /// `x-api-key: <API Key>` + `anthropic-version`（Anthropic Messages API）。
  xApiKey,

  /// `x-goog-api-key: <API Key>`（Google Gemini）。
  xGoogApiKey,
}

/// 模型目录条目：常用模型 ID + 显示名 + 上下文长度。
///
/// `contextLength` 只写能从官方文档核实到的值；查不到就留 null（UI 显示「待核实」），
/// 不凭记忆编造。官方只标名义值（如「1M」「256K」）时按 1000 进制记并在此注明。
class ProviderModelPreset {
  const ProviderModelPreset({
    required this.id,
    required this.displayName,
    this.contextLength,
    this.note,
  });

  /// 调用 API 时传给 `model` 参数的官方模型 ID。
  final String id;

  /// 设置页展示名（品牌/版本名）。
  final String displayName;

  /// 上下文窗口（tokens）；null = 官方文档未核实，不编造。
  final int? contextLength;

  /// 补充说明（如官方兼容别名、口径差异）；不参与展示主文案。
  final String? note;

  bool get hasVerifiedContext => contextLength != null && contextLength! > 0;
}

/// 一个可选服务商预设：协议 + 端点 + 鉴权方式 + 模型目录 + 拿 key 入口。
///
/// app 设置页只消费目录，不再各自硬编码服务商列表；新增服务商 = 目录加一条。
class ProviderPreset {
  const ProviderPreset({
    required this.id,
    required this.label,
    required this.protocol,
    required this.baseUrl,
    required this.modelCatalog,
    required this.consoleHost,
    this.authMethod = ProviderAuthMethod.bearer,
    this.apiKeyEnvVar,
    this.docsUrl,
    this.note,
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

  /// 常用模型目录（按推荐顺序，首个为默认）；空表示必须用户手填。
  final List<ProviderModelPreset> modelCatalog;

  /// 官方 API Key 控制台域名（引导文案展示）。
  final String consoleHost;

  /// 预设声明的鉴权方式（官方口径）。
  final ProviderAuthMethod authMethod;

  /// 官方文档约定的 API Key 环境变量名（文档/诊断提示用，不读取环境）。
  final String? apiKeyEnvVar;

  /// 官方文档 / 模型目录来源（核实出处）。
  final String? docsUrl;

  /// 预设级补充说明（例如 Qwen 业务空间专属域名）。
  final String? note;

  final ProviderCredentialKind credentialKind;

  /// 模型 ID 列表（兼容既有调用方；需要显示名/上下文用 [modelCatalog]）。
  List<String> get models => [
    for (final model in modelCatalog) model.id,
  ];

  String get defaultModel => modelCatalog.isEmpty ? '' : modelCatalog.first.id;

  bool get isCustomEndpoint => id == customEndpointPresetId;

  /// 按模型 ID 查条目；未知 id 返回 null（调用方回退默认/手填）。
  ProviderModelPreset? modelById(String? modelId) {
    final value = modelId?.trim() ?? '';
    for (final model in modelCatalog) {
      if (model.id == value) return model;
    }
    return null;
  }
}

const String customEndpointPresetId = 'custom-endpoint';

/// 内置服务商目录：国际三家 + 国内五家（OpenAI 兼容协议）+ 自定义端点。
///
/// 国内五家的 baseUrl / 模型 ID / 上下文长度均按 2026-12-31 官方文档核实
/// （来源见各家 `docsUrl` 与 docs/AI_PROVIDERS.md 的核实表）；官方只标
/// 「1M / 256K / 200K / 128K」名义值的按 1000 进制记。
/// 国际三家的上下文长度本轮未逐条核实，留 null（UI 显示「待核实」）。
/// 兼容程度（工具调用 / 流式）需逐家连通性验证后才算验收通过，
/// 目录存在不等于已验证。
const List<ProviderPreset> providerCatalog = [
  ProviderPreset(
    id: 'anthropic',
    label: 'Anthropic',
    protocol: ModelProvider.anthropic,
    baseUrl: 'https://api.anthropic.com',
    authMethod: ProviderAuthMethod.xApiKey,
    apiKeyEnvVar: 'ANTHROPIC_API_KEY',
    docsUrl: 'https://docs.anthropic.com',
    consoleHost: 'console.anthropic.com',
    modelCatalog: [
      ProviderModelPreset(id: 'claude-opus-5-5', displayName: 'Claude Opus 5.5'),
      ProviderModelPreset(
        id: 'claude-sonnet-5-5',
        displayName: 'Claude Sonnet 5.5',
      ),
      ProviderModelPreset(
        id: 'claude-haiku-5-5',
        displayName: 'Claude Haiku 5.5',
      ),
    ],
  ),
  ProviderPreset(
    id: 'openai',
    label: 'OpenAI',
    protocol: ModelProvider.openAi,
    baseUrl: 'https://api.openai.com',
    apiKeyEnvVar: 'OPENAI_API_KEY',
    docsUrl: 'https://platform.openai.com/docs',
    consoleHost: 'platform.openai.com/api-keys',
    modelCatalog: [
      ProviderModelPreset(id: 'gpt-5', displayName: 'GPT-5'),
      ProviderModelPreset(id: 'gpt-5-mini', displayName: 'GPT-5 mini'),
      ProviderModelPreset(id: 'gpt-4.1', displayName: 'GPT-4.1'),
      ProviderModelPreset(id: 'gpt-4o-mini', displayName: 'GPT-4o mini'),
    ],
  ),
  ProviderPreset(
    id: 'gemini',
    label: 'Google Gemini',
    protocol: ModelProvider.gemini,
    baseUrl: 'https://generativelanguage.googleapis.com',
    authMethod: ProviderAuthMethod.xGoogApiKey,
    apiKeyEnvVar: 'GEMINI_API_KEY',
    docsUrl: 'https://ai.google.dev/gemini-api/docs',
    consoleHost: 'aistudio.google.com/apikey',
    modelCatalog: [
      ProviderModelPreset(
        id: 'gemini-2.5-flash',
        displayName: 'Gemini 2.5 Flash',
      ),
      ProviderModelPreset(id: 'gemini-2.5-pro', displayName: 'Gemini 2.5 Pro'),
      ProviderModelPreset(
        id: 'gemini-2.0-flash',
        displayName: 'Gemini 2.0 Flash',
      ),
    ],
  ),
  ProviderPreset(
    id: 'deepseek',
    label: 'DeepSeek',
    protocol: ModelProvider.openAiCompatible,
    baseUrl: 'https://api.deepseek.com',
    apiKeyEnvVar: 'DEEPSEEK_API_KEY',
    docsUrl: 'https://api-docs.deepseek.com/quick_start/pricing',
    consoleHost: 'platform.deepseek.com',
    modelCatalog: [
      ProviderModelPreset(
        id: 'deepseek-flash',
        displayName: 'DeepSeek Flash',
        contextLength: 1000000,
        note: '当前由 DeepSeek-V4.1-Flash-1214 承接',
      ),
      ProviderModelPreset(
        id: 'deepseek-v4-pro',
        displayName: 'DeepSeek V4 Pro',
        contextLength: 1000000,
        note: 'DeepSeek-V4-Pro-0813',
      ),
    ],
  ),
  ProviderPreset(
    id: 'minimax',
    label: 'MiniMax',
    protocol: ModelProvider.openAiCompatible,
    baseUrl: 'https://api.minimax.cn/v1',
    apiKeyEnvVar: 'MINIMAX_API_KEY',
    docsUrl: 'https://platform.minimaxi.com/docs/api-reference/text-openai-api',
    consoleHost: 'platform.minimaxi.com',
    modelCatalog: [
      ProviderModelPreset(
        id: 'MiniMax-M4',
        displayName: 'MiniMax M4',
        contextLength: 1000000,
      ),
      ProviderModelPreset(
        id: 'MiniMax-M4-Highspeed',
        displayName: 'MiniMax M4 高速版',
        contextLength: 1000000,
      ),
      ProviderModelPreset(
        id: 'MiniMax-M3.1-Flash',
        displayName: 'MiniMax M3.1 Flash',
        contextLength: 1000000,
      ),
      ProviderModelPreset(
        id: 'MiniMax-M3',
        displayName: 'MiniMax M3',
        contextLength: 1000000,
      ),
    ],
  ),
  ProviderPreset(
    id: 'qwen',
    label: '通义千问',
    protocol: ModelProvider.openAiCompatible,
    baseUrl: 'https://dashscope.aliyuncs.com/compatible-mode/v1',
    apiKeyEnvVar: 'DASHSCOPE_API_KEY',
    docsUrl:
        'https://help.aliyun.com/zh/model-studio/compatibility-of-openai-with-dashscope',
    consoleHost: 'bailian.console.aliyun.com',
    note:
        '阿里云百炼官方推荐业务空间专属域名 '
        'https://{WorkspaceId}.cn-beijing.maas.aliyuncs.com/compatible-mode/v1；'
        '旧通用域名仍可用',
    modelCatalog: [
      ProviderModelPreset(
        id: 'qwen4-max',
        displayName: 'Qwen4 Max',
        contextLength: 1000000,
      ),
      ProviderModelPreset(
        id: 'qwen3.7-plus',
        displayName: 'Qwen3.7 Plus',
        contextLength: 1000000,
      ),
      ProviderModelPreset(
        id: 'qwen3.8-flash',
        displayName: 'Qwen3.8 Flash',
        contextLength: 1000000,
      ),
    ],
  ),
  ProviderPreset(
    id: 'zhipu',
    label: '智谱 GLM',
    protocol: ModelProvider.openAiCompatible,
    baseUrl: 'https://open.bigmodel.cn/api/paas/v4',
    apiKeyEnvVar: 'ZHIPU_API_KEY',
    docsUrl: 'https://docs.bigmodel.cn/cn/guide/start/model-overview',
    consoleHost: 'open.bigmodel.cn',
    modelCatalog: [
      ProviderModelPreset(
        id: 'glm-5.4',
        displayName: 'GLM-5.4',
        contextLength: 1000000,
      ),
      ProviderModelPreset(
        id: 'glm-5.3',
        displayName: 'GLM-5.3',
        contextLength: 1000000,
      ),
      ProviderModelPreset(
        id: 'glm-5.3-flash',
        displayName: 'GLM-5.3 Flash',
        contextLength: 1000000,
      ),
      ProviderModelPreset(
        id: 'glm-4.7',
        displayName: 'GLM-4.7',
        contextLength: 200000,
      ),
      ProviderModelPreset(
        id: 'glm-4.6',
        displayName: 'GLM-4.6',
        contextLength: 200000,
      ),
      ProviderModelPreset(
        id: 'glm-4.5-air',
        displayName: 'GLM-4.5 Air',
        contextLength: 128000,
      ),
    ],
  ),
  ProviderPreset(
    id: 'kimi',
    label: 'Kimi',
    protocol: ModelProvider.openAiCompatible,
    baseUrl: 'https://api.moonshot.cn/v1',
    apiKeyEnvVar: 'MOONSHOT_API_KEY',
    docsUrl: 'https://platform.kimi.com/docs/api/models-overview',
    consoleHost: 'platform.moonshot.cn',
    modelCatalog: [
      ProviderModelPreset(
        id: 'kimi-k3',
        displayName: 'Kimi K3',
        contextLength: 1000000,
      ),
      ProviderModelPreset(
        id: 'kimi-k3.1-pro',
        displayName: 'Kimi K3.1 Pro',
        contextLength: 1000000,
      ),
      ProviderModelPreset(
        id: 'kimi-k3.2-flash',
        displayName: 'Kimi K3.2 Flash',
        contextLength: 1000000,
      ),
      ProviderModelPreset(
        id: 'kimi-k2.7-code',
        displayName: 'Kimi K2.7 Code',
        contextLength: 256000,
      ),
      ProviderModelPreset(
        id: 'kimi-k2.6',
        displayName: 'Kimi K2.6',
        contextLength: 256000,
      ),
    ],
  ),
  ProviderPreset(
    id: customEndpointPresetId,
    label: '自定义端点',
    protocol: ModelProvider.openAiCompatible,
    baseUrl: '',
    consoleHost: '',
    note: '任意 OpenAI 兼容端点；base URL 与模型 ID 手动填写',
    modelCatalog: [],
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
