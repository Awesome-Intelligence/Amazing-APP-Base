import 'dart:ui' show Locale;

/// 界面语言偏好 —— 底座支持简体中文、繁体中文、英文和日文。
///
/// [tag] 是 BCP-47 语言标签，交给各端平台 API 去改 locale：
/// - `null`（[system]）= 不动平台 locale，跟随系统设置；
/// - 非空 = 应用内覆盖。
enum AppLanguage {
  /// 跟随系统；系统语言不在支持列表里时落中文（默认资源）。
  system(null),

  /// 简体中文（默认资源）。
  chinese('zh-Hans'),

  /// 繁体中文。
  traditionalChinese('zh-Hant'),

  /// 英文。
  english('en'),

  /// 日文。
  japanese('ja');

  final String? tag;

  const AppLanguage(this.tag);

  /// 系统语言标签 → 底座实际生效的语言。
  ///
  /// 与「默认资源是中文」保持一致：支持列表之外的语言一律落中文。
  /// 繁体按 BCP-47 的 script / region 判断 —— `zh-Hant`、`zh-TW`、
  /// `zh-HK`、`zh-MO` 都是繁体，不能只看 `zh` 就落到简体。
  ///
  /// [language] 可以是 languageCode（`zh` / `en` / `ja`），也可以是完整标签。
  /// 只有 languageCode 时无法区分繁简，那种场景请改用 [fromLocale]。
  static AppLanguage fromSystemLanguage(String? language) {
    if (language == null) return chinese;
    final lower = language.toLowerCase().replaceAll('_', '-');
    if (lower.startsWith('ja')) return japanese;
    if (lower.startsWith('en')) return english;
    if (lower.startsWith('zh-hant') ||
        lower.startsWith('zh-tw') ||
        lower.startsWith('zh-hk') ||
        lower.startsWith('zh-mo')) {
      return traditionalChinese;
    }
    return chinese;
  }

  /// 系统 [Locale] → 底座实际生效的语言。
  ///
  /// `Localizations.localeOf(context)` 的 languageCode 对繁简都是 `zh`，
  /// 所以必须连 scriptCode / countryCode 一起看 —— 外壳走这个入口。
  static AppLanguage fromLocale(Locale locale) {
    final language = locale.languageCode.toLowerCase();
    if (language == 'ja') return japanese;
    if (language == 'en') return english;
    if (language == 'zh') {
      final script = locale.scriptCode?.toLowerCase();
      final country = locale.countryCode?.toLowerCase();
      if (script == 'hant' || const {'tw', 'hk', 'mo'}.contains(country)) {
        return traditionalChinese;
      }
    }
    return chinese;
  }
}
