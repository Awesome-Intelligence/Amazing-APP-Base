import 'package:material_ui/material_ui.dart';
import 'package:kit/kit.dart' show AppLanguage, AppSettings, AppearanceMode, ThemeStyle;
import 'package:kit/kit_ui.dart'
    show
        KitStrings,
        KitStringsScope,
        KitTheme,
        ThemeTokens,
        appSupportedLocales,
        kitThemeData,
        tokensFor;

import 'ios26_theme.dart';

/// iOS26 应用外壳 —— app 层自己组装 MaterialApp + KitTheme。
///
/// 为什么不直接用 `KitAppShell(tokens: ...)`：底座那个入口的 `tokens` 明暗
/// 共用一套（见其注释），系统切深浅时颜色不会变。这里照它的 builder 模式
/// 自己注入，明暗各给一套 `ios26Tokens`。
///
/// 主题风格选择仍可用：选 macOS 走 iOS26，其余 4 套走底座预设，
/// 方便在同一份 app 里对比。
class Ios26AppShell extends StatelessWidget {
  const Ios26AppShell({
    super.key,
    required this.settings,
    required this.routerConfig,
    this.title = '',
    this.debugShowCheckedModeBanner = false,
  });

  final AppSettings settings;
  final RouterConfig<Object> routerConfig;
  final String title;
  final bool debugShowCheckedModeBanner;

  ThemeTokens _tokens(ThemeStyle style, bool isDark) =>
      style == ThemeStyle.macOS ? ios26Tokens(isDark) : tokensFor(style, isDark);

  Widget _inject(BuildContext context, Widget? child) {
    // Theme 已按 themeMode 定好，反查实际生效的深浅，跟随系统时不用自己监听。
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveLanguage = settings.language == AppLanguage.system
        ? AppLanguage.fromLocale(Localizations.localeOf(context))
        : settings.language;
    return KitTheme(
      tokens: _tokens(settings.themeStyle, isDark),
      reducedMotion: settings.reducedMotion,
      child: KitStringsScope(
        strings: KitStrings.forLanguage(effectiveLanguage),
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = settings.themeStyle;
    final language = settings.language;
    return MaterialApp.router(
      title: title,
      debugShowCheckedModeBanner: debugShowCheckedModeBanner,
      theme: kitThemeData(_tokens(style, false)),
      darkTheme: kitThemeData(_tokens(style, true)),
      themeMode: _themeModeOf(settings.appearanceMode),
      locale: _localeOf(language),
      supportedLocales: appSupportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: routerConfig,
      builder: _inject,
    );
  }
}

ThemeMode _themeModeOf(AppearanceMode mode) => switch (mode) {
      AppearanceMode.system => ThemeMode.system,
      AppearanceMode.light => ThemeMode.light,
      AppearanceMode.dark => ThemeMode.dark,
    };

Locale? _localeOf(AppLanguage language) => switch (language) {
      AppLanguage.system => null,
      AppLanguage.chinese => const Locale('zh'),
      AppLanguage.traditionalChinese =>
        Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
      AppLanguage.english => const Locale('en'),
      AppLanguage.japanese => const Locale('ja'),
    };
