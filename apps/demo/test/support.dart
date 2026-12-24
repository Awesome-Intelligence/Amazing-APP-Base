import 'package:demo/ai/ai_consent.dart';
import 'package:demo/demo_store.dart';
import 'package:demo/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart'
    show
        AppLanguage,
        AppSettings,
        MemoryOnboardingStore,
        OnboardingStoreActions,
        StorageBackend;
import 'package:kit_agent/kit_agent.dart' show AgentRuntime;

/// 起一个完整的 demo app（带路由），返回它的 store。
///
/// 语言固定中文：`AppLanguage.system` 会跟测试环境 locale 走
/// （flutter test 默认 en），不固定的话断言的文案会随环境变。
Future<DemoStore> pumpDemoApp(
  WidgetTester tester, {
  AppSettings settings = const AppSettings(language: AppLanguage.chinese),
  StorageBackend? chatStorage,
  DemoStore? store,
  AiConsentController? aiConsent,
  AgentRuntime? agentRuntime,
}) async {
  // 引导是启动闸门，会盖住业务页；测试要测的是页面本身，先标成「已看过」。
  final onboarding = MemoryOnboardingStore();
  await onboarding.complete(demoAppVersion);
  final s = store ??
      DemoStore(
        initialSettings: settings,
        onboarding: onboarding,
        aiConsent: aiConsent,
      );
  await tester.pumpWidget(
    DemoApp(store: s, chatStorage: chatStorage, agentRuntime: agentRuntime),
  );
  await tester.pumpAndSettle();
  return s;
}
