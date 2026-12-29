import 'dart:math';

int _idCounter = 0;
final Random _idRandom = Random();

/// 生成一个稳定的聊天内容 id（消息 / 块 / 标注通用）。
///
/// 格式：`<prefix>-<时间戳36进制>-<进程内序号36进制>-<随机36进制>`。
/// 不引 uuid 依赖（kit-agent 保持轻量）；时间戳 + 序号 + 随机保证同一进程内
/// 不重复，跨重启也不易撞。测试需要确定性时可显式传 id。
String generateChatId([String prefix = 'm']) {
  _idCounter++;
  final ts = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final seq = _idCounter.toRadixString(36);
  final rand = _idRandom.nextInt(1 << 30).toRadixString(36);
  return '$prefix-$ts-$seq-$rand';
}

/// 一组已知字段里保留下来的未知字段（跨版本透传，避免丢下游自定义字段）。
Map<String, Object?> pickUnknownFields(
  Map<Object?, Object?> raw,
  Set<String> known,
) =>
    {
      for (final entry in raw.entries)
        if (!known.contains('${entry.key}')) '${entry.key}': entry.value,
    };

/// 把已知字段叠在 extraFields 之上：已知字段优先，未知字段原样保留。
Map<String, Object?> overlayExtraFields(
  Map<String, Object?> extraFields,
  Map<String, Object?> known,
) =>
    {
      if (extraFields.isNotEmpty) ...extraFields,
      ...known,
    };

/// `plainText` 坐标系里的行内样式区间 `[start, end)`（与 Flutter `TextSelection` 一致）。
class ChatInlineStyleRange {
  const ChatInlineStyleRange({
    required this.start,
    required this.end,
    required this.style,
    this.extraFields = const {},
  });

  final int start;
  final int end;

  /// 样式名（常见值：`bold` / `italic` / `code` / `strikethrough` / `link`）。
  /// 用字符串而不是枚举：新样式旧端也能量化透传，不会解码失败。
  final String style;

  /// 未知字段（跨版本透传）。
  final Map<String, Object?> extraFields;

  Map<String, Object?> toJson() => overlayExtraFields(extraFields, {
        'start': start,
        'end': end,
        'style': style,
      });

  static ChatInlineStyleRange? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final start = raw['start'];
    final end = raw['end'];
    final style = raw['style'];
    if (start is! int || end is! int || style is! String) return null;
    if (start < 0 || end <= start) return null;
    return ChatInlineStyleRange(
      start: start,
      end: end,
      style: style,
      extraFields: Map.unmodifiable(
        pickUnknownFields(raw, const {'start', 'end', 'style'}),
      ),
    );
  }
}

/// 消息正文的结构化块（块 id 是标注锚定的一级键）。
///
/// `type` 用字符串（常见值：`paragraph` / `heading` / `listItem` / `code` /
/// `table`），未知类型按原样保留、展示端自行降级；`text` 是块的纯文本，
/// 标注的 `start` / `end` 以它为坐标系。`extraFields` 透传下游自定义字段。
class ChatBlock {
  ChatBlock({
    String? id,
    this.type = 'paragraph',
    required this.text,
    List<ChatInlineStyleRange>? inlineStyles,
    Map<String, Object?>? extraFields,
  })  : id = id ?? generateChatId('b'),
        inlineStyles = inlineStyles ?? <ChatInlineStyleRange>[],
        extraFields = extraFields ?? <String, Object?>{};

  final String id;
  final String type;
  final String text;
  final List<ChatInlineStyleRange> inlineStyles;
  final Map<String, Object?> extraFields;

  static const Set<String> _knownFields = {
    'id',
    'type',
    'text',
    'inlineStyles',
  };

  Map<String, Object?> toJson() => overlayExtraFields(extraFields, {
        'id': id,
        'type': type,
        'text': text,
        'inlineStyles': [for (final s in inlineStyles) s.toJson()],
      });

  static ChatBlock? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final text = raw['text'];
    if (text is! String) return null;
    final id = raw['id'];
    final type = raw['type'];
    final styles = <ChatInlineStyleRange>[];
    final rawStyles = raw['inlineStyles'];
    if (rawStyles is List) {
      for (final item in rawStyles) {
        final parsed = ChatInlineStyleRange.fromJson(item);
        if (parsed != null && parsed.start >= 0 && parsed.end <= text.length) {
          styles.add(parsed);
        }
      }
    }
    return ChatBlock(
      id: id is String && id.isNotEmpty ? id : generateChatId('b'),
      type: type is String && type.isNotEmpty ? type : 'paragraph',
      text: text,
      inlineStyles: styles,
      extraFields: pickUnknownFields(raw, _knownFields),
    );
  }
}

/// 标注状态：`active` 已锚定在原块上；`orphan` 失配（原文变化 / 歧义），
/// 不静默丢、不错锚。
enum ChatAnnotationState { active, orphan }

/// 挂在消息上的标注（锚定到某个块的一段选区）。
///
/// 坐标 `start` / `end` 是 [ChatBlock.text] 的 UTF-16 偏移；
/// `prefix` / `suffix` 是选区前后的上下文，用于原文变化后消歧重找。
/// 标注不可变，修改用 `copyWith`。未知字段放 [extraFields] 跨版本透传。
class ChatAnnotation {
  ChatAnnotation({
    String? id,
    this.messageId,
    required this.blockId,
    required this.start,
    required this.end,
    this.quote = '',
    this.prefix = '',
    this.suffix = '',
    this.question,
    this.answerId,
    this.state = ChatAnnotationState.active,
    Map<String, Object?>? extraFields,
  })  : id = id ?? generateChatId('a'),
        extraFields = extraFields ?? <String, Object?>{};

  final String id;

  /// 所属消息 id；解码时缺省按父消息 id 补齐。
  final String? messageId;
  final String blockId;
  final int start;
  final int end;
  final String quote;
  final String prefix;
  final String suffix;

  /// 用户问题；null / 空白 = 纯高亮（不进批问）。
  final String? question;

  /// 回填答案的 id（对应所属消息 `answers` 里的 [ChatAnnotationAnswer.id]）。
  final String? answerId;
  final ChatAnnotationState state;
  final Map<String, Object?> extraFields;

  bool get hasQuestion => question != null && question!.trim().isNotEmpty;

  static const Set<String> _knownFields = {
    'id',
    'messageId',
    'blockId',
    'start',
    'end',
    'quote',
    'prefix',
    'suffix',
    'question',
    'answerId',
    'state',
  };

  ChatAnnotation copyWith({
    String? messageId,
    String? blockId,
    int? start,
    int? end,
    String? quote,
    String? prefix,
    String? suffix,
    String? question,
    String? answerId,
    ChatAnnotationState? state,
  }) =>
      ChatAnnotation(
        id: id,
        messageId: messageId ?? this.messageId,
        blockId: blockId ?? this.blockId,
        start: start ?? this.start,
        end: end ?? this.end,
        quote: quote ?? this.quote,
        prefix: prefix ?? this.prefix,
        suffix: suffix ?? this.suffix,
        question: question ?? this.question,
        answerId: answerId ?? this.answerId,
        state: state ?? this.state,
        extraFields: Map<String, Object?>.of(extraFields),
      );

  Map<String, Object?> toJson() => overlayExtraFields(extraFields, {
        'id': id,
        if (messageId != null) 'messageId': messageId,
        'blockId': blockId,
        'start': start,
        'end': end,
        'quote': quote,
        'prefix': prefix,
        'suffix': suffix,
        if (question != null) 'question': question,
        if (answerId != null) 'answerId': answerId,
        'state': state.name,
      });

  static ChatAnnotation? fromJson(
    Object? raw, {
    String? fallbackMessageId,
  }) {
    if (raw is! Map) return null;
    final blockId = raw['blockId'];
    final start = raw['start'];
    final end = raw['end'];
    if (blockId is! String || blockId.isEmpty) return null;
    if (start is! int || end is! int) return null;
    final id = raw['id'];
    final messageId = raw['messageId'];
    final quote = raw['quote'];
    final prefix = raw['prefix'];
    final suffix = raw['suffix'];
    final question = raw['question'];
    final answerId = raw['answerId'];
    final stateName = raw['state'];
    final state = ChatAnnotationState.values.firstWhere(
      (s) => s.name == stateName,
      orElse: () => ChatAnnotationState.active,
    );
    return ChatAnnotation(
      id: id is String && id.isNotEmpty ? id : generateChatId('a'),
      messageId: messageId is String && messageId.isNotEmpty
          ? messageId
          : fallbackMessageId,
      blockId: blockId,
      start: start,
      end: end,
      quote: quote is String ? quote : '',
      prefix: prefix is String ? prefix : '',
      suffix: suffix is String ? suffix : '',
      question: question is String ? question : null,
      answerId: answerId is String ? answerId : null,
      state: state,
      extraFields: pickUnknownFields(raw, _knownFields),
    );
  }
}

/// 标注对应的 AI 答案（批问回填）。
class ChatAnnotationAnswer {
  ChatAnnotationAnswer({
    String? id,
    required this.text,
    Map<String, Object?>? extraFields,
  })  : id = id ?? generateChatId('ans'),
        extraFields = extraFields ?? <String, Object?>{};

  final String id;
  final String text;
  final Map<String, Object?> extraFields;

  static const Set<String> _knownFields = {'id', 'text'};

  Map<String, Object?> toJson() => overlayExtraFields(extraFields, {
        'id': id,
        'text': text,
      });

  static ChatAnnotationAnswer? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final text = raw['text'];
    if (text is! String) return null;
    final id = raw['id'];
    return ChatAnnotationAnswer(
      id: id is String && id.isNotEmpty ? id : generateChatId('ans'),
      text: text,
      extraFields: pickUnknownFields(raw, _knownFields),
    );
  }
}
