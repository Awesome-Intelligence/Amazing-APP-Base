import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../settings/theme_enums.dart';
import '../../theme/kit_theme.dart';
import '../../theme/motion.dart';

/// 分页圆点指示器。
///
/// 默认 [axis] 为竖排，用于全屏纵向翻页的详情页（当前页拉长的胶囊）。
/// [axis] 为 `Axis.horizontal` 时用于标准横向翻页页面控制：等距圆点底部居中，
/// 当前页为实心高对比胶囊/圆点，符合 HIG「Page controls」。
///
/// 整组带一条语义标签（「第 2 页，共 5 页」），读屏用户能获知位置；
/// 单页时整体不渲染。
class PageIndicator extends StatelessWidget {
  const PageIndicator({
    super.key,
    required this.pageCount,
    required this.currentPage,
    this.axis = Axis.vertical,
  });

  final int pageCount;

  /// 从 0 开始。
  final int currentPage;

  /// 排列方向：默认竖排（兼容详情页右侧指示器）；横向翻页场景传 `Axis.horizontal`。
  final Axis axis;

  @override
  Widget build(BuildContext context) {
    if (pageCount <= 1) return const SizedBox.shrink();
    final tokens = KitTheme.of(context);
    final s = KitStringsScope.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final horizontal = axis == Axis.horizontal;
    // HIG Page controls：指示点始终等距且等大，实心点表示当前页；
    // 不自定义染色（系统自动着色）。iOS 26 横向页面控制用单色前景：
    // 当前页 = label（solid），其余 = secondaryLabel，两者对比度均 ≥4.5:1。
    final inactiveColor = ios26
        ? (horizontal
              ? tokens.colorScheme.onSurfaceVariant
              : tokens.colorScheme.onSurfaceVariant.withValues(
                  alpha: tokens.isDark ? 0.50 : 0.45,
                ))
        : tokens.colorScheme.outlineVariant;
    final activeColor = ios26 && horizontal
        ? tokens.colorScheme.onSurface
        : tokens.colorScheme.primary;
    return Semantics(
      label: s.pageIndicator(currentPage + 1, pageCount),
      excludeSemantics: true,
      child: Padding(
        padding: themedInsets(
          context,
          horizontal
              ? const EdgeInsets.symmetric(horizontal: 8, vertical: 6)
              : const EdgeInsets.symmetric(horizontal: 8),
        ),
        child: Flex(
          direction: axis,
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < pageCount; i++) ...[
              if (i > 0)
                SizedBox(
                  height: horizontal ? 0 : themedSpace(context, 6),
                  width: horizontal ? themedSpace(context, 6) : 0,
                ),
              AnimatedContainer(
                duration: ios26MotionDuration(
                  context,
                  Ios26Motion.quick,
                  fallback: const Duration(milliseconds: 200),
                ),
                curve: motionCurve(context, Curves.easeOut),
                constraints: BoxConstraints.tightFor(
                  width: 6,
                  height: horizontal ? 6 : (i == currentPage ? 16 : 6),
                ),
                decoration: BoxDecoration(
                  color: i == currentPage ? activeColor : inactiveColor,
                  borderRadius: themedCorner(context, 3),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
