import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';

/// `MethodChannelTtsQueueEngine`（通道 `kit/tts` 的 engine.* 命名空间）：
/// 方法参数透传、原生原始回调经闸门过滤（cancel 终态 / pause 多 idx /
/// 旧代次丢弃）、缺通道与平台报错转 TtsEngineException。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('kit/tts');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  const iosCaps = TtsCapabilities(
    sentenceCallbacks: true,
    wordCallbacks: true,
    backgroundPlayback: true,
    supportsPauseResume: true,
    engine: 'system-ios',
  );

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  Future<void> emitNative(Map<String, Object?> payload) async {
    final data = const StandardMethodCodec().encodeMethodCall(
      MethodCall('event', payload),
    );
    await messenger.handlePlatformMessage('kit/tts', data, (_) {});
  }

  Future<void> pump() async {
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
  }

  test('listVoices 透传并解析音色列表', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'engine.listVoices') {
        return [
          {
            'id': 'voice-zh',
            'name': 'Tingting',
            'languageTag': 'zh-CN',
            'quality': 'enhanced',
            'isOffline': true,
          },
        ];
      }
      return null;
    });
    final engine = MethodChannelTtsQueueEngine(capabilities: iosCaps);
    final voices = await engine.listVoices();
    expect(calls.single.method, 'engine.listVoices');
    expect(
      voices.single,
      const TtsVoice(
        id: 'voice-zh',
        name: 'Tingting',
        languageTag: 'zh-CN',
        quality: TtsVoiceQuality.enhanced,
      ),
    );
    await engine.dispose();
  });

  test('speakQueue 透传 generation/items/校准后 rate/title/voice，事件经闸门过滤', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    final engine = MethodChannelTtsQueueEngine(capabilities: iosCaps);
    final received = <TtsEngineEvent>[];
    final sub = engine.events.listen(received.add);
    final doc = TtsDocument.fromText(id: 'd', title: '节目', text: '第一句。第二句！');
    final offsets = doc.sentenceStartOffsetsMs;
    await engine.speakQueue(
      TtsQueueRequest(
        generation: 5,
        utterances: [
          TtsEngineUtterance(
            index: 0,
            text: doc.sentences[0].text,
            postDelayMs: 160,
            startOffsetMs: offsets[0],
          ),
          TtsEngineUtterance(
            index: 1,
            text: doc.sentences[1].text,
            postDelayMs: 0,
            startOffsetMs: offsets[1],
          ),
        ],
        rate: TtsRate.x150,
        voice: const TtsVoice(id: 'v1', name: 'V', languageTag: 'zh-CN'),
        languageTag: 'zh-CN',
        title: '节目',
        engineRate: TtsRateCalibration.engineRateFor(
          TtsPlatform.ios,
          TtsRate.x150,
        ),
        estimatedDurationMs: doc.estimatedDurationMs,
      ),
    );
    final call = calls.single;
    expect(call.method, 'engine.queue');
    final args = Map<Object?, Object?>.from(call.arguments as Map);
    expect(args['generation'], 5);
    expect(args['rate'], 0.6);
    expect(args['ratePreset'], 'x150');
    expect(args['title'], '节目');
    expect(args['language'], 'zh-CN');
    expect(args['voiceId'], 'v1');
    expect(args['estimatedDurationMs'], doc.estimatedDurationMs);
    expect(args['startPaused'], isFalse);
    final items = (args['items']! as List).cast<Map<Object?, Object?>>();
    expect(items.length, 2);
    expect(items[0]['index'], 0);
    expect(items[0]['postDelayMs'], 160);
    expect(items[1]['startOffsetMs'], offsets[1]);

    // 正常回调。
    await emitNative({'type': 'start', 'generation': 5, 'index': 0});
    await pump();
    await emitNative({
      'type': 'word',
      'generation': 5,
      'index': 0,
      'start': 0,
      'end': 2,
    });
    await emitNative({'type': 'finish', 'generation': 5, 'index': 0});
    await pump();
    expect(received.whereType<TtsEngineSentenceStart>().single.index, 0);
    expect(received.whereType<TtsEngineWordRange>().single.end, 2);
    expect(
      received.whereType<TtsEngineSentenceFinish>().single.reason,
      TtsSentenceFinishReason.completed,
    );

    // 旧代次/未带代次旧回调丢弃；pause 多 idx 不产生事件。
    received.clear();
    await emitNative({'type': 'start', 'generation': 4, 'index': 1});
    await emitNative({'type': 'pause', 'generation': 5, 'index': 0});
    await emitNative({'type': 'pause', 'generation': 5, 'index': 1});
    await pump();
    expect(received, isEmpty);

    // 第二句先 cancel 再 finish：只出 cancelled。
    await emitNative({'type': 'start', 'generation': 5, 'index': 1});
    await emitNative({'type': 'cancel', 'generation': 5, 'index': 1});
    await emitNative({'type': 'finish', 'generation': 5, 'index': 1});
    await pump();
    final finishes = received.whereType<TtsEngineSentenceFinish>().toList();
    expect(finishes.length, 1);
    expect(finishes.single.reason, TtsSentenceFinishReason.cancelled);
    await sub.cancel();
    await engine.dispose();
  });

  test('错误事件经闸门映射分类（不暴露原始 message 给用户文案键）', () async {
    messenger.setMockMethodCallHandler(channel, (call) async => null);
    final engine = MethodChannelTtsQueueEngine(capabilities: iosCaps);
    final received = <TtsEngineEvent>[];
    final sub = engine.events.listen(received.add);
    await engine.speakQueue(
      const TtsQueueRequest(
        generation: 1,
        utterances: [TtsEngineUtterance(index: 0, text: '你好。')],
        rate: TtsRate.x100,
        engineRate: 0.5,
      ),
    );
    await emitNative({
      'type': 'error',
      'generation': 1,
      'code': 'voice_unavailable',
      'message': 'raw secret detail',
    });
    await pump();
    final errorEvent = received.whereType<TtsEngineErrorEvent>().single;
    expect(errorEvent.error.category, TtsErrorCategory.voiceUnavailable);
    expect(errorEvent.error.messageKey, 'tts.error.voiceUnavailable');
    expect(errorEvent.error.recoverable, isTrue);
    expect(errorEvent.error.debugDetail, 'raw secret detail');
    await sub.cancel();
    await engine.dispose();
  });

  test('startPaused 透传；routeUnavailable 原生回调映射为路由暂停事件（非打断）', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    final engine = MethodChannelTtsQueueEngine(capabilities: iosCaps);
    final received = <TtsEngineEvent>[];
    final sub = engine.events.listen(received.add);
    await engine.speakQueue(
      const TtsQueueRequest(
        generation: 9,
        utterances: [TtsEngineUtterance(index: 0, text: '暂停态重建。')],
        rate: TtsRate.x150,
        engineRate: 0.6,
        startPaused: true,
      ),
    );
    final args = Map<Object?, Object?>.from(calls.single.arguments as Map);
    expect(calls.single.method, 'engine.queue');
    expect(args['startPaused'], isTrue);

    await emitNative({'type': 'routeUnavailable', 'generation': 9});
    await emitNative({'type': 'interruptionBegan', 'generation': 9});
    await pump();
    expect(received.whereType<TtsEngineRouteUnavailableEvent>(), hasLength(1));
    final interruption = received
        .whereType<TtsEngineInterruptionEvent>()
        .single;
    expect(interruption.began, isTrue);
    await sub.cancel();
    await engine.dispose();
  });

  test('旁路方法透传：pause/resume/stop/setRate（setRate 带校准引擎值）', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    final engine = MethodChannelTtsQueueEngine(capabilities: iosCaps);
    await engine.pause();
    await engine.resume();
    await engine.stop();
    await engine.setRate(TtsRate.x200);
    expect(calls.map((c) => c.method).toList(), [
      'engine.pause',
      'engine.resume',
      'engine.stop',
      'engine.setRate',
    ]);
    expect(calls.last.arguments, {'rate': 0.65, 'ratePreset': 'x200'});
    await engine.dispose();
    // dispose 再调一次 stop。
    expect(calls.last.method, 'engine.stop');
  });

  test('缺原生通道：listVoices/pause 抛 engineUnavailable；stop/setRate 静默', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw MissingPluginException();
    });
    final engine = MethodChannelTtsQueueEngine(capabilities: iosCaps);
    await expectLater(
      engine.listVoices(),
      throwsA(
        isA<TtsEngineException>().having(
          (e) => e.error.category,
          'category',
          TtsErrorCategory.engineUnavailable,
        ),
      ),
    );
    await expectLater(
      engine.pause(),
      throwsA(
        isA<TtsEngineException>().having(
          (e) => e.error.messageKey,
          'messageKey',
          'tts.error.engineUnavailable',
        ),
      ),
    );
    await engine.stop(); // 不抛
    await engine.setRate(TtsRate.x100); // 不抛
    await engine.dispose();
  });

  test('平台报错：speakQueue 转 TtsEngineException(engineUnavailable)', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'engine.queue') {
        throw PlatformException(code: 'tts_init_failed', message: 'init boom');
      }
      return null;
    });
    final engine = MethodChannelTtsQueueEngine(capabilities: iosCaps);
    await expectLater(
      engine.speakQueue(
        const TtsQueueRequest(
          generation: 1,
          utterances: [TtsEngineUtterance(index: 0, text: '你好。')],
          rate: TtsRate.x100,
          engineRate: 0.5,
        ),
      ),
      throwsA(
        isA<TtsEngineException>()
            .having(
              (e) => e.error.category,
              'category',
              TtsErrorCategory.engineUnavailable,
            )
            .having((e) => e.error.debugDetail, 'debugDetail', 'init boom'),
      ),
    );
    await engine.dispose();
  });

  test('默认能力声明按平台给出（android 无词级回调/无真暂停语义）', () {
    final caps = MethodChannelTtsQueueEngine.defaultSystemTtsCapabilities();
    expect(caps.engine, startsWith('system-'));
    expect(caps.sentenceCallbacks, isTrue);
    expect(caps.supportedRates, TtsRate.values);
  });
  test('同通道重建：旧引擎 dispose 不清新引擎处理器、也不发 engine.stop 串停新队列', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    final oldEngine = MethodChannelTtsQueueEngine(capabilities: iosCaps);
    final newEngine = MethodChannelTtsQueueEngine(capabilities: iosCaps);
    final received = <TtsEngineEvent>[];
    final sub = newEngine.events.listen(received.add);
    await newEngine.speakQueue(
      TtsQueueRequest(
        generation: 7,
        utterances: const [
          TtsEngineUtterance(index: 0, text: '第一句。', startOffsetMs: 0),
        ],
        rate: TtsRate.x100,
        engineRate: 0.5,
        title: '新节目',
      ),
    );
    calls.clear();

    // 旧引擎晚到 dispose：不得清掉新引擎的通道处理器、不得向原生发 stop。
    await oldEngine.dispose();
    expect(calls.where((c) => c.method == 'engine.stop'), isEmpty);

    // 新引擎仍能收到原生事件。
    await emitNative({'type': 'start', 'generation': 7, 'index': 0});
    await pump();
    expect(received.whereType<TtsEngineSentenceStart>(), hasLength(1));

    // 当前活跃的新引擎 dispose 才真正 stop + 清处理器。
    await newEngine.dispose();
    expect(calls.where((c) => c.method == 'engine.stop'), hasLength(1));
    await sub.cancel();
  });
}
