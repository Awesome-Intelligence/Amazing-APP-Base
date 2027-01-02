/// 播客脚本生成 prompt 契约（底座模板，DayGet 批 2 只传参调用）。
///
/// 输入：主题 + 时长档（5/10/15 分钟 → 目标字数）+ 深度（入门/进阶）。
/// 输出要求：只输出 JSON（`{"title":"...","sentences":[{"speaker":"host",
/// "text":"..."}]}`），口语化、去 AI 味、结论先行、便于逐句朗读。
/// 目标字数口径由 `TtsDuration` 反推（0.228 秒/字 @1×）：
/// 5 分钟约 1300 字、10 分钟约 2600 字、15 分钟约 3900 字（±10%）。
library;

import '../tts/tts_types.dart' show TtsDuration;
import 'podcast_script.dart';

/// 一份可直接拼进对话的 prompt（system + user 两段）。
class PodcastPromptSpec {
  const PodcastPromptSpec({
    required this.systemPrompt,
    required this.userPrompt,
    required this.topic,
    required this.durationTier,
    required this.depth,
    required this.targetChars,
    required this.minChars,
    required this.maxChars,
  });

  final String systemPrompt;
  final String userPrompt;
  final String topic;
  final PodcastDurationTier durationTier;
  final PodcastDepth depth;
  final int targetChars;
  final int minChars;
  final int maxChars;

  /// system + user 合并文本（单条 user prompt 模型也能用）。
  String get combined => '$systemPrompt\n\n$userPrompt';
}

/// 播客 prompt 模板生成器。
abstract final class PodcastPromptBuilder {
  /// 模型必须输出的 JSON 结构（prompt 里原样给出）。
  static const String jsonSchema =
      '{"title":"节目标题","sentences":[{"speaker":"host","text":"一句可直接朗读的口播文本"}]}';

  /// 目标字数允许区间（±10%）。
  static const double charTolerance = 0.10;

  static PodcastPromptSpec build({
    required String topic,
    required PodcastDurationTier duration,
    required PodcastDepth depth,
    String languageTag = 'zh-Hans',
  }) {
    final target = duration.targetChars;
    final minChars = (target * (1 - charTolerance)).round();
    final maxChars = (target * (1 + charTolerance)).round();
    final isEnglish = languageTag.toLowerCase().startsWith('en');
    final cleanTopic = topic.trim();
    if (isEnglish) {
      return _buildEnglish(
        topic: cleanTopic,
        duration: duration,
        depth: depth,
        target: target,
        minChars: minChars,
        maxChars: maxChars,
      );
    }
    return _buildChinese(
      topic: cleanTopic,
      duration: duration,
      depth: depth,
      target: target,
      minChars: minChars,
      maxChars: maxChars,
    );
  }

  static PodcastPromptSpec _buildChinese({
    required String topic,
    required PodcastDurationTier duration,
    required PodcastDepth depth,
    required int target,
    required int minChars,
    required int maxChars,
  }) {
    final depthLine = switch (depth) {
      PodcastDepth.intro =>
        '入门：假设听众没有背景知识，少用术语；必须用的术语先用大白话解释，'
            '多打生活化的比方，讲清「是什么、为什么重要、有什么用」。',
      PodcastDepth.advanced =>
        '进阶：假设听众懂基本概念，重点讲机制、关键数据/取舍、常见误区与边界条件，'
            '不要花篇幅解释基础名词。',
    };
    final exact = duration.exactChars;
    final systemPrompt =
        '你是一位擅长把知识讲得口语、好懂的播客主编。'
        '你写的稿子要像一个人对着朋友讲话，适合用系统语音逐句朗读。';
    final userPrompt =
        '请围绕下面的主题写一期单人播客的口播稿。\n'
        '【主题】$topic\n'
        '【时长】约 ${duration.minutes} 分钟；目标正文约 $target 字'
        '（允许 $minChars–$maxChars 字；按中文朗读约 '
        '${TtsDuration.secondsPerCharAt1x} 秒/字估算，${duration.minutes} 分钟约 $exact 字）。\n'
        '【深度】$depthLine\n'
        '【风格】\n'
        '- 口语化：用短句和自然的口语连接词，像真的在说话；\n'
        '- 结论先行：开头两三句先直接给核心结论，再展开原因、例子和边界；\n'
        '- 去 AI 味：不要用「首先/其次/最后」「综上所述」「值得注意的是」'
        '「在当今时代」这类套话，不堆排比，不写空洞总结；\n'
        '- 便于朗读：每句尽量不超过 100 字；少用括号、斜杠和破折号；'
        '英文缩写用口语读法（例如 API 写成「接口」）；数字、日期、百分比写成自然读法；\n'
        '- 每句必须能独立成句、有完整意思，不要把一句话拆成半句。\n'
        '【输出格式】只输出一个 JSON 对象，不要 markdown 代码围栏，不要任何解释文字：\n'
        '$jsonSchema\n'
        '要求：speaker 固定为 "host"（单人播报）；text 是一句可直接朗读的口播文本；'
        'sentences 覆盖整期内容，不少于 8 句。';
    return PodcastPromptSpec(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
      topic: topic,
      durationTier: duration,
      depth: depth,
      targetChars: target,
      minChars: minChars,
      maxChars: maxChars,
    );
  }

  static PodcastPromptSpec _buildEnglish({
    required String topic,
    required PodcastDurationTier duration,
    required PodcastDepth depth,
    required int target,
    required int minChars,
    required int maxChars,
  }) {
    final depthLine = switch (depth) {
      PodcastDepth.intro =>
        'Beginner: assume no background; explain jargon in plain words and '
            'use everyday analogies.',
      PodcastDepth.advanced =>
        'Advanced: assume basic familiarity; focus on mechanisms, trade-offs, '
            'data, pitfalls and edge cases.',
    };
    final systemPrompt =
        'You are a podcast editor who writes spoken-word scripts that sound '
        'natural when read aloud by a system voice, sentence by sentence.';
    final userPrompt =
        'Write a single-host podcast script on the topic below.\n'
        'Topic: $topic\n'
        'Length: about ${duration.minutes} minutes; target about $target words '
        '($minChars-$maxChars; at roughly '
        '${(TtsDuration.secondsPerCharAt1x).toStringAsFixed(3)} s/char for '
        'Chinese, ${duration.minutes} min ≈ $target chars).\n'
        'Depth: $depthLine\n'
        'Style:\n'
        '- Conversational, short sentences, natural spoken connectors;\n'
        '- Conclusion first: state the main takeaway in the first two or '
        'three sentences, then explain;\n'
        '- Avoid AI cliches ("firstly/secondly/in conclusion/it is worth '
        'noting") and filler summaries;\n'
        '- Readable aloud: at most ~100 characters per sentence, few brackets '
        'or slashes, spell out abbreviations naturally;\n'
        '- Each sentence must be a complete, self-contained utterance.\n'
        'Output: return a single JSON object only, no markdown fences, no '
        'commentary:\n'
        '$jsonSchema\n'
        'speaker is always "host" (single narrator); text is one sentence; '
        'sentences cover the whole episode and there are at least 8.';
    return PodcastPromptSpec(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
      topic: topic,
      durationTier: duration,
      depth: depth,
      targetChars: target,
      minChars: minChars,
      maxChars: maxChars,
    );
  }
}
