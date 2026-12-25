import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';

/// 四种语言（简中 / 繁中 / 英 / 日）的识别、文案与日期格式。
void main() {
  group('AppLanguage 识别', () {
    test('系统语言标签 → 四种语言，未知落简体', () {
      expect(AppLanguage.fromSystemLanguage('en-US'), AppLanguage.english);
      expect(AppLanguage.fromSystemLanguage('ja-JP'), AppLanguage.japanese);
      expect(
        AppLanguage.fromSystemLanguage('zh-Hant'),
        AppLanguage.traditionalChinese,
      );
      expect(
        AppLanguage.fromSystemLanguage('zh-TW'),
        AppLanguage.traditionalChinese,
      );
      expect(
        AppLanguage.fromSystemLanguage('zh-HK'),
        AppLanguage.traditionalChinese,
      );
      expect(AppLanguage.fromSystemLanguage('zh-CN'), AppLanguage.chinese);
      expect(AppLanguage.fromSystemLanguage('ko-KR'), AppLanguage.chinese);
      expect(AppLanguage.fromSystemLanguage(null), AppLanguage.chinese);
    });

    test('Locale 区分繁简：languageCode 都是 zh 时看 script / region', () {
      expect(
        AppLanguage.fromLocale(const Locale('zh', 'CN')),
        AppLanguage.chinese,
      );
      expect(
        AppLanguage.fromLocale(
          Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
        ),
        AppLanguage.traditionalChinese,
      );
      expect(
        AppLanguage.fromLocale(const Locale('zh', 'TW')),
        AppLanguage.traditionalChinese,
      );
      expect(AppLanguage.fromLocale(const Locale('ja')), AppLanguage.japanese);
      expect(
        AppLanguage.fromLocale(const Locale('en', 'US')),
        AppLanguage.english,
      );
    });
  });

  group('KitStrings 四种语言', () {
    test('forLanguage 取到对应文案，system 落简体', () {
      expect(KitStrings.forLanguage(AppLanguage.chinese).confirm, '确认');
      expect(
        KitStrings.forLanguage(AppLanguage.traditionalChinese).confirm,
        '確認',
      );
      expect(KitStrings.forLanguage(AppLanguage.english).confirm, 'Confirm');
      expect(KitStrings.forLanguage(AppLanguage.japanese).confirm, '確認');
      expect(KitStrings.forLanguage(AppLanguage.system).confirm, '确认');
    });

    test('语言名按当前界面语言显示', () {
      final zh = KitStrings.forLanguage(AppLanguage.chinese);
      expect(zh.languageName(AppLanguage.traditionalChinese), '繁體中文');
      expect(zh.languageName(AppLanguage.japanese), '日本語');
      final ja = KitStrings.forLanguage(AppLanguage.japanese);
      expect(ja.languageName(AppLanguage.chinese), '中国語（簡体字）');
      expect(ja.languageName(AppLanguage.traditionalChinese), '中国語（繁体字）');
    });

    test('繁中只覆盖用词差异，落不到简体', () {
      final hant = KitStrings.traditionalChinese;
      expect(hant.add, '新增');
      expect(hant.settings, '設定');
      expect(hant.loading, '載入中...');
      expect(hant.notificationUnread, '未讀');
      // 没覆盖的条目继承简体。
      expect(hant.cancel, KitStrings.chinese.cancel);
    });

    test('日文全量文案，关键条目不落空', () {
      final ja = KitStrings.japanese;
      expect(ja.chatProcessCount(3), '処理 3 ステップ');
      expect(ja.searchHint, '検索...');
      expect(ja.quotaAiMessage(5), contains('5 回'));
      expect(ja.notificationEmptyTitle, '通知はまだありません');
      expect(ja.themeStyleName(ThemeStyle.eInk), 'E-Ink');
    });
  });

  group('日期格式四种语言', () {
    final date = DateTime(2026, 10, 14);

    test('繁中复用中文格式', () {
      expect(
        KitDateFormat.fullDate(date, AppLanguage.traditionalChinese),
        '2026年10月14日',
      );
      expect(
        KitDateFormat.weekdayNarrow(
          DateTime.monday,
          AppLanguage.traditionalChinese,
        ),
        '一',
      );
    });

    test('日文日期与日月火水木金土', () {
      expect(KitDateFormat.yearMonth(date, AppLanguage.japanese), '2026年10月');
      expect(KitDateFormat.shortDate(date, AppLanguage.japanese), '10月14日');
      expect(KitDateFormat.fullDate(date, AppLanguage.japanese), '2026年10月14日');
      expect(KitDateFormat.monthShort(10, AppLanguage.japanese), '10月');
      expect(
        KitDateFormat.weekdayNarrow(DateTime.sunday, AppLanguage.japanese),
        '日',
      );
      expect(
        KitDateFormat.weekdayNarrow(DateTime.monday, AppLanguage.japanese),
        '月',
      );
      expect(
        KitDateFormat.weekdayNarrow(DateTime.saturday, AppLanguage.japanese),
        '土',
      );
    });
  });

  group('支持的语言环境', () {
    test('四种语言都在 supportedLocales 里，繁体带 Hant script', () {
      expect(appSupportedLocales, hasLength(4));
      expect(
        appSupportedLocales.any(
          (l) => l.languageCode == 'zh' && l.scriptCode == 'Hant',
        ),
        isTrue,
      );
      expect(appSupportedLocales.any((l) => l.languageCode == 'ja'), isTrue);
    });
  });
}
