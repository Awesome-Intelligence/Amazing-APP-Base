import '../settings/app_language.dart';

/// CLDR 复数类别（目前底座四种语言只会命中 [one] / [other]，枚举保留完整集合
/// 以便将来加语言时不用破坏调用点）。
enum KitPluralCategory { zero, one, two, few, many, other }

/// 复数规则选择（纯 Dart，不依赖 intl）。
///
/// 当前四种语言的规则（按 CLDR）：
/// - **en**：`1` → `one`；其余（0、2、1.5、-1 等）→ `other`。负数按绝对值判。
/// - **zh / zh-Hant**：只有 `other`（中文没有单复数屈折）。
/// - **ja**：只有 `other`（日语不分单复数）。
/// - [AppLanguage.system] 落简中 → `other`。
///
/// 用法：
/// ```dart
/// final unit = KitPluralRules.select(
///   count, language,
///   one: 'item', other: 'items',
/// );
/// ```
class KitPluralRules {
  const KitPluralRules._();

  /// 取某个数量在某种语言下的复数类别。
  static KitPluralCategory category(num count, AppLanguage language) {
    switch (language) {
      case AppLanguage.english:
        return count.abs() == 1
            ? KitPluralCategory.one
            : KitPluralCategory.other;
      case AppLanguage.chinese:
      case AppLanguage.traditionalChinese:
      case AppLanguage.japanese:
      case AppLanguage.system:
        return KitPluralCategory.other;
    }
  }

  /// 按类别挑文案；调用点没给的类别回落到 [other]。
  static String select(
    num count,
    AppLanguage language, {
    required String one,
    required String other,
    String? zero,
    String? two,
    String? few,
    String? many,
  }) {
    return switch (category(count, language)) {
      KitPluralCategory.zero => zero ?? other,
      KitPluralCategory.one => one,
      KitPluralCategory.two => two ?? other,
      KitPluralCategory.few => few ?? other,
      KitPluralCategory.many => many ?? other,
      KitPluralCategory.other => other,
    };
  }
}
