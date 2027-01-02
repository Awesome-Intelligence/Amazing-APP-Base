import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

/// 切句契约：句末标点/换行切句、超长句在软标点再拆、range 映射回原文不丢字
/// （拼接还原测试）、段落序号、规范化只改朗读文本不改显示文本、停顿声明。
void main() {
  group('TtsSegmenter 切句与 range 还原', () {
    test('。！？与换行切句，段落序号随换行递增，拼接严格还原原文', () {
      const text = '第一句。第二句！第三句？\n\n第二段第一句。\n第二段第二句';
      final doc = TtsDocument.fromText(id: 'd1', text: text);
      expect(doc.sentences.map((s) => s.displayText).toList(), [
        '第一句。',
        '第二句！',
        '第三句？',
        '第二段第一句。',
        '第二段第二句',
      ]);
      expect(doc.sentences.map((s) => s.paragraphIndex).toList(), [0, 0, 0, 1, 2]);
      expect(doc.rangesMatchDisplay, isTrue);
      expect(doc.reconstructSource(), text);
      expect(doc.sentences.map((s) => s.index).toList(), [0, 1, 2, 3, 4]);
      expect(doc.isEmpty, isFalse);
      expect(doc.length, 5);
    });

    test('句末标点后的后引号/括号并进同一句；连续感叹号不拆散', () {
      const text = '他说：“你好。”然后走了。真的吗？！';
      final doc = TtsDocument.fromText(id: 'd2', text: text);
      expect(doc.sentences.map((s) => s.displayText).toList(), [
        '他说：“你好。”',
        '然后走了。',
        '真的吗？！',
      ]);
      expect(doc.reconstructSource(), text);
    });

    test('单句超过 100 字在 ，；： 软标点再拆，每句不超上限且不丢字', () {
      final clause = '这是一段用来测试软标点拆句的较长分句';
      final long = List.filled(8, '$clause，').join() + '最后收尾。';
      expect(long.length, greaterThan(100));
      final doc = TtsDocument.fromText(id: 'd3', text: long);
      expect(doc.sentences.length, greaterThan(1));
      for (final s in doc.sentences) {
        expect(s.displayText.length, lessThanOrEqualTo(100), reason: s.displayText);
        // 拆点落在逗号后（除了最后一段）。
        if (s.index < doc.sentences.length - 1) {
          expect(s.displayText.endsWith('，'), isTrue, reason: s.displayText);
        }
      }
      expect(doc.sentences.map((s) => s.displayText).join(), long);
      expect(doc.reconstructSource(), long);
      expect(doc.rangesMatchDisplay, isTrue);
    });

    test('无标点超长句硬切，不拆 UTF-16 代理对，range 仍可还原', () {
      final emojiRun = '你${'😀' * 60}'; // 1 + 120 码元
      final doc = TtsDocument.fromText(
        id: 'd4',
        text: emojiRun,
        softSentenceLimit: 50,
      );
      expect(doc.sentences.length, greaterThan(1));
      for (final s in doc.sentences) {
        final lastUnit = s.displayText.codeUnitAt(s.displayText.length - 1);
        expect(lastUnit >= 0xD800 && lastUnit <= 0xDBFF, isFalse);
        expect(s.displayText.length, lessThanOrEqualTo(50));
      }
      expect(doc.reconstructSource(), emojiRun);
      expect(doc.rangesMatchDisplay, isTrue);
    });

    test('规范化只改朗读文本，显示文本/range 保持原文', () {
      const text = '模型包 87.5 MB。版本 v2.1.3 用 API 加载。';
      final doc = TtsDocument.fromText(
        id: 'd5',
        text: text,
        languageTag: 'zh-CN',
      );
      expect(doc.rangesMatchDisplay, isTrue);
      expect(doc.reconstructSource(), text);
      expect(doc.sentences[0].displayText, '模型包 87.5 MB。');
      expect(doc.sentences[0].text, contains('八十七点五兆字节'));
      expect(doc.sentences[0].text, isNot(contains('MB')));
      expect(doc.sentences[1].displayText, contains('v2.1.3'));
      expect(doc.sentences[1].text, contains('版本二点一点三'));
      expect(doc.sentences[1].text, contains('接口'));
      // 原文切片与 displayText 一致。
      final s0 = doc.sentences[0];
      expect(text.substring(s0.start, s0.end), s0.displayText);
    });

    test('normalize=false 时朗读文本等于显示文本', () {
      final doc = TtsDocument.fromText(
        id: 'd6',
        text: '共 10 MB。',
        normalize: false,
      );
      expect(doc.sentences.single.text, '共 10 MB。');
    });

    test('空文本 / 纯空白：空文档，不崩', () {
      final empty = TtsDocument.fromText(id: 'e', text: '   \n\n ');
      expect(empty.isEmpty, isTrue);
      expect(empty.length, 0);
      expect(empty.reconstructSource(), '   \n\n ');
      expect(empty.estimatedDurationMs, 0);
      expect(empty.sentenceStartOffsetsMs, isEmpty);
    });
  });

  group('TtsDocument 预估与内容哈希', () {
    test('预计时长与每句累计偏移', () {
      final doc = TtsDocument.fromText(id: 'd7', text: '你好世界。再见世界！');
      final firstMs = TtsDuration.estimateMs(doc.sentences[0].text);
      final secondMs = TtsDuration.estimateMs(doc.sentences[1].text);
      expect(doc.sentences[0].estimatedDurationMs, firstMs);
      expect(doc.sentences[1].estimatedDurationMs, secondMs);
      expect(doc.estimatedDurationMs, firstMs + secondMs);
      expect(doc.sentenceStartOffsetsMs, [0, firstMs]);
    });

    test('内容哈希确定、随文本变化', () {
      expect(TtsContentHash.compute('abc'), TtsContentHash.compute('abc'));
      expect(
        TtsContentHash.compute('abc'),
        isNot(TtsContentHash.compute('abd')),
      );
      final a = TtsDocument.fromText(id: 'x', text: '同一篇。');
      final b = TtsDocument.fromText(id: 'y', text: '同一篇。');
      final c = TtsDocument.fromText(id: 'y', text: '另一篇。');
      expect(a.contentHash, b.contentHash);
      expect(a.contentHash, isNot(c.contentHash));
    });
  });

  group('TtsPlaybackOptions 停顿声明', () {
    test('同段句间用 sentenceGap，跨段用 paragraphGap，末句为 0', () {
      const options = TtsPlaybackOptions(
        sentenceGap: Duration(milliseconds: 160),
        paragraphGap: Duration(milliseconds: 420),
      );
      const a = TtsSentence(
        index: 0,
        text: 'a',
        displayText: 'a',
        start: 0,
        end: 1,
        paragraphIndex: 0,
      );
      const b = TtsSentence(
        index: 1,
        text: 'b',
        displayText: 'b',
        start: 1,
        end: 2,
        paragraphIndex: 0,
      );
      const c = TtsSentence(
        index: 2,
        text: 'c',
        displayText: 'c',
        start: 2,
        end: 3,
        paragraphIndex: 1,
      );
      expect(options.postDelayMsFor(a, b), 160);
      expect(options.postDelayMsFor(a, c), 420);
      expect(options.postDelayMsFor(c, null), 0);
      expect(a.length, 1);
      expect(a.copyWith(index: 9).index, 9);
    });
  });
}
