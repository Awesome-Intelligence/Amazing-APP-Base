/// 把 Markdown 去壳，只留可读文本。
///
/// 列表卡片的标题 / 摘要先去壳再截断，避免 `**重要**` 被截成 `**重要...`。
/// 行为对齐 iOS 版的 `MarkdownPlainText.swift`：
/// - 反复剥行首块级标记（`#` / `>` / `-` / `1.` / `[ ]`），支持叠多层如 `> - [ ] 项`；
/// - 图片整个去掉，Wiki 链接取显示名，普通链接 / 行内代码 / 粗斜体 / 删除线只留正文；
/// - 斜体边界避开 `snake_case`、`a*b*c` 这类误伤。
class MarkdownPlainText {
  static final List<RegExp> _linePrefixes = [
    RegExp(r'^#{1,6}\s+'),
    RegExp(r'^>\s?'),
    RegExp(r'^[-*+]\s+'),
    RegExp(r'^\d+\.\s+'),
    RegExp(r'^\[[ xX]\]\s+'),
  ];

  static final RegExp _image = RegExp(r'!\[([^\]]*)\]\([^)]*\)');
  static final RegExp _wikiLink =
      RegExp(r'\[\[(?:goals|contacts)/([^\]|]+)(?:\|([^\]]*))?\]\]');
  static final RegExp _link = RegExp(r'\[([^\]]*)\]\([^)]*\)');
  static final RegExp _code = RegExp(r'`([^`\n]*)`');
  static final RegExp _boldStar = RegExp(r'\*\*(.+?)\*\*');
  static final RegExp _boldUnderscore = RegExp(r'__(.+?)__');
  static final RegExp _strike = RegExp(r'~~(.+?)~~');
  // Dart RegExp 不支持 lookbehind：用捕获组保留前置字符，等价实现两侧不是单词字符。
  static final RegExp _italicStar =
      RegExp(r'(^|[^\w*])\*([^*\n]+)\*(?![\w*])');
  static final RegExp _italicUnderscore =
      RegExp(r'(^|[^\w])_([^_\n]+)_(?![\w])');

  /// 整段去壳，行间保留换行。
  static String plain(String raw) =>
      raw.split('\n').map(stripLine).join('\n');

  /// 单行去壳。
  static String stripLine(String line) {
    var s = line.trimLeft();

    // 块级标记可能叠多层，循环剥到没有为止。
    var changed = true;
    while (changed) {
      changed = false;
      for (final pattern in _linePrefixes) {
        final m = pattern.firstMatch(s);
        if (m != null && m.start == 0) {
          s = s.substring(m.end);
          changed = true;
          break;
        }
      }
    }

    s = s.replaceAllMapped(_image, (_) => '');
    s = s.replaceAllMapped(_wikiLink, (m) {
      final label = m.group(2);
      if (label != null && label.isNotEmpty) return label;
      return m.group(1) ?? '';
    });
    s = s.replaceAllMapped(_link, (m) => m.group(1) ?? '');
    s = s.replaceAllMapped(_code, (m) => m.group(1) ?? '');
    s = s.replaceAllMapped(_boldStar, (m) => m.group(1) ?? '');
    s = s.replaceAllMapped(_boldUnderscore, (m) => m.group(1) ?? '');
    s = s.replaceAllMapped(_strike, (m) => m.group(1) ?? '');
    s = s.replaceAllMapped(_italicStar, (m) => '${m.group(1)}${m.group(2)}');
    s = s.replaceAllMapped(
      _italicUnderscore,
      (m) => '${m.group(1)}${m.group(2)}',
    );
    return s.trim();
  }
}
