import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:kit/kit.dart'
    show
        KitLogBuffer,
        MemoryStorageBackend,
        RatingPromptTracker,
        ReminderSchedule,
        StorageBackend;
import 'package:kit_agent/kit_agent.dart' show AgentRuntime;
import 'package:kit_membership/membership.dart' show BillingProvider;
import 'package:material_ui/material_ui.dart';

import 'catalog/catalog_page.dart';
import 'demo_billing.dart';
import 'demo_store.dart';
import 'dev/dev_tools_guard.dart';
import 'dev/dev_tools_page.dart';
import 'gallery/gallery_page.dart';
import 'growth/rating_prompt_flow.dart';
import 'home_shell.dart';
import 'local_ai/local_ai_chat_page.dart';
import 'map/map_page.dart';
import 'notifications/notification_page.dart';
import 'onboarding/demo_onboarding.dart';
import 'onboarding/onboarding_gate.dart';
import 'platform/app_review_service.dart';
import 'platform/app_storage.dart';
import 'platform/backup_file_gateway.dart';
import 'platform/local_notification_gateway.dart';
import 'platform/notification_service.dart';
import 'platform/reminder_schedule_store.dart';
import 'platform/share_service.dart';
import 'platform/update_gate.dart';
import 'reminder/reminder_page.dart';
import 'route_transition.dart';
import 'settings/ai_providers_page.dart';
import 'settings/demo_settings_page.dart';
import 'settings/theme_options_page.dart';
import 'showcase/blank_page.dart';
import 'showcase/rich_demo_page.dart';
import 'showcase/showcase_page.dart';
import 'templates/templates_page.dart';
import 'todo/todo_chat_page.dart';
import 'tts/tts_probe_page.dart';

/// 根导航器：设置页浮在四个页签之上，不进任何页签的栈。
final _rootNavigatorKey = GlobalKey<NavigatorState>();

/// demo 的路由：页签各占一个分支（`StatefulShellRoute.indexedStack`）。
///
/// 一个分支 = 一个独立的 Navigator：
/// - 切页签不重建页面，栈和滚动位置都留着（这才叫嵌套导航）；
/// - 深链直接落到对应页签（`/showcase` `/todo` `/catalog`）；
/// - web 上 URL 跟着页签走，刷新不丢位置。
///
/// 分支 2 是预留的空位（`/blank`），底栏不显示它 —— 加新模块时只改底栏一项。
/// 组件目录（`/gallery`）、模板屏（`/templates`）和通知（`/notifications`）
/// 不占分支：从目录页推上去，深链也能直接进。
///
/// 设置页是根导航器里的独立路由：它浮在页签之上，返回时回到原来的页签。
GoRouter createDemoRouter(
  DemoStore store, {
  required String appVersion,
  String? initialLocation,
  ReminderSchedule? reminderSchedule,
  StorageBackend? chatStorage,
  AgentRuntime? agentRuntime,
  BillingProvider? billing,
  NotificationService? notificationService,
  AppStorage? storage,
  BackupFileGateway? backupFiles,
  RatingPromptTracker? ratingPrompt,
  RatingPromptCoordinator? ratingCoordinator,
  Future<void> Function()? onRequestReview,
  Future<bool> Function()? onOpenStoreReview,
  ShareService? shareService,
  KitLogBuffer? logBuffer,
  bool? isDebugBuild,
}) {
  final effectiveStorage = storage ?? AppStorage.memory();
  final effectiveBilling = billing ?? createDemoBilling();
  final effectiveBackupFiles = backupFiles ?? createBackupFileGateway();
  final effectiveRatingPrompt =
      ratingPrompt ??
      RatingPromptTracker(backend: effectiveStorage.ratingPrompt);
  final effectiveRequestReview = onRequestReview ?? requestDemoReview;
  final effectiveRatingCoordinator =
      ratingCoordinator ??
      RatingPromptCoordinator(
        tracker: effectiveRatingPrompt,
        version: appVersion,
        onRequestReview: effectiveRequestReview,
      );
  final effectiveShareService = shareService ?? const PlatformShareService();
  final effectiveLogBuffer = logBuffer ?? KitLogBuffer();
  final showDevTools = devToolsVisible(isDebug: isDebugBuild);
  final notifications =
      notificationService ??
      NotificationService(
        gateway: PluginLocalNotificationGateway(),
        schedule: reminderSchedule ?? ReminderSchedule(),
        scheduleStore: ReminderScheduleStore(MemoryStorageBackend()),
        todoStore: store.todos,
        notifications: store.notifications,
      );
  final schedule = notifications.reminders.schedule;
  void onReminderChanged() => unawaited(notifications.updateSchedule());

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: initialLocation ?? '/showcase',
    routes: [
      StatefulShellRoute.indexedStack(
        // 功能介绍 sheet 叠在最外层：主界面照常显示，只是首次进入时从底部弹一张卡。
        // 看完/下滑关掉就写盘，下次不再弹。
        builder: (context, state, navigationShell) {
          final onboarding = demoOnboardingFor(context);
          return OnboardingGate(
            store: store.onboarding,
            title: onboarding.title,
            items: onboarding.items,
            appIcon: demoFeatureAppIcon,
            version: appVersion,
            child: UpdateGate(
              currentVersion: appVersion,
              child: HomeShell(navigationShell: navigationShell),
            ),
          );
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/showcase',
                builder: (context, state) =>
                    ShowcasePage(onOpenSettings: () => openSettings(context)),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/todo',
                builder: (context, state) => TodoChatPage(
                  onOpenSettings: () => openSettings(context),
                  notifications: store.notifications,
                  onNotificationsChanged: store.reloadNotifications,
                  todos: store.todos,
                  membership: store.membership,
                  aiConsent: store.aiConsent,
                  aiAvailability: store.aiAvailability,
                  billing: effectiveBilling,
                  agentRuntime: agentRuntime,
                  chatStorage: chatStorage,
                  onTodoCompleted: () =>
                      effectiveRatingCoordinator.onKeyActionCompleted(context),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/blank',
                builder: (context, state) => const BlankPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/catalog',
                builder: (context, state) =>
                    CatalogPage(onOpenSettings: () => openSettings(context)),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/notifications',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => ListenableBuilder(
          listenable: store,
          builder: (context, _) => NotificationPage(
            notifications: store.items,
            onOpen: store.openNotification,
            onMarkAll: store.markAllRead,
            onClear: store.clearNotifications,
            permission: notifications.permission,
          ),
        ),
      ),
      GoRoute(
        path: '/gallery',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => ListenableBuilder(
          listenable: store,
          builder: (context, _) => GalleryPage(
            onOpenSettings: () => openSettings(context),
            unreadCount: store.unread,
          ),
        ),
      ),
      GoRoute(
        path: '/rich-demo',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => RichDemoPage(
          initialShowEmpty: state.uri.queryParameters['empty'] == '1',
          initialExpanded: state.uri.queryParameters['expand'] == '1',
        ),
      ),
      GoRoute(
        path: '/templates',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) =>
            TemplatesPage(onOpenSettings: () => openSettings(context)),
      ),
      GoRoute(
        path: '/tts',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => TtsProbePage(
          onBackClick: () {
            if (context.canPop()) context.pop();
          },
        ),
      ),
      GoRoute(
        path: '/map',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const MapPage(),
      ),
      GoRoute(
        path: '/settings',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          transitionDuration: routeTransitionDuration(context),
          reverseTransitionDuration: routeTransitionDuration(context),
          transitionsBuilder: buildRouteTransition,
          child: DemoSettingsPage(
            store: store,
            storage: effectiveStorage,
            billing: effectiveBilling,
            files: effectiveBackupFiles,
            appVersion: appVersion,
            shareService: effectiveShareService,
            onOpenStoreReview: onOpenStoreReview,
            isDebugBuild: isDebugBuild,
            onBackClick: () => context.pop(),
            onBackupRestored: () async {
              final loaded = await ReminderScheduleStore(
                effectiveStorage.reminders,
              ).load();
              schedule.enabled = loaded.enabled;
              for (final m in [...schedule.minutesOfDay]) {
                schedule.removeTime(m ~/ 60, m % 60);
              }
              for (final m in loaded.minutesOfDay) {
                schedule.addTime(m ~/ 60, m % 60);
              }
              await notifications.updateSchedule();
            },
          ),
        ),
      ),
      GoRoute(
        path: '/settings/ai-providers',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          transitionDuration: routeTransitionDuration(context),
          reverseTransitionDuration: routeTransitionDuration(context),
          transitionsBuilder: buildRouteTransition,
          child: AiProvidersPage(
            controller: store.aiProviders,
            onBackClick: () => context.pop(),
          ),
        ),
      ),
      GoRoute(
        path: '/settings/theme-options',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          transitionDuration: routeTransitionDuration(context),
          reverseTransitionDuration: routeTransitionDuration(context),
          transitionsBuilder: buildRouteTransition,
          child: ThemeOptionsPage(
            store: store,
            onBackClick: () => context.pop(),
          ),
        ),
      ),
      GoRoute(
        path: '/local-ai',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => LocalAiChatPage(
          localAi: store.localAi,
          onBackClick: () => context.pop(),
        ),
      ),
      GoRoute(
        path: '/settings/reminders',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => ReminderPage(
          schedule: schedule,
          permission: notifications.permission,
          onChanged: onReminderChanged,
        ),
      ),
      // release 构建里连路由都不注册（入口和路由都走 devToolsVisible 守卫）。
      if (showDevTools)
        GoRoute(
          path: '/dev-tools',
          parentNavigatorKey: _rootNavigatorKey,
          pageBuilder: (context, state) => CustomTransitionPage<void>(
            transitionDuration: routeTransitionDuration(context),
            reverseTransitionDuration: routeTransitionDuration(context),
            transitionsBuilder: buildRouteTransition,
            child: DevToolsPage(
              store: store,
              storage: effectiveStorage,
              billing: effectiveBilling,
              logBuffer: effectiveLogBuffer,
              appVersion: appVersion,
              ratingPrompt: effectiveRatingPrompt,
              onBackClick: () => context.pop(),
            ),
          ),
        ),
    ],
  );
}

/// 打开设置页 —— 所有页面的设置入口都走这里，逻辑只有一份。
void openSettings(BuildContext context) => context.push('/settings');
