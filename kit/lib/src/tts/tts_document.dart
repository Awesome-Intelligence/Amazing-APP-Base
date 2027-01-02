/// 朗读文档与切句契约（纯 Dart）。
///
/// 把一篇文稿切成「逐句数组」，每句带：
/// - 朗读文本 [TtsSentence.text]（经 `TtsTextNormalizer` 规范化）与显示文本
///   [TtsSentence.displayText]（原文，一字不改）；
/// - 原文 UTF-16 范围 [start]/[end]（映射回原文不丢字，`reconstructSource`
///   拼接可还原原文）；
/// - 段落序号 [paragraphIndex]（用于句间/段落停顿层次）；
/// - 预计时长（`TtsDuration` 按字数估算）。
///
/// 切句规则：`。！？!?` 与换行切句；单句超过 [defaultSoftSentenceLimit]（约
/// 100 字）时在 `，；：,;:` 再拆；再不行才硬切（不拆代理对）。
library;

import 'tts_text_normalizer.dart';
import 'tts_types.dart';

/// 朗读文档里的一句。
class TtsSentence {
  const TtsSentence({
    required this.index,
    required this.text,
    required this.displayText,
    required this.start,
    required this.end,
    required this.paragraphIndex,
    this.estimatedDurationMs = 0,
  });

  /// 文档内顺序下标（从 0 起）。
  final int index;

  /// 朗读文本（交给 TTS；规范化后的口语读法）。
  final String text;

  /// 显示文本（原文子串，`sourceText.substring(start, end)`）。
  final String displayText;

  /// 原文 UTF-16 起始偏移（含）。
  final int start;

  /// 原文 UTF-16 结束偏移（不含）。
  final int end;

  /// 段落序号（从 0 起；换行开启新段落）。
  final int paragraphIndex;

  /// 预计朗读时长（毫秒，1× 名义语速估算）。
  final int estimatedDurationMs;

  int get length => end - start;

  TtsSentence copyWith({int? index, int? estimatedDurationMs}) => TtsSentence(
    index: index ?? this.index,
    text: text,
    displayText: displayText,
    start: start,
    end: end,
    paragraphIndex: paragraphIndex,
    estimatedDurationMs: estimatedDurationMs ?? this.estimatedDurationMs,
  );

  @override
  String toString() =>
      'TtsSentence(#$index p$paragraphIndex [$start,$end) "$displayText")';
}

/// 播放停顿声明：句间与段落之间的静默时长（补停顿层次）。
class TtsPlaybackOptions {
  const TtsPlaybackOptions({
    this.sentenceGap = const Duration(milliseconds: 160),
    this.paragraphGap = const Duration(milliseconds: 420),
  });

  final Duration sentenceGap;

  /// 段落到下一段之间的停顿（比句间更长，形成层次）。
  final Duration paragraphGap;

  /// [sentence] 播完到下一句 [next] 之间应插入的静默毫秒；最后一句为 0。
  int postDelayMsFor(TtsSentence sentence, TtsSentence? next) {
    if (next == null) return 0;
    final gap = next.paragraphIndex != sentence.paragraphIndex
        ? paragraphGap
        : sentenceGap;
    return gap.isNegative ? 0 : gap.inMilliseconds;
  }
}

/// 文档内容哈希（FNV-1a 32 位，纯 Dart 确定性；进度记忆用）。
abstract final class TtsContentHash {
  static String compute(String text) {
    var hash = 0x811c9dc5;
    for (final unit in text.codeUnits) {
      hash ^= unit & 0xff;
      hash = (hash * 0x01000193) & 0xffffffff;
      hash ^= (unit >> 8) & 0xff;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }
}

/// 切好的朗读文档。
class TtsDocument {
  const TtsDocument({
    required this.id,
    required this.sourceText,
    required this.sentences,
    required this.contentHash,
    this.title,
    this.languageTag = 'zh-CN',
  });

  /// 文档标识（如节目 id / 回答 id）。
  final String id;

  /// 标题（Now Playing / 诊断用）。
  final String? title;

  /// 原始显示文本。
  final String sourceText;

  /// 逐句数组（顺序与原文一致）。
  final List<TtsSentence> sentences;

  /// [sourceText] 的内容哈希（`TtsProgress` 校验用）。
  final String contentHash;

  /// 朗读语言（BCP-47）。
  final String languageTag;

  /// 按切句规则 + 规范化把原文切成文档。
  factory TtsDocument.fromText({
    required String id,
    required String text,
    String? title,
    int softSentenceLimit = TtsSegmenter.defaultSoftSentenceLimit,
    bool normalize = true,
    String languageTag = 'zh-CN',
    TtsTextNormalizer normalizer = const TtsTextNormalizer(),
    TtsRate rate = TtsRate.x100,
  }) {
    final sentences = TtsSegmenter.segment(
      text,
      softSentenceLimit: softSentenceLimit,
      normalize: normalize,
      languageTag: languageTag,
      normalizer: normalizer,
      rate: rate,
    );
    return TtsDocument(
      id: id,
      title: title,
      sourceText: text,
      sentences: List<TtsSentence>.unmodifiable(sentences),
      contentHash: TtsContentHash.compute(text),
      languageTag: languageTag,
    );
  }

  bool get isEmpty => sentences.isEmpty;

  int get length => sentences.length;

  int get estimatedDurationMs =>
      sentences.fold<int>(0, (sum, s) => sum + s.estimatedDurationMs);

  /// 每句的累计起始偏移（毫秒，不含句间延迟；Now Playing elapsed / 进度条
  /// 与 `changePlaybackPosition` 定位用）。
  List<int> get sentenceStartOffsetsMs {
    final out = <int>[];
    var cursor = 0;
    for (final sentence in sentences) {
      out.add(cursor);
      cursor += sentence.estimatedDurationMs;
    }
    return out;
  }

  /// 把各句原文范围拼回去，必须严格等于 [sourceText]（不丢字/不重字）。
  String reconstructSource() {
    if (sentences.isEmpty) return sourceText;
    final buffer = StringBuffer();
    var cursor = 0;
    for (final sentence in sentences) {
      final start = sentence.start.clamp(cursor, sourceText.length);
      final end = sentence.end.clamp(start, sourceText.length);
      buffer.write(sourceText.substring(cursor, start));
      buffer.write(sourceText.substring(start, end));
      cursor = end;
    }
    buffer.write(sourceText.substring(cursor));
    return buffer.toString();
  }

  /// 每句 [displayText] 是否都等于原文对应切片（range 自检）。
  bool get rangesMatchDisplay {
    for (final sentence in sentences) {
      if (sentence.start < 0 ||
          sentence.end > sourceText.length ||
          sentence.end < sentence.start) {
        return false;
      }
      if (sourceText.substring(sentence.start, sentence.end) !=
          sentence.displayText) {
        return false;
      }
    }
    return true;
  }
}

/// 切句器：原文 → 逐句数组（带 UTF-16 range / 段落 / 规范化朗读文本）。
abstract final class TtsSegmenter {
  /// 单句软上限（UTF-16 码元，约 100 字）；超过则在软标点再拆。
  static const int defaultSoftSentenceLimit = 100;

  static const Set<String> _terminalMarks = {'。', '！', '？', '!', '?'};
  static const Set<String> _closingMarks = {
    '”', '’', '」', '』', '）', ')', '》', '〉', '】', ']', '"', "'",
  };
  static const Set<String> _softBreakMarks = {'，', '；', '：', ',', ';', ':'};

  static List<TtsSentence> segment(
    String text, {
    int softSentenceLimit = defaultSoftSentenceLimit,
    bool normalize = true,
    String languageTag = 'zh-CN',
    TtsTextNormalizer normalizer = const TtsTextNormalizer(),
    TtsRate rate = TtsRate.x100,
  }) {
    final limit = softSentenceLimit < 1 ? 1 : softSentenceLimit;
    if (text.trim().isEmpty) return const <TtsSentence>[];

    // 1) 先按换行切段落（连续换行算同一处分隔，空段落不占段号）。
    final rawRanges = <({int start, int end, int paragraph})>[];
    var paragraphIndex = 0;
    var cursor = 0;
    while (cursor < text.length) {
      var newline = cursor;
      while (newline < text.length && !_isNewline(text.codeUnitAt(newline))) {
        newline++;
      }
      final trimmed = _trimRange(text, cursor, newline);
      if (trimmed != null) {
        rawRanges.add((
          start: trimmed.start,
          end: trimmed.end,
          paragraph: paragraphIndex,
        ));
        paragraphIndex++;
      }
      cursor = newline;
      while (cursor < text.length && _isNewline(text.codeUnitAt(cursor))) {
        cursor++;
      }
    }

    // 2) 段内按句末标点切句。
    final sentenceRanges = <({int start, int end, int paragraph})>[];
    for (final paragraph in rawRanges) {
      var start = paragraph.start;
      var i = paragraph.start;
      while (i < paragraph.end) {
        final ch = String.fromCharCode(text.codeUnitAt(i));
        if (_terminalMarks.contains(ch)) {
          var end = i + 1;
          // 连续的句末标点（！！ / ？！）与紧跟的后引号/括号并进同一句。
          while (end < paragraph.end) {
            final next = String.fromCharCode(text.codeUnitAt(end));
            if (_terminalMarks.contains(next) ||
                _closingMarks.contains(next)) {
              end++;
            } else {
              break;
            }
          }
          final trimmed = _trimRange(text, start, end);
          if (trimmed != null) {
            sentenceRanges.add((
              start: trimmed.start,
              end: trimmed.end,
              paragraph: paragraph.paragraph,
            ));
          }
          start = end;
          i = end;
          continue;
        }
        i++;
      }
      final tail = _trimRange(text, start, paragraph.end);
      if (tail != null) {
        sentenceRanges.add((
          start: tail.start,
          end: tail.end,
          paragraph: paragraph.paragraph,
        ));
      }
    }

    // 3) 单句超长在软标点再拆（再不济硬切，不拆代理对）。
    final pieces = <({int start, int end, int paragraph})>[];
    for (final range in sentenceRanges) {
      final parts = range.end - range.start > limit
          ? _splitLong(text, range.start, range.end, limit)
          : <({int start, int end})>[
              (start: range.start, end: range.end),
            ];
      for (final part in parts) {
        pieces.add((
          start: part.start,
          end: part.end,
          paragraph: range.paragraph,
        ));
      }
    }

    // 4) 组装 TtsSentence：显示文本取原文切片，朗读文本走规范化。
    final out = <TtsSentence>[];
    for (final piece in pieces) {
      final display = text.substring(piece.start, piece.end);
      final spoken = normalize
          ? normalizer.normalize(display, languageTag: languageTag).spokenText
          : display;
      if (spoken.trim().isEmpty) continue;
      out.add(
        TtsSentence(
          index: out.length,
          text: spoken,
          displayText: display,
          start: piece.start,
          end: piece.end,
          paragraphIndex: piece.paragraph,
          estimatedDurationMs: TtsDuration.estimateMs(spoken, rate: rate),
        ),
      );
    }
    return out;
  }

  static List<({int start, int end})> _splitLong(
    String text,
    int start,
    int end,
    int limit,
  ) {
    final parts = <({int start, int end})>[];
    var cursor = start;
    while (end - cursor > limit) {
      final windowEnd = cursor + limit;
      var cut = -1;
      // 在窗口内找最后一个软标点，切在标点后面。
      for (var i = windowEnd - 1; i > cursor; i--) {
        final ch = String.fromCharCode(text.codeUnitAt(i));
        if (_softBreakMarks.contains(ch)) {
          cut = i + 1;
          break;
        }
      }
      if (cut <= cursor) {
        cut = windowEnd;
        // 不把 UTF-16 代理对拆成两半。
        if (_isHighSurrogate(text.codeUnitAt(cut - 1)) &&
            cut < text.length &&
            _isLowSurrogate(text.codeUnitAt(cut))) {
          cut--;
        }
        if (cut <= cursor) cut = cursor + 1;
      }
      final trimmed = _trimRange(text, cursor, cut);
      if (trimmed != null) {
        parts.add((start: trimmed.start, end: trimmed.end));
      }
      cursor = cut;
    }
    final tail = _trimRange(text, cursor, end);
    if (tail != null) parts.add((start: tail.start, end: tail.end));
    return parts;
  }

  static ({int start, int end})? _trimRange(String text, int start, int end) {
    var s = start;
    var e = end;
    while (s < e && _isWhitespace(text.codeUnitAt(s))) {
      s++;
    }
    while (e > s && _isWhitespace(text.codeUnitAt(e - 1))) {
      e--;
    }
    if (s >= e) return null;
    return (start: s, end: e);
  }

  static bool _isWhitespace(int unit) =>
      unit == 0x20 ||
      unit == 0x09 ||
      unit == 0x0a ||
      unit == 0x0d ||
      unit == 0x3000 ||
      unit == 0x00a0;

  static bool _isNewline(int unit) =>
      unit == 0x0a || unit == 0x0d || unit == 0x2028 || unit == 0x2029;

  static bool _isHighSurrogate(int unit) => unit >= 0xD800 && unit <= 0xDBFF;

  static bool _isLowSurrogate(int unit) => unit >= 0xDC00 && unit <= 0xDFFF;
}
