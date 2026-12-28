// 排版 tokens（预设风格 + 基础 M3 排版）。
//
// height 是字号倍数（Flutter 的 TextStyle.height），不是绝对行高 —— 改排版时注意。

import 'package:material_ui/material_ui.dart'
    show FontVariation, FontWeight, TextStyle, TextTheme;

/// 字体栈（Swiss / E-Ink 等系统字体风格 **不打包字体文件**，用系统字体族；
/// iOS 26 例外，见 [kSfProFamily]）。
///
/// 引擎按顺序找字体族，找不到就静默跳到下一个，所以这套栈在三个平台都能用，
/// 只是字形取决于系统：iOS / macOS 上是宋体 / Helvetica Neue，Android 上落到
/// Noto Serif CJK / Roboto Condensed。要跨平台字形完全一致，app 自己打包字体
/// 再造一套 tokens 传给 `KitApp(tokens:)`。
const String kSerifFamily = 'Songti SC';
const List<String> kSerifFallback = <String>['Noto Serif CJK SC', 'serif'];
const String kGroteskFamily = 'Helvetica Neue';
const List<String> kGroteskFallback = <String>[
  'Arial',
  'sans-serif-condensed',
  'sans-serif',
];

/// iOS 26 字体：底座打包的 SF Pro 可变子集（`packages/kit/` 前缀让 app 侧也能命中
/// kit 包内字体）。英文/数字直接命中真实 SF Pro，中文落到苹方（Apple 官方搭配）。
const String kSfProFamily = 'packages/kit/KitSfPro';
const List<String> kSfProFallback = <String>[
  'PingFang SC',
  '.SF Pro Text',
  'SF Pro Text',
  'Helvetica Neue',
  'Noto Sans CJK SC',
  'Roboto',
  'sans-serif',
];

/// SF Pro 可变字体的光学字号 + 字重轴：`opsz` 控制在 17（SF Pro Text 切口）到
/// 20~34（SF Pro Display 切口）之间，与字号一一对应；`wght` 显式写出，避免引擎合并
/// fontVariations 与 fontWeight 时丢字重。
const List<FontVariation> _sfOpsz17W400 = <FontVariation>[
  FontVariation('opsz', 17),
  FontVariation('wght', 400),
];
const List<FontVariation> _sfOpsz17W500 = <FontVariation>[
  FontVariation('opsz', 17),
  FontVariation('wght', 500),
];
const List<FontVariation> _sfOpsz17W600 = <FontVariation>[
  FontVariation('opsz', 17),
  FontVariation('wght', 600),
];
const List<FontVariation> _sfOpsz20W600 = <FontVariation>[
  FontVariation('opsz', 20),
  FontVariation('wght', 600),
];
const List<FontVariation> _sfOpsz22W600 = <FontVariation>[
  FontVariation('opsz', 22),
  FontVariation('wght', 600),
];
const List<FontVariation> _sfOpsz28W600 = <FontVariation>[
  FontVariation('opsz', 28),
  FontVariation('wght', 600),
];
const List<FontVariation> _sfOpsz28W700 = <FontVariation>[
  FontVariation('opsz', 28),
  FontVariation('wght', 700),
];
const List<FontVariation> _sfOpsz34W700 = <FontVariation>[
  FontVariation('opsz', 34),
  FontVariation('wght', 700),
];

/// 给一套排版整体套上字体栈（15 个样式逐个套）。
///
/// 只在 `tokensFor` 里用：预设排版本身是 `const`，字体族在运行时套上去，
/// 这样品牌 tokens 想换字体只要自己传 `textTheme`。
TextTheme applyFontStack(
  TextTheme base, {
  required String family,
  required List<String> fallback,
}) {
  TextStyle? f(TextStyle? s) =>
      s?.copyWith(fontFamily: family, fontFamilyFallback: fallback);
  return TextTheme(
    displayLarge: f(base.displayLarge),
    displayMedium: f(base.displayMedium),
    displaySmall: f(base.displaySmall),
    headlineLarge: f(base.headlineLarge),
    headlineMedium: f(base.headlineMedium),
    headlineSmall: f(base.headlineSmall),
    titleLarge: f(base.titleLarge),
    titleMedium: f(base.titleMedium),
    titleSmall: f(base.titleSmall),
    bodyLarge: f(base.bodyLarge),
    bodyMedium: f(base.bodyMedium),
    bodySmall: f(base.bodySmall),
    labelLarge: f(base.labelLarge),
    labelMedium: f(base.labelMedium),
    labelSmall: f(base.labelSmall),
  );
}

/// Mono 排版。
const TextTheme monoTextTheme = TextTheme(
  displayLarge: TextStyle(
    fontWeight: FontWeight.w400,
    height: 1.1228,
    fontSize: 57,
    letterSpacing: -0.25,
  ),
  displayMedium: TextStyle(
    fontWeight: FontWeight.w400,
    height: 1.1556,
    fontSize: 45,
    letterSpacing: 0,
  ),
  displaySmall: TextStyle(
    fontWeight: FontWeight.w400,
    height: 1.2222,
    fontSize: 36,
    letterSpacing: 0,
  ),
  headlineLarge: TextStyle(
    fontWeight: FontWeight.w400,
    height: 1.25,
    fontSize: 32,
    letterSpacing: 0,
  ),
  headlineMedium: TextStyle(
    fontWeight: FontWeight.w400,
    height: 1.2857,
    fontSize: 28,
    letterSpacing: 0,
  ),
  headlineSmall: TextStyle(
    fontWeight: FontWeight.w400,
    height: 1.3333,
    fontSize: 24,
    letterSpacing: 0,
  ),
  titleLarge: TextStyle(
    fontWeight: FontWeight.w400,
    height: 1.2727,
    fontSize: 22,
    letterSpacing: 0,
  ),
  titleMedium: TextStyle(
    fontWeight: FontWeight.w500,
    height: 1.5,
    fontSize: 16,
    letterSpacing: 0.15,
  ),
  titleSmall: TextStyle(
    fontWeight: FontWeight.w500,
    height: 1.4286,
    fontSize: 14,
    letterSpacing: 0.1,
  ),
  bodyLarge: TextStyle(
    fontWeight: FontWeight.w400,
    height: 1.5,
    fontSize: 16,
    letterSpacing: 0.5,
  ),
  bodyMedium: TextStyle(
    fontWeight: FontWeight.w400,
    height: 1.4286,
    fontSize: 14,
    letterSpacing: 0.25,
  ),
  bodySmall: TextStyle(
    fontWeight: FontWeight.w400,
    height: 1.3333,
    fontSize: 12,
    letterSpacing: 0.4,
  ),
  labelLarge: TextStyle(
    fontWeight: FontWeight.w500,
    height: 1.4286,
    fontSize: 14,
    letterSpacing: 0.1,
  ),
  labelMedium: TextStyle(
    fontWeight: FontWeight.w500,
    height: 1.3333,
    fontSize: 12,
    letterSpacing: 0.5,
  ),
  labelSmall: TextStyle(
    fontWeight: FontWeight.w500,
    height: 1.4545,
    fontSize: 11,
    letterSpacing: 0.5,
  ),
);

/// Swiss 排版。
const TextTheme swissTextTheme = TextTheme(
  displayLarge: TextStyle(
    fontWeight: FontWeight.w700,
    height: 0.9773,
    fontSize: 88,
    letterSpacing: -2.64,
  ),
  displayMedium: TextStyle(
    fontWeight: FontWeight.w700,
    height: 1.0,
    fontSize: 56,
    letterSpacing: -1.12,
  ),
  displaySmall: TextStyle(
    fontWeight: FontWeight.w700,
    height: 1.0625,
    fontSize: 32,
    letterSpacing: 0,
  ),
  headlineLarge: TextStyle(
    fontWeight: FontWeight.w700,
    height: 1.0,
    fontSize: 56,
    letterSpacing: -1.12,
  ),
  headlineMedium: TextStyle(
    fontWeight: FontWeight.w700,
    height: 1.0625,
    fontSize: 32,
    letterSpacing: 0,
  ),
  headlineSmall: TextStyle(
    fontWeight: FontWeight.w700,
    height: 1.4,
    fontSize: 20,
    letterSpacing: 0,
  ),
  titleLarge: TextStyle(
    fontWeight: FontWeight.w700,
    height: 1.0625,
    fontSize: 32,
    letterSpacing: 0,
  ),
  titleMedium: TextStyle(
    fontWeight: FontWeight.w700,
    height: 1.4,
    fontSize: 20,
    letterSpacing: 0,
  ),
  titleSmall: TextStyle(
    fontWeight: FontWeight.w700,
    height: 1.3333,
    fontSize: 15,
    letterSpacing: 0,
  ),
  bodyLarge: TextStyle(
    fontWeight: FontWeight.w400,
    height: 1.4,
    fontSize: 20,
    letterSpacing: 0,
  ),
  bodyMedium: TextStyle(
    fontWeight: FontWeight.w400,
    height: 1.4667,
    fontSize: 15,
    letterSpacing: 0,
  ),
  bodySmall: TextStyle(
    fontWeight: FontWeight.w400,
    height: 1.4615,
    fontSize: 13,
    letterSpacing: 0,
  ),
  labelLarge: TextStyle(
    fontWeight: FontWeight.w700,
    height: 1.3077,
    fontSize: 13,
    letterSpacing: 1.04,
  ),
  labelMedium: TextStyle(
    fontWeight: FontWeight.w700,
    height: 1.2727,
    fontSize: 11,
    letterSpacing: 0.88,
  ),
  labelSmall: TextStyle(
    fontWeight: FontWeight.w700,
    height: 1.2727,
    fontSize: 11,
    letterSpacing: 0.88,
  ),
);

/// E-Ink 排版。
const TextTheme eInkTextTheme = TextTheme(
  displayLarge: TextStyle(
    fontWeight: FontWeight.w600,
    height: 1.1944,
    fontSize: 36,
    letterSpacing: -0.72,
  ),
  displayMedium: TextStyle(
    fontWeight: FontWeight.w600,
    height: 1.2857,
    fontSize: 28,
    letterSpacing: -0.28,
  ),
  displaySmall: TextStyle(
    fontWeight: FontWeight.w500,
    height: 1.35,
    fontSize: 20,
    letterSpacing: 0,
  ),
  headlineLarge: TextStyle(
    fontWeight: FontWeight.w600,
    height: 1.2857,
    fontSize: 28,
    letterSpacing: -0.28,
  ),
  headlineMedium: TextStyle(
    fontWeight: FontWeight.w500,
    height: 1.35,
    fontSize: 20,
    letterSpacing: 0,
  ),
  headlineSmall: TextStyle(
    fontWeight: FontWeight.w500,
    height: 1.375,
    fontSize: 16,
    letterSpacing: 0,
  ),
  titleLarge: TextStyle(
    fontWeight: FontWeight.w500,
    height: 1.35,
    fontSize: 20,
    letterSpacing: 0,
  ),
  titleMedium: TextStyle(
    fontWeight: FontWeight.w600,
    height: 1.375,
    fontSize: 16,
    letterSpacing: 0,
  ),
  titleSmall: TextStyle(
    fontWeight: FontWeight.w600,
    height: 1.3846,
    fontSize: 13,
    letterSpacing: 0,
  ),
  bodyLarge: TextStyle(
    fontWeight: FontWeight.w400,
    height: 1.5625,
    fontSize: 16,
    letterSpacing: 0,
  ),
  bodyMedium: TextStyle(
    fontWeight: FontWeight.w400,
    height: 1.5385,
    fontSize: 13,
    letterSpacing: 0,
  ),
  bodySmall: TextStyle(
    fontWeight: FontWeight.w400,
    height: 1.5,
    fontSize: 12,
    letterSpacing: 0,
  ),
  labelLarge: TextStyle(
    fontWeight: FontWeight.w600,
    height: 1.4167,
    fontSize: 12,
    letterSpacing: 0.72,
  ),
  labelMedium: TextStyle(
    fontWeight: FontWeight.w600,
    height: 1.4167,
    fontSize: 12,
    letterSpacing: 0.72,
  ),
  labelSmall: TextStyle(
    fontWeight: FontWeight.w600,
    height: 1.3636,
    fontSize: 11,
    letterSpacing: 0.66,
  ),
);

/// iOS 26 排版：对齐 HIG「Typography → Large (default)」字号阶梯：
/// 大标题 34/41、标题一 28/34、标题二 22/28、标题三 20/25、Headline 17/22 Semibold、
/// Body 17/22 Regular、Subhead 15/20、Footnote 13/18、Caption 11/13。
///
/// 字距严格取官方 tracking 表（24pt 是分界：以上为正 tracking 如 34pt +0.40，
/// 以下收紧如 22pt -0.26、20pt -0.45、17pt -0.43），不再给 20/22pt 误用正字距。
const TextTheme ios26TextTheme = TextTheme(
  displayLarge: TextStyle(
    fontWeight: FontWeight.w700,
    height: 41 / 34,
    fontSize: 34,
    letterSpacing: 0.40,
    fontFamily: kSfProFamily,
    fontFamilyFallback: kSfProFallback,
    fontVariations: _sfOpsz34W700,
  ),
  displayMedium: TextStyle(
    fontWeight: FontWeight.w700,
    height: 34 / 28,
    fontSize: 28,
    letterSpacing: 0.38,
    fontFamily: kSfProFamily,
    fontFamilyFallback: kSfProFallback,
    fontVariations: _sfOpsz28W700,
  ),
  displaySmall: TextStyle(
    fontWeight: FontWeight.w600,
    height: 28 / 22,
    fontSize: 22,
    letterSpacing: -0.26,
    fontFamily: kSfProFamily,
    fontFamilyFallback: kSfProFallback,
    fontVariations: _sfOpsz22W600,
  ),
  headlineLarge: TextStyle(
    fontWeight: FontWeight.w600,
    height: 34 / 28,
    fontSize: 28,
    letterSpacing: 0.38,
    fontFamily: kSfProFamily,
    fontFamilyFallback: kSfProFallback,
    fontVariations: _sfOpsz28W600,
  ),
  headlineMedium: TextStyle(
    fontWeight: FontWeight.w600,
    height: 28 / 22,
    fontSize: 22,
    letterSpacing: -0.26,
    fontFamily: kSfProFamily,
    fontFamilyFallback: kSfProFallback,
    fontVariations: _sfOpsz22W600,
  ),
  headlineSmall: TextStyle(
    fontWeight: FontWeight.w600,
    height: 22 / 17,
    fontSize: 17,
    letterSpacing: -0.43,
    fontFamily: kSfProFamily,
    fontFamilyFallback: kSfProFallback,
    fontVariations: _sfOpsz17W600,
  ),
  titleLarge: TextStyle(
    fontWeight: FontWeight.w600,
    height: 25 / 20,
    fontSize: 20,
    letterSpacing: -0.45,
    fontFamily: kSfProFamily,
    fontFamilyFallback: kSfProFallback,
    fontVariations: _sfOpsz20W600,
  ),
  titleMedium: TextStyle(
    fontWeight: FontWeight.w600,
    height: 22 / 17,
    fontSize: 17,
    letterSpacing: -0.43,
    fontFamily: kSfProFamily,
    fontFamilyFallback: kSfProFallback,
    fontVariations: _sfOpsz17W600,
  ),
  titleSmall: TextStyle(
    fontWeight: FontWeight.w600,
    height: 20 / 15,
    fontSize: 15,
    letterSpacing: -0.23,
    fontFamily: kSfProFamily,
    fontFamilyFallback: kSfProFallback,
    fontVariations: _sfOpsz17W600,
  ),
  bodyLarge: TextStyle(
    fontWeight: FontWeight.w400,
    height: 22 / 17,
    fontSize: 17,
    letterSpacing: -0.43,
    fontFamily: kSfProFamily,
    fontFamilyFallback: kSfProFallback,
    fontVariations: _sfOpsz17W400,
  ),
  bodyMedium: TextStyle(
    fontWeight: FontWeight.w400,
    height: 20 / 15,
    fontSize: 15,
    letterSpacing: -0.23,
    fontFamily: kSfProFamily,
    fontFamilyFallback: kSfProFallback,
    fontVariations: _sfOpsz17W400,
  ),
  bodySmall: TextStyle(
    fontWeight: FontWeight.w400,
    height: 18 / 13,
    fontSize: 13,
    letterSpacing: -0.08,
    fontFamily: kSfProFamily,
    fontFamilyFallback: kSfProFallback,
    fontVariations: _sfOpsz17W400,
  ),
  labelLarge: TextStyle(
    fontWeight: FontWeight.w600,
    height: 22 / 17,
    fontSize: 17,
    letterSpacing: -0.43,
    fontFamily: kSfProFamily,
    fontFamilyFallback: kSfProFallback,
    fontVariations: _sfOpsz17W600,
  ),
  labelMedium: TextStyle(
    fontWeight: FontWeight.w500,
    height: 18 / 13,
    fontSize: 13,
    letterSpacing: -0.08,
    fontFamily: kSfProFamily,
    fontFamilyFallback: kSfProFallback,
    fontVariations: _sfOpsz17W500,
  ),
  labelSmall: TextStyle(
    fontWeight: FontWeight.w500,
    height: 13 / 11,
    fontSize: 11,
    letterSpacing: 0.06,
    fontFamily: kSfProFamily,
    fontFamilyFallback: kSfProFallback,
    fontVariations: _sfOpsz17W500,
  ),
);

/// 无障碍「粗体文本（Bold Text）」字重映射：只加粗一档，字号/行高/字距不动。
///
/// Apple HIG Accessibility 要求开启 Bold Text 后文字整体变重；对可变字体
/// 不能只改 `fontWeight` —— 显式 `fontVariations` 里的 `wght` 轴会覆盖它，
/// 所以这里同时重写 `wght`（保留 `opsz` 光学字号轴）。
FontWeight boldTextFontWeight(FontWeight weight) {
  final v = weight.value;
  if (v >= 900) return FontWeight.w900;
  if (v >= 800) return FontWeight.w900;
  if (v >= 700) return FontWeight.w800;
  if (v >= 600) return FontWeight.w700;
  return FontWeight.w600;
}

List<FontVariation>? _boldVariations(
  List<FontVariation>? variations,
  FontWeight weight,
) {
  if (variations == null || variations.isEmpty) return variations;
  var opsz = 17.0;
  for (final v in variations) {
    if (v.axis == 'opsz') opsz = v.value;
  }
  return <FontVariation>[
    FontVariation('opsz', opsz),
    FontVariation('wght', weight.value.toDouble()),
  ];
}

TextStyle? _boldStyle(TextStyle? style) {
  if (style == null) return null;
  final weight = boldTextFontWeight(style.fontWeight ?? FontWeight.w400);
  return style.copyWith(
    fontWeight: weight,
    fontVariations: _boldVariations(style.fontVariations, weight),
  );
}

/// iOS 26 排版在系统开启「粗体文本」时的整组加粗版本（字号/行高/字距保持不变）。
TextTheme ios26BoldTextTheme(TextTheme base) => TextTheme(
  displayLarge: _boldStyle(base.displayLarge),
  displayMedium: _boldStyle(base.displayMedium),
  displaySmall: _boldStyle(base.displaySmall),
  headlineLarge: _boldStyle(base.headlineLarge),
  headlineMedium: _boldStyle(base.headlineMedium),
  headlineSmall: _boldStyle(base.headlineSmall),
  titleLarge: _boldStyle(base.titleLarge),
  titleMedium: _boldStyle(base.titleMedium),
  titleSmall: _boldStyle(base.titleSmall),
  bodyLarge: _boldStyle(base.bodyLarge),
  bodyMedium: _boldStyle(base.bodyMedium),
  bodySmall: _boldStyle(base.bodySmall),
  labelLarge: _boldStyle(base.labelLarge),
  labelMedium: _boldStyle(base.labelMedium),
  labelSmall: _boldStyle(base.labelSmall),
);

