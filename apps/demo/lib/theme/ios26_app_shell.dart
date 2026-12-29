import 'package:material_ui/material_ui.dart';
import 'package:kit/kit.dart'
    show AppLanguage, AppSettings, AppearanceMode, ThemeStyle;
import 'package:kit/kit_ui.dart'
    show
        AppStringsScope,
        KitStrings,
        KitStringsScope,
        KitTheme,
        LiquidGlassBackdrop,
        PaperTexture,
        ThemeOptions,
        ThemeTokens,
        appSupportedLocales,
        ios26ThemeTokens,
        kitThemeData,
        tokensFor;

import '../i18n/demo_strings.dart';

/// 应用外壳 —— app 层自己组装 MaterialApp + KitTheme。
///
/// 主题风格选择走底座全部预设（含正式的 `ThemeStyle.ios26`）：
/// iOS 26 档位配 `LiquidGlassBackdrop` 流光壁纸底、电子纸档位配 `PaperTexture`
/// 底纹，其余铺普通主题底色。
class Ios26AppShell extends StatelessWidget {
  const Ios26AppShell({
    super.key,
    required this.settings,
    required this.routerConfig,
    this.title = '',
    this.debugShowCheckedModeBanner = false,
    this.contentWrapper,
    this.reduceTransparency = false,
    this.themeOptions = const ThemeOptions(),
  });

  final AppSettings settings;
  final RouterConfig<Object> routerConfig;
  final String title;
  final bool debugShowCheckedModeBanner;

  /// 主题开关配置（demo 入口默认 `demoThemeOptions`，设置页可实时拨动）。
  final ThemeOptions themeOptions;

  /// 系统「降低透明度」开关（iOS 无 MediaQuery 直接字段，可由宿主经平台通道传入）。
  final bool reduceTransparency;

  /// 在主题/文案作用域内、Navigator 之上包一层（如断网提示条 host）。
  final Widget Function(BuildContext context, Widget child)? contentWrapper;

  ThemeTokens _tokens(
    ThemeStyle style,
    bool isDark, {
    bool highContrast = false,
    bool boldText = false,
  }) => themeOptions.applyToTokens(
    tokensFor(
      style,
      isDark,
      highContrast: highContrast,
      boldText: boldText,
      iosPalette: themeOptions.iosPalette,
    ),
  );

  Widget _inject(BuildContext context, Widget? child) {
    // Theme 已按 themeMode 定好，反查实际生效的深浅，跟随系统时不用自己监听。
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mq = MediaQuery.maybeOf(context);
    final highContrast = mq?.highContrast ?? false;
    final boldText = mq?.boldText ?? false;
    final effectiveLanguage = settings.language == AppLanguage.system
        ? AppLanguage.fromLocale(Localizations.localeOf(context))
        : settings.language;
    final tokens = _tokens(
      themeOptions.resolveStyle(settings.themeStyle),
      isDark,
      highContrast: highContrast,
      boldText: boldText,
    );
    final content = _backdrop(tokens, child ?? const SizedBox.shrink());
    final wrapped = contentWrapper?.call(context, content) ?? content;
    // Material 控件也跟随粗体文本 / 增强对比度（不只 Kit 组件）。
    // 页面 Scaffold 统一透明：底色与质感（流光壁纸）由外层 _backdrop 铺，
    // 否则未显式传 backgroundColor 的页面会盖一层不透明白底、卡片失去层次。
    return Theme(
      data: kitThemeData(tokens).copyWith(
        scaffoldBackgroundColor: Colors.transparent,
      ),
      child: KitTheme(
        tokens: tokens,
        options: themeOptions,
        reducedMotion:
            !themeOptions.animations ||
            settings.reducedMotion ||
            (mq?.disableAnimations ?? false) ||
            (mq?.reduceMotion ?? false),
        reduceTransparency: reduceTransparency || highContrast,
        child: KitStringsScope(
          strings: KitStrings.forLanguage(effectiveLanguage),
          child: AppStringsScope(
            strings: DemoStrings.forLanguage(effectiveLanguage),
            child: themeOptions.wrapMediaQuery(context, wrapped),
          ),
        ),
      ),
    );
  }

  /// 页面底色统一在这里铺，页面自己全部透明 —— 风格相关的质感（流光壁纸 / 纸纹）
  /// 才透得出来。普通风格就是一块主题底色。
  Widget _backdrop(ThemeTokens tokens, Widget child) =>
      switch (tokens.themeStyle) {
        ThemeStyle.ios26 => LiquidGlassBackdrop(child: child),
        ThemeStyle.eInk => ColoredBox(
          color: tokens.extras.background,
          child: PaperTexture(child: child),
        ),
        _ => ColoredBox(color: tokens.extras.background, child: child),
      };

  @override
  Widget build(BuildContext context) {
    final style = themeOptions.resolveStyle(settings.themeStyle);
    final language = settings.language;
    return MaterialApp.router(
      title: title,
      debugShowCheckedModeBanner: debugShowCheckedModeBanner,
      // 页面 Scaffold 全部透明：底色由 [_backdrop] 铺，质感层才不会被盖住。
      theme: kitThemeData(_tokens(style, false))
          .copyWith(scaffoldBackgroundColor: Colors.transparent),
      darkTheme: kitThemeData(_tokens(style, true))
          .copyWith(scaffoldBackgroundColor: Colors.transparent),
      highContrastTheme: style == ThemeStyle.ios26
          ? kitThemeData(
              themeOptions.applyToTokens(
                ios26ThemeTokens(
                  false,
                  highContrast: true,
                  iosPalette: themeOptions.iosPalette,
                ),
              ),
            ).copyWith(scaffoldBackgroundColor: Colors.transparent)
          : null,
      highContrastDarkTheme: style == ThemeStyle.ios26
          ? kitThemeData(
              themeOptions.applyToTokens(
                ios26ThemeTokens(
                  true,
                  highContrast: true,
                  iosPalette: themeOptions.iosPalette,
                ),
              ),
            ).copyWith(scaffoldBackgroundColor: Colors.transparent)
          : null,
      themeMode: _themeModeOf(
        themeOptions.effectiveAppearanceMode(settings.appearanceMode),
      ),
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
  AppLanguage.traditionalChinese => Locale.fromSubtags(
    languageCode: 'zh',
    scriptCode: 'Hant',
  ),
  AppLanguage.english => const Locale('en'),
  AppLanguage.japanese => const Locale('ja'),
};
