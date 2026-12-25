// ColorScheme（各预设风格 × 深浅）+ 通用标签色板。
// 改色值请连同 palettes.dart 一起改，两边对不上会出「组件一个色、页面另一个色」。
// 源：palettes.dart（色板 + 标签色板）
//
// 槽位映射：inverseOnSurface -> onInverseSurface；
// background / onBackground / surfaceVariant 在 Flutter 已废弃，
// 但它们与 surface / onSurface / surfaceContainerHighest **取值不同**，
// 所以单独放 ColorSchemeExtras，避免页面底色和卡片底色被抹平成同一个色。

import 'dart:ui' show Color;

import 'package:material_ui/material_ui.dart' show Brightness, ColorScheme;

import 'palettes.dart';

/// Flutter ColorScheme 已废弃、但主题里独立取值的三项。
class ColorSchemeExtras {
  const ColorSchemeExtras({
    required this.background,
    required this.onBackground,
    required this.surfaceVariant,
  });

  /// 页面底色（对应 `colorScheme.background`）。
  final Color background;

  /// 页面底色上的文字色。
  final Color onBackground;

  /// `surfaceVariant`（Flutter 建议改用 surfaceContainerHighest）。
  final Color surfaceVariant;
}

/// Swiss 浅色配色方案。
const ColorScheme swissLightColorScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Swiss.primaryLight,
  onPrimary: Swiss.onPrimaryLight,
  primaryContainer: Swiss.primaryContainerLight,
  onPrimaryContainer: Swiss.onPrimaryContainerLight,
  secondary: Swiss.secondaryLight,
  onSecondary: Swiss.onSecondaryLight,
  secondaryContainer: Swiss.secondaryContainerLight,
  onSecondaryContainer: Swiss.onSecondaryContainerLight,
  tertiary: Swiss.tertiaryLight,
  onTertiary: Swiss.onTertiaryLight,
  tertiaryContainer: Swiss.tertiaryContainerLight,
  onTertiaryContainer: Swiss.onTertiaryContainerLight,
  error: Swiss.errorLight,
  onError: Swiss.onErrorLight,
  errorContainer: Swiss.errorContainerLight,
  onErrorContainer: Swiss.onErrorContainerLight,
  surface: Swiss.surfaceLight,
  onSurface: Swiss.onSurfaceLight,
  onSurfaceVariant: Swiss.onSurfaceVariantLight,
  surfaceDim: Swiss.surfaceDimLight,
  surfaceBright: Swiss.surfaceBrightLight,
  surfaceContainerLowest: Swiss.surfaceContainerLowestLight,
  surfaceContainerLow: Swiss.surfaceContainerLowLight,
  surfaceContainer: Swiss.surfaceContainerLight,
  surfaceContainerHigh: Swiss.surfaceContainerHighLight,
  surfaceContainerHighest: Swiss.surfaceContainerHighestLight,
  outline: Swiss.outlineLight,
  outlineVariant: Swiss.outlineVariantLight,
  scrim: Swiss.scrimLight,
  inverseSurface: Swiss.inverseSurfaceLight,
  inversePrimary: Swiss.inversePrimaryLight,
  surfaceTint: Swiss.surfaceTintLight,
  onInverseSurface: Swiss.inverseOnSurfaceLight,
);

const ColorSchemeExtras swissLightColorSchemeExtras = ColorSchemeExtras(
  background: Swiss.backgroundLight,
  onBackground: Swiss.onBackgroundLight,
  surfaceVariant: Swiss.surfaceVariantLight,
);

/// Swiss 深色配色方案。
const ColorScheme swissDarkColorScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Swiss.primaryDark,
  onPrimary: Swiss.onPrimaryDark,
  primaryContainer: Swiss.primaryContainerDark,
  onPrimaryContainer: Swiss.onPrimaryContainerDark,
  secondary: Swiss.secondaryDark,
  onSecondary: Swiss.onSecondaryDark,
  secondaryContainer: Swiss.secondaryContainerDark,
  onSecondaryContainer: Swiss.onSecondaryContainerDark,
  tertiary: Swiss.tertiaryDark,
  onTertiary: Swiss.onTertiaryDark,
  tertiaryContainer: Swiss.tertiaryContainerDark,
  onTertiaryContainer: Swiss.onTertiaryContainerDark,
  error: Swiss.errorDark,
  onError: Swiss.onErrorDark,
  errorContainer: Swiss.errorContainerDark,
  onErrorContainer: Swiss.onErrorContainerDark,
  surface: Swiss.surfaceDark,
  onSurface: Swiss.onSurfaceDark,
  onSurfaceVariant: Swiss.onSurfaceVariantDark,
  surfaceDim: Swiss.surfaceDimDark,
  surfaceBright: Swiss.surfaceBrightDark,
  surfaceContainerLowest: Swiss.surfaceContainerLowestDark,
  surfaceContainerLow: Swiss.surfaceContainerLowDark,
  surfaceContainer: Swiss.surfaceContainerDark,
  surfaceContainerHigh: Swiss.surfaceContainerHighDark,
  surfaceContainerHighest: Swiss.surfaceContainerHighestDark,
  outline: Swiss.outlineDark,
  outlineVariant: Swiss.outlineVariantDark,
  scrim: Swiss.scrimDark,
  inverseSurface: Swiss.inverseSurfaceDark,
  inversePrimary: Swiss.inversePrimaryDark,
  surfaceTint: Swiss.surfaceTintDark,
  onInverseSurface: Swiss.inverseOnSurfaceDark,
);

const ColorSchemeExtras swissDarkColorSchemeExtras = ColorSchemeExtras(
  background: Swiss.backgroundDark,
  onBackground: Swiss.onBackgroundDark,
  surfaceVariant: Swiss.surfaceVariantDark,
);

/// E-Ink 浅色配色方案。
const ColorScheme eInkLightColorScheme = ColorScheme(
  brightness: Brightness.light,
  primary: EInk.primaryLight,
  onPrimary: EInk.onPrimaryLight,
  primaryContainer: EInk.primaryContainerLight,
  onPrimaryContainer: EInk.onPrimaryContainerLight,
  secondary: EInk.secondaryLight,
  onSecondary: EInk.onSecondaryLight,
  secondaryContainer: EInk.secondaryContainerLight,
  onSecondaryContainer: EInk.onSecondaryContainerLight,
  tertiary: EInk.tertiaryLight,
  onTertiary: EInk.onTertiaryLight,
  tertiaryContainer: EInk.tertiaryContainerLight,
  onTertiaryContainer: EInk.onTertiaryContainerLight,
  error: EInk.errorLight,
  onError: EInk.onErrorLight,
  errorContainer: EInk.errorContainerLight,
  onErrorContainer: EInk.onErrorContainerLight,
  surface: EInk.surfaceLight,
  onSurface: EInk.onSurfaceLight,
  onSurfaceVariant: EInk.onSurfaceVariantLight,
  surfaceDim: EInk.surfaceDimLight,
  surfaceBright: EInk.surfaceBrightLight,
  surfaceContainerLowest: EInk.surfaceContainerLowestLight,
  surfaceContainerLow: EInk.surfaceContainerLowLight,
  surfaceContainer: EInk.surfaceContainerLight,
  surfaceContainerHigh: EInk.surfaceContainerHighLight,
  surfaceContainerHighest: EInk.surfaceContainerHighestLight,
  outline: EInk.outlineLight,
  outlineVariant: EInk.outlineVariantLight,
  scrim: EInk.scrimLight,
  inverseSurface: EInk.inverseSurfaceLight,
  inversePrimary: EInk.inversePrimaryLight,
  surfaceTint: EInk.surfaceTintLight,
  onInverseSurface: EInk.inverseOnSurfaceLight,
);

const ColorSchemeExtras eInkLightColorSchemeExtras = ColorSchemeExtras(
  background: EInk.backgroundLight,
  onBackground: EInk.onBackgroundLight,
  surfaceVariant: EInk.surfaceVariantLight,
);

/// E-Ink 深色配色方案。
const ColorScheme eInkDarkColorScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: EInk.primaryDark,
  onPrimary: EInk.onPrimaryDark,
  primaryContainer: EInk.primaryContainerDark,
  onPrimaryContainer: EInk.onPrimaryContainerDark,
  secondary: EInk.secondaryDark,
  onSecondary: EInk.onSecondaryDark,
  secondaryContainer: EInk.secondaryContainerDark,
  onSecondaryContainer: EInk.onSecondaryContainerDark,
  tertiary: EInk.tertiaryDark,
  onTertiary: EInk.onTertiaryDark,
  tertiaryContainer: EInk.tertiaryContainerDark,
  onTertiaryContainer: EInk.onTertiaryContainerDark,
  error: EInk.errorDark,
  onError: EInk.onErrorDark,
  errorContainer: EInk.errorContainerDark,
  onErrorContainer: EInk.onErrorContainerDark,
  surface: EInk.surfaceDark,
  onSurface: EInk.onSurfaceDark,
  onSurfaceVariant: EInk.onSurfaceVariantDark,
  surfaceDim: EInk.surfaceDimDark,
  surfaceBright: EInk.surfaceBrightDark,
  surfaceContainerLowest: EInk.surfaceContainerLowestDark,
  surfaceContainerLow: EInk.surfaceContainerLowDark,
  surfaceContainer: EInk.surfaceContainerDark,
  surfaceContainerHigh: EInk.surfaceContainerHighDark,
  surfaceContainerHighest: EInk.surfaceContainerHighestDark,
  outline: EInk.outlineDark,
  outlineVariant: EInk.outlineVariantDark,
  scrim: EInk.scrimDark,
  inverseSurface: EInk.inverseSurfaceDark,
  inversePrimary: EInk.inversePrimaryDark,
  surfaceTint: EInk.surfaceTintDark,
  onInverseSurface: EInk.inverseOnSurfaceDark,
);

const ColorSchemeExtras eInkDarkColorSchemeExtras = ColorSchemeExtras(
  background: EInk.backgroundDark,
  onBackground: EInk.onBackgroundDark,
  surfaceVariant: EInk.surfaceVariantDark,
);

// ── 标签色板（6 个核心色调）──────────────────────────────
/// 色板键名顺序即标签色板顺序，neutral 是默认色。
const List<String> tagColorNames = <String>[
  'neutral',
  'rose',
  'sage',
  'mauve',
  'clay',
  'slate',
];

/// 浅色标签色板。
const Map<String, Color> lightTagColors = <String, Color>{
  'neutral': Color(0xFF5A5A5A),
  'rose': Color(0xFFB87070),
  'sage': Color(0xFF5B7A5B),
  'mauve': Color(0xFF8B6B8B),
  'clay': Color(0xFFAD7A5A),
  'slate': Color(0xFF6B7A8A),
};

/// 深色标签色板。
const Map<String, Color> darkTagColors = <String, Color>{
  'neutral': Color(0xFFA0A0A0),
  'rose': Color(0xFFD0A0A0),
  'sage': Color(0xFFB0C9A0),
  'mauve': Color(0xFFD0A8D0),
  'clay': Color(0xFFD8B8A0),
  'slate': Color(0xFFA0B8C8),
};

/// Swiss 浅色标签色板。
const Map<String, Color> swissLightTagColors = <String, Color>{
  'neutral': Color(0xFF000000),
  'rose': Swiss.redInk,
  'sage': Color(0xFF1B7A4B),
  'mauve': Color(0xFF5C3D91),
  'clay': Color(0xFF8A5A00),
  'slate': Color(0xFF0057B8),
};

/// Swiss 深色标签色板。
const Map<String, Color> swissDarkTagColors = <String, Color>{
  'neutral': Color(0xFFFFFFFF),
  'rose': Color(0xFFFF6B6B),
  'sage': Color(0xFF6BCB96),
  'mauve': Color(0xFFB79BEA),
  'clay': Color(0xFFE8B84B),
  'slate': Color(0xFF7FB0F0),
};

/// E-Ink 浅色标签色板。
const Map<String, Color> eInkLightTagColors = <String, Color>{
  'neutral': Color(0xFF555750),
  'rose': Color(0xFF5E5F57),
  'sage': Color(0xFF67685F),
  'mauve': Color(0xFF707167),
  'clay': Color(0xFF797A6F),
  'slate': Color(0xFF828377),
};

/// E-Ink 深色标签色板。
const Map<String, Color> eInkDarkTagColors = <String, Color>{
  'neutral': Color(0xFFBAB9B0),
  'rose': Color(0xFFADACA2),
  'sage': Color(0xFFA0A096),
  'mauve': Color(0xFF939389),
  'clay': Color(0xFF86857C),
  'slate': Color(0xFF797870),
};
