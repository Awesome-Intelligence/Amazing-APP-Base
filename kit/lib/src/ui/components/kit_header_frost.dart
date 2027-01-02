import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../theme/kit_theme.dart';

/// 统一页头度量（iOS 26 玻璃态）。
///
/// 数值出处见 docs/HEADER.md（`skills/apple-design-skill` + 官方 HIG 原文）：
/// - 栏高 56pt：底座既有 iOS 26 导航栏高度（本轮统一沿用，不凭记忆另定）；
/// - 大标题 34pt Regular（HIG Typography → iOS Dynamic Type：Large Title 34/41）；
/// - 内联标题 17pt Semibold（HIG Typography：Headline 17/22 Semibold）；
/// - 触控热区 44×44pt（HIG Buttons / Accessibility：默认控件 44×44pt）；
/// - 分隔线 0.5pt（iOS 分组列表发丝线同一口径，见 AppNotificationList）。
const double kKitHeaderBarHeight = 56;
const double kKitHeaderBarHeightMaterial = 64;

/// 大标题区域高度（34pt 文本 41pt 行高 + 上下呼吸 15pt）。
const double kKitHeaderLargeTitleExtent = 56;

/// 进入「已滚动」的偏移阈值（pt）。
const double kKitHeaderScrollThreshold = 12;

/// 回顶后退出「已滚动」的偏移阈值（滞回，避免边缘抖动跳变）。
const double kKitHeaderScrollResetThreshold = 4;

/// 滚动后导航栏磨砂材质的参数（HIG Materials → regular 变体：
/// 模糊并调节下层亮度，保证标题/图标可读，同时保留下层内容隐约可见）。
const double kKitHeaderFrostBlurSigma = 20;

/// 磨砂底雾不透明度：浅色 0.70 / 深色 0.74（半透明，内容仍可隐约透出）。
const double kKitHeaderFrostAlphaLight = 0.70;
const double kKitHeaderFrostAlphaDark = 0.74;

/// 磨砂底缘分隔线厚度（pt）。
const double kKitHeaderDividerThickness = 0.5;

/// 页头滚动状态作用域 —— 由 [KitHeaderScaffold] 提供，[KitHeader] 读取后统一切换
/// 「顶部透明 → 滚动后磨砂 + 分隔线 + 内联标题」的规则（全站同一套）。
class KitHeaderScrollScope extends InheritedWidget {
  const KitHeaderScrollScope({
    super.key,
    required this.scrolled,
    required super.child,
  });

  /// 是否已滚离顶部（顶部 = 透明；滚动后 = 磨砂 + 分隔线）。
  final bool scrolled;

  static KitHeaderScrollScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<KitHeaderScrollScope>();

  @override
  bool updateShouldNotify(KitHeaderScrollScope oldWidget) =>
      oldWidget.scrolled != scrolled;
}

/// 页头 iOS 26 滚动后磨砂玻璃材质层（仅覆盖状态栏 + 56pt 栏高）。
///
/// - `regular` 材质（HIG Materials）：背景模糊 20pt + 轻微饱和重映射 + 半透明底雾
///   （浅 0.70 / 深 0.74），滚动到栏下的内容能隐约透出而非被实色遮住；
/// - 底缘 0.5pt 分隔线（HIG Toolbars / Scroll views：用边缘效果 + 分隔把工具栏区域
///   与内容层分开，不做重底色）；
/// - 开启「降低透明度 / 增强对比度」或主题关掉 `glassEffects` 时退回不透明底 +
///   清晰分隔线（HIG Materials：无障碍回退），且不挂 `BackdropFilter`。
class KitHeaderFrost extends StatelessWidget {
  const KitHeaderFrost({
    super.key,
    required this.height,
    this.dividerKey,
    this.blurSigma = kKitHeaderFrostBlurSigma,
  });

  /// 覆盖高度（状态栏安全区 + 栏高）。
  final double height;
  final Key? dividerKey;
  final double blurSigma;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final reduceTrans =
        reduceTransparencyOf(context) ||
        !KitTheme.optionsOf(context).glassEffects;
    final bg = tokens.extras.background;
    final fog = bg.withValues(
      alpha: tokens.isDark
          ? kKitHeaderFrostAlphaDark
          : kKitHeaderFrostAlphaLight,
    );
    final dividerColor = reduceTrans
        ? tokens.colorScheme.outline
        : tokens.colorScheme.outlineVariant;

    final divider = Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        key: dividerKey,
        height: kKitHeaderDividerThickness,
        color: dividerColor,
      ),
    );

    return SizedBox(
      height: height,
      width: double.infinity,
      // 必须裁到栏高：BackdropFilter 不裁会把整页下层内容一起模糊（截图发现）。
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (reduceTrans)
              ColoredBox(color: bg)
            else
              BackdropFilter(
                filter: ImageFilter.compose(
                  outer: ColorFilter.saturation(tokens.isDark ? 1.8 : 2.2),
                  inner: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
                ),
                // 半透明底雾：模糊后的下层内容仍可透出（约 26–30%）。
                child: ColoredBox(color: fog),
              ),
            divider,
          ],
        ),
      ),
    );
  }
}
