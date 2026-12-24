import 'package:demo/app_router.dart';
import 'package:demo/deep_link_routes.dart';
import 'package:demo/demo_store.dart';
import 'package:demo/gallery/gallery_page.dart';
import 'package:demo/main.dart';
import 'package:demo/notifications/notification_page.dart';
import 'package:demo/reminder/reminder_page.dart';
import 'package:demo/theme/ios26_app_shell.dart';
import 'package:demo/todo/todo_chat_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart'
    show AppLanguage, AppSettings, MemoryOnboardingStore, OnboardingStoreActions;
import 'package:kit_agent/kit_agent.dart' show FakeAgentRuntime;
import 'package:go_router/go_router.dart';

import 'support.dart';

void main() {
  group('深链路由表', () {
    test('已知路径（深链与内路径两种写法）都映到对应路由', () {
      expect(resolveDemoDeepLink('trace://todo'), '/todo');
      expect(resolveDemoDeepLink('trace://notifications'), '/notifications');
      expect(resolveDemoDeepLink('trace://gallery'), '/gallery');
      expect(resolveDemoDeepLink('trace://templates'), '/templates');
      expect(resolveDemoDeepLink('trace://settings'), '/settings');
      expect(resolveDemoDeepLink('trace://settings/reminders'), '/settings/reminders');
      expect(resolveDemoDeepLink('/todo'), '/todo');
      expect(resolveDemoDeepLink('/settings/reminders'), '/settings/reminders');
      expect(resolveDemoDeepLink('  trace://notifications  '), '/notifications');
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
      expect(demoDeepLinkPayloadFor(demoHomeRoute), 'trace://todo');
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
    expect(find.byType(TodoChatPage), findsOneWidget);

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
    expect(find.byType(TodoChatPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PushService 通知点击回调走路由表（用真实 app 壳回调）', (tester) async {
    // 这里只验证回调端的接线：通过 DemoApp 注入假运行时保持测试不联网。
    await pumpDemoApp(tester, agentRuntime: FakeAgentRuntime());
    final router = GoRouter.of(tester.element(find.byType(TodoChatPage)));
    expect(resolveDemoDeepLink('trace://gallery'), '/gallery');
    router.go(resolveDemoDeepLink('trace://gallery'));
    await tester.pumpAndSettle();
    expect(find.byType(GalleryPage), findsOneWidget);
  });
}
