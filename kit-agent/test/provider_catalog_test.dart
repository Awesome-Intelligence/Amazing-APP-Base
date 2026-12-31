import 'package:test/test.dart';
import 'package:kit_agent/kit_agent.dart';

void main() {
  group('providerCatalog', () {
    test('id 唯一且可按 id 查回', () {
      final ids = providerCatalog.map((p) => p.id).toSet();
      expect(ids.length, providerCatalog.length);
      for (final preset in providerCatalog) {
        expect(providerPresetById(preset.id), same(preset));
        expect(preset.modelById(null), isNull);
        for (final model in preset.modelCatalog) {
          expect(preset.modelById(model.id), same(model));
          expect(model.id.trim(), isNotEmpty);
          expect(model.displayName.trim(), isNotEmpty);
        }
      }
      expect(providerPresetById('nope'), isNull);
      expect(providerPresetById(null), isNull);
    });

    test('国内五家走 OpenAI 兼容协议且有端点/鉴权/模型目录', () {
      for (final id in ['deepseek', 'minimax', 'qwen', 'zhipu', 'kimi']) {
        final preset = providerPresetById(id)!;
        expect(preset.protocol, ModelProvider.openAiCompatible);
        expect(preset.baseUrl, startsWith('https://'));
        expect(preset.authMethod, ProviderAuthMethod.bearer);
        expect(preset.apiKeyEnvVar, isNotNull);
        expect(preset.docsUrl, startsWith('https://'));
        expect(preset.models, isNotEmpty);
        expect(preset.consoleHost, isNotEmpty);
        expect(preset.credentialKind, ProviderCredentialKind.apiKey);
        // 国内五家：每个模型条目都要有官方核实的显示名与上下文长度。
        for (final model in preset.modelCatalog) {
          expect(model.displayName.trim(), isNotEmpty);
          expect(model.hasVerifiedContext, isTrue, reason: '${preset.id}/${model.id}');
          expect(model.contextLength, greaterThan(0));
        }
        expect(preset.models.toSet().length, preset.models.length);
      }
    });

    test('国内五家官方端点与代表模型（2026-12-31 文档核实）', () {
      expect(
        providerPresetById('deepseek')!.baseUrl,
        'https://api.deepseek.com',
      );
      expect(
        providerPresetById('deepseek')!.modelById('deepseek-flash')!.contextLength,
        1000000,
      );
      expect(
        providerPresetById('minimax')!.baseUrl,
        'https://api.minimax.cn/v1',
      );
      expect(
        providerPresetById('minimax')!.modelById('MiniMax-M4')!.contextLength,
        1000000,
      );
      expect(
        providerPresetById('qwen')!.baseUrl,
        'https://dashscope.aliyuncs.com/compatible-mode/v1',
      );
      expect(
        providerPresetById('qwen')!.modelById('qwen4-max')!.contextLength,
        1000000,
      );
      expect(
        providerPresetById('zhipu')!.baseUrl,
        'https://open.bigmodel.cn/api/paas/v4',
      );
      expect(
        providerPresetById('zhipu')!.modelById('glm-4.5-air')!.contextLength,
        128000,
      );
      expect(
        providerPresetById('kimi')!.baseUrl,
        'https://api.moonshot.cn/v1',
      );
      expect(
        providerPresetById('kimi')!.modelById('kimi-k2.6')!.contextLength,
        256000,
      );
    });

    test('国际三家鉴权方式按官方口径；未核实的上下文留空不编造', () {
      expect(
        providerPresetById('anthropic')!.authMethod,
        ProviderAuthMethod.xApiKey,
      );
      expect(
        providerPresetById('openai')!.authMethod,
        ProviderAuthMethod.bearer,
      );
      expect(
        providerPresetById('gemini')!.authMethod,
        ProviderAuthMethod.xGoogApiKey,
      );
      for (final id in ['anthropic', 'openai', 'gemini']) {
        for (final model in providerPresetById(id)!.modelCatalog) {
          expect(model.contextLength, isNull, reason: '${id}/${model.id}');
          expect(model.hasVerifiedContext, isFalse);
        }
      }
    });

    test('自定义端点无预设端点与模型，由用户填写', () {
      final custom = providerPresetById(customEndpointPresetId)!;
      expect(custom.isCustomEndpoint, isTrue);
      expect(custom.baseUrl, isEmpty);
      expect(custom.defaultModel, isEmpty);
      expect(custom.protocol, ModelProvider.openAiCompatible);
      expect(custom.authMethod, ProviderAuthMethod.bearer);
    });

    test('本地模型凭据形态已预留但暂无预设条目（不造假选项）', () {
      expect(
        providerCatalog.where(
          (p) => p.credentialKind == ProviderCredentialKind.localModel,
        ),
        isEmpty,
      );
    });
  });
}
