// 主题色板 —— 各预设风格的颜色槽位。
// 已有取值别改（下游主题会跟着变）；新增风格在这里加一套。
// ignore_for_file: constant_identifier_names

import 'dart:ui' show Color;

import 'extended_colors.dart';

/// Swiss 风格的一套颜色槽位。
abstract final class Swiss {
  static const Color redInk = Color(0xFFC40000);
  static const Color redOnDark = Color(0xFFFF3B30);
  static const Color redBlock = Color(0xFFFF0000);
  static const Color primaryLight = Color(0xFF000000);
  static const Color onPrimaryLight = Color(0xFFFFFFFF);
  static const Color primaryContainerLight = Color(0xFF000000);
  static const Color onPrimaryContainerLight = Color(0xFFFFFFFF);
  static const Color secondaryLight = Color(0xFF0057B8);
  static const Color onSecondaryLight = Color(0xFFFFFFFF);
  static const Color secondaryContainerLight = Color(0xFFE3ECFA);
  static const Color onSecondaryContainerLight = Color(0xFF003061);
  static const Color tertiaryLight = Color(0xFFFFCC00);
  static const Color onTertiaryLight = Color(0xFF000000);
  static const Color tertiaryContainerLight = Color(0xFFFFCC00);
  static const Color onTertiaryContainerLight = Color(0xFF000000);
  static const Color errorLight = Color(0xFFC40000);
  static const Color onErrorLight = Color(0xFFFFFFFF);
  static const Color errorContainerLight = Color(0xFFFFE5E5);
  static const Color onErrorContainerLight = Color(0xFF5C0000);
  static const Color backgroundLight = Color(0xFFFFFFFF);
  static const Color onBackgroundLight = Color(0xFF000000);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color onSurfaceLight = Color(0xFF000000);
  static const Color surfaceVariantLight = Color(0xFFF0F0F0);
  static const Color onSurfaceVariantLight = Color(0xFF4A4A4A);
  static const Color outlineLight = Color(0xFF000000);
  static const Color outlineVariantLight = Color(0xFFD4D4D4);
  static const Color scrimLight = Color(0xFF000000);
  static const Color inverseSurfaceLight = Color(0xFF000000);
  static const Color inverseOnSurfaceLight = Color(0xFFFFFFFF);
  static const Color inversePrimaryLight = Color(0xFFFFFFFF);
  static const Color surfaceTintLight = Color(0xFFFFFFFF);
  static const Color surfaceDimLight = Color(0xFFD9D9D9);
  static const Color surfaceBrightLight = Color(0xFFFFFFFF);
  static const Color surfaceContainerLowestLight = Color(0xFFFFFFFF);
  static const Color surfaceContainerLowLight = Color(0xFFFAFAFA);
  static const Color surfaceContainerLight = Color(0xFFF5F5F5);
  static const Color surfaceContainerHighLight = Color(0xFFF0F0F0);
  static const Color surfaceContainerHighestLight = Color(0xFFE6E6E6);
  static const Color primaryDark = Color(0xFFFFFFFF);
  static const Color onPrimaryDark = Color(0xFF000000);
  static const Color primaryContainerDark = Color(0xFFFFFFFF);
  static const Color onPrimaryContainerDark = Color(0xFF000000);
  static const Color secondaryDark = Color(0xFF5B9BE0);
  static const Color onSecondaryDark = Color(0xFF000000);
  static const Color secondaryContainerDark = Color(0xFF12304F);
  static const Color onSecondaryContainerDark = Color(0xFFCFE2FF);
  static const Color tertiaryDark = Color(0xFFFFCC00);
  static const Color onTertiaryDark = Color(0xFF000000);
  static const Color tertiaryContainerDark = Color(0xFF4A3B00);
  static const Color onTertiaryContainerDark = Color(0xFFFFE680);
  static const Color errorDark = Color(0xFFFF6B6B);
  static const Color onErrorDark = Color(0xFF3A0000);
  static const Color errorContainerDark = Color(0xFF5C0000);
  static const Color onErrorContainerDark = Color(0xFFFFD9D9);
  static const Color backgroundDark = Color(0xFF000000);
  static const Color onBackgroundDark = Color(0xFFFFFFFF);
  static const Color surfaceDark = Color(0xFF000000);
  static const Color onSurfaceDark = Color(0xFFFFFFFF);
  static const Color surfaceVariantDark = Color(0xFF1A1A1A);
  static const Color onSurfaceVariantDark = Color(0xFFBFBFBF);
  static const Color outlineDark = Color(0xFFFFFFFF);
  static const Color outlineVariantDark = Color(0xFF3D3D3D);
  static const Color scrimDark = Color(0xFF000000);
  static const Color inverseSurfaceDark = Color(0xFFFFFFFF);
  static const Color inverseOnSurfaceDark = Color(0xFF000000);
  static const Color inversePrimaryDark = Color(0xFF000000);
  static const Color surfaceTintDark = Color(0xFF000000);
  static const Color surfaceDimDark = Color(0xFF000000);
  static const Color surfaceBrightDark = Color(0xFF1F1F1F);
  static const Color surfaceContainerLowestDark = Color(0xFF000000);
  static const Color surfaceContainerLowDark = Color(0xFF0D0D0D);
  static const Color surfaceContainerDark = Color(0xFF141414);
  static const Color surfaceContainerHighDark = Color(0xFF1F1F1F);
  static const Color surfaceContainerHighestDark = Color(0xFF2A2A2A);
}

/// E-Ink 风格的一套颜色槽位。
abstract final class EInk {
  static const Color paper = Color(0xFFF5F3EA);
  static const Color ink = Color(0xFF20211E);
  static const Color graphite = Color(0xFF555750);
  static const Color rule = Color(0xFFBAB9B0);
  static const Color panel = Color(0xFFE6E4DA);
  static const Color primaryLight = ink;
  static const Color onPrimaryLight = paper;
  static const Color primaryContainerLight = panel;
  static const Color onPrimaryContainerLight = ink;
  static const Color secondaryLight = graphite;
  static const Color onSecondaryLight = paper;
  static const Color secondaryContainerLight = panel;
  static const Color onSecondaryContainerLight = ink;
  static const Color tertiaryLight = graphite;
  static const Color onTertiaryLight = paper;
  static const Color tertiaryContainerLight = Color(0xFFEDEBE2);
  static const Color onTertiaryContainerLight = ink;
  static const Color errorLight = ink;
  static const Color onErrorLight = paper;
  static const Color errorContainerLight = panel;
  static const Color onErrorContainerLight = ink;
  static const Color backgroundLight = paper;
  static const Color onBackgroundLight = ink;
  static const Color surfaceLight = paper;
  static const Color onSurfaceLight = ink;
  static const Color surfaceVariantLight = panel;
  static const Color onSurfaceVariantLight = graphite;
  static const Color outlineLight = graphite;
  static const Color outlineVariantLight = rule;
  static const Color scrimLight = ink;
  static const Color inverseSurfaceLight = ink;
  static const Color inverseOnSurfaceLight = paper;
  static const Color inversePrimaryLight = paper;
  static const Color surfaceTintLight = paper;
  static const Color surfaceDimLight = panel;
  static const Color surfaceBrightLight = Color(0xFFFAF9F2);
  static const Color surfaceContainerLowestLight = Color(0xFFFBFAF3);
  static const Color surfaceContainerLowLight = Color(0xFFF0EEE4);
  static const Color surfaceContainerLight = Color(0xFFEAE8DE);
  static const Color surfaceContainerHighLight = panel;
  static const Color surfaceContainerHighestLight = Color(0xFFDBD9CD);
  static const Color primaryDark = paper;
  static const Color onPrimaryDark = ink;
  static const Color primaryContainerDark = Color(0xFF34332E);
  static const Color onPrimaryContainerDark = paper;
  static const Color secondaryDark = rule;
  static const Color onSecondaryDark = ink;
  static const Color secondaryContainerDark = Color(0xFF2C2B26);
  static const Color onSecondaryContainerDark = panel;
  static const Color tertiaryDark = rule;
  static const Color onTertiaryDark = ink;
  static const Color tertiaryContainerDark = Color(0xFF34332E);
  static const Color onTertiaryContainerDark = panel;
  static const Color errorDark = paper;
  static const Color onErrorDark = ink;
  static const Color errorContainerDark = Color(0xFF34332E);
  static const Color onErrorContainerDark = paper;
  static const Color backgroundDark = ink;
  static const Color onBackgroundDark = paper;
  static const Color surfaceDark = ink;
  static const Color onSurfaceDark = paper;
  static const Color surfaceVariantDark = Color(0xFF2C2B26);
  static const Color onSurfaceVariantDark = rule;
  static const Color outlineDark = rule;
  static const Color outlineVariantDark = Color(0xFF3A3833);
  static const Color scrimDark = Color(0xFF000000);
  static const Color inverseSurfaceDark = paper;
  static const Color inverseOnSurfaceDark = ink;
  static const Color inversePrimaryDark = ink;
  static const Color surfaceTintDark = ink;
  static const Color surfaceDimDark = Color(0xFF171614);
  static const Color surfaceBrightDark = Color(0xFF34332E);
  static const Color surfaceContainerLowestDark = Color(0xFF171614);
  static const Color surfaceContainerLowDark = Color(0xFF1E1D1A);
  static const Color surfaceContainerDark = Color(0xFF262522);
  static const Color surfaceContainerHighDark = Color(0xFF2F2E2A);
  static const Color surfaceContainerHighestDark = Color(0xFF3A3833);
}

/// Swiss 浅色扩展色。
const ExtendedColors SwissLightExtended = ExtendedColors(
  success: Color(0xFF1B7A4B),
  onSuccess: Color(0xFFFFFFFF),
  successContainer: Color(0xFFDFF2E6),
  onSuccessContainer: Color(0xFF0F5132),
  warning: Color(0xFF8A5A00),
  onWarning: Color(0xFFFFFFFF),
  warningContainer: Color(0xFFFFF0D0),
  onWarningContainer: Color(0xFF5A3A00),
  aiAccent: Color(0xFF0057B8),
  aiContainer: Color(0xFFE3ECFA),
  onAiContainer: Color(0xFF003061),
  star: Color(0xFF6C3B00),
);

/// Swiss 深色扩展色。
const ExtendedColors SwissDarkExtended = ExtendedColors(
  success: Color(0xFF6BCB96),
  onSuccess: Color(0xFF003822),
  successContainer: Color(0xFF1B4D35),
  onSuccessContainer: Color(0xFF8FE3BC),
  warning: Color(0xFFE8B84B),
  onWarning: Color(0xFF3F2D00),
  warningContainer: Color(0xFF57430F),
  onWarningContainer: Color(0xFFFFD98A),
  aiAccent: Color(0xFF5B9BE0),
  aiContainer: Color(0xFF12304F),
  onAiContainer: Color(0xFFCFE2FF),
  star: Color(0xFFC08A3E),
);

/// E-Ink 浅色扩展色。
const ExtendedColors EInkLightExtended = ExtendedColors(
  success: Color(0xFF6E6D64),
  onSuccess: Color(0xFF20211E),
  successContainer: Color(0xFFE6E4DA),
  onSuccessContainer: Color(0xFF3A3A34),
  warning: Color(0xFF45463F),
  onWarning: Color(0xFFF5F3EA),
  warningContainer: Color(0xFFEDEBE2),
  onWarningContainer: Color(0xFF3A3A34),
  aiAccent: Color(0xFF20211E),
  aiContainer: Color(0xFFE6E4DA),
  onAiContainer: Color(0xFF20211E),
  star: Color(0xFF555750),
);

/// E-Ink 深色扩展色。
const ExtendedColors EInkDarkExtended = ExtendedColors(
  success: Color(0xFFA9A79C),
  onSuccess: Color(0xFF20211E),
  successContainer: Color(0xFF34332E),
  onSuccessContainer: Color(0xFFD8D6CC),
  warning: Color(0xFFE8E6DB),
  onWarning: Color(0xFF20211E),
  warningContainer: Color(0xFF45443D),
  onWarningContainer: Color(0xFFE0DED4),
  aiAccent: Color(0xFFF5F3EA),
  aiContainer: Color(0xFF34332E),
  onAiContainer: Color(0xFFF5F3EA),
  star: Color(0xFFBAB9B0),
);

/// 浅色扩展色。
const ExtendedColors LightExtended = ExtendedColors(
  success: Color(0xFF2D6A4F),
  onSuccess: Color(0xFFFFFFFF),
  successContainer: Color(0xFFD8F3E4),
  onSuccessContainer: Color(0xFF0A3D24),
  warning: Color(0xFFB75D00),
  onWarning: Color(0xFFFFFFFF),
  warningContainer: Color(0xFFFFECCF),
  onWarningContainer: Color(0xFF6B3C00),
  aiAccent: Color(0xFF5E35B1),
  aiContainer: Color(0xFFEDE7F6),
  onAiContainer: Color(0xFF241436),
  star: Color(0xFFC77800),
);

/// 深色扩展色。
const ExtendedColors DarkExtended = ExtendedColors(
  success: Color(0xFF6BCB96),
  onSuccess: Color(0xFF003822),
  successContainer: Color(0xFF1B4D35),
  onSuccessContainer: Color(0xFF8FE3BC),
  warning: Color(0xFFFFB95C),
  onWarning: Color(0xFF462900),
  warningContainer: Color(0xFF6B3900),
  onWarningContainer: Color(0xFFFFD98A),
  aiAccent: Color(0xFFB39DDB),
  aiContainer: Color(0xFF3D2B6B),
  onAiContainer: Color(0xFFEDE7F6),
  star: Color(0xFFFFD54F),
);
