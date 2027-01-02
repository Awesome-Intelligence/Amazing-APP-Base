import 'package:test/test.dart';
import 'package:kit_agent/kit_agent.dart';

void main() {
  group('AiProviderSelection', () {
    test('JSON 往返与未知字段容错', () {
      const sel = AiProviderSelection(
        providerId: 'deepseek',
        modelId: 'deepseek-v4-pro',
        customBaseUrl: 'https://x/v1',
        customModelId: 'm',
      );
      expect(AiProviderSelection.fromJson(sel.toJson()), sel);
      expect(AiProviderSelection.fromJson(null), const AiProviderSelection());
      expect(
        AiProviderSelection.fromJson({'providerId': 42, 'modelId': null}),
        const AiProviderSelection(providerId: defaultAiProviderId),
      );
    });
  });

  group('AiProviderSettingsController', () {
    late MemorySecureKeyStore keys;
    late String? persisted;
    late FakeAiConnectionTester tester;

    AiProviderSettingsController make({String? initialConfig}) {
      persisted = initialConfig;
      keys = MemorySecureKeyStore();
      tester = FakeAiConnectionTester();
      return AiProviderSettingsController(
        keyStore: keys,
        readConfig: () async => persisted,
        writeConfig: (c) async => persisted = c,
        connectionTester: tester,
      );
    }

    test('默认 Anthropic 默认模型；配置不完整不可用', () async {
      final c = make();
      addTearDown(c.dispose);
      await c.ready;
      expect(c.preset.id, 'anthropic');
      expect(c.effectiveModelId, 'claude-opus-5-5');
      expect(c.effectiveBaseUrl, 'https://api.anthropic.com');
      expect(c.hasCurrentKey, isFalse);
      expect(c.isConfigured, isFalse);
      expect(c.status, AiProviderStatus.notConfigured);
      expect(c.buildRuntimeConfig(), isNull);
      expect(c.maskedCurrentKey, '');
    });

    test('切换供应商/模型持久化；模型重置为预设默认', () async {
      final c = make();
      addTearDown(c.dispose);
      await c.ready;
      c.selectProvider('deepseek');
      await c.flush();
      expect(c.preset.id, 'deepseek');
      expect(c.effectiveModelId, 'deepseek-flash');
      expect(persisted, contains('"providerId":"deepseek"'));
      expect(persisted, contains('"modelId":"deepseek-flash"'));

      c.selectModel('deepseek-v4-pro');
      await c.flush();
      expect(c.effectiveModelId, 'deepseek-v4-pro');
      expect(c.effectiveModelPreset?.displayName, 'DeepSeek V4 Pro');

      c.selectProvider('minimax');
      await c.flush();
      expect(c.effectiveModelId, 'MiniMax-M4');
      expect(c.preset.id, 'minimax');

      // 未知供应商/模型忽略，不改状态。
      c.selectProvider('nope');
      c.selectModel('nope');
      expect(c.preset.id, 'minimax');
      expect(c.effectiveModelId, 'MiniMax-M4');
    });

    test('每供应商独立 key 槽位、掩码、清除互不影响', () async {
      final c = make();
      addTearDown(c.dispose);
      await c.ready;
      c.selectProvider('deepseek');
      expect(await c.saveApiKey('deepseek', 'sk-deep-1234567890'), isTrue);
      expect(await c.saveApiKey('deepseek', '   '), isFalse);
      expect(await c.saveApiKey('minimax', 'mm-abcdef123456'), isTrue);
      expect(c.hasKey('deepseek'), isTrue);
      expect(c.hasKey('minimax'), isTrue);
      expect(c.maskedKeyFor('deepseek'), 'sk-••••••7890');
      expect(c.maskedKeyFor('minimax'), 'mm-••••••3456');
      expect(await keys.read('ai_provider.deepseek.api_key'), 'sk-deep-1234567890');
      expect(await keys.read('ai_provider.minimax.api_key'), 'mm-abcdef123456');
      // 配置文件里不出现明文 key。
      await c.flush();
      expect(persisted, isNot(contains('sk-deep')));
      expect(persisted, isNot(contains('mm-abcdef')));

      // 切到 minimax：deepseek 的 key 还在；清除 minimax 不影响 deepseek。
      c.selectProvider('minimax');
      expect(c.hasCurrentKey, isTrue);
      expect(c.isConfigured, isTrue);
      await c.clearApiKey('minimax');
      expect(c.hasCurrentKey, isFalse);
      expect(c.hasKey('deepseek'), isTrue);
      expect(await keys.read('ai_provider.minimax.api_key'), isNull);
    });

    test('配置完整 → configured；测试成功 → verified；失败 → failed；变更后重置', () async {
      final c = make();
      addTearDown(c.dispose);
      await c.ready;
      c.selectProvider('qwen');
      await c.saveApiKey('qwen', 'sk-qwen-1234567890');
      expect(c.isConfigured, isTrue);
      expect(c.status, AiProviderStatus.configured);

      tester.result = const AiConnectionTestResult(
        status: AiConnectionTestStatus.unauthorized,
        httpStatus: 401,
        message: 'bad key',
      );
      final r = await c.testConnection();
      expect(r.status, AiConnectionTestStatus.unauthorized);
      expect(r.providerId, 'qwen');
      expect(r.model, 'qwen4-max');
      expect(c.status, AiProviderStatus.failed);
      expect(tester.requests.single.baseUrl, 'https://dashscope.aliyuncs.com/compatible-mode/v1');
      expect(tester.requests.single.authMethod, ProviderAuthMethod.bearer);

      tester.result = const AiConnectionTestResult(
        status: AiConnectionTestStatus.success,
        httpStatus: 200,
      );
      final ok = await c.testConnection();
      expect(ok.ok, isTrue);
      expect(c.status, AiProviderStatus.verified);

      // 改模型后测试结果失效。
      c.selectModel('qwen3.7-plus');
      expect(c.status, AiProviderStatus.configured);
      expect(c.lastTestResult, isNull);

      // 改 key 后也失效。
      await c.testConnection();
      expect(c.status, AiProviderStatus.verified);
      await c.saveApiKey('qwen', 'sk-qwen-new-0000');
      expect(c.status, AiProviderStatus.configured);
    });

    test('缺 key / 缺模型时本地直接返回 invalidConfiguration，不调 tester', () async {
      final c = make();
      addTearDown(c.dispose);
      await c.ready;
      c.selectProvider('kimi');
      final missingKey = await c.testConnection();
      expect(missingKey.status, AiConnectionTestStatus.invalidConfiguration);
      expect(tester.requests, isEmpty);

      await c.saveApiKey('kimi', 'sk-kimi-1234567890');
      c.selectProvider(customEndpointPresetId);
      final missingBase = await c.testConnection();
      expect(missingBase.status, AiConnectionTestStatus.invalidConfiguration);
      c.setCustomBaseUrl('https://example.com/v1');
      final missingModel = await c.testConnection();
      expect(missingModel.status, AiConnectionTestStatus.invalidConfiguration);
      expect(tester.requests, isEmpty);
    });

    test('自定义端点：baseUrl/模型手填；无 key 也可配置并测试', () async {
      final c = make();
      addTearDown(c.dispose);
      await c.ready;
      c.selectProvider(customEndpointPresetId);
      expect(c.isCustomEndpoint, isTrue);
      expect(c.effectiveModelId, '');
      expect(c.isConfigured, isFalse);
      c.setCustomBaseUrl('http://127.0.0.1:11434/v1');
      c.setCustomModelId('llama3.2');
      expect(c.effectiveBaseUrl, 'http://127.0.0.1:11434/v1');
      expect(c.effectiveModelId, 'llama3.2');
      expect(c.isConfigured, isTrue);
      final config = c.buildRuntimeConfig()!;
      expect(config.provider, ModelProvider.openAiCompatible);
      expect(config.baseUrl, 'http://127.0.0.1:11434/v1');
      expect(config.model, 'llama3.2');
      expect(config.hasApiKey, isFalse);

      tester.result = const AiConnectionTestResult(
        status: AiConnectionTestStatus.success,
        httpStatus: 200,
      );
      final r = await c.testConnection();
      expect(r.ok, isTrue);
      expect(tester.requests.single.apiKey, isEmpty);
      expect(c.status, AiProviderStatus.verified);

      // 自定义端点也可以带 key。
      await c.saveApiKey(customEndpointPresetId, 'sk-local-1234567890');
      final config2 = c.buildRuntimeConfig()!;
      expect(config2.apiKey, 'sk-local-1234567890');
      await c.flush();
      expect(persisted, contains('http://127.0.0.1:11434/v1'));
      expect(persisted, isNot(contains('sk-local')));
    });

    test('buildRuntimeConfig：预设返回协议/端点/模型/key；toString 脱敏', () async {
      final c = make();
      addTearDown(c.dispose);
      await c.ready;
      c.selectProvider('zhipu');
      c.selectModel('glm-5.4');
      await c.saveApiKey('zhipu', 'sk-zhipu-1234567890');
      final config = c.buildRuntimeConfig()!;
      expect(config.providerId, 'zhipu');
      expect(config.provider, ModelProvider.openAiCompatible);
      expect(config.baseUrl, 'https://open.bigmodel.cn/api/paas/v4');
      expect(config.model, 'glm-5.4');
      expect(config.apiKey, 'sk-zhipu-1234567890');
      expect(config.authMethod, ProviderAuthMethod.bearer);
      expect(config.toString(), isNot(contains('sk-zhipu-1234567890')));
    });

    test('重启恢复：注入同一配置与 key 存储', () async {
      final c1 = make();
      c1.selectProvider('deepseek');
      c1.selectModel('deepseek-v4-pro');
      await c1.saveApiKey('deepseek', 'sk-deep-1234567890');
      await c1.flush();
      c1.dispose();

      final c2 = AiProviderSettingsController(
        keyStore: keys,
        readConfig: () async => persisted,
        writeConfig: (c) async => persisted = c,
        connectionTester: FakeAiConnectionTester(),
      );
      addTearDown(c2.dispose);
      await c2.ready;
      expect(c2.preset.id, 'deepseek');
      expect(c2.effectiveModelId, 'deepseek-v4-pro');
      expect(c2.hasCurrentKey, isTrue);
      expect(c2.maskedCurrentKey, 'sk-••••••7890');
      expect(c2.status, AiProviderStatus.configured);
    });

    test('selectCustomModelId：预设下允许目录外模型 ID，空串忽略，自定义端点走自定义槽', () async {
      final c = make();
      addTearDown(c.dispose);
      await c.ready;
      c.selectProvider('openai');
      c.selectCustomModelId('gpt-private-test');
      await c.flush();
      expect(c.effectiveModelId, 'gpt-private-test');
      expect(c.effectiveModelPreset, isNull);
      expect(persisted, contains('"modelId":"gpt-private-test"'));

      // 空串忽略；切回目录内模型仍正常。
      c.selectCustomModelId('   ');
      expect(c.effectiveModelId, 'gpt-private-test');
      c.selectModel('gpt-5');
      expect(c.effectiveModelId, 'gpt-5');

      // 自定义端点：走 customModelId 槽位。
      c.selectProvider(customEndpointPresetId);
      c.selectCustomModelId('my-model');
      await c.flush();
      expect(c.selection.customModelId, 'my-model');
      expect(c.effectiveModelId, 'my-model');
    });

    test('坏配置回落默认；并发测试只发一次请求', () async {
      final c = make(initialConfig: '{broken json');
      addTearDown(c.dispose);
      await c.ready;
      expect(c.preset.id, 'anthropic');

      final c2 = make();
      addTearDown(c2.dispose);
      await c2.ready;
      c2.selectProvider('deepseek');
      await c2.saveApiKey('deepseek', 'sk-deep-1234567890');
      tester.result = const AiConnectionTestResult(
        status: AiConnectionTestStatus.success,
      );
      final r1 = c2.testConnection();
      final r2 = c2.testConnection();
      final results = await Future.wait([r1, r2]);
      expect(results.first.ok, isTrue);
      expect(tester.requests, hasLength(1));
    });
  });
}
