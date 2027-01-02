import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import '../../theme/motion.dart';
import '../../theme/sf_symbol_icons.dart';
import 'liquid_glass.dart';

/// 底部导航项。
///
/// [alwaysFilled] 是「动作按钮」而不是目的地（比如「快速添加」）：图标常驻一块
/// 主色底，视觉上不随选中态变化。
///
/// 注意：HIG「Tab bars」规定标签栏只用于导航、不用于动作。iOS 26 主题下会忽略
/// [alwaysFilled] 并渲染成普通导航目的地；动作请放到
/// `AppBottomNavigation.trailingActionIcon`（独立分离的玻璃圆钮）或工具栏。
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

  /// 当前选中的项；`-1`（或越界）表示**不高亮任何一项** —— 例如当前页是
  /// 侧栏专属目的地（`KitNavDestination.showInBottomNavigation == false`），
  /// 底栏仍保持可见，但不该假装选中某个 tab。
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

    final noneSelected = selectedIndex < 0 || selectedIndex >= items.length;
    final bar = NavigationBarTheme(
      data: NavigationBarThemeData(
        backgroundColor: tokens.colorScheme.surface,
        // 无选中项时不画选中指示条（M3 NavigationBar 的 selectedIndex 只接受
        // 合法下标，所以传 0 占位，再用主题覆盖掉选中视觉）。
        indicatorColor: noneSelected
            ? Colors.transparent
            : tokens.colorScheme.primary.withValues(alpha: 0.12),
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected =
              !noneSelected && states.contains(WidgetState.selected);
          return tokens.textTheme.labelMedium?.copyWith(
            color: selected
                ? tokens.colorScheme.primary
                : tokens.colorScheme.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected =
              !noneSelected && states.contains(WidgetState.selected);
          return IconThemeData(
            size: 24,
            color: selected
                ? tokens.colorScheme.primary
                : tokens.colorScheme.onSurfaceVariant,
          );
        }),
      ),
      child: NavigationBar(
        selectedIndex: noneSelected ? 0 : selectedIndex,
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
        backgroundColor: tokens.ios26Chrome.badgeBackground,
        textColor: tokens.ios26Chrome.badgeForeground,
        label: Text(item.badgeCount! > 99 ? '99+' : '${item.badgeCount}'),
        child: content,
      );
    }

    // HIG Reduced Motion：减动效下 iOS 26 承载信息的状态变化改为无位移 dissolve，
    // 而不是硬切；其它主题 / 禁动画风格仍直接换。
    final dissolve = ios26ReducedDissolveDuration(context);
    final duration = dissolve > Duration.zero
        ? dissolve
        : motionDuration(
            context,
            const Duration(milliseconds: 150),
          );
    if (reduced && duration == Duration.zero) return content;
    // 选中态换图标时淡入淡出 —— 直接换会「啪」一下。
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: motionCurve(context, Curves.easeOutCubic),
      switchOutCurve: motionCurve(context, Curves.easeInCubic),
      child: KeyedSubtree(
        key: ValueKey(selected ? 'sel' : 'unsel'),
        child: content,
      ),
    );
  }
}

/// iOS 26 悬浮胶囊底栏的视觉常量（HIG Tab bars 只规定「悬浮在内容之上、
/// 液态玻璃底、内容可透过」的形态，没有发布 pt 数值；下列数值来自官方 HIG
/// 定性规则 + iOS 27 系统 App（照片）实机截图量测，单位 pt）：
/// - 左右边距 20：系统胶囊/搜索圆钮离屏幕左右边缘各约 20pt；
/// - 胶囊高度 ≥ 64、搜索圆钮同高：系统实测约 61pt，留 64 保证 Dynamic Type；
/// - 底距：Home Indicator 安全区之上再抬 8（无安全区 12），不与指示条重叠；
/// - 圆角：胶囊形（半径 = 高度一半）。
const double _kIos26TabBarSideMargin = 20;
const double _kIos26TabBarGapAboveSafeArea = 8;
const double _kIos26TabBarGapNoSafeArea = 12;
const double _kIos26TabBarMinHeight = 64;

/// iOS 26 悬浮胶囊底栏离屏幕底边的间距（含 Home Indicator 安全区）。
double _ios26TabBarBottomGap(BuildContext context) {
  final viewBottom = MediaQuery.paddingOf(context).bottom;
  return viewBottom > 0
      ? viewBottom + _kIos26TabBarGapAboveSafeArea
      : _kIos26TabBarGapNoSafeArea;
}

/// iOS 26 悬浮胶囊底栏占用的总高度（胶囊本体 + 悬浮间距 + 底部安全区）。
///
/// 推挤式侧栏外壳（`KitAdaptiveShell`）和页面用它给可滚动内容留底部余量：
/// 页面里读 `MediaQuery.paddingOf(context).bottom` 拿到的就是这个值。
double ios26FloatingTabBarExtent(
  BuildContext context, {
  bool minimized = false,
}) {
  return _ios26TabBarHeight(context, minimized: minimized) +
      _ios26TabBarBottomGap(context);
}

/// Dynamic Type：标签与 SF Symbol 放大时胶囊跟着长高，不裁切标签、不重叠。
double _ios26TabBarHeight(BuildContext context, {required bool minimized}) {
  final scaler = MediaQuery.textScalerOf(context);
  final scaledIcon = scaler.scale(22);
  final scaledLabel = scaler.scale(11) * 1.2;
  final contentHeight = minimized
      ? scaledIcon + 12
      : scaledIcon + scaledLabel + 10;
  return math.max(minimized ? 54.0 : _kIos26TabBarMinHeight, contentHeight);
}

/// iOS 26 悬浮液态玻璃标签栏：胶囊玻璃岛脱离屏幕左右边缘，内容可从下方滚过；
/// 选中泡是通透的白玻璃泡（不是蓝色色块），选中项用墨色 + 实心符号 + 加重字重，
/// 未选中项弱化为次级标签灰（HIG：符号与文字默认单色，色彩留给屏幕主操作）；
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
    // 越界 / -1 = 不高亮任何一项（如当前页是侧栏专属目的地）：不画选中泡，
    // 所有 tab 都按未选中渲染。
    final hasSelection = selectedIndex >= 0 && selectedIndex < items.length;
    final safeIndex = hasSelection ? selectedIndex : -1;
    final barHeight = _ios26TabBarHeight(context, minimized: minimized);

    final capsule = LiquidGlass(
      borderRadius: themedPill(context),
      blurSigma: 34,
      shadow: true,
      tintOpacity: tokens.isDark ? 0.20 : 0.26,
      child: AnimatedContainer(
        duration: ios26MotionDuration(
          context,
          Ios26Motion.standard,
          fallback: const Duration(milliseconds: 280),
        ),
        curve: motionCurve(context, kLiquidGlassSpringCurve),
        height: barHeight,
        child: LayoutBuilder(
          builder: (context, constraints) {
            const inset = 5.0;
            final innerW = constraints.maxWidth - inset * 2;
            final slot = innerW / items.length;
            final bubbleWidth = slot - 6;
            final bubbleLeft = hasSelection
                ? inset + safeIndex * slot + (slot - bubbleWidth) / 2
                : inset;

            return Stack(
              alignment: Alignment.topLeft,
              children: [
                // Apple HIG「Meet Liquid Glass」：状态切换时控件在单一悬浮平面上
                // 动态形变（morph），走 spring(duration: 0.42, bounce: 0.2) 且可中断。
                if (hasSelection)
                  AnimatedPositioned(
                    duration: ios26MotionDuration(
                      context,
                      Ios26Motion.morph,
                      fallback: const Duration(milliseconds: 420),
                    ),
                    curve: ios26Spring(
                      context,
                      kLiquidGlassSpringCurve,
                      spring: Ios26Motion.morphCurve,
                    ),
                    left: bubbleLeft.clamp(inset, innerW - bubbleWidth + inset),
                    top: 5,
                    width: bubbleWidth,
                    // 高度随 minimized 同步动画，避免选中泡比胶囊高出去。
                    height: barHeight - 10,
                    child: const IgnorePointer(
                      child: _TabSelectionBubble(
                        key: ValueKey('kit_bottom_nav_indicator'),
                      ),
                    ),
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

    // 底栏胶囊位于 Home Indicator 安全区之上再抬 8pt（iPhone 34pt 安全区时底距
    // 屏幕 42pt，普通屏底距 12pt），不把安全区算进胶囊内部高度、也不与指示条重叠。
    return Padding(
      padding: EdgeInsets.only(
        left: _kIos26TabBarSideMargin,
        right: _kIos26TabBarSideMargin,
        bottom: _ios26TabBarBottomGap(context),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: capsule),
          if (trailingActionIcon != null) ...[
            const SizedBox(width: 12),
            Tooltip(
              message: trailingActionTooltip ?? '',
              child: LiquidGlass(
                borderRadius: themedPill(context),
                blurSigma: 34,
                shadow: true,
                tintOpacity: tokens.isDark ? 0.20 : 0.26,
                onTap: onTrailingAction,
                enabled: onTrailingAction != null,
                semanticLabel: trailingActionTooltip,
                child: AnimatedContainer(
                  duration: ios26MotionDuration(
                    context,
                    Ios26Motion.standard,
                    fallback: const Duration(milliseconds: 280),
                  ),
                  curve: motionCurve(context, kLiquidGlassSpringCurve),
                  width: barHeight,
                  height: barHeight,
                  child: Center(
                    child: Icon(
                      themedIcon(context, trailingActionIcon!),
                      size: 23,
                      color: tokens.colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 选中项底下的玻璃水珠：白底微磨砂 + 柔投影 + 白色镜面内边。
class _TabSelectionBubble extends StatelessWidget {
  const _TabSelectionBubble({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = KitTheme.of(context).isDark;
    final hc = ios26HighContrastOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: hc ? 0.32 : 0.18)
            : Colors.white.withValues(alpha: hc ? 0.92 : 0.72),
        borderRadius: BorderRadius.circular(999),
        // 增强对比度下浅色玻璃底补清晰深色描边（HIG Accessibility：控件边界 ≥3:1）。
        border: Border.all(
          color: !isDark && hc
              ? Colors.black.withValues(alpha: 0.5)
              : Colors.white.withValues(alpha: isDark ? 0.22 : 0.85),
          width: hc ? 1 : 0.8,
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
    final item = widget.item;
    // 单色铬层：选中态用墨色 + 玻璃选中泡 + 实心符号 + 加重字重区分，
    // 未选中项弱化为次级标签灰（仍满足 4.5:1 对比度）；
    // 颜色留给屏幕主操作（HIG：符号/文字默认单色）。
    final selectedColor = scheme.onSurface;
    final color = widget.selected ? selectedColor : scheme.onSurfaceVariant;

    final transitionDuration = ios26MotionDuration(
      context,
      Ios26Motion.quick,
      fallback: const Duration(milliseconds: 180),
    );
    final transitionCurve = motionCurve(context, Curves.easeOutCubic);

    // HIG「Tab bars」：标签栏只用于导航，不承载动作按钮。非 iOS 主题里
    // alwaysFilled 的旧调用在这里一律降级为普通导航目的地（图标 + 文字 + 选中泡）。
    Widget glyph = Icon(
      themedIcon(context, _preferredTabSymbol(item, widget.selected)),
      size: 22,
      color: color,
    );
    // 选中态换符号（线性 ↔ 实心）时淡入淡出，配合选中泡位移形成连续 morph。
    glyph = AnimatedSwitcher(
      duration: transitionDuration,
      switchInCurve: transitionCurve,
      switchOutCurve: motionCurve(context, Curves.easeInCubic),
      transitionBuilder: (child, animation) =>
          FadeTransition(opacity: animation, child: child),
      child: KeyedSubtree(
        key: ValueKey('kit_tab_${item.label}_${widget.selected ? 'on' : 'off'}'),
        child: glyph,
      ),
    );
    if (item.badgeCount != null && item.badgeCount! > 0) {
      glyph = Badge(
        backgroundColor: tokens.ios26Chrome.badgeBackground,
        textColor: tokens.ios26Chrome.badgeForeground,
        label: Text(item.badgeCount! > 99 ? '99+' : '${item.badgeCount}'),
        child: glyph,
      );
    }

    final labelStyle =
        (tokens.textTheme.labelSmall ??
                const TextStyle(fontSize: 11, height: 1.2))
            .copyWith(
              fontSize: 11,
              height: 1.2,
              fontWeight: accessibleFontWeight(
                context,
                widget.selected ? FontWeight.w600 : FontWeight.w500,
              ),
              letterSpacing: 0,
              color: color,
            );

    final content = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: math.max(28, MediaQuery.textScalerOf(context).scale(22)),
          height: math.max(25, MediaQuery.textScalerOf(context).scale(22)),
          child: Center(child: glyph),
        ),
        AnimatedCrossFade(
          duration: transitionDuration,
          crossFadeState: widget.minimized
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          firstChild: AnimatedDefaultTextStyle(
            duration: transitionDuration,
            curve: transitionCurve,
            style: labelStyle,
            child: Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          secondChild: const SizedBox.shrink(),
        ),
      ],
    );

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
          // iOS 26 按压保持图标/文字可读（不淡到 55%），反馈交给选中泡与玻璃材质。
          opacity: _pressed
              ? (KitTheme.of(context).themeStyle == ThemeStyle.ios26
                  ? 0.78
                  : 0.55)
              : 1.0,
          duration: ios26MotionDuration(
            context,
            Ios26Motion.press,
            fallback: const Duration(milliseconds: 120),
          ),
          child: content,
        ),
      ),
    );
  }
}
