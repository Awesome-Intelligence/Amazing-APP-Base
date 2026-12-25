import 'package:demo/platform/local_notification_gateway.dart';
import 'package:demo/platform/notification_permission.dart';
import 'package:demo/reminder/reminder_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_notification_gateway.dart';
import 'support.dart';

/// 提醒页上的通知权限：状态可见、被拒有系统设置引导、用户主动时才请求。
void main() {
  Future<NotificationPermissionController> pumpPage(
    WidgetTester tester, {
    required FakeLocalNotificationGateway gateway,
    required ReminderSchedule schedule,
    VoidCallback? onChanged,
  }) async {
    final permission = NotificationPermissionController(gateway);
    addTearDown(permission.dispose);
    await tester.pumpWidget(
      KitApp(
        home: ReminderPage(
          schedule: schedule,
          permission: permission,
          onChanged: onChanged ?? () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    return permission;
  }

  testWidgets('打开页面只查询状态，不自动请求权限', (tester) async {
    final gateway = FakeLocalNotificationGateway()
      ..permission = NotificationPermissionStatus.notDetermined;
    final permission = await pumpPage(
      tester,
      gateway: gateway,
      schedule: ReminderSchedule(),
    );

    expect(permission.status, NotificationPermissionStatus.notDetermined);
    expect(gateway.checkPermissionCount, 1);
    expect(gateway.requestPermissionCount, 0);
    expect(find.text('还没有开启通知权限'), findsOneWidget);
    expect(find.text('开启通知'), findsOneWidget);
  });

  testWidgets('被拒：明确提示 + 去系统设置按钮', (tester) async {
    final gateway = FakeLocalNotificationGateway()
      ..permission = NotificationPermissionStatus.denied
      ..requestResult = NotificationPermissionStatus.denied;
    final permission = await pumpPage(
      tester,
      gateway: gateway,
      schedule: ReminderSchedule(),
    );

    expect(permission.isDenied, isTrue);
    expect(find.text('通知权限已被关闭'), findsOneWidget);
    expect(find.textContaining('到系统设置'), findsOneWidget);

    await tester.tap(find.text('去系统设置'));
    await tester.pump();
    expect(gateway.openSettingsCount, 1);

    await tester.tap(find.text('重新授权'));
    await tester.pumpAndSettle();
    expect(gateway.requestPermissionCount, 1);
    expect(find.text('通知权限已被关闭'), findsOneWidget, reason: '仍被拒应保持提示');
  });

  testWidgets('重新授权成功：状态变已开启并触发重排', (tester) async {
    final gateway = FakeLocalNotificationGateway()
      ..permission = NotificationPermissionStatus.denied
      ..requestResult = NotificationPermissionStatus.granted;
    var changed = 0;
    final permission = await pumpPage(
      tester,
      gateway: gateway,
      schedule: ReminderSchedule(),
      onChanged: () => changed++,
    );

    await tester.tap(find.text('重新授权'));
    await tester.pumpAndSettle();

    expect(permission.isGranted, isTrue);
    expect(find.text('通知权限已开启'), findsOneWidget);
    expect(changed, greaterThan(0), reason: '授权后要重新排程');
  });

  testWidgets('用户主动开启每日提醒时才请求权限', (tester) async {
    final gateway = FakeLocalNotificationGateway()
      ..permission = NotificationPermissionStatus.notDetermined
      ..requestResult = NotificationPermissionStatus.granted;
    final schedule = ReminderSchedule();
    final permission = await pumpPage(
      tester,
      gateway: gateway,
      schedule: schedule,
    );
    expect(gateway.requestPermissionCount, 0);

    // 先关掉再打开（整行可点）—— 打开时请求权限。
    await tester.tap(find.byType(ToggleRow));
    await tester.pumpAndSettle();
    expect(schedule.enabled, isFalse);
    await tester.tap(find.byType(ToggleRow));
    await tester.pumpAndSettle();

    expect(schedule.enabled, isTrue);
    expect(gateway.requestPermissionCount, 1);
    expect(permission.isGranted, isTrue);
  });

  testWidgets('已授权：显示已开启、没有「开启通知」按钮、切开关不重复请求', (tester) async {
    final gateway = FakeLocalNotificationGateway()
      ..permission = NotificationPermissionStatus.granted;
    final schedule = ReminderSchedule();
    final permission = await pumpPage(
      tester,
      gateway: gateway,
      schedule: schedule,
    );

    expect(permission.isGranted, isTrue);
    expect(find.text('通知权限已开启'), findsOneWidget);
    expect(find.text('开启通知'), findsNothing);

    // 关掉再打开总开关：已授权不该再弹请求。
    await tester.tap(find.byType(ToggleRow));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ToggleRow));
    await tester.pumpAndSettle();
    expect(gateway.requestPermissionCount, 0, reason: '已授权不重复打扰');
  });

  testWidgets('从系统设置返回：只重新查询权限状态，不自动请求', (tester) async {
    final gateway = FakeLocalNotificationGateway()
      ..permission = NotificationPermissionStatus.notDetermined;
    await pumpDemoApp(tester, notificationGateway: gateway);
    final before = gateway.checkPermissionCount;
    expect(gateway.requestPermissionCount, 0);

    // 模拟用户去系统设置打开通知后回到 app。
    gateway.permission = NotificationPermissionStatus.granted;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(
      gateway.checkPermissionCount,
      greaterThan(before),
      reason: '回到前台应重新查询权限状态',
    );
    expect(gateway.requestPermissionCount, 0, reason: '查询不弹系统框');
  });
}
