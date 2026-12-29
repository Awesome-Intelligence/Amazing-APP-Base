import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

void main() {
  group('RichDocument 连续富文本文档模型', () {
    test('解析 Markdown 为连续 plainText + 块区间 + 全局行内样式', () {
      const raw = '''
# 标题

第一段有**粗体**、*斜体*、`代码`、~~删除~~和[链接](https://example.com)。

- 列表一
- 列表二

```dart
final x = 1;
```

| a | b |
| - | - |
''';
      final doc = RichDocument.parse(raw, documentId: 'doc-1');
      expect(doc.isEmpty, isFalse);
      // 标记符不进 plainText。
      expect(doc.plainText, isNot(contains('**')));
      expect(doc.plainText, isNot(contains('##')));
      expect(doc.plainText, contains('标题'));
      expect(doc.plainText, contains('• 列表一'));
      expect(doc.plainText, contains('final x = 1;'));
      expect(doc.plainText, contains('| a | b |'));
      // 块类型与范围。
      expect(doc.blocks.map((b) => b.type).toList(), [
        RichBlockType.heading,
        RichBlockType.paragraph,
        RichBlockType.listItem,
        RichBlockType.listItem,
        RichBlockType.code,
        RichBlockType.table,
      ]);
      for (final b in doc.blocks) {
        expect(b.start, greaterThanOrEqualTo(0));
        expect(b.end, greaterThanOrEqualTo(b.start));
        expect(b.end, lessThanOrEqualTo(doc.plainText.length));
        expect(doc.plainText.substring(b.start, b.end), isNotEmpty);
      }
      // 块 id 稳定：docId-b{index}。
      expect(doc.blocks.first.id, 'doc-1-b0');
      // 行内样式换算到全局偏移后仍指向原文。
      RichInlineStyleRange rangeOf(RichInlineStyle style) =>
          doc.inlineStyles.firstWhere((s) => s.style == style);
      expect(
        doc.plainText.substring(
          rangeOf(RichInlineStyle.bold).start,
          rangeOf(RichInlineStyle.bold).end,
        ),
        '粗体',
      );
      expect(
        doc.plainText.substring(
          rangeOf(RichInlineStyle.italic).start,
          rangeOf(RichInlineStyle.italic).end,
        ),
        '斜体',
      );
      expect(
        doc.plainText.substring(
          rangeOf(RichInlineStyle.code).start,
          rangeOf(RichInlineStyle.code).end,
        ),
        '代码',
      );
      expect(
        doc.plainText.substring(
          rangeOf(RichInlineStyle.strikethrough).start,
          rangeOf(RichInlineStyle.strikethrough).end,
        ),
        '删除',
      );
      expect(
        doc.plainText.substring(
          rangeOf(RichInlineStyle.link).start,
          rangeOf(RichInlineStyle.link).end,
        ),
        '链接',
      );
    });

    test('列表项紧贴、段落间空行；空文本返回 empty', () {
      final doc = RichDocument.parse(
        '段落一\n\n- 项一\n- 项二\n\n段落二',
        documentId: 'd',
      );
      expect(doc.plainText, contains('段落一\n• 项一\n• 项二\n\n段落二'));
      expect(RichDocument.parse('   ', documentId: 'd').isEmpty, isTrue);
      expect(RichDocument.empty.isEmpty, isTrue);
    });

    test('toJson / fromJson 往返；非法数据容错返回 null 或跳过', () {
      final doc = RichDocument.parse(
        '# 标题\n\n**加粗**正文',
        documentId: 'm',
      );
      final restored = RichDocument.fromJson(doc.toJson());
      expect(restored, isNotNull);
      expect(restored!.plainText, doc.plainText);
      expect(restored.blocks.length, doc.blocks.length);
      expect(restored.inlineStyles.length, doc.inlineStyles.length);
      expect(restored.inlineStyles.first.style, RichInlineStyle.bold);
      expect(RichDocument.fromJson(null), isNull);
      expect(RichDocument.fromJson({'plainText': 1}), isNull);
      // 越界块/样式被丢弃。
      final tolerant = RichDocument.fromJson({
        'plainText': 'abc',
        'blocks': [
          {'id': 'b0', 'type': 'paragraph', 'start': 0, 'end': 9},
        ],
        'inlineStyles': [
          {'start': 0, 'end': 9, 'style': 'bold'},
        ],
      });
      expect(tolerant!.blocks, isEmpty);
      expect(tolerant.inlineStyles, isEmpty);
    });

    test('blockAt 返回包含偏移的块', () {
      final doc = RichDocument.parse('第一段\n\n第二段', documentId: 'd');
      final second = doc.blocks[1];
      expect(doc.blockAt(second.start)!.id, second.id);
      expect(doc.blockAt(doc.plainText.length), isNotNull);
    });
  });
}
