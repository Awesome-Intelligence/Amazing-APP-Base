import 'package:demo/onboarding/demo_onboarding.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show AppLanguage;

/// 欢迎页文案必须对得上 demo 真有的能力，四种语言同步。
void main() {
  test('四种语言都有标题和四条功能介绍', () {
    for (final language in [
      AppLanguage.chinese,
      AppLanguage.traditionalChinese,
      AppLanguage.english,
      AppLanguage.japanese,
    ]) {
      final content = demoOnboardingForLanguage(language);
      expect(content.title.trim(), isNotEmpty, reason: '$language 缺标题');
      expect(content.items, hasLength(4), reason: '$language 应有四条');
      for (final item in content.items) {
        expect(item.title.trim(), isNotEmpty);
        expect(item.description.trim(), isNotEmpty);
        expect(item.icons, isNotEmpty);
      }
    }
  });

  test('不再出现未实现功能的文案（自动归类 / 共享 / 标签 / 网页链接）', () {
    const banned = [
      '自动',
      '共享',
      '标签',
      '归类',
      '采购',
      '指派',
      '网页链接',
      'auto',
      'shared',
      'share',
      'label',
      'shopping',
      'link',
      '共有',
      'ラベル',
      '共有',
    ];
    for (final language in AppLanguage.values) {
      final content = demoOnboardingForLanguage(language);
      final text = [
        content.title,
        for (final item in content.items) '${item.title} ${item.description}',
      ].join(' ').toLowerCase();
      for (final word in banned) {
        expect(
          text.contains(word.toLowerCase()),
          isFalse,
          reason: '$language 的欢迎页仍含未实现功能词「$word」：$text',
        );
      }
    }
  });

  test('四种语言各自有对应翻译（不是四处抄同一份中文）', () {
    final zh = demoOnboardingForLanguage(AppLanguage.chinese).title;
    final hant = demoOnboardingForLanguage(AppLanguage.traditionalChinese).title;
    final en = demoOnboardingForLanguage(AppLanguage.english).title;
    final ja = demoOnboardingForLanguage(AppLanguage.japanese).title;
    expect({zh, hant, en, ja}, hasLength(4));
  });
}
