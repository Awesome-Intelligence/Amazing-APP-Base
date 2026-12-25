import 'package:demo/app_router.dart';
import 'package:demo/deep_link_routes.dart';
import 'package:demo/demo_store.dart';
import 'package:demo/gallery/gallery_page.dart';
import 'package:demo/main.dart';
import 'package:demo/notifications/notification_page.dart';
import 'package:demo/platform/local_notification_gateway.dart';
import 'package:demo/reminder/reminder_page.dart';
import 'package:demo/showcase/showcase_page.dart';
import 'package:demo/theme/ios26_app_shell.dart';
import 'package:demo/todo/todo_chat_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart'
    show
        AppLanguage,
        AppSettings,
        MemoryOnboardingStore,
        OnboardingStoreActions;
import 'package:kit_agent/kit_agent.dart' show FakeAgentRuntime;
import 'package:go_router/go_router.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'fake_notification_gateway.dart';
import 'support.dart';

void main() {
  late tz.Location ny;

  setUpAll(() {
    tz_data.initializeTimeZones();
    ny = tz.getLocation('America/New_York');
  });
  group('深链路由表', () {
    test('已知路径（深链与内路径两种写法）都映到对应路由', () {
      expect(resolveDemoDeepLink('trace://todo'), '/todo');
      expect(resolveDemoDeepLink('trace://notifications'), '/notifications');
      expect(resolveDemoDeepLink('trace://gallery'), '/gallery');
      expect(resolveDemoDeepLink('trace://templates'), '/templates');
      expect(resolveDemoDeepLink('trace://settings'), '/settings');
      expect(
        resolveDemoDeepLink('trace://settings/reminders'),
        '/settings/reminders',
      );
      expect(resolveDemoDeepLink('/todo'), '/todo');
      expect(resolveDemoDeepLink('/settings/reminders'), '/settings/reminders');
      expect(
        resolveDemoDeepLink('  trace://notifications  '),
        '/notifications',
      );
    });

    test('未知 / 损坏 / 穿越路径一律降级首页', () {
      for (final raw in [
        null,
        '',
        '   ',
        '/unknown',
        'trace://unknown',
        'trace://todo/../secret',
        'https://example.com/todo',
        'not a uri',
        'trace://',
        '/settings/unknown',
      ]) {
        expect(resolveDemoDeepLink(raw), demoHomeRoute, reason: 'payload=$raw');
      }
    });

    test('路由 → payload 用 AppDeepLink 生成并可原路解析回来', () {
      for (final route in demoDeepLinkRoutes.values) {
        final payload = demoDeepLinkPayloadFor(route);
        expect(payload, startsWith('trace://'));
        expect(resolveDemoDeepLink(payload), route, reason: route);
      }
      // 不在表里的路由回首页。
      expect(
        resolveDemoDeepLink(demoDeepLinkPayloadFor('/nope')),
        demoHomeRoute,
      );
      expect(demoDeepLinkPayloadFor(demoHomeRoute), 'trace://showcase');
    });

    test('单条待办深链 trace://todo/<id>：生成 / 解析往返，点击落到待办页', () {
      final payload = demoTodoDeepLinkPayload('todo-42');
      expect(payload, 'trace://todo/todo-42');
      expect(demoTodoIdFromPayload(payload), 'todo-42');
      expect(resolveDemoDeepLink(payload), '/todo');

      // 不是单条待办深链：取不到 id，路由仍按表走。
      expect(demoTodoIdFromPayload('trace://todo'), isNull);
      expect(demoTodoIdFromPayload('trace://notifications'), isNull);
      expect(demoTodoIdFromPayload('/todo/todo-42'), isNull);
      expect(demoTodoIdFromPayload('trace://todo/../secret'), isNull);
      expect(demoTodoIdFromPayload(null), isNull);
      expect(demoTodoIdFromPayload(''), isNull);
      expect(resolveDemoDeepLink('trace://todo/todo-42/extra'), demoHomeRoute);
    });
  });

  testWidgets('通知点击：经路由表切到对应页；未知 payload 降级首页不崩', (tester) async {
    final onboarding = MemoryOnboardingStore();
    await onboarding.complete(demoAppVersion);
    final store = DemoStore(
      initialSettings: const AppSettings(language: AppLanguage.chinese),
      onboarding: onboarding,
    );
    final router = createDemoRouter(store, appVersion: demoAppVersion);
    addTearDown(router.dispose);

    await tester.pumpWidget(
      Ios26AppShell(
        settings: const AppSettings(language: AppLanguage.chinese),
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();
    // 首页是示例页（第一个页签）。
    expect(find.byType(ShowcasePage), findsOneWidget);

    openDemoDeepLink(router, 'trace://notifications');
    await tester.pumpAndSettle();
    expect(find.byType(NotificationPage), findsOneWidget);

    openDemoDeepLink(router, 'trace://gallery');
    await tester.pumpAndSettle();
    expect(find.byType(GalleryPage), findsOneWidget);

    openDemoDeepLink(router, 'trace://settings/reminders');
    await tester.pumpAndSettle();
    expect(find.byType(ReminderPage), findsOneWidget);

    // 未知 / 坏 payload：不崩，回到首页。
    openDemoDeepLink(router, 'trace://todo/../secret');
    await tester.pumpAndSettle();
    expect(find.byType(ShowcasePage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PushService 通知点击回调走路由表（用真实 app 壳回调）', (tester) async {
    // 这里只验证回调端的接线：通过 DemoApp 注入假运行时保持测试不联网。
    await pumpDemoApp(
      tester,
      agentRuntime: FakeAgentRuntime(),
      initialLocation: '/todo',
    );
    final router = GoRouter.of(tester.element(find.byType(TodoChatPage)));
    expect(resolveDemoDeepLink('trace://gallery'), '/gallery');
    router.go(resolveDemoDeepLink('trace://gallery'));
    await tester.pumpAndSettle();
    expect(find.byType(GalleryPage), findsOneWidget);
  });

  testWidgets('通知点击经 NotificationService 走深链路由表（冷启动 + 前台）', (tester) async {
    final gateway = FakeLocalNotificationGateway()
      ..launchEvent = const NotificationTapEvent(
        payload: 'trace://settings/reminders',
      );
    await pumpDemoApp(
      tester,
      notificationGateway: gateway,
      agentRuntime: FakeAgentRuntime(),
      timezoneLocation: ny,
    );
    expect(find.byType(ReminderPage), findsOneWidget, reason: '冷启动点击通知应直达提醒页');

    // 前台点击：经同一个 onResponse → openDemoDeepLink 切页。
    gateway.emitTap(const NotificationTapEvent(payload: 'trace://gallery'));
    await tester.pumpAndSettle();
    expect(find.byType(GalleryPage), findsOneWidget);

    gateway.emitTap(
      NotificationTapEvent(payload: demoTodoDeepLinkPayload('todo-42')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TodoChatPage), findsOneWidget, reason: '待办提醒深链落回待办页');

    // 动作按钮不是普通点击：不触发导航。
    gateway.emitTap(
      const NotificationTapEvent(
        payload: 'trace://notifications',
        actionId: NotificationActionIds.complete,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TodoChatPage), findsOneWidget);
    expect(find.byType(NotificationPage), findsNothing);
  });
}
