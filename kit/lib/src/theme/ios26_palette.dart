import 'package:material_ui/material_ui.dart'
    show Brightness, Color, ColorScheme, Colors;

import 'color_schemes.dart' show ColorSchemeExtras;
import 'extended_colors.dart' show ExtendedColors;
import 'ios26_colors.dart';

/// iOS 26 风格的配色方案：一套共享几何/玻璃/动效，两套颜色。
///
/// - [system]：对齐系统设置参考图的彩色版本（系统蓝强调、近黑砖彩符、绿开关、红角标）。
/// - [mono]：简约黑白版本（黑砖白符号、黑开关、黑主按钮、灰阶壁纸）；深色模式反转。
///
/// 只影响颜色 token；组件不判断 palette，只读 [Ios26Chrome] 与普通 tokens 字段。
enum IosPalette {
  /// 系统彩色（默认，与引入前完全一致）。
  system,

  /// 简约黑白灰阶（仅保留危险/错误红这一条最小语义，状态仍靠图标与文案可辨）。
  mono,
}

/// iOS 26 专属的「镀铬」颜色槽 —— 不属于 Material ColorScheme、
/// 但组件需要按当前色板取值的那些颜色（图标砖、开关、角标、状态色、壁纸等）。
///
/// 由 token 组装处按 [IosPalette] + 明暗 + 增强对比度解析好，组件只读字段，
/// 不写 palette 分支。
class Ios26Chrome {
  const Ios26Chrome({
    required this.palette,
    required this.isDark,
    required this.highContrast,
    required this.settingsTile,
    required this.settingsSymbols,
    required this.settingsChevron,
    required this.switchTrackOn,
    required this.switchTrackOff,
    required this.switchThumbOn,
    required this.switchThumbOff,
    required this.badgeBackground,
    required this.badgeForeground,
    required this.statusSuccess,
    required this.statusWarning,
    required this.statusError,
    required this.neutralCapsule,
    required this.elevatedSurface,
    required this.snackBarBackground,
    required this.snackBarAction,
    required this.accentTextSmall,
    required this.accentText,
    required this.checkboxSide,
    required this.uncheckedFill,
    required this.wallpaperColors,
  });

  final IosPalette palette;
  final bool isDark;
  final bool highContrast;

  /// 设置图标砖底色。
  final Color settingsTile;

  /// 图标语义色相 → 砖上符号色。
  final Map<Ios26SystemHue, Color> settingsSymbols;

  /// 设置行尾灰色 chevron。
  final Color settingsChevron;

  /// 开关开启态轨道 / 关闭态轨道 / 开启态旋钮 / 关闭态旋钮。
  final Color switchTrackOn;
  final Color switchTrackOff;
  final Color switchThumbOn;
  final Color switchThumbOff;

  /// 角标（底栏未读数等）底色与数字色。
  final Color badgeBackground;
  final Color badgeForeground;

  /// 轻提示 / 提示条三档状态色（info 走强调色 helper）。
  final Color statusSuccess;
  final Color statusWarning;
  final Color statusError;

  /// alert 中性胶囊 / 弹窗提升面 / Snackbar 底与动作文字。
  final Color neutralCapsule;
  final Color elevatedSurface;
  final Color snackBarBackground;
  final Color snackBarAction;

  /// 文字级强调色：小字（需 ≥4.5:1）与大字/图标。
  final Color accentTextSmall;
  final Color accentText;

  /// 复选框未选中描边与浅灰填充。
  final Color checkboxSide;
  final Color uncheckedFill;

  /// 流光壁纸四段渐变色（自顶向下）。
  final List<Color> wallpaperColors;

  /// 图标砖上的符号色（未收录语义色相走中性灰）。
  Color settingsSymbol(Ios26SystemHue hue) =>
      settingsSymbols[hue] ?? settingsSymbols[Ios26SystemHue.gray]!;

  /// 强调色文字：小号文字与大字/图标在系统色板下门槛不同。
  Color accentTextColor({required bool smallText}) =>
      smallText ? accentTextSmall : accentText;

  /// 按色板 + 明暗 + 增强对比度解析整套 chrome 颜色。
  factory Ios26Chrome.resolve({
    required IosPalette palette,
    required bool isDark,
    required bool highContrast,
  }) {
    final scheme = ios26ColorSchemeFor(
      palette,
      isDark: isDark,
      highContrast: highContrast,
    );
    if (palette == IosPalette.mono) {
      return Ios26Chrome(
        palette: palette,
        isDark: isDark,
        highContrast: highContrast,
        // 深色模式反转：浅色黑砖白符号，深色白砖黑符号。
        settingsTile: isDark ? const Color(0xFFFFFFFF) : const Color(0xFF000000),
        settingsSymbols: <Ios26SystemHue, Color>{
          for (final hue in Ios26SystemHue.values)
            hue: isDark ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
        },
        settingsChevron: isDark
            ? Ios26Colors.gray2Dark
            : Ios26Colors.gray2Light,
        // 黑开关：浅色黑轨白钮，深色反转白轨黑钮；关闭态沿用系统灰轨道。
        switchTrackOn: isDark ? const Color(0xFFFFFFFF) : const Color(0xFF000000),
        switchTrackOff: Ios26Colors.switchTrackOffColor(
          isDark: isDark,
          highContrast: highContrast,
        ),
        switchThumbOn: isDark ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
        switchThumbOff: const Color(0xFFFFFFFF),
        badgeBackground: isDark ? const Color(0xFFFFFFFF) : const Color(0xFF000000),
        badgeForeground: isDark ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
        // 最小语义：成功/警告转灰阶（图标 + 文案可辨），危险/错误保留红。
        statusSuccess: scheme.onSurface,
        statusWarning: scheme.onSurfaceVariant,
        statusError: Ios26Colors.destructiveText(
          isDark: isDark,
          highContrast: highContrast,
        ),
        neutralCapsule: Ios26Colors.neutralCapsule(
          isDark: isDark,
          highContrast: highContrast,
        ),
        elevatedSurface: Ios26Colors.elevatedSurface(
          isDark: isDark,
          highContrast: highContrast,
        ),
        snackBarBackground: isDark
            ? Ios26Colors.tertiaryGroupedBackgroundDark
            : Ios26Colors.gray6Dark,
        snackBarAction: const Color(0xFFFFFFFF),
        accentTextSmall: scheme.primary,
        accentText: scheme.primary,
        checkboxSide: Ios26Colors.adaptive(
          Ios26SystemHue.gray2,
          isDark: isDark,
          highContrast: highContrast,
        ),
        uncheckedFill: isDark ? Ios26Colors.fillDark : const Color(0xFFE5E5EA),
        wallpaperColors: isDark
            ? const [
                Color(0xFF111111),
                Color(0xFF090909),
                Color(0xFF050505),
                Color(0xFF0D0D0D),
              ]
            : const [
                Color(0xFFF5F5F5),
                Color(0xFFEDEDED),
                Color(0xFFE9E9E9),
                Color(0xFFF1F1F1),
              ],
      );
    }
    final accentHc = Ios26Colors.selectedBlue(
      isDark: isDark,
      highContrast: true,
    );
    return Ios26Chrome(
      palette: palette,
      isDark: isDark,
      highContrast: highContrast,
      settingsTile: Ios26Colors.settingsTileColor(isDark: isDark),
      settingsSymbols: <Ios26SystemHue, Color>{
        for (final hue in Ios26SystemHue.values)
          hue: Ios26Colors.settingsSymbolColor(hue, highContrast: highContrast),
      },
      settingsChevron: isDark ? Ios26Colors.gray2Dark : Ios26Colors.gray2Light,
      switchTrackOn: highContrast
          ? Ios26Colors.successAccent(isDark: isDark, highContrast: true)
          : (isDark ? Ios26Colors.greenDark : Ios26Colors.greenLight),
      switchTrackOff: Ios26Colors.switchTrackOffColor(
        isDark: isDark,
        highContrast: highContrast,
      ),
      switchThumbOn: Colors.white,
      switchThumbOff: Colors.white,
      badgeBackground: Ios26Colors.badgeRed(
        isDark: isDark,
        highContrast: highContrast,
      ),
      badgeForeground: Ios26Colors.badgeForeground(
        isDark: isDark,
        highContrast: highContrast,
      ),
      statusSuccess: Ios26Colors.successAccent(
        isDark: isDark,
        highContrast: highContrast,
      ),
      statusWarning: Ios26Colors.warningAccent(
        isDark: isDark,
        highContrast: highContrast,
      ),
      statusError: Ios26Colors.destructiveText(
        isDark: isDark,
        highContrast: highContrast,
      ),
      neutralCapsule: Ios26Colors.neutralCapsule(
        isDark: isDark,
        highContrast: highContrast,
      ),
      elevatedSurface: Ios26Colors.elevatedSurface(
        isDark: isDark,
        highContrast: highContrast,
      ),
      snackBarBackground: isDark
          ? Ios26Colors.tertiaryGroupedBackgroundDark
          : Ios26Colors.gray6Dark,
      snackBarAction: Ios26Colors.blueHighContrastDark,
      accentTextSmall: highContrast
          ? accentHc
          : (!isDark ? Ios26Colors.blueTextLight : scheme.primary),
      accentText: highContrast ? accentHc : scheme.primary,
      checkboxSide: Ios26Colors.adaptive(
        Ios26SystemHue.gray2,
        isDark: isDark,
        highContrast: highContrast,
      ),
      uncheckedFill: isDark ? Ios26Colors.fillDark : const Color(0xFFE5E5EA),
      wallpaperColors: isDark
          ? const [
              Color(0xFF0A101D),
              Color(0xFF05070D),
              Color(0xFF03050A),
              Color(0xFF0A1220),
            ]
          : const [
              Color(0xFFF3F5FC),
              Color(0xFFF2F2F7),
              Color(0xFFF2F2F7),
              Color(0xFFEEF3FB),
            ],
    );
  }
}

/// 按色板 + 明暗 + 增强对比度取 iOS 26 ColorScheme。
ColorScheme ios26ColorSchemeFor(
  IosPalette palette, {
  required bool isDark,
  bool highContrast = false,
}) => switch ((palette, isDark, highContrast)) {
  (IosPalette.mono, false, false) => ios26MonoLightColorScheme,
  (IosPalette.mono, true, false) => ios26MonoDarkColorScheme,
  (IosPalette.mono, false, true) => ios26MonoLightHighContrastColorScheme,
  (IosPalette.mono, true, true) => ios26MonoDarkHighContrastColorScheme,
  (IosPalette.system, false, false) => ios26LightColorScheme,
  (IosPalette.system, true, false) => ios26DarkColorScheme,
  (IosPalette.system, false, true) => ios26LightHighContrastColorScheme,
  (IosPalette.system, true, true) => ios26DarkHighContrastColorScheme,
};

/// 按色板 + 明暗 + 增强对比度取页面底色 / 填充色三元组。
ColorSchemeExtras ios26ExtrasFor(
  IosPalette palette, {
  required bool isDark,
  bool highContrast = false,
}) => switch ((palette, isDark, highContrast)) {
  (IosPalette.mono, false, false) => ios26MonoLightExtras,
  (IosPalette.mono, true, false) => ios26MonoDarkExtras,
  (IosPalette.mono, false, true) => ios26MonoLightHighContrastExtras,
  (IosPalette.mono, true, true) => ios26MonoDarkHighContrastExtras,
  (IosPalette.system, false, false) => ios26LightExtras,
  (IosPalette.system, true, false) => ios26DarkExtras,
  (IosPalette.system, false, true) => ios26LightHighContrastExtras,
  (IosPalette.system, true, true) => ios26DarkHighContrastExtras,
};

/// 按色板 + 明暗 + 增强对比度取扩展语义色。
ExtendedColors ios26ExtendedFor(
  IosPalette palette, {
  required bool isDark,
  bool highContrast = false,
}) => switch ((palette, isDark, highContrast)) {
  (IosPalette.mono, false, false) => ios26MonoLightExtended,
  (IosPalette.mono, true, false) => ios26MonoDarkExtended,
  (IosPalette.mono, false, true) => ios26MonoLightHighContrastExtended,
  (IosPalette.mono, true, true) => ios26MonoDarkHighContrastExtended,
  (IosPalette.system, false, false) => ios26LightExtended,
  (IosPalette.system, true, false) => ios26DarkExtended,
  (IosPalette.system, false, true) => ios26LightHighContrastExtended,
  (IosPalette.system, true, true) => ios26DarkHighContrastExtended,
};

/// 按色板 + 明暗 + 增强对比度取标签色板。
Map<String, Color> ios26TagColorsFor(
  IosPalette palette, {
  required bool isDark,
  bool highContrast = false,
}) => switch ((palette, isDark, highContrast)) {
  (IosPalette.mono, false, false) => ios26MonoLightTagColors,
  (IosPalette.mono, true, false) => ios26MonoDarkTagColors,
  (IosPalette.mono, false, true) => ios26MonoLightHighContrastTagColors,
  (IosPalette.mono, true, true) => ios26MonoDarkHighContrastTagColors,
  (IosPalette.system, false, false) => ios26LightTagColors,
  (IosPalette.system, true, false) => ios26DarkTagColors,
  (IosPalette.system, false, true) => ios26LightHighContrastTagColors,
  (IosPalette.system, true, true) => ios26DarkHighContrastTagColors,
};

// ── 简约黑白（mono）色板 ────────────────────────────────────────
// 一致的「一个风格两套色板」：几何/圆角/排版/玻璃/动效全部共用，
// 只在颜色 token 上换成黑白灰阶；危险/错误色沿用系统红作为最小语义。

const ColorScheme ios26MonoLightColorScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF000000),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFE5E5EA),
  onPrimaryContainer: Color(0xFF000000),
  secondary: Color(0xFF48484A),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFE5E5EA),
  onSecondaryContainer: Color(0xFF1C1C1E),
  tertiary: Color(0xFF6C6C70),
  onTertiary: Color(0xFFFFFFFF),
  tertiaryContainer: Color(0xFFF2F2F7),
  onTertiaryContainer: Color(0xFF1C1C1E),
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
  inversePrimary: Color(0xFFFFFFFF),
  surfaceTint: Color(0xFF000000),
  onInverseSurface: Color(0xFFF2F2F7),
);

const ColorScheme ios26MonoDarkColorScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFFFFFFF),
  onPrimary: Color(0xFF000000),
  primaryContainer: Color(0xFF3A3A3C),
  onPrimaryContainer: Color(0xFFFFFFFF),
  secondary: Color(0xFFAEAEB2),
  onSecondary: Color(0xFF000000),
  secondaryContainer: Color(0xFF2C2C2E),
  onSecondaryContainer: Color(0xFFF2F2F7),
  tertiary: Color(0xFF8E8E93),
  onTertiary: Color(0xFF000000),
  tertiaryContainer: Color(0xFF1C1C1E),
  onTertiaryContainer: Color(0xFFF2F2F7),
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
  inversePrimary: Color(0xFF000000),
  surfaceTint: Color(0xFFFFFFFF),
  onInverseSurface: Color(0xFF1C1C1E),
);

const ColorScheme ios26MonoLightHighContrastColorScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF000000),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFD9D9DE),
  onPrimaryContainer: Color(0xFF000000),
  secondary: Color(0xFF333336),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFE3E3E8),
  onSecondaryContainer: Color(0xFF000000),
  tertiary: Color(0xFF48484A),
  onTertiary: Color(0xFFFFFFFF),
  tertiaryContainer: Color(0xFFEDEDF0),
  onTertiaryContainer: Color(0xFF000000),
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
  inversePrimary: Color(0xFFFFFFFF),
  surfaceTint: Color(0xFF000000),
  onInverseSurface: Color(0xFFFFFFFF),
);

const ColorScheme ios26MonoDarkHighContrastColorScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFFFFFFF),
  onPrimary: Color(0xFF000000),
  primaryContainer: Color(0xFF48484A),
  onPrimaryContainer: Color(0xFFFFFFFF),
  secondary: Color(0xFFC7C7CC),
  onSecondary: Color(0xFF000000),
  secondaryContainer: Color(0xFF3A3A3C),
  onSecondaryContainer: Color(0xFFFFFFFF),
  tertiary: Color(0xFFAEAEB2),
  onTertiary: Color(0xFF000000),
  tertiaryContainer: Color(0xFF2C2C2E),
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
  inversePrimary: Color(0xFF000000),
  surfaceTint: Color(0xFFFFFFFF),
  onInverseSurface: Color(0xFF000000),
);

const ColorSchemeExtras ios26MonoLightExtras = ColorSchemeExtras(
  background: Ios26Colors.backgroundLight,
  onBackground: Ios26Colors.labelLight,
  surfaceVariant: Ios26Colors.fillLight,
);

const ColorSchemeExtras ios26MonoDarkExtras = ColorSchemeExtras(
  background: Ios26Colors.backgroundDark,
  onBackground: Ios26Colors.labelDark,
  surfaceVariant: Ios26Colors.fillDark,
);

const ColorSchemeExtras ios26MonoLightHighContrastExtras = ColorSchemeExtras(
  background: Ios26Colors.backgroundLight,
  onBackground: Color(0xFF000000),
  surfaceVariant: Color(0x2E767680),
);

const ColorSchemeExtras ios26MonoDarkHighContrastExtras = ColorSchemeExtras(
  background: Ios26Colors.backgroundDark,
  onBackground: Color(0xFFFFFFFF),
  surfaceVariant: Color(0x52EBEBF5),
);

const ExtendedColors ios26MonoLightExtended = ExtendedColors(
  success: Color(0xFF1C1C1E),
  onSuccess: Color(0xFFFFFFFF),
  successContainer: Color(0xFFE5E5EA),
  onSuccessContainer: Color(0xFF000000),
  warning: Color(0xFF3F3F44),
  onWarning: Color(0xFFFFFFFF),
  warningContainer: Color(0xFFE5E5EA),
  onWarningContainer: Color(0xFF1C1C1E),
  aiAccent: Color(0xFF1C1C1E),
  aiContainer: Color(0xFFF2F2F7),
  onAiContainer: Color(0xFF1C1C1E),
  star: Color(0xFF3F3F44),
);

const ExtendedColors ios26MonoDarkExtended = ExtendedColors(
  success: Color(0xFFF2F2F7),
  onSuccess: Color(0xFF000000),
  successContainer: Color(0xFF2C2C2E),
  onSuccessContainer: Color(0xFFFFFFFF),
  warning: Color(0xFFD1D1D6),
  onWarning: Color(0xFF000000),
  warningContainer: Color(0xFF2C2C2E),
  onWarningContainer: Color(0xFFFFFFFF),
  aiAccent: Color(0xFFF2F2F7),
  aiContainer: Color(0xFF1C1C1E),
  onAiContainer: Color(0xFFF2F2F7),
  star: Color(0xFFD1D1D6),
);

const ExtendedColors ios26MonoLightHighContrastExtended = ExtendedColors(
  success: Color(0xFF000000),
  onSuccess: Color(0xFFFFFFFF),
  successContainer: Color(0xFFD1D1D6),
  onSuccessContainer: Color(0xFF000000),
  warning: Color(0xFF1C1C1E),
  onWarning: Color(0xFFFFFFFF),
  warningContainer: Color(0xFFD1D1D6),
  onWarningContainer: Color(0xFF000000),
  aiAccent: Color(0xFF000000),
  aiContainer: Color(0xFFE5E5EA),
  onAiContainer: Color(0xFF000000),
  star: Color(0xFF1C1C1E),
);

const ExtendedColors ios26MonoDarkHighContrastExtended = ExtendedColors(
  success: Color(0xFFFFFFFF),
  onSuccess: Color(0xFF000000),
  successContainer: Color(0xFF3A3A3C),
  onSuccessContainer: Color(0xFFFFFFFF),
  warning: Color(0xFFE5E5EA),
  onWarning: Color(0xFF000000),
  warningContainer: Color(0xFF3A3A3C),
  onWarningContainer: Color(0xFFFFFFFF),
  aiAccent: Color(0xFFFFFFFF),
  aiContainer: Color(0xFF2C2C2E),
  onAiContainer: Color(0xFFFFFFFF),
  star: Color(0xFFE5E5EA),
);

const Map<String, Color> ios26MonoLightTagColors = <String, Color>{
  'neutral': Color(0xFF1C1C1E),
  'rose': Color(0xFF1C1C1E),
  'sage': Color(0xFF1C1C1E),
  'mauve': Color(0xFF1C1C1E),
  'clay': Color(0xFF1C1C1E),
  'slate': Color(0xFF1C1C1E),
};

const Map<String, Color> ios26MonoDarkTagColors = <String, Color>{
  'neutral': Color(0xFFF2F2F7),
  'rose': Color(0xFFF2F2F7),
  'sage': Color(0xFFF2F2F7),
  'mauve': Color(0xFFF2F2F7),
  'clay': Color(0xFFF2F2F7),
  'slate': Color(0xFFF2F2F7),
};

const Map<String, Color> ios26MonoLightHighContrastTagColors = <String, Color>{
  'neutral': Color(0xFF000000),
  'rose': Color(0xFF000000),
  'sage': Color(0xFF000000),
  'mauve': Color(0xFF000000),
  'clay': Color(0xFF000000),
  'slate': Color(0xFF000000),
};

const Map<String, Color> ios26MonoDarkHighContrastTagColors = <String, Color>{
  'neutral': Color(0xFFFFFFFF),
  'rose': Color(0xFFFFFFFF),
  'sage': Color(0xFFFFFFFF),
  'mauve': Color(0xFFFFFFFF),
  'clay': Color(0xFFFFFFFF),
  'slate': Color(0xFFFFFFFF),
};
