import 'dart:ui' show Color;

import 'package:material_ui/material_ui.dart'
    show ColorScheme, TextStyle, TextTheme;

import '../settings/theme_enums.dart' show ThemeStyle;
import 'color_schemes.dart';
import 'extended_colors.dart';
import 'ios26_colors.dart';
import 'kit_shapes.dart';
import 'kit_spacing.dart';
import 'palettes.dart';
import 'typography_tokens.dart';

/// 一套完整主题的「四轴 + 三个开关」。
///
/// 底座预置的 [swissThemeTokens] / [eInkThemeTokens] / [ios26ThemeTokens]
/// 只是几套**预设**；App 要做自己的品牌，就在自己的模块里造一个 [ThemeTokens]，
/// **不用改 kit**：
///
/// ```dart
/// // apps/<name>/theme/brand_theme.dart
/// ThemeTokens brandLight() => themeTokens(
///   colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF00696D)),
///   isDark: false,
/// );
///
/// KitApp(tokens: ...) // 或 AppTheme + kitThemeData
/// ```
///
/// 四个轴：颜色 / 扩展语义色 / 排版 / 形状。三个开关：明暗、主题风格、圆角。
/// [tagColors] 留空时按 [themeStyle] 取底座色板（品牌色板自己传）。
class ThemeTokens {
  ThemeTokens({
    required ColorScheme colorScheme,
    required this.extras,
    required this.extendedColors,
    required TextTheme textTheme,
    required this.shapes,
    required this.isDark,
    this.themeStyle,
    this.cornerStyle = CornerStyle.rounded,
    this.spacing = KitSpacing.m3,
    this.tagColors = const <String, Color>{},
    this.highContrast = false,
    this.boldText = false,
  }) : colorScheme = colorScheme,
       // 排版只管字号/行高/字距，颜色由色板定 —— 这里把没写颜色的样式
       // 补成 onSurface。少了这一步，Text 会拿到「没有颜色」的样式，
       // 引擎按白色画，浅色主题下整页文字就成了隐形字。
       textTheme = _colorizeTextTheme(textTheme, colorScheme.onSurface);

  /// Material 3 的颜色槽位。
  final ColorScheme colorScheme;

  /// Flutter 已废弃、但主题里独立取值的三项（页面底色等）。
  final ColorSchemeExtras extras;

  /// M3 之外的语义色（success / warning / aiAccent / star…）。
  final ExtendedColors extendedColors;

  /// 字号 / 行高 / 字距 + 默认文字色（没写颜色的样式按 `onSurface` 补）。
  final TextTheme textTheme;

  /// 圆角桶。
  final KitShapes shapes;

  /// 这套 tokens 是深色还是浅色 —— 组件靠它选透明度/色阶。
  final bool isDark;

  /// 预设风格开关：`null` 表示自定义品牌 tokens（不套任何预设的风格特判）。
  final ThemeStyle? themeStyle;

  /// 圆角风格：[themedCorner] 用它，而不是只看 [themeStyle]。
  final CornerStyle cornerStyle;

  /// 间距轴：密度 + 五档槽位（见 [KitSpacing]）。
  final KitSpacing spacing;

  /// 标签色板（键：neutral / rose / sage / mauve / clay / slate）。
  /// 留空 = 按 [themeStyle] + [isDark] + [highContrast] 取底座色板。
  final Map<String, Color> tagColors;

  /// 是否使用系统「增强对比度（Increase Contrast）」色板。
  /// 由 [ios26ThemeTokens] 的 `highContrast` 传入，供组件解析四态系统色。
  final bool highContrast;

  /// 系统「粗体文本（Bold Text）」是否开启：iOS 26 排版整体加粗一档。
  final bool boldText;

  /// 取标签色；没有该键就回落到 neutral。
  Color tagColor(String name) {
    final palette = tagColors.isEmpty
        ? tagColorsFor(themeStyle, isDark, highContrast: highContrast)
        : tagColors;
    return palette[name.toLowerCase()] ??
        palette['neutral'] ??
        colorScheme.onSurfaceVariant;
  }
}

/// 把排版里「没写颜色」的样式补成 [color]。
///
/// 排版轴按设计只管字号/行高/字距，颜色归色板管；但 `TextStyle.color` 为空时
/// 引擎按白色画 —— 浅色主题下就是一片隐形字。这里只补空着的颜色，
/// app 自己指定过颜色的样式原样保留。
TextTheme _colorizeTextTheme(TextTheme theme, Color color) => TextTheme(
  displayLarge: _withColor(theme.displayLarge, color),
  displayMedium: _withColor(theme.displayMedium, color),
  displaySmall: _withColor(theme.displaySmall, color),
  headlineLarge: _withColor(theme.headlineLarge, color),
  headlineMedium: _withColor(theme.headlineMedium, color),
  headlineSmall: _withColor(theme.headlineSmall, color),
  titleLarge: _withColor(theme.titleLarge, color),
  titleMedium: _withColor(theme.titleMedium, color),
  titleSmall: _withColor(theme.titleSmall, color),
  bodyLarge: _withColor(theme.bodyLarge, color),
  bodyMedium: _withColor(theme.bodyMedium, color),
  bodySmall: _withColor(theme.bodySmall, color),
  labelLarge: _withColor(theme.labelLarge, color),
  labelMedium: _withColor(theme.labelMedium, color),
  labelSmall: _withColor(theme.labelSmall, color),
);

TextStyle? _withColor(TextStyle? style, Color color) {
  if (style == null) return null;
  return style.color != null ? style : style.copyWith(color: color);
}

/// 造一套自定义主题的便捷入口 —— 只传颜色也能跑，其余轴走合理默认值。
///
/// 默认值刻意选「不抢品牌」的：基础 M3 排版 / M3 圆角 / 通用扩展语义色。
/// 品牌有自己的一套就显式传；没有就先跑起来，后面再逐轴替换。
///
/// [isDark] 是「这套色板是深色还是浅色」，不是「当前系统是不是深色」，别传错。
ThemeTokens themeTokens({
  required ColorScheme colorScheme,
  required bool isDark,
  ExtendedColors? extendedColors,
  TextTheme? textTheme,
  KitShapes? shapes,
  CornerStyle cornerStyle = CornerStyle.rounded,
  KitSpacing? spacing,
  Map<String, Color> tagColors = const <String, Color>{},
  bool highContrast = false,
  bool boldText = false,
}) {
  return ThemeTokens(
    colorScheme: colorScheme,
    extras: ColorSchemeExtras(
      background: colorScheme.surface,
      onBackground: colorScheme.onSurface,
      surfaceVariant: colorScheme.surfaceContainerHighest,
    ),
    extendedColors: extendedColors ?? (isDark ? DarkExtended : LightExtended),
    textTheme: textTheme ?? monoTextTheme,
    shapes: shapes ?? KitShapes.m3,
    isDark: isDark,
    cornerStyle: cornerStyle,
    spacing: spacing ?? KitSpacing.m3,
    tagColors: tagColors,
    highContrast: highContrast,
    boldText: boldText,
  );
}

/// 按「主题风格 + 明暗 + 增强对比度」取对应的标签色板。
Map<String, Color> tagColorsFor(
  ThemeStyle? style,
  bool isDark, {
  bool highContrast = false,
}) =>
    switch (style) {
      ThemeStyle.swiss => isDark ? swissDarkTagColors : swissLightTagColors,
      ThemeStyle.eInk => isDark ? eInkDarkTagColors : eInkLightTagColors,
      ThemeStyle.ios26 => highContrast
          ? (isDark
                ? ios26DarkHighContrastTagColors
                : ios26LightHighContrastTagColors)
          : (isDark ? ios26DarkTagColors : ios26LightTagColors),
      null => isDark ? darkTagColors : lightTagColors,
    };

/// 按风格取预设 tokens。[highContrast] / [boldText] 目前只对 iOS 26 生效，
/// 其它预设保持各自原有色板与字重（Swiss / E-Ink 本身已是高对比黑白/纸墨）。
ThemeTokens tokensFor(
  ThemeStyle style,
  bool isDark, {
  bool highContrast = false,
  bool boldText = false,
}) => switch (style) {
  ThemeStyle.swiss => swissThemeTokens(isDark),
  ThemeStyle.eInk => eInkThemeTokens(isDark),
  ThemeStyle.ios26 => ios26ThemeTokens(
    isDark,
    highContrast: highContrast,
    boldText: boldText,
  ),
};

/// 底座预置：Swiss（瑞士国际风格）。
///
/// 黑白画布 + 信号红强调、全直角、只变色。规范只给了浅色，深色版是自建的语义反转。
/// 字体走窄体无衬线栈（Helvetica Neue → Arial → Roboto Condensed）。
ThemeTokens swissThemeTokens(bool isDark) => ThemeTokens(
  colorScheme: isDark ? swissDarkColorScheme : swissLightColorScheme,
  extras: isDark ? swissDarkColorSchemeExtras : swissLightColorSchemeExtras,
  extendedColors: isDark ? SwissDarkExtended : SwissLightExtended,
  textTheme: applyFontStack(
    swissTextTheme,
    family: kGroteskFamily,
    fallback: kGroteskFallback,
  ),
  shapes: KitShapes.square,
  isDark: isDark,
  themeStyle: ThemeStyle.swiss,
  cornerStyle: CornerStyle.square,
  spacing: KitSpacing.swiss,
  tagColors: tagColorsFor(ThemeStyle.swiss, isDark),
);

/// 底座预置：E-Ink（电子纸）。
///
/// 暖纸底 + 墨色 + 三档灰阶、全直角、只变色。字体走衬线栈（印刷感）。
ThemeTokens eInkThemeTokens(bool isDark) => ThemeTokens(
  colorScheme: isDark ? eInkDarkColorScheme : eInkLightColorScheme,
  extras: isDark ? eInkDarkColorSchemeExtras : eInkLightColorSchemeExtras,
  extendedColors: isDark ? EInkDarkExtended : EInkLightExtended,
  textTheme: applyFontStack(
    eInkTextTheme,
    family: kSerifFamily,
    fallback: kSerifFallback,
  ),
  shapes: KitShapes.square,
  isDark: isDark,
  themeStyle: ThemeStyle.eInk,
  cornerStyle: CornerStyle.square,
  spacing: KitSpacing.eInk,
  tagColors: tagColorsFor(ThemeStyle.eInk, isDark),
);

/// 底座预置：iOS 26（Liquid Glass 液态玻璃）。
///
/// 分组灰底 `#F2F2F7`（深色纯黑 `#000000`）+ 白分组卡 `#FFFFFF`（`#1C1C1E`）+
/// 系统蓝 `#007AFF`（`#0A84FF`）；SF Pro 字号阶梯与官方 tracking；连续圆角
/// 桶 10/12/26/28/32，胶囊按钮/底栏/玻璃浮层走 `KitShapes.pill`；弹簧动效与
/// 位移缩放在未开启系统「减少动态效果」时放行。
///
/// [highContrast] 为 true 时返回 Increase Contrast 色板（供 `MaterialApp` 的
/// `highContrastTheme` / `highContrastDarkTheme` 与系统高对比开关联动）。
///
/// 玻璃材质本身（模糊 + 镜面高光）在 `LiquidGlass` 组件里，不在 tokens 里 ——
/// 按 Apple HIG 只给功能浮层用，内容层卡片保持普通材质。
ThemeTokens ios26ThemeTokens(
  bool isDark, {
  bool highContrast = false,
  bool boldText = false,
}) {
  final baseText = boldText
      ? ios26BoldTextTheme(ios26TextTheme)
      : ios26TextTheme;
  if (highContrast) {
    return ThemeTokens(
      colorScheme: isDark
          ? ios26DarkHighContrastColorScheme
          : ios26LightHighContrastColorScheme,
      extras: isDark
          ? ios26DarkHighContrastExtras
          : ios26LightHighContrastExtras,
      extendedColors: isDark
          ? ios26DarkHighContrastExtended
          : ios26LightHighContrastExtended,
      textTheme: applyFontStack(
        baseText,
        family: kSfProFamily,
        fallback: kSfProFallback,
      ),
      shapes: KitShapes.ios26,
      isDark: isDark,
      themeStyle: ThemeStyle.ios26,
      cornerStyle: CornerStyle.rounded,
      spacing: KitSpacing.ios26,
      tagColors: tagColorsFor(ThemeStyle.ios26, isDark, highContrast: true),
      highContrast: true,
      boldText: boldText,
    );
  }
  return ThemeTokens(
    colorScheme: isDark ? ios26DarkColorScheme : ios26LightColorScheme,
    extras: isDark ? ios26DarkExtras : ios26LightExtras,
    extendedColors: isDark ? ios26DarkExtended : ios26LightExtended,
    textTheme: applyFontStack(
      baseText,
      family: kSfProFamily,
      fallback: kSfProFallback,
    ),
    shapes: KitShapes.ios26,
    isDark: isDark,
    themeStyle: ThemeStyle.ios26,
    cornerStyle: CornerStyle.rounded,
    spacing: KitSpacing.ios26,
    tagColors: tagColorsFor(ThemeStyle.ios26, isDark),
    boldText: boldText,
  );
}
