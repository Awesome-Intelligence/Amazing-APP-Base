/// 事件型通知规划器（纯 Dart 纯函数，不碰平台通知 API、不读时钟）。
///
/// 输入「要提醒的事件 + 当前时刻 + 已有排程 + 配额配置」，输出**应排程**与
/// **应撤销**两组。真正的系统通知调度（`flutter_local_notifications` 等）仍在
/// app 层；这里只决定「哪些通知该存在、什么时候触发、文案相对时间怎么说」。
///
/// 规则（口径集中在这一处，各入口不再自己算）：
/// - 硬事件（到期 / 逾期类）不受软事件限量约束；
/// - 软事件（失联 / 漏打卡类）受每日上限与冷却期约束；
/// - 完成 / 删除 / 改期导致条件消失 → 旧通知进入撤销组；
/// - 文案里的相对时间（今天 / 还有 X 天）按**触发时刻**算，不按排程时刻（[plan] 的 now）；
/// - 输出排序与 ID 都是确定性的：同输入同输出，不抖动；
/// - 总量受待发上限截断，硬事件优先保留。
library;

/// 事件类型：硬事件不被软事件限量挤掉。
enum NotificationEventKind {
  /// 到期 / 逾期这类用户明确约定了时间的事件。
  hard,

  /// 失联 / 漏打卡这类价值较低、可被限流的事件。
  soft,
}

/// 一个待规划的事件。业务侧把自己的条目（待办 / 打卡 / …）映射成它。
class NotificationEvent {
  const NotificationEvent({
    required this.id,
    required this.dueAt,
    this.triggerAt,
    this.kind = NotificationEventKind.hard,
    this.completed = false,
    this.templateParams = const {},
  });

  /// 业务侧稳定 ID。
  final String id;

  /// 到期时刻（文案相对时间以它为参照）。
  final DateTime dueAt;

  /// 实际触发时刻；不传时等于 [dueAt]。
  ///
  /// 允许早于 [dueAt]（例如提前一天提醒）：此时触发那天的文案要按
  /// 触发时刻算成「还有 1 天」，而不是排程时按 `now` 算出的「还有 3 天」。
  final DateTime? triggerAt;

  final NotificationEventKind kind;

  /// 完成 / 取消后条件消失：不再排程，旧通知撤销。
  final bool completed;

  /// 业务传入的文案模板参数（如 `{'title': '交周报'}`）。
  /// 规划时会把 `relativeDays` / `relative` 合并进去。
  final Map<String, Object?> templateParams;

  DateTime get effectiveTriggerAt => triggerAt ?? dueAt;
}

/// 已有排程里的一条通知（只保留规划需要的字段）。
class ExistingNotification {
  const ExistingNotification({
    required this.id,
    required this.eventId,
    required this.kind,
    required this.triggerAt,
  });

  /// 排程侧的通知 ID（通常由 [NotificationPlanner.notificationId] 生成）。
  final String id;

  /// 对应的事件 ID。
  final String eventId;

  final NotificationEventKind kind;

  final DateTime triggerAt;
}

/// 规划器输出的一条应排程通知。
class PlannedNotification {
  const PlannedNotification({
    required this.id,
    required this.eventId,
    required this.kind,
    required this.triggerAt,
    required this.dueAt,
    required this.daysUntilDue,
    required this.relativeLabel,
    required this.templateParams,
  });

  /// 确定性通知 ID：同事件 + 同触发/到期时刻 → 同 ID；改期 → 新 ID（旧 ID 进撤销组）。
  final String id;

  final String eventId;
  final NotificationEventKind kind;
  final DateTime triggerAt;
  final DateTime dueAt;

  /// `dueAt` 的日历日 - `triggerAt` 的日历日（0=今天，1=还有1天，-1=已逾期1天）。
  final int daysUntilDue;

  /// 相对时间文案：`今天` / `还有N天` / `已逾期N天`（按触发时刻计算）。
  final String relativeLabel;

  /// 合并后的文案模板参数（业务参数 + `relativeDays` + `relative`）。
  final Map<String, Object?> templateParams;

  @override
  bool operator ==(Object other) =>
      other is PlannedNotification &&
      other.id == id &&
      other.eventId == eventId &&
      other.kind == kind &&
      other.triggerAt == triggerAt &&
      other.dueAt == dueAt &&
      other.daysUntilDue == daysUntilDue &&
      other.relativeLabel == relativeLabel;

  @override
  int get hashCode => Object.hash(
        id,
        eventId,
        kind,
        triggerAt,
        dueAt,
        daysUntilDue,
        relativeLabel,
      );
}

/// 规划配置。
class NotificationPlannerConfig {
  const NotificationPlannerConfig({
    this.maxSoftPerDay = 3,
    this.softCooldown = const Duration(hours: 4),
    this.maxPending = 64,
  })  : assert(maxSoftPerDay >= 0),
        assert(maxPending >= 0);

  /// 软事件每个本地日历日最多排几条。
  final int maxSoftPerDay;

  /// 两条软事件通知之间至少间隔多久（全局冷却）。
  final Duration softCooldown;

  /// 系统待发通知上限（例如 iOS 的 64 条）；超出时硬事件优先保留。
  final int maxPending;
}

/// 规划结果。
class NotificationPlan {
  const NotificationPlan({required this.schedule, required this.revoke});

  /// 完整的目标排程（按 触发时刻 → 硬先于软 → ID 排序，确定性）。
  final List<PlannedNotification> schedule;

  /// 已有排程里不在目标排程中的通知 ID（完成 / 改期 / 删除 / 被上限截断）。
  final List<String> revoke;
}

/// 事件型通知规划器。纯函数：不读系统时钟，时间一律由参数传入。
class NotificationPlanner {
  const NotificationPlanner._();

  /// 生成确定性通知 ID：事件 ID + 触发时刻 + 到期时刻（毫秒）。
  ///
  /// 改期（触发或到期时刻变化）会自然得到新 ID，旧 ID 因不在目标排程里
  /// 自动进入 [NotificationPlan.revoke]。
  static String notificationId(String eventId, DateTime triggerAt, DateTime dueAt) =>
      '$eventId@${triggerAt.millisecondsSinceEpoch}:${dueAt.millisecondsSinceEpoch}';

  /// 规划一次排程。
  static NotificationPlan plan({
    required Iterable<NotificationEvent> events,
    required DateTime now,
    Iterable<ExistingNotification> existing = const [],
    NotificationPlannerConfig config = const NotificationPlannerConfig(),
  }) {
    final candidates = <PlannedNotification>[];
    for (final event in events) {
      // 完成 / 取消 → 条件消失，不进候选，旧通知会在下面被撤销。
      if (event.completed) continue;
      final triggerAt = event.effectiveTriggerAt;
      // 触发时刻已经过去的事件不补发（过期待办重启后不误发）。
      if (triggerAt.isBefore(now)) continue;
      candidates.add(_planEvent(event, triggerAt));
    }

    final hard = <PlannedNotification>[];
    final softCandidates = <PlannedNotification>[];
    for (final candidate in candidates) {
      if (candidate.kind == NotificationEventKind.hard) {
        hard.add(candidate);
      } else {
        softCandidates.add(candidate);
      }
    }
    hard.sort(_compare);
    softCandidates.sort(_compare);

    // 软事件：每日上限 + 冷却期。按确定顺序贪心，先到先得。
    final acceptedSoft = <PlannedNotification>[];
    final perDay = <int, int>{};
    for (final candidate in softCandidates) {
      final day = _dayKey(candidate.triggerAt);
      final used = perDay[day] ?? 0;
      if (used >= config.maxSoftPerDay) continue;
      if (_conflictsWithCooldown(candidate, acceptedSoft, config.softCooldown)) {
        continue;
      }
      acceptedSoft.add(candidate);
      perDay[day] = used + 1;
    }

    // 总量上限：硬事件优先保留，硬事件内部按时间先到先得。
    final selectedHard = hard.length > config.maxPending
        ? hard.sublist(0, config.maxPending)
        : hard;
    final remaining = config.maxPending - selectedHard.length;
    final selectedSoft = remaining <= 0
        ? const <PlannedNotification>[]
        : acceptedSoft.sublist(
            0,
            acceptedSoft.length > remaining ? remaining : acceptedSoft.length,
          );
    final schedule = <PlannedNotification>[...selectedHard, ...selectedSoft]
      ..sort(_compare);

    final desiredIds = {for (final item in schedule) item.id};
    final revoke = <String>{
      for (final item in existing)
        if (!desiredIds.contains(item.id)) item.id,
    }.toList()
      ..sort();

    return NotificationPlan(
      schedule: List.unmodifiable(schedule),
      revoke: List.unmodifiable(revoke),
    );
  }

  static PlannedNotification _planEvent(
    NotificationEvent event,
    DateTime triggerAt,
  ) {
    final days = _calendarDayDiff(triggerAt, event.dueAt);
    final label = _relativeLabel(days);
    return PlannedNotification(
      id: notificationId(event.id, triggerAt, event.dueAt),
      eventId: event.id,
      kind: event.kind,
      triggerAt: triggerAt,
      dueAt: event.dueAt,
      daysUntilDue: days,
      relativeLabel: label,
      // 计算出的相对时间放最后，保证不会被业务参数覆盖。
      templateParams: Map.unmodifiable({
        ...event.templateParams,
        'relativeDays': days,
        'relative': label,
      }),
    );
  }

  static bool _conflictsWithCooldown(
    PlannedNotification candidate,
    List<PlannedNotification> accepted,
    Duration cooldown,
  ) {
    if (cooldown <= Duration.zero) return false;
    for (final other in accepted) {
      final gap = candidate.triggerAt.difference(other.triggerAt).abs();
      if (gap < cooldown) return true;
    }
    return false;
  }

  /// 本地日历日差，用 UTC 日期做减法避免夏令时 23 小时被算成 0 天。
  static int _calendarDayDiff(DateTime triggerAt, DateTime dueAt) {
    final triggerDay =
        DateTime.utc(triggerAt.year, triggerAt.month, triggerAt.day);
    final dueDay = DateTime.utc(dueAt.year, dueAt.month, dueAt.day);
    return dueDay.difference(triggerDay).inDays;
  }

  static String _relativeLabel(int days) {
    if (days == 0) return '今天';
    if (days > 0) return '还有$days天';
    return '已逾期${-days}天';
  }

  static int _dayKey(DateTime at) => at.year * 10000 + at.month * 100 + at.day;

  static int _compare(PlannedNotification a, PlannedNotification b) {
    final byTime = a.triggerAt.compareTo(b.triggerAt);
    if (byTime != 0) return byTime;
    final byKind = a.kind.index.compareTo(b.kind.index);
    if (byKind != 0) return byKind;
    return a.id.compareTo(b.id);
  }
}
