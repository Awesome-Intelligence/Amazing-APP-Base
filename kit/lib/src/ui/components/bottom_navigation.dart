import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_shapes.dart';
import '../../theme/kit_theme.dart';
import '../../theme/motion.dart';
import 'liquid_glass.dart';

/// 底部导航项。
///
/// [alwaysFilled] 是「动作按钮」而不是目的地（比如「快速添加」）：图标常驻一块
/// 主色底，视觉上不随选中态变化。
@immutable
class BottomNavItem {
  const BottomNavItem({
    required this.label,
    required this.icon,
    this.selectedIcon,
    this.badgeCount,
    this.alwaysFilled = false,
  });

  final String label;
  final IconData icon;
  final IconData? selectedIcon;
  final int? badgeCount;
  final bool alwaysFilled;
}

/// 底部导航栏。
///
/// 选中项的背景条是 primary @12%，未选中图标/文字走 onSurfaceVariant。
///

class AppBottomNavigation extends StatelessWidget {
  const AppBottomNavigation({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onItemSelected,
    this.trailingActionIcon,
    this.onTrailingAction,
    this.trailingActionTooltip,
  });

  final List<BottomNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;

  /// iOS 26 专属：底栏胶囊右侧「独立分离的玻璃圆钮」（如 Photos / Safari 的搜索钮）。
  /// 其余主题忽略这三个参数。
  final IconData? trailingActionIcon;
  final VoidCallback? onTrailingAction;
  final String? trailingActionTooltip;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final reduced = motionDisabled(context);
    // 框架自己也断言了这条，但报错信息只有一行 "destinations.length >= 2"，
    // 看不出是谁传错了。在这里先拦一道，把原因说清楚。
    assert(items.length >= 2, '底部导航至少要 2 个目的地；只有一个的话它不是导航，是个按钮');

    if (tokens.themeStyle == ThemeStyle.ios26) {
      return _Ios26FloatingTabBar(
        items: items,
        selectedIndex: selectedIndex,
        onItemSelected: onItemSelected,
        trailingActionIcon: trailingActionIcon,
        onTrailingAction: onTrailingAction,
        trailingActionTooltip: trailingActionTooltip,
      );
    }

    final bar = NavigationBarTheme(
      data: NavigationBarThemeData(
        backgroundColor: tokens.colorScheme.surface,
        indicatorColor: tokens.colorScheme.primary.withValues(alpha: 0.12),
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return tokens.textTheme.labelMedium?.copyWith(
            color: selected
                ? tokens.colorScheme.primary
                : tokens.colorScheme.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 24,
            color: selected
                ? tokens.colorScheme.primary
                : tokens.colorScheme.onSurfaceVariant,
          );
        }),
      ),
      child: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: onItemSelected,
        height: 80,
        destinations: [
          for (final item in items)
            NavigationDestination(
              icon: _icon(context, item, false, reduced),
              selectedIcon: _icon(context, item, true, reduced),
              // alwaysFilled 的项不要文字，但也不能传 null —— 那会让整列
              // 垂直居中、图标和别的项不在一条线上。给个空串占住行高。
              label: item.alwaysFilled ? '' : item.label,
              tooltip: item.alwaysFilled ? item.label : null,
            ),
        ],
      ),
    );

    return bar;
  }

  Widget _icon(
    BuildContext context,
    BottomNavItem item,
    bool selected,
    bool reduced,
  ) {
    final tokens = KitTheme.of(context);

    if (item.alwaysFilled) {
      // 常驻底色：主色圆角长条 + onPrimary 图标。
      return Container(
        width: 48,
        height: 32,
        decoration: BoxDecoration(
          color: tokens.colorScheme.primary,
          borderRadius: tokens.shapes.medium,
        ),
        child: Icon(
          themedIcon(context, item.icon),
          size: 24,
          color: tokens.colorScheme.onPrimary,
        ),
      );
    }

    final glyph = Icon(
      themedIcon(
        context,
        selected && item.selectedIcon != null ? item.selectedIcon! : item.icon,
      ),
      size: 24,
    );

    Widget content = glyph;
    if (item.badgeCount != null && item.badgeCount! > 0) {
      content = Badge(
        label: Text(item.badgeCount! > 99 ? '99+' : '${item.badgeCount}'),
        child: content,
      );
    }

    if (reduced) return content;
    // 选中态换图标时淡入淡出 —— 直接换会「啪」一下。
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 150),
      child: KeyedSubtree(
        key: ValueKey(selected ? 'sel' : 'unsel'),
        child: content,
      ),
    );
  }
}

/// iOS 26 悬浮液态玻璃标签栏：胶囊玻璃岛脱离屏幕左右边缘，内容可从下方滚过；
/// 选中泡是通透的白玻璃泡（不是蓝色色块），未选中图标/文字为近黑单色，选中才染蓝；
/// 可选右侧独立玻璃圆钮（苹果 HIG `search as tab: button appearance` 的标准形态）。
class _Ios26FloatingTabBar extends StatelessWidget {
  const _Ios26FloatingTabBar({
    required this.items,
    required this.selectedIndex,
    required this.onItemSelected,
    this.trailingActionIcon,
    this.onTrailingAction,
    this.trailingActionTooltip,
  });

  final List<BottomNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;
  final IconData? trailingActionIcon;
  final VoidCallback? onTrailingAction;
  final String? trailingActionTooltip;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final safeIndex = selectedIndex < 0 || selectedIndex >= items.length
        ? 0
        : selectedIndex;

    final capsule = LiquidGlass(
      borderRadius: KitShapes.pill,
      blurSigma: 34,
      shadow: true,
      tintOpacity: tokens.isDark ? 0.20 : 0.26,
      child: SizedBox(
        height: 64,
        child: LayoutBuilder(
          builder: (context, constraints) {
            const inset = 5.0;
            final innerW = constraints.maxWidth - inset * 2;
            final slot = innerW / items.length;
            final bubbleWidth = slot - (items[safeIndex].alwaysFilled ? 0 : 6);
            final bubbleLeft =
                inset + safeIndex * slot + (slot - bubbleWidth) / 2;

            return Stack(
              alignment: Alignment.topLeft,
              children: [
                AnimatedPositioned(
                  duration: motionDuration(
                    context,
                    const Duration(milliseconds: 420),
                  ),
                  curve: motionCurve(context, kLiquidGlassSpringCurve),
                  left: bubbleLeft.clamp(inset, innerW - bubbleWidth + inset),
                  top: 5,
                  width: bubbleWidth,
                  height: 54,
                  child: const IgnorePointer(child: _TabSelectionBubble()),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: inset),
                  child: Row(
                    children: [
                      for (var i = 0; i < items.length; i++)
                        SizedBox(
                          width: slot,
                          height: 64,
                          child: _TabButton(
                            item: items[i],
                            selected: i == safeIndex,
                            onTap: () => onItemSelected(i),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );

    // 底栏胶囊紧贴安全区上缘再抬 8pt（iPhone 上底距屏幕 42pt、顶距屏幕底 106pt），
    // 页面底部悬浮输入条据此精确避让。
    final bottomGap = MediaQuery.paddingOf(context).bottom > 0 ? 8.0 : 12.0;
    return Padding(
      padding: EdgeInsets.only(left: 18, right: 18, bottom: bottomGap),
      child: Padding(
        padding: EdgeInsets.zero,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: capsule),
            if (trailingActionIcon != null) ...[
              const SizedBox(width: 12),
              Tooltip(
                message: trailingActionTooltip ?? '',
                child: LiquidGlass(
                  borderRadius: KitShapes.pill,
                  blurSigma: 34,
                  shadow: true,
                  tintOpacity: tokens.isDark ? 0.20 : 0.26,
                  onTap: onTrailingAction,
                  child: SizedBox(
                    width: 64,
                    height: 64,
                    child: Icon(
                      themedIcon(context, trailingActionIcon!),
                      size: 23,
                      color: tokens.colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 选中项底下的玻璃水珠：白底微磨砂 + 柔投影 + 白色镜面内边。
class _TabSelectionBubble extends StatelessWidget {
  const _TabSelectionBubble();

  @override
  Widget build(BuildContext context) {
    final isDark = KitTheme.of(context).isDark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.16)
            : Colors.white.withValues(alpha: 0.68),
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.16 : 0.06),
            blurRadius: 10,
            offset: const Offset(0, 2),
            spreadRadius: 0,
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final BottomNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final scheme = tokens.colorScheme;
    final isDark = tokens.isDark;
    // 深色玻璃底上 #0A84FF 原色偏暗难读，用苹果深色无障碍高亮蓝 #409CFF。
    final selectedColor = isDark ? const Color(0xFF55A6FF) : scheme.primary;
    final color = selected ? selectedColor : scheme.onSurface;

    if (item.alwaysFilled) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: tokens.shapes.medium,
            ),
            child: SizedBox(
              width: 48,
              height: 32,
              child: Icon(
                themedIcon(context, item.icon),
                size: 22,
                color: scheme.onPrimary,
              ),
            ),
          ),
        ),
      );
    }

    Widget glyph = Icon(
      themedIcon(
        context,
        selected && item.selectedIcon != null ? item.selectedIcon! : item.icon,
      ),
      size: 22,
      color: color,
    );
    if (item.badgeCount != null && item.badgeCount! > 0) {
      glyph = Badge(
        label: Text(item.badgeCount! > 99 ? '99+' : '${item.badgeCount}'),
        child: glyph,
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // 固定图标盒高度，保证图标墨迹与文字之间稳定留出约 5pt 空气。
          SizedBox(width: 28, height: 25, child: Center(child: glyph)),
          const SizedBox(height: 1),
          Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tokens.textTheme.labelSmall?.copyWith(
              fontSize: 11,
              height: 1.15,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              letterSpacing: 0,
              color: selected
                  ? selectedColor
                  : scheme.onSurface.withValues(alpha: isDark ? 0.86 : 0.85),
            ),
          ),
        ],
      ),
    );
  }
}
