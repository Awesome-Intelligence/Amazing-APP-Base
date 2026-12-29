import 'dart:ui' show Color;

import 'package:material_ui/material_ui.dart'
    show FontWeight, FontVariation, TextStyle;

import 'typography_tokens.dart'
    show boldTextFontWeight, kSfProFamily, kSfProFallback;
/// iOS 26 官方 11 档文字样式（HIG「Typography → iOS/iPadOS default」表）。
///
/// 与 [ios26TextTheme] 的 15 个 Material 槽位并存：M3 槽位保持旧映射不变，
/// 新代码要严格对齐系统字阶时直接用这 11 档（含 M3 槽位缺的 Callout / Caption 1）。
enum Ios26TextStyle {
  largeTitle,
  title1,
  title2,
  title3,
  headline,
  body,
  callout,
  subhead,
  footnote,
  caption1,
  caption2,
}

/// 单档规格（字号 / 行高（leading）/ 字距（tracking，pt）/ 常规与强调字重）。
///
/// 数据逐项取自 HIG Typography 的 iOS/iPadOS 默认表与 SF Pro Tracking 表：
/// - 字号 / leading：Large Title 34/41、Title 1 28/34、Title 2 22/28、
///   Title 3 20/25、Headline 17/22（Semibold）、Body 17/22、Callout 16/21、
///   Subhead 15/20、Footnote 13/18、Caption 1 12/16、Caption 2 11/13；
/// - tracking：34 +0.40、28 +0.38、22 -0.26、20 -0.45、17 -0.43、16 -0.31、
///   15 -0.23、13 -0.08、12 0.0、11 +0.06；
/// - emphasized 字重：Large Title / Title 1 / Title 2 为 Bold，其余为 Semibold。
class Ios26TypeSpec {
  const Ios26TypeSpec(this.size, this.leading, this.tracking, this.weight,
      this.emphasizedWeight);

  final double size;
  final double leading;
  final double tracking;
  final FontWeight weight;
  final FontWeight emphasizedWeight;
}

const Map<Ios26TextStyle, Ios26TypeSpec> ios26TypeSpecs =
    <Ios26TextStyle, Ios26TypeSpec>{
  Ios26TextStyle.largeTitle: Ios26TypeSpec(
    34,
    41,
    0.40,
    FontWeight.w400,
    FontWeight.w700,
  ),
  Ios26TextStyle.title1: Ios26TypeSpec(
    28,
    34,
    0.38,
    FontWeight.w400,
    FontWeight.w700,
  ),
  Ios26TextStyle.title2: Ios26TypeSpec(
    22,
    28,
    -0.26,
    FontWeight.w400,
    FontWeight.w700,
  ),
  Ios26TextStyle.title3: Ios26TypeSpec(
    20,
    25,
    -0.45,
    FontWeight.w400,
    FontWeight.w600,
  ),
  Ios26TextStyle.headline: Ios26TypeSpec(
    17,
    22,
    -0.43,
    FontWeight.w600,
    FontWeight.w600,
  ),
  Ios26TextStyle.body: Ios26TypeSpec(
    17,
    22,
    -0.43,
    FontWeight.w400,
    FontWeight.w600,
  ),
  Ios26TextStyle.callout: Ios26TypeSpec(
    16,
    21,
    -0.31,
    FontWeight.w400,
    FontWeight.w600,
  ),
  Ios26TextStyle.subhead: Ios26TypeSpec(
    15,
    20,
    -0.23,
    FontWeight.w400,
    FontWeight.w600,
  ),
  Ios26TextStyle.footnote: Ios26TypeSpec(
    13,
    18,
    -0.08,
    FontWeight.w400,
    FontWeight.w600,
  ),
  Ios26TextStyle.caption1: Ios26TypeSpec(
    12,
    16,
    0.0,
    FontWeight.w400,
    FontWeight.w600,
  ),
  Ios26TextStyle.caption2: Ios26TypeSpec(
    11,
    13,
    0.06,
    FontWeight.w400,
    FontWeight.w600,
  ),
};

double _iosOpszOf(double size) {
  if (size >= 34) return 34;
  if (size >= 28) return 28;
  if (size >= 22) return 22;
  if (size >= 20) return 20;
  return 17;
}

/// 取一档 iOS 26 文字样式（SF Pro 字号 / 行高 / 字距 / 光学字号轴全部就位）。
///
/// [emphasized] 使用 HIG 的 emphasized weight；[boldText] 对应系统「粗体文本」，
/// 在所选字重上再加粗一档（字号 / 行高 / 字距不变）；[color] 不传时由上层 tokens 补色。
TextStyle ios26TypeStyle(
  Ios26TextStyle style, {
  bool emphasized = false,
  bool boldText = false,
  Color? color,
}) {
  final spec = ios26TypeSpecs[style]!;
  final weight = boldText
      ? boldTextFontWeight(
          emphasized ? spec.emphasizedWeight : spec.weight,
        )
      : (emphasized ? spec.emphasizedWeight : spec.weight);
  return TextStyle(
    fontSize: spec.size,
    height: spec.leading / spec.size,
    letterSpacing: spec.tracking,
    fontWeight: weight,
    fontFamily: kSfProFamily,
    fontFamilyFallback: kSfProFallback,
    fontVariations: <FontVariation>[
      FontVariation('opsz', _iosOpszOf(spec.size)),
      FontVariation('wght', weight.value.toDouble()),
    ],
    color: color,
  );
}

/// 段落与块间距 token（HIG 排版页只规定行距/字距，段距按 8pt 间距网格取整）。
///
/// 行高已经写在各档 [TextStyle.height] 里；这里补的是「段与段、标题与正文、
/// 列表项之间、代码块内边距」这四类视觉节奏，避免页面随手写 4/6/10/12。
class KitTypography {
  const KitTypography({
    required this.paragraphSpacing,
    required this.headingSpacing,
    required this.listItemSpacing,
    required this.codeBlockPadding,
  });

  /// 标题下一段的间距。
  final double headingSpacing;

  /// 正文段落之间的间距。
  final double paragraphSpacing;

  /// 列表项之间的间距。
  final double listItemSpacing;

  /// 代码块内边距。
  final double codeBlockPadding;

  /// 常规密度（M3 12/8/4/8）。
  static const KitTypography m3 = KitTypography(
    paragraphSpacing: 12,
    headingSpacing: 8,
    listItemSpacing: 4,
    codeBlockPadding: 8,
  );

  /// iOS 26：遵循 8pt 网格（段距 8、标题间距 6、列表项 4、代码块 10）。
  static const KitTypography ios26 = KitTypography(
    paragraphSpacing: 8,
    headingSpacing: 6,
    listItemSpacing: 4,
    codeBlockPadding: 10,
  );

  @override
  bool operator ==(Object other) =>
      other is KitTypography &&
      other.paragraphSpacing == paragraphSpacing &&
      other.headingSpacing == headingSpacing &&
      other.listItemSpacing == listItemSpacing &&
      other.codeBlockPadding == codeBlockPadding;

  @override
  int get hashCode => Object.hash(
        paragraphSpacing,
        headingSpacing,
        listItemSpacing,
        codeBlockPadding,
      );
}
