import 'package:demo/deep_link_routes.dart';
import 'package:demo/demo_store.dart';
import 'package:demo/main.dart';
import 'package:demo/platform/app_storage.dart';
import 'package:demo/platform/local_notification_gateway.dart';
import 'package:demo/platform/notification_permission.dart';
import 'package:demo/platform/notification_service.dart';
import 'package:demo/platform/reminder_schedule_store.dart';
import 'package:demo/platform/reminder_service.dart';
import 'package:demo/todo/todo_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:material_ui/material_ui.dart' show Icons;
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'fake_notification_gateway.dart';
import 'support.dart';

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
          notifications ??
          NotificationStore(MemoryEntityStore(const JsonCodec())),
      onOpenPayload: onOpenPayload,
      onNotificationsChanged: onNotificationsChanged,
      now: () => now ?? fixedNow,
      location: ny,
    );
  }

  group('通知权限', () {
    test('状态可查询、请求后更新、可打开系统设置', () async {
      final gateway = FakeLocalNotificationGateway()
        ..permission = NotificationPermissionStatus.denied;
      final controller = NotificationPermissionController(gateway);
      addTearDown(controller.dispose);

      var notified = 0;
      controller.addListener(() => notified++);

      await controller.refresh();
      expect(controller.status, NotificationPermissionStatus.denied);
      expect(controller.isDenied, isTrue);
      expect(gateway.requestPermissionCount, 0, reason: 'refresh 只查不请求');

      gateway.requestResult = NotificationPermissionStatus.granted;
      final requested = await controller.request();
      expect(requested, NotificationPermissionStatus.granted);
      expect(gateway.requestPermissionCount, 1);
      expect(controller.isGranted, isTrue);
      expect(notified, greaterThan(0));

      // 已授权后再调 request 不再打扰平台。
      expect(await controller.request(), NotificationPermissionStatus.granted);
      expect(gateway.requestPermissionCount, 1);

      expect(await controller.openSettings(), isTrue);
      expect(gateway.openSettingsCount, 1);
    });

    test('启动服务不会自动请求权限（用户主动开启时才请求）', () async {
      final gateway = FakeLocalNotificationGateway()
        ..permission = NotificationPermissionStatus.notDetermined;
      final service = buildService(
        gateway: gateway,
        todos: TodoStore(MemoryEntityStore(const JsonCodec())),
      );
      await service.start();
      expect(gateway.initialized, isTrue);
      expect(gateway.requestPermissionCount, 0);
      expect(gateway.checkPermissionCount, 1, reason: '只查询状态，不弹系统框');
      expect(
        service.permission.status,
        NotificationPermissionStatus.notDetermined,
      );
      service.dispose();
    });

    test('已授权时启动只刷新状态，不重复请求', () async {
      final gateway = FakeLocalNotificationGateway()
        ..permission = NotificationPermissionStatus.granted;
      final service = buildService(
        gateway: gateway,
        todos: TodoStore(MemoryEntityStore(const JsonCodec())),
      );
      await service.start();

      expect(service.permission.isGranted, isTrue);
      expect(gateway.requestPermissionCount, 0);
      service.dispose();
    });
  });

  group('提醒计划落盘', () {
    test('保存后可读回；坏 JSON / 版本不符回默认', () async {
      final backend = MemoryStorageBackend();
      final store = ReminderScheduleStore(backend);
      final schedule = ReminderSchedule(minutesOfDay: [540, 1260])
        ..enabled = false;
      await store.save(schedule);

      final restored = await store.load();
      expect(restored.enabled, isFalse);
      expect(restored.minutesOfDay, [540, 1260]);

      await backend.write('{坏数据');
      expect((await store.load()).minutesOfDay, isEmpty);
      await backend.write('{"version":999,"enabled":true,"minutes":[540]}');
      expect((await store.load()).minutesOfDay, isEmpty);
      expect((await store.load()).enabled, isTrue);
    });

    test('updateSchedule 保存并立即重排', () async {
      final gateway = FakeLocalNotificationGateway();
      final todos = TodoStore(MemoryEntityStore(const JsonCodec()));
      final backend = MemoryStorageBackend();
      final schedule = ReminderSchedule();
      final service = buildService(
        gateway: gateway,
        todos: todos,
        schedule: schedule,
        scheduleStore: ReminderScheduleStore(backend),
      );
      await service.start();

      expect(schedule.addTime(9, 0), isTrue);
      await service.updateSchedule();

      expect(backend.lastWritten, contains('"minutes":[540]'));
      expect(gateway.scheduled.keys, contains(1540));
      service.dispose();
    });
  });

  group('重启恢复', () {
    test('重启后从落盘计划重排未到期提醒；过期 / 已完成待办不误发', () async {
      final scheduleBackend = MemoryStorageBackend();
      final todoBackend = MemoryEntityStore(const JsonCodec());

      // 第一次运行：保存提醒计划，新增三类待办（未来 / 过期 / 已完成）。
      final firstSchedule = ReminderSchedule(minutesOfDay: [540]);
      await ReminderScheduleStore(scheduleBackend).save(firstSchedule);
      final firstTodos = TodoStore(todoBackend);
      await firstTodos.add(
        '未来的待办',
        remindAt: fixedNow.add(const Duration(hours: 2)),
      );
      await firstTodos.add(
        '过期的待办',
        remindAt: fixedNow.subtract(const Duration(minutes: 5)),
      );
      await firstTodos.add(
        '已完成的待办',
        remindAt: fixedNow.add(const Duration(hours: 3)),
      );
      final doneTodo = (await firstTodos.list()).firstWhere(
        (t) => t.title == '已完成的待办',
      );
      await firstTodos.complete(doneTodo.id);

      // 第二次运行：全新 store + service，指向同一份存储 = 杀掉 app 重开。
      final gateway = FakeLocalNotificationGateway();
      final restoredSchedule = await ReminderScheduleStore(scheduleBackend)
          .load();
      final service = NotificationService(
        gateway: gateway,
        schedule: restoredSchedule,
        scheduleStore: ReminderScheduleStore(scheduleBackend),
        todoStore: TodoStore(todoBackend),
        notifications: NotificationStore(MemoryEntityStore(const JsonCodec())),
        now: () => fixedNow,
        location: ny,
      );
      await service.start();

      final restoredTodos = await TodoStore(todoBackend).list();
      final futureTodo = restoredTodos.firstWhere((t) => t.title == '未来的待办');
      expect(
        futureTodo.remindAt!.millisecondsSinceEpoch,
        fixedNow.add(const Duration(hours: 2)).millisecondsSinceEpoch,
        reason: '待办提醒时间随实体落盘恢复',
      );
      expect(
        gateway.scheduled.keys,
        contains(ReminderService.dailyIdBase + 540),
        reason: '每日提醒从落盘计划恢复',
      );
      expect(
        gateway.scheduled.keys,
        contains(ReminderService.todoNotificationId(futureTodo.id)),
      );
      for (final t in restoredTodos) {
        final id = ReminderService.todoNotificationId(t.id);
        if (t.title == '未来的待办') continue;
        expect(
          gateway.scheduled.containsKey(id),
          isFalse,
          reason: '${t.title}不该被排程',
        );
        expect(gateway.pendingMap.containsKey(id), isFalse);
      }
      service.dispose();
    });

    test('重启后计划是关闭的：不排任何提醒', () async {
      final scheduleBackend = MemoryStorageBackend();
      await ReminderScheduleStore(scheduleBackend)
          .save(ReminderSchedule(minutesOfDay: [540])..enabled = false);
      final todoBackend = MemoryEntityStore(const JsonCodec());
      await TodoStore(todoBackend)
          .add('未来的待办', remindAt: fixedNow.add(const Duration(hours: 2)));

      final gateway = FakeLocalNotificationGateway();
      final service = NotificationService(
        gateway: gateway,
        schedule: await ReminderScheduleStore(scheduleBackend).load(),
        scheduleStore: ReminderScheduleStore(scheduleBackend),
        todoStore: TodoStore(todoBackend),
        notifications: NotificationStore(MemoryEntityStore(const JsonCodec())),
        now: () => fixedNow,
        location: ny,
      );
      await service.start();

      expect(gateway.scheduled, isEmpty);
      service.dispose();
    });

    testWidgets('DemoApp 从 AppStorage 恢复提醒计划并自动重排', (tester) async {
      final storage = AppStorage.memory();
      await ReminderScheduleStore(storage.reminders)
          .save(ReminderSchedule(minutesOfDay: [540]));
      await TodoStore(
        storage.todos,
      ).add('重启后的提醒', remindAt: DateTime.now().add(const Duration(hours: 2)));

      final onboarding = MemoryOnboardingStore();
      await onboarding.complete(demoAppVersion);
      final store = DemoStore(
        onboarding: onboarding,
        todos: TodoStore(storage.todos),
        notifications: NotificationStore(storage.notifications),
      );

      final gateway = FakeLocalNotificationGateway();
      await pumpDemoApp(
        tester,
        store: store,
        storage: storage,
        notificationGateway: gateway,
        timezoneLocation: ny,
        initialLocation: '/todo',
      );

      expect(
        gateway.scheduled.keys,
        contains(ReminderService.dailyIdBase + 540),
        reason: 'DemoApp 启动时应恢复 reminders.json 并重排',
      );
      expect(gateway.scheduled.length, 2, reason: '每日一条 + 待办一条');
    });

    testWidgets('通知动作完成待办：待办页列表跟着刷新', (tester) async {
      final storage = AppStorage.memory();
      final todoStore = TodoStore(storage.todos);
      await todoStore.add(
        '交周报',
        remindAt: DateTime.now().add(const Duration(hours: 2)),
      );
      final todo = (await todoStore.list()).single;
      final onboarding = MemoryOnboardingStore();
      await onboarding.complete(demoAppVersion);
      final store = DemoStore(
        onboarding: onboarding,
        todos: todoStore,
        notifications: NotificationStore(storage.notifications),
      );

      final gateway = FakeLocalNotificationGateway();
      await pumpDemoApp(
        tester,
        store: store,
        storage: storage,
        notificationGateway: gateway,
        timezoneLocation: ny,
        initialLocation: '/todo',
      );
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);

      gateway.emitTap(
        NotificationTapEvent(
          payload: demoTodoDeepLinkPayload(todo.id),
          actionId: NotificationActionIds.complete,
        ),
      );
      await tester.pumpAndSettle();

      expect((await todoStore.list()).single.done, isTrue);
      expect(
        iconAny([
          Icons.check_circle,
          Icons.check_circle_sharp,
          Icons.check_circle_outlined,
        ]),
        findsOneWidget,
        reason: '通知动作改了数据，待办页列表要跟着刷新',
      );
    });
  });

  group('时区 / DST', () {
    test('同一天还没到 → 今天；过了 → 明天', () {
      final before = tz.TZDateTime(ny, 2026, 3, 7, 8, 0);
      final sameDay = ReminderService.nextDailyOccurrence(ny, before, 9 * 60);
      expect(sameDay.day, 7);
      expect(sameDay.hour, 9);
      expect(sameDay.timeZoneOffset, const Duration(hours: -5));

      final after = tz.TZDateTime(ny, 2026, 3, 7, 10, 0);
      final tomorrow = ReminderService.nextDailyOccurrence(ny, after, 9 * 60);
      expect(tomorrow.day, 8);
      expect(tomorrow.hour, 9);
      // 3/8 凌晨 DST 开始：09:00 应是 EDT（-4），不是按 24h 加出来的 10:00。
      expect(tomorrow.timeZoneOffset, const Duration(hours: -4));
    });

    test('夏令时结束那天也保持本地 09:00（EST -5）', () {
      final before = tz.TZDateTime(ny, 2026, 10, 31, 10, 0); // EDT -4
      final next = ReminderService.nextDailyOccurrence(ny, before, 9 * 60);
      expect(next.month, 11);
      expect(next.day, 1);
      expect(next.hour, 9);
      expect(next.timeZoneOffset, const Duration(hours: -5));
    });
  });

  group('调度可靠性', () {
    test('每日 + 单条待办提醒都排上；payload 走深链；带动作按钮', () async {
      final gateway = FakeLocalNotificationGateway();
      final todos = TodoStore(MemoryEntityStore(const JsonCodec()));
      final added = await todos.add(
        '交周报',
        remindAt: fixedNow.add(const Duration(hours: 2)),
      );
      expect(added.text, '已添加：交周报');
      final todo = (await todos.list()).single;

      final service = buildService(
        gateway: gateway,
        todos: todos,
        schedule: ReminderSchedule(minutesOfDay: [540]),
      );
      await service.start();

      final daily = gateway.scheduled[1540]!;
      expect(daily.repeatDaily, isTrue);
      // 每日提醒落在首页（示例页）。
      expect(daily.payload, 'trace://showcase');
      expect(daily.scheduledAt.day, 8, reason: '10:00 已过 09:00，排到明天');
      expect(daily.scheduledAt.hour, 9);
      expect(daily.scheduledAt.timeZoneOffset, const Duration(hours: -4));
      expect(daily.actions.map((a) => a.id), [
        NotificationActionIds.complete,
        NotificationActionIds.snooze,
      ]);
      expect(daily.exact, isTrue);

      final todoReq =
          gateway.scheduled[ReminderService.todoNotificationId(todo.id)]!;
      expect(todoReq.repeatDaily, isFalse);
      expect(todoReq.body, '交周报 · 今天');
      expect(todoReq.payload, demoTodoDeepLinkPayload(todo.id));
      expect(
        todoReq.scheduledAt.millisecondsSinceEpoch,
        todo.remindAt!.millisecondsSinceEpoch,
      );
      expect(todoReq.exact, isTrue);
      service.dispose();
    });

    test('Android 精确闹钟不可用时降级为非精确', () async {
      final gateway = FakeLocalNotificationGateway()..exactAllowed = false;
      final todos = TodoStore(MemoryEntityStore(const JsonCodec()));
      await todos.add('交周报', remindAt: fixedNow.add(const Duration(hours: 2)));
      final service = buildService(
        gateway: gateway,
        todos: todos,
        schedule: ReminderSchedule(minutesOfDay: [540]),
      );
      await service.start();

      expect(service.reminders.lastScheduledExact, isFalse);
      expect(gateway.scheduled.values, isNotEmpty);
      expect(gateway.scheduled.values.every((r) => !r.exact), isTrue);
      service.dispose();
    });

    test('待办完成 / 删除 / 改期后取消旧通知并重排，不留幽灵', () async {
      final gateway = FakeLocalNotificationGateway();
      final todos = TodoStore(MemoryEntityStore(const JsonCodec()));
      final service = buildService(
        gateway: gateway,
        todos: todos,
        schedule: ReminderSchedule(minutesOfDay: [540]),
      );
      await service.start();

      final remindAt = fixedNow.add(const Duration(hours: 2));
      await todos.add('交周报', remindAt: remindAt);
      final todo = (await todos.list()).single;
      final todoId = ReminderService.todoNotificationId(todo.id);
      await service.reschedule(); // 等自动排程队列跑完
      expect(gateway.scheduled.keys, contains(todoId));

      // 改期：旧时间被取消，新时间排上。
      final newTime = fixedNow.add(const Duration(hours: 3));
      await todos.reschedule(todo.id, newTime);
      await service.reschedule();
      expect(gateway.canceledIds, contains(todoId));
      expect(
        gateway.scheduled[todoId]!.scheduledAt.millisecondsSinceEpoch,
        newTime.millisecondsSinceEpoch,
      );

      // 完成：待办完成通知被取消，不再排。
      await todos.complete(todo.id);
      await service.reschedule();
      expect(gateway.scheduled.containsKey(todoId), isFalse);
      expect(gateway.pendingMap.containsKey(todoId), isFalse);
      service.dispose();

      // 删除：有提醒的待办删掉后也没有残留通知。
      final gateway2 = FakeLocalNotificationGateway();
      final todos2 = TodoStore(MemoryEntityStore(const JsonCodec()));
      final service2 = buildService(
        gateway: gateway2,
        todos: todos2,
        schedule: ReminderSchedule(),
      );
      await service2.start();
      await todos2.add('买牛奶', remindAt: fixedNow.add(const Duration(hours: 1)));
      final todo2 = (await todos2.list()).single;
      final id2 = ReminderService.todoNotificationId(todo2.id);
      await service2.reschedule();
      expect(gateway2.scheduled.containsKey(id2), isTrue);
      await todos2.remove(todo2.id);
      await service2.reschedule();
      expect(gateway2.scheduled.containsKey(id2), isFalse);
      expect(gateway2.pendingMap.containsKey(id2), isFalse);
      service2.dispose();
    });

    test('重排只取消自己 ID 区间的旧通知，不动别人的', () async {
      final gateway = FakeLocalNotificationGateway();
      gateway.pendingMap[1540] = const PendingNotification(id: 1540);
      gateway.pendingMap[ReminderService.todoIdBase + 7] = PendingNotification(
        id: ReminderService.todoIdBase + 7,
      );
      gateway.pendingMap[42] = const PendingNotification(id: 42);
      final service = buildService(
        gateway: gateway,
        todos: TodoStore(MemoryEntityStore(const JsonCodec())),
        schedule: ReminderSchedule(minutesOfDay: [1260]), // 21:00
      );
      await service.start();

      expect(
        gateway.canceledIds,
        containsAll([1540, ReminderService.todoIdBase + 7]),
      );
      expect(gateway.canceledIds, isNot(contains(42)));
      expect(gateway.pendingMap.containsKey(42), isTrue);
      expect(gateway.scheduled.keys, contains(1000 + 1260));
      service.dispose();
    });

    test('关闭总开关：取消每日 / 待办 / 稍后提醒', () async {
      final gateway = FakeLocalNotificationGateway();
      final schedule = ReminderSchedule(minutesOfDay: [540]);
      final service = buildService(
        gateway: gateway,
        todos: TodoStore(MemoryEntityStore(const JsonCodec())),
        schedule: schedule,
      );
      await service.start();
      await service.reminders.snoozeDaily('trace://todo');
      expect(gateway.scheduled.keys, contains(ReminderService.snoozeId));

      schedule.enabled = false;
      await service.updateSchedule();
      expect(gateway.scheduled, isEmpty);
      expect(gateway.pendingMap.values.where((p) => p.id == 1540), isEmpty);
      service.dispose();
    });
  });
}
