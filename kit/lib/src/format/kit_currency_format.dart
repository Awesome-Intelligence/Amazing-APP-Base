import '../settings/app_language.dart';
import 'kit_number_format.dart';

/// 一种货币的展示描述：符号、默认小数位、符号在金额前还是后、中间是否空格。
class KitCurrency {
  const KitCurrency({
    required this.code,
    required this.symbol,
    this.decimalDigits = 2,
    this.symbolBefore = true,
    this.spaceBetweenSymbolAndAmount = false,
  });

  /// ISO 4217 代码（`USD` / `CNY` / `JPY` …）。
  final String code;

  /// 展示符号（`$` / `¥` / `€` …）。
  final String symbol;

  /// 默认小数位：日元 0，其余常见货币 2。
  final int decimalDigits;

  /// 符号在金额前（`$1,234.50`）还是后（`1,234.50 CHF`）。
  final bool symbolBefore;

  /// 符号与金额之间是否留一个空格（`1,234.50 CHF` 要，`$1,234.50` 不要）。
  final bool spaceBetweenSymbolAndAmount;

  static const KitCurrency usd = KitCurrency(code: 'USD', symbol: r'$');
  static const KitCurrency cny = KitCurrency(code: 'CNY', symbol: '¥');
  static const KitCurrency jpy = KitCurrency(
    code: 'JPY',
    symbol: '¥',
    decimalDigits: 0,
  );
  static const KitCurrency eur = KitCurrency(code: 'EUR', symbol: '€');
  static const KitCurrency gbp = KitCurrency(code: 'GBP', symbol: '£');
}

/// 货币格式化（纯 Dart，不依赖 intl）：符号位置 + 按 locale 的数字分组/小数位。
///
/// 符号位置优先用货币自身的 [KitCurrency.symbolBefore]，调用方也可用
/// [KitCurrencyFormat.format] 的 `symbolBefore` / `space` 覆盖（例如某 locale 约定
/// 符号后置）。负数负号放在整个金额最前：`-$1,234.50` / `-1,234.50 CHF`。
/// [AppLanguage.system] 落简中，默认货币为人民币。
class KitCurrencyFormat {
  const KitCurrencyFormat._();

  /// 某语言的默认展示货币（仅用于调用方不指定币种时）。
  static KitCurrency defaultCurrency(AppLanguage language) =>
      switch (language) {
        AppLanguage.english => KitCurrency.usd,
        AppLanguage.japanese => KitCurrency.jpy,
        AppLanguage.chinese ||
        AppLanguage.traditionalChinese ||
        AppLanguage.system => KitCurrency.cny,
      };

  /// 格式化 [amount]。
  ///
  /// - [currency] 缺省时按 [language] 取 [defaultCurrency]。
  /// - [fractionDigits] 缺省时用货币的 [KitCurrency.decimalDigits]。
  /// - 符号位置默认跟货币；[symbolBefore] 可覆盖（按 locale 规则定制）。
  static String format(
    num amount, {
    KitCurrency? currency,
    AppLanguage language = AppLanguage.chinese,
    int? fractionDigits,
    bool? symbolBefore,
    bool? space,
  }) {
    final cur = currency ?? defaultCurrency(language);
    final digits = fractionDigits ?? cur.decimalDigits;
    final before = symbolBefore ?? cur.symbolBefore;
    final withSpace = space ?? cur.spaceBetweenSymbolAndAmount;

    final number = KitNumberFormat.format(
      amount.abs(),
      language: language,
      minFractionDigits: digits,
      maxFractionDigits: digits,
    );
    final sep = withSpace ? ' ' : '';
    final formatted = before
        ? '${cur.symbol}$sep$number'
        : '$number$sep${cur.symbol}';
    final isZero = number
        .replaceAll(',', '')
        .replaceAll('.', '')
        .split('')
        .every((c) => c == '0');
    final negative = amount < 0 && !isZero;
    return negative ? '-$formatted' : formatted;
  }
}
