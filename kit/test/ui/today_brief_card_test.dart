import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final now = DateTime(2026, 12, 22, 10, 0);
  final brief = TodayBrief.from(
    [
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
      const BriefEntry(id: 'c', title: '写周报'),
    ],
    now: now,
  );

  Future<void> pumpCard(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.chinese,
    ValueChanged<BriefEntry>? onEntryTap,
  }) async {
    await tester.pumpWidget(
      KitAppShell(
        settings: AppSettings(language: language),
        home: Scaffold(
          body: TodayBriefCard(brief: brief, onEntryTap: onEntryTap),
        ),
      ),
    );
  }

  testWidgets('卡片顶部是那句摘要，下面列出接下来几条', (tester) async {
    await pumpCard(tester);

    expect(find.text('现在：跑步 · 接下来 14:00 开会 · 今天还剩 3 件'), findsOneWidget);
    expect(find.text('14:00'), findsOneWidget);
    expect(find.text('开会'), findsOneWidget);
  });

  testWidgets('没定时间的条目显示「随时」', (tester) async {
    await pumpCard(tester);

    expect(find.text('随时'), findsOneWidget);
  });

  testWidgets('点条目回调带上那一条', (tester) async {
    BriefEntry? tapped;
    await pumpCard(tester, onEntryTap: (e) => tapped = e);

    await tester.tap(find.text('开会'));
    expect(tapped?.id, 'b');
  });

  testWidgets('切英文，摘要整句换掉', (tester) async {
    await pumpCard(tester, language: AppLanguage.english);

    expect(
      find.text('Now: 跑步 · Next 14:00 开会 · 3 left today'),
      findsOneWidget,
    );
    expect(find.text('Anytime'), findsOneWidget);
  });
}
