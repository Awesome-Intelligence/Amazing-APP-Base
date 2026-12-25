import 'package:kit/kit.dart';
import 'package:kit_membership/membership.dart' show BillingProvider;

import '../demo_billing.dart';
import '../demo_store.dart';
import '../platform/app_storage.dart';

/// 清空 demo 的全部本地数据（dev tools 用）。
///
/// 复用现有 store / storage 接口，不新造状态层：业务内存态和落盘文件一起清，
/// 避免出现「界面上没了、重启后又回来」。
Future<void> clearDemoData({
  required DemoStore store,
  required AppStorage storage,
  RatingPromptTracker? ratingPrompt,
  BillingProvider? billing,
}) async {
  await store.todos.replaceAll(const []);
  await store.notifications.replaceAll(const []);
  await store.reloadNotifications();

  // 单文件后端：设置 / 引导 / 聊天 / 同意 / 提醒 / 评分提示。
  await storage.settings.write(null);
  await storage.onboarding.write(null);
  await storage.chatHistory.write(null);
  await storage.aiConsent.write(null);
  await storage.reminders.write(null);
  await storage.ratingPrompt.write(null);
  await storage.membershipUsage.write(null);

  // 内存态同步回默认，避免界面还显示旧值。
  store.updateSettings(const AppSettings());
  await store.onboarding.reset();
  await store.membership.activate('free');
  store.aiConsent.setUserDisabled(false);
  store.aiConsent.revoke();
  store.aiConsent.resolve(false);
  await store.aiConsent.flush();

  if (ratingPrompt != null) {
    await ratingPrompt.reset();
  }
  if (billing is DemoBilling) {
    billing.resetStore();
  }
}
