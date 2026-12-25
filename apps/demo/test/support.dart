import 'package:demo/ai/ai_consent.dart';
import 'package:demo/demo_store.dart';
import 'package:demo/main.dart';
import 'package:demo/platform/app_storage.dart';
import 'package:demo/platform/backup_file_gateway.dart';
import 'package:demo/platform/local_notification_gateway.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart'
    show
        AppLanguage,
        AppSettings,
        MemoryOnboardingStore,
        OnboardingStoreActions,
        ReminderSchedule,
        StorageBackend;
import 'package:kit_agent/kit_agent.dart' show AgentRuntime;
import 'package:kit_membership/membership.dart' show BillingProvider;
import 'package:timezone/timezone.dart' as tz;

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
  BillingProvider? billing,
  AppStorage? storage,
  ReminderSchedule? reminderSchedule,
  LocalNotificationGateway? notificationGateway,
  tz.Location? timezoneLocation,
  BackupFileGateway? backupFiles,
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
    DemoApp(
      store: s,
      storage: storage,
      chatStorage: chatStorage,
      agentRuntime: agentRuntime,
      billing: billing,
      reminderSchedule: reminderSchedule,
      notificationGateway: notificationGateway,
      timezoneLocation: timezoneLocation,
      backupFiles: backupFiles,
    ),
  );
  await tester.pumpAndSettle();
  return s;
}
