import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

void main() {
  final now = DateTime(2026, 12, 1, 8, 0);

  NotificationEvent hard(
    String id,
    DateTime at, {
    bool completed = false,
    Map<String, Object?> params = const {},
  }) =>
      NotificationEvent(
        id: id,
        dueAt: at,
        kind: NotificationEventKind.hard,
        completed: completed,
        templateParams: params,
      );

  NotificationEvent soft(
    String id,
    DateTime at, {
    bool completed = false,
  }) =>
      NotificationEvent(
        id: id,
        dueAt: at,
        kind: NotificationEventKind.soft,
        completed: completed,
      );

  ExistingNotification existingOf(PlannedNotification p) => ExistingNotification(
        id: p.id,
        eventId: p.eventId,
        kind: p.kind,
        triggerAt: p.triggerAt,
      );

  group('硬 / 软分级', () {
    test('硬事件不受软限量约束；软上限为 0 时硬事件照常排', () {
      final plan = NotificationPlanner.plan(
        events: [
          hard('h1', DateTime(2026, 12, 2, 9)),
          hard('h2', DateTime(2026, 12, 2, 10)),
          soft('s1', DateTime(2026, 12, 2, 11)),
        ],
        now: now,
        config: const NotificationPlannerConfig(
          maxSoftPerDay: 0,
          softCooldown: Duration(hours: 24),
        ),
      );

      expect(plan.schedule.map((p) => p.eventId), ['h1', 'h2']);
      expect(
        plan.schedule.every((p) => p.kind == NotificationEventKind.hard),
        isTrue,
      );
    });
  });

  group('软事件每日上限 + 冷却', () {
    test('每日上限：同一天多余的软事件被丢弃', () {
      final plan = NotificationPlanner.plan(
        events: [
          soft('s1', DateTime(2026, 12, 2, 9)),
          soft('s2', DateTime(2026, 12, 2, 10)),
          soft('s3', DateTime(2026, 12, 2, 11)),
          soft('s4', DateTime(2026, 12, 3, 9)),
        ],
        now: now,
        config: const NotificationPlannerConfig(
          maxSoftPerDay: 2,
          softCooldown: Duration.zero,
        ),
      );

      expect(plan.schedule.map((p) => p.eventId), ['s1', 's2', 's4']);
    });

    test('冷却期：间隔不足的软事件被跳过，跨过冷却期后恢复', () {
      final plan = NotificationPlanner.plan(
        events: [
          soft('s1', DateTime(2026, 12, 2, 9)),
          soft('s2', DateTime(2026, 12, 2, 10)),
          soft('s3', DateTime(2026, 12, 2, 11)),
          soft('s4', DateTime(2026, 12, 2, 13)),
        ],
        now: now,
        config: const NotificationPlannerConfig(
          maxSoftPerDay: 10,
          softCooldown: Duration(hours: 2),
        ),
      );

      // 9:00 收下；10:00 距 9:00 只有 1h → 跳过；11:00 刚好 2h → 收下；
      // 13:00 距 11:00 2h → 收下。
      expect(plan.schedule.map((p) => p.eventId), ['s1', 's3', 's4']);
    });

    test('硬事件不参与冷却，也不会被软事件的冷却挤掉', () {
      final plan = NotificationPlanner.plan(
        events: [
          soft('s1', DateTime(2026, 12, 2, 9)),
          hard('h1', DateTime(2026, 12, 2, 9, 30)),
          soft('s2', DateTime(2026, 12, 2, 9, 45)),
        ],
        now: now,
        config: const NotificationPlannerConfig(
          maxSoftPerDay: 10,
          softCooldown: Duration(hours: 2),
        ),
      );

      expect(plan.schedule.map((p) => p.eventId), ['s1', 'h1']);
    });
  });

  group('条件消失 → 旧通知撤销', () {
    test('完成事件不排程，旧通知进撤销组', () {
      final old = NotificationPlanner.plan(
        events: [hard('h1', DateTime(2026, 12, 2, 9))],
        now: now,
      ).schedule.single;

      final plan = NotificationPlanner.plan(
        events: [hard('h1', DateTime(2026, 12, 2, 9), completed: true)],
        now: now,
        existing: [existingOf(old)],
      );

      expect(plan.schedule, isEmpty);
      expect(plan.revoke, [old.id]);
    });

    test('改期产生新 ID：新通知应排程，旧通知进撤销组', () {
      final oldTime = DateTime(2026, 12, 2, 9);
      final newTime = DateTime(2026, 12, 2, 15);
      final old = NotificationPlanner.plan(
        events: [hard('h1', oldTime)],
        now: now,
      ).schedule.single;

      final plan = NotificationPlanner.plan(
        events: [hard('h1', newTime)],
        now: now,
        existing: [existingOf(old)],
      );

      expect(plan.revoke, [old.id]);
      final next = plan.schedule.single;
      expect(next.id, isNot(old.id));
      expect(next.triggerAt, newTime);
    });

    test('删除事件（events 里消失）也撤销旧通知', () {
      final old = NotificationPlanner.plan(
        events: [hard('h1', DateTime(2026, 12, 2, 9))],
        now: now,
      ).schedule.single;

      final plan = NotificationPlanner.plan(
        events: const [],
        now: now,
        existing: [existingOf(old)],
      );

      expect(plan.schedule, isEmpty);
      expect(plan.revoke, [old.id]);
    });

    test('未变化的已有通知不被撤销', () {
      final planned = NotificationPlanner.plan(
        events: [hard('h1', DateTime(2026, 12, 2, 9))],
        now: now,
      ).schedule.single;

      final plan = NotificationPlanner.plan(
        events: [hard('h1', DateTime(2026, 12, 2, 9))],
        now: now,
        existing: [existingOf(planned)],
      );

      expect(plan.revoke, isEmpty);
      expect(plan.schedule.single.id, planned.id);
    });

    test('触发时刻已过去的事件不补发，旧通知撤销', () {
      final past = NotificationPlanner.plan(
        events: [hard('h1', DateTime(2026, 12, 2, 9))],
        now: now,
      ).schedule.single;

      final plan = NotificationPlanner.plan(
        events: [hard('h1', DateTime(2026, 12, 2, 9))],
        now: DateTime(2026, 12, 2, 10),
        existing: [existingOf(past)],
      );

      expect(plan.schedule, isEmpty);
      expect(plan.revoke, [past.id]);
    });
  });

  group('文案相对时间按触发时刻计算', () {
    test('提前触发：还有 N 天按触发时刻算，不按排程时刻算', () {
      final due = DateTime(2027, 1, 5, 10);
      final trigger = DateTime(2027, 1, 3, 9);
      final event = NotificationEvent(
        id: 'h1',
        dueAt: due,
        triggerAt: trigger,
        templateParams: const {'title': '交周报'},
      );

      // 排程时刻离到期还有 35 天，但触发时刻离到期还有 2 天 → 文案应是还有2天。
      final early = NotificationPlanner.plan(
        events: [event],
        now: DateTime(2026, 12, 1, 8),
      ).schedule.single;
      expect(early.triggerAt, trigger);
      expect(early.daysUntilDue, 2);
      expect(early.relativeLabel, '还有2天');
      expect(early.templateParams['title'], '交周报');
      expect(early.templateParams['relativeDays'], 2);
      expect(early.templateParams['relative'], '还有2天');

      // 换一个排程时刻，结果不变（说明不是按 now 算的）。
      final later = NotificationPlanner.plan(
        events: [event],
        now: DateTime(2027, 1, 1, 8),
      ).schedule.single;
      expect(later.relativeLabel, '还有2天');
    });

    test('触发当天 → 今天；触发晚于到期 → 已逾期 N 天', () {
      final due = DateTime(2027, 1, 5, 10);
      final today = NotificationPlanner.plan(
        events: [
          NotificationEvent(
            id: 'a',
            dueAt: due,
            triggerAt: DateTime(2027, 1, 5, 8),
          ),
          NotificationEvent(
            id: 'b',
            dueAt: due,
            triggerAt: DateTime(2027, 1, 6, 8),
          ),
        ],
        now: now,
      ).schedule;

      expect(today.firstWhere((p) => p.eventId == 'a').relativeLabel, '今天');
      expect(today.firstWhere((p) => p.eventId == 'b').relativeLabel, '已逾期1天');
    });
  });

  group('确定性排序与上限截断', () {
    test('同输入同输出；输入顺序打乱也得到同样顺序', () {
      final events = [
        soft('s', DateTime(2026, 12, 2, 9)),
        hard('b', DateTime(2026, 12, 2, 9)),
        hard('a', DateTime(2026, 12, 2, 9)),
        hard('c', DateTime(2026, 12, 2, 8)),
      ];
      final first = NotificationPlanner.plan(events: events, now: now);
      final second = NotificationPlanner.plan(
        events: events.reversed.toList(),
        now: now,
      );

      expect(
        first.schedule.map((p) => p.eventId).toList(),
        ['c', 'a', 'b', 's'],
        reason: '按触发时刻 → 同一时刻硬先于软 → ID 排序',
      );
      expect(
        second.schedule.map((p) => p.id).toList(),
        first.schedule.map((p) => p.id).toList(),
      );
    });

    test('撤销组也排序且去重', () {
      final plan = NotificationPlanner.plan(
        events: const [],
        now: now,
        existing: [
          ExistingNotification(
            id: 'z',
            eventId: 'z',
            kind: NotificationEventKind.hard,
            triggerAt: now,
          ),
          ExistingNotification(
            id: 'a',
            eventId: 'a',
            kind: NotificationEventKind.hard,
            triggerAt: now,
          ),
          ExistingNotification(
            id: 'a',
            eventId: 'a',
            kind: NotificationEventKind.hard,
            triggerAt: now,
          ),
        ],
      );

      expect(plan.revoke, ['a', 'z']);
    });

    test('上限截断：硬事件优先保留，软事件先被挤掉', () {
      final events = [
        soft('s1', DateTime(2026, 12, 2, 8)),
        soft('s2', DateTime(2026, 12, 2, 9)),
        soft('s3', DateTime(2026, 12, 2, 10)),
        hard('h1', DateTime(2026, 12, 2, 11)),
        hard('h2', DateTime(2026, 12, 2, 12)),
      ];
      final plan = NotificationPlanner.plan(
        events: events,
        now: now,
        config: const NotificationPlannerConfig(
          maxPending: 3,
          maxSoftPerDay: 10,
          softCooldown: Duration.zero,
        ),
      );

      expect(plan.schedule.map((p) => p.eventId).toList(), ['s1', 'h1', 'h2']);
      expect(
        plan.schedule.where((p) => p.kind == NotificationEventKind.hard).length,
        2,
        reason: '硬事件全部保留',
      );
    });

    test('硬事件本身超过上限：按触发时刻保留最早的', () {
      final plan = NotificationPlanner.plan(
        events: [
          hard('late', DateTime(2026, 12, 2, 12)),
          hard('early', DateTime(2026, 12, 2, 8)),
          hard('mid', DateTime(2026, 12, 2, 10)),
        ],
        now: now,
        config: const NotificationPlannerConfig(maxPending: 2),
      );

      expect(plan.schedule.map((p) => p.eventId), ['early', 'mid']);
    });

    test('被上限截掉的已有通知进撤销组（总量不超限）', () {
      final oldA = NotificationPlanner.plan(
        events: [hard('a', DateTime(2026, 12, 2, 8))],
        now: now,
      ).schedule.single;
      final oldB = NotificationPlanner.plan(
        events: [hard('b', DateTime(2026, 12, 2, 9))],
        now: now,
      ).schedule.single;

      final plan = NotificationPlanner.plan(
        events: [
          hard('a', DateTime(2026, 12, 2, 8)),
          hard('b', DateTime(2026, 12, 2, 9)),
        ],
        now: now,
        existing: [existingOf(oldA), existingOf(oldB)],
        config: const NotificationPlannerConfig(maxPending: 1),
      );

      expect(plan.schedule.map((p) => p.eventId), ['a']);
      expect(plan.revoke, [oldB.id]);
    });
  });

  test('notificationId 确定性且改期会变', () {
    final due = DateTime(2026, 12, 2, 9);
    expect(
      NotificationPlanner.notificationId('x', due, due),
      NotificationPlanner.notificationId('x', due, due),
    );
    expect(
      NotificationPlanner.notificationId('x', due, due),
      isNot(NotificationPlanner.notificationId(
        'x',
        due.add(const Duration(minutes: 1)),
        due.add(const Duration(minutes: 1)),
      )),
    );
  });
}
