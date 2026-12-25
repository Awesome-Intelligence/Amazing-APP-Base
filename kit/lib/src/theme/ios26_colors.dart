import 'dart:ui' show Color;

import 'package:material_ui/material_ui.dart' show Brightness, ColorScheme;

import 'color_schemes.dart' show ColorSchemeExtras;
import 'extended_colors.dart' show ExtendedColors;

/// iOS 26 系统色与语义色（Apple HIG 原值）。
///
/// 与 macOS 预设分开：macOS 是三档灰 + 无阴影；iOS 26 是「分组灰底 + 白分组卡 +
/// 系统蓝强调 + 玻璃功能层」。
abstract final class Ios26Colors {
  // ── 系统色（浅色） ──────────────────────────────────────────
  static const Color blueLight = Color(0xFF007AFF);
  static const Color greenLight = Color(0xFF34C759);
  static const Color indigoLight = Color(0xFF5856D6);
  static const Color orangeLight = Color(0xFFFF9500);
  static const Color pinkLight = Color(0xFFFF2D55);
  static const Color purpleLight = Color(0xFFAF52DE);
  static const Color redLight = Color(0xFFFF3B30);
  static const Color tealLight = Color(0xFF30B0C7);
  static const Color yellowLight = Color(0xFFCC9A00);
  static const Color yellowVividLight = Color(0xFFFFCC00);
  static const Color mintLight = Color(0xFF00C7BE);
  static const Color cyanLight = Color(0xFF32ADE6);

  // ── 系统色（深色） ──────────────────────────────────────────
  static const Color blueDark = Color(0xFF0A84FF);
  static const Color greenDark = Color(0xFF30D158);
  static const Color indigoDark = Color(0xFF5E5CE6);
  static const Color orangeDark = Color(0xFFFF9F0A);
  static const Color pinkDark = Color(0xFFFF375F);
  static const Color purpleDark = Color(0xFFBF5AF2);
  static const Color redDark = Color(0xFFFF453A);
  static const Color tealDark = Color(0xFF64D2FF);
  static const Color yellowDark = Color(0xFFFFD60A);
  static const Color mintDark = Color(0xFF63E6E2);
  static const Color cyanDark = Color(0xFF55BEF0);

  // ── 灰阶（systemGray / 2 / 3 / 4 / 5 / 6） ───────────────────
  static const Color grayLight = Color(0xFF8E8E93);
  static const Color gray2Light = Color(0xFFAEAEB2);
  static const Color gray3Light = Color(0xFFC7C7CC);
  static const Color gray4Light = Color(0xFFD1D1D6);
  static const Color gray5Light = Color(0xFFE5E5EA);
  static const Color gray6Light = Color(0xFFF2F2F7);

  static const Color gray2Dark = Color(0xFF636366);
  static const Color gray3Dark = Color(0xFF48484A);
  static const Color gray4Dark = Color(0xFF3A3A3C);
  static const Color gray5Dark = Color(0xFF2C2C2E);
  static const Color gray6Dark = Color(0xFF1C1C1E);

  // ── 背景与标签 ──────────────────────────────────────────────
  static const Color backgroundLight = Color(0xFFF2F2F7);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color labelLight = Color(0xFF000000);
  static const Color secondaryLabelLight = Color(0xFF6C6C70);

  static const Color backgroundDark = Color(0xFF000000);
  static const Color cardDark = Color(0xFF1C1C1E);
  static const Color elevatedDark = Color(0xFF2C2C2E);
  static const Color labelDark = Color(0xFFFFFFFF);
  static const Color secondaryLabelDark = Color(0xFF9E9EA4);

  /// iOS 三级填充色（`rgba(118,118,128,0.12)`）—— 输入框、搜索框、未选中开关底色。
  static const Color fillLight = Color(0x1F767680);
  static const Color fillDark = Color(0x3D767680);

  /// 发丝分隔线（`rgba(60,60,67,0.12)` 的近似实色 / 深色的 `systemGray3` 调淡）。
  static const Color separatorLight = Color(0xFFE5E5EA);
  static const Color separatorDark = Color(0xFF38383A);
}

const ColorScheme ios26LightColorScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Ios26Colors.blueLight,
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFE5F1FF),
  onPrimaryContainer: Color(0xFF003A73),
  secondary: Ios26Colors.indigoLight,
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFE9E8FF),
  onSecondaryContainer: Color(0xFF1F1E5A),
  tertiary: Ios26Colors.tealLight,
  onTertiary: Color(0xFF00232B),
  tertiaryContainer: Color(0xFFDFF6FA),
  onTertiaryContainer: Color(0xFF00363F),
  error: Ios26Colors.redLight,
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFFFE5E3),
  onErrorContainer: Color(0xFF7A0B05),
  surface: Ios26Colors.cardLight,
  onSurface: Ios26Colors.labelLight,
  onSurfaceVariant: Ios26Colors.secondaryLabelLight,
  surfaceDim: Ios26Colors.gray5Light,
  surfaceBright: Color(0xFFFFFFFF),
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: Color(0xFFF9F9FB),
  surfaceContainer: Color(0xFFFFFFFF),
  surfaceContainerHigh: Ios26Colors.backgroundLight,
  surfaceContainerHighest: Ios26Colors.gray5Light,
  outline: Ios26Colors.gray3Light,
  outlineVariant: Ios26Colors.separatorLight,
  scrim: Color(0x80000000),
  inverseSurface: Ios26Colors.gray6Dark,
  inversePrimary: Ios26Colors.blueDark,
  surfaceTint: Ios26Colors.blueLight,
  onInverseSurface: Color(0xFFF2F2F7),
);

const ColorScheme ios26DarkColorScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Ios26Colors.blueDark,
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFF003A73),
  onPrimaryContainer: Color(0xFFDCEBFF),
  secondary: Ios26Colors.indigoDark,
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFF262459),
  onSecondaryContainer: Color(0xFFC9C8FF),
  tertiary: Ios26Colors.tealDark,
  onTertiary: Color(0xFF00232B),
  tertiaryContainer: Color(0xFF00363F),
  onTertiaryContainer: Color(0xFFB2ECFF),
  error: Ios26Colors.redDark,
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFF4A1A16),
  onErrorContainer: Color(0xFFFFD9D4),
  surface: Ios26Colors.cardDark,
  onSurface: Ios26Colors.labelDark,
  onSurfaceVariant: Ios26Colors.secondaryLabelDark,
  surfaceDim: Color(0xFF000000),
  surfaceBright: Ios26Colors.elevatedDark,
  surfaceContainerLowest: Color(0xFF0A0A0A),
  surfaceContainerLow: Color(0xFF141416),
  surfaceContainer: Ios26Colors.cardDark,
  surfaceContainerHigh: Ios26Colors.elevatedDark,
  surfaceContainerHighest: Ios26Colors.gray4Dark,
  outline: Ios26Colors.gray3Dark,
  outlineVariant: Ios26Colors.separatorDark,
  scrim: Color(0x99000000),
  inverseSurface: Color(0xFFF2F2F7),
  inversePrimary: Ios26Colors.blueLight,
  surfaceTint: Ios26Colors.blueDark,
  onInverseSurface: Color(0xFF1C1C1E),
);

const ColorSchemeExtras ios26LightExtras = ColorSchemeExtras(
  background: Ios26Colors.backgroundLight,
  onBackground: Ios26Colors.labelLight,
  surfaceVariant: Ios26Colors.fillLight,
);

const ColorSchemeExtras ios26DarkExtras = ColorSchemeExtras(
  background: Ios26Colors.backgroundDark,
  onBackground: Ios26Colors.labelDark,
  surfaceVariant: Ios26Colors.fillDark,
);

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

const Map<String, Color> ios26LightTagColors = <String, Color>{
  'neutral': Color(0xFF6C6C70),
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
