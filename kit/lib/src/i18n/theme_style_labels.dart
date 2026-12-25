import '../settings/app_language.dart';
import '../settings/theme_enums.dart';

/// 四种具体语言的主题风格名（`KitStrings.themeStyleName` 的实现委托到这里，
/// 避免把语言字符串表挤进 `kit_strings.dart` 的大文件基线）。
///
/// 每个分支都是 `ThemeStyle` 的穷举 `switch`：新增风格时编译期报错，不会漏翻译。
String localizedThemeStyleName(ThemeStyle style, AppLanguage language) =>
    switch (language) {
      AppLanguage.chinese => _zh(style),
      AppLanguage.traditionalChinese => _zhHant(style),
      AppLanguage.japanese => _ja(style),
      AppLanguage.english || AppLanguage.system => _en(style),
    };

String _zh(ThemeStyle style) => switch (style) {
      ThemeStyle.swiss => '瑞士',
      ThemeStyle.eInk => '电子纸',
      ThemeStyle.ios26 => 'iOS 26',
    };

String _zhHant(ThemeStyle style) => switch (style) {
      ThemeStyle.swiss => '瑞士',
      ThemeStyle.eInk => '電子紙',
      ThemeStyle.ios26 => 'iOS 26',
    };

String _en(ThemeStyle style) => switch (style) {
      ThemeStyle.swiss => 'Swiss',
      ThemeStyle.eInk => 'E-Ink',
      ThemeStyle.ios26 => 'iOS 26',
    };

String _ja(ThemeStyle style) => switch (style) {
      ThemeStyle.swiss => 'スイス',
      ThemeStyle.eInk => 'E-Ink',
      ThemeStyle.ios26 => 'iOS 26',
    };
