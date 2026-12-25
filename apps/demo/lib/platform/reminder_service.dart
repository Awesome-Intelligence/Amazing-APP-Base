import 'dart:async';

import 'package:flutter/services.dart';
import 'package:kit/kit.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../deep_link_routes.dart';
import '../todo/todo_store.dart';
import 'local_notification_gateway.dart';
import 'reminder_schedule_store.dart';

/// 提醒调度（**app 层** —— 平台能力归 app，见 `rules/KIT-NOTES.md` 〇.k）。
///
/// 计划本身（时间点 / 去重 / 撤销 / 序列化）在 kit 的 [ReminderSchedule]；
/// 事件型通知（待办到期 / 逾期）先经 kit 的 [NotificationPlanner] 规划出
/// 应排程 / 应撤销两组，这里只负责翻译成系统通知（经 [LocalNotificationGateway]）。
/// 每日固定提醒仍按 [ReminderSchedule] 直接排，不走规划器。
///
/// 这里负责：
/// - 把每日时间点和规划出的待办通知翻译成系统通知；
/// - 每次重排取消规划器标出的撤销项，待办完成 / 删除 / 改期后自动取消或重排，
///   不留幽灵通知；
/// - 时区用 IANA 位置算下一次触发时间（日期按日历推进，跨 DST 不偏移）；
/// - Android 精确闹钟权限不可用时降级为 `inexactAllowWhileIdle`。
class ReminderService {
  ReminderService({
    required this.gateway,
    required this.schedule,
    required this.store,
    required this.todoStore,
    DateTime Function()? now,
    tz.Location? initialLocation,
  })  : _now = now ?? DateTime.now,
        _location = initialLocation;

  /// 每日提醒 ID 区间：`1000 + 当天分钟数`（0..1439），与时间点一一对应。
  static const int dailyIdBase = 1000;
  static const int dailyIdSpan = 24 * 60;

  /// 单条待办提醒 ID 区间：`10000 + 稳定哈希(id) % 1_000_000`。
  static const int todoIdBase = 10000;
  static const int todoIdSpan = 1000000;

  /// 每日提醒「稍后提醒」的一次性通知 ID（同时只有一个）。
  static const int snoozeId = 3000;

  static const Duration defaultSnooze = Duration(minutes: 10);

  final LocalNotificationGateway gateway;
  final ReminderSchedule schedule;
  final ReminderScheduleStore store;
  final TodoStore todoStore;
  final DateTime Function() _now;
  tz.Location? _location;
  bool _tzReady = false;
  bool _lastScheduledExact = false;

  /// 平台通知 ID → 上一次规划出的逻辑 ID（含触发时刻）。
  ///
  /// 系统待发通知只有数字 ID / 文案，不知道旧触发时刻；记住上一次规划的逻辑 ID，
  /// 改期时规划器才能把旧通知放进撤销组并真的取消掉。
  final Map<int, String> _lastLogicalIdByPlatformId = {};

  /// 最近一次重排是否用了精确闹钟（false = 已降级为非精确）。
  bool get lastScheduledExact => _lastScheduledExact;

  Future<void> _queue = Future<void>.value();

  Future<void> _enqueue(Future<void> Function() job) {
    _queue = _queue.then((_) async {
      try {
        await job();
      } catch (e) {
        KitLog.app.warning('提醒调度失败：${KitLog.redact(e.toString())}');
      }
    });
    return _queue;
  }

  /// 等已排队的调度任务跑完（测试用）。
  Future<void> get settled => _queue;

  /// 初始化时区数据库并解析本地 IANA 时区。
  Future<void> ensureReady() async {
    if (_tzReady) return;
    tz_data.initializeTimeZones();
    _location ??= await resolveDeviceLocation();
    _tzReady = true;
  }

  tz.Location get location => _location!;

  /// 当前本地时区位置（默认用原生通道取 IANA 标识；失败时按当前偏移/缩写匹配）。
  static Future<tz.Location> resolveDeviceLocation({DateTime? now}) async {
    try {
      const channel = MethodChannel('demo/timezone');
      final name = await channel.invokeMethod<String>('getLocalTimezone');
      if (name != null && name.trim().isNotEmpty) {
        return tz.getLocation(name.trim());
      }
    } catch (_) {
      // 测试 / 未实现通道的平台：走下面的兜底匹配。
    }
    return _bestEffortLocation(now ?? DateTime.now());
  }

  static tz.Location _bestEffortLocation(DateTime localNow) {
    final millis = localNow.millisecondsSinceEpoch;
    final offset = localNow.timeZoneOffset.inMilliseconds;
    final abbr = localNow.timeZoneName.toUpperCase();
    tz.Location? sameOffset;
    for (final loc in tz.timeZoneDatabase.locations.values) {
      final z = loc.timeZone(millis);
      if (z.offset.inMilliseconds != offset) continue;
      if (z.abbreviation.toUpperCase() == abbr) return loc;
      sameOffset ??= loc;
    }
    return sameOffset ?? tz.UTC;
  }

  /// 下一条每日提醒的触发时刻。
  ///
  /// 用日历字段推进（`day + 1`）而不是 `+ Duration(days: 1)` ——
  /// 夏令时切换那天 24 小时会变成 23 / 25 小时，绝对时长会把提醒偏一个小时。
  static tz.TZDateTime nextDailyOccurrence(
    tz.Location location,
    DateTime now,
    int minutesOfDay,
  ) {
    final localNow = tz.TZDateTime.from(now, location);
    final hour = minutesOfDay ~/ 60;
    final minute = minutesOfDay % 60;
    var at = tz.TZDateTime(
      location,
      localNow.year,
      localNow.month,
      localNow.day,
      hour,
      minute,
    );
    if (!at.isAfter(localNow)) {
      at = tz.TZDateTime(
        location,
        localNow.year,
        localNow.month,
        localNow.day + 1,
        hour,
        minute,
      );
    }
    return at;
  }

  /// 待办 id → 稳定的通知 ID（FNV-1a 32 位；同一个 id 每次得到同一个值）。
  static int todoNotificationId(String todoId) =>
      todoIdBase + (_fnv1a(todoId) % todoIdSpan);

  static int _fnv1a(String input) {
    var hash = 0x811c9dc5;
    for (final unit in input.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash;
  }

  static bool _isDailyId(int id) =>
      id >= dailyIdBase && id < dailyIdBase + dailyIdSpan;

  static bool _isTodoId(int id) => id >= todoIdBase && id < todoIdBase + todoIdSpan;

  Future<bool> _canScheduleExact() async {
    try {
      return await gateway.canScheduleExact();
    } catch (_) {
      return false;
    }
  }

  /// 保存计划并重排。
  Future<void> updateSchedule() async {
    await store.save(schedule);
    await reschedule();
  }

  /// 按当前计划重建系统通知（先取消自己的旧通知，再排新的）。
  Future<void> reschedule() => _enqueue(_rescheduleNow);

  Future<void> _rescheduleNow() async {
    await ensureReady();
    final pending = await gateway.pending();
    for (final p in pending) {
      if (_isDailyId(p.id)) {
        await gateway.cancel(p.id);
      }
    }
    if (!schedule.enabled) {
      // 关掉总开关时连待办提醒和「稍后提醒」一起取消。
      for (final p in pending) {
        if (_isTodoId(p.id)) await gateway.cancel(p.id);
      }
      _lastLogicalIdByPlatformId.clear();
      await gateway.cancel(snoozeId);
      return;
    }

    final exact = await _canScheduleExact();
    _lastScheduledExact = exact;
    final now = _now();

    for (final minutes in schedule.minutesOfDay) {
      await gateway.zonedSchedule(
        ScheduledNotificationRequest(
          id: dailyIdBase + minutes,
          title: '待办助手',
          body: '记得看看今天的待办',
          payload: demoDeepLinkPayloadFor(demoHomeRoute),
          scheduledAt: nextDailyOccurrence(location, now, minutes),
          repeatDaily: true,
          exact: exact,
          actions: demoNotificationActions,
          channelId: 'daily_reminder',
          channelName: '每日提醒',
          channelDescription: '每天定时提醒查看待办',
        ),
      );
    }

    // 待办到期 / 逾期：全部映射成硬事件交给规划器，投递仍走这里。
    final todos = await todoStore.list();
    final todoById = {for (final todo in todos) todo.id: todo};
    final events = <NotificationEvent>[
      for (final todo in todos)
        if (todo.remindAt != null)
          NotificationEvent(
            id: todo.id,
            dueAt: todo.remindAt!,
            triggerAt: todo.remindAt!,
            kind: NotificationEventKind.hard,
            completed: todo.done,
            templateParams: {'title': todo.title},
          ),
    ];
    final existing = <ExistingNotification>[];
    final platformIdByExistingId = <String, int>{};
    for (final p in pending) {
      if (!_isTodoId(p.id)) continue;
      final todoId = demoTodoIdFromPayload(p.payload);
      final todo = todoId == null ? null : todoById[todoId];
      var logicalId = _lastLogicalIdByPlatformId[p.id];
      if (logicalId == null && todo != null && todo.remindAt != null) {
        logicalId = NotificationPlanner.notificationId(
          todo.id,
          todo.remindAt!,
          todo.remindAt!,
        );
      }
      final existingId = logicalId ?? 'legacy:${p.id}';
      platformIdByExistingId[existingId] = p.id;
      existing.add(ExistingNotification(
        id: existingId,
        eventId: todoId ?? '',
        kind: NotificationEventKind.hard,
        triggerAt: todo?.remindAt ?? now,
      ));
    }

    final plan = NotificationPlanner.plan(
      events: events,
      now: now,
      existing: existing,
    );

    for (final revokedId in plan.revoke) {
      final platformId = platformIdByExistingId[revokedId] ??
          _platformIdForLogicalId(revokedId);
      await gateway.cancel(platformId);
    }

    final nextLogicalIds = <int, String>{};
    for (final planned in plan.schedule) {
      final platformId = todoNotificationId(planned.eventId);
      final title = planned.templateParams['title'] as String? ?? planned.eventId;
      await gateway.zonedSchedule(
        ScheduledNotificationRequest(
          id: platformId,
          title: '待办提醒',
          // 相对时间按触发时刻由规划器算好（今天 / 还有 N 天），不按排程时刻。
          body: '$title · ${planned.relativeLabel}',
          payload: demoTodoDeepLinkPayload(planned.eventId),
          scheduledAt: tz.TZDateTime.from(planned.triggerAt, location),
          repeatDaily: false,
          exact: exact,
          actions: demoNotificationActions,
          channelId: 'todo_reminder',
          channelName: '待办提醒',
          channelDescription: '单个待办的定时提醒',
        ),
      );
      nextLogicalIds[platformId] = planned.id;
    }
    _lastLogicalIdByPlatformId
      ..clear()
      ..addAll(nextLogicalIds);
  }

  /// 撤销项只有逻辑 ID 时的兜底：ID 格式是 `eventId@triggerMs:dueMs`。
  static int _platformIdForLogicalId(String logicalId) {
    final at = logicalId.indexOf('@');
    final eventId = at < 0 ? logicalId : logicalId.substring(0, at);
    return todoNotificationId(eventId);
  }

  /// 每日提醒「稍后提醒」：排一条 N 分钟后的单次通知（payload / 动作保持一致）。
  Future<void> snoozeDaily(String? payload, {Duration? duration}) async {
    await _enqueue(() async {
      await ensureReady();
      final at = tz.TZDateTime.from(
        _now().add(duration ?? defaultSnooze),
        location,
      );
      final exact = await _canScheduleExact();
      await gateway.zonedSchedule(
        ScheduledNotificationRequest(
          id: snoozeId,
          title: '待办助手',
          body: '记得看看今天的待办',
          payload: payload ?? demoDeepLinkPayloadFor(demoHomeRoute),
          scheduledAt: at,
          repeatDaily: false,
          exact: exact,
          actions: demoNotificationActions,
          channelId: 'daily_reminder',
          channelName: '每日提醒',
          channelDescription: '每天定时提醒查看待办',
        ),
      );
    });
  }
}
