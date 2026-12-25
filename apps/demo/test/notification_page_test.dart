import 'package:demo/notifications/notification_page.dart';
import 'package:demo/platform/local_notification_gateway.dart';
import 'package:demo/platform/notification_permission.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_notification_gateway.dart';

/// 通知页：空态 → 有条目 → 点开即已读 → 全部已读 → 清空 → 权限引导。
void main() {
  Future<void> pumpPage(
    WidgetTester tester, {
    required List<AppNotification> notifications,
    ValueChanged<AppNotification>? onOpen,
    VoidCallback? onMarkAll,
    VoidCallback? onClear,
    NotificationPermissionController? permission,
  }) async {
    await tester.pumpWidget(
      KitAppShell(
        settings: const AppSettings(language: AppLanguage.chinese),
        home: NotificationPage(
          notifications: notifications,
          onOpen: onOpen ?? (_) {},
          onMarkAll: onMarkAll ?? () {},
          onClear: onClear,
          permission: permission,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('没有通知时显示空态', (tester) async {
    await pumpPage(tester, notifications: const []);
    expect(find.text('暂无通知'), findsOneWidget);
  });

  testWidgets('有条目时渲染标题，点开回调、全部已读回调都通', (tester) async {
    AppNotification? opened;
    var markedAll = false;
    final n = AppNotification(
      id: '1',
      title: '助手回复完成',
      body: '内容',
      createdAt: DateTime(2026, 11, 19, 12),
    );

    await pumpPage(
      tester,
      notifications: [n],
      onOpen: (x) => opened = x,
      onMarkAll: () => markedAll = true,
    );

    expect(find.text('助手回复完成'), findsOneWidget);
    expect(find.text('内容'), findsOneWidget);

    await tester.tap(find.text('助手回复完成'));
    expect(opened?.id, '1');

    await tester.tap(find.text('全部已读'));
    expect(markedAll, isTrue);
  });

  testWidgets('有通知时可点「清空」', (tester) async {
    var cleared = false;
    final n = AppNotification(
      id: '1',
      title: '助手回复完成',
      body: '内容',
      createdAt: DateTime(2026, 11, 19, 12),
    );
    await pumpPage(
      tester,
      notifications: [n],
      onClear: () => cleared = true,
    );

    expect(find.text('清空'), findsOneWidget);
    await tester.tap(find.text('清空'));
    expect(cleared, isTrue);
  });

  testWidgets('未授权时页顶显示引导卡：进页面只查询不请求', (tester) async {
    final gateway = FakeLocalNotificationGateway()
      ..permission = NotificationPermissionStatus.notDetermined;
    final permission = NotificationPermissionController(gateway);
    addTearDown(permission.dispose);

    await pumpPage(
      tester,
      notifications: const [],
      permission: permission,
    );

    expect(gateway.checkPermissionCount, 1);
    expect(gateway.requestPermissionCount, 0);
    expect(find.text('还没有开启通知权限'), findsOneWidget);
    expect(find.text('开启通知'), findsOneWidget);
  });

  testWidgets('被拒时显示提示与「去系统设置」入口', (tester) async {
    final gateway = FakeLocalNotificationGateway()
      ..permission = NotificationPermissionStatus.denied;
    final permission = NotificationPermissionController(gateway);
    addTearDown(permission.dispose);

    await pumpPage(
      tester,
      notifications: const [],
      permission: permission,
    );

    expect(find.text('通知权限已被关闭'), findsOneWidget);
    await tester.tap(find.text('去系统设置'));
    await tester.pump();
    expect(gateway.openSettingsCount, 1);
  });

  testWidgets('已授权时不占地方（hideWhenGranted）', (tester) async {
    final gateway = FakeLocalNotificationGateway()
      ..permission = NotificationPermissionStatus.granted;
    final permission = NotificationPermissionController(gateway);
    addTearDown(permission.dispose);

    await pumpPage(
      tester,
      notifications: const [],
      permission: permission,
    );

    expect(gateway.checkPermissionCount, 1);
    expect(gateway.requestPermissionCount, 0);
    expect(find.text('通知权限已开启'), findsNothing);
    expect(find.text('还没有开启通知权限'), findsNothing);
  });
}
