import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

void main() {
  final now = DateTime(2026, 12, 22, 10, 0);

  BriefEntry entry(
    String id, {
    String? title,
    DateTime? startsAt,
    DateTime? endsAt,
    bool done = false,
  }) =>
      BriefEntry(
        id: id,
        title: title ?? id,
        startsAt: startsAt,
        endsAt: endsAt,
        done: done,
      );

  group('TodayBrief.from', () {
    test('只收今天的条目，明天的进不来', () {
      final brief = TodayBrief.from(
        [
          entry('今天', startsAt: DateTime(2026, 12, 22, 9, 0)),
          entry('明天', startsAt: DateTime(2026, 12, 23, 9, 0)),
          entry('昨天', startsAt: DateTime(2026, 12, 21, 9, 0)),
        ],
        now: now,
      );

      expect(brief.pendingCount, 1);
      expect(brief.upcoming.single.id, '今天');
    });

    test('没定时间的条目算今天的待办，排在有时间的后面', () {
      final brief = TodayBrief.from(
        [
          entry('没定时间'),
          entry('有時間', startsAt: DateTime(2026, 12, 22, 14, 0)),
        ],
        now: now,
      );

      expect(brief.pendingCount, 2);
      expect(brief.upcoming.map((e) => e.id), ['有時間', '没定时间']);
    });

    test('正在进行 = 有开始时间、已开始、有结束时间且没结束', () {
      final brief = TodayBrief.from(
        [
          entry('进行中',
              startsAt: DateTime(2026, 12, 22, 9, 0),
              endsAt: DateTime(2026, 12, 22, 11, 0)),
          // 已过点但没有结束时间 → 不算进行中，算待办。
          entry('已过点', startsAt: DateTime(2026, 12, 22, 8, 0)),
          // 还没开始。
          entry('未开始',
              startsAt: DateTime(2026, 12, 22, 14, 0),
              endsAt: DateTime(2026, 12, 22, 15, 0)),
        ],
        now: now,
      );

      expect(brief.ongoing.map((e) => e.id), ['进行中']);
      // 待办按开始时间升序：已过点的（8:00）排在未开始的（14:00）前面。
      expect(brief.upcoming.map((e) => e.id), ['已过点', '未开始']);
    });

    test('做完的不进待办，单独计数', () {
      final brief = TodayBrief.from(
        [
          entry('做完', startsAt: DateTime(2026, 12, 22, 9, 0), done: true),
          entry('没做', startsAt: DateTime(2026, 12, 22, 9, 0)),
        ],
        now: now,
      );

      expect(brief.doneCount, 1);
      expect(brief.pendingCount, 1);
      expect(brief.next?.id, '没做');
    });

    test('没事的时候 isEmpty', () {
      final brief = TodayBrief.from(const [], now: now);
      expect(brief.isEmpty, true);
      expect(brief.next, isNull);
    });
  });

  group('TodayBrief.clock', () {
    test('一律 24 小时制', () {
      expect(TodayBrief.clock(DateTime(2026, 12, 22, 9, 5)), '09:05');
      expect(TodayBrief.clock(DateTime(2026, 12, 22, 14, 0)), '14:00');
      expect(TodayBrief.clock(null), isNull);
    });
  });
}
