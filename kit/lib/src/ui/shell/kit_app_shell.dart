import 'package:material_ui/material_ui.dart';
// localizations delegate 直接用 material_ui 那套（它自带 Global*Localizations）。
// 别再引 flutter_localizations —— 两边都有 GlobalMaterialLocalizations，
// 同时可见就是 ambiguous_import，而 Material 组件来自 material_ui，delegate 必须同源。

import '../../i18n/app_strings.dart';
import '../../i18n/kit_strings.dart';
import '../../settings/app_language.dart';
import '../../settings/app_settings.dart';
import '../../settings/theme_enums.dart';
import '../../theme/app_theme.dart';
import '../../theme/kit_theme.dart';
import '../../theme/theme_options.dart';
import '../../theme/theme_tokens.dart';
import '../components/liquid_glass.dart';
import '../components/paper_texture.dart';

/// 支持的语言环境。繁体必须用 scriptCode 表达 —— `Locale('zh', 'Hant')`
/// 会把 Hant 当成 countryCode，匹配不到 material_ui 的 zh_Hant 资源。
final appSupportedLocales = <Locale>[
  const Locale('zh'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
  const Locale('en'),
  const Locale('ja'),
];

/// 带设置的完整应用外壳 —— 一个 [AppSettings] 驱动整套主题 + 文案 + 语言。
///
/// 和 [KitApp] 的区别：KitApp 只能定一套主题（5 选 1 + 固定深浅），
/// 而真实 app 要「跟随系统深浅」「运行时切风格」「切界面语言」。
/// 后者必须让 MaterialApp 同时拿到 `theme` + `darkTheme` + `themeMode`，
/// 系统切深浅时才会自动重绘 —— 所以这里走 MaterialApp 而不是自己算。
///
/// ```dart
/// KitAppShell(
///   settings: _settings,
///   onSettingsChange: (s) => setState(() => _settings = s),
///   home: HomePage(),
/// )
/// ```
///
/// 设置页见 `SettingsScreen`；两者配对使用就能得到常见 app 的「设置 → 改外观」闭环。
///
/// [KitTheme] 从 `builder` 注入（在 MaterialApp 内部、Navigator 之上），
/// 所以每个路由里 `KitTheme.of(context)` 都能拿到与实际渲染一致的 tokens。
///
/// app 自己带路由（go_router 等）时给 [routerConfig]：底座不内置路由，
/// 但主题和文案照样注入到路由里的每一个页面。
class KitAppShell extends StatelessWidget {
  const KitAppShell({
    super.key,
    required this.settings,
    this.home,
    this.routerConfig,
    this.title = '',
    this.tokens,
    this.locale,
    this.debugShowCheckedModeBanner = false,
    this.reduceTransparency = false,
    this.reduceBrightness = false,
    this.glassTintLevel = LiquidGlassTintLevel.regular,
    this.themeOptions = const ThemeOptions(),
    this.appStrings,
    this.contentWrapper,
  }) : assert(
         home != null || routerConfig != null,
         '要么给 home，要么给 routerConfig —— 两个都没有的话没东西可显示',
       );

  /// 当前设置。改了它（新实例）就会重绘整套主题。
  final AppSettings settings;

  /// 首屏。给了 [routerConfig] 就用不上（`MaterialApp.router` 不收 home）。
  final Widget? home;

  /// app 自带的路由（go_router 之类）。给了就走 `MaterialApp.router`。
  ///
  /// 底座**不内置路由** —— 路由表由 app 自己定；这里只保证主题和文案照样
  /// 注入到路由里的每一个页面（`builder` 在 Navigator 之上）。
  final RouterConfig<Object>? routerConfig;

  final String title;

  /// 品牌主题：给了就用它，忽略 [AppSettings.themeStyle]。
  ///
  /// 注意品牌 tokens 自带明暗，这里会明暗都用同一套 ——
  /// 要真正支持深浅，请给两套并通过 `KitTheme` 自行注入。
  final ThemeTokens? tokens;

  /// 强制 locale；null = 跟 [AppSettings.language]（system 时跟系统）。
  final Locale? locale;

  final bool debugShowCheckedModeBanner;

  /// 系统是否开启「降低透明度」（iOS Reduce Transparency 无直接 MediaQuery API，
  /// 可由宿主经平台通道传入；「增强对比度」会自动触发同等回退）。
  final bool reduceTransparency;

  /// 系统是否开启「减少明亮效果」（iOS 26.4+，压抑按压闪光与镜面高光）。
  final bool reduceBrightness;

  /// iOS 27 Liquid Glass 透明度滑块档位（超透明 ↔ 完全着色）。
  final LiquidGlassTintLevel glassTintLevel;

  /// 主题开关配置；默认全部开启，与不传时行为一致。
  final ThemeOptions themeOptions;

  /// 应用自有文案工厂（按实际生效语言取实例，例：`DemoStrings.forLanguage`）。
  ///
  /// 传了就在 `KitStringsScope` 内再包一层 `AppStringsScope`，页面里用
  /// `AppStringsScope.of<DemoStrings>(context)` 读取；不传时行为不变。
  final AppStrings Function(AppLanguage language)? appStrings;

  /// 主题/文案作用域内、Navigator 之上再包一层（断网提示条 host、统一外壳
  /// 作用域等）。收到的是已铺好主题底（壁纸 / 纸纹）的内容。
  final Widget Function(BuildContext context, Widget child)? contentWrapper;

  @override
  Widget build(BuildContext context) {
    final options = themeOptions;
    final style = options.resolveStyle(settings.themeStyle);
    final language = settings.language;
    final router = routerConfig;
    final isIos26 = style == ThemeStyle.ios26;
    final lightTokens = options.applyToTokens(
      tokens ?? tokensFor(style, false, iosPalette: options.iosPalette),
    );
    final darkTokens = options.applyToTokens(
      tokens ?? tokensFor(style, true, iosPalette: options.iosPalette),
    );

    // 主题和文案的注入 —— 两条路径（MaterialApp / MaterialApp.router）共用。
    Widget inject(BuildContext context, Widget? child) {
      // 到了这里 Theme 已经按 themeMode 定好，反查就得到「实际生效的深浅」——
      // 跟随系统时不用自己监听平台亮度。
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final mq = MediaQuery.maybeOf(context);
      final highContrast = mq?.highContrast ?? false;
      final boldText = mq?.boldText ?? false;
      final resolved = options.applyToTokens(
        tokens ??
            tokensFor(
              style,
              isDark,
              highContrast: highContrast,
              boldText: boldText,
              iosPalette: options.iosPalette,
            ),
      );
      // system 语言要按「系统实际给的 locale」落，不能用 settings.language 猜。
      // 必须传整个 Locale：繁简的 languageCode 都是 zh，只看 languageCode 会落回简体。
      final effectiveLanguage = language == AppLanguage.system
          ? AppLanguage.fromLocale(Localizations.localeOf(context))
          : language;

      var content = child ?? const SizedBox.shrink();
      final backdrop = _backdrop(resolved, content);
      content = contentWrapper?.call(context, backdrop) ?? backdrop;
      content = options.wrapMediaQuery(context, content);
      final appStringsResolver = appStrings;
      final resolvedAppStrings = appStringsResolver?.call(effectiveLanguage);
      // 用同步后的 tokens 再套一层 Theme：Material 控件（TextField/TextButton 等）
      // 也跟随粗体文本与增强对比度，不只是 kit 组件。
      return Theme(
        data: kitThemeData(resolved),
        child: KitTheme(
          tokens: resolved,
          options: options,
          reducedMotion:
              !options.animations ||
              settings.reducedMotion ||
              (mq?.disableAnimations ?? false) ||
              (mq?.reduceMotion ?? false),
          reduceTransparency: reduceTransparency || highContrast,
          reduceBrightness: reduceBrightness || highContrast,
          glassTintLevel: glassTintLevel,
          child: KitStringsScope(
            strings: KitStrings.forLanguage(effectiveLanguage),
            child: resolvedAppStrings == null
                ? content
                : AppStringsScope(strings: resolvedAppStrings, child: content),
          ),
        ),
      );
    }

    final hcLight = isIos26
        ? _shellThemeData(
            options.applyToTokens(
              ios26ThemeTokens(
                false,
                highContrast: true,
                iosPalette: options.iosPalette,
              ),
            ),
          )
        : null;
    final hcDark = isIos26
        ? _shellThemeData(
            options.applyToTokens(
              ios26ThemeTokens(
                true,
                highContrast: true,
                iosPalette: options.iosPalette,
              ),
            ),
          )
        : null;
    final effectiveThemeMode = _themeModeOf(
      options.effectiveAppearanceMode(settings.appearanceMode),
    );

    if (router != null) {
      return MaterialApp.router(
        title: title,
        debugShowCheckedModeBanner: debugShowCheckedModeBanner,
        theme: _shellThemeData(lightTokens),
        darkTheme: _shellThemeData(darkTokens),
        highContrastTheme: hcLight,
        highContrastDarkTheme: hcDark,
        themeMode: effectiveThemeMode,
        locale: locale ?? _localeOf(language),
        supportedLocales: appSupportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: router,
        builder: inject,
      );
    }

    return MaterialApp(
      title: title,
      debugShowCheckedModeBanner: debugShowCheckedModeBanner,
      theme: _shellThemeData(lightTokens),
      darkTheme: _shellThemeData(darkTokens),
      highContrastTheme: hcLight,
      highContrastDarkTheme: hcDark,
      themeMode: effectiveThemeMode,
      locale: locale ?? _localeOf(language),
      supportedLocales: appSupportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: inject,
      home: home,
    );
  }

  /// 外壳统一铺底（壁纸 / 纸纹 / 纯底色），页面 Scaffold 透明透出底纹。
  Widget _backdrop(ThemeTokens tokens, Widget child) =>
      switch (tokens.themeStyle) {
        ThemeStyle.ios26 => LiquidGlassBackdrop(child: child),
        ThemeStyle.eInk => ColoredBox(
          color: tokens.extras.background,
          child: PaperTexture(child: child),
        ),
        _ => ColoredBox(color: tokens.extras.background, child: child),
      };
}

/// 外壳里页面 Scaffold 一律透明：底色与质感由 `_backdrop` 统一铺。
ThemeData _shellThemeData(ThemeTokens tokens) =>
    kitThemeData(tokens).copyWith(scaffoldBackgroundColor: Colors.transparent);

ThemeMode _themeModeOf(AppearanceMode mode) => switch (mode) {
  AppearanceMode.system => ThemeMode.system,
  AppearanceMode.light => ThemeMode.light,
  AppearanceMode.dark => ThemeMode.dark,
};

/// 语言偏好 → MaterialApp 的 locale。
///
/// [AppLanguage.tag] 是给平台 API 用的 BCP-47 全称，这里转成 Flutter 的
/// [Locale]；繁体用 scriptCode='Hant' 而不是 countryCode，才能命中
/// material_ui 里的 zh_Hant 资源。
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
