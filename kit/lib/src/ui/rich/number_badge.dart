import 'package:material_ui/material_ui.dart';

import '../../theme/kit_theme.dart';
import '../../theme/kit_symbols.dart';

/// 编号徽章 —— 小圆底 + 数字（SF 风格），替代 ① 这类字符。
///
/// 视觉尺寸 20pt（与 Footnote / Caption 字阶匹配），选中/展开态用强调色实心圆，
/// 默认态用强调色淡底 + 淡描边。可点的时候用外层 [AnnotationBadgeChip]
/// 或包一颗 [AnnotationNumberBadge] 到至少 44pt 热区里。
class AnnotationNumberBadge extends StatelessWidget {
  const AnnotationNumberBadge({
    super.key,
    required this.number,
    this.size = 20,
    this.selected = false,
    this.semanticLabel,
  });

  final int number;
  final double size;
  final bool selected;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final scheme = tokens.colorScheme;
    final foreground = selected ? scheme.onPrimary : scheme.primary;
    final background = selected
        ? scheme.primary
        : scheme.primary.withValues(alpha: tokens.isDark ? 0.22 : 0.12);
    final badge = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        shape: BoxShape.circle,
        border: selected
            ? null
            : Border.all(color: scheme.primary.withValues(alpha: 0.35)),
      ),
      child: Text(
        '$number',
        maxLines: 1,
        textAlign: TextAlign.center,
        style: tokens.textTheme.labelSmall?.copyWith(
          fontSize: size * 0.55,
          height: 1,
          fontWeight: FontWeight.w700,
          color: foreground,
        ),
      ),
    );
    if (semanticLabel == null) return ExcludeSemantics(child: badge);
    return Semantics(label: semanticLabel, child: badge);
  }
}

/// 标注徽章胶囊：编号圆徽 + 问题摘要（或「高亮」）+ 有答案时的勾选图标 +
/// 答案预览；点开在原文下就近展开详情。
///
/// 最小高度 44pt（HIG 默认控件尺寸），展开态底色更实一档。
class AnnotationBadgeChip extends StatelessWidget {
  const AnnotationBadgeChip({
    super.key,
    this.number,
    required this.label,
    required this.onTap,
    this.onLongPress,
    this.expanded = false,
    this.answerPreview,
    this.supporting,
    this.trailing,
    this.hasAnswer = false,
    this.highlightOnly = false,
    this.maxWidth = 260,
    this.expand = false,
  });

  /// 编号（带编号的批问列表用）；null 时不渲染编号徽章（无编号单行入口）。
  final int? number;

  /// 问题文本（或纯高亮的占位文案）。
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool expanded;

  /// 批问回答预览（最多 3 行）。
  final String? answerPreview;

  /// 标题下方的辅助行（如纯高亮的半句前后文）；默认无。
  final Widget? supporting;

  /// 行尾插槽（如状态小字标签 + 展开箭头）；默认无。
  final Widget? trailing;
  final bool hasAnswer;
  final bool highlightOnly;
  final double maxWidth;

  /// true 占满父宽度（单行入口列表）；false 按内容收缩（胶囊徽章）。
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final scheme = tokens.colorScheme;
    final alpha = expanded
        ? (tokens.isDark ? 0.30 : 0.14)
        : (tokens.isDark ? 0.16 : 0.07);
    final mainRow = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (number != null) ...[
          AnnotationNumberBadge(number: number!, selected: expanded),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tokens.textTheme.labelMedium?.copyWith(
              color: highlightOnly
                  ? scheme.onSurfaceVariant
                  : scheme.onSurface,
            ),
          ),
        ),
        if (hasAnswer) ...[
          const SizedBox(width: 4),
          KitIcon(
            KitSymbols.checkCircle,
            size: KitIconSize.small,
            color: scheme.primary,
          ),
        ],
        if (trailing != null) ...[
          const SizedBox(width: 6),
          trailing!,
        ],
      ],
    );
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: 44, maxWidth: maxWidth),
      child: Material(
        color: scheme.primary.withValues(alpha: alpha),
        borderRadius: themedPill(context),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: themedPill(context),
          highlightColor: ios26PressHighlightColor(context),
          splashColor: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                mainRow,
                if (supporting != null) ...[
                  const SizedBox(height: 2),
                  supporting!,
                ],
                if (answerPreview != null && answerPreview!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    answerPreview!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
