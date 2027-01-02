import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:kit_agent/kit_agent.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    AiProviderSettingsController controller, {
    bool allowCustomModel = false,
    Future<bool> Function()? confirmClearKey,
  }) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KitAppShell(
        settings: const AppSettings(themeStyle: ThemeStyle.ios26),
        home: Scaffold(
          body: SingleChildScrollView(
            child: AiProviderSettingsPanel(
              controller: controller,
              showHeader: false,
              allowCustomModel: allowCustomModel,
              customModelLabel: '自定义…',
              customModelTitle: '自定义模型',
              customModelHint: '填写模型 ID',
              confirmClearKey: confirmClearKey,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('AiProviderSettingsPanel：allowCustomModel 打开时模型弹窗有自定义入口，输入后生效并持久化', (
    tester,
  ) async {
    String? persisted;
    final controller = AiProviderSettingsController(
      keyStore: MemorySecureKeyStore(),
      readConfig: () async => persisted,
      writeConfig: (c) async => persisted = c,
      connectionTester: FakeAiConnectionTester(),
    );
    addTearDown(controller.dispose);
    await controller.ready;
    await pump(tester, controller, allowCustomModel: true);

    // 默认模型行显示目录内默认模型；点开模型选择弹窗。
    await tester.tap(find.byType(AppSettingsRow).at(1));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ai_model_picker_custom')), findsOneWidget);
    expect(find.text('自定义…'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ai_model_picker_custom')));
    await tester.pumpAndSettle();
    expect(find.text('自定义模型'), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byType(InputDialog),
        matching: find.byType(TextField),
      ),
      'gpt-private-xyz',
    );
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();

    expect(controller.effectiveModelId, 'gpt-private-xyz');
    expect(persisted, contains('"modelId":"gpt-private-xyz"'));
    expect(find.text('gpt-private-xyz'), findsOneWidget);
  });

  testWidgets('AiProviderSettingsPanel：默认（不允许自定义模型）弹窗无自定义入口', (
    tester,
  ) async {
    final controller = AiProviderSettingsController(
      keyStore: MemorySecureKeyStore(),
      readConfig: () async => null,
      writeConfig: (c) async {},
      connectionTester: FakeAiConnectionTester(),
    );
    addTearDown(controller.dispose);
    await controller.ready;
    await pump(tester, controller);
    await tester.tap(find.byType(AppSettingsRow).at(1));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ai_model_picker_custom')), findsNothing);
  });

  testWidgets('AiProviderSettingsPanel：confirmClearKey 返回 false 保留 key，true 才清除', (
    tester,
  ) async {
    final store = MemorySecureKeyStore();
    final controller = AiProviderSettingsController(
      keyStore: store,
      readConfig: () async => null,
      writeConfig: (c) async {},
      connectionTester: FakeAiConnectionTester(),
    );
    addTearDown(controller.dispose);
    await controller.ready;
    await controller.saveApiKey('anthropic', 'sk-test-1234567890');
    var allow = false;
    var asked = 0;
    await pump(
      tester,
      controller,
      confirmClearKey: () async {
        asked++;
        return allow;
      },
    );
    expect(controller.hasCurrentKey, isTrue);
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(asked, 1);
    expect(controller.hasCurrentKey, isTrue, reason: '取消确认保留 key');

    allow = true;
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(asked, 2);
    expect(controller.hasCurrentKey, isFalse);
  });
}
