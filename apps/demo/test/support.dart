import 'package:demo/demo_store.dart';
import 'package:demo/main.dart';
import 'package:demo/platform/accessibility_monitor.dart';
import 'package:demo/platform/app_storage.dart';
import 'package:demo/platform/backup_file_gateway.dart';
import 'package:demo/platform/connectivity_monitor.dart';
import 'package:demo/platform/local_notification_gateway.dart';
import 'package:demo/platform/share_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart'
    show
        AppLanguage,
        AppSettings,
        KitLogBuffer,
        MemoryOnboardingStore,
        OnboardingStoreActions,
        RatingPromptTracker,
        ReminderSchedule,
        StorageBackend;
import 'package:kit/kit_ui.dart' show ThemeOptions;
import 'package:kit_agent/kit_agent.dart'
    show AgentRuntime, AiConsentController, AiProviderSettingsController;
import 'package:kit_membership/membership.dart' show BillingProvider;
import 'package:material_ui/material_ui.dart';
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
  AiProviderSettingsController? aiProviderController,
  AgentRuntime? agentRuntime,
  BillingProvider? billing,
  AppStorage? storage,
  ReminderSchedule? reminderSchedule,
  LocalNotificationGateway? notificationGateway,
  tz.Location? timezoneLocation,
  BackupFileGateway? backupFiles,
  String? initialLocation,
  RatingPromptTracker? ratingPrompt,
  Future<void> Function()? onRequestReview,
  Future<bool> Function()? onOpenStoreReview,
  ConnectivityMonitor? connectivity,
  ShareService? shareService,
  KitLogBuffer? logBuffer,
  bool? isDebugBuild,
  AccessibilityMonitor? accessibility,
  ThemeOptions? themeOptions,
}) async {
  // 引导是启动闸门，会盖住业务页；测试要测的是页面本身，先标成「已看过」。
  final onboarding = MemoryOnboardingStore();
  await onboarding.complete(demoAppVersion);
  final s =
      store ??
      DemoStore(
        initialSettings: settings,
        initialThemeOptions: themeOptions ?? const ThemeOptions(),
        onboarding: onboarding,
        aiConsent: aiConsent,
        aiProviderController: aiProviderController,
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
      initialLocation: initialLocation,
      ratingPrompt: ratingPrompt,
      onRequestReview: onRequestReview,
      onOpenStoreReview: onOpenStoreReview,
      connectivity: connectivity,
      shareService: shareService,
      logBuffer: logBuffer,
      isDebugBuild: isDebugBuild,
      accessibility: accessibility,
      themeOptions: themeOptions,
    ),
  );
  await tester.pumpAndSettle();
  return s;
}

/// 主题风格会换图标变体（Swiss → sharp，电子纸 → outlined，iOS 26 → SF Symbol）。
///
/// 断言图标时按「一族」找，别写死某一个变体 —— 否则换个风格测试就红。
Finder iconAny(List<IconData> variants) => find.byWidgetPredicate(
      (w) => w is Icon && variants.contains(w.icon),
    );

/// 返回箭头（各风格的变体）。
Finder backIcon() => iconAny([
      Icons.arrow_back,
      Icons.arrow_back_sharp,
      Icons.arrow_back_outlined,
    ]);
