import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:kit/kit.dart'
    show MemoryStorageBackend, ReminderSchedule, StorageBackend;
import 'package:kit/kit_ui.dart';
import 'package:kit_agent/kit_agent.dart' show AgentRuntime;
import 'package:kit_membership/membership.dart' show BillingProvider;
import 'package:material_ui/material_ui.dart';

import 'demo_store.dart';
import 'gallery/gallery_page.dart';
import 'home_shell.dart';
import 'notifications/notification_page.dart';
import 'onboarding/demo_onboarding.dart';
import 'onboarding/onboarding_gate.dart';
import 'platform/local_notification_gateway.dart';
import 'platform/notification_service.dart';
import 'platform/reminder_schedule_store.dart';
import 'platform/update_gate.dart';
import 'reminder/reminder_page.dart';
import 'route_transition.dart';
import 'templates/templates_page.dart';
import 'todo/todo_chat_page.dart';

/// 根导航器：设置页浮在四个页签之上，不进任何页签的栈。
final _rootNavigatorKey = GlobalKey<NavigatorState>();

/// demo 的路由：四个页签各占一个分支（`StatefulShellRoute.indexedStack`）。
///
/// 一个分支 = 一个独立的 Navigator：
/// - 切页签不重建页面，栈和滚动位置都留着（这才叫嵌套导航）；
/// - 深链直接落到对应页签（`/todo` `/notifications` `/gallery` `/templates`）；
/// - web 上 URL 跟着页签走，刷新不丢位置。
///
/// 设置页是根导航器里的独立路由：它浮在页签之上，返回时回到原来的页签。
GoRouter createDemoRouter(
  DemoStore store, {
  required String appVersion,
  ReminderSchedule? reminderSchedule,
  StorageBackend? chatStorage,
  AgentRuntime? agentRuntime,
  BillingProvider? billing,
  NotificationService? notificationService,
}) {
  final notifications = notificationService ??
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
    initialLocation: '/todo',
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
              child: HomeShell(navigationShell: navigationShell, store: store),
            ),
          );
        },
        branches: [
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
                  billing: billing,
                  agentRuntime: agentRuntime,
                  chatStorage: chatStorage,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/notifications',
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
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/gallery',
                builder: (context, state) => ListenableBuilder(
                  listenable: store,
                  builder: (context, _) => GalleryPage(
                    onOpenSettings: () => openSettings(context),
                    unreadCount: store.unread,
                  ),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/templates',
                builder: (context, state) => TemplatesPage(
                  onOpenSettings: () => openSettings(context),
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/settings',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          transitionDuration: motionDuration(context, M3Motion.medium2),
          reverseTransitionDuration: motionDuration(context, M3Motion.medium2),
          transitionsBuilder: buildRouteTransition,
          child: ListenableBuilder(
            listenable: store,
            builder: (context, _) => SettingsScreen(
              settings: store.settings,
              onSettingsChange: store.updateSettings,
              onBackClick: () => context.pop(),
              extraSections: [
                const SettingsSectionHeader(title: '帮助'),
                SettingsCard(
                  children: [
                    AppSettingsRow(
                      icon: Icons.tour_outlined,
                      title: '重新查看引导',
                      subtitle: '再看一次首次启动的功能介绍',
                      onClick: () => _replayOnboarding(context),
                    ),
                    AppSettingsRow(
                      icon: Icons.alarm_outlined,
                      title: '每日提醒',
                      subtitle: '设置每天提醒查看待办的时间',
                      onClick: () => context.push('/settings/reminders'),
                    ),
                  ],
                ),
              ],
            ),
          ),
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
    ],
  );
}

/// 打开设置页 —— 所有页面的设置入口都走这里，逻辑只有一份。
void openSettings(BuildContext context) => context.push('/settings');

/// 从设置页重看功能介绍：直接在当前页面上弹同一张 sheet。
///
/// 不复用 OnboardingGate：那个是「启动时按完成状态决定」的一次性闸门，
/// 这里用户主动要看，绕过状态判断、也不改完成标记，语义更清楚。
void _replayOnboarding(BuildContext context) {
  final onboarding = demoOnboardingFor(context);
  FeatureIntroSheet.show(
    context,
    title: onboarding.title,
    items: onboarding.items,
    appIcon: demoFeatureAppIcon,
  );
}
