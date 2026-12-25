import 'package:demo/demo_billing.dart';
import 'package:demo/dev/dev_tools_guard.dart';
import 'package:demo/dev/dev_tools_page.dart';
import 'package:demo/main.dart' show demoAppVersion;
import 'package:demo/settings/demo_settings_page.dart';
import 'package:demo/todo/todo_chat_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kit/kit.dart';
import 'package:material_ui/material_ui.dart' show ListView, Offset;

import 'support.dart';

void main() {
  test('devToolsVisible 守卫：debug 可见，release 不可见', () {
    expect(devToolsVisible(isDebug: true), isTrue);
    expect(devToolsVisible(isDebug: false), isFalse);
  });

  testWidgets('release 构建：设置页没有 Dev tools 入口，路由也不注册', (tester) async {
    await pumpDemoApp(
      tester,
      initialLocation: '/todo',
      isDebugBuild: false,
    );

    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();
    expect(find.byType(DemoSettingsPage), findsOneWidget);

    // 滚到底：确认不是懒加载没渲染，而是真的没这项。
    await tester.drag(find.byType(ListView).last, const Offset(0, -1200));
    await tester.pumpAndSettle();
    expect(find.text('Dev tools'), findsNothing);

    final router = GoRouter.of(
      tester.element(find.byType(DemoSettingsPage)),
    );
    final topLevelPaths = router.configuration.routes
        .whereType<GoRoute>()
        .map((r) => r.path)
        .toList();
    expect(topLevelPaths.contains('/dev-tools'), isFalse);
  });

  testWidgets('debug 构建：设置页进入 Dev tools，功能开关/假商店/清空数据/日志尾巴都可用', (
    tester,
  ) async {
    final logBuffer = KitLogBuffer();
    final billing = DemoBilling();
    final store = await pumpDemoApp(
      tester,
      initialLocation: '/todo',
      logBuffer: logBuffer,
      billing: billing,
    );
    final router = GoRouter.of(tester.element(find.byType(TodoChatPage)));
    final topLevelPaths = router.configuration.routes
        .whereType<GoRoute>()
        .map((r) => r.path)
        .toList();
    expect(topLevelPaths.contains('/dev-tools'), isTrue);

    await store.todos.add('待清空的待办');
    await store.notifications.add(title: '待清空通知', body: 'x');
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('Dev tools'),
      find.byType(ListView).last,
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dev tools'));
    await tester.pumpAndSettle();

    expect(find.byType(DevToolsPage), findsOneWidget);
    expect(find.text('环境 / 版本'), findsOneWidget);
    expect(find.text(demoAppVersion), findsOneWidget);

    // 假商店状态切换：档位走 MembershipManager.activate，购买结果切假商店场景。
    await tester.dragUntilVisible(
      find.text('假商店状态'),
      find.byType(ListView).last,
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('专业'));
    await tester.pumpAndSettle();
    expect(store.membership.plan.id, 'pro');

    await tester.tap(find.text('失败'));
    await tester.pumpAndSettle();
    expect(billing.outcome, FakeStoreOutcome.failed);

    // 日志尾巴：KitLog 统一出口 → buffer → 页面可见。
    KitLog.app.info('devtools-log-tail');
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('日志尾巴'),
      find.byType(ListView).last,
      const Offset(0, -250),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('devtools-log-tail'), findsOneWidget);

    // 清空数据：确认后业务状态与落盘一起清。
    await tester.dragUntilVisible(
      find.text('清空本地数据'),
      find.byType(ListView).last,
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('清空本地数据'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('清空'));
    await tester.pumpAndSettle();

    expect(await store.todos.list(), isEmpty);
    expect(await store.notifications.list(), isEmpty);
    expect(store.membership.plan.id, 'free');
    expect(billing.ownedProductId, isNull);
  });
}
