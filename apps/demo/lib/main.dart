import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kit/kit.dart'
    show
        AppSettings,
        KitLogBuffer,
        NotificationStore,
        RatingPromptTracker,
        ReminderSchedule,
        SettingsStore,
        StorageBackend,
        StorageBackedOnboardingStore;
import 'package:kit/kit_ui.dart'
    show
        KitNavDestination,
        KitShell,
        KitShellNavigation,
        KitSidebarBottomBar,
        KitSidebarProfile,
        KitSidebarSearch,
        ThemeOptions;
import 'package:kit_agent/kit_agent.dart' show AgentRuntime, AiConsentController;
import 'package:kit_membership/membership.dart'
    show BillingProvider, MembershipManager, MembershipStore, UsageTracker;
import 'package:timezone/timezone.dart' as tz;

import 'app_router.dart';
import 'deep_link_routes.dart';
import 'demo_billing.dart';
import 'demo_membership.dart';
import 'demo_store.dart';
import 'dev/dev_tools_guard.dart';
import 'growth/rating_prompt_flow.dart';
import 'i18n/demo_strings.dart';
import 'platform/accessibility_monitor.dart';
import 'platform/app_review_service.dart';
import 'platform/app_storage.dart';
import 'platform/backup_file_gateway.dart';
import 'platform/connectivity_monitor.dart';
import 'platform/local_notification_gateway.dart';
import 'platform/notification_service.dart';
import 'platform/offline_banner_host.dart';
import 'platform/push_service.dart';
import 'platform/reminder_schedule_store.dart';
import 'platform/share_service.dart';
import 'shell/demo_search_results.dart';
import 'startup/startup_gate.dart';
import 'todo/todo_store.dart';

/// 当前版本号。
///
/// 真实项目从 `package_info_plus` 读（`PackageInfo.fromPlatform().version`），
/// demo 不想为了一个字符串再引一个平台插件 —— 这个常量就是那个值的替身。
/// 检查更新只拿它和清单里的 `latestVersion` 比，来源不影响逻辑。
const String demoAppVersion = '1.0.0';

/// 下游入口声明：demo 默认开启全部主题特性（与底座默认行为一致）。
///
/// 自己的 app 在这里按需关掉不需要的特性即可，例如：
/// `ThemeOptions(glassEffects: false, brandFooter: false)`。
const ThemeOptions demoThemeOptions = ThemeOptions();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 初始化失败不再白屏：DemoStartupGate 会展示错误屏并允许重试。
  runApp(const DemoStartupGate());
}

/// demo 根：持有设置和路由，交给 `KitAppShell` 定主题/文案/语言。
///
/// 设置状态必须放在 MaterialApp **之上** —— 换风格要重建整个 ThemeData，
/// 而 MaterialApp 内部的树拿不到「某个 state 变了」这件事。
///
/// 路由也在这里创建（`GoRouter` 是长生命周期的，不能每次 build 都新建），
/// 四个页签各一个分支，见 `app_router.dart`。
///
/// 存储由 [AppStorage] 统一注入：移动端 / 桌面是文件实现（重启保留），
/// Web 退化成内存实现（见 `platform/app_storage_factory*.dart`）。
class DemoApp extends StatefulWidget {
  const DemoApp({
    super.key,
    this.store,
    this.storage,
    this.chatStorage,
    this.agentRuntime,
    this.billing,
    this.reminderSchedule,
    this.notificationGateway,
    this.timezoneLocation,
    this.backupFiles,
    this.initialLocation,
    this.ratingPrompt,
    this.onRequestReview,
    this.onOpenStoreReview,
    this.connectivity,
    this.shareService,
    this.logBuffer,
    this.isDebugBuild,
    this.accessibility,
    this.themeOptions,
  });

  /// 塞一个自己的 [DemoStore] 进来（测试断言设置变化时用）。
  final DemoStore? store;

  /// 整套持久化存储。null 时用内存实现（测试 / 降级）。
  final AppStorage? storage;

  /// 聊天记录落盘后端。默认取 [storage] 里的那一份；
  /// 测试可传共享实例模拟「杀掉 app 重开」。
  final StorageBackend? chatStorage;

  /// 测试注入的假 agent 运行时（不联网）；null 时按 `--dart-define` 建真运行时。
  final AgentRuntime? agentRuntime;

  /// 测试注入的假商店；null 时用 [DemoBilling]（商品与目录对齐的假数据）。
  final BillingProvider? billing;

  /// 启动前已从磁盘读出的提醒计划；null 时 DemoApp 自己异步恢复。
  final ReminderSchedule? reminderSchedule;

  /// 测试注入的假通知网关；null 时用 `flutter_local_notifications` 实现。
  final LocalNotificationGateway? notificationGateway;

  /// 测试注入的时区位置；null 时由原生通道 / 偏移匹配解析。
  final tz.Location? timezoneLocation;

  /// 测试注入的备份文件读写网关；null 时按平台建（原生通道 / Web 下载）。
  final BackupFileGateway? backupFiles;

  /// 启动落在哪个路由。null = 第一个页签（示例页）。
  ///
  /// 测试要直接看某个页签时用它，省得先点一遍底栏。
  final String? initialLocation;

  /// 测试注入的评分状态 tracker；null 时用 [storage] 里的落盘状态。
  final RatingPromptTracker? ratingPrompt;

  /// 测试注入的评分入口；null 时走 in_app_review。
  final Future<void> Function()? onRequestReview;

  /// 测试注入的「去商店评价」手动入口；null 时直接打开商店写评价页。
  final Future<bool> Function()? onOpenStoreReview;

  /// 测试注入的断网状态监控；null 时监听 connectivity_plus。
  final ConnectivityMonitor? connectivity;

  /// 测试注入的分享实现；null 时走 share_plus。
  final ShareService? shareService;

  /// 测试注入的日志缓冲；null 时 debug 下新建并挂到 `KitLog.sink`。
  final KitLogBuffer? logBuffer;

  /// 覆盖构建模式判断（null = 用 `kDebugMode`）；单测模拟 release 时传 false。
  final bool? isDebugBuild;

  /// 系统无障碍显示偏好（降低透明度）；null 时走原生通道。
  final AccessibilityMonitor? accessibility;

  /// 入口声明的主题开关；null 时用 [demoThemeOptions]。
  final ThemeOptions? themeOptions;

  @override
  State<DemoApp> createState() => _DemoAppState();
}

class _DemoAppState extends State<DemoApp> with WidgetsBindingObserver {
  late final AppStorage _storage = widget.storage ?? AppStorage.memory();
  late final SettingsStore _settingsStore = SettingsStore(_storage.settings);
  late final StorageBackend _chatStorage =
      widget.chatStorage ?? _storage.chatHistory;
  late final DemoStore _store = widget.store ?? _buildStore();
  Future<void> Function()? _disposeOwnedBilling;
  late final BillingProvider _billing =
      widget.billing ??
      createDemoBilling(onDispose: (d) => _disposeOwnedBilling = d);
  late final BackupFileGateway _backupFiles =
      widget.backupFiles ?? createBackupFileGateway();
  late final RatingPromptTracker _ratingPrompt =
      widget.ratingPrompt ??
      RatingPromptTracker(backend: _storage.ratingPrompt);
  late final ConnectivityMonitor _connectivity =
      widget.connectivity ?? ConnectivityMonitor();
  late final AccessibilityMonitor _accessibility =
      widget.accessibility ?? AccessibilityMonitor();
  late final ShareService _shareService =
      widget.shareService ?? const PlatformShareService();
  late final Future<void> Function() _requestReview =
      widget.onRequestReview ?? requestDemoReview;
  late final RatingPromptCoordinator _ratingCoordinator =
      RatingPromptCoordinator(
        tracker: _ratingPrompt,
        version: demoAppVersion,
        onRequestReview: _requestReview,
      );
  late final KitLogBuffer _logBuffer = widget.logBuffer ?? KitLogBuffer();
  bool _logInstalled = false;
  late final ReminderSchedule _schedule =
      widget.reminderSchedule ?? ReminderSchedule();
  late final NotificationService _notifications = NotificationService(
    gateway: widget.notificationGateway ?? PluginLocalNotificationGateway(),
    schedule: _schedule,
    scheduleStore: ReminderScheduleStore(_storage.reminders),
    todoStore: _store.todos,
    notifications: _store.notifications,
    onOpenPayload: (payload) => openDemoDeepLink(_router, payload),
    onNotificationsChanged: () => unawaited(_store.reloadNotifications()),
    location: widget.timezoneLocation,
  );
  late final GoRouter _router = createDemoRouter(
    _store,
    appVersion: demoAppVersion,
    chatStorage: _chatStorage,
    agentRuntime: widget.agentRuntime,
    billing: _billing,
    notificationService: _notifications,
    storage: _storage,
    backupFiles: _backupFiles,
    initialLocation: widget.initialLocation,
    ratingPrompt: _ratingPrompt,
    ratingCoordinator: _ratingCoordinator,
    onRequestReview: _requestReview,
    onOpenStoreReview: widget.onOpenStoreReview,
    shareService: _shareService,
    logBuffer: _logBuffer,
    isDebugBuild: widget.isDebugBuild,
  );

  DemoStore _buildStore() => DemoStore(
    initialThemeOptions: widget.themeOptions ?? demoThemeOptions,
    onboarding: StorageBackedOnboardingStore(_storage.onboarding),
    notifications: NotificationStore(_storage.notifications),
    todos: TodoStore(_storage.todos),
    membershipManager: MembershipManager(
      catalog: demoPlanCatalog,
      store: MembershipStore(_storage.membership),
      usage: UsageTracker(_storage.membershipUsage),
      productCatalog: demoProductCatalog,
      platform: demoStorePlatform,
    ),
    aiConsent: AiConsentController(
      read: _storage.aiConsent.read,
      write: _storage.aiConsent.write,
    ),
  );

  /// 上次落盘的值 —— 只有设置变了才写盘（收到一条通知不用写）。
  AppSettings _persisted = const AppSettings();

  /// 推送接入：ntfy / FCM 收到消息 → 站内消息 + 系统通知。
  ///
  /// 平台能力归 app 层（见 `rules/KIT-NOTES.md` 〇.k）——
  /// 底座只提供数据层（`NotificationStore`）和 ntfy 的 HTTP 客户端。
  late final PushService _push = PushService(
    store: _store.notifications,
    onChanged: _store.reloadNotifications,
    notificationService: _notifications,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (devToolsVisible(isDebug: widget.isDebugBuild)) {
      _logBuffer.install();
      _logInstalled = true;
    }
    // 配置信号：注入假运行时（测试）或给了 API Key 才算「已配置」。
    _store.aiAvailability.update(
      configured:
          widget.agentRuntime != null ||
          const String.fromEnvironment('ANTHROPIC_API_KEY').isNotEmpty,
    );
    _store.addListener(_onStoreChanged);
    _restore();
    unawaited(_ratingPrompt.load());
    unawaited(_connectivity.start());
    unawaited(_accessibility.start());
    unawaited(_store.reloadNotifications());
    unawaited(_push.start());
    // 首帧后再初始化通知插件：此时 router 已挂上树，冷启动点击能直接跳转；
    // 初始化本身不请求权限（不弹系统框）。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_notifications.start());
    });
    unawaited(_restoreReminders());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _store.removeListener(_onStoreChanged);
    _notifications.dispose();
    if (widget.store == null) _store.dispose();
    if (widget.connectivity == null) _connectivity.dispose();
    if (widget.accessibility == null) _accessibility.dispose();
    unawaited(_disposeOwnedBilling?.call());
    _push.dispose();
    _ratingCoordinator.dispose();
    _router.dispose();
    if (_logInstalled) _logBuffer.uninstall();
    if (widget.logBuffer == null) unawaited(_logBuffer.dispose());
    super.dispose();
  }

  /// 用户去系统设置改了通知权限再回来时，重新查询状态（不请求、不弹框）。
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_notifications.permission.refresh());
      unawaited(_accessibility.refresh());
    }
  }

  /// 没在 main 预读时从存储恢复提醒计划，并触发一次重排。
  Future<void> _restoreReminders() async {
    if (widget.reminderSchedule != null) return;
    final loaded = await ReminderScheduleStore(_storage.reminders).load();
    if (!mounted) return;
    _schedule.enabled = loaded.enabled;
    for (final m in [..._schedule.minutesOfDay]) {
      _schedule.removeTime(m ~/ 60, m % 60);
    }
    for (final m in loaded.minutesOfDay) {
      _schedule.addTime(m ~/ 60, m % 60);
    }
    await _notifications.updateSchedule();
  }

  /// 读上次的设置。读到之前先按默认值渲染，读到了再刷 —— 不阻塞首帧。
  ///
  /// 没存过就**不动**：默认设置和「上次存的就是默认值」分不开，
  /// 拿默认值盖回去会把当前设置（测试塞进来的、启动后立刻改的）刷没。
  Future<void> _restore() async {
    final raw = await _settingsStore.backend.read();
    if (!mounted || raw == null) return;
    final saved = await _settingsStore.load();
    if (!mounted) return;
    _store.updateSettings(saved);
  }

  void _onStoreChanged() {
    if (!mounted) return;
    // 主题跟着设置走：MaterialApp 在下面，得由根重建。
    setState(() {});
    if (_persisted != _store.settings) {
      _persisted = _store.settings;
      unawaited(_settingsStore.save(_store.settings));
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = DemoStrings.forLanguage(_store.settings.language);
    return ListenableBuilder(
      listenable: _accessibility,
      builder: (context, _) => KitShell(
        title: '待办助手',
        settings: _store.settings,
        themeOptions: _store.themeOptions,
        appStrings: DemoStrings.forLanguage,
        reduceTransparency: _accessibility.reduceTransparency,
        routerConfig: _router,
        contentWrapper: (context, child) =>
            OfflineBannerHost(monitor: _connectivity, child: child),
        navigation: KitShellNavigation(
          destinations: [
            KitNavDestination(
              label: strings.navShowcase,
              icon: Icons.dashboard_outlined,
              selectedIcon: Icons.dashboard,
              group: strings.navGroupWorkspace,
            ),
            KitNavDestination(
              label: strings.navChat,
              icon: Icons.chat_bubble_outline,
              selectedIcon: Icons.chat_bubble,
              badgeCount: _store.unread,
              group: strings.navGroupWorkspace,
            ),
            KitNavDestination(
              label: strings.navCatalog,
              icon: Icons.widgets_outlined,
              selectedIcon: Icons.widgets,
              group: strings.navGroupResources,
            ),
          ],
          sidebarHeader: KitSidebarProfile(
            title: 'Amazing Demo',
            subtitle: strings.sidebarSubtitle,
            onTap: () => _router.push('/settings'),
          ),
          bottomBar: KitSidebarBottomBar(
            onSettings: () => _router.push('/settings'),
            onNew: () => _router.go('/todo'),
            search: KitSidebarSearch(
              builder: (context, query) => DemoSearchResults(
                query: query,
                onSelect: (path) {
                  Navigator.of(context).pop();
                  _router.go(path);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
