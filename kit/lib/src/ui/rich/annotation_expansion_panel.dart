import 'package:kit/kit.dart' show AnnotationAnswer, TextAnnotation;
import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_ai.dart';
import '../../theme/kit_theme.dart';
import '../components/buttons.dart';
import '../components/surfaces.dart';
import 'number_badge.dart';

/// 就近展开的标注详情：引用句（左侧引用线，不套卡）+ 问题 + 回答 + 删除。
///
/// 放在原回答文本正下方、用发丝分隔线与正文隔开（HIG Layout：用缩进/引用线
/// 与分隔线表达从属关系，而不是在内容卡里再套一张卡）。
class AnnotationExpansionPanel extends StatelessWidget {
  const AnnotationExpansionPanel({
    super.key,
    required this.annotation,
    this.number,
    this.answer,
    this.onDelete,
    this.showTopSeparator = true,
  });

  final TextAnnotation annotation;
  final int? number;
  final AnnotationAnswer? answer;
  final VoidCallback? onDelete;
  final bool showTopSeparator;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final scheme = tokens.colorScheme;
    final strings = KitStringsScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showTopSeparator) const HairlineSeparator(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (number != null) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: AnnotationNumberBadge(number: number!),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: QuoteIndent(
                      child: Text(
                        '「${annotation.quote}」',
                        style: tokens.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                  if (onDelete != null)
                    TextActionButton(
                      text: strings.annotationDelete,
                      onPressed: onDelete,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              if (annotation.hasQuestion)
                _LabeledLine(
                  label: strings.annotationQuestionPrefix,
                  text: annotation.question!,
                )
              else
                Text(
                  strings.annotationHighlightOnly,
                  style: tokens.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              if (answer != null && answer!.text.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                _LabeledLine(
                  label: strings.annotationAnswerPrefix,
                  text: answer!.text,
                ),
              ] else if (annotation.hasQuestion) ...[
                const SizedBox(height: 4),
                Text(
                  strings.annotationNoAnswerYet,
                  style: tokens.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _LabeledLine extends StatelessWidget {
  const _LabeledLine({required this.label, required this.text});

  final String label;
  final String text;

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
            color: tokens.colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}
