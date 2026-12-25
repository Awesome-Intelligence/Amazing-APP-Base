import 'package:demo/deep_link_routes.dart';
import 'package:demo/demo_store.dart';
import 'package:demo/platform/local_notification_gateway.dart';
import 'package:demo/platform/notification_service.dart';
import 'package:demo/platform/reminder_schedule_store.dart';
import 'package:demo/platform/reminder_service.dart';
import 'package:demo/todo/todo_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'fake_notification_gateway.dart';

void main() {
  late tz.Location ny;
  late DateTime fixedNow;

  setUpAll(() {
    tz_data.initializeTimeZones();
    ny = tz.getLocation('America/New_York');
    fixedNow = tz.TZDateTime(ny, 2026, 3, 7, 10, 0); // EST (UTC-5), DST 前一天
  });

  NotificationService buildService({
    required FakeLocalNotificationGateway gateway,
    required TodoStore todos,
    NotificationStore? notifications,
    ReminderSchedule? schedule,
    ReminderScheduleStore? scheduleStore,
    void Function(String? payload)? onOpenPayload,
    void Function()? onNotificationsChanged,
    DateTime? now,
  }) {
    return NotificationService(
      gateway: gateway,
      schedule: schedule ?? ReminderSchedule(),
      scheduleStore:
          scheduleStore ?? ReminderScheduleStore(MemoryStorageBackend()),
      todoStore: todos,
      notifications:
          notifications ?? NotificationStore(MemoryEntityStore(const JsonCodec())),
      onOpenPayload: onOpenPayload,
      onNotificationsChanged: onNotificationsChanged,
      now: () => now ?? fixedNow,
      location: ny,
    );
  }

  group('待办变更自动同步（不留孤儿通知）', () {
    test('新增 / 改期 / 完成 / 删除 / 撤销都自动取消或重排', () async {
      final gateway = FakeLocalNotificationGateway();
      final todos = TodoStore(MemoryEntityStore(const JsonCodec()));
      final service = buildService(
        gateway: gateway,
        todos: todos,
        schedule: ReminderSchedule(),
      );
      await service.start();

      final remindAt = fixedNow.add(const Duration(hours: 2));
      await todos.add('交周报', remindAt: remindAt);
      final todo = (await todos.list()).single;
      final id = ReminderService.todoNotificationId(todo.id);
      await service.reminders.settled;
      expect(gateway.scheduled.containsKey(id), isTrue, reason: '新增自动排上');

      final newTime = fixedNow.add(const Duration(hours: 4));
      await todos.reschedule(todo.id, newTime);
      await service.reminders.settled;
      expect(
        gateway.scheduled[id]!.scheduledAt.millisecondsSinceEpoch,
        newTime.millisecondsSinceEpoch,
        reason: '改期自动重排到新时间',
      );

      final done = await todos.complete(todo.id);
      await service.reminders.settled;
      expect(gateway.scheduled.containsKey(id), isFalse, reason: '完成自动取消');
      expect(gateway.pendingMap.containsKey(id), isFalse);

      await todos.undo.undo(done.undoToken!);
      await service.reminders.settled;
      expect(gateway.scheduled.containsKey(id), isTrue, reason: '撤销完成恢复提醒');
      expect(
        gateway.scheduled[id]!.scheduledAt.millisecondsSinceEpoch,
        newTime.millisecondsSinceEpoch,
      );

      final removed = await todos.remove(todo.id);
      await service.reminders.settled;
      expect(gateway.scheduled.containsKey(id), isFalse, reason: '删除自动取消');
      expect(gateway.pendingMap.containsKey(id), isFalse);

      await todos.undo.undo(removed.undoToken!);
      await service.reminders.settled;
      expect(gateway.scheduled.containsKey(id), isTrue, reason: '撤销删除恢复提醒');
      service.dispose();
    });

    test('取消单条待办提醒后对应通知被取消', () async {
      final gateway = FakeLocalNotificationGateway();
      final todos = TodoStore(MemoryEntityStore(const JsonCodec()));
      await todos.add('交周报', remindAt: fixedNow.add(const Duration(hours: 2)));
      final todo = (await todos.list()).single;
      final service = buildService(
        gateway: gateway,
        todos: todos,
        schedule: ReminderSchedule(),
      );
      await service.start();
      final id = ReminderService.todoNotificationId(todo.id);
      expect(gateway.scheduled.containsKey(id), isTrue);

      await todos.reschedule(todo.id, null);
      await service.reminders.settled;
      expect(gateway.scheduled.containsKey(id), isFalse);
      expect(gateway.pendingMap.containsKey(id), isFalse);
      service.dispose();
    });
  });

  group('点击与通知动作', () {
    test('普通点击把 payload 交给跳转回调；动作不走跳转', () async {
      final gateway = FakeLocalNotificationGateway();
      final opened = <String?>[];
      final service = buildService(
        gateway: gateway,
        todos: TodoStore(MemoryEntityStore(const JsonCodec())),
        onOpenPayload: opened.add,
      );
      await service.start();

      gateway.emitTap(const NotificationTapEvent(payload: 'trace://gallery'));
      expect(opened, ['trace://gallery']);

      gateway.emitTap(const NotificationTapEvent(
        payload: 'trace://todo',
        actionId: NotificationActionIds.complete,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(opened, ['trace://gallery'], reason: '动作不当作普通点击导航');
      service.dispose();
    });

    test('待办提醒点「完成」→ 标记完成并取消提醒通知', () async {
      final gateway = FakeLocalNotificationGateway();
      final todos = TodoStore(MemoryEntityStore(const JsonCodec()));
      await todos.add('交周报', remindAt: fixedNow.add(const Duration(hours: 2)));
      final todo = (await todos.list()).single;
      final service = buildService(
        gateway: gateway,
        todos: todos,
        schedule: ReminderSchedule(),
      );
      await service.start();
      final id = ReminderService.todoNotificationId(todo.id);
      expect(gateway.scheduled.containsKey(id), isTrue);

      gateway.emitTap(NotificationTapEvent(
        payload: demoTodoDeepLinkPayload(todo.id),
        actionId: NotificationActionIds.complete,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect((await todos.list()).single.done, isTrue);
      expect(gateway.scheduled.containsKey(id), isFalse);
      expect(gateway.pendingMap.containsKey(id), isFalse);
      service.dispose();
    });

    test('每日提醒点「完成」→ 写入一条站内消息并刷新', () async {
      final gateway = FakeLocalNotificationGateway();
      final notifications =
          NotificationStore(MemoryEntityStore(const JsonCodec()));
      var changed = 0;
      final service = buildService(
        gateway: gateway,
        todos: TodoStore(MemoryEntityStore(const JsonCodec())),
        notifications: notifications,
        onNotificationsChanged: () => changed++,
      );
      await service.start();

      gateway.emitTap(const NotificationTapEvent(
        payload: 'trace://todo',
        actionId: NotificationActionIds.complete,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final list = await notifications.list();
      expect(list.single.title, '每日提醒');
      expect(list.single.body, '今天的提醒已完成');
      expect(changed, 1);
      service.dispose();
    });

    test('待办提醒点「稍后提醒」→ 改期到 10 分钟后并重排', () async {
      final gateway = FakeLocalNotificationGateway();
      final todos = TodoStore(MemoryEntityStore(const JsonCodec()));
      await todos.add('交周报', remindAt: fixedNow.add(const Duration(hours: 2)));
      final todo = (await todos.list()).single;
      final service = buildService(
        gateway: gateway,
        todos: todos,
        schedule: ReminderSchedule(),
      );
      await service.start();

      gateway.emitTap(NotificationTapEvent(
        payload: demoTodoDeepLinkPayload(todo.id),
        actionId: NotificationActionIds.snooze,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final updated = (await todos.list()).single;
      expect(
        updated.remindAt!.millisecondsSinceEpoch,
        fixedNow.add(const Duration(minutes: 10)).millisecondsSinceEpoch,
      );
      final id = ReminderService.todoNotificationId(todo.id);
      expect(gateway.scheduled[id]!.scheduledAt.millisecondsSinceEpoch,
          updated.remindAt!.millisecondsSinceEpoch);
      service.dispose();
    });

    test('每日提醒点「稍后提醒」→ 排一条 10 分钟后的单次通知', () async {
      final gateway = FakeLocalNotificationGateway();
      final service = buildService(
        gateway: gateway,
        todos: TodoStore(MemoryEntityStore(const JsonCodec())),
        schedule: ReminderSchedule(),
      );
      await service.start();

      gateway.emitTap(const NotificationTapEvent(
        payload: 'trace://todo',
        actionId: NotificationActionIds.snooze,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final snooze = gateway.scheduled[ReminderService.snoozeId]!;
      expect(snooze.repeatDaily, isFalse);
      expect(snooze.payload, 'trace://todo');
      expect(
        snooze.scheduledAt.millisecondsSinceEpoch,
        fixedNow.add(const Duration(minutes: 10)).millisecondsSinceEpoch,
      );
      expect(snooze.actions, isNotEmpty);
      service.dispose();
    });
  });

  group('点击与通知动作（冷启动 / 边界）', () {
    test('冷启动点击带动作：同样接通待办完成并取消通知', () async {
      final gateway = FakeLocalNotificationGateway();
      final todos = TodoStore(MemoryEntityStore(const JsonCodec()));
      await todos.add('交周报', remindAt: fixedNow.add(const Duration(hours: 2)));
      final todo = (await todos.list()).single;
      final id = ReminderService.todoNotificationId(todo.id);
      gateway.launchEvent = NotificationTapEvent(
        payload: demoTodoDeepLinkPayload(todo.id),
        actionId: NotificationActionIds.complete,
      );

      final service = buildService(
        gateway: gateway,
        todos: todos,
        schedule: ReminderSchedule(),
      );
      await service.start();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await service.reminders.settled;

      expect((await todos.list()).single.done, isTrue);
      expect(gateway.scheduled.containsKey(id), isFalse);
      expect(gateway.pendingMap.containsKey(id), isFalse);
      service.dispose();
    });

    test('待办已删除后点「稍后提醒」：不生成孤儿稍后通知', () async {
      final gateway = FakeLocalNotificationGateway();
      final todos = TodoStore(MemoryEntityStore(const JsonCodec()));
      await todos.add('交周报', remindAt: fixedNow.add(const Duration(hours: 2)));
      final todo = (await todos.list()).single;
      final service = buildService(
        gateway: gateway,
        todos: todos,
        schedule: ReminderSchedule(),
      );
      await service.start();
      await todos.remove(todo.id);
      await service.reminders.settled;

      gateway.emitTap(NotificationTapEvent(
        payload: demoTodoDeepLinkPayload(todo.id),
        actionId: NotificationActionIds.snooze,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await service.reminders.settled;

      expect(gateway.scheduled.containsKey(ReminderService.snoozeId), isFalse);
      expect(gateway.scheduled, isEmpty);
      service.dispose();
    });

    test('自定义稍后时长同样作用于每日提醒', () async {
      final gateway = FakeLocalNotificationGateway();
      final service = NotificationService(
        gateway: gateway,
        schedule: ReminderSchedule(),
        scheduleStore: ReminderScheduleStore(MemoryStorageBackend()),
        todoStore: TodoStore(MemoryEntityStore(const JsonCodec())),
        notifications: NotificationStore(MemoryEntityStore(const JsonCodec())),
        now: () => fixedNow,
        location: ny,
        snoozeDuration: const Duration(minutes: 30),
      );
      await service.start();

      gateway.emitTap(const NotificationTapEvent(
        payload: 'trace://todo',
        actionId: NotificationActionIds.snooze,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await service.reminders.settled;

      expect(
        gateway.scheduled[ReminderService.snoozeId]!.scheduledAt
            .millisecondsSinceEpoch,
        fixedNow.add(const Duration(minutes: 30)).millisecondsSinceEpoch,
      );
      service.dispose();
    });
  });

  test('showSystem 的 payload 指向通知页，且可经路由表解析', () async {
    final gateway = FakeLocalNotificationGateway();
    final service = buildService(
      gateway: gateway,
      todos: TodoStore(MemoryEntityStore(const JsonCodec())),
    );
    await service.start();
    await service.showSystem(title: '助手回复完成', body: '好了');

    final shown = gateway.pendingMap.values.single;
    expect(shown.title, '助手回复完成');
    expect(shown.payload, demoDeepLinkPayloadFor('/notifications'));
    expect(resolveDemoDeepLink(shown.payload), '/notifications');
    service.dispose();
  });

  test('清空通知：真的从 NotificationStore 删掉并归零未读', () async {
    final entities = MemoryEntityStore(const JsonCodec());
    final store = DemoStore(
      notifications: NotificationStore(entities),
    );
    await store.notifications.add(title: '一', body: 'a');
    await store.notifications.add(title: '二', body: 'b');
    await store.reloadNotifications();
    expect(store.unread, 2);

    await store.clearNotifications();
    expect(store.items, isEmpty);
    expect(store.unread, 0);
    expect(await NotificationStore(entities).list(), isEmpty);
    store.dispose();
  });
}
