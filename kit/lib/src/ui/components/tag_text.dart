import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart';

import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';

/// iOS 26 浅色底纹小标签文字保证 ≥4.5:1 对比度：业务标签色过浅时自动向黑/白微调，
/// 本身达标的颜色（如 blueTextLight）保持原样。
Color _readableTagColor(
  Color color, {
  required bool isDark,
  required bool isSelected,
}) {
  final baseSurface = isDark ? const Color(0xFF1C1C1E) : Colors.white;
  final bg = Color.alphaBlend(
    color.withValues(alpha: isSelected ? 0.20 : 0.13),
    baseSurface,
  );
  double luminance(Color c) => c.computeLuminance();
  double contrast(Color a, Color b) {
    final la = luminance(a);
    final lb = luminance(b);
    final hi = la > lb ? la : lb;
    final lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  var current = color;
  final target = isDark ? Colors.white : Colors.black;
  for (var i = 0; i < 12 && contrast(current, bg) < 4.5; i++) {
    current = Color.lerp(current, target, 0.15)!;
  }
  return current;
}

/// 标签文字 —— 全局唯一的标签渲染形式，**不用胶囊底色**。
///
/// 为什么不用 chip 底色：一个列表里三个标签、每个都套一层灰底，整行就被色块切碎了；
/// 只用 `# 标签` 的彩色文字，标签是「注释」而不是「按钮」。
///
/// 三种用法：
/// - 展示：`TagText(text: 'work', color: c)`
/// - 可点：`TagText(text: 'work', color: c, onTap: ...)`，自动补 32 最小触控高度
/// - 已选中：`isSelected: true` —— 加描边与尾部勾选图标
///
/// [color] **始终是文字颜色**。未选中要不要用灰色由调用方决定
/// （筛选/选择场景传 `onSurfaceVariant`）。
class TagText extends StatelessWidget {
  const TagText({
    super.key,
    required this.text,
    required this.color,
    this.isSelected = false,
    this.onTap,
    this.selectedIcon = Icons.check,
    this.showSelectedIcon = true,
  });

  final String text;
  final Color color;
  final bool isSelected;
  final VoidCallback? onTap;

  /// 选中态尾部图标（picker 里常换成别的）。
  final IconData selectedIcon;

  /// 选中态是否显示尾部图标 —— 标签选择器不需要（勾选显多余），筛选用得上。
  final bool showSelectedIcon;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);

    if (tokens.themeStyle == ThemeStyle.ios26) {
      final textColor = _readableTagColor(
        color,
        isDark: tokens.isDark,
        isSelected: isSelected,
      );
      final label = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            style: tokens.textTheme.labelMedium?.copyWith(
              fontSize: 12,
              fontWeight: accessibleFontWeight(context, FontWeight.w500),
              color: textColor,
            ),
          ),
          if (isSelected && showSelectedIcon) ...[
            const SizedBox(width: 3),
            Icon(themedIcon(context, selectedIcon), size: 12, color: textColor),
          ],
        ],
      );
      Widget chip = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: isSelected ? 0.20 : 0.13),
          borderRadius: tokens.shapes.extraSmall,
          border: isSelected
              ? Border.all(color: color.withValues(alpha: 0.45), width: 1)
              : null,
        ),
        child: label,
      );
      if (onTap != null) {
        // 视觉标签保持紧凑，但热区扩到 ≥44×44pt（HIG Buttons）并补按压态与语义。
        return Semantics(
          button: true,
          selected: isSelected,
          label: text,
          excludeSemantics: true,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: tokens.shapes.extraSmall,
              highlightColor: ios26PressHighlightColor(context),
              splashColor: Colors.transparent,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                child: Align(
                  alignment: Alignment.center,
                  widthFactor: 1,
                  heightFactor: 1,
                  child: chip,
                ),
              ),
            ),
          ),
        );
      }
      return chip;
    }

    Widget content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 「#」前缀与正文包在一起，数字/字母的视觉中心才对得上。
        Text(
          '# $text',
          style: tokens.textTheme.labelMedium?.copyWith(
            fontWeight: themedFontWeight(context, FontWeight.w500),
            color: color,
          ),
        ),
        if (isSelected && showSelectedIcon) ...[
          SizedBox(width: themedSpace(context, 4)),
          Icon(themedIcon(context, selectedIcon), size: 14, color: color),
        ],
      ],
    );

    if (isSelected) {
      // 选中态用小圆角描边。大圆角空心描边读起来还是「胶囊」，小圆角才像勾选框。
      content = Container(
        padding: themedInsets(
          context,
          const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        ),
        decoration: BoxDecoration(
          border: Border.all(
            color: color,
            width: themedStrokeWidth(context, 1.5),
          ),
          borderRadius: themedCorner(context, 6),
        ),
        child: content,
      );
    }

    if (onTap == null) return content;

    // 32 而不是 M3 的 48：FlowRow 里 48 会把行距撑得很稀。
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 32),
        child: Align(alignment: Alignment.centerLeft, child: content),
      ),
    );
  }
}
