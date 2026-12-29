import 'package:demo/i18n/demo_strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show AppLanguage, AppSettings, ThemeStyle;
import 'package:material_ui/material_ui.dart';

import 'support.dart';

/// demo 自有文案样板页（目录页 /catalog）四语言渲染与运行时切换。
void main() {
  test('DemoStrings 四语言齐全；英文不落中文；繁中只覆盖差异', () {
    final all = [
      DemoStrings.chinese,
      DemoStrings.traditionalChinese,
      DemoStrings.english,
      DemoStrings.japanese,
    ];
    for (final s in all) {
      final values = [
        s.catalogTitle,
        s.catalogIntro,
        s.settingsTooltip,
        s.catalogGalleryTitle,
        s.catalogGallerySubtitle,
        s.catalogRichDemoTitle,
        s.catalogRichDemoSubtitle,
        s.catalogTemplatesTitle,
        s.catalogTemplatesSubtitle,
        s.catalogMapTitle,
        s.catalogMapSubtitle,
      ];
      expect(values.every((v) => v.trim().isNotEmpty), isTrue);
    }

    final zh = DemoStrings.chinese;
    final hant = DemoStrings.traditionalChinese;
    final en = DemoStrings.english;
    final ja = DemoStrings.japanese;

    final han = RegExp(r'[㐀-䶿一-鿿]');
    final enValues = [
      en.catalogTitle,
      en.catalogIntro,
      en.settingsTooltip,
      en.catalogGalleryTitle,
      en.catalogGallerySubtitle,
      en.catalogRichDemoTitle,
      en.catalogRichDemoSubtitle,
      en.catalogTemplatesTitle,
      en.catalogTemplatesSubtitle,
      en.catalogMapTitle,
      en.catalogMapSubtitle,
    ];
    expect(enValues.any((v) => han.hasMatch(v)), isFalse);
    expect(en.catalogTitle, isNot(zh.catalogTitle));
    expect(ja.catalogTitle, isNot(zh.catalogTitle));
    expect(hant.catalogTitle, isNot(zh.catalogTitle));
    expect(hant.catalogMapTitle, '地圖');
    // 繁中没有覆盖的条目继承简中。
    expect(hant.catalogTemplatesSubtitle, isNot(zh.catalogTemplatesSubtitle));

    expect(DemoStrings.forLanguage(AppLanguage.system), DemoStrings.chinese);
    expect(DemoStrings.forLanguage(AppLanguage.english), DemoStrings.english);
    expect(
      DemoStrings.forLanguage(AppLanguage.traditionalChinese),
      DemoStrings.traditionalChinese,
    );
    expect(DemoStrings.forLanguage(AppLanguage.japanese), DemoStrings.japanese);
  });

  testWidgets('目录页四语言渲染（Header / 导语 / 四个入口）', (tester) async {
    final cases = <AppLanguage, DemoStrings>{
      AppLanguage.chinese: DemoStrings.chinese,
      AppLanguage.traditionalChinese: DemoStrings.traditionalChinese,
      AppLanguage.english: DemoStrings.english,
      AppLanguage.japanese: DemoStrings.japanese,
    };
    for (final entry in cases.entries) {
      final s = entry.value;
      // DemoApp 的 State 持有 store（late final），换语言场景之间要彻底卸载重建。
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await pumpDemoApp(
        tester,
        settings: AppSettings(
          themeStyle: ThemeStyle.ios26,
          language: entry.key,
        ),
        initialLocation: '/catalog',
      );
      expect(find.text(s.catalogTitle), findsWidgets, reason: '${entry.key}');
      expect(find.text(s.catalogIntro), findsOneWidget, reason: '${entry.key}');
      expect(find.text(s.catalogGalleryTitle), findsOneWidget);
      expect(find.text(s.catalogRichDemoTitle), findsOneWidget);
      expect(find.text(s.catalogTemplatesTitle), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text(s.catalogMapTitle),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(s.catalogMapTitle), findsOneWidget);
      expect(find.text(s.catalogMapSubtitle), findsOneWidget);
    }
  });

  testWidgets('运行时切语言：目录页文案立刻跟着变', (tester) async {
    final store = await pumpDemoApp(
      tester,
      settings: const AppSettings(
        themeStyle: ThemeStyle.ios26,
        language: AppLanguage.chinese,
      ),
      initialLocation: '/catalog',
    );
    expect(find.text(DemoStrings.chinese.catalogGalleryTitle), findsOneWidget);

    store.updateSettings(
      store.settings.copyWith(language: AppLanguage.english),
    );
    await tester.pumpAndSettle();
    expect(find.text(DemoStrings.english.catalogTitle), findsWidgets);
    expect(find.text(DemoStrings.english.catalogGalleryTitle), findsOneWidget);
    expect(find.text(DemoStrings.chinese.catalogGalleryTitle), findsNothing);

    store.updateSettings(
      store.settings.copyWith(language: AppLanguage.japanese),
    );
    await tester.pumpAndSettle();
    expect(find.text(DemoStrings.japanese.catalogTitle), findsWidgets);
    expect(find.text(DemoStrings.japanese.catalogMapTitle), findsOneWidget);
  });
}
