import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show ColorScheme, Colors;

import '../settings/theme_enums.dart' show ThemeStyle;
import 'ios26_colors.dart' show Ios26Colors;
import 'kit_shapes.dart';
import 'theme_options.dart';
import 'theme_tokens.dart';
import 'typography_tokens.dart' show boldTextFontWeight;

/// iOS 27「Liquid Glass 外观」滑块（超透明 ↔ 完全着色）的材质档位。
///
/// 系统设置里的滑块让用户自行在极致通透与完全着色之间选择；App 读取该偏好后
/// 传给 [KitTheme.glassTintLevel]（或 [AppTheme.glassTintLevel] / [KitApp.glassTintLevel]），
/// 所有玻璃组件便统一按档位调整漫射与染色强度，无需逐个设置。
enum LiquidGlassTintLevel {
  /// 极致通透：更低的底色不透明度、更轻的漫射，适合壁纸/照片背景。
  clear,

  /// 系统默认均衡档（与 iOS 26/27 标准控件一致）。
  regular,

  /// 完全着色：更高不透明度与漫射，文字与符号在复杂内容上最易读。
  tinted,
}

/// 主题作用域 —— 把 [ThemeTokens] 注入 widget 树。
///
/// 为什么不用 Material 的 `Theme.of`：底色（[ColorSchemeExtras.background]）、
/// 扩展语义色、圆角风格、标签色板这些都不在 `ThemeData` 里，硬塞进去要改一堆
/// ComponentTheme；单独一个 InheritedWidget 更干净，也不受 MaterialApp 覆盖影响。
///
/// 用法：`KitTheme.of(context).extendedColors.success`。
class KitTheme extends InheritedWidget {
  const KitTheme({
    super.key,
    required this.tokens,
    this.reducedMotion = false,
    this.reduceTransparency = false,
    this.reduceBrightness = false,
    this.glassTintLevel = LiquidGlassTintLevel.regular,
    this.options = const ThemeOptions(),
    required super.child,
  });

  /// 当前生效的 tokens。
  final ThemeTokens tokens;

  /// 下游声明的主题开关（玻璃 / 圆角 / 强调色 / 动效 / 品牌页脚等）。
  final ThemeOptions options;

  /// 系统是否关掉了动画（无障碍设置）。除平台传入外，`motionDisabled` 还会合并
  /// `MediaQuery` 的 `disableAnimations` / `reduceMotion`。
  final bool reducedMotion;

  /// 系统是否开启了「降低透明度」（Reduce Transparency）。
  ///
  /// Flutter 的 `MediaQuery` 未直接暴露该开关，宿主 app 可通过平台通道读取
  /// `UIAccessibilityIsReduceTransparencyEnabled()` 后传到这里（也可经 `MediaQuery`
  /// 注入自定义数据或直接用 `LiquidGlass.reduceTransparency` 覆盖）。
  final bool reduceTransparency;

  /// 系统是否开启了「减少明亮效果」（Reduce Brightness，iOS 26.4+）。
  /// 开启后玻璃按钮按压不再闪亮/变暗，镜面高光也相应收敛。
  final bool reduceBrightness;

  /// 对应 iOS 27「设置 → 显示与亮度 → Liquid Glass」的透明度滑块档位。
  final LiquidGlassTintLevel glassTintLevel;

  /// 取当前 tokens。没有作用域时回落到通用 M3 浅色，保证预览/单测不炸。
  static ThemeTokens of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<KitTheme>();
    return scope?.tokens ??
        themeTokens(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6750A4)),
          isDark: false,
        );
  }

  static KitTheme? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<KitTheme>();

  /// 取当前生效的主题开关；没有作用域时用默认配置（全部特性开启）。
  static ThemeOptions optionsOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<KitTheme>()?.options ??
      const ThemeOptions();

  static bool reducedMotionOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<KitTheme>()?.reducedMotion ??
      false;

  static bool reduceTransparencyOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<KitTheme>()
          ?.reduceTransparency ??
      false;

  static bool reduceBrightnessOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<KitTheme>()
          ?.reduceBrightness ??
      false;

  static LiquidGlassTintLevel glassTintLevelOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<KitTheme>()?.glassTintLevel ??
      LiquidGlassTintLevel.regular;

  @override
  bool updateShouldNotify(KitTheme oldWidget) =>
      tokens != oldWidget.tokens ||
      reducedMotion != oldWidget.reducedMotion ||
      reduceTransparency != oldWidget.reduceTransparency ||
      reduceBrightness != oldWidget.reduceBrightness ||
      glassTintLevel != oldWidget.glassTintLevel ||
      options != oldWidget.options;
}

/// 系统是否开启「增强对比度」（Increase Contrast）。无 `MediaQuery` 祖先时返回 false。
bool highContrastOf(BuildContext context) =>
    MediaQuery.maybeOf(context)?.highContrast ?? false;

/// iOS 26 是否处于增强对比度：色板 tokens 或 `MediaQuery` 任一为真。
///
/// 这样即使宿主只注入了 `ios26ThemeTokens(..., highContrast: true)` 而未套
/// `MediaQuery(highContrast: true)`，组件仍能解析到正确的四态系统色。
bool ios26HighContrastOf(BuildContext context) =>
    KitTheme.of(context).highContrast || highContrastOf(context);

/// 玻璃/材质是否应走高不透明度的低透明回退：
/// 「降低透明度」开启，或「增强对比度」开启（HIG：增强对比度下玻璃需要更实的底色与清晰描边）。
bool reduceTransparencyOf(BuildContext context) =>
    KitTheme.reduceTransparencyOf(context) || highContrastOf(context);

/// 是否收敛亮光闪烁（iOS 26.4「减少明亮效果」）：
/// 显式开启，或「增强对比度」开启时同样避免按压亮度跳变。
bool reduceBrightnessOf(BuildContext context) =>
    KitTheme.reduceBrightnessOf(context) || highContrastOf(context);

/// 取当前 Liquid Glass 着色档位（iOS 27 透明度滑块）。
LiquidGlassTintLevel glassTintLevelOf(BuildContext context) =>
    KitTheme.glassTintLevelOf(context);

/// 主题化圆角：组件只传「这处该用多大半径」，风格由主题决定。
///
/// 组件里别写死 `BorderRadius.circular(x)` —— 写死了就跟主题脱钩，
/// 换风格时那几处不变，看起来就是「半套主题」。
///
/// 圆形（头像、指示点）不在此列：那是图形本身，不是风格。
BorderRadius themedCorner(BuildContext context, double radius) {
  final tokens = KitTheme.of(context);
  if (!KitTheme.optionsOf(context).roundedCorners ||
      tokens.cornerStyle == CornerStyle.square)
    return BorderRadius.zero;
  return BorderRadius.circular(radius);
}

/// 主题化圆角（返回 double 半径），给需要数值的地方用（如 `BorderRadius.all`）。
double themedRadius(BuildContext context, double radius) {
  final tokens = KitTheme.of(context);
  if (!KitTheme.optionsOf(context).roundedCorners ||
      tokens.cornerStyle == CornerStyle.square)
    return 0;
  return radius;
}

/// 胶囊形（999 半径），关掉圆角开关时退化为直角。
BorderRadius themedPill(BuildContext context) =>
    KitTheme.optionsOf(context).roundedCorners
    ? KitShapes.pill
    : BorderRadius.zero;

/// 圆形（或按主题风格的直角）。
///
/// 日历的日期格、头像这类「本来就是圆」的元素用它：
/// Swiss 这种直角风格下改成方形，否则整套主题里会剩几个圆点格格不入。
/// 半径给 9999 是惯例写法 —— 超过边长一半时绘制结果就是正圆，不用先量尺寸。
BorderRadius themedCircleShape(BuildContext context) {
  final tokens = KitTheme.of(context);
  if (!KitTheme.optionsOf(context).roundedCorners ||
      tokens.cornerStyle == CornerStyle.square)
    return BorderRadius.zero;
  return BorderRadius.circular(9999);
}

/// 控件圆角（按钮 / 输入框）。
///
/// iOS 26 输入框 12px 连续圆角（按钮的胶囊形由按钮自己走 KitShapes.pill）；
/// 直角风格走直角，其它风格沿用调用方给的默认。
BorderRadius themedControlRadius(BuildContext context, BorderRadius fallback) {
  final tokens = KitTheme.of(context);
  if (!KitTheme.optionsOf(context).roundedCorners) return BorderRadius.zero;
  if (tokens.themeStyle == ThemeStyle.ios26) return tokens.shapes.small;
  if (tokens.cornerStyle == CornerStyle.square) return BorderRadius.zero;
  return fallback;
}

/// 同心圆角（concentricity）：内层控件圆角 = 外层容器圆角 − 内边距。
///
/// HIG「Layout / Toolbars」要求标准按钮、输入框、自定义组件的圆角与所在栏或容器
/// 的外角同心，不能各自孤立写死半径。胶囊（999）容器或直角风格下分别退化为胶囊/直角。
BorderRadius themedConcentricRadius(
  BuildContext context, {
  required double outerRadius,
  required double inset,
  double minRadius = 4,
}) {
  final tokens = KitTheme.of(context);
  if (!KitTheme.optionsOf(context).roundedCorners ||
      tokens.cornerStyle == CornerStyle.square)
    return BorderRadius.zero;
  if (outerRadius >= 999) return KitShapes.pill;
  final r = (outerRadius - inset).clamp(minRadius, outerRadius);
  return BorderRadius.circular(r);
}

/// iOS 26 系统按压高亮色。
///
/// HIG 要求自定义控件始终有按压状态，同时 iOS 26 内容层关闭 Material 水波纹、
/// 改系统按压高亮；[prominent] 用于强调色实心按钮（如 alert 主按钮），
/// 在 iOS 26.4「减少明亮效果」或增强对比度开启时收敛为中性高亮，不再闪亮。
Color ios26PressHighlightColor(BuildContext context, {bool prominent = false}) {
  final tokens = KitTheme.of(context);
  if (prominent) {
    if (reduceBrightnessOf(context)) {
      return Colors.black.withValues(alpha: tokens.isDark ? 0.18 : 0.10);
    }
    return Colors.white.withValues(alpha: 0.18);
  }
  return tokens.colorScheme.onSurface.withValues(
    alpha: tokens.isDark ? 0.14 : 0.08,
  );
}

/// 文字级强调蓝：浅色下小字号（<17pt 或常规字重）用加深蓝保证 ≥4.5:1，
/// 大字号/图标/深色模式用系统蓝。
Color themedAccentTextColor(BuildContext context, {bool smallText = true}) {
  final tokens = KitTheme.of(context);
  if (KitTheme.optionsOf(context).effectiveAccentColor(isDark: tokens.isDark) !=
      null) {
    return tokens.colorScheme.primary;
  }
  if (tokens.themeStyle != ThemeStyle.ios26) return tokens.colorScheme.primary;
  if (ios26HighContrastOf(context)) {
    return Ios26Colors.selectedBlue(
      isDark: tokens.isDark,
      highContrast: true,
    );
  }
  if (!tokens.isDark && smallText) return Ios26Colors.blueTextLight;
  return tokens.colorScheme.primary;
}

/// 描边宽度（保留入口，当前各风格统一用调用方给定的宽度）。
double themedStrokeWidth(BuildContext context, double fallback) => fallback;

/// 禁用态文字色。
///
/// 瑞士规范要求「降对比但仍可读」—— M3 默认 onSurface 38% 透明读不了；
/// 瑞士改用 onSurfaceVariant（白底上 ≈8.9:1），降了对比但读得清。
Color themedDisabledContentColor(BuildContext context) {
  final tokens = KitTheme.of(context);
  if (tokens.themeStyle == ThemeStyle.swiss ||
      tokens.themeStyle == ThemeStyle.ios26)
    return tokens.colorScheme.onSurfaceVariant;
  return tokens.colorScheme.onSurface.withValues(alpha: 0.38);
}

/// 主题化字重 —— 瑞士规范只有 Normal / Bold 两档。
///
/// 规范原文「Typography: Two weights only」。Medium/SemiBold 在瑞士风格里要么读不出
/// 加粗感、要么糊成一团，所以只要比 Normal 重就统一上 Bold。
FontWeight themedFontWeight(BuildContext context, FontWeight fallback) {
  final tokens = KitTheme.of(context);
  // Bold Text 优先于主题自身的两档字重策略：无障碍要求必须加重。
  if (tokens.boldText) return boldTextFontWeight(fallback);
  if (tokens.themeStyle == ThemeStyle.swiss &&
      fallback.value > FontWeight.normal.value) {
    return FontWeight.bold;
  }
  return fallback;
}

/// 仅按「粗体文本（Bold Text）」映射字重；未开启时原样返回。
///
/// 组件里显式写死的 `fontWeight` 会覆盖排版 tokens 的加粗结果，走这个入口
/// 才能既不改变其它主题的既有字重，又让 iOS 26 粗体文本全局生效。
FontWeight accessibleFontWeight(BuildContext context, FontWeight fallback) {
  final tokens = KitTheme.of(context);
  if (!tokens.boldText) return fallback;
  return boldTextFontWeight(fallback);
}

/// 主题化文字对齐 —— 瑞士一律左对齐，绝不居中。
///
/// 网格版面里居中的标题会脱离左基线，看起来「没对齐」。
TextAlign themedTextAlign(BuildContext context, TextAlign centered) =>
    KitTheme.of(context).themeStyle == ThemeStyle.swiss
    ? TextAlign.start
    : centered;

/// 主题化横向对齐（`Column.crossAxisAlignment`）。
///
/// 只把文字改成左对齐、容器还居中，视觉上照样是「居中版面」，所以容器也得一起走这里。
CrossAxisAlignment themedCrossAxisAlignment(
  BuildContext context,
  CrossAxisAlignment centered,
) => KitTheme.of(context).themeStyle == ThemeStyle.swiss
    ? CrossAxisAlignment.start
    : centered;

/// 取标签色（业务代码禁止硬编码标签色，统一走这里）。
Color tagColor(BuildContext context, String name) =>
    KitTheme.of(context).tagColor(name);

/// 间距按主题密度换算 —— 组件里别写死 `SizedBox(height: 12)`，走这里。
///
/// [value] 是「M3 节奏下的数值」：密度为 1 的主题原样返回，
/// 瑞士收到 3/4、电子纸放到 5/4。写死的话换主题时节奏不变，
/// 看起来就是「同一套界面换了皮」。
double themedSpace(BuildContext context, double value) =>
    KitTheme.of(context).spacing.of(value);

/// 整组内边距按主题密度换算 —— 组件里别写死 `EdgeInsets.all(16)`，走这里。
///
/// 认得 `EdgeInsets` 与 `EdgeInsetsDirectional`（物理方向那套不换算，
/// 那种写法本来就不该有）。密度为 1 时原样返回，不多分配一个对象。
EdgeInsetsGeometry themedInsets(
  BuildContext context,
  EdgeInsetsGeometry value,
) {
  final density = KitTheme.of(context).spacing.density;
  if (density == 1) return value;
  return switch (value) {
    final EdgeInsets v => EdgeInsets.fromLTRB(
      v.left * density,
      v.top * density,
      v.right * density,
      v.bottom * density,
    ),
    final EdgeInsetsDirectional v => EdgeInsetsDirectional.fromSTEB(
      v.start * density,
      v.top * density,
      v.end * density,
      v.bottom * density,
    ),
    _ => value,
  };
}
