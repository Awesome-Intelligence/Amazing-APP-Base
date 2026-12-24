import 'dart:ui' show Color;

import 'package:flutter/painting.dart' show BorderRadius;
import 'package:material_ui/material_ui.dart'
    show Brightness, ColorScheme, FontWeight, TextTheme, TextStyle;
import 'package:kit/kit.dart' show ThemeStyle;
import 'package:kit/kit_ui.dart'
    show ColorSchemeExtras, CornerStyle, ExtendedColors, KitShapes, ThemeTokens;

/// iOS 26（Liquid Glass）风格色板 —— app 层自带，不依赖底座预设。
///
/// 底座的 5 套 tokens 是通用预设；这一套是 demo 的品牌主题，遵循
/// `ThemeTokens` 注释里的做法：app 自己造 tokens，不改 `kit`。
///
/// 色值取自 iOS 系统语义色：分组灰底 + 系统蓝强调 + 圆润卡片。
/// 圆角比 M3 更连续（8/10/14/18/22），更接近 iOS 的连续圆角手感。
abstract final class Ios26 {
  // ── 浅色 ──────────────────────────────────────────────
  static const Color primaryLight = Color(0xFF007AFF);
  static const Color onPrimaryLight = Color(0xFFFFFFFF);
  static const Color primaryContainerLight = Color(0xFFE5F1FF);
  static const Color onPrimaryContainerLight = Color(0xFF003A73);

  static const Color secondaryLight = Color(0xFF5856D6);
  static const Color onSecondaryLight = Color(0xFFFFFFFF);
  static const Color secondaryContainerLight = Color(0xFFE9E8FF);
  static const Color onSecondaryContainerLight = Color(0xFF1F1E5A);

  static const Color tertiaryLight = Color(0xFF30B0C7);
  static const Color onTertiaryLight = Color(0xFF00232B);
  static const Color tertiaryContainerLight = Color(0xFFDFF6FA);
  static const Color onTertiaryContainerLight = Color(0xFF00363F);

  static const Color errorLight = Color(0xFFFF3B30);
  static const Color onErrorLight = Color(0xFFFFFFFF);
  static const Color errorContainerLight = Color(0xFFFFE5E3);
  static const Color onErrorContainerLight = Color(0xFF7A0B05);

  static const Color backgroundLight = Color(0xFFF2F2F7);
  static const Color onBackgroundLight = Color(0xFF000000);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color onSurfaceLight = Color(0xFF000000);
  static const Color surfaceVariantLight = Color(0xFFF2F2F7);
  static const Color onSurfaceVariantLight = Color(0xFF6E6E73);

  static const Color outlineLight = Color(0xFFC7C7CC);
  static const Color outlineVariantLight = Color(0xFFE5E5EA);
  static const Color scrimLight = Color(0xFF000000);
  static const Color inverseSurfaceLight = Color(0xFF1C1C1E);
  static const Color inverseOnSurfaceLight = Color(0xFFF2F2F7);
  static const Color inversePrimaryLight = Color(0xFF0A84FF);
  static const Color surfaceTintLight = Color(0xFF007AFF);

  static const Color surfaceDimLight = Color(0xFFE5E5EA);
  static const Color surfaceBrightLight = Color(0xFFFFFFFF);
  static const Color surfaceContainerLowestLight = Color(0xFFFFFFFF);
  static const Color surfaceContainerLowLight = Color(0xFFF7F7FA);
  static const Color surfaceContainerLight = Color(0xFFF2F2F7);
  static const Color surfaceContainerHighLight = Color(0xFFECECF0);
  static const Color surfaceContainerHighestLight = Color(0xFFE5E5EA);

  // ── 深色 ──────────────────────────────────────────────
  static const Color primaryDark = Color(0xFF0A84FF);
  static const Color onPrimaryDark = Color(0xFFFFFFFF);
  static const Color primaryContainerDark = Color(0xFF003A73);
  static const Color onPrimaryContainerDark = Color(0xFFDCEBFF);

  static const Color secondaryDark = Color(0xFF5E5CE6);
  static const Color onSecondaryDark = Color(0xFFFFFFFF);
  static const Color secondaryContainerDark = Color(0xFF1F1E5A);
  static const Color onSecondaryContainerDark = Color(0xFFC9C8FF);

  static const Color tertiaryDark = Color(0xFF64D2FF);
  static const Color onTertiaryDark = Color(0xFF00232B);
  static const Color tertiaryContainerDark = Color(0xFF00363F);
  static const Color onTertiaryContainerDark = Color(0xFFB2ECFF);

  static const Color errorDark = Color(0xFFFF453A);
  static const Color onErrorDark = Color(0xFFFFFFFF);
  static const Color errorContainerDark = Color(0xFF4A1A16);
  static const Color onErrorContainerDark = Color(0xFFFFD9D4);

  static const Color backgroundDark = Color(0xFF000000);
  static const Color onBackgroundDark = Color(0xFFFFFFFF);
  static const Color surfaceDark = Color(0xFF1C1C1E);
  static const Color onSurfaceDark = Color(0xFFFFFFFF);
  static const Color surfaceVariantDark = Color(0xFF1C1C1E);
  static const Color onSurfaceVariantDark = Color(0xFF98989D);

  static const Color outlineDark = Color(0xFF545458);
  static const Color outlineVariantDark = Color(0xFF3A3A3C);
  static const Color scrimDark = Color(0xFF000000);
  static const Color inverseSurfaceDark = Color(0xFFF2F2F7);
  static const Color inverseOnSurfaceDark = Color(0xFF1C1C1E);
  static const Color inversePrimaryDark = Color(0xFF007AFF);
  static const Color surfaceTintDark = Color(0xFF0A84FF);

  static const Color surfaceDimDark = Color(0xFF000000);
  static const Color surfaceBrightDark = Color(0xFF2C2C2E);
  static const Color surfaceContainerLowestDark = Color(0xFF0A0A0A);
  static const Color surfaceContainerLowDark = Color(0xFF141416);
  static const Color surfaceContainerDark = Color(0xFF1C1C1E);
  static const Color surfaceContainerHighDark = Color(0xFF2C2C2E);
  static const Color surfaceContainerHighestDark = Color(0xFF3A3A3C);
}

const ColorScheme ios26LightScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Ios26.primaryLight,
  onPrimary: Ios26.onPrimaryLight,
  primaryContainer: Ios26.primaryContainerLight,
  onPrimaryContainer: Ios26.onPrimaryContainerLight,
  secondary: Ios26.secondaryLight,
  onSecondary: Ios26.onSecondaryLight,
  secondaryContainer: Ios26.secondaryContainerLight,
  onSecondaryContainer: Ios26.onSecondaryContainerLight,
  tertiary: Ios26.tertiaryLight,
  onTertiary: Ios26.onTertiaryLight,
  tertiaryContainer: Ios26.tertiaryContainerLight,
  onTertiaryContainer: Ios26.onTertiaryContainerLight,
  error: Ios26.errorLight,
  onError: Ios26.onErrorLight,
  errorContainer: Ios26.errorContainerLight,
  onErrorContainer: Ios26.onErrorContainerLight,
  surface: Ios26.surfaceLight,
  onSurface: Ios26.onSurfaceLight,
  onSurfaceVariant: Ios26.onSurfaceVariantLight,
  surfaceDim: Ios26.surfaceDimLight,
  surfaceBright: Ios26.surfaceBrightLight,
  surfaceContainerLowest: Ios26.surfaceContainerLowestLight,
  surfaceContainerLow: Ios26.surfaceContainerLowLight,
  surfaceContainer: Ios26.surfaceContainerLight,
  surfaceContainerHigh: Ios26.surfaceContainerHighLight,
  surfaceContainerHighest: Ios26.surfaceContainerHighestLight,
  outline: Ios26.outlineLight,
  outlineVariant: Ios26.outlineVariantLight,
  scrim: Ios26.scrimLight,
  inverseSurface: Ios26.inverseSurfaceLight,
  inversePrimary: Ios26.inversePrimaryLight,
  surfaceTint: Ios26.surfaceTintLight,
  onInverseSurface: Ios26.inverseOnSurfaceLight,
);

const ColorScheme ios26DarkScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Ios26.primaryDark,
  onPrimary: Ios26.onPrimaryDark,
  primaryContainer: Ios26.primaryContainerDark,
  onPrimaryContainer: Ios26.onPrimaryContainerDark,
  secondary: Ios26.secondaryDark,
  onSecondary: Ios26.onSecondaryDark,
  secondaryContainer: Ios26.secondaryContainerDark,
  onSecondaryContainer: Ios26.onSecondaryContainerDark,
  tertiary: Ios26.tertiaryDark,
  onTertiary: Ios26.onTertiaryDark,
  tertiaryContainer: Ios26.tertiaryContainerDark,
  onTertiaryContainer: Ios26.onTertiaryContainerDark,
  error: Ios26.errorDark,
  onError: Ios26.onErrorDark,
  errorContainer: Ios26.errorContainerDark,
  onErrorContainer: Ios26.onErrorContainerDark,
  surface: Ios26.surfaceDark,
  onSurface: Ios26.onSurfaceDark,
  onSurfaceVariant: Ios26.onSurfaceVariantDark,
  surfaceDim: Ios26.surfaceDimDark,
  surfaceBright: Ios26.surfaceBrightDark,
  surfaceContainerLowest: Ios26.surfaceContainerLowestDark,
  surfaceContainerLow: Ios26.surfaceContainerLowDark,
  surfaceContainer: Ios26.surfaceContainerDark,
  surfaceContainerHigh: Ios26.surfaceContainerHighDark,
  surfaceContainerHighest: Ios26.surfaceContainerHighestDark,
  outline: Ios26.outlineDark,
  outlineVariant: Ios26.outlineVariantDark,
  scrim: Ios26.scrimDark,
  inverseSurface: Ios26.inverseSurfaceDark,
  inversePrimary: Ios26.inversePrimaryDark,
  surfaceTint: Ios26.surfaceTintDark,
  onInverseSurface: Ios26.inverseOnSurfaceDark,
);

/// 语义色：系统绿 / 橙 / 靛蓝 / 黄，深浅各自取值保证对比度。
const ExtendedColors ios26LightExtended = ExtendedColors(
  success: Color(0xFF1E7A34),
  onSuccess: Color(0xFFFFFFFF),
  successContainer: Color(0xFFDFF3E4),
  onSuccessContainer: Color(0xFF0B3D1C),
  warning: Color(0xFF9A5A00),
  onWarning: Color(0xFFFFFFFF),
  warningContainer: Color(0xFFFFF0D6),
  onWarningContainer: Color(0xFF5A3200),
  aiAccent: Color(0xFF5856D6),
  aiContainer: Color(0xFFE9E8FF),
  onAiContainer: Color(0xFF1F1E5A),
  star: Color(0xFFA67C00),
);

const ExtendedColors ios26DarkExtended = ExtendedColors(
  success: Color(0xFF30D158),
  onSuccess: Color(0xFF06210F),
  successContainer: Color(0xFF1C3D26),
  onSuccessContainer: Color(0xFF7BE89B),
  warning: Color(0xFFFF9F0A),
  onWarning: Color(0xFF2B1A00),
  warningContainer: Color(0xFF4A3208),
  onWarningContainer: Color(0xFFFFC46B),
  aiAccent: Color(0xFF7D7CFF),
  aiContainer: Color(0xFF23225E),
  onAiContainer: Color(0xFFC9C8FF),
  star: Color(0xFFFFD60A),
);

/// 标签色板：6 个核心色调，取自 iOS 系统色。
const Map<String, Color> ios26LightTagColors = <String, Color>{
  'neutral': Color(0xFF6E6E73),
  'rose': Color(0xFFD70015),
  'sage': Color(0xFF1E7A34),
  'mauve': Color(0xFF8944AB),
  'clay': Color(0xFFC7740A),
  'slate': Color(0xFF0071E3),
};

const Map<String, Color> ios26DarkTagColors = <String, Color>{
  'neutral': Color(0xFFAEAEB2),
  'rose': Color(0xFFFF6961),
  'sage': Color(0xFF30D158),
  'mauve': Color(0xFFBF5AF2),
  'clay': Color(0xFFFF9F0A),
  'slate': Color(0xFF64D2FF),
};

final KitShapes ios26Shapes = KitShapes(
  extraSmall: BorderRadius.circular(8),
  small: BorderRadius.circular(10),
  medium: BorderRadius.circular(14),
  large: BorderRadius.circular(18),
  extraLarge: BorderRadius.circular(22),
);

/// iOS 排版：SF Pro 的字号阶梯，无衬线，字重克制。
const TextTheme ios26TextTheme = TextTheme(
  displayLarge: TextStyle(fontWeight: FontWeight.w700, height: 1.15, fontSize: 40, letterSpacing: -0.4),
  displayMedium: TextStyle(fontWeight: FontWeight.w700, height: 1.2, fontSize: 34, letterSpacing: -0.3),
  displaySmall: TextStyle(fontWeight: FontWeight.w600, height: 1.25, fontSize: 28, letterSpacing: -0.2),
  headlineLarge: TextStyle(fontWeight: FontWeight.w600, height: 1.25, fontSize: 28, letterSpacing: -0.2),
  headlineMedium: TextStyle(fontWeight: FontWeight.w600, height: 1.3, fontSize: 24, letterSpacing: -0.2),
  headlineSmall: TextStyle(fontWeight: FontWeight.w600, height: 1.35, fontSize: 20, letterSpacing: 0),
  titleLarge: TextStyle(fontWeight: FontWeight.w600, height: 1.3, fontSize: 20, letterSpacing: 0),
  titleMedium: TextStyle(fontWeight: FontWeight.w600, height: 1.35, fontSize: 16, letterSpacing: -0.1),
  titleSmall: TextStyle(fontWeight: FontWeight.w500, height: 1.4, fontSize: 14, letterSpacing: 0),
  bodyLarge: TextStyle(fontWeight: FontWeight.w400, height: 1.45, fontSize: 16, letterSpacing: -0.1),
  bodyMedium: TextStyle(fontWeight: FontWeight.w400, height: 1.45, fontSize: 14, letterSpacing: -0.1),
  bodySmall: TextStyle(fontWeight: FontWeight.w400, height: 1.4, fontSize: 12, letterSpacing: 0),
  labelLarge: TextStyle(fontWeight: FontWeight.w500, height: 1.4, fontSize: 14, letterSpacing: 0),
  labelMedium: TextStyle(fontWeight: FontWeight.w500, height: 1.35, fontSize: 12, letterSpacing: 0),
  labelSmall: TextStyle(fontWeight: FontWeight.w500, height: 1.35, fontSize: 11, letterSpacing: 0),
);

/// 生成一套 iOS26 tokens；明暗各调一次。
ThemeTokens ios26Tokens(bool isDark) => ThemeTokens(
      colorScheme: isDark ? ios26DarkScheme : ios26LightScheme,
      extras: isDark
          ? const ColorSchemeExtras(
              background: Ios26.backgroundDark,
              onBackground: Ios26.onBackgroundDark,
              surfaceVariant: Ios26.surfaceVariantDark,
            )
          : const ColorSchemeExtras(
              background: Ios26.backgroundLight,
              onBackground: Ios26.onBackgroundLight,
              surfaceVariant: Ios26.surfaceVariantLight,
            ),
      extendedColors: isDark ? ios26DarkExtended : ios26LightExtended,
      textTheme: ios26TextTheme,
      shapes: ios26Shapes,
      isDark: isDark,
      // 复用 macOS 风格位：底座里 `themeStyle == macOS` 的分支（毛玻璃色调分发）
      // 正好贴合 Liquid Glass，让风格化组件走最接近的路径。
      themeStyle: ThemeStyle.macOS,
      cornerStyle: CornerStyle.rounded,
      tagColors: isDark ? ios26DarkTagColors : ios26LightTagColors,
    );
