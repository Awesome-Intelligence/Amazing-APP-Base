import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart' show ThemeStyle;
import '../../theme/kit_theme.dart';
import 'liquid_glass.dart';

/// 表面层级（iOS 26 分组层级语义）：整页分组底 → 分组卡 → 组内嵌套。
///
/// 对齐 HIG「Color → iOS/iPadOS」动态背景语义：整页用
/// `systemGroupedBackground`、分组卡用 `secondarySystemGroupedBackground`、
/// 组内再分组用 `tertiarySystemGroupedBackground`。下游只选层级，不自己调灰底。
enum SurfaceLayer { page, card, nested }

/// 表面面板 —— 按 [SurfaceLayer] 取当前主题的表面 token。
///
/// - [SurfaceLayer.page]：整页分组底（`tokens.ios26Surfaces.pageBackground`；
///   其它主题 `tokens.extras.background`）。页面外壳已铺底时一般不用再包一层。
/// - [SurfaceLayer.card]：分组卡（`cardBackground`，圆角走主题 medium 桶 = iOS 26 26pt）。
/// - [SurfaceLayer.nested]：组内再分组（`nestedBackground`，圆角 small = 10pt）。
///
/// 嵌套默认用分隔线 + [QuoteIndent] 缩进/引用线，不要一层套一层卡；
/// 确实需要更浅底色时用 [SurfaceLayer.nested] 并保持内缩。
class SurfacePanel extends StatelessWidget {
  const SurfacePanel({
    super.key,
    this.layer = SurfaceLayer.card,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.border,
  });

  final SurfaceLayer layer;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final BorderSide? border;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final color = switch (layer) {
      SurfaceLayer.page => ios26
          ? tokens.ios26Surfaces.pageBackground
          : tokens.extras.background,
      SurfaceLayer.card => ios26
          ? tokens.ios26Surfaces.cardBackground
          : tokens.colorScheme.surface,
      SurfaceLayer.nested => ios26
          ? tokens.ios26Surfaces.nestedBackground
          : tokens.colorScheme.surfaceContainerHigh,
    };
    final radius = layer == SurfaceLayer.nested
        ? tokens.shapes.small
        : layer == SurfaceLayer.card
        ? tokens.shapes.medium
        : BorderRadius.zero;
    final shape = RoundedRectangleBorder(
      borderRadius: radius,
      side: border ?? BorderSide.none,
    );
    final content = Padding(
      padding: themedInsets(context, padding),
      child: child,
    );
    return Material(
      color: color,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? content
          : InkWell(
              onTap: onTap,
              borderRadius: radius,
              highlightColor: ios26 ? ios26PressHighlightColor(context) : null,
              splashColor: ios26 ? Colors.transparent : null,
              child: content,
            ),
    );
  }
}

/// 发丝分隔线 —— iOS 26 用 1 物理像素（`1 / devicePixelRatio`），
/// 其它主题沿用 0.5 逻辑像素；颜色取 `tokens.ios26Surfaces.separator`。
class HairlineSeparator extends StatelessWidget {
  const HairlineSeparator({
    super.key,
    this.inset = 0,
    this.color,
    this.endInset = 0,
  });

  /// 起始缩进（分组列表通常 16，与行内文字左对齐）。
  final double inset;

  /// 尾部缩进。
  final double endInset;

  /// 覆盖颜色；默认取表面层级 token 的 `separator`。
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final dpr = MediaQuery.maybeOf(context)?.devicePixelRatio ?? 3;
    final thickness = ios26 ? 1 / dpr : 0.5;
    final lineColor =
        color ??
        (ios26
            ? tokens.ios26Surfaces.separator
            : tokens.colorScheme.outlineVariant);
    return Padding(
      padding: EdgeInsetsDirectional.only(start: inset, end: endInset),
      child: SizedBox(
        height: thickness,
        child: ColoredBox(color: lineColor, child: const SizedBox.expand()),
      ),
    );
  }
}

/// 组内引用/缩进线 —— 嵌套内容（引用句、批问回答、标注展开）不套卡，
/// 改用左侧 3pt 引用线 + 缩进表达从属关系（HIG Layout：用缩进与分隔线传层级）。
class QuoteIndent extends StatelessWidget {
  const QuoteIndent({
    super.key,
    required this.child,
    this.barColor,
    this.indent = 12,
  });

  final Widget child;
  final Color? barColor;
  final double indent;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final bar =
        barColor ??
        (ios26
            ? tokens.colorScheme.primary.withValues(alpha: 0.55)
            : tokens.colorScheme.primary);
    return Container(
      padding: EdgeInsetsDirectional.only(start: indent),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: bar, width: 3)),
      ),
      child: child,
    );
  }
}

class _GroupedSectionScope extends InheritedWidget {
  const _GroupedSectionScope({required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_GroupedSectionScope>() !=
      null;

  @override
  bool updateShouldNotify(_GroupedSectionScope oldWidget) => false;
}

/// 分组卡（inset-grouped）—— 标题可选、子项自动夹发丝分隔线。
///
/// 约束（iOS 26 HIG Lists and tables / Layout）：
/// - 同一分组卡只收一层内容，**禁止卡中套卡**：嵌套在另一张 [GroupedSection]
///   里时退化为无底色的平铺内容（debug 额外打一条警告），避免视觉糊成一团；
/// - 组内分层用 [HairlineSeparator] 与 [QuoteIndent]，不要给每条再套圆角卡；
/// - 子项自己负责内边距（通常 16 左右），分隔线缩进 [separatorInset]。
class GroupedSection extends StatelessWidget {
  const GroupedSection({
    super.key,
    required this.children,
    this.header,
    this.footer,
    this.padding = EdgeInsets.zero,
    this.separatorInset = 16,
    this.onTap,
  });

  final List<Widget> children;
  final String? header;
  final String? footer;
  final EdgeInsetsGeometry padding;
  final double separatorInset;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    // 禁止卡中套卡：误嵌套时 debug 报一条可读警告，并退化为无底色平铺内容
    // （release 同样平铺），保证层级永远不会糊成叠卡片。
    final nested = _GroupedSectionScope.of(context);
    if (nested) {
      assert(() {
        debugPrint(
          'GroupedSection 不能嵌套：组内层级请用 HairlineSeparator / QuoteIndent 缩进，不要卡中套卡',
        );
        return true;
      }());
    }
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0)
            HairlineSeparator(
              inset: separatorInset,
              color: ios26 ? tokens.ios26Surfaces.separator : null,
            ),
          children[i],
        ],
      ],
    );
    final cardColor = ios26
        ? tokens.ios26Surfaces.cardBackground
        : tokens.colorScheme.surface;
    final radius = tokens.shapes.medium;
    final content = Padding(
      padding: themedInsets(context, padding),
      child: body,
    );
    final card = nested
        ? content
        : Material(
            color: cardColor,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: onTap == null
                ? content
                : InkWell(
                    onTap: onTap,
                    borderRadius: radius,
                    highlightColor: ios26
                        ? ios26PressHighlightColor(context)
                        : null,
                    splashColor: ios26 ? Colors.transparent : null,
                    child: content,
                  ),
          );
    final headerStyle = tokens.textTheme.bodySmall?.copyWith(
      color: tokens.colorScheme.onSurfaceVariant,
      fontWeight: accessibleFontWeight(context, FontWeight.w500),
    );
    return _GroupedSectionScope(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
              child: Text(header!, style: headerStyle),
            ),
          card,
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
              child: Text(footer!, style: headerStyle),
            ),
        ],
      ),
    );
  }
}

/// 浮层玻璃条 —— 功能层浮在内容之上的统一玻璃外壳（输入栏 / 底部工具条）。
///
/// HIG Materials：Liquid Glass 只用于功能层，内容层不用。这里统一成
/// regular 变体 + 胶囊圆角 + 极淡弥散投影；iOS 26 走 `LiquidGlass`
/// （降低透明度 / 增强对比度自动回退实色），其它主题回落 `surfaceContainerHigh`。
class GlassFloatingBar extends StatelessWidget {
  const GlassFloatingBar({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final radius = borderRadius ?? themedPill(context);
    if (!ios26) {
      return Container(
        padding: padding,
        decoration: BoxDecoration(
          color: tokens.colorScheme.surfaceContainerHigh,
          borderRadius: radius,
        ),
        child: child,
      );
    }
    return LiquidGlass(
      borderRadius: radius,
      variant: LiquidGlassVariant.regular,
      tint: tokens.ios26Surfaces.glassBarTint,
      tintOpacity: tokens.isDark ? 0.24 : 0.42,
      shadow: true,
      padding: padding,
      semanticLabel: semanticLabel,
      child: child,
    );
  }
}
