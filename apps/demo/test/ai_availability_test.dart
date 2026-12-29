import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart'
    show AppLanguage, AppSettings, MemoryStorageBackend;
import 'package:kit/kit_ui.dart';
import 'package:kit_agent/kit_agent.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

/// 统一 AI 可用性口径的 demo 接线：所有 AI 入口始终展示，不可用时点发送给明确原因。

/// 内存后端接底座同意控制器（测试常用）。
AiConsentController _memoryConsent() {
  final backend = MemoryStorageBackend();
  return AiConsentController(read: backend.read, write: backend.write);
}

void main() {
  Future<void> send(WidgetTester tester, String text) async {
    await tester.enterText(
      find.descendant(
        of: find.byType(ComposerField),
        matching: find.byType(TextField),
      ),
      text,
    );
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
  }

  testWidgets('用户关闭 AI：入口仍显示，点击提示原因；不扣额度不调模型', (tester) async {
    final consent = _memoryConsent();
    addTearDown(consent.dispose);
    final runtime = FakeAgentRuntime();

    final store = await pumpDemoApp(
      tester,
      aiConsent: consent,
      agentRuntime: runtime,
      initialLocation: '/todo',
    );
    store.aiConsent.setUserDisabled(true);
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.send), findsOneWidget, reason: '入口不能隐藏');
    expect(find.text('说点什么…'), findsOneWidget);

    await send(tester, '今天有什么安排');
    expect(find.text('你已关闭 AI 功能，可在设置中重新开启'), findsOneWidget);
    expect(find.text('使用 AI 前请确认'), findsNothing, reason: '关闭后不该先弹同意');
    expect(runtime.inputs, isEmpty);
    expect(find.textContaining('剩 3 次'), findsOneWidget, reason: '不扣额度');
  });

  testWidgets('未配置（没注入运行时也没配 API Key）：提示配置原因', (tester) async {
    await pumpDemoApp(tester, initialLocation: '/todo');

    expect(find.byIcon(Icons.send), findsOneWidget);
    await send(tester, '你好');
    expect(find.text('AI 尚未配置，请先填写 API Key'), findsOneWidget);
    expect(find.text('使用 AI 前请确认'), findsNothing, reason: '未配置优先于同意');
  });

  testWidgets('设置页能切换 AI 总开关，状态互相通知', (tester) async {
    final consent = _memoryConsent();
    addTearDown(consent.dispose);
    final store = await pumpDemoApp(
      tester,
      aiConsent: consent,
      agentRuntime: FakeAgentRuntime(),
      initialLocation: '/todo',
    );
    await store.membership.activate('pro');
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    expect(find.text('AI 助手'), findsOneWidget);
    await tester.tap(find.text('AI 助手'));
    await tester.pumpAndSettle();
    expect(store.aiConsent.userDisabled, isTrue);
    expect(
      store.aiAvailability.current.reason,
      AiAvailabilityReason.userDisabled,
    );

    await consent.flush();
    expect(store.aiConsent.userDisabled, isTrue);

    await tester.tap(backIcon());
    await tester.pumpAndSettle();
    await send(tester, '你好');
    expect(find.text('你已关闭 AI 功能，可在设置中重新开启'), findsOneWidget);
  });

  testWidgets('多信号同时命中取最高优先级：地区不允许压过用户关闭等', (tester) async {
    final consent = _memoryConsent();
    addTearDown(consent.dispose);
    final store = await pumpDemoApp(
      tester,
      aiConsent: consent,
      agentRuntime: FakeAgentRuntime(),
      initialLocation: '/todo',
    );
    store.aiConsent.setUserDisabled(true);
    store.aiAvailability.update(
      regionAllowed: false,
      remotelyDisabled: true,
      deviceSupported: false,
      modelReady: false,
      configured: false,
    );
    await tester.pumpAndSettle();

    await send(tester, '你好');
    expect(find.text('当前地区暂不支持 AI 功能'), findsOneWidget);
  });

  testWidgets('不可用原因走 KitStrings：英文界面给英文原因', (tester) async {
    final store = await pumpDemoApp(
      tester,
      settings: const AppSettings(language: AppLanguage.english),
      initialLocation: '/todo',
    );
    store.aiAvailability.update(remotelyDisabled: true);
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.send), findsOneWidget);
    await send(tester, 'hello');
    expect(
      find.text('AI service is temporarily disabled. Please try again later.'),
      findsOneWidget,
    );
  });

  testWidgets('全信号通过：正常进入发送流程并扣额度', (tester) async {
    final backend = MemoryStorageBackend();
    await backend.write('{"aiConsentGiven": true}');
    final consent = AiConsentController(read: backend.read, write: backend.write);
    addTearDown(consent.dispose);
    await consent.load();
    final runtime = FakeAgentRuntime();

    final store = await pumpDemoApp(
      tester,
      aiConsent: consent,
      agentRuntime: runtime,
      initialLocation: '/todo',
    );
    expect(store.aiAvailability.current.reason, AiAvailabilityReason.available);
    await send(tester, '今天有什么安排');
    expect(runtime.inputs, ['今天有什么安排']);
    expect(find.textContaining('剩 2 次'), findsOneWidget);
  });

  test('demo 可用性控制器随信号变化发出通知', () {
    final consent = _memoryConsent();
    final availability = AiAvailabilityController(consent: consent, configured: true);
    var notified = 0;
    availability.addListener(() => notified++);

    expect(availability.current.reason, AiAvailabilityReason.consentRequired);
    availability.update(configured: false);
    expect(availability.current.reason, AiAvailabilityReason.notConfigured);
    expect(notified, 1);
    availability.update(configured: false);
    expect(notified, 1, reason: '没变化不通知');

    consent.setUserDisabled(true);
    expect(availability.current.reason, AiAvailabilityReason.userDisabled);
    expect(notified, 2);

    availability.dispose();
    consent.dispose();
  });
}
