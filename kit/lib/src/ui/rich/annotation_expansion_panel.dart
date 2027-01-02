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
    this.leading,
    this.status,
    this.trailing,
    this.showQuestionLabel = true,
    this.answerBuilder,
    this.noAnswerBuilder,
    this.noAnswerText,
    this.highlightBody,
    this.footerActions = const [],
    this.onTap,
    this.padding,
    this.quoteStyle,
  });

  final TextAnnotation annotation;
  final int? number;
  final AnnotationAnswer? answer;
  final VoidCallback? onDelete;
  final bool showTopSeparator;

  /// 引用句左侧的前置标记（如「高亮」徽章）；默认无。
  final Widget? leading;

  /// 引用句右侧、[trailing] 之前的状态槽位（如平台自有的状态小字标签）。
  final Widget? status;

  /// 右侧操作槽位；给了就替代默认的「删除」文字按钮（如收进 ⋯ 菜单）。
  final Widget? trailing;

  /// 问题前是否带「问题：」小标签；false 时问题本身作为主标题加粗显示。
  final bool showQuestionLabel;

  /// 自定义答案渲染（如在结论/依据分层或富样式）；给了就用它替代默认的
  /// 「回答：」标签行。`answer` 非空时才会调用。
  final Widget Function(BuildContext context, String text)? answerBuilder;

  /// 有提问但还没有答案时的自定义渲染（如带重试按钮 / 生成中态的状态块）；
  /// 给了就替代 [noAnswerText] / 底座默认提示文案。
  final Widget Function(BuildContext context)? noAnswerBuilder;

  /// 有提问但还没有答案时的提示文案；null 用底座默认。[noAnswerBuilder] 优先。
  final String? noAnswerText;

  /// 纯高亮（没有问题）时正文区渲染什么；null 用底座默认「仅高亮」提示。
  final Widget? highlightBody;

  /// 详情底部操作行（如在卡片末尾放「继续问」「收起」等文字按钮）。
  final List<Widget> footerActions;

  /// 整块可点时（如点卡片聚焦原文）的回调；需要外层有 Material 祖先。
  final VoidCallback? onTap;

  /// 内容内边距；null 用默认 `vertical: 10`。
  final EdgeInsetsGeometry? padding;

  /// 引用句文字样式；null 用 `bodyMedium` + `onSurface`。
  final TextStyle? quoteStyle;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final scheme = tokens.colorScheme;
    final strings = KitStringsScope.of(context);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showTopSeparator) const HairlineSeparator(),
        Padding(
          padding: padding ?? const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (leading != null) ...[
                    leading!,
                    const SizedBox(width: 8),
                  ],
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
                        style: quoteStyle ??
                            tokens.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurface,
                            ),
                      ),
                    ),
                  ),
                  if (status != null) ...[
                    const SizedBox(width: 6),
                    status!,
                  ],
                  if (trailing != null) ...[
                    const SizedBox(width: 2),
                    trailing!,
                  ] else if (onDelete != null)
                    TextActionButton(
                      text: strings.annotationDelete,
                      onPressed: onDelete,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              if (annotation.hasQuestion) ...[
                if (showQuestionLabel)
                  _LabeledLine(
                    label: strings.annotationQuestionPrefix,
                    text: annotation.question!,
                  )
                else
                  Text(
                    annotation.question!,
                    style: tokens.textTheme.bodyLarge?.copyWith(
                      fontWeight: accessibleFontWeight(
                        context,
                        FontWeight.w600,
                      ),
                      color: scheme.onSurface,
                    ),
                  ),
                if (answer != null && answer!.text.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  if (answerBuilder != null)
                    answerBuilder!(context, answer!.text)
                  else
                    _LabeledLine(
                      label: strings.annotationAnswerPrefix,
                      text: answer!.text,
                    ),
                ] else ...[
                  const SizedBox(height: 4),
                  if (noAnswerBuilder != null)
                    noAnswerBuilder!(context)
                  else
                    Text(
                      noAnswerText ?? strings.annotationNoAnswerYet,
                      style: tokens.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ] else
                highlightBody ??
                    Text(
                      strings.annotationHighlightOnly,
                      style: tokens.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
              if (footerActions.isNotEmpty) ...[
                const SizedBox(height: 2),
                Row(children: footerActions),
              ],
            ],
          ),
        ),
      ],
    );
    if (onTap == null) return content;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(onTap: onTap, child: content),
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
