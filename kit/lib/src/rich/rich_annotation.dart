import 'dart:math' as math;

import 'rich_document.dart';

/// 标注状态：`active` 已锚定在原文上；`orphan` 失配（原文变化/歧义），
/// 收进「未定位标注」，不静默丢、不错锚。
enum AnnotationState { active, orphan }

/// 上下文窗口上限：`prefix` / `suffix` 各最多 32 个 UTF-16 码元。
const int annotationContextLimit = 32;

/// 标注锚定格式版本：新格式是基于整段文本的字符范围
/// （`start`/`end` + `quote` 校验）；旧块模型（带 `blockId`、无版本号）
/// 由 [AnnotationMigration] 迁移读取。
const int annotationAnchorVersion = 2;

/// 一段文本范围（`[start, end)` 字符偏移），用于提问框引用与待确认高亮。
class AnnotationRange {
  const AnnotationRange(this.start, this.end);

  final int start;
  final int end;

  bool get isValid => start >= 0 && end > start;

  @override
  bool operator ==(Object other) =>
      other is AnnotationRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'AnnotationRange($start, $end)';
}

/// 标注对应的 AI 答案（批问回填）。
class AnnotationAnswer {
  const AnnotationAnswer({required this.id, required this.text});

  final String id;
  final String text;

  Map<String, Object?> toJson() => {'id': id, 'text': text};

  static AnnotationAnswer? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final text = raw['text'];
    if (id is! String || text is! String) return null;
    return AnnotationAnswer(id: id, text: text);
  }
}

/// 用户对一段连续文本范围的标注。
///
/// `start`/`end` 是整段文本 `plainText` 的 UTF-16 偏移（与 Flutter
/// `TextSelection` 一致）；`quote` 是原文校验；`prefix`/`suffix` 是选区前后
/// 各 ≤32 码元的上下文，用于原文变化后消歧重找。
class TextAnnotation {
  const TextAnnotation({
    required this.id,
    required this.documentId,
    required this.start,
    required this.end,
    required this.quote,
    required this.prefix,
    required this.suffix,
    this.question,
    this.answerId,
    this.state = AnnotationState.active,
  });

  final String id;
  final String documentId;
  final int start;
  final int end;
  final String quote;
  final String prefix;
  final String suffix;

  /// 用户问题；null/空 = 纯高亮（不进批问）。
  final String? question;

  /// 回填答案的 id（对应某个 [AnnotationAnswer.id]）。
  final String? answerId;

  final AnnotationState state;

  bool get hasQuestion => question != null && question!.trim().isNotEmpty;
  bool get isActive => state == AnnotationState.active;

  /// 从选区创建标注：自动截取 quote 与 ≤32 的 prefix/suffix。
  static TextAnnotation create({
    required String id,
    required String documentId,
    required String documentText,
    required int start,
    required int end,
    String? question,
  }) {
    final len = documentText.length;
    final s = start.clamp(0, len);
    final e = end.clamp(0, len);
    if (e <= s) {
      throw ArgumentError('标注选区为空：start=$start end=$end');
    }
    final normalizedQuestion = question?.trim();
    return TextAnnotation(
      id: id,
      documentId: documentId,
      start: s,
      end: e,
      quote: documentText.substring(s, e),
      prefix: documentText.substring(math.max(0, s - annotationContextLimit), s),
      suffix: documentText.substring(
        e,
        math.min(len, e + annotationContextLimit),
      ),
      question: (normalizedQuestion == null || normalizedQuestion.isEmpty)
          ? null
          : normalizedQuestion,
      state: AnnotationState.active,
    );
  }

  TextAnnotation copyWith({
    int? start,
    int? end,
    String? quote,
    String? prefix,
    String? suffix,
    String? question,
    String? answerId,
    AnnotationState? state,
  }) {
    return TextAnnotation(
      id: id,
      documentId: documentId,
      start: start ?? this.start,
      end: end ?? this.end,
      quote: quote ?? this.quote,
      prefix: prefix ?? this.prefix,
      suffix: suffix ?? this.suffix,
      question: question ?? this.question,
      answerId: answerId ?? this.answerId,
      state: state ?? this.state,
    );
  }

  /// 回填答案 id（保留其余字段）。
  TextAnnotation withAnswer(String newAnswerId) => TextAnnotation(
    id: id,
    documentId: documentId,
    start: start,
    end: end,
    quote: quote,
    prefix: prefix,
    suffix: suffix,
    question: question,
    answerId: newAnswerId,
    state: state,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'documentId': documentId,
    'anchorVersion': annotationAnchorVersion,
    'start': start,
    'end': end,
    'quote': quote,
    'prefix': prefix,
    'suffix': suffix,
    'question': question,
    'answerId': answerId,
    'state': state.name,
  };

  /// 解析新格式（范围锚定）标注；旧块模型条目返回 null，由
  /// [AnnotationMigration.fromLegacyJson] 迁移。兼容读取旧键 `messageId`。
  static TextAnnotation? fromJson(Object? raw) {
    if (raw is! Map) return null;
    if (raw['blockId'] is String &&
        raw['anchorVersion'] != annotationAnchorVersion) {
      return null;
    }
    final id = raw['id'];
    final documentId = raw['documentId'] ?? raw['messageId'];
    final start = raw['start'];
    final end = raw['end'];
    final quote = raw['quote'];
    if (id is! String ||
        documentId is! String ||
        start is! int ||
        end is! int ||
        quote is! String) {
      return null;
    }
    final prefix = raw['prefix'];
    final suffix = raw['suffix'];
    final question = raw['question'];
    final answerId = raw['answerId'];
    final stateName = raw['state'];
    final state =
        AnnotationState.values.where((s) => s.name == stateName).firstOrNull ??
        AnnotationState.active;
    return TextAnnotation(
      id: id,
      documentId: documentId,
      start: start,
      end: end,
      quote: quote,
      prefix: prefix is String ? _tail(prefix, annotationContextLimit) : '',
      suffix: suffix is String
          ? suffix.substring(0, math.min(suffix.length, annotationContextLimit))
          : '',
      question: question is String && question.trim().isNotEmpty
          ? question
          : null,
      answerId: answerId is String ? answerId : null,
      state: state,
    );
  }

  static String _tail(String value, int max) =>
      value.length <= max ? value : value.substring(value.length - max);
}

/// 标注锚定级联（基于整段文本的字符范围）：
///
/// 1. 偏移 + quote 校验：`[start, end)` 处的文本等于 `quote` → 保持/恢复
///    `active`（原偏移）；
/// 2. 全文 `quote + prefix/suffix` 消歧重找：收集所有 quote 出现位置，
///    按前后文匹配长度打分；最高分**唯一** → 重锚并更新偏移/上下文为 `active`；
///    并列最高分（歧义）→ `orphan`（宁可不定位也不错锚）；
/// 3. 找不到 quote 或文本为空 → `orphan`（保留原字段，收进「未定位标注」）。
abstract final class AnnotationAnchor {
  static TextAnnotation anchor({
    required TextAnnotation annotation,
    required String text,
  }) {
    if (text.isEmpty || annotation.quote.isEmpty) {
      return annotation.copyWith(state: AnnotationState.orphan);
    }

    // 1. 偏移 + quote 校验。
    if (annotation.start >= 0 &&
        annotation.end > annotation.start &&
        annotation.end <= text.length &&
        text.substring(annotation.start, annotation.end) == annotation.quote) {
      return annotation.copyWith(state: AnnotationState.active);
    }

    // 2. quote + prefix/suffix 消歧重找。
    final candidates = <_Candidate>[];
    var from = 0;
    while (from <= text.length - annotation.quote.length) {
      final index = text.indexOf(annotation.quote, from);
      if (index < 0) break;
      candidates.add(
        _Candidate(
          start: index,
          end: index + annotation.quote.length,
          score: _score(text, index, annotation),
        ),
      );
      from = index + 1;
    }
    if (candidates.isEmpty) {
      return annotation.copyWith(state: AnnotationState.orphan);
    }
    candidates.sort((a, b) => b.score.compareTo(a.score));
    final best = candidates.first;
    if (candidates.length > 1 && candidates[1].score == best.score) {
      // 同分歧义：不错锚。
      return annotation.copyWith(state: AnnotationState.orphan);
    }
    return annotation.copyWith(
      start: best.start,
      end: best.end,
      prefix: text.substring(
        math.max(0, best.start - annotationContextLimit),
        best.start,
      ),
      suffix: text.substring(
        best.end,
        math.min(text.length, best.end + annotationContextLimit),
      ),
      state: AnnotationState.active,
    );
  }

  /// 对同一文档全部标注跑一遍级联。
  static List<TextAnnotation> anchorAll(
    List<TextAnnotation> annotations,
    String text,
  ) {
    return [
      for (final annotation in annotations)
        anchor(annotation: annotation, text: text),
    ];
  }

  /// 前后文匹配长度：prefix 从末尾往前比、suffix 从开头往后比，各最多 32。
  static int _score(String text, int start, TextAnnotation annotation) {
    var score = 0;
    final prefixLen = math.min(
      annotation.prefix.length,
      math.min(annotationContextLimit, start),
    );
    for (var k = 1; k <= prefixLen; k++) {
      if (text.codeUnitAt(start - k) ==
          annotation.prefix.codeUnitAt(annotation.prefix.length - k)) {
        score++;
      } else {
        break;
      }
    }
    final end = start + annotation.quote.length;
    final suffixLen = math.min(
      annotation.suffix.length,
      math.min(annotationContextLimit, text.length - end),
    );
    for (var k = 0; k < suffixLen; k++) {
      if (text.codeUnitAt(end + k) == annotation.suffix.codeUnitAt(k)) {
        score++;
      } else {
        break;
      }
    }
    return score;
  }
}

/// 旧块模型标注（带 `blockId`、偏移相对单块 `plainText`）→ 连续文本范围标注。
///
/// 不丢已有标注：能定位的迁移为 `active` 的整段文本偏移；原文已变化/歧义/块
/// 不存在则保留 quote/问题/答案并标 `orphan`，收进「未定位标注」。
abstract final class AnnotationMigration {
  static TextAnnotation? fromLegacyJson(
    Object? raw, {
    required RichDocument document,
  }) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final documentId = raw['documentId'] ?? raw['messageId'];
    final blockId = raw['blockId'];
    final start = raw['start'];
    final end = raw['end'];
    final quote = raw['quote'];
    if (id is! String ||
        documentId is! String ||
        blockId is! String ||
        start is! int ||
        end is! int ||
        quote is! String) {
      return null;
    }
    final prefixRaw = raw['prefix'];
    final suffixRaw = raw['suffix'];
    final prefix = prefixRaw is String
        ? _tail(prefixRaw, annotationContextLimit)
        : '';
    final suffix = suffixRaw is String
        ? suffixRaw.substring(
            0,
            math.min(suffixRaw.length, annotationContextLimit),
          )
        : '';
    final questionRaw = raw['question'];
    final question = questionRaw is String && questionRaw.trim().isNotEmpty
        ? questionRaw
        : null;
    final answerId = raw['answerId'] is String ? raw['answerId'] as String : null;

    // 1. 旧块 id 映射到连续文档中的块（块正文起点已跳过项目符号）。
    final text = document.plainText;
    final block = document.blocks.where((b) => b.id == blockId).firstOrNull;
    if (block != null && text.isNotEmpty) {
      final docStart = block.start + start;
      final docEnd = block.start + end;
      if (docStart >= block.start &&
          docEnd <= block.end &&
          docEnd > docStart &&
          docEnd <= text.length &&
          text.substring(docStart, docEnd) == quote) {
        return TextAnnotation(
          id: id,
          documentId: documentId,
          start: docStart,
          end: docEnd,
          quote: quote,
          prefix: text.substring(
            math.max(0, docStart - annotationContextLimit),
            docStart,
          ),
          suffix: text.substring(
            docEnd,
            math.min(text.length, docEnd + annotationContextLimit),
          ),
          question: question,
          answerId: answerId,
          state: AnnotationState.active,
        );
      }
    }

    // 2. 块不存在 / 偏移漂移 / 原文变了：用 quote + 上下文在整段文本里
    //    按锚定级联重找（start=-1 跳过偏移精确分支）。
    final candidate = TextAnnotation(
      id: id,
      documentId: documentId,
      start: -1,
      end: -1,
      quote: quote,
      prefix: prefix,
      suffix: suffix,
      question: question,
      answerId: answerId,
    );
    final anchored = AnnotationAnchor.anchor(
      annotation: candidate,
      text: text,
    );
    if (anchored.isActive) return anchored;

    // 3. 失配：保留旧 quote/问题/答案，标 orphan（不静默丢）。
    return TextAnnotation(
      id: id,
      documentId: documentId,
      start: -1,
      end: -1,
      quote: quote,
      prefix: prefix,
      suffix: suffix,
      question: question,
      answerId: answerId,
      state: AnnotationState.orphan,
    );
  }

  static String _tail(String value, int max) =>
      value.length <= max ? value : value.substring(value.length - max);
}

/// 序号转圆圈数字：1–20 用 ①..⑳，21–35 用 ㉑..㉟，36–50 用 ㊱..㊿，
/// 之后退回 `(n)`。只用于纯文本导出 / 文案；界面徽章请用组件。
String circledNumber(int number) {
  if (number >= 1 && number <= 20) {
    return String.fromCharCode(0x2460 + number - 1);
  }
  if (number >= 21 && number <= 35) {
    return String.fromCharCode(0x3251 + number - 21);
  }
  if (number >= 36 && number <= 50) {
    return String.fromCharCode(0x32B1 + number - 36);
  }
  return '($number)';
}

class _Candidate {
  const _Candidate({
    required this.start,
    required this.end,
    required this.score,
  });

  final int start;
  final int end;
  final int score;
}
