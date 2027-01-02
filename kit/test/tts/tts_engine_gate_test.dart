import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

/// 平台原始回调闸门：spike 两个坑的单测模拟 + 队列边界/错误/打断/远程命令。
void main() {
  TtsRawCallbackGate gateFor(List<int> indices, {int generation = 1}) =>
      TtsRawCallbackGate(generation: generation, indices: indices);

  List<TtsEngineEvent> send(
    TtsRawCallbackGate gate,
    TtsRawEventKind kind, {
    int? index,
    int? start,
    int? end,
    int? generation,
    String? code,
    String? message,
    bool shouldResume = false,
    String? command,
    int? positionMs,
  }) => gate.handle(
    TtsRawEvent(
      kind: kind,
      generation: generation,
      index: index,
      start: start,
      end: end,
      code: code,
      message: message,
      shouldResume: shouldResume,
      command: command,
      positionMs: positionMs,
    ),
  );

  group('spike 坑 1：cancel 是终态，抑制其后 finish', () {
    test('stopSpeaking 队列先 didCancel 再 didFinish：只出 cancelled，不出 completed', () {
      final gate = gateFor([0, 1, 2]);
      expect(send(gate, TtsRawEventKind.start, index: 0).single, isA<TtsEngineSentenceStart>());
      final cancel0 = send(gate, TtsRawEventKind.cancel, index: 0);
      expect(cancel0.length, 1);
      final f0 = cancel0.single as TtsEngineSentenceFinish;
      expect(f0.index, 0);
      expect(f0.reason, TtsSentenceFinishReason.cancelled);
      // 紧随其后的 didFinish 必须被抑制。
      expect(send(gate, TtsRawEventKind.finish, index: 0), isEmpty);
      // 排队句的 cancel + finish 同理。
      final cancel1 = send(gate, TtsRawEventKind.cancel, index: 1);
      expect((cancel1.single as TtsEngineSentenceFinish).reason, TtsSentenceFinishReason.cancelled);
      expect(send(gate, TtsRawEventKind.finish, index: 1), isEmpty);
      // 重复 cancel 也只报一次。
      expect(send(gate, TtsRawEventKind.cancel, index: 1), isEmpty);
      // cancel 之后该句的 word / pause 全部抑制。
      expect(send(gate, TtsRawEventKind.word, index: 1, start: 0, end: 1), isEmpty);
      expect(send(gate, TtsRawEventKind.pause, index: 1), isEmpty);
      // 全队取消后的 queueDone 不算自然播完。
      send(gate, TtsRawEventKind.cancel, index: 2);
      expect(send(gate, TtsRawEventKind.queueDone), isEmpty);
    });

    test('已完成的句子迟到的 cancel 被忽略（不重复结束）', () {
      final gate = gateFor([0, 1]);
      send(gate, TtsRawEventKind.start, index: 0);
      final finish = send(gate, TtsRawEventKind.finish, index: 0);
      expect((finish.first as TtsEngineSentenceFinish).reason, TtsSentenceFinishReason.completed);
      expect(send(gate, TtsRawEventKind.cancel, index: 0), isEmpty);
    });

    test('新队列 start 不重复（start 后重复 start 只更新当前句一次）', () {
      final gate = gateFor([0, 1]);
      final first = send(gate, TtsRawEventKind.start, index: 0);
      expect(first.length, 1);
      send(gate, TtsRawEventKind.start, index: 1);
      expect(gate.currentIndex, 1);
    });
  });

  group('spike 坑 2：pause 多 idx 不采信，当前句只认 didStart', () {
    test('pause 对当前句 + 所有排队句都触发 → 不产生任何事件、不改当前句', () {
      final gate = gateFor([0, 1, 2]);
      expect(send(gate, TtsRawEventKind.pause, index: 0), isEmpty);
      expect(gate.currentIndex, -1);
      send(gate, TtsRawEventKind.start, index: 0);
      expect(gate.currentIndex, 0);
      expect(send(gate, TtsRawEventKind.pause, index: 0), isEmpty);
      expect(send(gate, TtsRawEventKind.pause, index: 1), isEmpty);
      expect(send(gate, TtsRawEventKind.pause, index: 2), isEmpty);
      expect(gate.currentIndex, 0);
      // 暂停期间排队句的 word 也不会被当成当前句回调。
      expect(send(gate, TtsRawEventKind.word, index: 1, start: 0, end: 1), isEmpty);
      // 当前句只认 didStart：第二句 start 后再来的 pause 仍不影响。
      send(gate, TtsRawEventKind.start, index: 1);
      expect(gate.currentIndex, 1);
      expect(send(gate, TtsRawEventKind.pause, index: 0), isEmpty);
      expect(send(gate, TtsRawEventKind.pause, index: 2), isEmpty);
      expect(gate.currentIndex, 1);
    });

    test('word 回调只接受已 start 的当前句，范围非法丢弃', () {
      final gate = gateFor([0, 1]);
      expect(send(gate, TtsRawEventKind.word, index: 0, start: 0, end: 2), isEmpty);
      send(gate, TtsRawEventKind.start, index: 0);
      final w = send(gate, TtsRawEventKind.word, index: 0, start: 0, end: 2);
      expect(w.single, isA<TtsEngineWordRange>());
      final range = w.single as TtsEngineWordRange;
      expect(range.index, 0);
      expect(range.start, 0);
      expect(range.end, 2);
      expect(send(gate, TtsRawEventKind.word, index: 0, start: 3, end: 2), isEmpty);
      expect(send(gate, TtsRawEventKind.word, index: 0, start: -1, end: 2), isEmpty);
      expect(send(gate, TtsRawEventKind.word, index: 1, start: 0, end: 1), isEmpty);
    });
  });

  group('队列完成、代次与边界', () {
    test('最后一句 finish 自动出 QueueFinished；随后 queueDone 去重', () {
      final gate = gateFor([0, 1]);
      send(gate, TtsRawEventKind.start, index: 0);
      final f0 = send(gate, TtsRawEventKind.finish, index: 0);
      expect(f0.whereType<TtsEngineQueueFinished>(), isEmpty);
      send(gate, TtsRawEventKind.start, index: 1);
      final f1 = send(gate, TtsRawEventKind.finish, index: 1);
      expect(f1.whereType<TtsEngineQueueFinished>().length, 1);
      expect(send(gate, TtsRawEventKind.queueDone), isEmpty);
    });

    test('从句中间入队（下标不连续）：范围外 index 忽略，末日标按末尾下标算', () {
      final gate = gateFor([3, 4]);
      expect(send(gate, TtsRawEventKind.start, index: 0), isEmpty);
      expect(send(gate, TtsRawEventKind.finish, index: 2), isEmpty);
      send(gate, TtsRawEventKind.start, index: 3);
      expect(send(gate, TtsRawEventKind.finish, index: 3), hasLength(1));
      send(gate, TtsRawEventKind.start, index: 4);
      final events = send(gate, TtsRawEventKind.finish, index: 4);
      expect(events.whereType<TtsEngineQueueFinished>(), hasLength(1));
    });

    test('旧代次（generation 不匹配）回调直接丢弃', () {
      final gate = gateFor([0], generation: 7);
      expect(
        send(gate, TtsRawEventKind.start, index: 0, generation: 6),
        isEmpty,
      );
      expect(gate.currentIndex, -1);
      // 不带 generation 的原始回调（测试/旧原生）按当前 gate 处理。
      expect(
        send(gate, TtsRawEventKind.start, index: 0, generation: 7),
        hasLength(1),
      );
    });

    test('endQueue 后不再出事件；beginQueue 重置状态', () {
      final gate = gateFor([0, 1]);
      send(gate, TtsRawEventKind.start, index: 0);
      gate.endQueue();
      expect(send(gate, TtsRawEventKind.finish, index: 0), isEmpty);
      gate.beginQueue([5]);
      expect(gate.currentIndex, -1);
      expect(send(gate, TtsRawEventKind.start, index: 0), isEmpty);
      expect(send(gate, TtsRawEventKind.start, index: 5), hasLength(1));
      expect(TtsRawCallbackGate.forRange(2, startIndex: 2, endInclusive: 4).generation, 2);
    });
  });

  group('错误 / 打断 / 远程命令 / 原始 map 解析', () {
    test('错误回调映射分类并终止队列', () {
      final gate = gateFor([0, 1]);
      final events = send(
        gate,
        TtsRawEventKind.error,
        code: 'tts_init_failed',
        message: 'engine boom',
      );
      final errorEvent = events.single as TtsEngineErrorEvent;
      expect(errorEvent.error.category, TtsErrorCategory.engineUnavailable);
      expect(errorEvent.error.debugDetail, 'engine boom');
      expect(errorEvent.error.messageKey, 'tts.error.engineUnavailable');
      // 之后回调不再生效。
      expect(send(gate, TtsRawEventKind.start, index: 0), isEmpty);
    });

    test('打断：began / ended(shouldResume) / 耳机拔出 routeUnavailable', () {
      final gate = gateFor([0, 1]);
      final began = send(gate, TtsRawEventKind.interruptionBegan).single
          as TtsEngineInterruptionEvent;
      expect(began.began, isTrue);
      final ended = send(
        gate,
        TtsRawEventKind.interruptionEnded,
        shouldResume: true,
      ).single as TtsEngineInterruptionEvent;
      expect(ended.began, isFalse);
      expect(ended.shouldResume, isTrue);
      final route = send(gate, TtsRawEventKind.routeUnavailable).single
          as TtsEngineInterruptionEvent;
      expect(route.began, isTrue);
      expect(route.shouldResume, isFalse);
    });

    test('远程命令解析（含 seek 位置），未知命令忽略', () {
      final gate = gateFor([0]);
      final play = send(gate, TtsRawEventKind.remote, command: 'play').single
          as TtsEngineRemoteCommandEvent;
      expect(play.command.kind, TtsRemoteCommandKind.play);
      final seek = send(
        gate,
        TtsRawEventKind.remote,
        command: 'seek',
        positionMs: 4200,
      ).single as TtsEngineRemoteCommandEvent;
      expect(seek.command.kind, TtsRemoteCommandKind.seek);
      expect(seek.command.positionMs, 4200);
      expect(seek.command.toString(), contains('seek'));
      expect(send(gate, TtsRawEventKind.remote, command: 'bogus'), isEmpty);
      expect(send(gate, TtsRawEventKind.remote), isEmpty);
    });

    test('TtsRawEvent.tryParse：合法 map / 未知 type / 非 map', () {
      final raw = TtsRawEvent.tryParse({
        'type': 'word',
        'generation': 3,
        'index': 2,
        'start': 1,
        'end': 4,
      });
      expect(raw, isNotNull);
      expect(raw!.kind, TtsRawEventKind.word);
      expect(raw.generation, 3);
      expect(raw.index, 2);
      expect(raw.start, 1);
      expect(raw.end, 4);
      expect(TtsRawEvent.tryParse({'type': 'somethingNew'}), isNull);
      expect(TtsRawEvent.tryParse('not a map'), isNull);
      final remote = TtsRawEvent.tryParse({
        'type': 'remote',
        'command': 'seek',
        'positionMs': 1000.0,
      })!;
      expect(remote.positionMs, 1000);
      final ended = TtsRawEvent.tryParse({
        'type': 'interruptionEnded',
        'shouldResume': true,
      })!;
      expect(ended.shouldResume, isTrue);
    });
  });
}
