import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

/// 数字 / 货币 / 相对时间 / 复数：纯 Dart 格式 helper 的单测。
void main() {
  group('KitPluralRules', () {
    test('en：1 用 one，其余用 other（含 0、小数、负数）', () {
      expect(
        KitPluralRules.category(0, AppLanguage.english),
        KitPluralCategory.other,
      );
      expect(
        KitPluralRules.category(1, AppLanguage.english),
        KitPluralCategory.one,
      );
      expect(
        KitPluralRules.category(-1, AppLanguage.english),
        KitPluralCategory.one,
      );
      expect(
        KitPluralRules.category(2, AppLanguage.english),
        KitPluralCategory.other,
      );
      expect(
        KitPluralRules.category(1.5, AppLanguage.english),
        KitPluralCategory.other,
      );
      expect(
        KitPluralRules.select(
          1,
          AppLanguage.english,
          one: 'item',
          other: 'items',
        ),
        'item',
      );
      expect(
        KitPluralRules.select(
          0,
          AppLanguage.english,
          one: 'item',
          other: 'items',
        ),
        'items',
      );
    });

    test('zh / zh-Hant / ja：只有 other 一类', () {
      for (final lang in [
        AppLanguage.chinese,
        AppLanguage.traditionalChinese,
        AppLanguage.japanese,
        AppLanguage.system,
      ]) {
        for (final n in [0, 1, 2, 1.5]) {
          expect(
            KitPluralRules.category(n, lang),
            KitPluralCategory.other,
            reason: '$lang $n',
          );
        }
        expect(
          KitPluralRules.select(1, lang, one: '一个', other: '几个', zero: '零个'),
          '几个',
        );
      }
    });

    test('select 没给的类别回落到 other', () {
      expect(
        KitPluralRules.select(5, AppLanguage.english, one: 'a', other: 'b'),
        'b',
      );
    });
  });

  group('KitNumberFormat', () {
    test('千分位 + 小数位按 locale', () {
      expect(
        KitNumberFormat.format(1234567.891, maxFractionDigits: 2),
        '1,234,567.89',
      );
      expect(
        KitNumberFormat.format(
          1234.5,
          maxFractionDigits: 2,
          minFractionDigits: 2,
        ),
        '1,234.50',
      );
      expect(
        KitNumberFormat.format(
          1234.5,
          minFractionDigits: 1,
          maxFractionDigits: 3,
        ),
        '1,234.5',
      );
      expect(KitNumberFormat.format(1234567), '1,234,567');
      expect(KitNumberFormat.format(999.999, maxFractionDigits: 2), '1,000');
      expect(
        KitNumberFormat.format(
          1234.5,
          grouping: false,
          maxFractionDigits: 2,
          minFractionDigits: 2,
        ),
        '1234.50',
      );
      expect(
        KitNumberFormat.format(1234.5, grouping: false, maxFractionDigits: 2),
        '1234.5',
      );
      for (final lang in AppLanguage.values) {
        expect(
          KitNumberFormat.format(
            1234567.5,
            language: lang,
            maxFractionDigits: 1,
          ),
          '1,234,567.5',
          reason: '$lang',
        );
        expect(KitNumberFormat.symbolsFor(lang).grouping, ',');
        expect(KitNumberFormat.symbolsFor(lang).decimal, '.');
      }
    });

    test('负数 / 零 / 非有限值 / 分隔符覆盖', () {
      expect(KitNumberFormat.format(-1234.5, maxFractionDigits: 1), '-1,234.5');
      expect(KitNumberFormat.format(-0.004, maxFractionDigits: 2), '0');
      expect(KitNumberFormat.format(0), '0');
      expect(KitNumberFormat.format(double.nan), 'NaN');
      expect(KitNumberFormat.format(double.infinity), '∞');
      expect(KitNumberFormat.format(double.negativeInfinity), '-∞');
      expect(
        KitNumberFormat.format(
          1234.5,
          maxFractionDigits: 2,
          minFractionDigits: 2,
          groupingSeparator: ' ',
          decimalSeparator: ',',
        ),
        '1 234,50',
      );
    });
  });

  group('KitCurrencyFormat', () {
    test('默认货币与符号位置（en/zh/ja）', () {
      expect(
        KitCurrencyFormat.format(1234.5, language: AppLanguage.english),
        r'$1,234.50',
      );
      expect(
        KitCurrencyFormat.format(1234.5, language: AppLanguage.chinese),
        '¥1,234.50',
      );
      expect(
        KitCurrencyFormat.format(
          1234.5,
          language: AppLanguage.traditionalChinese,
        ),
        '¥1,234.50',
      );
      expect(
        KitCurrencyFormat.format(1234.5, language: AppLanguage.japanese),
        '¥1,235',
      );
      expect(
        KitCurrencyFormat.format(1234.5, language: AppLanguage.system),
        '¥1,234.50',
      );
    });

    test('显式币种：符号后置 + 空格、小数位可覆盖、负数符号最前', () {
      const chf = KitCurrency(
        code: 'CHF',
        symbol: 'CHF',
        symbolBefore: false,
        spaceBetweenSymbolAndAmount: true,
      );
      expect(
        KitCurrencyFormat.format(
          1234.5,
          currency: chf,
          language: AppLanguage.english,
        ),
        '1,234.50 CHF',
      );
      expect(
        KitCurrencyFormat.format(
          -1234.5,
          currency: chf,
          language: AppLanguage.english,
        ),
        '-1,234.50 CHF',
      );
      expect(
        KitCurrencyFormat.format(
          -1234.5,
          currency: KitCurrency.usd,
          language: AppLanguage.english,
        ),
        r'-$1,234.50',
      );
      expect(
        KitCurrencyFormat.format(
          12,
          currency: KitCurrency.usd,
          language: AppLanguage.english,
          symbolBefore: false,
          space: true,
        ),
        '12.00 \$',
      );
      expect(
        KitCurrencyFormat.format(
          1234.567,
          currency: KitCurrency.eur,
          language: AppLanguage.english,
          fractionDigits: 3,
        ),
        '€1,234.567',
      );
      expect(
        KitCurrencyFormat.defaultCurrency(AppLanguage.japanese).code,
        'JPY',
      );
    });
  });

  group('KitRelativeTime', () {
    final now = DateTime(2026, 11, 15, 12, 0);

    test('简中：刚刚 / 分钟 / 小时 / 天 / 超过一周回落短日期', () {
      String rel(Duration ago) => KitRelativeTime.format(
        now.subtract(ago),
        language: AppLanguage.chinese,
        now: now,
      );
      expect(rel(const Duration(seconds: 20)), '刚刚');
      expect(rel(const Duration(minutes: 5)), '5 分钟前');
      expect(rel(const Duration(hours: 3)), '3 小时前');
      expect(rel(const Duration(days: 2)), '2 天前');
      expect(rel(const Duration(days: 10)), '11月5日');
    });

    test('英文按复数规则；繁中 / 日文各自用词', () {
      String rel(Duration ago, AppLanguage lang) =>
          KitRelativeTime.format(now.subtract(ago), language: lang, now: now);
      expect(rel(const Duration(seconds: 5), AppLanguage.english), 'just now');
      expect(
        rel(const Duration(minutes: 1), AppLanguage.english),
        '1 minute ago',
      );
      expect(
        rel(const Duration(minutes: 5), AppLanguage.english),
        '5 minutes ago',
      );
      expect(rel(const Duration(hours: 1), AppLanguage.english), '1 hour ago');
      expect(rel(const Duration(hours: 2), AppLanguage.english), '2 hours ago');
      expect(rel(const Duration(days: 1), AppLanguage.english), '1 day ago');
      expect(rel(const Duration(days: 3), AppLanguage.english), '3 days ago');
      expect(rel(const Duration(days: 10), AppLanguage.english), 'Nov 5, 2026');

      expect(
        rel(const Duration(minutes: 5), AppLanguage.traditionalChinese),
        '5 分鐘前',
      );
      expect(
        rel(const Duration(hours: 2), AppLanguage.traditionalChinese),
        '2 小時前',
      );
      expect(
        rel(const Duration(seconds: 5), AppLanguage.traditionalChinese),
        '剛剛',
      );

      expect(rel(const Duration(seconds: 5), AppLanguage.japanese), 'たった今');
      expect(rel(const Duration(minutes: 5), AppLanguage.japanese), '5分前');
      expect(rel(const Duration(hours: 2), AppLanguage.japanese), '2時間前');
      expect(rel(const Duration(days: 3), AppLanguage.japanese), '3日前');
      expect(rel(const Duration(days: 10), AppLanguage.japanese), '11月5日');
    });

    test('未来时间镜像成「N 后」；system 落简中', () {
      String future(Duration ahead, AppLanguage lang) =>
          KitRelativeTime.format(now.add(ahead), language: lang, now: now);
      expect(future(const Duration(minutes: 5), AppLanguage.chinese), '5 分钟后');
      expect(
        future(const Duration(hours: 2), AppLanguage.english),
        'in 2 hours',
      );
      expect(
        future(const Duration(minutes: 1), AppLanguage.english),
        'in 1 minute',
      );
      expect(future(const Duration(days: 3), AppLanguage.japanese), '3日後');
      expect(
        KitRelativeTime.format(
          now.subtract(const Duration(minutes: 5)),
          language: AppLanguage.system,
          now: now,
        ),
        '5 分钟前',
      );
    });
  });
}
