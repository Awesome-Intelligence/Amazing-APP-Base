import 'package:kit/kit_ui.dart' show KitShapes, ThemeTokens, ios26ThemeTokens;

export 'package:kit/kit_ui.dart'
    show
        ios26DarkColorScheme,
        ios26DarkExtended,
        ios26DarkTagColors,
        ios26LightColorScheme,
        ios26LightExtended,
        ios26LightTagColors,
        ios26TextTheme,
        ios26ThemeTokens;

/// iOS 26 圆角桶（已上移到底座 `KitShapes.ios26`，这里保留别名兼容旧引用）。
KitShapes get ios26Shapes => KitShapes.ios26;

/// iOS 26 tokens —— 底座正式预设（`ThemeStyle.ios26`）的委托入口。
///
/// 底座自带 `ThemeStyle.ios26` 并包含 Liquid Glass 组件分支，直接用
/// `tokensFor(ThemeStyle.ios26, isDark)` 或 `ios26ThemeTokens(isDark)` 即可。
ThemeTokens ios26Tokens(bool isDark) => ios26ThemeTokens(isDark);
