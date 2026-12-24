/// 摘要里的一条条目 —— **不带业务语义**。
///
/// 底座不知道 app 的条目是待办、日程还是习惯打卡，只知道：
/// 有个标题、有（可能）开始和结束时间、有没有做完。
/// 业务层负责把自己的东西映射成 [BriefEntry]。
class BriefEntry {
  const BriefEntry({
    required this.id,
    required this.title,
    this.startsAt,
    this.endsAt,
    this.done = false,
  });

  /// 业务侧自己的 id（撤销、跳转都用它）。
  final String id;

  /// 一行标题。
  final String title;

  /// 开始时间；为 null 表示「今天要做，但没定几点」。
  final DateTime? startsAt;

  /// 结束时间；为 null 表示没有结束时间。
  final DateTime? endsAt;

  /// 做完了没有。
  final bool done;
}

/// 今日摘要 —— 「今天要做什么」的**一份**答案。
///
/// 为什么这是底座能力：这份摘要要被投影到很多地方 ——
/// 聊天首屏、通知正文、桌面小组件、锁屏实时活动、快捷指令的回答。
/// 每个入口各写一遍，几天后它们就会各说各话（时间格式不同、
/// 「接下来」的口径不同、有的漏了逾期的条目）。
/// 底座给**同一份数据**，措辞由 `kit_ui` 的 `todayBriefText` 统一出
/// （文案要本地化，而 `KitStrings` 住在 Flutter 层，纯 Dart 层引用不了）。
///
/// 口径（有意简化，写下来是为了各处一致）：
/// - 只有今天（本地日历日）的条目进摘要；
/// - 没有开始时间的条目算「今天的待办」，排在有时间条目的后面；
/// - 「正在进行」= 有开始时间、已开始、且有结束时间且还没结束；
/// - 已过点又没结束时间的条目**不算正在进行**，算待办（逾期也是待办）。
class TodayBrief {
  const TodayBrief({
    required this.now,
    this.ongoing = const [],
    this.upcoming = const [],
    this.doneCount = 0,
    this.pendingCount = 0,
  });

  /// 摘要的「现在」。
  final DateTime now;

  /// 正在进行的条目。
  final List<BriefEntry> ongoing;

  /// 接下来要做的条目（按开始时间升序，没定时间的排在最后）。
  final List<BriefEntry> upcoming;

  /// 今天已经做完的条数。
  final int doneCount;

  /// 今天还没做完的条数（含正在进行与接下来）。
  final int pendingCount;

  /// 接下来最近的一条；没有则 null。
  BriefEntry? get next => upcoming.isEmpty ? null : upcoming.first;

  /// 今天没事。
  bool get isEmpty => ongoing.isEmpty && upcoming.isEmpty && pendingCount == 0;

  /// 从条目流算出今天的摘要。
  ///
  /// [entries] 可以是全部条目（自己会筛出今天的），也可以已经是今天的 ——
  /// 两种都行，判定只看 [BriefEntry.startsAt]。
  static TodayBrief from(Iterable<BriefEntry> entries, {required DateTime now}) {
    final dayStart = DateTime(now.year, now.month, now.day);
    final dayEnd = DateTime(now.year, now.month, now.day + 1);

    final ongoing = <BriefEntry>[];
    final upcoming = <BriefEntry>[];
    var doneCount = 0;
    var pendingCount = 0;

    for (final entry in entries) {
      final startsAt = entry.startsAt;
      // 不在今天的条目不进摘要；没定时间的条目算今天的。
      if (startsAt != null &&
          (startsAt.isBefore(dayStart) || !startsAt.isBefore(dayEnd))) {
        continue;
      }
      if (entry.done) {
        doneCount++;
        continue;
      }
      pendingCount++;

      final endsAt = entry.endsAt;
      final isOngoing = startsAt != null &&
          !startsAt.isAfter(now) &&
          endsAt != null &&
          !endsAt.isBefore(now);
      if (isOngoing) {
        ongoing.add(entry);
        continue;
      }
      upcoming.add(entry);
    }

    upcoming.sort((a, b) {
      final sa = a.startsAt;
      final sb = b.startsAt;
      if (sa == null && sb == null) return a.id.compareTo(b.id);
      if (sa == null) return 1;
      if (sb == null) return -1;
      final byTime = sa.compareTo(sb);
      return byTime != 0 ? byTime : a.id.compareTo(b.id);
    });

    return TodayBrief(
      now: now,
      ongoing: List.unmodifiable(ongoing),
      upcoming: List.unmodifiable(upcoming),
      doneCount: doneCount,
      pendingCount: pendingCount,
    );
  }

  /// 条目的时间标签：「14:00」；没定时间返回 null（调用方自己给「随时」）。
  ///
  /// 一律 24 小时制：跨语言共用一份摘要，格式不一致比「不够本地化」更伤。
  static String? clock(DateTime? time) {
    if (time == null) return null;
    final hh = time.hour.toString().padLeft(2, '0');
    final mm = time.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}
