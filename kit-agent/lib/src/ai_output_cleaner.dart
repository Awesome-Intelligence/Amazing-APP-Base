/// AI 输出清洗 —— 提示词管大部分，代码层兜住剩下的。
///
/// 移植自 iOS 版 `AIOutputCleaner.swift`。小模型和云端模型都会犯几类毛病，
/// 用户看到的却是「AI 很差」：整段裹进 ``` 围栏、输出两遍、泄漏 `</s>` /
/// `<|im_end|>`、把「输入：…」回抄一遍、润色结果把字段名抄回来。
///
/// 所有方法都是纯函数，可单独用；[clean] 只做通用清洗，
/// 与业务强相关的 [removingTables] / [removingEchoLines] 由调用方按需开启。
class AIOutputCleaner {
  static final RegExp _specialTag = RegExp(r'</?(?:s|p|br|div|span|think)>');
  static final RegExp _controlToken = RegExp(r'<\|[^|>\n]{1,40}\|>');
  static final RegExp _echoLine =
      RegExp(r'^(?:输入|原描述|素材|材料|Input|Material)\s*[:：]',
          caseSensitive: false);
  static final RegExp _outputLabel = RegExp(
    r'^(?:输出|回答|结果|润色结果|改写结果|润色后|改写后|最终结果|Output|Result|Rewritten|Answer)\s*[:：]\s*',
    caseSensitive: false,
  );
  static final RegExp _punctOrSymbol = RegExp(r'[\s\p{P}\p{S}]', unicode: true);

  /// 通用清洗：围栏 → 特殊标记 → 回抄标签 → 外层引号 → 重复段落。
  static String clean(
    String text, {
    bool removeTables = false,
    List<String> echoLabels = const [],
  }) {
    var result = unwrappingCodeFences(text);
    result = strippingSpecialTokens(result);
    result = strippingOutputLabels(result);
    result = unwrappingOuterQuotes(result);
    result = removingDuplicateBlocks(result);
    if (removeTables) result = removingTables(result);
    if (echoLabels.isNotEmpty) result = removingEchoLines(result, echoLabels);
    return result.trim();
  }

  /// 剥掉 Markdown 代码围栏，保留里面的正文。
  static String unwrappingCodeFences(String text) {
    final kept = <String>[];
    for (final line in text.split('\n')) {
      final trimmed = line.trim();
      if (!trimmed.startsWith('```')) {
        kept.add(line);
        continue;
      }
      var rest = trimmed.substring(3);
      final closing = rest.indexOf('```');
      if (closing >= 0) {
        // 单行围栏：```json ["a"] ``` 只留中间正文
        var inner = rest.substring(0, closing).trim();
        inner = _strippingFenceLanguageTag(inner);
        if (inner.isNotEmpty) kept.add(inner);
        continue;
      }
      rest = _strippingFenceLanguageTag(rest);
      if (rest.isNotEmpty) kept.add(rest);
    }
    return kept.join('\n');
  }

  /// 去掉围栏开头的语言标记（json / markdown / swift ...）。
  static String _strippingFenceLanguageTag(String text) {
    final trimmed = text.trim();
    bool isTag(String value) =>
        value.isNotEmpty &&
        RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(value);
    final firstBreak = trimmed.indexOf(RegExp(r'\s'));
    if (firstBreak >= 0) {
      final tag = trimmed.substring(0, firstBreak);
      return isTag(tag) ? trimmed.substring(firstBreak).trim() : trimmed;
    }
    return isTag(trimmed) ? '' : trimmed;
  }

  /// 去掉模型泄漏的特殊标记：`</s>`、`<|im_end|>` 等。
  static String strippingSpecialTokens(String text) =>
      text.replaceAllMapped(_specialTag, (_) => '').replaceAllMapped(
            _controlToken,
            (_) => '',
          );

  /// 去掉模型回抄的提示词标签：
  /// 「输入：…」整行丢掉；「输出：…」只剥标签、保留正文。
  static String strippingOutputLabels(String text) {
    final kept = <String>[];
    for (final line in text.split('\n')) {
      final trimmed = line.trim();
      if (_echoLine.hasMatch(trimmed)) continue;
      final stripped = trimmed.replaceFirstMapped(_outputLabel, (_) => '');
      kept.add(stripped == trimmed ? line : stripped);
    }
    return kept.join('\n');
  }

  /// 去掉整段结果外面套的一对引号；只有成对且内部不再出现同种引号才剥。
  static String unwrappingOuterQuotes(String text) {
    final trimmed = text.trim();
    const pairs = [
      ['“', '”'],
      ['"', '"'],
      ['「', '」'],
      ['『', '』'],
    ];
    if (trimmed.length < 2) return trimmed;
    for (final pair in pairs) {
      if (trimmed.startsWith(pair[0]) && trimmed.endsWith(pair[1])) {
        final inner = trimmed.substring(1, trimmed.length - 1);
        if (!inner.contains(pair[0]) && !inner.contains(pair[1])) {
          return inner.trim();
        }
      }
    }
    return trimmed;
  }

  /// 去掉重复的段落块：同一段话输出两遍时只留一份。
  static String removingDuplicateBlocks(String text) {
    final seen = <String>{};
    final kept = <String>[];
    for (final block in _paragraphBlocks(text)) {
      final key = normalized(block);
      if (key.isNotEmpty && seen.add(key)) kept.add(block);
    }
    return kept.join('\n\n');
  }

  /// 按空行切段：空行里可能夹着空格，模型爱这么干。
  static List<String> _paragraphBlocks(String text) {
    final blocks = <String>[];
    var current = <String>[];
    for (final line in text.split('\n')) {
      if (line.trim().isEmpty) {
        if (current.isNotEmpty) {
          blocks.add(current.join('\n'));
          current = [];
        }
      } else {
        current.add(line);
      }
    }
    if (current.isNotEmpty) blocks.add(current.join('\n'));
    return blocks;
  }

  /// 去掉 Markdown 表格（复盘写成表格往往就是把素材抄一遍）。
  static String removingTables(String text) => text
      .split('\n')
      .where((line) => !line.trim().startsWith('|'))
      .join('\n');

  /// 去掉把输入字段名抄回来的行（[labels] 传本次请求用到的字段名）。
  static String removingEchoLines(String text, List<String> labels) {
    final prefixes = labels
        .map((e) => e.trim())
        .map((e) => e.replaceFirst(RegExp(r'[:：]+$'), ''))
        .where((e) => e.isNotEmpty)
        .toList();
    if (prefixes.isEmpty) return text;
    return text
        .split('\n')
        .where((line) {
          final trimmed = line.trim();
          return trimmed.isEmpty || !prefixes.any(trimmed.startsWith);
        })
        .join('\n');
  }

  /// 规范化比较形式：去空白、标点和 Markdown 符号，只留实词。
  /// 这样 `- **下阶段关注**：…` 和 `> **下阶段关注**：…` 能判成重复。
  static String normalized(String text) =>
      text.toLowerCase().replaceAll(_punctOrSymbol, '');
}
