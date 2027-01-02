/// 播客脚本契约（纯 Dart，底座可复用资产）。
///
/// 数据模型：节目（id/主题/时长档/深度档/创建时间/状态）+ 逐句数组
/// （说话人：MVP 单人 `host`，字段预留双人；文本；预计时长）。
/// 模型输出（LLM JSON）不合规时按 `PodcastScriptCodec.parseModelOutput`
/// 的修复/拒绝口径处理：**拒绝只给文案键，不把原始报错抛给用户**。
library;

import 'dart:convert';

import '../tts/tts_document.dart';
import '../tts/tts_text_normalizer.dart';
import '../tts/tts_types.dart';

/// 时长档：5 / 10 / 15 分钟（目标字数由 `TtsDuration` 反推）。
enum PodcastDurationTier {
  five(5),
  ten(10),
  fifteen(15);

  const PodcastDurationTier(this.minutes);

  final int minutes;

  /// prompt 用目标字数（取整到百位）：5→1300、10→2600、15→3900。
  int get targetChars => TtsDuration.targetCharsForMinutes(minutes);

  /// 按 0.228 秒/字公式反推的确切字数：1316 / 2632 / 3947。
  int get exactChars => TtsDuration.charsForMinutes(minutes);

  int get targetDurationMs => minutes * 60 * 1000;

  static PodcastDurationTier? tryParse(Object? raw) {
    if (raw is PodcastDurationTier) return raw;
    if (raw is num) {
      for (final t in PodcastDurationTier.values) {
        if (t.minutes == raw.toInt()) return t;
      }
      return null;
    }
    if (raw is String) {
      final text = raw.trim().toLowerCase();
      for (final t in PodcastDurationTier.values) {
        if (t.name.toLowerCase() == text ||
            '${t.minutes}' == text ||
            '${t.minutes}min' == text ||
            '${t.minutes}分钟' == text ||
            '${t.minutes}m' == text) {
          return t;
        }
      }
    }
    return null;
  }
}

/// 深度档：入门 / 进阶。
enum PodcastDepth {
  intro,
  advanced;

  static PodcastDepth? tryParse(Object? raw) {
    if (raw is PodcastDepth) return raw;
    if (raw is! String) return null;
    switch (raw.trim().toLowerCase()) {
      case 'intro':
      case 'beginner':
      case '入门':
      case '基础':
        return PodcastDepth.intro;
      case 'advanced':
      case 'expert':
      case '进阶':
      case '深入':
        return PodcastDepth.advanced;
      default:
        return null;
    }
  }
}

/// 节目状态。
enum PodcastStatus {
  draft,
  generating,
  ready,
  failed;

  static PodcastStatus? tryParse(Object? raw) {
    if (raw is PodcastStatus) return raw;
    if (raw is! String) return null;
    for (final s in PodcastStatus.values) {
      if (s.name == raw.trim().toLowerCase()) return s;
    }
    return null;
  }
}

/// 脚本里的一句话。
class PodcastSentence {
  const PodcastSentence({
    this.speaker = 'host',
    required this.text,
    this.estimatedDurationMs = 0,
    this.paragraphIndex = 0,
  });

  /// 说话人 id（MVP 仅单人 `host`；字段预留双人播客）。
  final String speaker;

  /// 文稿文本（显示用；朗读时再经 `TtsTextNormalizer` 规范化）。
  final String text;

  /// 预计朗读时长（毫秒，1× 名义语速）。
  final int estimatedDurationMs;

  /// 段落序号（可选；默认 0，全部同一段只吃句间延迟）。
  final int paragraphIndex;

  PodcastSentence copyWith({
    String? speaker,
    String? text,
    int? estimatedDurationMs,
    int? paragraphIndex,
  }) => PodcastSentence(
    speaker: speaker ?? this.speaker,
    text: text ?? this.text,
    estimatedDurationMs: estimatedDurationMs ?? this.estimatedDurationMs,
    paragraphIndex: paragraphIndex ?? this.paragraphIndex,
  );

  Map<String, Object?> toJson() => {
    'speaker': speaker,
    'text': text,
    'estimatedDurationMs': estimatedDurationMs,
    if (paragraphIndex != 0) 'paragraphIndex': paragraphIndex,
  };

  static PodcastSentence? fromJson(Object? raw) {
    if (raw is String) {
      final text = raw.trim();
      if (text.isEmpty) return null;
      return PodcastSentence(
        text: text,
        estimatedDurationMs: TtsDuration.estimateMs(text),
      );
    }
    if (raw is! Map) return null;
    final textRaw = raw['text'] ?? raw['content'] ?? raw['sentence'];
    if (textRaw is! String || textRaw.trim().isEmpty) return null;
    final text = textRaw.trim();
    final duration = raw['estimatedDurationMs'];
    final paragraph = raw['paragraphIndex'];
    final speakerRaw = raw['speaker'];
    return PodcastSentence(
      speaker: speakerRaw is String && speakerRaw.trim().isNotEmpty
          ? speakerRaw.trim()
          : 'host',
      text: text,
      estimatedDurationMs: duration is num && duration > 0
          ? duration.toInt()
          : TtsDuration.estimateMs(text),
      paragraphIndex: paragraph is num && paragraph >= 0
          ? paragraph.toInt()
          : 0,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PodcastSentence &&
      other.speaker == speaker &&
      other.text == text &&
      other.estimatedDurationMs == estimatedDurationMs &&
      other.paragraphIndex == paragraphIndex;

  @override
  int get hashCode =>
      Object.hash(speaker, text, estimatedDurationMs, paragraphIndex);

  @override
  String toString() =>
      'PodcastSentence($speaker, ${estimatedDurationMs}ms, "$text")';
}

/// 一期播客节目（含脚本逐句）。
class PodcastEpisode {
  const PodcastEpisode({
    required this.id,
    required this.topic,
    required this.durationTier,
    required this.depth,
    required this.createdAt,
    required this.status,
    required this.sentences,
    this.title,
  });

  final String id;
  final String topic;
  final String? title;
  final PodcastDurationTier durationTier;
  final PodcastDepth depth;
  final DateTime createdAt;
  final PodcastStatus status;
  final List<PodcastSentence> sentences;

  int get totalEstimatedDurationMs =>
      sentences.fold<int>(0, (sum, s) => sum + s.estimatedDurationMs);

  List<String> get speakers {
    final out = <String>[];
    for (final s in sentences) {
      if (!out.contains(s.speaker)) out.add(s.speaker);
    }
    return out;
  }

  /// MVP 单人播报（双人字段预留，二期开放）。
  bool get isSingleSpeaker => speakers.length <= 1;

  PodcastEpisode copyWith({
    String? id,
    String? topic,
    String? title,
    PodcastDurationTier? durationTier,
    PodcastDepth? depth,
    DateTime? createdAt,
    PodcastStatus? status,
    List<PodcastSentence>? sentences,
  }) => PodcastEpisode(
    id: id ?? this.id,
    topic: topic ?? this.topic,
    title: title ?? this.title,
    durationTier: durationTier ?? this.durationTier,
    depth: depth ?? this.depth,
    createdAt: createdAt ?? this.createdAt,
    status: status ?? this.status,
    sentences: sentences ?? this.sentences,
  );

  /// 转成朗读文档：显示文本保留原文，朗读文本走规范化，range 映射到拼接原文。
  TtsDocument toTtsDocument({
    TtsTextNormalizer normalizer = const TtsTextNormalizer(),
    String languageTag = 'zh-CN',
    TtsRate rate = TtsRate.x100,
  }) {
    final buffer = StringBuffer();
    final ranges = <({int start, int end, int paragraph})>[];
    for (var i = 0; i < sentences.length; i++) {
      if (i > 0) buffer.write('\n');
      final start = buffer.length;
      buffer.write(sentences[i].text);
      ranges.add((
        start: start,
        end: buffer.length,
        paragraph: sentences[i].paragraphIndex,
      ));
    }
    final source = buffer.toString();
    final out = <TtsSentence>[];
    for (var i = 0; i < sentences.length; i++) {
      final range = ranges[i];
      final display = sentences[i].text;
      final spoken = normalizer
          .normalize(display, languageTag: languageTag)
          .spokenText;
      out.add(
        TtsSentence(
          index: i,
          text: spoken,
          displayText: display,
          start: range.start,
          end: range.end,
          paragraphIndex: range.paragraph,
          estimatedDurationMs: TtsDuration.estimateMs(spoken, rate: rate),
        ),
      );
    }
    return TtsDocument(
      id: id,
      title: title ?? topic,
      sourceText: source,
      sentences: List<TtsSentence>.unmodifiable(out),
      contentHash: TtsContentHash.compute(source),
      languageTag: languageTag,
    );
  }

  Map<String, Object?> toJson() => {
    'version': 1,
    'id': id,
    'topic': topic,
    if (title != null) 'title': title,
    'durationTier': durationTier.minutes,
    'durationTierName': durationTier.name,
    'depth': depth.name,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'status': status.name,
    'sentences': [for (final s in sentences) s.toJson()],
  };

  /// 宽容解码（存储读取用）：关键字段缺失返回 null，句子级坏条目跳过。
  static PodcastEpisode? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final topic = raw['topic'];
    if (id is! String || id.isEmpty) return null;
    if (topic is! String) return null;
    final tier =
        PodcastDurationTier.tryParse(raw['durationTier']) ??
        PodcastDurationTier.tryParse(raw['durationTierName']);
    if (tier == null) return null;
    final depth = PodcastDepth.tryParse(raw['depth']);
    if (depth == null) return null;
    final createdRaw = raw['createdAt'];
    final createdAt = createdRaw is String
        ? DateTime.tryParse(createdRaw)
        : null;
    if (createdAt == null) return null;
    final status = PodcastStatus.tryParse(raw['status']) ?? PodcastStatus.draft;
    final sentencesRaw = raw['sentences'];
    if (sentencesRaw is! List) return null;
    final sentences = <PodcastSentence>[];
    for (final item in sentencesRaw) {
      final sentence = PodcastSentence.fromJson(item);
      if (sentence != null) sentences.add(sentence);
    }
    final title = raw['title'];
    return PodcastEpisode(
      id: id,
      topic: topic,
      title: title is String && title.trim().isNotEmpty ? title.trim() : null,
      durationTier: tier,
      depth: depth,
      createdAt: createdAt.toUtc(),
      status: status,
      sentences: List<PodcastSentence>.unmodifiable(sentences),
    );
  }
}

/// 校验问题码（UI 按 [messageKey] 取文案，不展示原始报错）。
enum PodcastIssueCode {
  emptyTopic,
  emptySentences,
  sentenceTooLong,
  multiSpeakerNotSupported,
  invalidItemDropped,
  emptyItemDropped,
  longSentenceSplit,
  multiSpeakerCoerced,
  missingDurationEstimated,
  trailingCommaRepaired,
  fencedOutputStripped,
}

class PodcastIssue {
  const PodcastIssue(this.code, {this.field});

  final PodcastIssueCode code;
  final String? field;

  String get messageKey => 'podcast.issue.${code.name}';

  @override
  bool operator ==(Object other) =>
      other is PodcastIssue && other.code == code && other.field == field;

  @override
  int get hashCode => Object.hash(code, field);

  @override
  String toString() => 'PodcastIssue(${code.name}${field == null ? '' : ', $field'})';
}

abstract final class PodcastScriptValidator {
  /// 脚本单句建议上限（约 100 字）。
  static const int softSentenceLimit = 100;

  /// 脚本单句硬上限（超过视为异常，校验报 sentenceTooLong）。
  static const int hardSentenceLimit = 300;

  static List<PodcastIssue> validate(PodcastEpisode episode) {
    final issues = <PodcastIssue>[];
    if (episode.topic.trim().isEmpty) {
      issues.add(const PodcastIssue(PodcastIssueCode.emptyTopic, field: 'topic'));
    }
    if (episode.sentences.isEmpty) {
      issues.add(
        const PodcastIssue(PodcastIssueCode.emptySentences, field: 'sentences'),
      );
    }
    if (!episode.isSingleSpeaker) {
      issues.add(
        const PodcastIssue(PodcastIssueCode.multiSpeakerNotSupported),
      );
    }
    for (var i = 0; i < episode.sentences.length; i++) {
      if (episode.sentences[i].text.length > hardSentenceLimit) {
        issues.add(
          PodcastIssue(
            PodcastIssueCode.sentenceTooLong,
            field: 'sentences[$i]',
          ),
        );
      }
    }
    return issues;
  }
}

/// 模型输出解析结果：成功（带修复告警）或拒绝（只带文案键 + 内部诊断）。
class PodcastParseResult {
  const PodcastParseResult._({
    this.episode,
    this.warnings = const <PodcastIssue>[],
    this.userMessageKey,
    this.debugReason,
  });

  factory PodcastParseResult.ok(
    PodcastEpisode episode, {
    List<PodcastIssue> warnings = const <PodcastIssue>[],
  }) => PodcastParseResult._(episode: episode, warnings: warnings);

  factory PodcastParseResult.rejected({
    required String userMessageKey,
    required String debugReason,
  }) => PodcastParseResult._(
    userMessageKey: userMessageKey,
    debugReason: debugReason,
  );

  final PodcastEpisode? episode;
  final List<PodcastIssue> warnings;

  /// 拒绝时给用户看的文案键（`KitStringsPodcast` / app 文案取）。
  final String? userMessageKey;

  /// 拒绝原因（只进日志，不展示给用户）。
  final String? debugReason;

  bool get ok => episode != null;
}

/// 脚本 JSON 编解码 + 模型输出修复/拒绝口径。
abstract final class PodcastScriptCodec {
  static const String errorUnreadable = 'podcast.error.unreadableOutput';
  static const String errorInvalidRoot = 'podcast.error.invalidRoot';
  static const String errorMissingSentences = 'podcast.error.missingSentences';
  static const String errorEmptyScript = 'podcast.error.emptyScript';

  static final RegExp _fenced = RegExp(
    r'```(?:json|JSON)?\s*([\s\S]*?)```',
  );
  static final RegExp _trailingComma = RegExp(r',\s*([}\]])');

  static Map<String, Object?> encode(PodcastEpisode episode) =>
      episode.toJson();

  static PodcastEpisode? decode(Object? raw) => PodcastEpisode.fromJson(raw);

  /// 解析模型输出（LLM 返回的文本），做修复/降级/拒绝。
  ///
  /// 修复（记 [PodcastIssue] 告警）：
  /// - 去掉 markdown 代码围栏 / 前后解释文字；
  /// - 去尾逗号；
  /// - sentences 里出现纯字符串条目按 `{text}` 收下；
  /// - 空条目/非字符串条目丢弃并告警；
  /// - 单句超长（> [PodcastScriptValidator.hardSentenceLimit]）按切句规则拆成多句；
  /// - 多说话人（MVP 单人）统一归到第一个说话人并告警；
  /// - 缺/非法 estimatedDurationMs 用 `TtsDuration` 估算（不告警）。
  ///
  /// 拒绝（返回 [PodcastParseResult.rejected]，只给文案键）：
  /// 空输出/JSON 解析失败 → [errorUnreadable]；根不是对象 → [errorInvalidRoot]；
  /// 没有 sentences 数组 → [errorMissingSentences]；清洗后一条不剩 → [errorEmptyScript]。
  static PodcastParseResult parseModelOutput(
    String rawOutput, {
    required String topic,
    required PodcastDurationTier durationTier,
    required PodcastDepth depth,
    PodcastStatus status = PodcastStatus.ready,
    DateTime? now,
    String? id,
    String languageTag = 'zh-CN',
  }) {
    final warnings = <PodcastIssue>[];
    final trimmed = rawOutput.trim();
    if (trimmed.isEmpty) {
      return PodcastParseResult.rejected(
        userMessageKey: errorUnreadable,
        debugReason: 'empty model output',
      );
    }

    var candidate = trimmed;
    final fenced = _fenced.firstMatch(candidate);
    if (fenced != null) {
      candidate = fenced.group(1)!.trim();
      warnings.add(
        const PodcastIssue(PodcastIssueCode.fencedOutputStripped),
      );
    } else if (candidate.startsWith('```')) {
      final firstNewline = candidate.indexOf('\n');
      candidate = firstNewline < 0 ? '' : candidate.substring(firstNewline + 1);
      if (candidate.endsWith('```')) {
        candidate = candidate.substring(0, candidate.length - 3);
      }
      candidate = candidate.trim();
    }

    Object? decoded;
    var repairedTrailingComma = false;
    Object? tryDecode(String text) {
      try {
        return jsonDecode(text);
      } on FormatException {
        final repaired = text.replaceAllMapped(
          _trailingComma,
          (m) => m.group(1)!,
        );
        if (repaired != text) {
          try {
            final value = jsonDecode(repaired);
            repairedTrailingComma = true;
            return value;
          } on FormatException {
            rethrow;
          }
        }
        rethrow;
      }
    }

    try {
      decoded = tryDecode(candidate);
    } catch (e) {
      // 允许前后有解释文字：截第一个 { 到最后一个 } 再试。
      final first = candidate.indexOf('{');
      final last = candidate.lastIndexOf('}');
      if (first >= 0 && last > first) {
        try {
          decoded = tryDecode(candidate.substring(first, last + 1));
        } catch (e2) {
          return PodcastParseResult.rejected(
            userMessageKey: errorUnreadable,
            debugReason: 'json decode failed: $e2',
          );
        }
      } else {
        return PodcastParseResult.rejected(
          userMessageKey: errorUnreadable,
          debugReason: 'json decode failed: $e',
        );
      }
    }
    if (repairedTrailingComma) {
      warnings.add(
        const PodcastIssue(PodcastIssueCode.trailingCommaRepaired),
      );
    }
    if (decoded is! Map) {
      return PodcastParseResult.rejected(
        userMessageKey: errorInvalidRoot,
        debugReason: 'root is ${decoded.runtimeType}',
      );
    }
    final sentencesRaw = decoded['sentences'];
    if (sentencesRaw is! List) {
      return PodcastParseResult.rejected(
        userMessageKey: errorMissingSentences,
        debugReason: 'sentences missing or not a list',
      );
    }

    final parsed = <PodcastSentence>[];
    var multiSpeakerCoerced = false;
    String? firstSpeaker;
    for (var i = 0; i < sentencesRaw.length; i++) {
      final item = sentencesRaw[i];
      String? text;
      String speaker = 'host';
      int paragraphIndex = 0;
      int? explicitDurationMs;
      if (item is String) {
        text = item;
      } else if (item is Map) {
        final rawText = item['text'] ?? item['content'] ?? item['sentence'];
        if (rawText is String) {
          text = rawText;
        } else {
          warnings.add(
            PodcastIssue(
              PodcastIssueCode.invalidItemDropped,
              field: 'sentences[$i]',
            ),
          );
          continue;
        }
        final rawSpeaker = item['speaker'];
        if (rawSpeaker is String && rawSpeaker.trim().isNotEmpty) {
          speaker = rawSpeaker.trim();
        }
        final rawParagraph = item['paragraphIndex'];
        if (rawParagraph is num && rawParagraph >= 0) {
          paragraphIndex = rawParagraph.toInt();
        }
        final rawDuration = item['estimatedDurationMs'];
        if (rawDuration is num && rawDuration > 0) {
          explicitDurationMs = rawDuration.toInt();
        }
      } else {
        warnings.add(
          PodcastIssue(
            PodcastIssueCode.invalidItemDropped,
            field: 'sentences[$i]',
          ),
        );
        continue;
      }
      final clean = text.trim();
      if (clean.isEmpty) {
        warnings.add(
          PodcastIssue(
            PodcastIssueCode.emptyItemDropped,
            field: 'sentences[$i]',
          ),
        );
        continue;
      }
      firstSpeaker ??= speaker;
      if (speaker != firstSpeaker) {
        multiSpeakerCoerced = true;
        speaker = firstSpeaker;
      }
      if (clean.length > PodcastScriptValidator.hardSentenceLimit) {
        // 超长句按切句规则拆开（保留显示文本，不丢字）。
        final pieces = TtsSegmenter.segment(
          clean,
          softSentenceLimit: PodcastScriptValidator.softSentenceLimit,
          normalize: false,
          languageTag: languageTag,
        );
        warnings.add(
          PodcastIssue(
            PodcastIssueCode.longSentenceSplit,
            field: 'sentences[$i]',
          ),
        );
        for (final piece in pieces) {
          parsed.add(
            PodcastSentence(
              speaker: speaker,
              text: piece.displayText,
              estimatedDurationMs: TtsDuration.estimateMs(piece.displayText),
              paragraphIndex: paragraphIndex,
            ),
          );
        }
        continue;
      }
      parsed.add(
        PodcastSentence(
          speaker: speaker,
          text: clean,
          estimatedDurationMs:
              explicitDurationMs ?? TtsDuration.estimateMs(clean),
          paragraphIndex: paragraphIndex,
        ),
      );
    }
    if (multiSpeakerCoerced) {
      warnings.add(
        const PodcastIssue(PodcastIssueCode.multiSpeakerCoerced),
      );
    }
    if (parsed.isEmpty) {
      return PodcastParseResult.rejected(
        userMessageKey: errorEmptyScript,
        debugReason: 'no usable sentences after cleanup',
      );
    }
    final titleRaw = decoded['title'];
    final title = titleRaw is String && titleRaw.trim().isNotEmpty
        ? titleRaw.trim()
        : null;
    final createdRaw = decoded['createdAt'];
    final createdAt =
        (createdRaw is String ? DateTime.tryParse(createdRaw) : null) ??
        (now ?? DateTime.now()).toUtc();
    final effectiveId =
        id ??
        'podcast-${TtsContentHash.compute('$topic|${title ?? ''}|${parsed.map((s) => s.text).join()}')}';
    final episode = PodcastEpisode(
      id: effectiveId,
      topic: topic,
      title: title,
      durationTier: durationTier,
      depth: depth,
      createdAt: createdAt,
      status: status,
      sentences: List<PodcastSentence>.unmodifiable(parsed),
    );
    return PodcastParseResult.ok(episode, warnings: warnings);
  }

}
