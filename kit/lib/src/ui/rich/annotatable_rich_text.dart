import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:kit/kit.dart'
    show
        AnnotationAnswer,
        AnnotationRange,
        RichBlockType,
        RichDocument,
        RichInlineStyle,
        TextAnnotation;
import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../settings/theme_enums.dart' show ThemeStyle;
import '../../i18n/kit_strings_ai.dart';
import '../../theme/kit_theme.dart';
import 'annotation_expansion_panel.dart';
import 'kit_selection_menu.dart';
import 'number_badge.dart';

/// 一段可自由划线选词的连续富文本（整段一个 `SelectableText.rich`）：
///
/// - 块（段落/标题/列表/代码/表格）与行内样式（粗/斜/行内代码/删除线/链接）
///   共用 [RichDocument.plainText] 坐标，选区偏移即文档偏移；
/// - 长按 / 拖选结束后（停顿 [selectionSettleDelay]）回调 [onSelectionSettled]；
///   系统选区菜单保留「标注提问」「高亮」备用入口；
/// - 已锚定标注与待确认范围（[pendingRange]）用**圆角荧光高亮**绘制：按
///   `TextPainter.getBoxesForSelection` 逐行贴合行高画半透明圆角底，画在文字
///   后面（文字保持可读），不是不透明灰块；颜色取 `tokens.ios26Surfaces`
///   （system 荧光黄 / mono 中性灰，明暗自动适配）；
/// - 徽章：[AnnotationBadgeChip] 行（圆底数字 + 问题摘要 + 答案预览），点高亮
///   文本或徽章回调 [onAnnotationTap]；
/// - 就近展开：[expandedAnnotationId] 对应标注在正文正下方展开
///   [AnnotationExpansionPanel]（引用线 + 问题 + 回答 + 删除，不套卡）。
class AnnotatableRichText extends StatefulWidget {
  const AnnotatableRichText({
    super.key,
    required this.document,
    required this.annotations,
    required this.onSelectionSettled,
    required this.onAnnotationTap,
    this.annotationNumbers = const {},
    this.answers = const {},
    this.pendingRange,
    this.expandedAnnotationId,
    this.onDeleteAnnotation,
    this.onAskRequested,
    this.onHighlightRequested,
    this.enabled = true,
    this.showBadges = true,
  });

  /// 整段文档（连续文本 + 块/行内样式区间）。
  final RichDocument document;

  /// 标注列表（只用 active 且落在文档范围内的做高亮与徽章）。
  final List<TextAnnotation> annotations;

  /// 选区停稳后的回调（范围为校准到文档长度的字符偏移）。
  final ValueChanged<AnnotationRange> onSelectionSettled;

  /// 点高亮文本或徽章的回调。
  final ValueChanged<TextAnnotation> onAnnotationTap;

  /// 标注 id → 显示序号（1..N）；不传按传入顺序编号。
  final Map<String, int> annotationNumbers;

  /// 标注 id → 批问回答（徽章预览与展开面板用）。
  final Map<String, AnnotationAnswer> answers;

  /// 正在提问 / 等待确认的引用范围（单独高亮，关闭提问框后清空）。
  final AnnotationRange? pendingRange;

  /// 要在正文下方就近展开的标注 id。
  final String? expandedAnnotationId;

  /// 展开面板里的删除回调；null 时不显示删除。
  final void Function(TextAnnotation annotation)? onDeleteAnnotation;

  /// 系统选区菜单「标注提问」入口；null 时菜单不出现该项。
  final ValueChanged<AnnotationRange>? onAskRequested;

  /// 系统选区菜单「高亮」入口；null 时不出现。
  final ValueChanged<AnnotationRange>? onHighlightRequested;

  /// false 时不触发自动回调（如忙碌中）。
  final bool enabled;

  /// 是否在正文下方显示徽章行。
  final bool showBadges;

  /// 选区停稳判定时长：拖动过程中每次变化都会重置，松手后约半秒触发。
  static const Duration selectionSettleDelay = Duration(milliseconds: 450);

  @override
  State<AnnotatableRichText> createState() => AnnotatableRichTextState();
}

class AnnotatableRichTextState extends State<AnnotatableRichText> {
  final FocusNode _focusNode = FocusNode();
  final Map<String, TapGestureRecognizer> _recognizers = {};
  Timer? _selectionDebounce;
  int _selectionEpoch = 0;
  bool _hadFocus = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChange);
  }

  @override
  void dispose() {
    _selectionDebounce?.cancel();
    _focusNode.removeListener(_handleFocusChange);
    _focusNode.dispose();
    for (final recognizer in _recognizers.values) {
      recognizer.dispose();
    }
    _recognizers.clear();
    super.dispose();
  }

  /// 清空当前选区（重建 SelectableText 折叠选区并收起系统菜单）。
  void clearSelection() {
    _selectionDebounce?.cancel();
    _focusNode.unfocus();
    if (mounted) setState(() => _selectionEpoch++);
  }

  void _handleFocusChange() {
    final hasFocus = _focusNode.hasFocus;
    if (_hadFocus && !hasFocus && mounted) {
      _selectionDebounce?.cancel();
      setState(() => _selectionEpoch++);
    }
    _hadFocus = hasFocus;
  }

  AnnotationRange? _normalize(TextSelection selection) {
    if (!selection.isValid || selection.isCollapsed) return null;
    final length = widget.document.plainText.length;
    final start = math.min(selection.start, selection.end).clamp(0, length);
    final end = math.max(selection.start, selection.end).clamp(0, length);
    if (end <= start) return null;
    return AnnotationRange(start, end);
  }

  void _handleSelectionChanged(
    TextSelection selection,
    SelectionChangedCause? cause,
  ) {
    _selectionDebounce?.cancel();
    if (!widget.enabled) return;
    final range = _normalize(selection);
    if (range == null) return;
    _selectionDebounce = Timer(AnnotatableRichText.selectionSettleDelay, () {
      if (!mounted || !widget.enabled) return;
      widget.onSelectionSettled(range);
    });
  }

  void _resetSelection() {
    _focusNode.unfocus();
    if (mounted) setState(() => _selectionEpoch++);
  }

  TapGestureRecognizer _recognizerFor(
    TextAnnotation annotation,
    VoidCallback onTap,
  ) {
    final existing = _recognizers[annotation.id];
    if (existing != null) {
      existing.onTap = onTap;
      return existing;
    }
    final recognizer = TapGestureRecognizer()..onTap = onTap;
    _recognizers[annotation.id] = recognizer;
    return recognizer;
  }

  Widget _contextMenu(
    BuildContext context,
    EditableTextState state,
    KitStrings strings,
  ) {
    final range = _normalize(state.textEditingValue.selection);
    final items = <KitSelectionMenuItem>[
      if (range != null && widget.onAskRequested != null)
        KitSelectionMenuItem(
          key: const ValueKey('selection-menu-ask'),
          label: strings.annotationAskAction,
          onPressed: () {
            _selectionDebounce?.cancel();
            state.hideToolbar();
            widget.onAskRequested!(range);
          },
        ),
      if (range != null && widget.onHighlightRequested != null)
        KitSelectionMenuItem(
          key: const ValueKey('selection-menu-highlight'),
          label: strings.annotationHighlightAction,
          onPressed: () {
            _selectionDebounce?.cancel();
            state.hideToolbar();
            widget.onHighlightRequested!(range);
            _resetSelection();
          },
        ),
      if (range != null)
        KitSelectionMenuItem(
          key: const ValueKey('selection-menu-copy'),
          label: strings.selectionMenuCopyAction,
          onPressed: () {
            state.copySelection(SelectionChangedCause.toolbar);
            state.hideToolbar();
            _resetSelection();
          },
        ),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return KitSelectionMenu(anchors: state.contextMenuAnchors, items: items);
  }

  TextStyle _baseStyle(
    BuildContext context,
    RichBlockType? type,
    TextTheme textTheme,
  ) {
    final tokens = KitTheme.of(context);
    final body =
        (textTheme.bodyLarge ?? const TextStyle()).copyWith(
          color: tokens.colorScheme.onSurface,
        );
    switch (type) {
      case RichBlockType.heading:
        return (textTheme.titleLarge ?? body).copyWith(
          fontWeight: accessibleFontWeight(context, FontWeight.w600),
          color: tokens.colorScheme.onSurface,
        );
      case RichBlockType.code:
      case RichBlockType.table:
        return (textTheme.bodyMedium ?? body).copyWith(
          fontFamily: 'monospace',
          height: 1.45,
          color: tokens.colorScheme.onSurface,
        );
      case RichBlockType.listItem:
      case RichBlockType.paragraph:
      case null:
        return body;
    }
  }

  /// 把整段文本按「块边界 ∪ 行内样式 ∪ 高亮区间 ∪ 待确认范围」切段。
  TextSpan _buildSpans(BuildContext context) {
    final tokens = KitTheme.of(context);
    final textTheme = tokens.textTheme;
    final document = widget.document;
    final text = document.plainText;
    final length = text.length;
    final base = _baseStyle(context, RichBlockType.paragraph, textTheme);
    if (length == 0) return TextSpan(style: base, text: '');
    final active = widget.annotations
        .where(
          (a) =>
              a.isActive &&
              a.start >= 0 &&
              a.end <= length &&
              a.end > a.start,
        )
        .toList(growable: false);
    final pending = widget.pendingRange;
    final boundaries = <int>{0, length};
    for (final block in document.blocks) {
      if (block.start >= 0 && block.end <= length) {
        boundaries
          ..add(block.start)
          ..add(block.end);
      }
    }
    for (final style in document.inlineStyles) {
      if (style.start >= 0 && style.end <= length) {
        boundaries
          ..add(style.start)
          ..add(style.end);
      }
    }
    for (final annotation in active) {
      boundaries
        ..add(annotation.start)
        ..add(annotation.end);
    }
    if (pending != null &&
        pending.isValid &&
        pending.start >= 0 &&
        pending.end <= length) {
      boundaries
        ..add(pending.start)
        ..add(pending.end);
    }
    final sorted = boundaries.toList()..sort();
    final codeBackground = tokens.extras.surfaceVariant;
    final linkColor = themedAccentTextColor(context, smallText: true);
    final spans = <InlineSpan>[];
    for (var i = 0; i < sorted.length - 1; i++) {
      final start = sorted[i];
      final end = sorted[i + 1];
      if (end <= start) continue;
      RichBlockType? blockType;
      for (final block in document.blocks) {
        if (block.start <= start && block.end >= end) {
          blockType = block.type;
          break;
        }
      }
      final styles = document.inlineStyles
          .where((s) => s.start <= start && s.end >= end)
          .map((s) => s.style)
          .toSet();
      final covering = active
          .where((a) => a.start <= start && a.end >= end)
          .toList(growable: false);
      var style = _baseStyle(context, blockType, textTheme);
      if (blockType == RichBlockType.code || blockType == RichBlockType.table) {
        style = style.copyWith(backgroundColor: codeBackground);
      }
      if (styles.contains(RichInlineStyle.bold)) {
        style = style.copyWith(
          fontWeight: accessibleFontWeight(context, FontWeight.w700),
        );
      }
      if (styles.contains(RichInlineStyle.italic)) {
        style = style.copyWith(fontStyle: FontStyle.italic);
      }
      if (styles.contains(RichInlineStyle.code)) {
        style = style.copyWith(
          fontFamily: 'monospace',
          backgroundColor: codeBackground,
        );
      }
      if (styles.contains(RichInlineStyle.strikethrough)) {
        style = style.copyWith(decoration: TextDecoration.lineThrough);
      }
      if (styles.contains(RichInlineStyle.link)) {
        style = style.copyWith(
          color: linkColor,
          decoration: TextDecoration.underline,
        );
      }
      TapGestureRecognizer? recognizer;
      if (covering.isNotEmpty) {
        final first = covering.first;
        recognizer = _recognizerFor(
          first,
          () => widget.onAnnotationTap(first),
        );
      }
      spans.add(
        TextSpan(
          text: text.substring(start, end),
          style: style,
          recognizer: recognizer,
        ),
      );
    }
    return TextSpan(style: base, children: spans);
  }

  List<_HighlightRange> _highlightRanges(int length) {
    final tokens = KitTheme.of(context);
    final marks = tokens.ios26TextMarks;
    final ranges = <_HighlightRange>[];
    for (final a in widget.annotations) {
      if (a.isActive && a.start >= 0 && a.end <= length && a.end > a.start) {
        final focused = a.id == widget.expandedAnnotationId;
        ranges.add(
          _HighlightRange(
            a.start,
            a.end,
            focused ? marks.focusedFill : marks.annotatedFill,
          ),
        );
      }
    }
    final pending = widget.pendingRange;
    if (pending != null &&
        pending.isValid &&
        pending.start >= 0 &&
        pending.end <= length) {
      ranges.add(
        _HighlightRange(pending.start, pending.end, marks.pendingFill),
      );
    }
    return ranges;
  }

  List<TextAnnotation> get _activeAnnotations {
    final length = widget.document.plainText.length;
    return [
      for (final a in widget.annotations)
        if (a.isActive && a.start >= 0 && a.end <= length && a.end > a.start) a,
    ];
  }

  int _numberOf(TextAnnotation annotation, int index) =>
      widget.annotationNumbers[annotation.id] ?? index + 1;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);
    final document = widget.document;
    final textSpan = _buildSpans(context);
    final ranges = _highlightRanges(document.plainText.length);
    final active = _activeAnnotations;
    final expanded = widget.expandedAnnotationId == null
        ? null
        : active
              .where((a) => a.id == widget.expandedAnnotationId)
              .firstOrNull;
    final expandedIndex = expanded == null ? -1 : active.indexOf(expanded);
    final radius = tokens.themeStyle == ThemeStyle.ios26 ? 4.0 : 2.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            return Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _HighlightPainter(
                        span: textSpan,
                        highlights: ranges,
                        textDirection: Directionality.of(context),
                        textScaler: MediaQuery.textScalerOf(context),
                        maxWidth: constraints.maxWidth,
                        radius: radius,
                      ),
                    ),
                  ),
                ),
                SelectableText.rich(
                  textSpan,
                  key: ValueKey(
                    'selectable-$_selectionEpoch-${document.plainText.hashCode}-${document.plainText.length}',
                  ),
                  focusNode: _focusNode,
                  onSelectionChanged: _handleSelectionChanged,
                  contextMenuBuilder: (ctx, state) =>
                      _contextMenu(ctx, state, strings),
                ),
              ],
            );
          },
        ),
        if (expanded != null) ...[
          SizedBox(height: themedSpace(context, 6)),
          AnnotationExpansionPanel(
            key: ValueKey('annotation-expansion-${expanded.id}'),
            annotation: expanded,
            number: _numberOf(expanded, expandedIndex),
            answer: widget.answers[expanded.id],
            onDelete: widget.onDeleteAnnotation == null
                ? null
                : () => widget.onDeleteAnnotation!(expanded),
          ),
        ],
        if (widget.showBadges && active.isNotEmpty) ...[
          SizedBox(height: themedSpace(context, 10)),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (var i = 0; i < active.length; i++)
                Builder(
                  builder: (_) {
                    final annotation = active[i];
                    final answer = widget.answers[annotation.id];
                    final hasQuestion = annotation.hasQuestion;
                    return AnnotationBadgeChip(
                      key: ValueKey('annotation-badge-${annotation.id}'),
                      number: _numberOf(annotation, i),
                      label: hasQuestion
                          ? annotation.question!
                          : strings.annotationHighlightOnly,
                      highlightOnly: !hasQuestion,
                      expanded: annotation.id == widget.expandedAnnotationId,
                      hasAnswer: answer != null && answer.text.trim().isNotEmpty,
                      answerPreview: answer?.text,
                      onTap: () => widget.onAnnotationTap(annotation),
                    );
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _HighlightRange {
  const _HighlightRange(this.start, this.end, this.color);

  final int start;
  final int end;
  final Color color;
}

/// 圆角荧光高亮画笔：按与正文完全相同的 [TextSpan] / 宽度 / 文字缩放布局，
/// 用 `getBoxesForSelection` 取每个选区行的盒子，逐行画圆角半透明底。
class _HighlightPainter extends CustomPainter {
  const _HighlightPainter({
    required this.span,
    required this.highlights,
    required this.textDirection,
    required this.textScaler,
    required this.maxWidth,
    required this.radius,
  });

  final TextSpan span;
  final List<_HighlightRange> highlights;
  final TextDirection textDirection;
  final TextScaler textScaler;
  final double maxWidth;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (highlights.isEmpty) return;
    final painter = TextPainter(
      text: span,
      textDirection: textDirection,
      textScaler: textScaler,
      textAlign: TextAlign.start,
    );
    painter.layout(maxWidth: maxWidth);
    try {
      for (final h in highlights) {
        final boxes = painter.getBoxesForSelection(
          TextSelection(baseOffset: h.start, extentOffset: h.end),
          boxHeightStyle: ui.BoxHeightStyle.includeLineSpacingMiddle,
        );
        final paint = Paint()
          ..color = h.color
          ..style = PaintingStyle.fill;
        for (final box in boxes) {
          final rect = box.toRect();
          // 水平各外扩 1pt 让相邻行/字边不割裂，垂直贴行高（圆角半径 4）。
          final rrect = RRect.fromRectAndRadius(
            Rect.fromLTRB(rect.left - 1, rect.top, rect.right + 1, rect.bottom),
            Radius.circular(radius),
          );
          canvas.drawRRect(rrect, paint);
        }
      }
    } finally {
      painter.dispose();
    }
  }

  @override
  bool shouldRepaint(_HighlightPainter old) =>
      old.span != span ||
      old.textDirection != textDirection ||
      old.textScaler != textScaler ||
      old.maxWidth != maxWidth ||
      old.radius != radius ||
      !_sameHighlights(old.highlights, highlights);

  static bool _sameHighlights(
    List<_HighlightRange> a,
    List<_HighlightRange> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].start != b[i].start ||
          a[i].end != b[i].end ||
          a[i].color != b[i].color) {
        return false;
      }
    }
    return true;
  }
}
