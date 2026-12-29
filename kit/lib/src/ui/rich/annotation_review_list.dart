import 'package:kit/kit.dart' show AnnotationAnswer, TextAnnotation;
import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_ai.dart';
import '../../settings/theme_enums.dart' show ThemeStyle;
import '../../theme/kit_theme.dart';
import '../components/empty_state.dart';
import '../components/surfaces.dart';
import '../../theme/kit_symbols.dart';
import 'number_badge.dart';

/// 点回原文时带回的定位目标。
class AnnotationJumpTarget {
  const AnnotationJumpTarget({
    required this.documentId,
    required this.annotationId,
  });

  final String documentId;
  final String annotationId;

  @override
  bool operator ==(Object other) =>
      other is AnnotationJumpTarget &&
      other.documentId == documentId &&
      other.annotationId == annotationId;

  @override
  int get hashCode => Object.hash(documentId, annotationId);
}

/// 复习列表里的一条：标注 + 批问回填答案 + 显示序号。
class AnnotationReviewItem {
  const AnnotationReviewItem({
    required this.annotation,
    this.answer,
    this.number,
  });

  final TextAnnotation annotation;
  final AnnotationAnswer? answer;
  final int? number;

  bool get isOrphan => !annotation.isActive;
  bool get hasAnswer => answer != null && answer!.text.trim().isNotEmpty;
}

/// 标注复习列表 —— 只看标注：引用句 + 问题 + 回答，点一条跳回原文位置。
///
/// iOS 26 用 inset-grouped 分组卡 + 发丝分隔线（[GroupedSection] /
/// [HairlineSeparator]），每条不再套一层圆角卡；失配（orphan）标注保留展示、
/// 标出「原文已变化，无法定位」且不可跳转（不静默丢、不错锚）。
/// 空列表用底座空态。
class AnnotationReviewList extends StatelessWidget {
  const AnnotationReviewList({
    super.key,
    required this.items,
    this.onJump,
    this.emptyTitle,
    this.emptySubtitle,
    this.header,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 24),
    this.shrinkWrap = false,
    this.physics,
  });

  final List<AnnotationReviewItem> items;

  /// 点可定位条目时回调（失配条目不会触发）。
  final void Function(AnnotationJumpTarget target)? onJump;
  final String? emptyTitle;
  final String? emptySubtitle;

  /// 列表上方的小标题（不传默认取文案「标注列表」）。
  final String? header;
  final EdgeInsetsGeometry padding;

  /// 嵌在其它滚动容器里时设 true（不自己滚动）。
  final bool shrinkWrap;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) {
    final strings = KitStringsScope.of(context);
    if (items.isEmpty) {
      return Padding(
        padding: padding,
        child: EmptyState(
          icon: Icons.bookmarks_outlined,
          title: emptyTitle ?? strings.annotationEmpty,
          subtitle: emptySubtitle,
        ),
      );
    }
    // 按 documentId 分组（保持出现顺序），每组一张分组卡 + 发丝分隔线。
    final groups = <String, List<AnnotationReviewItem>>{};
    for (final item in items) {
      groups
          .putIfAbsent(item.annotation.documentId, () => [])
          .add(item);
    }
    final groupList = groups.values.toList(growable: false);
    return ListView.separated(
      padding: themedInsets(context, padding),
      shrinkWrap: shrinkWrap,
      physics: physics ?? (shrinkWrap ? const NeverScrollableScrollPhysics() : null),
      itemCount: groupList.length + (header == null ? 0 : 1),
      separatorBuilder: (_, _) => SizedBox(height: themedSpace(context, 12)),
      itemBuilder: (context, index) {
        if (header != null && index == 0) {
          return Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 4),
            child: Text(
              header!,
              style: KitTheme.of(context).textTheme.titleMedium,
            ),
          );
        }
        final group = groupList[index - (header == null ? 0 : 1)];
        return GroupedSection(
          children: [
            for (final item in group)
              _ReviewRow(
                item: item,
                onTap: item.isOrphan || onJump == null
                    ? null
                    : () => onJump!(
                        AnnotationJumpTarget(
                          documentId: item.annotation.documentId,
                          annotationId: item.annotation.id,
                        ),
                      ),
              ),
          ],
        );
      },
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.item, this.onTap});

  final AnnotationReviewItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final scheme = tokens.colorScheme;
    final strings = KitStringsScope.of(context);
    final annotation = item.annotation;
    final answer = item.answer;
    final tap = onTap;
    final body = Padding(
      padding: themedInsets(
        context,
        const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (item.number != null) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: AnnotationNumberBadge(number: item.number!),
                ),
                SizedBox(width: themedSpace(context, 8)),
              ] else ...[
                KitIcon(
                  item.isOrphan ? KitSymbols.info : KitSymbols.bookmark,
                  size: KitIconSize.medium,
                  color: scheme.onSurfaceVariant,
                ),
                SizedBox(width: themedSpace(context, 8)),
              ],
              Expanded(
                child: Text(
                  '「${annotation.quote}」',
                  style: tokens.textTheme.bodyLarge?.copyWith(
                    fontWeight: accessibleFontWeight(context, FontWeight.w500),
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: themedSpace(context, 6)),
          if (annotation.hasQuestion)
            _LabeledLine(
              label: strings.annotationQuestionPrefix,
              text: annotation.question!,
              secondary: true,
            )
          else
            Text(
              strings.annotationHighlightOnly,
              style: tokens.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          if (answer != null && answer.text.trim().isNotEmpty) ...[
            SizedBox(height: themedSpace(context, 6)),
            _LabeledLine(
              label: strings.annotationAnswerPrefix,
              text: answer.text,
              secondary: false,
            ),
          ] else if (annotation.hasQuestion) ...[
            SizedBox(height: themedSpace(context, 6)),
            Text(
              strings.annotationNoAnswerYet,
              style: tokens.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          SizedBox(height: themedSpace(context, 6)),
          Text(
            item.isOrphan ? strings.annotationOrphanHint : strings.annotationJumpHint,
            style: tokens.textTheme.labelSmall?.copyWith(
              color: item.isOrphan ? scheme.error : scheme.primary,
            ),
          ),
        ],
      ),
    );
    if (tap == null) return body;
    return InkWell(
      onTap: tap,
      highlightColor: ios26PressHighlightColor(context),
      splashColor: tokens.themeStyle == ThemeStyle.ios26
          ? Colors.transparent
          : null,
      child: body,
    );
  }
}

class _LabeledLine extends StatelessWidget {
  const _LabeledLine({
    required this.label,
    required this.text,
    required this.secondary,
  });

  final String label;
  final String text;
  final bool secondary;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: tokens.textTheme.labelSmall?.copyWith(
            color: tokens.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          text,
          style: tokens.textTheme.bodyMedium?.copyWith(
            color: secondary
                ? tokens.colorScheme.onSurfaceVariant
                : tokens.colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}
