import 'package:flutter/widgets.dart'
    show BuildContext, MediaQuery, MediaQueryData, TextScaler, Widget;
import 'package:material_ui/material_ui.dart' show Color, Colors;

import '../settings/theme_enums.dart' show AppearanceMode, ThemeStyle;
import 'ios26_palette.dart' show IosPalette;
import 'kit_shapes.dart';
import 'theme_tokens.dart';

/// 主题开关配置 —— 下游在入口声明一次，整套底座的主题特性按需开/关。
///
/// 默认值 = 当前默认主题行为，全部为 true / null / 全部预设风格，
/// 所以不传 [ThemeOptions] 的旧代码行为完全不变（向后兼容）。
///
/// 用法：
/// ```dart
/// // 入口声明：我的 app 不需要玻璃和品牌页脚，强制浅色
/// const myThemeOptions = ThemeOptions(
///   glassEffects: false,
///   glassBackdrop: false,
///   brandFooter: false,
///   darkMode: false,
/// );
///
/// KitAppShell(settings: settings, themeOptions: myThemeOptions, home: ...);
/// ```
///
/// 开关是**跨平台一致**的：Android 和 iOS 读到同一份配置、走同一套回退；
/// iOS 系统无障碍开关（Reduce Transparency / Increase Contrast / Bold Text）
/// 只会在配置之上叠加回退，不会反过来影响 Android。
class ThemeOptions {
  const ThemeOptions({
    this.themeStyles = const {
      ThemeStyle.swiss,
      ThemeStyle.eInk,
      ThemeStyle.ios26,
    },
    this.glassEffects = true,
    this.glassBackdrop = true,
    this.paperTexture = true,
    this.darkMode = true,
    this.brandFooter = true,
    this.accentColor,
    this.accentColorDark,
    this.roundedCorners = true,
    this.fontScaling = true,
    this.animations = true,
    this.sfSymbols = true,
    this.iosPalette = IosPalette.system,
  });

  /// 允许出现的主题风格；默认三套预置风格全开。
  ///
  /// 关掉某个风格：设置页不再列出它，若当前设置正指向被关掉的风格，
  /// 会回退到 [ThemeStyle.values] 顺序里第一个仍启用的风格（默认 Swiss）。
  final Set<ThemeStyle> themeStyles;

  /// 玻璃浮层材质（`LiquidGlass` / `VibrancyBackdrop` / `ScrollEdgeEffect`）。
  ///
  /// 默认 true。关掉 = 所有玻璃退化为不透明实色材质：不挂 `BackdropFilter`、
  /// 不画镜面高光，保留圆角、按压反馈与无障碍语义（与「降低透明度」同一回退路径）。
  /// 双端一致；iOS 系统 Reduce Transparency 仍可在此之上独立触发同样回退。
  final bool glassEffects;

  /// iOS 26 底层的流光壁纸（`LiquidGlassBackdrop`）。
  ///
  /// 默认 true。关掉 = 改为主题纯底色 `tokens.extras.background`，不再画渐变壁纸。
  /// 双端一致（Android 使用 iOS 26 风格时同样生效）。
  final bool glassBackdrop;

  /// 电子纸风格（E-Ink）的纸面网点底纹（`PaperTexture`）。
  ///
  /// 默认 true。关掉 = 只保留主题纯底色，不画网点。双端一致。
  final bool paperTexture;

  /// 是否支持深色模式。
  ///
  /// 默认 true。关掉 = 无论系统深浅与 `AppearanceMode` 设置如何，一律浅色
  /// （设置页也不再展示深浅模式入口）。双端一致。
  final bool darkMode;

  /// 设置页底部的品牌页脚（`BrandFooter`）。
  ///
  /// 默认 true。关掉 = `BrandFooter` 不占位（返回空 widget），由 app 自己决定
  /// 是否同步隐藏「关于」标题。双端一致。
  final bool brandFooter;

  /// 自定义强调色（浅色模式用）；默认 null = 使用当前主题预置的
  /// `colorScheme.primary`。
  ///
  /// 设置后覆盖 `primary` 并按亮度自动配 `onPrimary`（黑/白），其余色槽不变。
  /// 关掉（设回 null）立即回到主题预置强调色。双端一致。
  ///
  /// 只写这一项时浅色 / 深色共用同一个颜色（与之前单色声明完全兼容）；
  /// 需要深浅两套时再配 [accentColorDark]（HIG：自定义颜色应同时给
  /// 浅色与深色变体，保证深色模式与 Liquid Glass 下对比度）。
  final Color? accentColor;

  /// 深色模式的强调色；默认 null = 沿用 [accentColor]（单色行为的向后兼容）。
  ///
  /// 声明了它就只在深色下覆盖 `primary` / `onPrimary`，浅色仍用 [accentColor]；
  /// [accentColor] 为 null 时浅色保持主题预置色。双端一致。
  final Color? accentColorDark;

  /// 是否保留主题圆角（`tokens.shapes` / `CornerStyle` / 胶囊形）。
  ///
  /// 默认 true。关掉 = 全局改直角：圆角 tokens 变 `KitShapes.square`、
  /// `CornerStyle.square`，胶囊形（`themedPill`）与 `LiquidGlass` 也一并改直角。
  /// Swiss / E-Ink 本来就是直角，关掉无视觉变化；iOS 26 / 自定义品牌受影响。
  /// 双端一致。
  final bool roundedCorners;

  /// 是否跟随系统字体缩放（Dynamic Type / `MediaQuery.textScaler`）。
  ///
  /// 默认 true。关掉 = 在应用外壳里把 `MediaQuery.textScaler` 固定为
  /// `TextScaler.noScaling`（图标随文字缩放也会一起停住）。双端一致。
  final bool fontScaling;

  /// 是否启用主题动效。
  ///
  /// 默认 true。关掉 = 强制减动效（`motionDisabled` 为真，时长归零、
  /// 位移/缩放关闭），但 iOS 26 承载信息的溶解退场等无障碍回退逻辑保留。
  /// 与用户设置 `AppSettings.reducedMotion` 是「或」关系，互不覆盖。双端一致。
  final bool animations;

  /// iOS 26 风格下是否用打包的 SF Symbols 替换图标字形。
  ///
  /// 默认 true。关掉 = 返回调用方传入的 Material 图标原形；其它主题的图标
  /// 变体规则（Swiss sharp / E-Ink outlined）不受影响，Android 不退步。
  final bool sfSymbols;

  /// iOS 26 风格使用的配色方案：`system`（默认，系统彩色）或 `mono`（简约黑白）。
  ///
  /// 一个风格两套色板：几何 / 圆角 / 玻璃 / 动效 / 排版完全共用，只有颜色 token
  /// （强调色、图标砖、开关、主按钮、选中态、标签/徽章、进度条、壁纸色调）不同；
  /// 其它风格忽略此开关。默认 system，现有 app 零感知。
  final IosPalette iosPalette;

  static const Object _unset = Object();

  ThemeOptions copyWith({
    Set<ThemeStyle>? themeStyles,
    bool? glassEffects,
    bool? glassBackdrop,
    bool? paperTexture,
    bool? darkMode,
    bool? brandFooter,
    Object? accentColor = _unset,
    Object? accentColorDark = _unset,
    bool? roundedCorners,
    bool? fontScaling,
    bool? animations,
    bool? sfSymbols,
    IosPalette? iosPalette,
  }) => ThemeOptions(
    themeStyles: themeStyles ?? this.themeStyles,
    glassEffects: glassEffects ?? this.glassEffects,
    glassBackdrop: glassBackdrop ?? this.glassBackdrop,
    paperTexture: paperTexture ?? this.paperTexture,
    darkMode: darkMode ?? this.darkMode,
    brandFooter: brandFooter ?? this.brandFooter,
    accentColor: identical(accentColor, _unset)
        ? this.accentColor
        : accentColor as Color?,
    accentColorDark: identical(accentColorDark, _unset)
        ? this.accentColorDark
        : accentColorDark as Color?,
    roundedCorners: roundedCorners ?? this.roundedCorners,
    fontScaling: fontScaling ?? this.fontScaling,
    animations: animations ?? this.animations,
    sfSymbols: sfSymbols ?? this.sfSymbols,
    iosPalette: iosPalette ?? this.iosPalette,
  );

  /// 把请求的风格收窄到 [themeStyles] 允许的范围；被关掉就回退第一个启用的。
  ThemeStyle resolveStyle(ThemeStyle requested) {
    if (themeStyles.contains(requested)) return requested;
    return ThemeStyle.values.firstWhere(
      themeStyles.contains,
      orElse: () => ThemeStyle.swiss,
    );
  }

  /// 实际生效的外观模式：关掉 [darkMode] 时一律浅色。
  AppearanceMode effectiveAppearanceMode(AppearanceMode mode) =>
      darkMode ? mode : AppearanceMode.light;

  /// 是否强制浅色（给不接受 `AppearanceMode` 的 `AppTheme.darkTheme` / `KitApp` 用）。
  bool resolveDark(bool requestedDark) => darkMode && requestedDark;

  /// 当前深浅模式下生效的强调色（null = 用主题预置色）。
  ///
  /// 浅色用 [accentColor]；深色优先 [accentColorDark]，没配就沿用 [accentColor]。
  Color? effectiveAccentColor({required bool isDark}) =>
      isDark ? (accentColorDark ?? accentColor) : accentColor;

  /// 把 [tokens] 按当前开关加工：强调色覆盖、关掉圆角改直角。
  ///
  /// 两个开关都没触发时原样返回同一实例，保证默认配置零开销且视觉不变。
  ThemeTokens applyToTokens(ThemeTokens tokens) {
    // 色板只在 token 组装处解析：传进来的 iOS 26 tokens 若色板与开关不一致
    // （调用方忘了把 iosPalette 传给 tokensFor），在这里按开关重解析，
    // 保证 ThemeOptions 是唯一真相源。
    final base =
        tokens.themeStyle == ThemeStyle.ios26 &&
            tokens.ios26Chrome.palette != iosPalette
        ? tokensFor(
            ThemeStyle.ios26,
            tokens.isDark,
            highContrast: tokens.highContrast,
            boldText: tokens.boldText,
            iosPalette: iosPalette,
          )
        : tokens;
    final accent = effectiveAccentColor(isDark: base.isDark);
    final square = !roundedCorners;
    if (accent == null && !square) return base;

    final scheme = accent == null
        ? base.colorScheme
        : base.colorScheme.copyWith(
            primary: accent,
            onPrimary: accent.computeLuminance() > 0.179
                ? Colors.black
                : Colors.white,
          );
    return ThemeTokens(
      colorScheme: scheme,
      extras: base.extras,
      extendedColors: base.extendedColors,
      textTheme: base.textTheme,
      shapes: square ? KitShapes.square : base.shapes,
      isDark: base.isDark,
      themeStyle: base.themeStyle,
      cornerStyle: square ? CornerStyle.square : base.cornerStyle,
      spacing: base.spacing,
      tagColors: base.tagColors,
      highContrast: base.highContrast,
      boldText: base.boldText,
      typography: base.typography,
      ios26Chrome: base.ios26Chrome,
      ios26Surfaces: base.ios26Surfaces,
    );
  }

  /// 把字体缩放开关落成 [MediaQueryData]。
  MediaQueryData applyToMediaQuery(MediaQueryData data) =>
      fontScaling ? data : data.copyWith(textScaler: TextScaler.noScaling);

  /// 在应用外壳的 `builder` 里包一层，让 [fontScaling] 开关生效。
  ///
  /// 自己写 MaterialApp 的 app 需要在 `MaterialApp.builder` 里调用它
  /// （`KitApp` / `KitAppShell` / demo 的外壳已自动调用）。
  Widget wrapMediaQuery(BuildContext context, Widget child) {
    if (fontScaling) return child;
    final data = MediaQuery.maybeOf(context);
    if (data == null) return child;
    return MediaQuery(data: applyToMediaQuery(data), child: child);
  }

  @override
  bool operator ==(Object other) =>
      other is ThemeOptions &&
      _sameStyles(other.themeStyles, themeStyles) &&
      other.glassEffects == glassEffects &&
      other.glassBackdrop == glassBackdrop &&
      other.paperTexture == paperTexture &&
      other.darkMode == darkMode &&
      other.brandFooter == brandFooter &&
      other.accentColor == accentColor &&
      other.accentColorDark == accentColorDark &&
      other.roundedCorners == roundedCorners &&
      other.fontScaling == fontScaling &&
      other.animations == animations &&
      other.sfSymbols == sfSymbols &&
      other.iosPalette == iosPalette;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(themeStyles),
    glassEffects,
    glassBackdrop,
    paperTexture,
    darkMode,
    brandFooter,
    accentColor,
    accentColorDark,
    roundedCorners,
    fontScaling,
    animations,
    sfSymbols,
    iosPalette,
  );
}

bool _sameStyles(Set<ThemeStyle> a, Set<ThemeStyle> b) =>
    a.length == b.length && a.containsAll(b);
