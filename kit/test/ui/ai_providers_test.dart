import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:kit_agent/kit_agent.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpInShell(
    WidgetTester tester,
    Widget child, {
    bool dark = false,
    IosPalette palette = IosPalette.system,
    AppLanguage language = AppLanguage.chinese,
    ThemeStyle style = ThemeStyle.ios26,
  }) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      KitAppShell(
        settings: AppSettings(
          themeStyle: style,
          language: language,
          appearanceMode: dark ? AppearanceMode.dark : AppearanceMode.light,
        ),
        themeOptions: ThemeOptions(iosPalette: palette),
        home: Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: child,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('formatModelContextLength', () {
    test('格式化 1M / 256K / 128K / 空', () {
      expect(formatModelContextLength(1000000), '1M');
      expect(formatModelContextLength(256000), '256K');
      expect(formatModelContextLength(128000), '128K');
      expect(formatModelContextLength(1500000), '1.5M');
      expect(formatModelContextLength(500), '500');
      expect(formatModelContextLength(null), '');
      expect(formatModelContextLength(0), '');
    });
  });

  group('AiProviderSelector', () {
    testWidgets('渲染全部预设、选中语义、点击回调', (tester) async {
      String? picked;
      await pumpInShell(
        tester,
        AiProviderSelector(
          selectedProviderId: 'deepseek',
          onSelected: (id) => picked = id,
        ),
      );
      expect(find.text('DeepSeek'), findsOneWidget);
      expect(find.text('通义千问'), findsOneWidget);
      expect(find.text('自定义端点'), findsOneWidget);
      expect(find.text('https://api.deepseek.com'), findsOneWidget);
      expect(find.text('OpenAI 兼容 · 手动填写 Base URL 与模型 ID'), findsOneWidget);
      await tester.tap(find.text('Kimi'));
      await tester.pumpAndSettle();
      expect(picked, 'kimi');
    });

    testWidgets('英文渲染', (tester) async {
      await pumpInShell(
        tester,
        AiProviderSelector(selectedProviderId: 'qwen', onSelected: (_) {}),
        language: AppLanguage.english,
      );
      expect(find.text('Custom endpoint'), findsOneWidget);
      expect(
        find.text('OpenAI-compatible · enter base URL and model ID'),
        findsOneWidget,
      );
    });
  });

  group('AiModelCatalog', () {
    testWidgets('显示模型名、ID、上下文；点击回调；未核实显示待核实', (tester) async {
      final preset = providerPresetById('deepseek')!;
      String? picked;
      await pumpInShell(
        tester,
        AiModelCatalog(
          models: [
            ...preset.modelCatalog,
            const ProviderModelPreset(id: 'mystery', displayName: 'Mystery'),
          ],
          selectedModelId: 'deepseek-flash',
          onSelected: (id) => picked = id,
        ),
      );
      expect(find.text('DeepSeek Flash'), findsOneWidget);
      expect(find.textContaining('deepseek-flash'), findsOneWidget);
      expect(find.textContaining('上下文 1M'), findsNWidgets(2));
      expect(find.textContaining('上下文待核实'), findsOneWidget);
      await tester.tap(find.text('DeepSeek V4 Pro'));
      await tester.pumpAndSettle();
      expect(picked, 'deepseek-v4-pro');
    });
  });

  group('AiApiKeyField', () {
    testWidgets('未配置状态：输入 key → 保存（trim）→ 清空输入；提示文案', (tester) async {
      String? saved;
      var cleared = 0;
      await pumpInShell(
        tester,
        AiApiKeyField(
          maskedKey: '',
          hasKey: false,
          consoleHost: 'platform.deepseek.com',
          onSave: (v) => saved = v,
          onClear: () => cleared++,
        ),
      );
      expect(find.text('未配置 API Key'), findsOneWidget);
      expect(find.text('在 platform.deepseek.com 获取 API Key'), findsOneWidget);
      expect(find.text('API Key 仅保存在本机安全存储，不随备份导出'), findsOneWidget);
      expect(find.text('清除'), findsNothing);

      await tester.enterText(find.byType(TextField), '  sk-fake-1234567890  ');
      await tester.pump();
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(saved, 'sk-fake-1234567890');
      // 提交后输入框清空。
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '');
      expect(cleared, 0);
    });

    testWidgets('已配置状态：显示掩码、可清除、显示/隐藏切换', (tester) async {
      String? saved;
      var cleared = 0;
      await pumpInShell(
        tester,
        AiApiKeyField(
          maskedKey: 'sk-••••••7890',
          hasKey: true,
          onSave: (v) => saved = v,
          onClear: () => cleared++,
        ),
      );
      expect(find.text('已保存：sk-••••••7890'), findsOneWidget);
      await tester.tap(find.text('清除'));
      await tester.pumpAndSettle();
      expect(cleared, 1);

      // 默认密文；点眼睛后明文（输入框内是刚输入的值）。
      await tester.enterText(find.byType(TextField), 'sk-new-abcdef');
      await tester.pump();
      expect(tester.widget<TextField>(find.byType(TextField)).obscureText, isTrue);
      await tester.tap(find.byTooltip('显示'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byType(TextField)).obscureText, isFalse);
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(saved, 'sk-new-abcdef');
    });

    testWidgets('空输入时保存按钮禁用', (tester) async {
      await pumpInShell(
        tester,
        AiApiKeyField(
          maskedKey: '',
          hasKey: false,
          onSave: (_) {},
          onClear: () {},
        ),
      );
      await tester.tap(find.text('保存'));
      await tester.pump();
      // 没有回调即仍为未配置文案。
      expect(find.text('未配置 API Key'), findsOneWidget);
    });
  });

  group('AiConnectionStatusRow', () {
    testWidgets('四种可用状态 + 测试中 + 失败原因与服务端摘要', (tester) async {
      await pumpInShell(
        tester,
        const AiConnectionStatusRow(
          providerStatus: AiProviderStatus.notConfigured,
        ),
      );
      expect(find.text('未配置'), findsOneWidget);

      await pumpInShell(
        tester,
        const AiConnectionStatusRow(providerStatus: AiProviderStatus.configured),
      );
      expect(find.text('已配置'), findsOneWidget);
      expect(find.text('尚未测试'), findsOneWidget);

      await pumpInShell(
        tester,
        const AiConnectionStatusRow(
          providerStatus: AiProviderStatus.verified,
          result: AiConnectionTestResult(
            status: AiConnectionTestStatus.success,
            latencyMs: 88,
          ),
        ),
      );
      expect(find.text('连接正常'), findsOneWidget);
      expect(find.text('连接正常 88 ms'), findsOneWidget);

      await pumpInShell(
        tester,
        const AiConnectionStatusRow(
          providerStatus: AiProviderStatus.failed,
          result: AiConnectionTestResult(
            status: AiConnectionTestStatus.unauthorized,
            httpStatus: 401,
            message: 'Authentication Fails',
          ),
        ),
      );
      expect(find.text('鉴权失败'), findsOneWidget);
      expect(find.textContaining('服务返回：Authentication Fails'), findsOneWidget);

      await pumpInShell(
        tester,
        const AiConnectionStatusRow(
          providerStatus: AiProviderStatus.configured,
          testing: true,
        ),
      );
      expect(find.text('正在测试连接…'), findsOneWidget);
    });
  });

  group('AiConnectionTestButton', () {
    testWidgets('默认文案/回调；测试中禁用并显示进行时', (tester) async {
      var taps = 0;
      await pumpInShell(
        tester,
        AiConnectionTestButton(onTest: () => taps++),
      );
      await tester.tap(find.text('测试连接'));
      await tester.pump();
      expect(taps, 1);

      await pumpInShell(
        tester,
        AiConnectionTestButton(onTest: () => taps++, testing: true),
      );
      expect(find.text('正在测试连接…'), findsOneWidget);
      await tester.tap(find.text('正在测试连接…'));
      await tester.pump();
      expect(taps, 1);
    });
  });

  group('选择弹窗', () {
    testWidgets('供应商弹窗返回选中 id；取消返回 null', (tester) async {
      String? result = 'unset';
      await pumpInShell(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await AiProviderPickerDialog.show(
                context,
                selectedProviderId: 'deepseek',
              );
            },
            child: const Text('open'),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('选择模型供应商'), findsOneWidget);
      await tester.tap(find.text('MiniMax'));
      await tester.pumpAndSettle();
      expect(result, 'minimax');

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(result, isNull);
    });

    testWidgets('模型弹窗返回选中模型 id', (tester) async {
      final models = providerPresetById('zhipu')!.modelCatalog;
      String? result;
      await pumpInShell(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await AiModelPickerDialog.show(
                context,
                models: models,
                selectedModelId: 'glm-5.4',
              );
            },
            child: const Text('open'),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('选择模型'), findsOneWidget);
      expect(find.text('GLM-4.5 Air'), findsOneWidget);
      expect(find.textContaining('上下文 128K'), findsOneWidget);
      await tester.tap(find.text('GLM-5.3'));
      await tester.pumpAndSettle();
      expect(result, 'glm-5.3');
    });
  });

  group('AiProviderSettingsPanel', () {
    testWidgets('选供应商 → 选模型 → 存 key → 测试失败态真实展示', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final keys = MemorySecureKeyStore();
      String? config;
      final testerApi = FakeAiConnectionTester(
        result: const AiConnectionTestResult(
          status: AiConnectionTestStatus.unauthorized,
          httpStatus: 401,
          message: 'Authentication Fails',
        ),
      );
      final controller = AiProviderSettingsController(
        keyStore: keys,
        readConfig: () async => config,
        writeConfig: (c) async => config = c,
        connectionTester: testerApi,
      );
      addTearDown(controller.dispose);
      await controller.ready;

      await pumpInShell(
        tester,
        AiProviderSettingsPanel(controller: controller),
      );
      expect(find.text('模型供应商'), findsOneWidget);
      expect(find.text('Anthropic'), findsOneWidget);
      expect(find.text('Claude Opus 5.5'), findsOneWidget);

      // 选 DeepSeek。
      await tester.tap(find.text('供应商'));
      await tester.pumpAndSettle();
      expect(find.text('选择模型供应商'), findsOneWidget);
      await tester.tap(find.text('DeepSeek'));
      await tester.pumpAndSettle();
      expect(controller.preset.id, 'deepseek');
      expect(find.text('DeepSeek Flash'), findsOneWidget);

      // 选模型。
      await tester.tap(find.text('模型'));
      await tester.pumpAndSettle();
      expect(find.text('选择模型'), findsOneWidget);
      await tester.tap(find.text('DeepSeek V4 Pro'));
      await tester.pumpAndSettle();
      expect(controller.effectiveModelId, 'deepseek-v4-pro');

      // 存 fake key。
      await tester.enterText(find.byType(TextField), 'sk-fake-1234567890');
      await tester.pump();
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(controller.hasCurrentKey, isTrue);
      expect(find.text('已保存：sk-••••••7890'), findsOneWidget);
      expect(find.text('已配置'), findsOneWidget);

      // 测试连接 → fake 401 → 鉴权失败。
      await tester.tap(find.text('测试连接'));
      await tester.pumpAndSettle();
      expect(testerApi.requests, hasLength(1));
      expect(testerApi.requests.single.model, 'deepseek-v4-pro');
      expect(find.text('鉴权失败'), findsOneWidget);
      expect(find.textContaining('Authentication Fails'), findsOneWidget);
    });

    testWidgets('自定义端点：显示 Base URL 与模型 ID 手填，填完可测（无 key）', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final testerApi = FakeAiConnectionTester(
        result: const AiConnectionTestResult(
          status: AiConnectionTestStatus.networkError,
          message: 'Connection refused',
        ),
      );
      final controller = AiProviderSettingsController(
        keyStore: MemorySecureKeyStore(),
        connectionTester: testerApi,
      );
      addTearDown(controller.dispose);
      await controller.ready;
      controller.selectProvider(customEndpointPresetId);

      await pumpInShell(
        tester,
        AiProviderSettingsPanel(controller: controller),
      );
      expect(find.text('自定义端点'), findsOneWidget);
      expect(find.text('Base URL'), findsOneWidget);
      expect(find.text('模型 ID'), findsOneWidget);
      expect(find.text('未配置'), findsOneWidget);

      final fields = find.byType(TextField);
      expect(fields, findsNWidgets(3)); // Base URL + 模型 ID + API Key
      await tester.enterText(fields.at(0), 'http://127.0.0.1:11434/v1');
      await tester.enterText(fields.at(1), 'llama3.2');
      await tester.pumpAndSettle();
      expect(controller.isConfigured, isTrue);
      expect(find.text('已配置'), findsOneWidget);

      await tester.tap(find.text('测试连接'));
      await tester.pumpAndSettle();
      expect(testerApi.requests.single.baseUrl, 'http://127.0.0.1:11434/v1');
      expect(testerApi.requests.single.model, 'llama3.2');
      expect(find.text('网络错误'), findsOneWidget);
      expect(find.textContaining('Connection refused'), findsOneWidget);
    });

    testWidgets('明暗 × system/mono 渲染无异常', (tester) async {
      final controller = AiProviderSettingsController(
        keyStore: MemorySecureKeyStore(),
        connectionTester: FakeAiConnectionTester(),
      );
      addTearDown(controller.dispose);
      await controller.ready;
      for (final dark in [false, true]) {
        for (final palette in IosPalette.values) {
          await pumpInShell(
            tester,
            AiProviderSettingsPanel(controller: controller),
            dark: dark,
            palette: palette,
          );
          expect(tester.takeException(), isNull);
        }
      }
    });
  });
}
