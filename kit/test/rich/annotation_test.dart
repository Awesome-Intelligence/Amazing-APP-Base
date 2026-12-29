import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

const _text = '光合作用是绿色植物利用光能合成有机物的过程。'
    '叶绿体是完成这一过程的场所，它含有的叶绿素能吸收光能。'
    '这一过程把光能转变成化学能。';

TextAnnotation _make({
  String id = 'a1',
  String quote = '叶绿体是完成这一过程的场所',
  String prefix = '',
  String suffix = '',
  int start = 0,
  int end = 0,
  String? question,
  String? answerId,
  AnnotationState state = AnnotationState.active,
}) => TextAnnotation(
  id: id,
  documentId: 'doc',
  start: start,
  end: end,
  quote: quote,
  prefix: prefix,
  suffix: suffix,
  question: question,
  answerId: answerId,
  state: state,
);

void main() {
  group('标注数据模型', () {
    test('create 截取 quote 与 ≤32 上下文；空选区抛错', () {
      final start = _text.indexOf('叶绿体');
      final end = start + '叶绿体'.length;
      final a = TextAnnotation.create(
        id: 'a1',
        documentId: 'doc',
        documentText: _text,
        start: start,
        end: end,
        question: '  它做什么？  ',
      );
      expect(a.quote, '叶绿体');
      expect(a.question, '它做什么？');
      expect(a.hasQuestion, isTrue);
      expect(a.prefix.length, lessThanOrEqualTo(annotationContextLimit));
      expect(a.suffix.length, lessThanOrEqualTo(annotationContextLimit));
      expect(_text.substring(start - a.prefix.length, start), a.prefix);
      expect(_text.substring(end, end + a.suffix.length), a.suffix);
      expect(a.isActive, isTrue);
      expect(
        () => TextAnnotation.create(
          id: 'x',
          documentId: 'doc',
          documentText: _text,
          start: 5,
          end: 5,
        ),
        throwsArgumentError,
      );
      // 纯高亮（空问题）不参与批问。
      final h = TextAnnotation.create(
        id: 'h',
        documentId: 'doc',
        documentText: _text,
        start: 0,
        end: 4,
        question: '   ',
      );
      expect(h.question, isNull);
      expect(h.hasQuestion, isFalse);
    });

    test('JSON 往返 + 兼容旧键 messageId；旧块模型条目返回 null', () {
      final a = _make(question: '问', answerId: 'ans-1').withAnswer('ans-2');
      expect(a.answerId, 'ans-2');
      final json = a.toJson();
      expect(json['anchorVersion'], annotationAnchorVersion);
      expect(json['documentId'], 'doc');
      final back = TextAnnotation.fromJson(json);
      expect(back, isNotNull);
      expect(back!.id, a.id);
      expect(back.documentId, 'doc');
      expect(back.question, '问');
      expect(back.answerId, 'ans-2');
      expect(back.state, AnnotationState.active);

      final legacyKey = Map<String, Object?>.from(json)
        ..remove('documentId')
        ..['messageId'] = 'm';
      expect(TextAnnotation.fromJson(legacyKey)!.documentId, 'm');

      final legacyBlock = {
        'id': 'a',
        'messageId': 'm',
        'blockId': 'b0',
        'start': 0,
        'end': 2,
        'quote': 'ab',
      };
      expect(TextAnnotation.fromJson(legacyBlock), isNull);
      expect(TextAnnotation.fromJson('bad'), isNull);
    });

    test('AnnotationRange 相等性与 isValid；circledNumber 边界', () {
      expect(const AnnotationRange(1, 3).isValid, isTrue);
      expect(const AnnotationRange(3, 3).isValid, isFalse);
      expect(const AnnotationRange(1, 3), const AnnotationRange(1, 3));
      expect(const AnnotationRange(1, 3).hashCode, const AnnotationRange(1, 3).hashCode);
      expect(circledNumber(1), '①');
      expect(circledNumber(20), '⑳');
      expect(circledNumber(21), '㉑');
      expect(circledNumber(35), '㉟');
      expect(circledNumber(36), '㊱');
      expect(circledNumber(50), '㊿');
      expect(circledNumber(51), '(51)');
    });
  });

  group('AnnotationAnchor 锚定级联', () {
    test('偏移 + quote 命中：保持原偏移 active', () {
      final start = _text.indexOf('叶绿体是完成这一过程的场所');
      final a = _make(
        start: start,
        end: start + '叶绿体是完成这一过程的场所'.length,
      );
      final anchored = AnnotationAnchor.anchor(annotation: a, text: _text);
      expect(anchored.isActive, isTrue);
      expect(anchored.start, start);
    });

    test('偏移漂移：按 quote + 上下文消歧重锚并更新上下文', () {
      final quote = '叶绿体是完成这一过程的场所';
      final moved = '前言。$quote。后记。';
      final a = _make(prefix: '前言。', suffix: '。后记。', start: 0, end: 3);
      final anchored = AnnotationAnchor.anchor(annotation: a, text: moved);
      expect(anchored.isActive, isTrue);
      expect(anchored.start, 3);
      expect(moved.substring(anchored.start, anchored.end), quote);
      expect(anchored.prefix, '前言。');
      expect(anchored.suffix, '。后记。');
    });

    test('同分歧义：宁可不定位，标 orphan', () {
      final doc = '甲乙。同一个句子。丙丁。同一个句子。戊己。';
      final a = _make(quote: '同一个句子', prefix: '', suffix: '', start: -1);
      final anchored = AnnotationAnchor.anchor(annotation: a, text: doc);
      expect(anchored.state, AnnotationState.orphan);
    });

    test('上下文可打破歧义：唯一最高分重锚', () {
      final doc = '第一处上下文：关键句。第二处上下文：关键句。';
      final a = _make(
        quote: '关键句',
        prefix: '第二处上下文：',
        suffix: '。',
        start: -1,
      );
      final anchored = AnnotationAnchor.anchor(annotation: a, text: doc);
      expect(anchored.isActive, isTrue);
      expect(anchored.start, doc.lastIndexOf('关键句'));
    });

    test('找不到 quote / 原文为空 → orphan，保留原字段', () {
      final a = _make(quote: '不存在的句子', question: '问');
      final missing = AnnotationAnchor.anchor(annotation: a, text: _text);
      expect(missing.state, AnnotationState.orphan);
      expect(missing.question, '问');
      final empty = AnnotationAnchor.anchor(annotation: a, text: '');
      expect(empty.state, AnnotationState.orphan);
    });

    test('anchorAll 对多条标注逐条跑级联', () {
      final q1 = '叶绿体是完成这一过程的场所';
      final q2 = '这一过程把光能转变成化学能';
      final s1 = _text.indexOf(q1);
      final s2 = _text.indexOf(q2);
      final list = [
        _make(id: '1', quote: q1, start: s1, end: s1 + q1.length),
        _make(id: '2', quote: q2, start: 0, end: 0),
        _make(id: '3', quote: '无此句'),
      ];
      final result = AnnotationAnchor.anchorAll(list, _text);
      expect(result[0].isActive, isTrue);
      expect(result[1].isActive, isTrue);
      expect(result[1].start, s2);
      expect(result[2].state, AnnotationState.orphan);
    });
  });

  group('AnnotationMigration 旧块模型迁移', () {
    final document = RichDocument.parse(
      '第一段正文。\n\n叶绿体是完成这一过程的场所。',
      documentId: 'doc',
    );

    test('块内偏移精确定位 → active 连续文本偏移', () {
      final block = document.blocks[1];
      final legacy = {
        'id': 'old-1',
        'messageId': 'doc',
        'blockId': block.id,
        'start': 0,
        'end': 3,
        'quote': '叶绿体',
        'question': '问',
        'answerId': 'ans',
      };
      final migrated = AnnotationMigration.fromLegacyJson(
        legacy,
        document: document,
      );
      expect(migrated, isNotNull);
      expect(migrated!.isActive, isTrue);
      expect(migrated.start, block.start);
      expect(document.plainText.substring(migrated.start, migrated.end), '叶绿体');
      expect(migrated.question, '问');
      expect(migrated.answerId, 'ans');
      expect(migrated.prefix.length, lessThanOrEqualTo(annotationContextLimit));
    });

    test('块不存在/偏移漂移：按 quote + 上下文在全文重找', () {
      final legacy = {
        'id': 'old-2',
        'documentId': 'doc',
        'blockId': 'gone',
        'start': 99,
        'end': 102,
        'quote': '叶绿体',
        'prefix': '第一段正文。\n\n',
        'suffix': '是完成',
      };
      final migrated = AnnotationMigration.fromLegacyJson(
        legacy,
        document: document,
      );
      expect(migrated!.isActive, isTrue);
      expect(
        document.plainText.substring(migrated.start, migrated.end),
        '叶绿体',
      );
    });

    test('失配保留 quote/问题/答案并标 orphan；非法条目返回 null', () {
      final legacy = {
        'id': 'old-3',
        'messageId': 'doc',
        'blockId': 'gone',
        'start': 0,
        'end': 2,
        'quote': '不存在',
        'question': '问',
      };
      final migrated = AnnotationMigration.fromLegacyJson(
        legacy,
        document: document,
      );
      expect(migrated!.state, AnnotationState.orphan);
      expect(migrated.quote, '不存在');
      expect(migrated.question, '问');
      expect(
        AnnotationMigration.fromLegacyJson({'id': 1}, document: document),
        isNull,
      );
    });
  });
}
