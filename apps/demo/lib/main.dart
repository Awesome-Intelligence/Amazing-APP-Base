import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kit/kit.dart'
    show
        AppSettings,
        NotificationStore,
        SettingsStore,
        StorageBackend,
        StorageBackedOnboardingStore;
import 'package:kit_agent/kit_agent.dart' show AgentRuntime;
import 'package:kit_membership/membership.dart'
    show MembershipManager, MembershipStore, UsageTracker;

import 'ai/ai_consent.dart';
import 'app_router.dart';
import 'deep_link_routes.dart';
import 'demo_membership.dart';
import 'demo_store.dart';
import 'platform/app_storage.dart';
import 'platform/app_storage_factory.dart';
import 'platform/push_service.dart';
import 'theme/ios26_app_shell.dart';
import 'todo/todo_store.dart';

/// 当前版本号。
///
/// 真实项目从 `package_info_plus` 读（`PackageInfo.fromPlatform().version`），
/// demo 不想为了一个字符串再引一个平台插件 —— 这个常量就是那个值的替身。
/// 检查更新只拿它和清单里的 `latestVersion` 比，来源不影响逻辑。
const String demoAppVersion = '1.2.0';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppStorage storage;
  try {
    storage = await createAppStorage();
  } catch (_) {
    // 拿不到私有目录也别拦住启动：整体退化成内存，重启丢数据而已。
    storage = AppStorage.memory();
  }
  runApp(DemoApp(storage: storage));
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

  @override
  State<DemoApp> createState() => _DemoAppState();
}

class _DemoAppState extends State<DemoApp> {
  late final AppStorage _storage = widget.storage ?? AppStorage.memory();
  late final SettingsStore _settingsStore = SettingsStore(_storage.settings);
  late final StorageBackend _chatStorage =
      widget.chatStorage ?? _storage.chatHistory;
  late final DemoStore _store = widget.store ?? _buildStore();
  late final GoRouter _router = createDemoRouter(
    _store,
    appVersion: demoAppVersion,
    chatStorage: _chatStorage,
    agentRuntime: widget.agentRuntime,
  );

  DemoStore _buildStore() => DemoStore(
        onboarding: StorageBackedOnboardingStore(_storage.onboarding),
        notifications: NotificationStore(_storage.notifications),
        todos: TodoStore(_storage.todos),
        membershipManager: MembershipManager(
          catalog: demoPlanCatalog,
          store: MembershipStore(_storage.membership),
          usage: UsageTracker(_storage.membershipUsage),
        ),
        aiConsent: AiConsentController(_storage.aiConsent),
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
    onNotificationTap: (payload) => openDemoDeepLink(_router, payload),
  );

  @override
  void initState() {
    super.initState();
    _store.addListener(_onStoreChanged);
    _restore();
    unawaited(_store.reloadNotifications());
    unawaited(_push.start());
  }

  @override
  void dispose() {
    _store.removeListener(_onStoreChanged);
    if (widget.store == null) _store.dispose();
    _push.dispose();
    _router.dispose();
    super.dispose();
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
    return Ios26AppShell(
      title: '待办助手',
      settings: _store.settings,
      routerConfig: _router,
    );
  }
}
