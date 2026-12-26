import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_shapes.dart';
import '../../theme/kit_theme.dart';
import '../../theme/motion.dart';
import '../../theme/sf_symbol_icons.dart';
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
    this.minimized = false,
  });

  final List<BottomNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;

  /// iOS 26 专属：底栏胶囊右侧「独立分离的玻璃圆钮」（如 Photos / Safari 的搜索钮）。
  /// 其余主题忽略这三个参数。
  final IconData? trailingActionIcon;
  final VoidCallback? onTrailingAction;
  final String? trailingActionTooltip;

  /// iOS 26 专属：HIG 允许底栏随向下滚动进入最小化状态（标签收起、图标并排），
  /// 回到顶部或点按标签时由调用方恢复为 false。
  final bool minimized;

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
        minimized: minimized,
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
        backgroundColor: const Color(0xFFFF3B30),
        textColor: Colors.white,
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
    this.minimized = false,
  });

  final List<BottomNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;
  final IconData? trailingActionIcon;
  final VoidCallback? onTrailingAction;
  final String? trailingActionTooltip;
  final bool minimized;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final safeIndex = selectedIndex < 0 || selectedIndex >= items.length
        ? 0
        : selectedIndex;
    final barHeight = minimized ? 54.0 : 64.0;

    final capsule = LiquidGlass(
      borderRadius: KitShapes.pill,
      blurSigma: 34,
      shadow: true,
      tintOpacity: tokens.isDark ? 0.20 : 0.26,
      child: AnimatedContainer(
        duration: motionDuration(context, const Duration(milliseconds: 280)),
        curve: motionCurve(context, kLiquidGlassSpringCurve),
        height: barHeight,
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
                  // 高度随 minimized 同步动画，避免选中泡比胶囊高出去。
                  height: barHeight - 10,
                  child: const IgnorePointer(child: _TabSelectionBubble()),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: inset),
                  child: Row(
                    children: [
                      for (var i = 0; i < items.length; i++)
                        SizedBox(
                          width: slot,
                          height: barHeight,
                          child: _TabButton(
                            item: items[i],
                            selected: i == safeIndex,
                            minimized: minimized,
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
                  enabled: onTrailingAction != null,
                  semanticLabel: trailingActionTooltip,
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
            ? Colors.white.withValues(alpha: 0.18)
            : Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: Colors.white.withValues(alpha: isDark ? 0.22 : 0.85),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.16 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
            spreadRadius: 0,
          ),
        ],
      ),
    );
  }
}

/// HIG「Tab bars」：Prefer filled symbols。未显式传 `selectedIcon` 时，
/// 尽量从常见线性 Material 图标切到对应的实心 SF Symbol。
IconData _preferredTabSymbol(BottomNavItem item, bool selected) {
  if (selected && item.selectedIcon != null) return item.selectedIcon!;
  if (!selected) return item.icon;
  final map = <IconData, IconData>{
    Icons.chat_bubble_outline: Icons.chat_bubble,
    Icons.chat_outlined: Icons.chat,
    Icons.home_outlined: Icons.home,
    Icons.person_outline: Icons.person,
    Icons.person_2_outlined: Icons.person_2,
    Icons.notifications_none: Icons.notifications,
    Icons.notifications_outlined: Icons.notifications,
    Icons.settings_outlined: Icons.settings,
    Icons.favorite_border: Icons.favorite,
    Icons.star_border: Icons.star,
    Icons.list_alt_outlined: Icons.list_alt,
    Icons.widgets_outlined: Icons.widgets,
    Icons.folder_outlined: Icons.folder,
    Icons.mail_outline: Icons.mail,
    Icons.bookmark_outline: Icons.bookmark,
  };
  final mapped = map[item.icon];
  if (mapped != null && kSfSymbolIcons.containsKey(mapped)) return mapped;
  return item.icon;
}

class _TabButton extends StatefulWidget {
  const _TabButton({
    required this.item,
    required this.selected,
    required this.onTap,
    this.minimized = false,
  });

  final BottomNavItem item;
  final bool selected;
  final VoidCallback onTap;
  final bool minimized;

  @override
  State<_TabButton> createState() => _TabButtonState();
}

class _TabButtonState extends State<_TabButton> {
  bool _pressed = false;

  void _setPressed(bool v) {
    if (_pressed == v) return;
    setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final scheme = tokens.colorScheme;
    final isDark = tokens.isDark;
    final item = widget.item;
    // 深色玻璃底上用更亮的蓝保证对比；浅色下保持系统蓝（≥17pt 以下符号对比 >3:1）。
    final selectedColor = isDark ? const Color(0xFF55A6FF) : scheme.primary;
    final color = widget.selected ? selectedColor : scheme.onSurface;

    Widget content;
    if (item.alwaysFilled) {
      content = Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: tokens.shapes.small,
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
      );
    } else {
      Widget glyph = Icon(
        themedIcon(context, _preferredTabSymbol(item, widget.selected)),
        size: 22,
        color: color,
      );
      if (item.badgeCount != null && item.badgeCount! > 0) {
        glyph = Badge(
          backgroundColor: const Color(0xFFFF3B30),
          textColor: Colors.white,
          label: Text(item.badgeCount! > 99 ? '99+' : '${item.badgeCount}'),
          child: glyph,
        );
      }

      content = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: 28, height: 25, child: Center(child: glyph)),
          AnimatedCrossFade(
            duration: motionDuration(
              context,
              const Duration(milliseconds: 180),
            ),
            crossFadeState: widget.minimized
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tokens.textTheme.labelSmall?.copyWith(
                fontSize: 11,
                height: 1.2,
                fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w500,
                letterSpacing: 0,
                color: widget.selected ? selectedColor : scheme.onSurface,
              ),
            ),
            secondChild: const SizedBox.shrink(),
          ),
        ],
      );
    }

    // HIG：自定义按钮必须有按压状态；标签栏需暴露 button / selected / label 语义。
    return Semantics(
      button: true,
      selected: widget.selected,
      label: item.label,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        child: AnimatedOpacity(
          opacity: _pressed ? 0.55 : 1.0,
          duration: motionDuration(context, const Duration(milliseconds: 120)),
          child: content,
        ),
      ),
    );
  }
}
