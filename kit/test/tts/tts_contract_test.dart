import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

/// 播客级 TTS 契约基础类型：音色 / 能力声明 / 倍速校准表 / 时长预估 /
/// 错误分类与文案键。
void main() {
  group('TtsVoice / TtsCapabilities 编解码', () {
    test('TtsVoice JSON 往返与相等', () {
      const voice = TtsVoice(
        id: 'com.apple.voice.zh-CN.tingting.enhanced',
        name: 'Tingting',
        languageTag: 'zh-CN',
        quality: TtsVoiceQuality.enhanced,
        isOffline: true,
      );
      final decoded = TtsVoice.fromJson(voice.toJson());
      expect(decoded, voice);
      expect(decoded.toJson()['quality'], 'enhanced');
      expect(decoded.isOffline, isTrue);
      expect(voice.toString(), contains('zh-CN'));
    });

    test('TtsVoice 缺字段容错', () {
      final voice = TtsVoice.fromJson({'id': 'v1'});
      expect(voice.name, 'v1');
      expect(voice.languageTag, '');
      expect(voice.quality, TtsVoiceQuality.unknown);
      expect(voice.isOffline, isTrue);
    });

    test('TtsCapabilities JSON 往返（倍速档位保留顺序）', () {
      const caps = TtsCapabilities(
        sentenceCallbacks: true,
        wordCallbacks: false,
        backgroundPlayback: true,
        supportsPauseResume: false,
        supportedRates: [TtsRate.x075, TtsRate.x100, TtsRate.x200],
        engine: 'system-android',
      );
      final decoded = TtsCapabilities.fromJson(caps.toJson());
      expect(decoded, caps);
      expect(decoded.supportedRates, [TtsRate.x075, TtsRate.x100, TtsRate.x200]);
    });

    test('TtsCapabilities 默认值', () {
      const caps = TtsCapabilities();
      expect(caps.sentenceCallbacks, isTrue);
      expect(caps.wordCallbacks, isFalse);
      expect(caps.backgroundPlayback, isFalse);
      expect(caps.supportsPauseResume, isTrue);
      expect(caps.supportedRates, TtsRate.values);
      expect(caps.engine, 'system');
    });
  });

  group('TtsRate 与倍速校准表', () {
    test('五档 UI 标签与名义倍速', () {
      expect(TtsRate.values.map((r) => r.label).toList(), [
        '0.75×',
        '1×',
        '1.25×',
        '1.5×',
        '2×',
      ]);
      expect(TtsRate.values.map((r) => r.multiplier).toList(), [
        0.75,
        1.0,
        1.25,
        1.5,
        2.0,
      ]);
    });

    test('iOS 校准表按 spike 实测固定五档数值', () {
      expect(TtsRateCalibration.iosEngineRates, {
        TtsRate.x075: 0.2,
        TtsRate.x100: 0.5,
        TtsRate.x125: 0.55,
        TtsRate.x150: 0.6,
        TtsRate.x200: 0.65,
      });
      expect(TtsRateCalibration.iosMeasuredMultipliers[TtsRate.x075], 0.79);
      expect(TtsRateCalibration.iosMeasuredMultipliers[TtsRate.x200], 2.0);
      expect(TtsRateCalibration.iosBasis, contains('AVSpeechUtterance'));
      expect(TtsRateCalibration.iosBasis, contains('待真机复测'));
    });

    test('Android 用线性独立映射，不复用 iOS 数值', () {
      expect(TtsRateCalibration.androidEngineRates, {
        TtsRate.x075: 0.75,
        TtsRate.x100: 1.0,
        TtsRate.x125: 1.25,
        TtsRate.x150: 1.5,
        TtsRate.x200: 2.0,
      });
      expect(
        TtsRateCalibration.engineRateFor(TtsPlatform.android, TtsRate.x150),
        1.5,
      );
      expect(
        TtsRateCalibration.engineRateFor(TtsPlatform.ios, TtsRate.x150),
        0.6,
      );
      expect(TtsRateCalibration.androidBasis, contains('待真机'));
    });

    test('engineRateFor 按平台取表（macOS 同 iOS；other 用名义倍率）', () {
      expect(
        TtsRateCalibration.engineRateFor(TtsPlatform.macos, TtsRate.x200),
        0.65,
      );
      expect(
        TtsRateCalibration.engineRateFor(TtsPlatform.other, TtsRate.x125),
        1.25,
      );
      expect(
        TtsRateCalibration.engineRateFor(TtsPlatform.ios, TtsRate.x075),
        0.2,
      );
      expect(
        TtsRateCalibration.engineRateFor(TtsPlatform.android, TtsRate.x075),
        0.75,
      );
    });

    test('TtsRate.tryParse 接受枚举名/标签/倍率字符串', () {
      expect(TtsRate.tryParse(TtsRate.x150), TtsRate.x150);
      expect(TtsRate.tryParse('x200'), TtsRate.x200);
      expect(TtsRate.tryParse('1.25×'), TtsRate.x125);
      expect(TtsRate.tryParse('1.25x'), TtsRate.x125);
      expect(TtsRate.tryParse('0.75'), TtsRate.x075);
      expect(TtsRate.tryParse(1.5), TtsRate.x150);
      expect(TtsRate.tryParse('3x'), isNull);
      expect(TtsRate.tryParse(null), isNull);
    });
  });

  group('TtsDuration 时长预估', () {
    test('1× 按 0.228 秒/字，倍速线性缩放', () {
      expect(TtsDuration.secondsPerCharAt1x, 0.228);
      expect(TtsDuration.spokenCharCount('你好 世界'), 4);
      expect(TtsDuration.estimateMs('你好世界'), 912);
      expect(TtsDuration.estimateMs('你好世界', rate: TtsRate.x200), 456);
      expect(
        TtsDuration.estimateMs('你好世界', rate: TtsRate.x075),
        (4 * 0.228 * 1000 / 0.75).round(),
      );
      expect(TtsDuration.estimateMs('   '), 0);
    });

    test('5/10/15 分钟反推字数口径', () {
      expect(TtsDuration.charsForMinutes(5), 1316);
      expect(TtsDuration.charsForMinutes(10), 2632);
      expect(TtsDuration.charsForMinutes(15), 3947);
      expect(TtsDuration.targetCharsForMinutes(5), 1300);
      expect(TtsDuration.targetCharsForMinutes(10), 2600);
      expect(TtsDuration.targetCharsForMinutes(15), 3900);
      expect(TtsDuration.charsForMinutes(0), 0);
    });

    test('每句累计起始偏移单调递增', () {
      final offsets = TtsDuration.sentenceStartOffsetsMs(['一二三', '四五六']);
      expect(offsets.length, 2);
      expect(offsets[0], 0);
      expect(offsets[1], TtsDuration.estimateMs('一二三'));
    });
  });

  group('TtsError 分类、可恢复性与文案键', () {
    test('平台错误码映射到分类', () {
      final cases = {
        'engine_unavailable': TtsErrorCategory.engineUnavailable,
        'tts_init_failed': TtsErrorCategory.engineUnavailable,
        'channel_missing': TtsErrorCategory.engineUnavailable,
        'voice_unavailable': TtsErrorCategory.voiceUnavailable,
        'audio_session_failed': TtsErrorCategory.audioSession,
        'interrupted': TtsErrorCategory.interrupted,
        'text_empty': TtsErrorCategory.textEmpty,
        'sentence_too_long': TtsErrorCategory.sentenceTooLong,
        'rate_clamped': TtsErrorCategory.rateClamped,
        'cancelled': TtsErrorCategory.cancelled,
        'something_else': TtsErrorCategory.unknown,
      };
      for (final entry in cases.entries) {
        final error = TtsError.fromPlatformCode(entry.key, message: 'raw');
        expect(error.category, entry.value, reason: entry.key);
        expect(error.debugDetail, 'raw');
        expect(error.code, entry.key);
      }
    });

    test('可恢复性口径：引导设置类不可恢复，回退/重试类可恢复', () {
      bool rec(TtsErrorCategory c) => TtsError.fromCategory(c).recoverable;
      expect(rec(TtsErrorCategory.engineUnavailable), isFalse);
      expect(rec(TtsErrorCategory.textEmpty), isFalse);
      expect(rec(TtsErrorCategory.sentenceTooLong), isFalse);
      expect(rec(TtsErrorCategory.unknown), isFalse);
      expect(rec(TtsErrorCategory.voiceUnavailable), isTrue);
      expect(rec(TtsErrorCategory.audioSession), isTrue);
      expect(rec(TtsErrorCategory.interrupted), isTrue);
      expect(rec(TtsErrorCategory.rateClamped), isTrue);
      expect(rec(TtsErrorCategory.cancelled), isTrue);
    });

    test('messageKey 随分类生成，JSON 不含原始报错详情', () {
      final error = TtsError.fromPlatformCode('voice_unavailable', message: 'secret');
      expect(error.messageKey, 'tts.error.voiceUnavailable');
      expect(error.recoverable, isTrue);
      final json = error.toJson();
      expect(json['messageKey'], 'tts.error.voiceUnavailable');
      expect(json['recoverable'], isTrue);
      expect(json.values.join(), isNot(contains('secret')));
      expect(error.toString(), isNot(contains('secret')));
    });
  });
}
