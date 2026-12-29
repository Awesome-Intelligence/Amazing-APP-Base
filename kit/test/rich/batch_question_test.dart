import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

TextAnnotation _a(
  String id, {
  String quote = '片段',
  String? question = '问题',
  AnnotationState state = AnnotationState.active,
}) => TextAnnotation(
  id: id,
  documentId: 'doc',
  start: 0,
  end: quote.length,
  quote: quote,
  prefix: '',
  suffix: '',
  question: question,
  state: state,
);

void main() {
  group('BatchQuestionContract 多标注批问契约', () {
    test('candidates 只挑 active 且有非空问题的标注（保持顺序）', () {
      final all = [
        _a('1'),
        _a('2', question: null),
        _a('3', question: '  '),
        _a('4', state: AnnotationState.orphan),
        _a('5', question: '另一个问题'),
      ];
      expect(
        BatchQuestionContract.candidates(all).map((a) => a.id).toList(),
        ['1', '5'],
      );
    });

    test('buildPrompt 按序号编号、带原文与问题；原文超长截断', () {
      final prompt = BatchQuestionContract.buildPrompt(
        answerText: '原文内容',
        annotations: [
          _a('a1', quote: '片段一', question: '问一'),
          _a('a2', quote: '片段二', question: '问二'),
        ],
      );
      expect(prompt, contains('【原文】'));
      expect(prompt, contains('原文内容'));
      expect(prompt, contains('1. annotationId=a1'));
      expect(prompt, contains('片段：「片段一」'));
      expect(prompt, contains('问题：问一'));
      expect(prompt, contains('2. annotationId=a2'));
      expect(prompt, contains('只返回一个 JSON 数组'));

      final long = 'x' * (BatchQuestionContract.maxAnswerContextChars + 50);
      final truncated = BatchQuestionContract.buildPrompt(
        answerText: long,
        annotations: [_a('a1')],
      );
      expect(truncated, contains('原文过长'));
      expect(
        truncated.contains('x' * (BatchQuestionContract.maxAnswerContextChars + 1)),
        isFalse,
      );
    });

    test('parse：JSON 数组（含围栏 / 包装 / index 别名 / 多条忽略）', () {
      final annotations = [_a('a1'), _a('a2'), _a('a3')];
      final direct = BatchQuestionContract.parse(
        '[{"annotationId":"a1","answer":"答一"},{"annotationId":"a2","answer":"答二"}]',
        annotations,
      );
      expect(direct.answersByAnnotationId, {'a1': '答一', 'a2': '答二'});
      expect(direct.missingIds, ['a3']);
      expect(direct.ignoredExtra, 0);

      final fenced = BatchQuestionContract.parse(
        '说明文字\n```json\n{"answers":[{"id":"a1","text":"答一"},{"index":2,"answer":"答二"},{"annotationId":"zzz","answer":"多"}]}\n```\n结束',
        annotations,
      );
      expect(fenced.answersByAnnotationId, {'a1': '答一', 'a2': '答二'});
      expect(fenced.missingIds, ['a3']);
      expect(fenced.ignoredExtra, 1);
    });

    test('parse：JSON 失败回退按序号纯文本（1. / [1] / 【1】 / ① + 续行）', () {
      final annotations = [_a('a1'), _a('a2'), _a('a3')];
      final numbered = BatchQuestionContract.parse(
        '1. 答一\n续行\n[2] 答二\n【3】答三',
        annotations,
      );
      expect(numbered.answersByAnnotationId['a1'], '答一\n续行');
      expect(numbered.answersByAnnotationId['a2'], '答二');
      expect(numbered.answersByAnnotationId['a3'], '答三');

      final circled = BatchQuestionContract.parse(
        '①第一\n②第二\n4. 多余',
        [_a('a1'), _a('a2')],
      );
      expect(circled.answersByAnnotationId, {'a1': '第一', 'a2': '第二'});
      expect(circled.ignoredExtra, 1);
    });

    test('parse：坏格式/空响应 → 全部 missing，不抛错', () {
      final annotations = [_a('a1'), _a('a2')];
      for (final bad in ['', '完全不是答案', '{"answers": []}']) {
        final r = BatchQuestionContract.parse(bad, annotations);
        expect(r.answersByAnnotationId, isEmpty);
        expect(r.missingIds, ['a1', 'a2']);
      }
    });

    test('BatchParseResult 字段可读', () {
      const r = BatchParseResult(
        answersByAnnotationId: {'a': 'b'},
        missingIds: ['c'],
        ignoredExtra: 2,
      );
      expect(r.answersByAnnotationId['a'], 'b');
      expect(r.missingIds, ['c']);
      expect(r.ignoredExtra, 2);
    });
  });
}
