import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';

/// 播客 TTS 错误文案（四语言）：非空、英文/日文不落中文、键映射正确。
void main() {
  final languages = <String, KitStrings>{
    'zh': KitStrings.chinese,
    'zh_Hant': KitStrings.traditionalChinese,
    'en': KitStrings.english,
    'ja': KitStrings.japanese,
  };

  final errorKeys = [
    'tts.error.engineUnavailable',
    'tts.error.voiceUnavailable',
    'tts.error.audioSession',
    'tts.error.interrupted',
    'tts.error.textEmpty',
    'tts.error.sentenceTooLong',
    'tts.error.rateClamped',
    'tts.error.cancelled',
    'tts.error.unknown',
  ];

  final podcastKeys = [
    'podcast.error.unreadableOutput',
    'podcast.error.invalidRoot',
    'podcast.error.missingSentences',
    'podcast.error.emptyScript',
  ];

  final cjk = RegExp(r'[㐀-䶿一-鿿]');

  test('全部错误分类都有 messageKey，且四语言文案非空', () {
    for (final category in TtsErrorCategory.values) {
      expect(errorKeys, contains(category.messageKey));
    }
    for (final entry in languages.entries) {
      final strings = entry.value;
      for (final key in errorKeys) {
        final text = strings.ttsErrorFor(key);
        expect(text.trim(), isNotEmpty, reason: '${entry.key} $key');
      }
      for (final key in podcastKeys) {
        final text = strings.podcastParseErrorFor(key);
        expect(text.trim(), isNotEmpty, reason: '${entry.key} $key');
      }
    }
  });

  test('英文不落中文；中文（简/繁）与日文含对应文字', () {
    final en = KitStrings.english;
    for (final key in [...errorKeys, ...podcastKeys]) {
      final text = key.startsWith('podcast')
          ? en.podcastParseErrorFor(key)
          : en.ttsErrorFor(key);
      expect(cjk.hasMatch(text), isFalse, reason: '$key → $text');
    }
    final zh = KitStrings.chinese;
    expect(zh.ttsErrorFor('tts.error.engineUnavailable'), contains('朗读引擎'));
    expect(zh.ttsErrorFor('tts.error.textEmpty'), contains('没有可朗读'));
    expect(KitStrings.japanese.ttsErrorFor('tts.error.textEmpty'), contains('テキスト'));
    expect(
      KitStrings.traditionalChinese.ttsErrorFor('tts.error.textEmpty'),
      contains('朗讀'),
    );
  });

  test('键映射一一对应（不串到 unknown/默认）', () {
    final en = KitStrings.english;
    final distinct = <String>{
      for (final key in errorKeys) en.ttsErrorFor(key),
    };
    // 9 个分类各对应不同文案；未知键与 unknown 共用兜底文案。
    expect(distinct.length, errorKeys.length);
    expect(
      en.ttsErrorFor('tts.error.notAKey'),
      en.ttsErrorFor('tts.error.unknown'),
    );
    expect(en.ttsErrorFor('tts.error.notAKey'), en.ttsErrorUnknown);
    expect(en.podcastParseErrorFor('podcast.error.notAKey'), en.podcastErrorUnreadableOutput);
    expect(en.ttsErrorFor('tts.error.engineUnavailable'), en.ttsErrorEngineUnavailable);
    expect(en.podcastParseErrorFor('podcast.error.emptyScript'), en.podcastErrorEmptyScript);
  });
}
