import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../theme/kit_theme.dart';

/// iOS 26 滚动边缘效果（Scroll Edge Effect，`soft` / `hard` 两种观感）。
///
/// HIG「Layout / Toolbars」明确规定：不要在导航栏/工具栏下方铺一条实色或半透明的
/// 自定义背景条，而应使用 scroll edge effect —— 只在**靠近栏边缘的固定高度内**做
/// 渐进模糊/渐隐，让列表内容延伸到玻璃栏下方透出折射，同时在经过栏区域时保持可读。
///
/// 使用方式：把本组件放在 `Stack` 顶层（页头栏下缘或底部工具栏上缘），配合列表的
/// `padding.top`（静态初始位置不与玻璃重叠，滚动后内容从玻璃下方穿过）。
class ScrollEdgeEffect extends StatelessWidget {
  const ScrollEdgeEffect({
    super.key,
    this.height = 28,
    this.edge = AxisDirection.up,
    this.visible = true,
    this.hard = false,
  });

  /// 边缘效果带的高度（只覆盖栏边缘向下/向上的一小段，不做整条毛玻璃）。
  final double height;

  /// 效果朝哪个方向延伸：`AxisDirection.up` 表示从页头下缘向下渐隐，
  /// `AxisDirection.down` 表示从底部工具栏上缘向上渐隐。
  final AxisDirection edge;

  /// 是否显示（通常在列表已滚离顶部、内容进入栏区域时才显现）。
  final bool visible;

  /// `true` 为 hard（边界更清晰、底雾更浓），`false` 为 soft（柔和渐隐）。
  final bool hard;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final reduceTrans =
        reduceTransparencyOf(context) ||
        !KitTheme.optionsOf(context).glassEffects;
    if (!visible) return const SizedBox.shrink();

    final bg = tokens.extras.background;
    final begin = Alignment(0, edge == AxisDirection.up ? -1 : 1);
    final end = Alignment(0, edge == AxisDirection.up ? 1 : -1);
    // 降低透明度：不模糊，边缘带用不透明底色（栏缘处 alpha 1.0）再渐隐，
    // 保证滚到栏下的内容不会从透明缺口中透出。
    final fogColors = reduceTrans
        ? [
            bg,
            bg.withValues(alpha: hard ? 1.0 : 0.9),
            bg.withValues(alpha: 0),
          ]
        : [
            // iOS 27：内容滚到悬浮栏下方时加强边缘漫射与对比，保持文字清晰可读。
            bg.withValues(alpha: tokens.isDark ? 0.88 : 0.84),
            bg.withValues(alpha: hard ? 0.68 : 0.42),
            bg.withValues(alpha: 0),
          ];

    return IgnorePointer(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: reduceTrans
            ? DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: begin,
                    end: end,
                    colors: fogColors,
                  ),
                ),
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  // 渐进模糊：用 ShaderMask 给 BackdropFilter 套上羽化遮罩，
                  // 只有靠近栏边缘处模糊最强，向下迅速淡出，避免整条毛玻璃长条。
                  ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (rect) =>
                        LinearGradient(
                          begin: begin,
                          end: end,
                          colors: const [
                            Colors.white,
                            Colors.white70,
                            Colors.transparent,
                          ],
                          stops: hard ? const [0, 0.55, 1] : const [0, 0.22, 1],
                        ).createShader(
                          Rect.fromLTWH(
                            0,
                            0,
                            rect.width == 0 ? 1 : rect.width,
                            rect.height,
                          ),
                        ),
                    child: BackdropFilter(
                      filter: ImageFilter.compose(
                        outer: ColorFilter.saturation(
                          tokens.isDark ? 1.8 : 2.2,
                        ),
                        inner: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: begin,
                        end: end,
                        colors: fogColors,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
