import 'package:demo/i18n/demo_strings.dart';
import 'package:demo/settings/ai_providers_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show AppLanguage, AppSettings, ThemeStyle;
import 'package:kit/kit_ui.dart' as ui;
import 'package:kit_agent/kit_agent.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

AiProviderSettingsController _controller({
  AiConnectionTestResult? result,
  FakeAiConnectionTester? tester,
}) {
  return AiProviderSettingsController(
    keyStore: MemorySecureKeyStore(),
    connectionTester:
        tester ??
        FakeAiConnectionTester(
          result:
              result ??
              const AiConnectionTestResult(
                status: AiConnectionTestStatus.unauthorized,
                httpStatus: 401,
                message: 'Authentication Fails',
              ),
        ),
  );
}

void main() {
  testWidgets('设置页 AI 分组：模型供应商行与摘要、本地 AI 紧随其后', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = await pumpDemoApp(
      tester,
      aiProviderController: _controller(),
      initialLocation: '/settings',
    );
    await store.aiProviders.ready;
    await tester.pumpAndSettle();
    final kit = ui.KitStrings.chinese;
    final demo = DemoStrings.chinese;

    expect(find.text(kit.aiProvidersSection), findsOneWidget);
    expect(find.text('Anthropic · Claude Opus 5.5'), findsOneWidget);
    // AI 分组与本地 AI 分组相邻（结构对齐）。
    expect(find.text(kit.aiSettingsSection), findsOneWidget);
    expect(find.text(demo.localAiSectionTitle), findsWidgets);

    await tester.tap(find.text(kit.aiProvidersSection));
    await tester.pumpAndSettle();
    expect(find.byType(AiProvidersPage), findsOneWidget);
    expect(find.text(demo.aiProviderDemoHint), findsOneWidget);
    expect(find.byType(ui.AiProviderSettingsPanel), findsOneWidget);
  });

  testWidgets('供应商页：选 DeepSeek → 选模型 → 存假 Key → 连接测试真实失败态', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final testerApi = FakeAiConnectionTester(
      result: const AiConnectionTestResult(
        status: AiConnectionTestStatus.unauthorized,
        httpStatus: 401,
        message: 'Authentication Fails, Your api key is invalid',
      ),
    );
    final controller = _controller(tester: testerApi);
    addTearDown(controller.dispose);
    await pumpDemoApp(
      tester,
      aiProviderController: controller,
      initialLocation: '/settings',
    );
    await controller.ready;
    await tester.pumpAndSettle();
    await tester.tap(find.text('模型供应商'));
    await tester.pumpAndSettle();

    expect(find.byType(AiProvidersPage), findsOneWidget);
    expect(find.text('Anthropic'), findsOneWidget);
    expect(find.text('Claude Opus 5.5'), findsOneWidget);

    // 供应商列表弹窗。
    await tester.tap(find.text('供应商'));
    await tester.pumpAndSettle();
    expect(find.text('选择模型供应商'), findsOneWidget);
    expect(find.text('通义千问'), findsOneWidget);
    await tester.tap(find.text('DeepSeek'));
    await tester.pumpAndSettle();
    expect(controller.preset.id, 'deepseek');
    expect(find.text('DeepSeek Flash'), findsOneWidget);

    // 模型目录弹窗。
    await tester.tap(find.text('模型'));
    await tester.pumpAndSettle();
    expect(find.text('选择模型'), findsOneWidget);
    expect(find.textContaining('上下文 1M'), findsWidgets);
    await tester.tap(find.text('DeepSeek V4 Pro'));
    await tester.pumpAndSettle();
    expect(controller.effectiveModelId, 'deepseek-v4-pro');

    // 保存假 Key（仅内存）→ 已配置。
    await tester.enterText(find.byType(TextField), 'sk-fake-1234567890');
    await tester.pump();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(controller.hasCurrentKey, isTrue);
    expect(find.text('已保存：sk-••••••7890'), findsOneWidget);
    expect(find.text('已配置'), findsOneWidget);

    // 连接测试失败态（假 Key 的真实错误分类）。
    await tester.tap(find.text('测试连接'));
    await tester.pumpAndSettle();
    expect(testerApi.requests, hasLength(1));
    expect(testerApi.requests.single.providerId, 'deepseek');
    expect(testerApi.requests.single.model, 'deepseek-v4-pro');
    expect(find.text('鉴权失败'), findsOneWidget);
    expect(find.textContaining('Authentication Fails'), findsOneWidget);

    // 返回设置页，摘要同步为新供应商与模型。
    await tester.tap(
      find.descendant(
        of: find.byType(AiProvidersPage),
        matching: find.byTooltip('返回'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AiProvidersPage), findsNothing);
    expect(find.text('DeepSeek · DeepSeek V4 Pro'), findsOneWidget);
  });

  testWidgets('自定义端点：手填 Base URL 与模型 ID，无 Key 可配置', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final testerApi = FakeAiConnectionTester(
      result: const AiConnectionTestResult(
        status: AiConnectionTestStatus.networkError,
        message: 'Connection refused',
      ),
    );
    final controller = _controller(tester: testerApi);
    addTearDown(controller.dispose);
    await pumpDemoApp(
      tester,
      aiProviderController: controller,
      initialLocation: '/settings/ai-providers',
    );
    await controller.ready;
    await tester.pumpAndSettle();

    await tester.tap(find.text('供应商'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('自定义端点'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('自定义端点'));
    await tester.pumpAndSettle();
    expect(controller.preset.id, customEndpointPresetId);
    expect(find.text('Base URL'), findsOneWidget);
    expect(find.text('模型 ID'), findsOneWidget);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'http://127.0.0.1:11434/v1');
    await tester.enterText(fields.at(1), 'llama3.2');
    await tester.pumpAndSettle();
    expect(controller.isConfigured, isTrue);
    expect(find.text('已配置'), findsOneWidget);

    await tester.tap(find.text('测试连接'));
    await tester.pumpAndSettle();
    expect(testerApi.requests.single.baseUrl, 'http://127.0.0.1:11434/v1');
    expect(testerApi.requests.single.model, 'llama3.2');
    expect(testerApi.requests.single.apiKey, isEmpty);
    expect(find.text('网络错误'), findsOneWidget);
  });

  testWidgets('英文界面：设置页与供应商页文案', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = _controller();
    addTearDown(controller.dispose);
    final store = await pumpDemoApp(
      tester,
      settings: const AppSettings(
        language: AppLanguage.english,
        themeStyle: ThemeStyle.ios26,
      ),
      aiProviderController: controller,
      initialLocation: '/settings',
    );
    await controller.ready;
    await tester.pumpAndSettle();
    expect(find.text('Model providers'), findsOneWidget);
    expect(find.text('Anthropic · Claude Opus 5.5'), findsOneWidget);

    await tester.tap(find.text('Model providers'));
    await tester.pumpAndSettle();
    expect(find.text(DemoStrings.english.aiProviderDemoHint), findsOneWidget);
    expect(find.text('Provider'), findsOneWidget);
    expect(find.text('Model'), findsOneWidget);
    expect(find.text('Test connection'), findsOneWidget);
    expect(store.settings.language, AppLanguage.english);
  });
}
