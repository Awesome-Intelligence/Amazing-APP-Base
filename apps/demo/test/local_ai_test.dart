import 'package:demo/i18n/demo_strings.dart';
import 'package:demo/local_ai/local_ai_chat_page.dart';
import 'package:demo/local_ai/local_ai_demo_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart'
    show AppSettings, AppLanguage, MemoryStorageBackend, ThemeStyle;
import 'package:kit/kit_ui.dart' as ui;
import 'package:kit_agent/kit_agent.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

AiConsentController _memoryConsent() {
  final backend = MemoryStorageBackend();
  return AiConsentController(read: backend.read, write: backend.write);
}

Future<void> _send(WidgetTester tester, String text) async {
  await tester.enterText(
    find.descendant(
      of: find.byType(ui.ComposerField),
      matching: find.byType(TextField),
    ),
    text,
  );
  await tester.pump();
  await tester.tap(find.byIcon(Icons.send));
  await tester.pumpAndSettle();
}

void main() {
  group('LocalAiDemoController', () {
    test('默认关闭、默认仅云端；五态模拟迁移正确', () async {
      final controller = LocalAiDemoController();
      addTearDown(controller.dispose);
      await controller.initialCheck;
      expect(controller.enabled, isFalse);
      expect(controller.policy, LocalRoutingPolicy.cloudOnly);
      expect(controller.state, const LocalModelNotDownloaded());

      await controller.setDemoState(LocalAiDemoState.downloading);
      expect(controller.state, isA<LocalModelDownloading>());
      expect(
        (controller.state as LocalModelDownloading).progress,
        closeTo(0.42, 1e-9),
      );

      await controller.setDemoState(LocalAiDemoState.ready);
      expect(controller.state, const LocalModelReady());

      await controller.setDemoState(LocalAiDemoState.thermal);
      expect(controller.state, const LocalModelThermalThrottled());

      await controller.setDemoState(LocalAiDemoState.unsupported);
      expect(controller.state, const LocalModelDeviceUnsupported('lowMemory'));

      await controller.setDemoState(LocalAiDemoState.notDownloaded);
      expect(controller.state, const LocalModelNotDownloaded());
    });

    test('可用性控制器随状态同步；开关与策略可切换', () async {
      final controller = LocalAiDemoController();
      addTearDown(controller.dispose);
      await controller.initialCheck;
      expect(controller.availability.signals.modelReady, isFalse);
      await controller.setDemoState(LocalAiDemoState.ready);
      expect(controller.availability.signals.modelReady, isTrue);
      expect(controller.availability.signals.deviceSupported, isTrue);

      controller.setEnabled(true);
      controller.setPolicy(LocalRoutingPolicy.localPreferred);
      expect(controller.enabled, isTrue);
      expect(controller.runtime.policy, LocalRoutingPolicy.localPreferred);
      expect(controller.policy, LocalRoutingPolicy.localPreferred);
    });
  });

  group('DemoSettingsPage 本地 AI 分组', () {
    testWidgets('开关 → 下载提示 → 稍后 → 模拟状态五态 → 策略切换', (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 2600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final consent = _memoryConsent();
      addTearDown(consent.dispose);
      final store = await pumpDemoApp(
        tester,
        aiConsent: consent,
        initialLocation: '/settings',
      );
      final strings = DemoStrings.chinese;
      final kitStrings = ui.KitStrings.chinese;

      // 滚到本地 AI 分组。
      final toggle = find.byType(ui.LocalAiToggleRow);
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      expect(find.text(strings.localAiSectionTitle), findsWidgets);
      expect(find.text(kitStrings.localAiStateNotDownloaded), findsWidgets);
      expect(store.localAi.enabled, isFalse);

      // 默认关闭时不弹下载提示。
      expect(find.byType(ui.LocalAiDownloadPrompt), findsNothing);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(store.localAi.enabled, isTrue);
      expect(find.byType(ui.LocalAiDownloadPrompt), findsOneWidget);
      expect(find.textContaining('Demo Local 1.7B · 4-bit'), findsWidgets);

      // 稍后 → 提示收起，出现「下载模型」行。
      await tester.ensureVisible(
        find.text(
          ui.KitStringsScope.of(tester.element(toggle)).localAiDownloadLater,
        ),
      );
      await tester.tap(
        find.text(
          ui.KitStringsScope.of(tester.element(toggle)).localAiDownloadLater,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ui.LocalAiDownloadPrompt), findsNothing);
      expect(store.localAi.promptDismissed, isTrue);
      // 提示收起后布局上移；把本地 AI 卡片滚回视口再找「下载模型」行。
      await tester.drag(find.byType(ListView), const Offset(0, 200));
      await tester.pumpAndSettle();
      expect(find.text(strings.localAiDownloadModelRow), findsOneWidget);

      // 打开「模拟本地模型状态」选「下载中」→ 进度卡出现。
      final stateRow = find.text(strings.localAiDemoStateRow);
      await tester.ensureVisible(stateRow);
      await tester.tap(stateRow);
      await tester.pumpAndSettle();
      expect(find.text('设备发热'), findsOneWidget); // 五个选项之一
      await tester.tap(find.text('下载中'));
      await tester.pumpAndSettle();
      expect(store.localAi.state, isA<LocalModelDownloading>());
      expect(find.byType(ui.LocalAiDownloadProgress), findsOneWidget);
      expect(find.text('42%'), findsOneWidget);

      // 选「就绪」→ 状态行就绪 + 出现删除模型行。
      await tester.ensureVisible(find.text(strings.localAiDemoStateRow));
      await tester.tap(find.text(strings.localAiDemoStateRow));
      await tester.pumpAndSettle();
      await tester.tap(find.text('就绪'));
      await tester.pumpAndSettle();
      expect(store.localAi.state, const LocalModelReady());
      expect(find.text('模型已就绪，可离线使用'), findsOneWidget);
      expect(find.text(strings.localAiDeleteModelRow), findsOneWidget);

      // 选「设备不支持」。
      await tester.ensureVisible(find.text(strings.localAiDemoStateRow));
      await tester.tap(find.text(strings.localAiDemoStateRow));
      await tester.pumpAndSettle();
      await tester.tap(find.text('设备不支持'));
      await tester.pumpAndSettle();
      expect(store.localAi.state, isA<LocalModelDeviceUnsupported>());
      expect(find.text('设备内存不足'), findsOneWidget);

      // 选「设备发热」。
      await tester.ensureVisible(find.text(strings.localAiDemoStateRow));
      await tester.tap(find.text(strings.localAiDemoStateRow));
      await tester.pumpAndSettle();
      await tester.tap(find.text('设备发热'));
      await tester.pumpAndSettle();
      expect(store.localAi.state, const LocalModelThermalThrottled());

      // 路由策略切换。
      final policyRow = find.text(strings.localAiPolicyRow);
      await tester.ensureVisible(policyRow);
      await tester.tap(policyRow);
      await tester.pumpAndSettle();
      await tester.tap(find.text(strings.localAiPolicyLocalOnly));
      await tester.pumpAndSettle();
      expect(store.localAi.policy, LocalRoutingPolicy.localOnly);
    });
  });

  group('LocalAiChatPage 演示', () {
    testWidgets('本地就绪 + 仅本地：走本地假模型流式回复', (tester) async {
      final store = await pumpDemoApp(tester, initialLocation: '/local-ai');
      expect(find.byType(LocalAiChatPage), findsOneWidget);
      store.aiConsent.resolve(true);
      store.localAi
        ..setEnabled(true)
        ..setPolicy(LocalRoutingPolicy.localOnly);
      await store.localAi.setDemoState(LocalAiDemoState.ready);
      await tester.pumpAndSettle();

      await _send(tester, '你好');
      expect(find.textContaining('本地假模型的回复'), findsOneWidget);
      expect(store.localAi.platform.requests, hasLength(1));
      final cloud = store.localAi.cloudRuntime as FakeAgentRuntime;
      expect(cloud.inputs, isEmpty);
    });

    testWidgets('本地优先 + 未下载：回退云端假回复', (tester) async {
      final store = await pumpDemoApp(tester, initialLocation: '/local-ai');
      store.aiConsent.resolve(true);
      store.localAi
        ..setEnabled(true)
        ..setPolicy(LocalRoutingPolicy.localPreferred);
      await store.localAi.setDemoState(LocalAiDemoState.notDownloaded);
      await tester.pumpAndSettle();

      await _send(tester, '你好');
      expect(find.textContaining('本地假回复'), findsOneWidget);
      expect(store.localAi.platform.requests, isEmpty);
      final cloud = store.localAi.cloudRuntime as FakeAgentRuntime;
      expect(cloud.inputs, ['你好']);
    });

    testWidgets('本地优先 + 首字后失败：报错不拼接云端', (tester) async {
      final store = await pumpDemoApp(tester, initialLocation: '/local-ai');
      store.aiConsent.resolve(true);
      store.localAi
        ..setEnabled(true)
        ..setPolicy(LocalRoutingPolicy.localPreferred)
        ..setNextReply(LocalAiNextReply.failAfterText);
      await store.localAi.setDemoState(LocalAiDemoState.ready);
      await tester.pumpAndSettle();

      await _send(tester, '你好');
      final strings = DemoStrings.chinese;
      expect(
        find.textContaining(strings.localAiFakePartialReply),
        findsOneWidget,
      );
      expect(
        find.textContaining(strings.localAiFakeFailureMessage),
        findsOneWidget,
      );
      expect(find.textContaining('本地假回复'), findsNothing);
      final cloud = store.localAi.cloudRuntime as FakeAgentRuntime;
      expect(cloud.inputs, isEmpty);
    });

    testWidgets('仅本地 + 未就绪：报错不走云端；本地 AI 关闭时给提示', (tester) async {
      final store = await pumpDemoApp(tester, initialLocation: '/local-ai');
      store.aiConsent.resolve(true);
      store.localAi
        ..setEnabled(true)
        ..setPolicy(LocalRoutingPolicy.localOnly);
      await store.localAi.setDemoState(LocalAiDemoState.notDownloaded);
      await tester.pumpAndSettle();

      await _send(tester, '你好');
      expect(find.textContaining('modelNotReady'), findsOneWidget);
      final cloud = store.localAi.cloudRuntime as FakeAgentRuntime;
      expect(cloud.inputs, isEmpty);

      store.localAi.setEnabled(false);
      await tester.pumpAndSettle();
      await _send(tester, '再来');
      expect(
        find.text(DemoStrings.chinese.localAiDisabledHint),
        findsOneWidget,
      );
    });

    testWidgets('页内策略与下一轮回复选择器', (tester) async {
      final store = await pumpDemoApp(tester, initialLocation: '/local-ai');
      store.aiConsent.resolve(true);
      store.localAi.setEnabled(true);
      await store.localAi.setDemoState(LocalAiDemoState.ready);
      await tester.pumpAndSettle();
      final strings = DemoStrings.chinese;

      await tester.tap(find.text(strings.localAiPolicyRow));
      await tester.pumpAndSettle();
      await tester.tap(find.text(strings.localAiPolicyLocalPreferred));
      await tester.pumpAndSettle();
      expect(store.localAi.policy, LocalRoutingPolicy.localPreferred);

      await tester.tap(find.text(strings.localAiNextReplyRow));
      await tester.pumpAndSettle();
      await tester.tap(find.text(strings.localAiNextReplyFailBefore));
      await tester.pumpAndSettle();
      expect(store.localAi.nextReply, LocalAiNextReply.failBeforeText);
    });
  });

  testWidgets('英文界面渲染本地 AI 分组与对话页', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = await pumpDemoApp(
      tester,
      settings: const AppSettings(
        language: AppLanguage.english,
        themeStyle: ThemeStyle.ios26,
      ),
      initialLocation: '/settings',
    );
    final strings = DemoStrings.english;
    await tester.ensureVisible(find.byType(ui.LocalAiToggleRow));
    await tester.pumpAndSettle();
    expect(find.text(strings.localAiSectionTitle), findsWidgets);
    expect(find.text(strings.localAiDemoControlsTitle), findsOneWidget);
    store.localAi.setEnabled(true);
    await tester.pumpAndSettle();
    expect(find.byType(ui.LocalAiDownloadPrompt), findsOneWidget);
    expect(find.text('Download on-device model'), findsOneWidget);
  });
}
