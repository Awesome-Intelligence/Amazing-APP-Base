import 'package:flutter/foundation.dart';
import 'package:kit/kit.dart';
import 'package:kit_agent/kit_agent.dart';
import 'package:kit/kit_ui.dart' show ThemeOptions;
import 'package:kit_membership/membership.dart' as mship;

import 'demo_membership.dart';
import 'local_ai/local_ai_demo_controller.dart';
import 'todo/todo_store.dart';

/// demo 的全局状态：设置 + 站内消息 + 待办 + 会员。
///
/// 放在路由**之上** —— 页签里的页面（聊天写消息、通知页读消息）要共享同一份，
/// 底栏角标也得跟着变。放在页面里就各写各的，迟早对不上。
class DemoStore extends ChangeNotifier {
  DemoStore({
    AppSettings initialSettings = const AppSettings(),
    ThemeOptions initialThemeOptions = const ThemeOptions(),
    OnboardingStore? onboarding,
    NotificationStore? notifications,
    TodoStore? todos,
    mship.MembershipManager? membershipManager,
    AiConsentController? aiConsent,
    LocalAiDemoController? localAiController,
    AiProviderSettingsController? aiProviderController,
  }) : _settings = initialSettings,
       _themeOptions = initialThemeOptions,
       onboarding = onboarding ?? MemoryOnboardingStore(),
       notifications =
           notifications ??
           NotificationStore(MemoryEntityStore(const JsonCodec())),
       todos = todos ?? TodoStore(MemoryEntityStore(const JsonCodec())),
       membership =
           membershipManager ??
           mship.MembershipManager(
             catalog: demoPlanCatalog,
             store: mship.MembershipStore(mship.MemoryStorageBackend()),
             usage: mship.UsageTracker(mship.MemoryStorageBackend()),
             productCatalog: demoProductCatalog,
             platform: demoStorePlatform,
           ),
       aiConsent = aiConsent ?? _memoryAiConsent() {
    aiAvailability = AiAvailabilityController(consent: this.aiConsent);
    localAi =
        localAiController ?? LocalAiDemoController(consent: this.aiConsent);
    aiProviders = aiProviderController ?? AiProviderSettingsController();
  }

  /// 没注入同意门（测试 / 纯内存）时用内存后端接底座控制器。
  static AiConsentController _memoryAiConsent() {
    final backend = MemoryStorageBackend();
    return AiConsentController(read: backend.read, write: backend.write);
  }

  AppSettings _settings;

  /// 当前设置（主题 / 深浅 / 语言）。
  AppSettings get settings => _settings;

  /// 改设置。改完通知所有订阅者 —— 主题和设置页都跟着重画。
  void updateSettings(AppSettings next) {
    _settings = next;
    notifyListeners();
  }

  ThemeOptions _themeOptions;

  /// 当前生效的主题开关配置（demo 入口默认 `demoThemeOptions`，可在主题选项页实时拨动）。
  ThemeOptions get themeOptions => _themeOptions;

  /// 更新主题开关配置 —— 只改运行时预览，不是用户设置，不落盘。
  void updateThemeOptions(ThemeOptions next) {
    _themeOptions = next;
    notifyListeners();
  }

  /// 首次引导的完成状态。真机 / 桌面由 `AppStorage` 注入 `StorageBackedOnboardingStore`；
  /// 测试可注入一个已完成的 store，跳过引导直接测业务页。
  final OnboardingStore onboarding;

  /// 站内消息仓库。
  final NotificationStore notifications;

  /// 待办业务数据（UI 按钮与 agent 工具共用同一份）。
  final TodoStore todos;

  /// 会员 / 额度状态（启动时由页面 `refresh()` 从磁盘恢复）。
  final mship.MembershipManager membership;

  /// AI 同意门（首次使用 AI 前弹窗，选择落盘）。
  final AiConsentController aiConsent;

  /// AI 可用性统一口径：所有 AI 入口只读它，不各自判断。
  late final AiAvailabilityController aiAvailability;

  /// 本地 AI 演示控制器（假本地模型 + 假云端；默认关闭、默认仅云端）。
  late final LocalAiDemoController localAi;

  /// 云端模型供应商设置（多凭据、模型目录、自定义端点、连接测试）。
  late final AiProviderSettingsController aiProviders;

  List<AppNotification> _items = const [];
  int _unread = 0;

  /// 通知列表（页面直接渲染这份）。
  List<AppNotification> get items => _items;

  /// 底栏角标用的未读数。
  int get unread => _unread;

  /// 重读消息（写完或标记已读之后调用）。
  Future<void> reloadNotifications() async {
    final list = await notifications.list();
    _items = list;
    _unread = list.where((n) => !n.read).length;
    notifyListeners();
  }

  /// 点开一条 = 已读。
  Future<void> openNotification(AppNotification n) async {
    await notifications.markRead(n.id);
    await reloadNotifications();
  }

  /// 全部已读。
  Future<void> markAllRead() async {
    await notifications.markAllRead();
    await reloadNotifications();
  }

  /// 清空全部通知（逐条删，数据真的落到存储里）。
  Future<void> clearNotifications() async {
    final list = await notifications.list();
    for (final n in list) {
      await notifications.remove(n.id);
    }
    await reloadNotifications();
  }

  @override
  void dispose() {
    localAi.dispose();
    aiProviders.dispose();
    aiAvailability.dispose();
    membership.dispose();
    aiConsent.dispose();
    todos.dispose();
    super.dispose();
  }
}
