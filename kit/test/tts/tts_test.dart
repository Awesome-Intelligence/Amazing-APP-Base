import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

/// 通用系统朗读契约单测：
/// - `TtsText.prepare` 去 Markdown 记号 / 跳围栏代码块；`chunk` 长文本分段；
/// - `TtsLanguage.resolve` 跟随内容脚本 / app 语言；
/// - `TtsPlayer` 状态机：同一时刻只播一条、停止、切条、分段推进、状态回调、
///   无文字返回 false、平台不可用复位空闲并抛错。
void main() {
  group('TtsText.prepare', () {
    test('标题/加粗/列表/链接只留文字，围栏代码块整块跳过', () {
      const md = '# 光合作用\n\n'
          '**叶绿体**是场所，见 [百科](https://example.com/a)。\n\n'
          '- 第一点\n'
          '- `inline` 代码\n\n'
          '```dart\n'
          'void main() => print("不要念");\n'
          '```\n\n'
          '结尾一句。';
      final plain = TtsText.prepare(md);
      expect(plain, contains('光合作用'));
      expect(plain, contains('叶绿体是场所，见 百科。'));
      expect(plain, contains('第一点'));
      expect(plain, contains('inline 代码'));
      expect(plain, contains('结尾一句。'));
      expect(plain, isNot(contains('#')));
      expect(plain, isNot(contains('**')));
      expect(plain, isNot(contains('void main')));
      expect(plain, isNot(contains('```')));
      expect(plain, isNot(contains('https://')));
      expect(plain, isNot(contains('\n')));
    });

    test('未闭合围栏代码块到文末也跳过；只有代码块时返回空串', () {
      expect(TtsText.prepare('前言\n```\ncode here'), '前言');
      expect(TtsText.prepare('```js\nconsole.log(1)\n```'), '');
      expect(TtsText.prepare('   '), '');
    });
  });

  group('TtsText.chunk', () {
    test('短文本不分段；长文本每段不超过上限且不丢字', () {
      expect(TtsText.chunk('  短句。  '), ['短句。']);
      final sentence = '这是一句用来测试分段的长句子。' * 30;
      final chunks = TtsText.chunk(sentence, maxChars: 60);
      expect(chunks.length, greaterThan(1));
      expect(chunks.every((c) => c.length <= 60), isTrue);
      expect(chunks.join(), sentence.replaceAll(RegExp(r'\s+'), ''));
    });

    test('优先在句末标点处切，单句超长硬切且尽量退到逗号/空格', () {
      final text = '第一句。第二句！第三句？' * 4;
      final chunks = TtsText.chunk(text, maxChars: 12);
      expect(chunks.every((c) => c.length <= 12), isTrue);
      expect(chunks.join(), text);

      final longNoStop = 'a' * 25 + ' ' + 'b' * 25;
      final hard = TtsText.chunk(longNoStop, maxChars: 30);
      expect(hard.length, 2);
      expect(hard[0].trim(), 'a' * 25);
      expect(hard[1], 'b' * 25);
    });
  });

  group('TtsLanguage.resolve', () {
    test('按内容脚本判语言，判不出时跟 app 语言', () {
      expect(
        TtsLanguage.resolve('植物は光エネルギーを化学エネルギーに変える', appLanguageTag: 'zh-CN'),
        'ja-JP',
      );
      expect(TtsLanguage.resolve('광합성은 식물이 빛을 이용하는 과정', appLanguageTag: 'zh-CN'), 'ko-KR');
      expect(TtsLanguage.resolve('光合作用发生在叶绿体', appLanguageTag: 'en-US'), 'zh-CN');
      expect(
        TtsLanguage.resolve('光合作用發生在葉綠體', appLanguageTag: 'zh-Hant'),
        'zh-TW',
      );
      expect(TtsLanguage.resolve('Photosynthesis happens here.', appLanguageTag: 'en-US'), 'en-US');
      expect(TtsLanguage.resolve('Photosynthesis happens here.', appLanguageTag: 'fr-FR'), 'fr-FR');
      expect(TtsLanguage.resolve('Photosynthesis happens here.'), 'en-US');
    });
  });

  group('TtsPlayer 状态机', () {
    test('分段顺序播放：状态推进 0→1→空闲，语言标签透传', () async {
      final service = MemoryTtsService(autoComplete: false);
      final player = TtsPlayer(service, maxChunkChars: 10);
      final states = <TtsPlaybackState>[];
      player.addListener(() => states.add(player.state));

      final future = player.speak(
        itemId: 'm1',
        text: '第一句长一点。第二句长一点。第三句长一点。',
        languageTag: 'zh-CN',
      );
      await Future<void>.delayed(Duration.zero);
      expect(player.isSpeakingItem('m1'), isTrue);
      expect(player.state.chunkCount, greaterThan(1));
      expect(player.state.chunkIndex, 0);
      expect(service.spoken.first.languageTag, 'zh-CN');

      // 最后一段播完后回到空闲。
      for (var i = 0; i < 10 && player.isSpeaking; i++) {
        service.finishCurrent();
        await Future<void>.delayed(Duration.zero);
      }
      expect(await future, isTrue);
      expect(player.isSpeaking, isFalse);
      expect(states.last, const TtsPlaybackState.idle());
      // chunkIndex 确实推进过。
      expect(states.where((s) => s.chunkIndex > 0), isNotEmpty);
      expect(service.spoken.map((e) => e.text).join(), contains('第三句长一点。'));
    });

    test('同一时刻只播一条：开始读另一条自动停掉上一条', () async {
      final service = MemoryTtsService(autoComplete: false);
      final player = TtsPlayer(service, maxChunkChars: 400);
      final first = player.speak(itemId: 'm1', text: '第一条回答。');
      await Future<void>.delayed(Duration.zero);
      expect(player.isSpeakingItem('m1'), isTrue);

      final second = player.speak(itemId: 'm2', text: '第二条回答。');
      await Future<void>.delayed(Duration.zero);
      expect(player.isSpeakingItem('m2'), isTrue);
      expect(player.isSpeakingItem('m1'), isFalse);
      expect(await first, isTrue);
      expect(service.stopCalls, greaterThanOrEqualTo(1));

      service.finishCurrent();
      expect(await second, isTrue);
      expect(player.isSpeaking, isFalse);
    });

    test('toggle：在播再点停止，空闲再点开始；stop 立刻复位状态', () async {
      final service = MemoryTtsService(autoComplete: false);
      final player = TtsPlayer(service);
      final toggled = player.toggle(itemId: 'm1', text: '回答。');
      await Future<void>.delayed(Duration.zero);
      expect(player.isSpeakingItem('m1'), isTrue);
      await player.toggle(itemId: 'm1', text: '回答。');
      expect(player.isSpeaking, isFalse);
      expect(await toggled, isTrue);
      expect(service.stopCalls, greaterThanOrEqualTo(1));

      final playing = player.speak(itemId: 'm1', text: '再读一次。');
      await Future<void>.delayed(Duration.zero);
      expect(player.isSpeakingItem('m1'), isTrue);
      await player.stop();
      expect(player.isSpeaking, isFalse);
      expect(await playing, isTrue);
    });

    test('没有可朗读文字（只有代码块）：停掉当前并返回 false', () async {
      final service = MemoryTtsService(autoComplete: false);
      final player = TtsPlayer(service);
      final playing = player.speak(itemId: 'm1', text: '正常回答。');
      await Future<void>.delayed(Duration.zero);
      expect(player.isSpeakingItem('m1'), isTrue);

      final ok = await player.speak(itemId: 'm2', text: '```\ncode\n```');
      expect(ok, isFalse);
      expect(player.isSpeaking, isFalse);
      expect(await playing, isTrue);
      expect(service.spoken.any((e) => e.text.contains('code')), isFalse);
    });

    test('平台不可用：状态复位为空闲并抛 TtsUnavailableException', () async {
      final service = MemoryTtsService(unavailable: true);
      final player = TtsPlayer(service);
      await expectLater(
        player.speak(itemId: 'm1', text: '回答。'),
        throwsA(isA<TtsUnavailableException>()),
      );
      expect(player.isSpeaking, isFalse);
    });

    test('dispose 后 speak 直接返回 false 且不再回调', () async {
      final service = MemoryTtsService();
      final player = TtsPlayer(service);
      var calls = 0;
      player.addListener(() => calls++);
      player.dispose();
      expect(await player.speak(itemId: 'm1', text: '回答。'), isFalse);
      expect(calls, 0);
      expect(service.stopCalls, greaterThanOrEqualTo(1));
    });
  });
}
