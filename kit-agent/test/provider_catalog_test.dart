import 'package:test/test.dart';
import 'package:kit_agent/kit_agent.dart';

void main() {
  group('providerCatalog', () {
    test('id 唯一且可按 id 查回', () {
      final ids = providerCatalog.map((p) => p.id).toSet();
      expect(ids.length, providerCatalog.length);
      for (final preset in providerCatalog) {
        expect(providerPresetById(preset.id), same(preset));
      }
      expect(providerPresetById('nope'), isNull);
      expect(providerPresetById(null), isNull);
    });

    test('国内五家走 OpenAI 兼容协议且有端点与模型目录', () {
      for (final id in ['deepseek', 'minimax', 'qwen', 'zhipu', 'kimi']) {
        final preset = providerPresetById(id)!;
        expect(preset.protocol, ModelProvider.openAiCompatible);
        expect(preset.baseUrl, startsWith('https://'));
        expect(preset.models, isNotEmpty);
        expect(preset.consoleHost, isNotEmpty);
        expect(preset.credentialKind, ProviderCredentialKind.apiKey);
      }
    });

    test('自定义端点无预设端点与模型，由用户填写', () {
      final custom = providerPresetById(customEndpointPresetId)!;
      expect(custom.isCustomEndpoint, isTrue);
      expect(custom.baseUrl, isEmpty);
      expect(custom.defaultModel, isEmpty);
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
