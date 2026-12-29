import '../settings/app_language.dart';

/// 数字本地化格式（千分位 / 小数位），纯 Dart，不依赖 intl。
///
/// 当前四种语言（简中 / 繁中 / 英 / 日）都用西文数字、`,` 千分位、`.` 小数位；
/// 分隔符按语言查表，将来加语言（如法语用窄空格 + 逗号）只改表。
/// [AppLanguage.system] 落简中（与底座默认语言一致）。
class KitNumberFormat {
  const KitNumberFormat._();

  /// 某语言的数字分隔符。
  static ({String grouping, String decimal}) symbolsFor(AppLanguage language) =>
      switch (language) {
        AppLanguage.english ||
        AppLanguage.chinese ||
        AppLanguage.traditionalChinese ||
        AppLanguage.japanese ||
        AppLanguage.system => (grouping: ',', decimal: '.'),
      };

  /// 格式化 [value]。
  ///
  /// - [minFractionDigits] / [maxFractionDigits] 控制小数位；默认都是 0（取整）。
  /// - 尾随零会裁到 [minFractionDigits] 为止；取整后 999.999 正确进位成 `1,000`。
  /// - [grouping] 默认开千分位；[groupingSeparator] / [decimalSeparator] 可显式覆盖。
  /// - NaN / 无穷不抛，分别返回 `NaN` / `∞` / `-∞`。
  static String format(
    num value, {
    AppLanguage language = AppLanguage.chinese,
    int? minFractionDigits,
    int? maxFractionDigits,
    bool grouping = true,
    String? groupingSeparator,
    String? decimalSeparator,
  }) {
    if (value.isNaN) return 'NaN';
    if (value.isInfinite) return value.isNegative ? '-∞' : '∞';

    final minDigits = minFractionDigits ?? 0;
    final maxDigits = maxFractionDigits ?? minDigits;
    assert(minDigits >= 0, 'minFractionDigits 不能为负');
    assert(maxDigits >= minDigits, 'maxFractionDigits 不能小于 minFractionDigits');
    assert(maxDigits <= 20, 'maxFractionDigits 过大');

    final symbols = symbolsFor(language);
    final groupSep = groupingSeparator ?? symbols.grouping;
    final decimalSep = decimalSeparator ?? symbols.decimal;

    final fixed = value.abs().toStringAsFixed(maxDigits);
    final dot = fixed.indexOf('.');
    var intPart = dot < 0 ? fixed : fixed.substring(0, dot);
    var frac = dot < 0 ? '' : fixed.substring(dot + 1);

    // 裁掉多余尾随零，但不低于 minFractionDigits。
    if (frac.length > minDigits) {
      var end = frac.length;
      while (end > minDigits && frac[end - 1] == '0') {
        end--;
      }
      frac = frac.substring(0, end);
    }

    if (grouping) intPart = _group(intPart, groupSep);

    final isZero =
        intPart.replaceAll(groupSep, '') == '0' &&
        !frac.split('').any((c) => c != '0');
    final sign = value < 0 && !isZero ? '-' : '';
    final fraction = frac.isEmpty ? '' : '$decimalSep$frac';
    return '$sign$intPart$fraction';
  }

  static String _group(String digits, String separator) {
    if (digits.length <= 3) return digits;
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(separator);
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }
}
