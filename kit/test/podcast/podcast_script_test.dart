import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

/// 播客脚本契约：节目/逐句模型、JSON 序列化校验与降级（修复/拒绝）、
/// 模型输出不合规时的文案键口径、prompt 模板（目标字数/深度/结构）。
void main() {
  final now = DateTime.utc(2027, 1, 2, 9);

  PodcastEpisode sampleEpisode() => PodcastEpisode(
    id: 'ep-001',
    topic: '为什么好记性不如烂笔头',
    title: '烂笔头的力量',
    durationTier: PodcastDurationTier.five,
    depth: PodcastDepth.intro,
    createdAt: now,
    status: PodcastStatus.ready,
    sentences: const [
      PodcastSentence(
        text: '先说结论：记下来比只靠脑子更可靠。',
        estimatedDurationMs: 5000,
        paragraphIndex: 0,
      ),
      PodcastSentence(
        text: '因为大脑擅长联想，却不擅长原样保存。',
        estimatedDurationMs: 4500,
        paragraphIndex: 0,
      ),
      PodcastSentence(
        text: '写下来之后，你就有了第二个大脑。',
        estimatedDurationMs: 4200,
        paragraphIndex: 1,
      ),
    ],
  );

  group('PodcastDurationTier / PodcastDepth 解析', () {
    test('时长档目标字数口径：5/10/15 分钟 → 1300/2600/3900（精确 1316/2632/3947）', () {
      expect(PodcastDurationTier.values.map((t) => t.minutes), [5, 10, 15]);
      expect(PodcastDurationTier.values.map((t) => t.targetChars), [1300, 2600, 3900]);
      expect(PodcastDurationTier.values.map((t) => t.exactChars), [1316, 2632, 3947]);
      expect(PodcastDurationTier.five.targetDurationMs, 300000);
      expect(PodcastDurationTier.tryParse(5), PodcastDurationTier.five);
      expect(PodcastDurationTier.tryParse('10'), PodcastDurationTier.ten);
      expect(PodcastDurationTier.tryParse('15min'), PodcastDurationTier.fifteen);
      expect(PodcastDurationTier.tryParse('15分钟'), PodcastDurationTier.fifteen);
      expect(PodcastDurationTier.tryParse('20'), isNull);
      expect(PodcastDurationTier.tryParse(null), isNull);
    });

    test('深度档解析中英文', () {
      expect(PodcastDepth.tryParse('intro'), PodcastDepth.intro);
      expect(PodcastDepth.tryParse('入门'), PodcastDepth.intro);
      expect(PodcastDepth.tryParse('advanced'), PodcastDepth.advanced);
      expect(PodcastDepth.tryParse('进阶'), PodcastDepth.advanced);
      expect(PodcastDepth.tryParse('expert'), PodcastDepth.advanced);
      expect(PodcastDepth.tryParse('whatever'), isNull);
    });
  });

  group('PodcastEpisode JSON 往返与朗读文档转换', () {
    test('toJson → fromJson 字段一致', () {
      final episode = sampleEpisode();
      final decoded = PodcastEpisode.fromJson(
        jsonDecode(jsonEncode(episode.toJson())),
      )!;
      expect(decoded.id, episode.id);
      expect(decoded.topic, episode.topic);
      expect(decoded.title, episode.title);
      expect(decoded.durationTier, PodcastDurationTier.five);
      expect(decoded.depth, PodcastDepth.intro);
      expect(decoded.createdAt, now);
      expect(decoded.status, PodcastStatus.ready);
      expect(decoded.sentences, episode.sentences);
      expect(decoded.totalEstimatedDurationMs, 13700);
      expect(decoded.isSingleSpeaker, isTrue);
      expect(decoded.speakers, ['host']);
    });

    test('fromJson 坏数据容错：缺关键字段 null，坏句子跳过', () {
      expect(PodcastEpisode.fromJson(null), isNull);
      expect(PodcastEpisode.fromJson({'id': 'x'}), isNull);
      final raw = sampleEpisode().toJson();
      raw['sentences'] = [
        {'speaker': 'host', 'text': '留住的一句。'},
        {'text': ''},
        '字符串条目也算一句',
        42,
      ];
      final decoded = PodcastEpisode.fromJson(raw)!;
      expect(decoded.sentences.map((s) => s.text).toList(), [
        '留住的一句。',
        '字符串条目也算一句',
      ]);
      final noDuration = PodcastSentence.fromJson({'text': '一句话'});
      expect(noDuration!.estimatedDurationMs, greaterThan(0));
      expect(noDuration.speaker, 'host');
    });

    test('toTtsDocument：显示文本不改、朗读文本规范化、range 还原', () {
      final episode = PodcastEpisode(
        id: 'ep-2',
        topic: '存储',
        durationTier: PodcastDurationTier.five,
        depth: PodcastDepth.intro,
        createdAt: now,
        status: PodcastStatus.ready,
        sentences: const [
          PodcastSentence(text: '模型包 87.5 MB，用 API 加载。'),
          PodcastSentence(text: '第二段在这里。', paragraphIndex: 1),
        ],
      );
      final doc = episode.toTtsDocument();
      expect(doc.id, 'ep-2');
      expect(doc.title, '存储');
      expect(doc.sentences.length, 2);
      expect(doc.sentences[0].displayText, '模型包 87.5 MB，用 API 加载。');
      expect(doc.sentences[0].text, contains('八十七点五兆字节'));
      expect(doc.sentences[0].text, contains('接口'));
      expect(doc.sentences[1].paragraphIndex, 1);
      expect(doc.rangesMatchDisplay, isTrue);
      expect(doc.reconstructSource(), sourceOf(episode));
      expect(doc.sentenceStartOffsetsMs.length, 2);
      expect(doc.estimatedDurationMs, greaterThan(0));
    });
  });

  group('PodcastScriptValidator', () {
    test('合格单人脚本无问题', () {
      expect(PodcastScriptValidator.validate(sampleEpisode()), isEmpty);
    });

    test('空主题 / 空句子 / 多说话人 / 超长句 → 对应问题码与文案键', () {
      final bad = PodcastEpisode(
        id: 'bad',
        topic: '  ',
        durationTier: PodcastDurationTier.ten,
        depth: PodcastDepth.advanced,
        createdAt: now,
        status: PodcastStatus.draft,
        sentences: [
          PodcastSentence(speaker: 'host', text: 'a' * 350),
          const PodcastSentence(speaker: 'guest', text: '你好。'),
        ],
      );
      final issues = PodcastScriptValidator.validate(bad);
      final codes = issues.map((i) => i.code).toList();
      expect(codes, contains(PodcastIssueCode.emptyTopic));
      expect(codes, contains(PodcastIssueCode.multiSpeakerNotSupported));
      expect(codes, contains(PodcastIssueCode.sentenceTooLong));
      expect(
        issues.firstWhere((i) => i.code == PodcastIssueCode.emptyTopic).messageKey,
        'podcast.issue.emptyTopic',
      );
      final empty = bad.copyWith(sentences: const [], topic: 'ok');
      expect(
        PodcastScriptValidator.validate(empty).map((i) => i.code),
        contains(PodcastIssueCode.emptySentences),
      );
    });
  });

  group('PodcastScriptCodec.parseModelOutput 修复与拒绝', () {
    PodcastParseResult parse(
      String raw, {
      String topic = '睡前听一点科学',
      PodcastDurationTier tier = PodcastDurationTier.five,
      PodcastDepth depth = PodcastDepth.intro,
    }) => PodcastScriptCodec.parseModelOutput(
      raw,
      topic: topic,
      durationTier: tier,
      depth: depth,
      now: now,
      id: 'id-1',
    );

    test('标准 JSON：解析成功，补算预计时长，id/时间/档位落位', () {
      final raw = jsonEncode({
        'title': '科学小夜曲',
        'sentences': [
          {'speaker': 'host', 'text': '先说结论，水到零度会结冰。'},
          {'speaker': 'host', 'text': '这是因为水分子排列成晶体。'},
        ],
      });
      final result = parse(raw);
      expect(result.ok, isTrue);
      expect(result.warnings, isEmpty);
      final ep = result.episode!;
      expect(ep.id, 'id-1');
      expect(ep.topic, '睡前听一点科学');
      expect(ep.title, '科学小夜曲');
      expect(ep.durationTier, PodcastDurationTier.five);
      expect(ep.depth, PodcastDepth.intro);
      expect(ep.createdAt, now);
      expect(ep.status, PodcastStatus.ready);
      expect(ep.sentences.length, 2);
      expect(ep.sentences.every((s) => s.estimatedDurationMs > 0), isTrue);
      expect(ep.sentences.every((s) => s.speaker == 'host'), isTrue);
    });

    test('markdown 代码围栏 / 前后解释文字 / 尾逗号都能修复并记告警', () {
      final fenced = parse(
        '好的，下面是脚本：\n```json\n{"title":"T","sentences":[{"text":"第一句。"},]}\n```\n希望喜欢。',
      );
      expect(fenced.ok, isTrue);
      expect(
        fenced.warnings.map((w) => w.code),
        containsAll([
          PodcastIssueCode.fencedOutputStripped,
          PodcastIssueCode.trailingCommaRepaired,
        ]),
      );
      expect(fenced.episode!.sentences.single.text, '第一句。');

      final surrounded = parse(
        '这是结果：{"sentences":["第一句。","第二句！"]} 请查收',
      );
      expect(surrounded.ok, isTrue);
      expect(surrounded.episode!.sentences.length, 2);
      expect(surrounded.episode!.sentences.first.speaker, 'host');
    });

    test('空条目/非法条目丢弃并告警；超长句按软标点拆句不丢字', () {
      final overlong = List.filled(24, '这是一段用来凑长句的文字分句').join('，') + '。';
      expect(overlong.length, greaterThan(300));
      final raw = jsonEncode({
        'sentences': [
          {'text': '正常一句。'},
          {'text': '   '},
          {'text': 123},
          '纯字符串一句。',
          {'text': overlong},
        ],
      });
      final result = parse(raw);
      expect(result.ok, isTrue);
      final codes = result.warnings.map((w) => w.code).toList();
      expect(codes, contains(PodcastIssueCode.emptyItemDropped));
      expect(codes, contains(PodcastIssueCode.invalidItemDropped));
      expect(codes, contains(PodcastIssueCode.longSentenceSplit));
      final ep = result.episode!;
      expect(ep.sentences.first.text, '正常一句。');
      expect(ep.sentences[1].text, '纯字符串一句。');
      final splitPieces = ep.sentences
          .where((s) => s.text != '正常一句。' && s.text != '纯字符串一句。')
          .map((s) => s.text)
          .toList();
      expect(splitPieces.length, greaterThan(1));
      expect(splitPieces.join(), overlong);
      expect(splitPieces.every((t) => t.length <= 100), isTrue);
    });

    test('多说话人（MVP 单人）统一归并到第一个说话人并告警', () {
      final raw = jsonEncode({
        'sentences': [
          {'speaker': 'host', 'text': '第一句。'},
          {'speaker': 'guest', 'text': '第二句。'},
        ],
      });
      final result = parse(raw);
      expect(result.ok, isTrue);
      expect(
        result.warnings.map((w) => w.code),
        contains(PodcastIssueCode.multiSpeakerCoerced),
      );
      expect(result.episode!.sentences.map((s) => s.speaker).toSet(), {'host'});
    });

    test('拒绝口径：只给文案键 + 内部诊断，不把原始报错抛给用户', () {
      final empty = parse('   ');
      expect(empty.ok, isFalse);
      expect(empty.episode, isNull);
      expect(empty.userMessageKey, PodcastScriptCodec.errorUnreadable);

      final garbage = parse('这不是 JSON');
      expect(garbage.ok, isFalse);
      expect(garbage.userMessageKey, PodcastScriptCodec.errorUnreadable);
      expect(garbage.debugReason, isNotNull);

      final listRoot = parse('[1,2,3]');
      expect(listRoot.ok, isFalse);
      expect(listRoot.userMessageKey, PodcastScriptCodec.errorInvalidRoot);

      final noSentences = parse('{"title":"只有标题"}');
      expect(noSentences.ok, isFalse);
      expect(noSentences.userMessageKey, PodcastScriptCodec.errorMissingSentences);

      final allEmpty = parse('{"sentences":[{"text":"  "},"",{"text":5}]}');
      expect(allEmpty.ok, isFalse);
      expect(allEmpty.userMessageKey, PodcastScriptCodec.errorEmptyScript);
    });
  });

  group('PodcastPromptBuilder', () {
    test('中文入门 5 分钟：目标字数/区间/深度/风格/JSON 结构齐全', () {
      final spec = PodcastPromptBuilder.build(
        topic: '为什么天空是蓝的',
        duration: PodcastDurationTier.five,
        depth: PodcastDepth.intro,
      );
      expect(spec.targetChars, 1300);
      expect(spec.minChars, 1170);
      expect(spec.maxChars, 1430);
      expect(spec.topic, '为什么天空是蓝的');
      expect(spec.userPrompt, contains('为什么天空是蓝的'));
      expect(spec.userPrompt, contains('5 分钟'));
      expect(spec.userPrompt, contains('1300'));
      expect(spec.userPrompt, contains('入门'));
      expect(spec.userPrompt, contains('0.228'));
      for (final hint in ['口语化', '结论先行', '去 AI 味', '不要 markdown 代码围栏']) {
        expect(spec.userPrompt, contains(hint), reason: hint);
      }
      expect(spec.userPrompt, contains('"sentences"'));
      expect(spec.userPrompt, contains('"speaker"'));
      expect(spec.userPrompt, contains('"host"'));
      expect(spec.combined, contains(spec.systemPrompt));
      expect(spec.combined, contains(spec.userPrompt));
    });

    test('进阶 15 分钟目标 3900 字；英文语言走英文模板', () {
      final advanced = PodcastPromptBuilder.build(
        topic: '分布式共识',
        duration: PodcastDurationTier.fifteen,
        depth: PodcastDepth.advanced,
      );
      expect(advanced.targetChars, 3900);
      expect(advanced.minChars, 3510);
      expect(advanced.maxChars, 4290);
      expect(advanced.userPrompt, contains('进阶'));
      expect(advanced.userPrompt, contains('15 分钟'));

      final english = PodcastPromptBuilder.build(
        topic: 'Why sleep matters',
        duration: PodcastDurationTier.ten,
        depth: PodcastDepth.intro,
        languageTag: 'en-US',
      );
      expect(english.targetChars, 2600);
      expect(english.userPrompt, contains('Why sleep matters'));
      expect(english.userPrompt, contains('Beginner'));
      expect(english.systemPrompt, contains('podcast editor'));
      // 模板里 JSON 结构固定，不随语言变。
      expect(PodcastPromptBuilder.jsonSchema, contains('"sentences"'));
    });
  });
}

String sourceOf(PodcastEpisode episode) =>
    episode.sentences.map((s) => s.text).join('\n');
