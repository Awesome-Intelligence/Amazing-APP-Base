import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show ColorScheme;

import '../settings/theme_enums.dart' show ThemeStyle;
import 'kit_shapes.dart';
import 'theme_tokens.dart';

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
    required super.child,
  });

  /// 当前生效的 tokens。
  final ThemeTokens tokens;

  /// 系统是否关掉了动画（无障碍设置）。除平台传入外，`motionDisabled` 还会合并
  /// `MediaQuery` 的 `disableAnimations` / `reduceMotion`。
  final bool reducedMotion;

  /// 系统是否开启了「降低透明度」（Reduce Transparency）。
  ///
  /// Flutter 的 `MediaQuery` 未直接暴露该开关，宿主 app 可通过平台通道读取
  /// `UIAccessibilityIsReduceTransparencyEnabled()` 后传到这里（也可经 `MediaQuery`
  /// 注入自定义数据或直接用 `LiquidGlass.reduceTransparency` 覆盖）。
  final bool reduceTransparency;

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

  static bool reducedMotionOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<KitTheme>()?.reducedMotion ??
      false;

  static bool reduceTransparencyOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<KitTheme>()
          ?.reduceTransparency ??
      false;

  @override
  bool updateShouldNotify(KitTheme oldWidget) =>
      tokens != oldWidget.tokens ||
      reducedMotion != oldWidget.reducedMotion ||
      reduceTransparency != oldWidget.reduceTransparency;
}

/// 系统是否开启「增强对比度」（Increase Contrast）。无 `MediaQuery` 祖先时返回 false。
bool highContrastOf(BuildContext context) =>
    MediaQuery.maybeOf(context)?.highContrast ?? false;

/// 玻璃/材质是否应走高不透明度的低透明回退：
/// 「降低透明度」开启，或「增强对比度」开启（HIG：增强对比度下玻璃需要更实的底色与清晰描边）。
bool reduceTransparencyOf(BuildContext context) =>
    KitTheme.reduceTransparencyOf(context) || highContrastOf(context);

/// 主题化圆角：组件只传「这处该用多大半径」，风格由主题决定。
///
/// 组件里别写死 `BorderRadius.circular(x)` —— 写死了就跟主题脱钩，
/// 换风格时那几处不变，看起来就是「半套主题」。
///
/// 圆形（头像、指示点）不在此列：那是图形本身，不是风格。
BorderRadius themedCorner(BuildContext context, double radius) {
  final tokens = KitTheme.of(context);
  if (tokens.cornerStyle == CornerStyle.square) return BorderRadius.zero;
  return BorderRadius.circular(radius);
}

/// 主题化圆角（返回 double 半径），给需要数值的地方用（如 `BorderRadius.all`）。
double themedRadius(BuildContext context, double radius) {
  final tokens = KitTheme.of(context);
  return tokens.cornerStyle == CornerStyle.square ? 0 : radius;
}

/// 圆形（或按主题风格的直角）。
///
/// 日历的日期格、头像这类「本来就是圆」的元素用它：
/// Swiss 这种直角风格下改成方形，否则整套主题里会剩几个圆点格格不入。
/// 半径给 9999 是惯例写法 —— 超过边长一半时绘制结果就是正圆，不用先量尺寸。
BorderRadius themedCircleShape(BuildContext context) {
  final tokens = KitTheme.of(context);
  return tokens.cornerStyle == CornerStyle.square
      ? BorderRadius.zero
      : BorderRadius.circular(9999);
}

/// 控件圆角（按钮 / 输入框）。
///
/// iOS 26 输入框 12px 连续圆角（按钮的胶囊形由按钮自己走 KitShapes.pill）；
/// 直角风格走直角，其它风格沿用调用方给的默认。
BorderRadius themedControlRadius(BuildContext context, BorderRadius fallback) {
  final tokens = KitTheme.of(context);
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
  if (tokens.cornerStyle == CornerStyle.square) return BorderRadius.zero;
  if (outerRadius >= 999) return KitShapes.pill;
  final r = (outerRadius - inset).clamp(minRadius, outerRadius);
  return BorderRadius.circular(r);
}

/// 文字级强调蓝：浅色下小字号（<17pt 或常规字重）用加深蓝保证 ≥4.5:1，
/// 大字号/图标/深色模式用系统蓝。
Color themedAccentTextColor(BuildContext context, {bool smallText = true}) {
  final tokens = KitTheme.of(context);
  if (tokens.themeStyle == ThemeStyle.ios26 &&
      !tokens.isDark &&
      smallText &&
      !highContrastOf(context)) {
    return const Color(0xFF0062CE);
  }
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
  if (tokens.themeStyle == ThemeStyle.swiss &&
      fallback.value > FontWeight.normal.value) {
    return FontWeight.bold;
  }
  return fallback;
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
