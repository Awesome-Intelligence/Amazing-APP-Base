import 'package:dart_agent_core/dart_agent_core.dart' as dac;

import '../model_provider.dart';

/// 按 provider 造 `dart_agent_core` 的 LLMClient。
///
/// 框架耦合只在 `engine/`：换 dart_agent_core 版本时只改这一个文件。
/// 生产代码请通过 [DartAgentRuntime] 用，别直接在这里塞密钥。
dac.LLMClient createModelClient({
  required ModelProvider provider,
  required String apiKey,
  String? baseUrl,
  String? region,
  String? accessKeyId,
  String? secretAccessKey,
  String? sessionToken,
}) {
  switch (provider) {
    case ModelProvider.anthropic:
      return dac.ClaudeClient(
        apiKey: apiKey,
        baseUrl: baseUrl ?? ModelProvider.anthropic.defaultBaseUrl,
      );

    case ModelProvider.bedrock:
      if (region == null || region.trim().isEmpty ||
          accessKeyId == null || accessKeyId.trim().isEmpty ||
          secretAccessKey == null || secretAccessKey.trim().isEmpty) {
        throw ArgumentError(
          'bedrock 需要 region / accessKeyId / secretAccessKey',
        );
      }
      final token = sessionToken?.trim();
      return dac.BedrockClaudeClient(
        region: region.trim(),
        accessKeyId: accessKeyId.trim(),
        secretAccessKey: secretAccessKey.trim(),
        sessionToken: (token == null || token.isEmpty) ? null : token,
      );

    case ModelProvider.openAi:
      return dac.OpenAIClient(
        apiKey: apiKey,
        baseUrl: _chatBaseUrl(baseUrl, ModelProvider.openAi.defaultBaseUrl),
      );

    case ModelProvider.openAiCompatible:
      final url = baseUrl?.trim();
      if (url == null || url.isEmpty) {
        throw ArgumentError(
          'openai-compatible 必须给 baseUrl（例如 https://host/v1）',
        );
      }
      return dac.OpenAIClient(apiKey: apiKey, baseUrl: _chatBaseUrl(url, ''));

    case ModelProvider.openAiResponses:
      return dac.ResponsesClient(
        apiKey: apiKey,
        baseUrl: _responsesBaseUrl(baseUrl),
      );

    case ModelProvider.gemini:
      // GeminiClient 自己拼 https://generativelanguage.googleapis.com，
      // baseUrl 仅作兼容占位；要换端点请走 openai-compatible。
      return dac.GeminiClient(apiKey: apiKey);
  }
}

/// OpenAIClient 会自己拼 `/chat/completions`，所以传进来的应是根（含 /v1）。
String _chatBaseUrl(String? baseUrl, String fallback) {
  final trimmed = baseUrl?.trim();
  var url = (trimmed == null || trimmed.isEmpty) ? fallback : trimmed;
  while (url.endsWith('/')) {
    url = url.substring(0, url.length - 1);
  }
  for (final suffix in ['/chat/completions', '/responses']) {
    if (url.endsWith(suffix)) url = url.substring(0, url.length - suffix.length);
  }
  return url;
}

String _responsesBaseUrl(String? baseUrl) {
  final trimmed = baseUrl?.trim();
  var url = (trimmed == null || trimmed.isEmpty)
      ? ModelProvider.openAiResponses.defaultBaseUrl
      : trimmed;
  while (url.endsWith('/')) {
    url = url.substring(0, url.length - 1);
  }
  if (url.endsWith('/responses')) {
    url = url.substring(0, url.length - '/responses'.length);
  }
  return url;
}
