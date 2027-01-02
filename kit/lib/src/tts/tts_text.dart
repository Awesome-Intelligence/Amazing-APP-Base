import '../format/markdown_plain_text.dart';

/// 朗读文本预处理：把 Markdown 回答变成「适合念出来」的纯文本并分段。
///
/// 口径（与视觉降级一致，下游不用各自实现一套）：
/// - 围栏代码块（```` ``` ```` / `~~~`，含未闭合到文末）整块**跳过**——
///   代码逐字念符号没有意义；行内代码只念里面的文字；
/// - 标题 / 引用 / 列表 / 加粗 / 斜体 / 删除线 / 链接只留文字、去掉记号
///   （复用 `MarkdownPlainText.plain`，与列表卡片摘要同一套去壳规则）；
/// - 图片整个去掉；换行与多余空白压成单个空格（TTS 不需要排版换行）；
/// - 长文本按 [defaultMaxChunkChars] 分段：优先在句末标点 / 换行处切，
///   单句超长再硬切，避免超过系统 TTS 单次输入上限。
abstract final class TtsText {
  /// 单段最大字符数（UTF-16 码元）。
  ///
  /// 平台限制参考：Android `TextToSpeech.getMaxSpeechInputLength()` 为 4096，
  /// iOS `AVSpeechUtterance` 没有公开上限但超长文本起播慢、停止不灵；
  /// 取 400 留足余量，也方便按段汇报进度 / 及时响应停止。
  static const int defaultMaxChunkChars = 400;

  static final RegExp _fencedCode = RegExp(r'```[\s\S]*?(?:```|$)');
  static final RegExp _tildeCode = RegExp(r'~~~[\s\S]*?(?:~~~|$)');
  static final RegExp _whitespace = RegExp(r'\s+');

  /// 把 Markdown 原文转成可朗读纯文本；没有可读文字返回空串。
  static String prepare(String markdown) {
    if (markdown.trim().isEmpty) return '';
    var text = markdown
        .replaceAll(_fencedCode, ' ')
        .replaceAll(_tildeCode, ' ');
    text = MarkdownPlainText.plain(text);
    return text.replaceAll(_whitespace, ' ').trim();
  }

  /// 按句末标点 / 空白切成不超过 [maxChars] 的段（段内保留原文字，不丢内容）。
  static List<String> chunk(
    String text, {
    int maxChars = defaultMaxChunkChars,
  }) {
    final limit = maxChars < 1 ? 1 : maxChars;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return const <String>[];
    if (trimmed.length <= limit) return <String>[trimmed];

    final chunks = <String>[];
    final buffer = StringBuffer();
    // 先按句子边界切（中英句末标点 / 分号 / 冒号），句内超长再硬切。
    final sentences = _splitSentences(trimmed);
    for (final sentence in sentences) {
      if (sentence.length > limit) {
        if (buffer.isNotEmpty) {
          chunks.add(buffer.toString().trim());
          buffer.clear();
        }
        var start = 0;
        while (start < sentence.length) {
          final end = (start + limit).clamp(0, sentence.length);
          var cut = end;
          // 硬切时尽量退到空格 / 逗号处，避免把一个词拦腰截断。
          if (cut < sentence.length) {
            final window = sentence.substring(start, cut);
            final soft = _lastSoftBreak(window);
            if (soft > limit ~/ 2) cut = start + soft;
          }
          final piece = sentence.substring(start, cut).trim();
          if (piece.isNotEmpty) chunks.add(piece);
          start = cut;
          while (start < sentence.length && sentence[start] == ' ') {
            start++;
          }
        }
        continue;
      }
      final candidateLength = buffer.length + sentence.length;
      if (buffer.isNotEmpty && candidateLength > limit) {
        chunks.add(buffer.toString().trim());
        buffer.clear();
      }
      buffer.write(sentence);
    }
    final tail = buffer.toString().trim();
    if (tail.isNotEmpty) chunks.add(tail);
    return chunks;
  }

  static List<String> _splitSentences(String text) {
    final out = <String>[];
    final buffer = StringBuffer();
    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      buffer.write(ch);
      final isBoundary =
          ch == '。' ||
          ch == '！' ||
          ch == '？' ||
          ch == '；' ||
          ch == '!' ||
          ch == '?' ||
          ch == ';' ||
          ch == '.' ||
          ch == '…';
      if (isBoundary) {
        // 英文句点后紧跟非空白（如 3.14 / e.g.）不切。
        if (ch == '.' && i + 1 < text.length && text[i + 1] != ' ') {
          continue;
        }
        out.add(buffer.toString());
        buffer.clear();
      }
    }
    if (buffer.isNotEmpty) out.add(buffer.toString());
    return out;
  }

  static int _lastSoftBreak(String window) {
    for (var i = window.length - 1; i >= 0; i--) {
      final ch = window[i];
      if (ch == ' ' || ch == ',' || ch == '，' || ch == '、' || ch == '：') {
        return i + 1;
      }
    }
    return -1;
  }
}

/// 朗读语言选择：跟随回答内容脚本，脚本判不出时跟随 app 当前语言。
///
/// 返回 BCP-47 语言标签（给 `AVSpeechSynthesisVoice(language:)` /
/// Android `Locale.forLanguageTag` 用），不写死某一种语言。
abstract final class TtsLanguage {
  /// 根据回答文本 + app 语言标签（可为空，如 `zh-Hans` / `zh-Hant` / `en`）
  /// 推断朗读语言。
  static String resolve(String text, {String? appLanguageTag}) {
    final app = (appLanguageTag ?? '').trim();
    final lowerApp = app.toLowerCase();
    final hasKana = _anyInRanges(text, const [
      [0x3040, 0x30FF],
    ]);
    if (hasKana) return 'ja-JP';
    final hasHangul = _anyInRanges(text, const [
      [0x1100, 0x11FF],
      [0x3130, 0x318F],
      [0xAC00, 0xD7AF],
    ]);
    if (hasHangul) return 'ko-KR';
    final hasHan = _anyInRanges(text, const [
      [0x3400, 0x4DBF],
      [0x4E00, 0x9FFF],
    ]);
    if (hasHan) {
      final traditional =
          lowerApp.startsWith('zh') &&
          (lowerApp.contains('hant') ||
              lowerApp.contains('tw') ||
              lowerApp.contains('hk') ||
              lowerApp.contains('mo'));
      return traditional ? 'zh-TW' : 'zh-CN';
    }
    if (app.isNotEmpty) return app;
    return 'en-US';
  }

  static bool _anyInRanges(String text, List<List<int>> ranges) {
    for (final rune in text.runes) {
      for (final range in ranges) {
        if (rune >= range[0] && rune <= range[1]) return true;
      }
    }
    return false;
  }
}
