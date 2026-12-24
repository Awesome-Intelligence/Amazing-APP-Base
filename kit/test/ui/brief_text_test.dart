import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';

void main() {
  final now = DateTime(2026, 12, 22, 10, 0);
  final entries = [
    BriefEntry(
      id: 'a',
      title: '跑步',
      startsAt: DateTime(2026, 12, 22, 9, 0),
      endsAt: DateTime(2026, 12, 22, 11, 0),
    ),
    BriefEntry(
      id: 'b',
      title: '开会',
      startsAt: DateTime(2026, 12, 22, 14, 0),
    ),
    BriefEntry(
      id: 'c',
      title: '写周报',
      startsAt: DateTime(2026, 12, 22, 9, 0),
      done: true,
    ),
  ];

  group('todayBriefText', () {
    test('中文：现在 / 接下来 / 还剩 / 完成', () {
      final brief = TodayBrief.from(entries, now: now);
      expect(
        todayBriefText(brief, KitStrings.chinese),
        '现在：跑步 · 接下来 14:00 开会 · 今天还剩 2 件 · 今天完成 1 件',
      );
    });

    test('英文：同一份数据，换一套措辞', () {
      final brief = TodayBrief.from(entries, now: now);
      expect(
        todayBriefText(brief, KitStrings.english),
        'Now: 跑步 · Next 14:00 开会 · 2 left today · 1 done today',
      );
    });

    test('没事就一句人话，不是空串', () {
      final brief = TodayBrief.from(const [], now: now);
      expect(todayBriefText(brief, KitStrings.chinese), '今天没有安排');
      expect(todayBriefText(brief, KitStrings.english), 'Nothing scheduled today');
    });

    test('没定时间的条目直接报标题，不带时间', () {
      final brief = TodayBrief.from(
        [BriefEntry(id: 'a', title: '买牛奶')],
        now: now,
      );
      expect(
        todayBriefText(brief, KitStrings.chinese),
        '接下来 买牛奶 · 今天还剩 1 件',
      );
    });
  });
}
