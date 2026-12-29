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

  /// iOS 三级填充色（`rgba(118,118,128,0.12)`）—— 输入框、搜索框底色。
  static const Color fillLight = Color(0x1F767680);
  static const Color fillDark = Color(0x3D767680);

  /// 开关关闭态轨道（对齐新版 iOS 系统设置实拍关闭态：浅色 `#C7C7CC` 系统灰 3，
  /// 深色 `#48484A` 系统灰 3 深色版）。
  static const Color switchTrackOffLight = Color(0xFFC7C7CC);
  static const Color switchTrackOffDark = Color(0xFF48484A);

  /// 开关关闭态轨道四态解析（增强对比度下加深/提亮一档保持边界清晰）。
  static Color switchTrackOffColor({
    required bool isDark,
    bool highContrast = false,
  }) {
    if (highContrast) {
      return isDark ? gray2HighContrastDark : grayLight;
    }
    return isDark ? switchTrackOffDark : switchTrackOffLight;
  }

  /// 设置图标砖底色（新版 iOS 系统设置：近黑深色砖 + 彩色符号）。
  ///
  /// 实测用户参考图浅色砖底约 `#1C1C1E`；深色模式下系统设置页黑砖为 `#000000`
  /// （贴系统深色卡 `#1C1C1E`，靠圆角黑块与彩色符号区分）。
  static const Color settingsTileLight = Color(0xFF1C1C1E);
  static const Color settingsTileDark = Color(0xFF000000);

  /// 图标砖底色（近黑，浅/深两态）。
  static Color settingsTileColor({required bool isDark}) =>
      isDark ? settingsTileDark : settingsTileLight;

  /// 近黑砖上的语义符号色：始终取系统色的深色（高亮）档，保证在近黑砖上 ≥3:1；
  /// 增强对比度换官方高对比变体。
  static Color settingsSymbolColor(
    Ios26SystemHue hue, {
    bool highContrast = false,
  }) => adaptive(hue, isDark: true, highContrast: highContrast);

  /// 发丝分隔线（`rgba(60,60,67,0.12)` 的近似实色 / 深色的 `systemGray3` 调淡）。
  static const Color separatorLight = Color(0xFFE5E5EA);
  static const Color separatorDark = Color(0xFF38383A);

  // ── 高对比 / 文本可读变体 ────────────────────────────────────
  // HIG「Color」要求：正文级文字对比度 ≥4.5:1，并在 Increase Contrast 下
  // 提供差异显著更强的变体。systemBlue `#007AFF` 在白底只有 4.02:1、systemRed
  // `#FF3B30` 在白底只有 3.55:1，适合图标与 ≥17pt 按钮字，不适合 13~15pt 小字。
  /// 文字级系统蓝（浅色底上 ≥5.1:1），用于小号链接/蓝色标签文字。
  static const Color blueTextLight = Color(0xFF0062CE);

  /// 文字级系统红（白底 5.78:1、在 `#E5E5EA` 灰胶囊上 4.60:1），用于错误提示与破坏性标签。
  static const Color redTextLight = Color(0xFFCE0013);

  /// 深色模式文字级系统红（在 `#3A3A3E` 深灰胶囊上 4.55:1）。
  static const Color redTextDark = Color(0xFFFF7D74);

  /// Increase Contrast 下的强调蓝（浅底深饱和、深底高亮蓝）。
  static const Color blueHighContrastLight = Color(0xFF0040DD);
  static const Color blueHighContrastDark = Color(0xFF5EB0FF);

  // ── HIG「Color → iOS/iPadOS」分组背景三级 ───────────────────
  // systemGroupedBackground / secondarySystemGroupedBackground /
  // tertiarySystemGroupedBackground：一级整体视图、二级分组卡、三级嵌套分组。
  static const Color groupedBackgroundLight = Color(0xFFF2F2F7);
  static const Color secondaryGroupedBackgroundLight = Color(0xFFFFFFFF);
  static const Color tertiaryGroupedBackgroundLight = Color(0xFFFFFFFF);

  static const Color groupedBackgroundDark = Color(0xFF000000);
  static const Color secondaryGroupedBackgroundDark = Color(0xFF1C1C1E);
  static const Color tertiaryGroupedBackgroundDark = Color(0xFF2C2C2E);

  // ── 前景语义（label / secondaryLabel / tertiaryLabel / quaternaryLabel / link） ──
  // 使用与 Ios26Colors 既有标签一致的合成实色近似（rgba 叠在对应底上）。
  static const Color tertiaryLabelLight = Color(0xFFC4C4C7);
  static const Color quaternaryLabelLight = Color(0xFFDCDCDD);
  static const Color placeholderTextLight = tertiaryLabelLight;
  static const Color opaqueSeparatorLight = Color(0xFFC6C6C8);
  static const Color linkLight = Color(0xFF007AFF);
  static const Color linkHighContrastLight = blueHighContrastLight;

  static const Color tertiaryLabelDark = Color(0xFF5A5A5F);
  static const Color quaternaryLabelDark = Color(0xFF414145);
  static const Color placeholderTextDark = tertiaryLabelDark;
  static const Color opaqueSeparatorDark = Color(0xFF38383A);
  static const Color linkDark = Color(0xFF0A84FF);
  static const Color linkHighContrastDark = blueHighContrastDark;

  // ── 系统色「增强对比度（Increase Contrast）」变体（Apple 官方色值） ──
  // HIG「Color」要求每个自定义/系统色都提供浅、深及各自的高对比变体，
  // 增强对比度开启时视觉区分度显著提高；用于图标徽章、状态色与破坏性文字。
  static const Color greenHighContrastLight = Color(0xFF248A3D);
  static const Color greenHighContrastDark = Color(0xFF30DB5B);
  static const Color orangeHighContrastLight = Color(0xFFC93400);
  static const Color orangeHighContrastDark = Color(0xFFFFB340);
  static const Color yellowHighContrastLight = Color(0xFFB25000);
  static const Color yellowHighContrastDark = Color(0xFFFFD426);
  static const Color indigoHighContrastLight = Color(0xFF3634A3);
  static const Color indigoHighContrastDark = Color(0xFF7D7AFF);
  static const Color pinkHighContrastLight = Color(0xFFD30F45);
  static const Color pinkHighContrastDark = Color(0xFFFF6482);
  static const Color purpleHighContrastLight = Color(0xFF8944AB);
  static const Color purpleHighContrastDark = Color(0xFFDA8FFF);
  static const Color redHighContrastLight = Color(0xFFD70015);
  static const Color redHighContrastDark = Color(0xFFFF6961);
  static const Color tealHighContrastLight = Color(0xFF008299);
  static const Color tealHighContrastDark = Color(0xFF70D7FF);
  static const Color mintHighContrastLight = Color(0xFF008080);
  static const Color mintHighContrastDark = Color(0xFF5EE7E0);
  static const Color cyanHighContrastLight = Color(0xFF006A9F);
  static const Color cyanHighContrastDark = Color(0xFF5AC8FA);

  /// 系统棕（Apple 12 色之一，补齐以覆盖完整系统色家族）。
  static const Color brownLight = Color(0xFFA2845E);
  static const Color brownDark = Color(0xFFAC8E68);
  static const Color brownHighContrastLight = Color(0xFF725A3D);
  static const Color brownHighContrastDark = Color(0xFFD5B799);

  static const Color grayHighContrastLight = Color(0xFF6C6C70);
  static const Color grayHighContrastDark = Color(0xFFAEAEB2);
  static const Color gray2HighContrastDark = Color(0xFF8E8E93);

  // ── 四态语义解析（浅/深 × 默认/增强对比度） ──────────────────

  /// 破坏性文字/符号（HIG Accessibility：≤17pt 文字 ≥4.5:1）。
  static Color destructiveText({
    required bool isDark,
    bool highContrast = false,
  }) {
    if (highContrast) {
      return isDark ? redHighContrastDark : Color(0xFFB0000E);
    }
    return isDark ? redTextDark : redTextLight;
  }

  /// 系统 alert 的中性按钮胶囊 / 二级填充（与白卡、文字色均有足够区分）。
  static Color neutralCapsule({
    required bool isDark,
    bool highContrast = false,
  }) {
    if (highContrast) {
      return isDark ? gray5Dark : gray4Light;
    }
    return isDark ? Color(0xFF3A3A3E) : gray5Light;
  }

  /// 弹窗/浮层在深色模式下的「提升色」表面（HIG Dark Mode：base ↔ elevated）。
  static Color elevatedSurface({
    required bool isDark,
    bool highContrast = false,
  }) {
    if (isDark) {
      return highContrast ? gray3Dark : gray5Dark;
    }
    return highContrast ? gray5Light : Color(0xFFF4F4F7);
  }

  /// 成功态强调色（非文字图标 ≥3:1、小字 ≥4.5:1）。
  static Color successAccent({
    required bool isDark,
    bool highContrast = false,
  }) {
    if (highContrast) {
      return isDark ? greenHighContrastDark : Color(0xFF14662A);
    }
    return isDark ? greenDark : Color(0xFF1E7A34);
  }

  /// 警告态强调色（非文字图标 ≥3:1、小字 ≥4.5:1）。
  static Color warningAccent({
    required bool isDark,
    bool highContrast = false,
  }) {
    if (highContrast) {
      return isDark ? orangeHighContrastDark : Color(0xFF7A4500);
    }
    return isDark ? orangeDark : Color(0xFFB25000);
  }

  /// 选中态/强调蓝（文字与小图标均需达标）。
  static Color selectedBlue({required bool isDark, bool highContrast = false}) {
    if (highContrast) {
      return isDark ? blueHighContrastDark : Color(0xFF0040DD);
    }
    return isDark ? blueDark : blueLight;
  }

  /// 角标红底（浅色保持系统红 `#FF3B30`，深色与增强对比度切换对应变体）。
  static Color badgeRed({required bool isDark, bool highContrast = false}) {
    if (highContrast)
      return isDark ? redHighContrastDark : redHighContrastLight;
    return isDark ? redDark : redLight;
  }

  /// 角标数字色：默认跟随系统红底白字；增强对比度下保证小字 ≥4.5:1
  /// （浅底 `#D70015` + 白字 5.38:1，深底 `#FF6961` + 深字 7.45:1）。
  static Color badgeForeground({
    required bool isDark,
    bool highContrast = false,
  }) {
    if (highContrast && isDark) return const Color(0xFF2B0002);
    return const Color(0xFFFFFFFF);
  }

  /// 系统色四态解析（浅/深 × 默认/增强对比度）。
  ///
  /// HIG「Color」禁止硬编码系统色值，并要求每个语义色提供浅、深与各自的高对比变体。
  /// 浅色默认中，原系统色对白卡不足 3:1 的色相（绿/橙/青/黄/薄荷/灰2…）采用
  /// Apple 的同色系 Accessible 加深色，满足「非文本图标 ≥3:1」；
  /// 增强对比度则在此基础上进一步拉开区分度。
  static Color adaptive(
    Ios26SystemHue hue, {
    required bool isDark,
    bool highContrast = false,
  }) {
    return switch ((hue, isDark, highContrast)) {
      (Ios26SystemHue.blue, false, false) => blueLight,
      (Ios26SystemHue.blue, false, true) => blueHighContrastLight,
      (Ios26SystemHue.blue, true, false) => blueDark,
      (Ios26SystemHue.blue, true, true) => blueHighContrastDark,
      (Ios26SystemHue.green, false, false) => greenHighContrastLight,
      (Ios26SystemHue.green, false, true) => Color(0xFF1E7A34),
      (Ios26SystemHue.green, true, false) => greenDark,
      (Ios26SystemHue.green, true, true) => greenHighContrastDark,
      (Ios26SystemHue.orange, false, false) => orangeHighContrastLight,
      (Ios26SystemHue.orange, false, true) => Color(0xFFA84200),
      (Ios26SystemHue.orange, true, false) => orangeDark,
      (Ios26SystemHue.orange, true, true) => orangeHighContrastDark,
      (Ios26SystemHue.yellow, false, false) => Color(0xFFA67C00),
      (Ios26SystemHue.yellow, false, true) => yellowHighContrastLight,
      (Ios26SystemHue.yellow, true, false) => yellowDark,
      (Ios26SystemHue.yellow, true, true) => yellowHighContrastDark,
      (Ios26SystemHue.indigo, false, false) => indigoLight,
      (Ios26SystemHue.indigo, false, true) => indigoHighContrastLight,
      (Ios26SystemHue.indigo, true, false) => indigoDark,
      (Ios26SystemHue.indigo, true, true) => indigoHighContrastDark,
      (Ios26SystemHue.pink, false, false) => pinkLight,
      (Ios26SystemHue.pink, false, true) => pinkHighContrastLight,
      (Ios26SystemHue.pink, true, false) => pinkDark,
      (Ios26SystemHue.pink, true, true) => pinkHighContrastDark,
      (Ios26SystemHue.purple, false, false) => purpleLight,
      (Ios26SystemHue.purple, false, true) => purpleHighContrastLight,
      (Ios26SystemHue.purple, true, false) => purpleDark,
      (Ios26SystemHue.purple, true, true) => purpleHighContrastDark,
      (Ios26SystemHue.red, false, false) => redLight,
      (Ios26SystemHue.red, false, true) => redHighContrastLight,
      (Ios26SystemHue.red, true, false) => redDark,
      (Ios26SystemHue.red, true, true) => redHighContrastDark,
      (Ios26SystemHue.teal, false, false) => tealHighContrastLight,
      (Ios26SystemHue.teal, false, true) => Color(0xFF006E82),
      (Ios26SystemHue.teal, true, false) => tealDark,
      (Ios26SystemHue.teal, true, true) => tealHighContrastDark,
      (Ios26SystemHue.mint, false, false) => mintHighContrastLight,
      (Ios26SystemHue.mint, false, true) => Color(0xFF006B6B),
      (Ios26SystemHue.mint, true, false) => mintDark,
      (Ios26SystemHue.mint, true, true) => mintHighContrastDark,
      (Ios26SystemHue.cyan, false, false) => cyanHighContrastLight,
      (Ios26SystemHue.cyan, false, true) => Color(0xFF005886),
      (Ios26SystemHue.cyan, true, false) => cyanDark,
      (Ios26SystemHue.cyan, true, true) => cyanHighContrastDark,
      (Ios26SystemHue.brown, false, false) => brownHighContrastLight,
      (Ios26SystemHue.brown, false, true) => Color(0xFF5C472F),
      (Ios26SystemHue.brown, true, false) => brownDark,
      (Ios26SystemHue.brown, true, true) => brownHighContrastDark,
      (Ios26SystemHue.gray, false, false) => grayHighContrastLight,
      (Ios26SystemHue.gray, false, true) => Color(0xFF5C5C61),
      (Ios26SystemHue.gray, true, false) => grayLight,
      (Ios26SystemHue.gray, true, true) => grayHighContrastDark,
      (Ios26SystemHue.gray2, false, false) => grayHighContrastLight,
      (Ios26SystemHue.gray2, false, true) => Color(0xFF5C5C61),
      (Ios26SystemHue.gray2, true, false) => gray2HighContrastDark,
      (Ios26SystemHue.gray2, true, true) => grayHighContrastDark,
    };
  }
}

/// Apple 12 个系统色 + 灰阶，供四态语义解析使用。
enum Ios26SystemHue {
  blue,
  green,
  orange,
  yellow,
  indigo,
  pink,
  purple,
  red,
  teal,
  mint,
  cyan,
  brown,
  gray,
  gray2,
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
  error: Ios26Colors.redTextLight,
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
  onError: Color(0xFF2B0503),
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

/// 标签文字色（浅/深 × 默认/增强对比度四态）。
///
/// 值按「12%/20% 同色系淡胶囊底上的文字」实测校准，四态均 ≥4.5:1
/// （HIG Accessibility：≤17pt 文字最低 4.5:1）。
const Map<String, Color> ios26LightTagColors = <String, Color>{
  'neutral': Color(0xFF5C5C61),
  'rose': Color(0xFFC90015),
  'sage': Color(0xFF1E7A34),
  'mauve': Color(0xFF8944AB),
  'clay': Color(0xFF9A5700),
  'slate': Color(0xFF0062CE),
};

const Map<String, Color> ios26DarkTagColors = <String, Color>{
  'neutral': Color(0xFFAEAEB2),
  'rose': Color(0xFFFF7D74),
  'sage': Color(0xFF30D158),
  'mauve': Color(0xFFD48BFF),
  'clay': Color(0xFFFF9F0A),
  'slate': Color(0xFF64D2FF),
};

const Map<String, Color> ios26LightHighContrastTagColors = <String, Color>{
  'neutral': Color(0xFF3F3F44),
  'rose': Color(0xFFB0000E),
  'sage': Color(0xFF14662A),
  'mauve': Color(0xFF6E2A91),
  'clay': Color(0xFF7A4500),
  'slate': Color(0xFF0040DD),
};

const Map<String, Color> ios26DarkHighContrastTagColors = <String, Color>{
  'neutral': Color(0xFFE5E5EA),
  'rose': Color(0xFFFFA69F),
  'sage': Color(0xFF4BE075),
  'mauve': Color(0xFFE2B3FF),
  'clay': Color(0xFFFFC46B),
  'slate': Color(0xFF8FD9FF),
};

// ── Increase Contrast（系统「增强对比度」）色板 ─────────────────
// 参考 HIG「Color → Make sure all your app's colors work well in light, dark,
// and increased contrast contexts」：强调色更深/更亮、次要标签更黑/更白、
// 描边与分隔线更实，保证文字与控件边界在强光/弱光下仍有 ≥4.5:1 对比。
const ColorScheme ios26LightHighContrastColorScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Ios26Colors.blueHighContrastLight,
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFD6E6FF),
  onPrimaryContainer: Color(0xFF001B4D),
  secondary: Color(0xFF3A39B8),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFE3E2FF),
  onSecondaryContainer: Color(0xFF100F40),
  tertiary: Color(0xFF007D91),
  onTertiary: Color(0xFFFFFFFF),
  tertiaryContainer: Color(0xFFCFF2F7),
  onTertiaryContainer: Color(0xFF002229),
  error: Color(0xFFB0000E),
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFFFDAD6),
  onErrorContainer: Color(0xFF410004),
  surface: Ios26Colors.cardLight,
  onSurface: Color(0xFF000000),
  onSurfaceVariant: Color(0xFF3F3F44),
  surfaceDim: Color(0xFFD1D1D6),
  surfaceBright: Color(0xFFFFFFFF),
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: Color(0xFFF5F5F7),
  surfaceContainer: Color(0xFFFFFFFF),
  surfaceContainerHigh: Ios26Colors.backgroundLight,
  surfaceContainerHighest: Color(0xFFE5E5EA),
  outline: Color(0xFF6C6C70),
  outlineVariant: Color(0xFF8E8E93),
  scrim: Color(0x8C000000),
  inverseSurface: Ios26Colors.gray6Dark,
  inversePrimary: Ios26Colors.blueHighContrastDark,
  surfaceTint: Ios26Colors.blueHighContrastLight,
  onInverseSurface: Color(0xFFFFFFFF),
);

const ColorScheme ios26DarkHighContrastColorScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Ios26Colors.blueHighContrastDark,
  onPrimary: Color(0xFF00162E),
  primaryContainer: Color(0xFF004B99),
  onPrimaryContainer: Color(0xFFFFFFFF),
  secondary: Color(0xFF9D9CFF),
  onSecondary: Color(0xFF0D0C38),
  secondaryContainer: Color(0xFF3B397F),
  onSecondaryContainer: Color(0xFFFFFFFF),
  tertiary: Color(0xFF7CE3F5),
  onTertiary: Color(0xFF001A20),
  tertiaryContainer: Color(0xFF005563),
  onTertiaryContainer: Color(0xFFFFFFFF),
  error: Color(0xFFFF6961),
  onError: Color(0xFF2B0002),
  errorContainer: Color(0xFF6B201B),
  onErrorContainer: Color(0xFFFFFFFF),
  surface: Ios26Colors.cardDark,
  onSurface: Color(0xFFFFFFFF),
  onSurfaceVariant: Color(0xFFD1D1D6),
  surfaceDim: Color(0xFF000000),
  surfaceBright: Color(0xFF3A3A3C),
  surfaceContainerLowest: Color(0xFF000000),
  surfaceContainerLow: Color(0xFF141416),
  surfaceContainer: Ios26Colors.cardDark,
  surfaceContainerHigh: Ios26Colors.elevatedDark,
  surfaceContainerHighest: Ios26Colors.gray3Dark,
  outline: Color(0xFFAEAEB2),
  outlineVariant: Color(0xFF8E8E93),
  scrim: Color(0xB3000000),
  inverseSurface: Color(0xFFF2F2F7),
  inversePrimary: Ios26Colors.blueHighContrastLight,
  surfaceTint: Ios26Colors.blueHighContrastDark,
  onInverseSurface: Color(0xFF000000),
);

const ColorSchemeExtras ios26LightHighContrastExtras = ColorSchemeExtras(
  background: Ios26Colors.backgroundLight,
  onBackground: Color(0xFF000000),
  surfaceVariant: Color(0x2E767680),
);

const ColorSchemeExtras ios26DarkHighContrastExtras = ColorSchemeExtras(
  background: Ios26Colors.backgroundDark,
  onBackground: Color(0xFFFFFFFF),
  surfaceVariant: Color(0x52EBEBF5),
);

const ExtendedColors ios26LightHighContrastExtended = ExtendedColors(
  success: Color(0xFF14662A),
  onSuccess: Color(0xFFFFFFFF),
  successContainer: Color(0xFFD2F0DA),
  onSuccessContainer: Color(0xFF052B11),
  warning: Color(0xFF7A4500),
  onWarning: Color(0xFFFFFFFF),
  warningContainer: Color(0xFFFFE6BD),
  onWarningContainer: Color(0xFF3D2200),
  aiAccent: Color(0xFF3F3DC0),
  aiContainer: Color(0xFFE3E2FF),
  onAiContainer: Color(0xFF141254),
  star: Color(0xFF7A5C00),
);

const ExtendedColors ios26DarkHighContrastExtended = ExtendedColors(
  success: Color(0xFF4BE075),
  onSuccess: Color(0xFF001A08),
  successContainer: Color(0xFF215530),
  onSuccessContainer: Color(0xFFFFFFFF),
  warning: Color(0xFFFFB340),
  onWarning: Color(0xFF241300),
  warningContainer: Color(0xFF633F0B),
  onWarningContainer: Color(0xFFFFFFFF),
  aiAccent: Color(0xFFA5A4FF),
  aiContainer: Color(0xFF34327A),
  onAiContainer: Color(0xFFFFFFFF),
  star: Color(0xFFFFE14D),
);
