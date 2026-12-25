import 'dart:io';

import 'package:demo/demo_membership.dart';
import 'package:demo/demo_store.dart';
import 'package:demo/main.dart';
import 'package:demo/platform/app_storage.dart';
import 'package:demo/platform/reminder_schedule_store.dart';
import 'package:demo/todo/todo_chat_page.dart';
import 'package:demo/todo/todo_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_io.dart';
import 'package:kit/kit_ui.dart';
import 'package:kit_membership/membership.dart' as mship;
import 'package:material_ui/material_ui.dart';

/// 数据落盘往返：同一份存储重建 store 实例 = 杀掉 app 重开。
void main() {
  DemoStore storeOf(AppStorage storage, {AppSettings? settings}) => DemoStore(
    initialSettings: settings ?? const AppSettings(),
    onboarding: StorageBackedOnboardingStore(storage.onboarding),
    notifications: NotificationStore(storage.notifications),
    todos: TodoStore(storage.todos),
    membershipManager: mship.MembershipManager(
      catalog: demoPlanCatalog,
      store: mship.MembershipStore(storage.membership),
      usage: mship.UsageTracker(storage.membershipUsage),
    ),
  );

  group('往返恢复（内存后端，重建 store 实例模拟重启）', () {
    test('待办：新增 / 删除后新实例读回一致', () async {
      final storage = AppStorage.memory();

      final first = TodoStore(storage.todos);
      await first.add('周五交周报');
      await first.add('买牛奶');
      final second = TodoStore(storage.todos);
      expect((await second.list()).map((t) => t.title), ['周五交周报', '买牛奶']);

      final removed = (await second.list()).first;
      await second.remove(removed.id);
      final third = TodoStore(storage.todos);
      expect((await third.list()).map((t) => t.title), ['买牛奶']);
    });

    test('待办提醒时间：新增 / 改期 / 取消后新实例读回一致', () async {
      final storage = AppStorage.memory();
      final remindAt = DateTime(2026, 12, 26, 9, 30);

      final first = TodoStore(storage.todos);
      await first.add('交周报', remindAt: remindAt);
      final todo = (await first.list()).single;
      expect(todo.hasReminder, isTrue);

      final second = TodoStore(storage.todos);
      expect((await second.list()).single.remindAt, remindAt);

      final later = remindAt.add(const Duration(hours: 2));
      await second.reschedule(todo.id, later);
      expect((await TodoStore(storage.todos).list()).single.remindAt, later);

      await TodoStore(storage.todos).reschedule(todo.id, null);
      expect(
        (await TodoStore(storage.todos).list()).single.hasReminder,
        isFalse,
      );
    });

    test('提醒计划：保存 / 关闭开关后新实例读回一致', () async {
      final storage = AppStorage.memory();
      await ReminderScheduleStore(storage.reminders)
          .save(ReminderSchedule(minutesOfDay: [540, 1260])..enabled = false);

      final restored = await ReminderScheduleStore(storage.reminders).load();
      expect(restored.minutesOfDay, [540, 1260]);
      expect(restored.enabled, isFalse);
    });

    test('通知：未读 / 已读 / 清空后新实例状态一致', () async {
      final storage = AppStorage.memory();
      final first = NotificationStore(storage.notifications);
      final a = await first.add(
        title: '第一条',
        body: 'a',
        createdAt: DateTime(2026, 1, 1, 10),
      );
      await first.add(
        title: '第二条',
        body: 'b',
        createdAt: DateTime(2026, 1, 1, 12),
      );
      await first.markRead(a.id);

      final second = NotificationStore(storage.notifications);
      final list = await second.list();
      expect(list.map((n) => n.title), ['第二条', '第一条']);
      expect(list.last.read, isTrue);
      expect(await second.unreadCount(), 1);

      await second.markAllRead();
      final third = NotificationStore(storage.notifications);
      expect(await third.unreadCount(), 0);
      await third.remove(list.first.id);
      final fourth = NotificationStore(storage.notifications);
      expect((await fourth.list()).map((n) => n.title), ['第一条']);
    });

    test('引导：完成状态落盘，换版本重新需要引导', () async {
      final storage = AppStorage.memory();
      await StorageBackedOnboardingStore(storage.onboarding)
          .complete(demoAppVersion);

      final restored = await StorageBackedOnboardingStore(storage.onboarding)
          .load();
      expect(restored.isCompleted(demoAppVersion), isTrue);
      expect(restored.isCompleted('9.9.9'), isFalse);
    });

    test('会员：档位与额度计数落盘，新 manager refresh 后恢复', () async {
      final storage = AppStorage.memory();
      final first = storeOf(storage).membership;
      await first.refresh();
      expect(first.plan.id, 'free');
      await first.activate('premium');
      await first.consume('ai');
      first.dispose();

      final second = storeOf(storage).membership;
      await second.refresh();
      expect(second.plan.id, 'premium');
      expect(await second.remaining('ai'), 99);
      second.dispose();
    });
  });

  group('文件实现（FileEntityStore / FileStorageBackend）', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('demo_app_storage_');
    });

    tearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    AppStorage fileStorage() {
      String p(String name) => '${dir.path}${Platform.pathSeparator}$name';
      return AppStorage(
        todos: FileEntityStore(dir.path, const JsonCodec()),
        notifications: FileEntityStore(dir.path, const JsonCodec()),
        settings: FileStorageBackend(p('settings.json')),
        onboarding: FileStorageBackend(p('onboarding.json')),
        membership: MembershipStorageAdapter(
          FileStorageBackend(p('membership.json')),
        ),
        membershipUsage: MembershipStorageAdapter(
          FileStorageBackend(p('membership-usage.json')),
        ),
        chatHistory: FileStorageBackend(p('chat-history.json')),
        aiConsent: FileStorageBackend(p('ai-consent.json')),
        reminders: FileStorageBackend(p('reminders.json')),
        ratingPrompt: FileStorageBackend(p('rating-prompt.json')),
      );
    }

    test('各类数据都能在磁盘上往返', () async {
      final first = fileStorage();
      final remindAt = DateTime(2026, 12, 26, 9, 30);
      await TodoStore(first.todos).add('写周报', remindAt: remindAt);
      final n = await NotificationStore(first.notifications)
          .add(title: '助手回复完成', body: '好的');
      await NotificationStore(first.notifications).markRead(n.id);
      await StorageBackedOnboardingStore(first.onboarding)
          .complete(demoAppVersion);
      await ReminderScheduleStore(first.reminders)
          .save(ReminderSchedule(minutesOfDay: [540, 1260])..enabled = false);
      final membership = storeOf(first).membership;
      await membership.activate('pro');
      await membership.consume('ai');
      membership.dispose();

      // 全新一组 file store 指向同一个目录 = 杀掉进程重开。
      final second = fileStorage();
      final todo = (await TodoStore(second.todos).list()).single;
      expect(todo.title, '写周报');
      expect(todo.remindAt, remindAt);
      final notifications = await NotificationStore(second.notifications)
          .list();
      expect(notifications.single.title, '助手回复完成');
      expect(notifications.single.read, isTrue);
      expect(
        (await StorageBackedOnboardingStore(
          second.onboarding,
        ).load()).isCompleted(demoAppVersion),
        isTrue,
      );
      final schedule = await ReminderScheduleStore(second.reminders).load();
      expect(schedule.minutesOfDay, [540, 1260]);
      expect(schedule.enabled, isFalse);
      final restored = storeOf(second).membership;
      await restored.refresh();
      expect(restored.plan.id, 'pro');
      expect(await restored.remaining('ai'), 299);
      restored.dispose();
    });

    test('坏数据 / 字段类型不对：降级不崩', () async {
      final storage = fileStorage();

      // 待办：一个正常文件 + 一个坏 JSON 文件。
      await TodoStore(storage.todos).add('好待办');
      final todoDir = Directory('${dir.path}${Platform.pathSeparator}todos');
      await File('${todoDir.path}${Platform.pathSeparator}broken.json')
          .writeAsString('{not json');
      // 字段缺失 / 类型不对：宽松取值回默认，不崩。
      await File('${todoDir.path}${Platform.pathSeparator}weird.json')
          .writeAsString('{"id":"weird","fields":{"done":"not-a-bool"}}');
      final todos = await TodoStore(storage.todos).list();
      expect(todos.map((t) => t.title), containsAll(['好待办', '']));
      expect(todos.firstWhere((t) => t.id == 'weird').done, isFalse);

      // 通知：坏 JSON 文件被跳过。
      await NotificationStore(storage.notifications)
          .add(title: '好通知', body: '内容');
      final notifDir = Directory(
        '${dir.path}${Platform.pathSeparator}notifications',
      );
      await File('${notifDir.path}${Platform.pathSeparator}broken.json')
          .writeAsString('[{]');
      final notifications = await NotificationStore(storage.notifications)
          .list();
      expect(notifications.map((n) => n.title), ['好通知']);

      // 引导 / 会员：整份 JSON 坏了回默认值，不抛异常。
      await storage.onboarding.write('坏数据{{{');
      expect(
        (await StorageBackedOnboardingStore(
          storage.onboarding,
        ).load()).completedVersion,
        isNull,
      );
      await storage.membership.write('not json');
      await storage.membershipUsage.write('{"ai": "bad"}');
      final membership = storeOf(storage).membership;
      await membership.refresh();
      expect(membership.plan.id, 'free');
      expect(await membership.remaining('ai'), 3);
      membership.dispose();
    });
  });

  testWidgets('杀掉 app 重开：待办 / 引导 / 会员 / 通知都还在', (tester) async {
    final storage = AppStorage.memory();
    await StorageBackedOnboardingStore(storage.onboarding)
        .complete(demoAppVersion);

    // 第一次启动：添加一条待办。
    await tester.pumpWidget(
      DemoApp(
        store: storeOf(
          storage,
          settings: const AppSettings(language: AppLanguage.chinese),
        ),
        storage: storage,
        initialLocation: '/todo',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(FeatureIntroSheet), findsNothing);

    await tester.tap(find.text('添加待办'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(InputDialog),
        matching: find.byType(TextField),
      ),
      '重启后还在',
    );
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认')); // 捕获结果预览
    await tester.pumpAndSettle();
    expect(find.text('重启后还在'), findsOneWidget);

    // 第一次运行期间：加通知、买会员（走真实业务入口）。
    final firstStore = storeOf(storage);
    await firstStore.notifications.add(title: '持久通知', body: '内容');
    await firstStore.markAllRead(); // 不改变内容，只验证重读
    await firstStore.membership.activate('premium');

    // 杀掉 app：拆整棵树。
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    firstStore.dispose();

    // 第二次启动：全新 DemoStore，读同一份存储。
    final secondStore = storeOf(
      storage,
      settings: const AppSettings(language: AppLanguage.chinese),
    );
    await tester.pumpWidget(
      DemoApp(store: secondStore, storage: storage, initialLocation: '/todo'),
    );
    await tester.pumpAndSettle();

    expect(find.text('重启后还在'), findsOneWidget, reason: '待办应从磁盘恢复');
    expect(
      find.textContaining('剩 100 次'),
      findsOneWidget,
      reason: '会员档位应从磁盘恢复',
    );
    expect(
      find.byType(FeatureIntroSheet),
      findsNothing,
      reason: '引导完成状态应从磁盘恢复',
    );
    expect(secondStore.unread, 0, reason: '已读状态重启后应保留（未读归零）');
    expect(secondStore.items.single.read, isTrue);

    // 通知页不再有底栏入口（页签下线），走路由进。
    GoRouter.of(
      tester.element(find.byType(TodoChatPage)),
    ).go('/notifications');
    await tester.pumpAndSettle();
    expect(find.text('持久通知'), findsOneWidget, reason: '通知应从磁盘恢复');
  });
}
