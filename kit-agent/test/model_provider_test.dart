import 'package:dart_agent_core/dart_agent_core.dart' as dac;
import 'package:kit_agent/kit_agent.dart';
import 'package:test/test.dart';

void main() {
  group('ModelProvider', () {
    test('解析 provider 与别名', () {
      expect(ModelProvider.fromId(null), ModelProvider.anthropic);
      expect(ModelProvider.fromId('OPENAI'), ModelProvider.openAi);
      expect(ModelProvider.fromId('claude'), ModelProvider.anthropic);
      expect(ModelProvider.fromId('responses'), ModelProvider.openAiResponses);
      expect(ModelProvider.fromId('compat'), ModelProvider.openAiCompatible);
      expect(ModelProvider.fromId('gemini'), ModelProvider.gemini);
      expect(ModelProvider.fromId('bedrock'), ModelProvider.bedrock);
      expect(
        () => ModelProvider.fromId('not-a-provider'),
        throwsArgumentError,
      );
    });

    test('默认模型统一：Anthropic / Bedrock 有默认值，其余必须显式指定', () {
      expect(resolveModelId(ModelProvider.anthropic, null), defaultModelId);
      expect(resolveModelId(ModelProvider.bedrock, null), defaultModelId);
      expect(resolveModelId(ModelProvider.openAi, 'gpt-x'), 'gpt-x');
      expect(
        () => resolveModelId(ModelProvider.openAi, null),
        throwsArgumentError,
      );
      expect(
        () => resolveModelId(ModelProvider.gemini, '  '),
        throwsArgumentError,
      );
    });
  });

  group('createModelClient', () {
    test('按 provider 造出对应的 LLMClient', () {
      expect(
        createModelClient(provider: ModelProvider.anthropic, apiKey: 'k'),
        isA<dac.ClaudeClient>(),
      );
      expect(
        createModelClient(provider: ModelProvider.openAi, apiKey: 'k'),
        isA<dac.OpenAIClient>(),
      );
      expect(
        createModelClient(provider: ModelProvider.openAiResponses, apiKey: 'k'),
        isA<dac.ResponsesClient>(),
      );
      expect(
        createModelClient(
          provider: ModelProvider.openAiCompatible,
          apiKey: 'k',
          baseUrl: 'https://example.com/v1',
        ),
        isA<dac.OpenAIClient>(),
      );
      expect(
        createModelClient(provider: ModelProvider.gemini, apiKey: 'k'),
        isA<dac.GeminiClient>(),
      );
    });

    test('baseUrl 规范化：去掉客户端自己拼的尾部路径', () {
      final openAi = createModelClient(
        provider: ModelProvider.openAi,
        apiKey: 'k',
        baseUrl: 'https://example.com/v1/chat/completions/',
      ) as dac.OpenAIClient;
      expect(openAi.baseUrl, 'https://example.com/v1');

      final responses = createModelClient(
        provider: ModelProvider.openAiResponses,
        apiKey: 'k',
        baseUrl: 'https://example.com/v1/responses',
      ) as dac.ResponsesClient;
      expect(responses.baseUrl, 'https://example.com/v1');
    });

    test('必填配置缺失会当场报错，不带着坏配置去联网', () {
      expect(
        () => createModelClient(
          provider: ModelProvider.openAiCompatible,
          apiKey: 'k',
        ),
        throwsArgumentError,
      );
      expect(
        () => createModelClient(provider: ModelProvider.bedrock, apiKey: ''),
        throwsArgumentError,
      );
      expect(
        () => createModelClient(
          provider: ModelProvider.bedrock,
          apiKey: '',
          region: 'us-east-1',
          accessKeyId: 'ak',
          secretAccessKey: 'sk',
        ),
        isNot(throwsArgumentError),
      );
    });
  });

  test('skill 可以覆盖运行时 provider 与模型', () {
    const skill = SkillDefinition(
      id: 'demo',
      name: 'demo',
      description: 'demo',
      systemPrompt: 'demo',
      tools: [],
      provider: ModelProvider.gemini,
      model: 'gemini-2.5-pro',
    );
    expect(skill.provider, ModelProvider.gemini);
    expect(resolveModelId(skill.provider!, skill.model), 'gemini-2.5-pro');
  });
}
