import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../settings/theme_enums.dart';
import '../../theme/ios26_colors.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';

/// 筛选 Chip —— M3 FilterChip 封装。圆角走主题的 medium 桶，内边距水平 12 垂直 4。
///
/// 命名带 `Kit` 前缀：Flutter 的 material 里已经有 `FilterChip`，同名会和
/// `import 'package:material_ui/material_ui.dart'` 撞车（调用方两个都得 import）。
///
/// 不写死高度：M3 Chip 默认 32 视觉高 + 自动扩展到 48 触控目标，
/// 加 `SizedBox(height:)` 会把触控扩展压掉、缩小可点区域。
class KitFilterChip extends StatelessWidget {
  const KitFilterChip({
    super.key,
    required this.title,
    required this.isSelected,
    required this.onTap,
    this.leadingDotColor,
    this.leadingIcon,
  });

  final String title;
  final bool isSelected;
  final VoidCallback onTap;

  /// 前置色点（优先级 / 标签色）。
  final Color? leadingDotColor;

  /// 前置图标（和色点互斥，同时传会两个都显示）。
  final IconData? leadingIcon;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final scheme = tokens.colorScheme;

    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    if (ios26) {
      // HIG：筛选 Chip 属于内容层（常在横向滚动列表里），不用 Liquid Glass；
      // 单色铬层：选中态用墨色反白胶囊（不给系统蓝，颜色只留给主操作），
      // 未选 systemFill 灰胶囊；热区 ≥44pt。
      final fg = isSelected ? scheme.surface : scheme.onSurface;
      return _Ios26FilledPill(
        onTap: onTap,
        selected: isSelected,
        visualHeight: 32,
        horizontalPadding: 15,
        color: isSelected
            ? scheme.onSurface
            : scheme.onSurface.withValues(alpha: tokens.isDark ? 0.14 : 0.08),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (leadingDotColor != null) ...[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: leadingDotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
            ],
            if (leadingIcon != null) ...[
              Icon(themedIcon(context, leadingIcon!), size: 15, color: fg),
              const SizedBox(width: 4),
            ],
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tokens.textTheme.bodySmall?.copyWith(
                fontSize: 13,
                fontWeight: accessibleFontWeight(
                  context,
                  isSelected ? FontWeight.w500 : FontWeight.w400,
                ),
                color: fg,
                height: 18 / 13,
              ),
            ),
          ],
        ),
      );
    }
    return FilterChip(
      selected: isSelected,
      onSelected: (_) => onTap(),
      // FilterChip 选中时不画勾，靠底色变化表达。
      showCheckmark: false,
      backgroundColor: scheme.surface,
      selectedColor: scheme.primary,
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leadingDotColor != null) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: leadingDotColor,
                shape: BoxShape.circle,
              ),
            ),
            SizedBox(width: themedSpace(context, 4)),
          ],
          if (leadingIcon != null) ...[
            Icon(
              themedIcon(context, leadingIcon!),
              size: 16,
              color: isSelected ? scheme.onPrimary : scheme.onSurfaceVariant,
            ),
            SizedBox(width: themedSpace(context, 4)),
          ],
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tokens.textTheme.labelSmall?.copyWith(
              color: isSelected ? scheme.onPrimary : scheme.onSurfaceVariant,
              fontWeight: themedFontWeight(
                context,
                isSelected ? FontWeight.w500 : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
      side: BorderSide(
        color: isSelected ? scheme.primary : Colors.transparent,
        width: isSelected ? themedStrokeWidth(context, 2) : 0,
      ),
      shape: RoundedRectangleBorder(borderRadius: tokens.shapes.medium),
    );
  }
}

/// 添加标签 Chip —— M3 AssistChip 形态（Flutter 里对应 `ActionChip`）。
/// 高 24、圆角 6、surfaceVariant 底，一个「+」。
class AddTagChip extends StatelessWidget {
  const AddTagChip({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    if (tokens.themeStyle == ThemeStyle.ios26) {
      final strings = KitStringsScope.of(context);
      return _Ios26FilledPill(
        onTap: onTap,
        semanticLabel: strings.add,
        visualHeight: 28,
        horizontalPadding: 10,
        color: tokens.colorScheme.onSurface.withValues(
          alpha: tokens.isDark ? 0.10 : 0.06,
        ),
        child: Icon(
          themedIcon(context, Icons.add),
          size: 16,
          color: tokens.colorScheme.onSurface,
        ),
      );
    }
    return SizedBox(
      height: 24,
      child: ActionChip(
        onPressed: onTap,
        label: Text('+', style: tokens.textTheme.labelSmall),
        backgroundColor: tokens.extras.surfaceVariant,
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: themedCorner(context, 6)),
        // 不让 chip 自己撑到 48：这里刻意是「贴着文字」的小 chip。
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        labelPadding: themedInsets(
          context,
          const EdgeInsets.symmetric(horizontal: 2),
        ),
        padding: themedInsets(
          context,
          const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        ),
      ),
    );
  }
}

/// 答题 Chip —— 问题卡里的可点选项。
///
/// 描边 chip：`outlineVariant` 边框 + `surfaceContainerLowest` 底，比卡片本身亮一层。
/// 没有选中态 —— 点一下即生效。
class AnswerChip extends StatelessWidget {
  const AnswerChip({super.key, required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    if (tokens.themeStyle == ThemeStyle.ios26) {
      return _Ios26FilledPill(
        onTap: onTap,
        visualHeight: 34,
        horizontalPadding: 16,
        color: tokens.colorScheme.onSurface.withValues(
          alpha: tokens.isDark ? 0.10 : 0.06,
        ),
        child: Text(
          text,
          maxLines: 1,
          style: tokens.textTheme.bodySmall?.copyWith(
            fontSize: 14,
            fontWeight: accessibleFontWeight(context, FontWeight.w400),
            color: tokens.colorScheme.onSurface,
          ),
        ),
      );
    }
    return ActionChip(
      onPressed: onTap,
      label: Text(text, style: tokens.textTheme.labelLarge),
      backgroundColor: tokens.colorScheme.surfaceContainerLowest,
      labelStyle: TextStyle(color: tokens.colorScheme.onSurface),
      side: BorderSide(color: tokens.colorScheme.outlineVariant, width: 1),
      shape: RoundedRectangleBorder(borderRadius: tokens.shapes.medium),
    );
  }
}

/// 筛选 Chip 横排（字符串版，按下标选中）。
///
/// 规格：水平内边距 16、chip 间距 8，可横向滚动。
/// 新代码优先用泛型版 [KitFilterChipRow]（和下拉选择器 API 对齐）；
/// 这个版本按下标回传，给还在按下标的老调用点用。
class KitFilterChipRowIndexed extends StatelessWidget {
  const KitFilterChipRowIndexed({
    super.key,
    required this.options,
    required this.selectedIndex,
    required this.onSelect,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  final List<String> options;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: themedInsets(context, padding),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < options.length; i++) ...[
              if (i > 0) SizedBox(width: themedSpace(context, 8)),
              KitFilterChip(
                title: options[i],
                isSelected: selectedIndex == i,
                onTap: () => onSelect(i),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 筛选 Chip 横排（泛型版）。
///
/// 与下拉选择器 API 对齐：`selectedOption` / `onOptionSelected` / `optionLabel`。
/// [leadingDotColors] 参与表达式 —— 每项一个色点（优先级色）。
class KitFilterChipRow<T> extends StatelessWidget {
  const KitFilterChipRow({
    super.key,
    required this.options,
    required this.selectedOption,
    required this.onOptionSelected,
    required this.optionLabel,
    this.leadingDotColors,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  final List<T> options;
  final T selectedOption;
  final ValueChanged<T> onOptionSelected;
  final String Function(T) optionLabel;

  /// 按位置取色点；长度不足的项不画点。
  final List<Color>? leadingDotColors;

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: themedInsets(context, padding),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < options.length; i++) ...[
              if (i > 0) SizedBox(width: themedSpace(context, 8)),
              KitFilterChip(
                title: optionLabel(options[i]),
                isSelected: options[i] == selectedOption,
                onTap: () => onOptionSelected(options[i]),
                leadingDotColor:
                    (leadingDotColors != null && i < leadingDotColors!.length)
                    ? leadingDotColors![i]
                    : null,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 可选中的标签 —— M3 FilterChip，固定 32 高。
///
/// 和 [KitFilterChip] 的区别：这个用在「多选标签」场景，选中色可由调用方指定
/// （标签色做底），文字颜色按底色亮度自动取黑/白。
class SelectableTag extends StatelessWidget {
  const SelectableTag({
    super.key,
    required this.text,
    required this.isSelected,
    required this.onTap,
    this.selectedColor,
    this.unselectedColor,
  });

  final String text;
  final bool isSelected;
  final VoidCallback onTap;

  /// 选中时的底色，默认 primary。
  final Color? selectedColor;

  /// 未选中时的底色，默认 surfaceVariant。
  final Color? unselectedColor;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final scheme = tokens.colorScheme;
    final sel = selectedColor ?? scheme.primary;
    final unsel = unselectedColor ?? tokens.extras.surfaceVariant;

    if (tokens.themeStyle == ThemeStyle.ios26) {
      // 单色铬层：未显式指定 selectedColor 时，选中态用墨色反白（不用系统蓝）。
      final monoSelected = selectedColor == null;
      final bg = isSelected
          ? (monoSelected ? scheme.onSurface : sel)
          : unsel;
      final fg = isSelected
          ? (monoSelected ? scheme.surface : bestContrastTextColor(sel))
          : scheme.onSurface;
      return _Ios26FilledPill(
        onTap: onTap,
        selected: isSelected,
        visualHeight: 32,
        horizontalPadding: 14,
        color: bg,
        child: Text(
          text,
          maxLines: 1,
          style: tokens.textTheme.labelMedium?.copyWith(
            fontSize: 13,
            fontWeight: accessibleFontWeight(context, FontWeight.w400),
            color: fg,
          ),
        ),
      );
    }

    return SizedBox(
      height: 32,
      child: FilterChip(
        selected: isSelected,
        onSelected: (_) => onTap(),
        showCheckmark: false,
        label: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tokens.textTheme.labelMedium?.copyWith(
            color: isSelected
                ? (sel.computeLuminance() > 0.5 ? Colors.black : Colors.white)
                : scheme.onSurfaceVariant,
          ),
        ),
        backgroundColor: unsel,
        selectedColor: sel,
        side: BorderSide(
          color: isSelected ? Colors.transparent : tokens.extras.surfaceVariant,
        ),
        shape: RoundedRectangleBorder(borderRadius: tokens.shapes.medium),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}

/// 静态徽章（不可点）。圆角走 shapes.small，padding 8/4，labelMedium，
/// primaryContainer 底。
class AppBadge extends StatelessWidget {
  const AppBadge({super.key, required this.text, this.onTap, this.tooltip});

  final String text;

  /// 给了就能点（例：额度徽章点进升级面板）。空 = 纯展示。
  final VoidCallback? onTap;

  /// 读屏/长按提示；给了 [onTap] 就该给。
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    if (tokens.themeStyle == ThemeStyle.ios26) {
      // 徽章属于静态内容标签，按 HIG 不套玻璃；单色中性胶囊（不再用 primaryContainer 蓝底）。
      final badgeColor = tokens.colorScheme.onSurface.withValues(
        alpha: tokens.isDark ? 0.14 : 0.08,
      );
      final labelStyle = tokens.textTheme.labelMedium?.copyWith(
        fontSize: 12,
        fontWeight: accessibleFontWeight(context, FontWeight.w500),
        color: tokens.colorScheme.onSurface,
      );
      final Widget pill;
      if (onTap != null) {
        pill = _Ios26FilledPill(
          onTap: onTap,
          semanticLabel: tooltip ?? text,
          visualHeight: 26,
          horizontalPadding: 12,
          color: badgeColor,
          child: Text(text, style: labelStyle),
        );
      } else {
        pill = Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: badgeColor,
            borderRadius: themedPill(context),
          ),
          child: Text(text, style: labelStyle),
        );
      }
      return tooltip == null ? pill : Tooltip(message: tooltip!, child: pill);
    }
    final content = Container(
      padding: themedInsets(
        context,
        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      ),
      decoration: BoxDecoration(
        color: tokens.colorScheme.primaryContainer,
        borderRadius: tokens.shapes.small,
      ),
      child: Text(
        text,
        style: tokens.textTheme.labelMedium?.copyWith(
          color: tokens.colorScheme.onPrimaryContainer,
        ),
      ),
    );

    if (onTap == null) return content;

    final button = Material(
      color: Colors.transparent,
      borderRadius: tokens.shapes.small,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: tokens.shapes.small,
        child: content,
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

/// 复选框 —— M3 Checkbox 封装。
///
/// 命名带 `Kit` 前缀，理由同 [KitFilterChip]（material 里有 `Checkbox`）。
/// 无障碍：读屏念「已选中 / 未选中」，而不是只说「复选框」。
class KitCheckbox extends StatelessWidget {
  const KitCheckbox({
    super.key,
    required this.isChecked,
    required this.onCheckedChange,
    this.contentDescription,
    this.checkedColor,
  });

  final bool isChecked;
  final ValueChanged<bool> onCheckedChange;

  /// 覆盖无障碍描述；不传按勾选状态取「已选中 / 未选中」。
  final String? contentDescription;

  /// 选中色，默认 primary。
  final Color? checkedColor;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final scheme = tokens.colorScheme;
    final strings = KitStringsScope.of(context);

    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    return Semantics(
      label:
          contentDescription ??
          (isChecked ? strings.selectedState : strings.unselectedState),
      child: Checkbox(
        value: isChecked,
        onChanged: (v) => onCheckedChange(v ?? false),
        activeColor: checkedColor ?? scheme.primary,
        checkColor: scheme.onPrimary,
        // HIG iOS 26 `checkbox-selected` / `checkbox-deselected`：圆角小方块（8 圆角），
        // 未选浅灰填充无描边、选中系统蓝填充白勾。
        shape: ios26
            ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))
            : null,
        side: ios26
            ? BorderSide.none
            : BorderSide(color: scheme.onSurfaceVariant, width: 2),
        fillColor: ios26
            ? WidgetStatePropertyAll(
                isChecked
                    ? (checkedColor ?? scheme.primary)
                    : (tokens.isDark
                          ? Ios26Colors.fillDark
                          : const Color(0xFFE5E5EA)),
              )
            : null,
      ),
    );
  }
}

/// 色板圆点 —— 单个可选颜色。
///
/// 视觉 40 圆、点击区 48（M3 最小触控目标）；选中态 2px onSurface 描边 + 勾。
class ColorDot extends StatelessWidget {
  const ColorDot({
    super.key,
    required this.color,
    required this.isSelected,
    required this.colorName,
    required this.onTap,
  });

  final Color color;
  final bool isSelected;

  /// 无障碍念出的颜色名（也是点击标签）。
  final String colorName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = KitTheme.of(context).colorScheme;
    // 深色模式的色板偏浅，按亮度选黑/白勾保证对比。
    final checkColor = bestContrastTextColor(color);

    final isIos26 = tokens_themeStyleIsIos26(context);
    if (isIos26) {
      final inner = Container(
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: isSelected
            ? Icon(
                themedIcon(context, Icons.check),
                size: 16,
                color: checkColor,
              )
            : null,
      );
      return Semantics(
        button: true,
        label: colorName,
        selected: isSelected,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: isSelected
                  ? Container(
                      width: 44,
                      height: 44,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: scheme.onSurface.withValues(alpha: 0.32),
                          width: 1.5,
                        ),
                      ),
                      child: inner,
                    )
                  : SizedBox(width: 38, height: 38, child: inner),
            ),
          ),
        ),
      );
    }
    return Semantics(
      button: true,
      label: colorName,
      selected: isSelected,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: isSelected
                    ? Border.all(color: scheme.onSurface, width: 2)
                    : null,
              ),
              child: isSelected
                  ? Icon(
                      themedIcon(context, Icons.check),
                      size: 16,
                      color: checkColor,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// 色板选择行 —— 自动换行排列颜色圆点。
///
/// 传 [tagColorNames] 保证色名与 `tagColor()` 的映射一致，别自己造名字。
class ColorDotRow extends StatelessWidget {
  const ColorDotRow({
    super.key,
    required this.colorNames,
    required this.selectedColorName,
    required this.onColorSelected,
  });

  final List<String> colorNames;
  final String selectedColorName;
  final ValueChanged<String> onColorSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      // 视觉 40 + 点击区 48：4px 间距下视觉间距正好 12。
      // 这处刻意不走 themedSpace —— 它跟固定 48 的点击区是配套的光学关系，
      // 跟着密度缩反而会让点击区互相挤。
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final name in colorNames)
          ColorDot(
            color: tagColor(context, name),
            isSelected: name == selectedColorName,
            colorName: name,
            onTap: () => onColorSelected(name),
          ),
      ],
    );
  }
}

/// 色名清单见 `color_schemes.dart` 的 `tagColorNames`（生成物，与 tagColor 映射同源）。

bool tokens_themeStyleIsIos26(BuildContext context) =>
    KitTheme.of(context).themeStyle == ThemeStyle.ios26;

/// WCAG 黑白前景最优解阈值：对比度公式下黑字胜出的临界点为 L ≈ 0.179
/// （而不是直觉的 0.5，0.5 会让中饱和蓝绿底配上低对比白字）。
Color bestContrastTextColor(Color background) =>
    background.computeLuminance() > 0.179 ? Colors.black : Colors.white;

/// iOS 26 内容层填充胶囊：
/// - 视觉高度紧凑（26~34pt），外层 `InkWell` 热区恒 ≥ 44×44pt（HIG Buttons）；
/// - `Material` + `InkWell` 提供真实按压态（不依赖水波纹）与 button 语义；
/// - 避免横向无界 `Row` 里的 `Center` 撑爆问题（用 widthFactor=1 收缩宽度）。
class _Ios26FilledPill extends StatelessWidget {
  const _Ios26FilledPill({
    required this.child,
    required this.onTap,
    required this.color,
    this.selected,
    this.semanticLabel,
    this.visualHeight = 32,
    this.horizontalPadding = 14,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final bool? selected;
  final String? semanticLabel;
  final double visualHeight;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      enabled: onTap != null,
      selected: selected,
      label: semanticLabel,
      // 传了 semanticLabel 时排除子级重复文本，避免读屏念两遍。
      excludeSemantics: semanticLabel != null,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          highlightColor: ios26PressHighlightColor(context),
          splashColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            child: Align(
              widthFactor: 1,
              heightFactor: 1,
              child: Container(
                // 最小高视觉 32/26；Dynamic Type 放大后随文字长高，不裁切标签。
                constraints: BoxConstraints(minHeight: visualHeight),
                padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: themedPill(context),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [child],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
