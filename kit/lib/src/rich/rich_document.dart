/// AI 回答结构化后的块类型（纯 Dart，跨端可用）。
///
/// 表格与代码块按纯文本文块保留，仍可划线标注。
enum RichBlockType { heading, paragraph, listItem, code, table }

/// 行内样式类型（只影响渲染，不改变 `plainText` 坐标）。
enum RichInlineStyle { bold, italic, code, strikethrough, link }

/// `plainText` 坐标系里的行内样式区间 `[start, end)`。
class RichInlineStyleRange {
  const RichInlineStyleRange({
    required this.start,
    required this.end,
    required this.style,
  });

  final int start;
  final int end;
  final RichInlineStyle style;

  Map<String, Object?> toJson() => {
    'start': start,
    'end': end,
    'style': style.name,
  };

  static RichInlineStyleRange? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final start = raw['start'];
    final end = raw['end'];
    final styleName = raw['style'];
    if (start is! int || end is! int) return null;
    final style = RichInlineStyle.values
        .where((s) => s.name == styleName)
        .firstOrNull;
    if (style == null || start < 0 || end <= start) return null;
    return RichInlineStyleRange(start: start, end: end, style: style);
  }
}

/// 回答里的一个内容块：渲染与标注共用 [plainText] 坐标系。
class RichContentBlock {
  const RichContentBlock({
    required this.id,
    required this.type,
    required this.plainText,
    this.inlineStyles = const <RichInlineStyleRange>[],
    this.marker,
  });

  final String id;
  final RichBlockType type;
  final String plainText;
  final List<RichInlineStyleRange> inlineStyles;

  /// 列表项前缀（`• ` 或 `1. `）；旧数据缺失时按 `• ` 补。
  final String? marker;

  Map<String, Object?> toJson() => {
    'id': id,
    'type': type.name,
    'plainText': plainText,
    'inlineStyles': [for (final s in inlineStyles) s.toJson()],
    if (marker != null) 'marker': marker,
  };

  static RichContentBlock? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final typeName = raw['type'];
    final plainText = raw['plainText'];
    if (id is! String || plainText is! String) return null;
    final type =
        RichBlockType.values.where((t) => t.name == typeName).firstOrNull ??
        RichBlockType.paragraph;
    final rawStyles = raw['inlineStyles'];
    final styles = <RichInlineStyleRange>[];
    if (rawStyles is List) {
      for (final item in rawStyles) {
        final parsed = RichInlineStyleRange.fromJson(item);
        if (parsed != null &&
            parsed.start >= 0 &&
            parsed.end <= plainText.length) {
          styles.add(parsed);
        }
      }
    }
    final marker = raw['marker'];
    return RichContentBlock(
      id: id,
      type: type,
      plainText: plainText,
      inlineStyles: List.unmodifiable(styles),
      marker: marker is String && marker.isNotEmpty ? marker : null,
    );
  }
}

/// 把 AI 完成的回答文本结构化为块（`id` / 类型 / `plainText` / 行内样式区间）。
///
/// 约定：
/// - 块 id 由 `documentId-b{index}` 稳定生成，同一文本恢复后 id 不变；
/// - 渲染与标注都只认 `plainText` 坐标（不包含 Markdown 标记符）；
/// - 代码块（``` 围栏）与表格（连续 `|...|` 行）按纯文本块保留，仍可标注。
abstract final class RichBlockParser {
  static List<RichContentBlock> parse(
    String text, {
    required String documentId,
  }) {
    final normalized = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final lines = normalized.split('\n');
    final blocks = <RichContentBlock>[];
    final paragraph = <String>[];

    void addBlock(
      RichBlockType type,
      String plainText,
      List<RichInlineStyleRange> styles, {
      String? marker,
    }) {
      if (plainText.trim().isEmpty) return;
      blocks.add(
        RichContentBlock(
          id: '$documentId-b${blocks.length}',
          type: type,
          plainText: plainText,
          inlineStyles: styles,
          marker: marker,
        ),
      );
    }

    void flushParagraph() {
      if (paragraph.isEmpty) return;
      final raw = paragraph.join('\n').trim();
      paragraph.clear();
      final parsed = _parseInline(raw);
      addBlock(RichBlockType.paragraph, parsed.text, parsed.styles);
    }

    var i = 0;
    while (i < lines.length) {
      final line = lines[i];
      final trimmed = line.trim();

      if (trimmed.isEmpty) {
        flushParagraph();
        i++;
        continue;
      }

      // 围栏代码块：```lang ... ```（未闭合则吃到文末）。
      if (trimmed.startsWith('```')) {
        flushParagraph();
        final code = <String>[];
        i++;
        while (i < lines.length && !lines[i].trim().startsWith('```')) {
          code.add(lines[i]);
          i++;
        }
        if (i < lines.length) i++;
        addBlock(
          RichBlockType.code,
          code.join('\n'),
          const <RichInlineStyleRange>[],
        );
        continue;
      }

      // 表格：连续的 |...| 行降级成一个纯文本块。
      if (_isTableLine(trimmed)) {
        flushParagraph();
        final rows = <String>[];
        while (i < lines.length && _isTableLine(lines[i].trim())) {
          rows.add(lines[i].trimRight());
          i++;
        }
        addBlock(
          RichBlockType.table,
          rows.join('\n'),
          const <RichInlineStyleRange>[],
        );
        continue;
      }

      // 标题：`#{1,6} 内容`，plainText 不含 `#` 前缀。
      final heading = RegExp(r'^#{1,6}\s+(.*)$').firstMatch(trimmed);
      if (heading != null) {
        flushParagraph();
        final parsed = _parseInline(heading.group(1)!.trim());
        addBlock(RichBlockType.heading, parsed.text, parsed.styles);
        i++;
        continue;
      }

      // 列表项：`- / * / + / 1.` 后接内容，plainText 不含项目符号。
      final list = RegExp(r'^(?:([-*+])|(\d+)\.)\s+(.*)$').firstMatch(trimmed);
      if (list != null) {
        flushParagraph();
        final marker = list.group(2) != null ? '${list.group(2)}. ' : '• ';
        final parsed = _parseInline(list.group(3)!.trim());
        addBlock(
          RichBlockType.listItem,
          parsed.text,
          parsed.styles,
          marker: marker,
        );
        i++;
        continue;
      }

      paragraph.add(line);
      i++;
    }
    flushParagraph();
    return List<RichContentBlock>.unmodifiable(blocks);
  }

  static bool _isTableLine(String trimmed) =>
      trimmed.length >= 2 && trimmed.startsWith('|') && trimmed.endsWith('|');
}

/// 连续文档里一个块的范围：`[start, end)` 落在 [RichDocument.plainText]
/// 坐标系上，不含列表项前缀（`• ` / `1. `）。
class RichDocumentBlock {
  const RichDocumentBlock({
    required this.id,
    required this.type,
    required this.start,
    required this.end,
  });

  final String id;
  final RichBlockType type;
  final int start;
  final int end;

  Map<String, Object?> toJson() => {
    'id': id,
    'type': type.name,
    'start': start,
    'end': end,
  };

  static RichDocumentBlock? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final start = raw['start'];
    final end = raw['end'];
    final typeName = raw['type'];
    if (id is! String || start is! int || end is! int || end < start) {
      return null;
    }
    final type =
        RichBlockType.values.where((t) => t.name == typeName).firstOrNull ??
        RichBlockType.paragraph;
    return RichDocumentBlock(id: id, type: type, start: start, end: end);
  }
}

/// 连续富文本文档模型：整段内容是一份 `plainText`（去掉 Markdown 标记符），
/// 标注锚定、文字选择、渲染共用同一套字符偏移。
///
/// 排版信息（段落/列表/标题/代码/表格/行内样式）以区间形式叠在 `plainText` 上，
/// 不把内容拆成多个独立可标注的块 —— 跨段、跨样式划线仍然是一个连续范围。
class RichDocument {
  const RichDocument({
    required this.plainText,
    this.blocks = const <RichDocumentBlock>[],
    this.inlineStyles = const <RichInlineStyleRange>[],
  });

  static const RichDocument empty = RichDocument(plainText: '');

  final String plainText;
  final List<RichDocumentBlock> blocks;

  /// 行内样式区间，已换算到 [plainText] 的全局偏移。
  final List<RichInlineStyleRange> inlineStyles;

  bool get isEmpty => plainText.isEmpty;
  int get length => plainText.length;

  /// 把 Markdown 解析成连续文本 + 样式区间。
  static RichDocument parse(String raw, {required String documentId}) {
    final contentBlocks = RichBlockParser.parse(raw, documentId: documentId);
    if (contentBlocks.isEmpty) return empty;

    final buffer = StringBuffer();
    final blocks = <RichDocumentBlock>[];
    final styles = <RichInlineStyleRange>[];
    for (var i = 0; i < contentBlocks.length; i++) {
      final block = contentBlocks[i];
      if (i > 0) {
        buffer.write(_separator(contentBlocks[i - 1], block));
      }
      if (block.type == RichBlockType.listItem) {
        buffer.write(block.marker ?? '• ');
      }
      final start = buffer.length;
      buffer.write(block.plainText);
      final end = buffer.length;
      blocks.add(
        RichDocumentBlock(
          id: block.id,
          type: block.type,
          start: start,
          end: end,
        ),
      );
      for (final style in block.inlineStyles) {
        if (style.start >= 0 &&
            style.end <= block.plainText.length &&
            style.end > style.start) {
          styles.add(
            RichInlineStyleRange(
              start: start + style.start,
              end: start + style.end,
              style: style.style,
            ),
          );
        }
      }
    }
    return RichDocument(
      plainText: buffer.toString(),
      blocks: List<RichDocumentBlock>.unmodifiable(blocks),
      inlineStyles: List<RichInlineStyleRange>.unmodifiable(styles),
    );
  }

  /// 偏移所在块（`[start, end]` 包含偏移；用于按块渲染）。
  RichDocumentBlock? blockAt(int offset) {
    for (final block in blocks) {
      if (offset >= block.start && offset <= block.end) return block;
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'plainText': plainText,
    'blocks': [for (final b in blocks) b.toJson()],
    'inlineStyles': [for (final s in inlineStyles) s.toJson()],
  };

  static RichDocument? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final text = raw['plainText'];
    if (text is! String) return null;
    final blocks = <RichDocumentBlock>[];
    final rawBlocks = raw['blocks'];
    if (rawBlocks is List) {
      for (final item in rawBlocks) {
        final parsed = RichDocumentBlock.fromJson(item);
        if (parsed != null &&
            parsed.start >= 0 &&
            parsed.end <= text.length &&
            parsed.end >= parsed.start) {
          blocks.add(parsed);
        }
      }
    }
    final styles = <RichInlineStyleRange>[];
    final rawStyles = raw['inlineStyles'];
    if (rawStyles is List) {
      for (final item in rawStyles) {
        final parsed = RichInlineStyleRange.fromJson(item);
        if (parsed != null && parsed.end <= text.length) {
          styles.add(parsed);
        }
      }
    }
    return RichDocument(
      plainText: text,
      blocks: List.unmodifiable(blocks),
      inlineStyles: List.unmodifiable(styles),
    );
  }

  /// 块间分隔：列表项紧贴前文/彼此用单换行，其余段落/标题/代码/表格用空行。
  static String _separator(RichContentBlock prev, RichContentBlock next) {
    if (next.type == RichBlockType.listItem &&
        (prev.type == RichBlockType.listItem ||
            prev.type == RichBlockType.paragraph)) {
      return '\n';
    }
    if (prev.type == RichBlockType.listItem &&
        next.type == RichBlockType.listItem) {
      return '\n';
    }
    return '\n\n';
  }
}

class _ParsedInline {
  _ParsedInline(this.text, this.styles);
  final String text;
  final List<RichInlineStyleRange> styles;
}

_ParsedInline _parseInline(String raw) {
  final builder = _InlineBuilder();
  builder.parse(raw, null);
  return _ParsedInline(builder.text, List.unmodifiable(builder.styles));
}

/// 逐字符扫描行内 Markdown 标记：`**粗**` / `*斜*` / `` `代码` `` /
/// `~~删除线~~` / `[链接](url)`。标记符不进入 plainText，样式区间落在
/// 去标记后的坐标上（嵌套样式各记一段，渲染时叠加）。
class _InlineBuilder {
  final StringBuffer _out = StringBuffer();
  final List<RichInlineStyleRange> styles = <RichInlineStyleRange>[];

  String get text => _out.toString();
  int get _length => _out.length;

  void parse(String s, RichInlineStyle? inherited) {
    var i = 0;
    while (i < s.length) {
      final ch = s[i];
      if (ch == '`') {
        final end = s.indexOf('`', i + 1);
        if (end > i + 1) {
          _styled(RichInlineStyle.code, s.substring(i + 1, end), inherited);
          i = end + 1;
          continue;
        }
      } else if (ch == '*' && i + 1 < s.length && s[i + 1] == '*') {
        final end = s.indexOf('**', i + 2);
        if (end > i + 2) {
          _styled(RichInlineStyle.bold, s.substring(i + 2, end), inherited);
          i = end + 2;
          continue;
        }
      } else if (ch == '~' && i + 1 < s.length && s[i + 1] == '~') {
        final end = s.indexOf('~~', i + 2);
        if (end > i + 2) {
          _styled(
            RichInlineStyle.strikethrough,
            s.substring(i + 2, end),
            inherited,
          );
          i = end + 2;
          continue;
        }
      } else if (ch == '*') {
        final end = s.indexOf('*', i + 1);
        if (end > i + 1) {
          _styled(RichInlineStyle.italic, s.substring(i + 1, end), inherited);
          i = end + 1;
          continue;
        }
      } else if (ch == '[') {
        final mid = s.indexOf('](', i + 1);
        final end = mid < 0 ? -1 : s.indexOf(')', mid + 2);
        if (mid > i && end > mid + 2) {
          _styled(RichInlineStyle.link, s.substring(i + 1, mid), inherited);
          i = end + 1;
          continue;
        }
      }
      _appendChar(s, i);
      i += _charLength(s, i);
    }
  }

  void _styled(RichInlineStyle style, String inner, RichInlineStyle? inherited) {
    final start = _length;
    parse(inner, style);
    final end = _length;
    if (end > start) {
      styles.add(RichInlineStyleRange(start: start, end: end, style: style));
    }
  }

  void _appendChar(String s, int i) {
    final len = _charLength(s, i);
    _out.write(s.substring(i, i + len));
  }

  static int _charLength(String s, int i) {
    final unit = s.codeUnitAt(i);
    if (unit >= 0xD800 &&
        unit <= 0xDBFF &&
        i + 1 < s.length &&
        s.codeUnitAt(i + 1) >= 0xDC00 &&
        s.codeUnitAt(i + 1) <= 0xDFFF) {
      return 2;
    }
    return 1;
  }
}
