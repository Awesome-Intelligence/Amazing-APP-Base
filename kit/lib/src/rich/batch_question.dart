import 'dart:convert';

import 'rich_annotation.dart';

/// 批问解析结果。
class BatchParseResult {
  const BatchParseResult({
    required this.answersByAnnotationId,
    required this.missingIds,
    required this.ignoredExtra,
  });

  /// annotationId → 答案文本（只含有效回填项）。
  final Map<String, String> answersByAnnotationId;

  /// 没拿到答案的标注 id（按请求顺序）。
  final List<String> missingIds;

  /// 响应里多出来、对不上任何标注的条目数（容错忽略）。
  final int ignoredExtra;
}

/// 多标注批问契约（runtime 没有结构化输出约束，走提示词约定 + 自解析）：
///
/// - 请求：把同一文档内全部「active 且有非空问题」的标注按序号 1..N 列表，
///   每条带 `annotationId`、原文片段与问题，要求模型**只返回 JSON 数组**
///   `[{"annotationId":"...","answer":"..."}]`；
/// - 解析：优先 JSON（容忍 ```json 围栏 / 前后多余文字 / `answers` 包装 /
///   `id`/`index` 别名），失败则回退按序号逐条（`1. ...` / `[1] ...` /
///   `【1】...` / `①...`）的纯文本；缺条保留未回填、多条忽略并计数。
abstract final class BatchQuestionContract {
  /// 批问上下文里原文最多带多少字符（超出截断并提示，问题/片段不截断）。
  static const int maxAnswerContextChars = 6000;

  /// 挑出可进批问的标注：active 且有非空问题（纯高亮不进、orphan 不进）。
  /// 调用方按显示序号排好序传入。
  static List<TextAnnotation> candidates(Iterable<TextAnnotation> annotations) =>
      [
        for (final a in annotations)
          if (a.isActive && a.hasQuestion) a,
      ];

  /// 组装单次批问请求文本（按传入顺序编号 1..N）。
  static String buildPrompt({
    required String answerText,
    required List<TextAnnotation> annotations,
  }) {
    final context = answerText.length > maxAnswerContextChars
        ? '${answerText.substring(0, maxAnswerContextChars)}\n（原文过长，以下仅节选前 $maxAnswerContextChars 字）'
        : answerText;
    final buffer = StringBuffer()
      ..writeln('下面是一段 AI 回答，用户对其中若干片段提出了问题。')
      ..writeln('请按序号逐条回答，只返回一个 JSON 数组，不要输出其他内容。')
      ..writeln('数组每一项格式：{"annotationId":"标注id","answer":"回答文本"}。')
      ..writeln()
      ..writeln('【原文】')
      ..writeln(context)
      ..writeln()
      ..writeln('【标注问题】');
    for (var i = 0; i < annotations.length; i++) {
      final a = annotations[i];
      buffer
        ..writeln('${i + 1}. annotationId=${a.id}')
        ..writeln('   片段：「${a.quote}」')
        ..writeln('   问题：${a.question}');
    }
    return buffer.toString().trimRight();
  }

  /// 解析模型响应并映射回标注；容错缺条/多条/坏格式。
  static BatchParseResult parse(
    String response,
    List<TextAnnotation> annotations,
  ) {
    final idToAnnotation = {for (final a in annotations) a.id: a};
    final rawAnswers = <String, String>{};
    var extra = 0;

    var parsedJson = _tryParseJson(response);
    if (parsedJson != null) {
      final entries = _jsonEntries(parsedJson).whereType<Map>().toList();
      if (entries.isEmpty) {
        // 能解析成 JSON 但形状不是条目（例如文本开头的 `[1]` 编号）：
        // 交给下面的序号纯文本回退，避免误吞合法编号段落。
        parsedJson = null;
      } else {
        for (final entry in entries) {
          final mapped = _mapJsonEntry(entry, annotations, idToAnnotation);
          if (mapped == null) {
            extra++;
          } else if (mapped.answer.isNotEmpty) {
            rawAnswers[mapped.annotationId] = mapped.answer;
          }
        }
      }
    }
    if (parsedJson == null) {
      final numbered = _parseNumbered(response);
      if (numbered.isNotEmpty) {
        for (final entry in numbered.entries) {
          final index = entry.key;
          if (index < 1 || index > annotations.length) {
            extra++;
            continue;
          }
          final answer = entry.value.trim();
          if (answer.isNotEmpty) {
            rawAnswers[annotations[index - 1].id] = answer;
          }
        }
      }
    }

    final answers = <String, String>{};
    final missing = <String>[];
    for (final a in annotations) {
      final answer = rawAnswers[a.id];
      if (answer != null && answer.trim().isNotEmpty) {
        answers[a.id] = answer.trim();
      } else {
        missing.add(a.id);
      }
    }
    return BatchParseResult(
      answersByAnnotationId: answers,
      missingIds: missing,
      ignoredExtra: extra,
    );
  }

  /// 尝试从响应里提取 JSON 值（整段 / 去掉 ``` 围栏 / 截取首尾括号）。
  static Object? _tryParseJson(String response) {
    final trimmed = response.trim();
    if (trimmed.isEmpty) return null;
    final direct = _decode(trimmed);
    if (direct != null) return direct;

    final fence = RegExp(r'```(?:json)?\s*([\s\S]*?)```').firstMatch(trimmed);
    if (fence != null) {
      final inner = _decode(fence.group(1)!.trim());
      if (inner != null) return inner;
    }

    // 前后带说明文字：截取最外层 [ ... ] 或 { ... }。
    for (final pair in const [('[', ']'), ('{', '}')]) {
      final start = trimmed.indexOf(pair.$1);
      final end = trimmed.lastIndexOf(pair.$2);
      if (start >= 0 && end > start) {
        final sliced = _decode(trimmed.substring(start, end + 1));
        if (sliced != null) return sliced;
      }
    }
    return null;
  }

  static Object? _decode(String text) {
    try {
      return jsonDecode(text);
    } catch (_) {
      return null;
    }
  }

  /// JSON 顶层可以是数组，或 `{"answers": [...]}` / `{"items": [...]}` 包装。
  static List<Object?> _jsonEntries(Object? json) {
    if (json is List) return json;
    if (json is Map) {
      for (final key in const ['answers', 'items', 'results']) {
        final value = json[key];
        if (value is List) return value;
      }
      return [json];
    }
    return const [];
  }

  static _MappedAnswer? _mapJsonEntry(
    Object? entry,
    List<TextAnnotation> annotations,
    Map<String, TextAnnotation> idToAnnotation,
  ) {
    if (entry is! Map) return null;
    var answer = entry['answer'] ?? entry['text'] ?? entry['回答'];
    final id = entry['annotationId'] ?? entry['id'] ?? entry['标注id'];
    final indexRaw =
        entry['index'] ?? entry['number'] ?? entry['序号'] ?? entry['no'];
    String? annotationId;
    if (id is String && idToAnnotation.containsKey(id)) {
      annotationId = id;
    } else if (indexRaw is int) {
      final idx = indexRaw;
      if (idx >= 1 && idx <= annotations.length) {
        annotationId = annotations[idx - 1].id;
      }
    } else if (indexRaw is String) {
      final parsedIndex = int.tryParse(indexRaw.trim());
      if (parsedIndex != null &&
          parsedIndex >= 1 &&
          parsedIndex <= annotations.length) {
        annotationId = annotations[parsedIndex - 1].id;
      }
    } else if (id is String) {
      // annotationId 写法但不在本次请求里 → 多余条目。
      return null;
    }
    if (annotationId == null) return null;
    if (answer is! String) answer = answer?.toString() ?? '';
    return _MappedAnswer(annotationId, answer);
  }

  /// 纯文本回退：按行识别 `1.` / `[1]` / `【1】` / `①` 开头的编号段落，
  /// 后续非编号行并入上一条答案。
  static Map<int, String> _parseNumbered(String response) {
    final result = <int, String>{};
    int? current;
    final buffer = StringBuffer();
    void flush() {
      final index = current;
      if (index != null) {
        final text = buffer.toString().trim();
        if (text.isNotEmpty) result[index] = text;
      }
      buffer.clear();
    }

    final linePattern = RegExp(
      r'^\s*(?:\[(\d+)\]|【(\d+)】|(\d+)\s*[.、:：)）]|([①②③④⑤⑥⑦⑧⑨⑩⑪⑫⑬⑭⑮⑯⑰⑱⑲⑳]))\s*(.*)$',
    );
    for (final line in response.replaceAll('\r\n', '\n').split('\n')) {
      final match = linePattern.firstMatch(line);
      if (match != null) {
        flush();
        final raw =
            match.group(1) ??
            match.group(2) ??
            match.group(3) ??
            _circledToNumber(match.group(4)!);
        current = int.tryParse(raw);
        buffer.write(match.group(5) ?? '');
      } else if (current != null) {
        buffer
          ..writeln()
          ..write(line);
      }
    }
    flush();
    return result;
  }

  static String _circledToNumber(String circled) =>
      '${circled.runes.first - 0x2460 + 1}';
}

class _MappedAnswer {
  const _MappedAnswer(this.annotationId, this.answer);
  final String annotationId;
  final String answer;
}
