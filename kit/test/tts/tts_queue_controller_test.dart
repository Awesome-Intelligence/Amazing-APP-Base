import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';

/// 播客朗读队列控制器：状态机 idle→loading→playing⇄paused→stopped|finished|
/// error，jump/setRate 走 restarting；重入队语义（当前句从句首重播）；打断；
/// 远程命令；进度快照。
void main() {
  Future<void> pump() async {
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
  }

  TtsDocument makeDoc() => TtsDocument.fromText(
    id: 'ep',
    title: '测试节目',
    text: '第一句。第二句。\n第三句。第四句！',
  );

  late FakeTtsQueueEngine engine;
  late TtsQueueController controller;
  late List<TtsQueueEvent> events;
  late StreamSubscription<TtsQueueEvent> sub;

  setUp(() {
    engine = FakeTtsQueueEngine();
    controller = TtsQueueController(engine);
    events = <TtsQueueEvent>[];
    sub = controller.events.listen(events.add);
  });

  tearDown(() async {
    controller.dispose();
    await sub.cancel();
  });

  List<TtsPlaybackPhase> phases() => events
      .whereType<TtsStateChangedEvent>()
      .map((e) => e.current)
      .toList();

  Future<void> startPlaying({int startIndex = 0}) async {
    await controller.load(makeDoc());
    final ok = await controller.play(startIndex: startIndex);
    expect(ok, isTrue);
    await pump();
    engine.emitStart(startIndex);
    await pump();
  }

  group('load / play 入队与状态机', () {
    test('load → play：idle→loading→playing，队列请求带停顿/偏移/标题/倍速', () async {
      final doc = makeDoc();
      expect(doc.length, 4);
      expect(doc.sentences.map((s) => s.paragraphIndex).toList(), [0, 0, 1, 1]);
      await controller.load(doc);
      expect(controller.phase, TtsPlaybackPhase.idle);
      expect(controller.currentSentenceIndex, 0);
      final ok = await controller.play();
      await pump();
      expect(ok, isTrue);
      expect(controller.phase, TtsPlaybackPhase.playing);
      expect(phases(), [TtsPlaybackPhase.loading, TtsPlaybackPhase.playing]);
      expect(engine.queues.length, 1);
      final req = engine.queues.single;
      expect(req.utterances.map((u) => u.index).toList(), [0, 1, 2, 3]);
      // 同段句间 160ms，跨段 420ms，末句 0。
      expect(req.utterances.map((u) => u.postDelayMs).toList(), [160, 420, 160, 0]);
      expect(req.utterances.map((u) => u.startOffsetMs).toList(), doc.sentenceStartOffsetsMs);
      expect(req.title, '测试节目');
      expect(req.languageTag, 'zh-CN');
      expect(req.estimatedDurationMs, doc.estimatedDurationMs);
      expect(req.engineRate, 1.0);
      expect(req.startPaused, isFalse);
      expect(req.generation, 1);
    });

    test('startIndex 起播：入队只含该句到文末，句下标仍是绝对下标', () async {
      await controller.load(makeDoc());
      expect(await controller.play(startIndex: 2), isTrue);
      await pump();
      final req = engine.queues.single;
      expect(req.utterances.map((u) => u.index).toList(), [2, 3]);
      expect(req.utterances.first.startOffsetMs, makeDoc().sentenceStartOffsetsMs[2]);
    });

    test('播放中再 play(startIndex) 会先停旧队列并补发 cancelled', () async {
      await startPlaying();
      expect(await controller.play(startIndex: 1), isTrue);
      await pump();
      expect(engine.stopCalls, 1);
      final cancelled = events
          .whereType<TtsSentenceFinishEvent>()
          .where((e) => e.reason == TtsSentenceFinishReason.cancelled)
          .toList();
      expect(cancelled.single.sentenceIndex, 0);
      expect(engine.queues.last.utterances.first.index, 1);
      expect(controller.phase, TtsPlaybackPhase.playing);
    });

    test('空文档：play 进入 error(textEmpty)，返回 false', () async {
      await controller.load(TtsDocument.fromText(id: 'empty', text: '   '));
      final ok = await controller.play();
      await pump();
      expect(ok, isFalse);
      expect(controller.phase, TtsPlaybackPhase.error);
      expect(controller.error!.category, TtsErrorCategory.textEmpty);
      expect(controller.error!.messageKey, 'tts.error.textEmpty');
      expect(events.whereType<TtsErrorEvent>().length, 1);
      expect(controller.snapshotProgress(), isNull);
    });

    test('未 load 直接 play 返回 false', () async {
      expect(await controller.play(), isFalse);
      expect(controller.phase, TtsPlaybackPhase.idle);
    });

    test('引擎不可用（speakQueue 抛 TtsEngineException）→ error + 分类', () async {
      engine.failSpeakWith = TtsError.fromCategory(
        TtsErrorCategory.engineUnavailable,
        code: 'tts_init_failed',
      );
      await controller.load(makeDoc());
      final ok = await controller.play();
      await pump();
      expect(ok, isFalse);
      expect(controller.phase, TtsPlaybackPhase.error);
      expect(controller.error!.category, TtsErrorCategory.engineUnavailable);
      expect(controller.error!.recoverable, isFalse);
    });
  });

  group('逐句事件与播完', () {
    test('start/finish/word 事件推进当前句；全部播完进 finished', () async {
      await startPlaying();
      expect(controller.currentSentenceIndex, 0);
      engine.emitWord(0, 0, 2);
      await pump();
      final word = events.whereType<TtsWordRangeEvent>().single;
      expect(word.sentenceIndex, 0);
      expect(word.start, 0);
      expect(word.end, 2);

      engine.emitFinish(0);
      await pump();
      expect(
        events.whereType<TtsSentenceFinishEvent>().single.reason,
        TtsSentenceFinishReason.completed,
      );
      engine.emitStart(1);
      engine.emitFinish(1);
      engine.emitStart(2);
      engine.emitFinish(2);
      engine.emitStart(3);
      engine.emitFinish(3);
      engine.emitQueueFinished();
      await pump();
      expect(controller.phase, TtsPlaybackPhase.finished);
      expect(controller.currentSentenceIndex, isNull);
      expect(controller.lastSentenceIndex, 3);
      expect(events.whereType<TtsQueueFinishedEvent>().length, 1);
      expect(
        events.whereType<TtsSentenceStartEvent>().map((e) => e.sentenceIndex).toList(),
        [0, 1, 2, 3],
      );
      final snapshot = controller.snapshotProgress(now: DateTime.utc(2027, 1, 2));
      expect(snapshot!.sentenceIndex, 3);
      expect(snapshot.docId, 'ep');
    });

    test('pause 中不接受 word 回调；播完后迟到事件被忽略', () async {
      await startPlaying();
      await controller.pause();
      await pump();
      engine.emitWord(0, 0, 1);
      await pump();
      expect(events.whereType<TtsWordRangeEvent>(), isEmpty);
      await controller.resume();
      await pump();
      engine.emitQueueFinished();
      await pump();
      expect(controller.phase, TtsPlaybackPhase.finished);
      engine.emitStart(1);
      engine.emitFinish(1);
      await pump();
      expect(events.whereType<TtsSentenceStartEvent>().length, 1);
    });

    test('引擎报错事件 → error 状态 + TtsErrorEvent；后续事件忽略', () async {
      await startPlaying();
      engine.emitError(
        TtsError.fromCategory(
          TtsErrorCategory.audioSession,
          code: 'audio_session_failed',
        ),
      );
      await pump();
      expect(controller.phase, TtsPlaybackPhase.error);
      expect(controller.error!.category, TtsErrorCategory.audioSession);
      expect(engine.stopCalls, greaterThanOrEqualTo(1));
      engine.emitStart(1);
      await pump();
      expect(controller.currentSentenceIndex, 0);
    });
  });

  group('暂停 / 恢复 / 停止', () {
    test('playing ⇄ paused；停止补发 cancelled 并保留最近句', () async {
      await startPlaying();
      await controller.pause();
      await pump();
      expect(controller.phase, TtsPlaybackPhase.paused);
      expect(engine.pauseCalls, 1);
      await controller.pause(); // 非 playing 忽略
      expect(engine.pauseCalls, 1);
      await controller.resume();
      await pump();
      expect(controller.phase, TtsPlaybackPhase.playing);
      expect(engine.resumeCalls, 1);

      await controller.stop();
      await pump();
      expect(controller.phase, TtsPlaybackPhase.stopped);
      expect(controller.currentSentenceIndex, isNull);
      expect(controller.lastSentenceIndex, 0);
      expect(engine.stopCalls, 1);
      final cancelled = events
          .whereType<TtsSentenceFinishEvent>()
          .where((e) => e.reason == TtsSentenceFinishReason.cancelled);
      expect(cancelled.length, 1);
      // 幂等：再 stop 不再发事件、不再调引擎。
      await controller.stop();
      await pump();
      expect(engine.stopCalls, 1);
      expect(controller.phase, TtsPlaybackPhase.stopped);
    });

    test('当前句已 finish 后 stop 不再补发 cancelled', () async {
      await startPlaying();
      engine.emitFinish(0);
      await pump();
      await controller.stop();
      await pump();
      expect(
        events
            .whereType<TtsSentenceFinishEvent>()
            .where((e) => e.reason == TtsSentenceFinishReason.cancelled),
        isEmpty,
      );
    });

    test('idle 状态 stop 是 no-op', () async {
      await controller.load(makeDoc());
      await controller.stop();
      expect(engine.stopCalls, 0);
      expect(controller.phase, TtsPlaybackPhase.idle);
    });
  });

  group('jumpTo / next / previous（restarting 过渡态）', () {
    test('jumpTo 播放中：补 cancelled → restarting → 从目标句重入队 → playing', () async {
      await startPlaying();
      events.clear();
      await controller.jumpTo(2);
      await pump();
      expect(phases(), [TtsPlaybackPhase.restarting, TtsPlaybackPhase.playing]);
      expect(engine.stopCalls, 1);
      expect(engine.queues.last.utterances.map((u) => u.index).toList(), [2, 3]);
      expect(controller.currentSentenceIndex, 2);
      final cancelled = events
          .whereType<TtsSentenceFinishEvent>()
          .where((e) => e.reason == TtsSentenceFinishReason.cancelled);
      expect(cancelled.single.sentenceIndex, 0);
    });

    test('jumpTo 暂停中：重入队后直接进入 playing', () async {
      await startPlaying();
      await controller.pause();
      await pump();
      events.clear();
      await controller.jumpTo(1);
      await pump();
      expect(phases(), [TtsPlaybackPhase.restarting, TtsPlaybackPhase.playing]);
      expect(engine.queues.last.utterances.first.index, 1);
    });

    test('jumpTo 未在播（stopped/finished）等价于 play(startIndex)', () async {
      await startPlaying();
      await controller.stop();
      await pump();
      events.clear();
      await controller.jumpTo(3);
      await pump();
      expect(phases(), [TtsPlaybackPhase.loading, TtsPlaybackPhase.playing]);
      expect(engine.queues.last.utterances.map((u) => u.index).toList(), [3]);
    });

    test('next / previous 边界：末句 next 不动，首句 previous 从头重播', () async {
      await startPlaying();
      await controller.next();
      await pump();
      expect(controller.currentSentenceIndex, 1);
      expect(engine.queues.last.utterances.first.index, 1);
      await controller.previous();
      await pump();
      expect(controller.currentSentenceIndex, 0);
      await controller.previous(); // 首句再从该句开始
      await pump();
      expect(controller.currentSentenceIndex, 0);
      expect(engine.queues.last.utterances.first.index, 0);

      await controller.jumpTo(3);
      await pump();
      final queueCount = engine.queues.length;
      await controller.next();
      await pump();
      expect(engine.queues.length, queueCount);
      expect(controller.currentSentenceIndex, 3);
    });
  });

  group('setRate：stop 后从当前句重入队（当前句从句首重播）', () {
    test('播放中切倍速：cancelled → restarting → 新档位从当前句首入队 → playing', () async {
      await startPlaying();
      engine.emitStart(1); // 当前播到第 1 句
      await pump();
      events.clear();
      await controller.setRate(TtsRate.x150);
      await pump();
      expect(controller.rate, TtsRate.x150);
      expect(engine.rateChanges, [TtsRate.x150]);
      expect(phases(), [TtsPlaybackPhase.restarting, TtsPlaybackPhase.playing]);
      expect(engine.stopCalls, 1);
      final req = engine.queues.last;
      expect(req.rate, TtsRate.x150);
      expect(req.startPaused, isFalse);
      expect(req.engineRate, 1.5); // fake 引擎 engine=fake → other 平台按名义值
      expect(req.utterances.map((u) => u.index).toList(), [1, 2, 3]);
      final cancelled = events
          .whereType<TtsSentenceFinishEvent>()
          .where((e) => e.reason == TtsSentenceFinishReason.cancelled);
      expect(cancelled.single.sentenceIndex, 1);
      expect(controller.currentSentenceIndex, 1);
    });

    test('暂停中切倍速：保持 paused，重新入队后恢复也从当前句首开始', () async {
      await startPlaying();
      await controller.pause();
      await pump();
      events.clear();
      await controller.setRate(TtsRate.x075);
      await pump();
      expect(controller.phase, TtsPlaybackPhase.paused);
      expect(phases(), [TtsPlaybackPhase.restarting, TtsPlaybackPhase.paused]);
      expect(engine.stopCalls, 1);
      expect(engine.pauseCalls, 2); // 用户 pause 1 次 + 重入队后再暂停 1 次
      expect(engine.queues.last.rate, TtsRate.x075);
      // 暂停态重入队带 startPaused：原生在 engine.queue 内直接停在暂停态，先不出声。
      expect(engine.queues.last.startPaused, isTrue);
      expect(engine.queues.last.utterances.first.index, 0);
      await controller.resume();
      await pump();
      expect(controller.phase, TtsPlaybackPhase.playing);
      expect(engine.resumeCalls, 1);
    });

    test('同档位 no-op；未播放时只更新档位，下次 play 生效', () async {
      await startPlaying();
      final queuesBefore = engine.queues.length;
      await controller.setRate(TtsRate.x100);
      expect(engine.queues.length, queuesBefore);
      await controller.stop();
      await pump();
      await controller.setRate(TtsRate.x200);
      expect(controller.rate, TtsRate.x200);
      expect(controller.phase, TtsPlaybackPhase.stopped);
      await controller.play(startIndex: 0);
      await pump();
      expect(engine.queues.last.rate, TtsRate.x200);
      expect(engine.queues.last.engineRate, 2.0);
    });
  });

  group('打断与远程命令', () {
    test('系统打断 began → paused；ended+shouldResume 恢复 playing', () async {
      await startPlaying();
      engine.emitInterruption(began: true);
      await pump();
      expect(controller.phase, TtsPlaybackPhase.paused);
      engine.emitInterruption(began: false, shouldResume: false);
      await pump();
      expect(controller.phase, TtsPlaybackPhase.paused);
      // 重新开始一次打断并允许恢复。
      await controller.resume();
      await pump();
      engine.emitInterruption(began: true);
      await pump();
      expect(controller.phase, TtsPlaybackPhase.paused);
      engine.emitInterruption(began: false, shouldResume: true);
      await pump();
      expect(controller.phase, TtsPlaybackPhase.playing);
      expect(engine.resumeCalls, 1);
    });

    test('用户主动暂停后打断结束不自动恢复', () async {
      await startPlaying();
      await controller.pause();
      await pump();
      engine.emitInterruption(began: true);
      await pump();
      engine.emitInterruption(began: false, shouldResume: true);
      await pump();
      expect(controller.phase, TtsPlaybackPhase.paused);
    });

    test('路由离开（拔耳机）暂停但不记打断暂停：后续打断结束不自动恢复', () async {
      await startPlaying();
      engine.emit(const TtsEngineRouteUnavailableEvent());
      await pump();
      expect(controller.phase, TtsPlaybackPhase.paused);
      expect(
        phases(),
        [TtsPlaybackPhase.loading, TtsPlaybackPhase.playing, TtsPlaybackPhase.paused],
      );
      // 拔耳机后再遇一次「结束带 shouldResume」的打断：保持暂停（与原生一致）。
      engine.emitInterruption(began: false, shouldResume: true);
      await pump();
      expect(controller.phase, TtsPlaybackPhase.paused);
      // 真正的系统打断（在播时发生）仍会 began→paused、ended+shouldResume→playing。
      await controller.resume();
      await pump();
      engine.emitInterruption(began: true);
      await pump();
      expect(controller.phase, TtsPlaybackPhase.paused);
      engine.emitInterruption(began: false, shouldResume: true);
      await pump();
      expect(controller.phase, TtsPlaybackPhase.playing);
    });

    test('暂停态下路由离开事件不改状态（仅 playing 生效）', () async {
      await startPlaying();
      await controller.pause();
      await pump();
      engine.emit(const TtsEngineRouteUnavailableEvent());
      await pump();
      expect(controller.phase, TtsPlaybackPhase.paused);
    });

    test('远程命令：pause/play/toggle/next/previous/seek → 最近句', () async {
      final doc = makeDoc();
      final offsets = doc.sentenceStartOffsetsMs;
      await startPlaying();
      await controller.handleRemoteCommand(
        const TtsRemoteCommand(TtsRemoteCommandKind.pause),
      );
      await pump();
      expect(controller.phase, TtsPlaybackPhase.paused);
      await controller.handleRemoteCommand(
        const TtsRemoteCommand(TtsRemoteCommandKind.play),
      );
      await pump();
      expect(controller.phase, TtsPlaybackPhase.playing);
      await controller.handleRemoteCommand(
        const TtsRemoteCommand(TtsRemoteCommandKind.toggle),
      );
      await pump();
      expect(controller.phase, TtsPlaybackPhase.paused);
      await controller.handleRemoteCommand(
        const TtsRemoteCommand(TtsRemoteCommandKind.toggle),
      );
      await pump();
      expect(controller.phase, TtsPlaybackPhase.playing);

      await controller.handleRemoteCommand(
        const TtsRemoteCommand(TtsRemoteCommandKind.next),
      );
      await pump();
      expect(controller.currentSentenceIndex, 1);
      await controller.handleRemoteCommand(
        const TtsRemoteCommand(TtsRemoteCommandKind.previous),
      );
      await pump();
      expect(controller.currentSentenceIndex, 0);

      // seek 到第 3 句时间轴中间 → 最近句（第 3 句）。
      final targetMs = offsets[3] + 10;
      await controller.handleRemoteCommand(
        TtsRemoteCommand(TtsRemoteCommandKind.seek, positionMs: targetMs),
      );
      await pump();
      expect(controller.currentSentenceIndex, 3);

      // 通过引擎事件下发远程命令也走同一处理。
      engine.emitRemote(
        const TtsRemoteCommand(TtsRemoteCommandKind.seek, positionMs: -1),
      );
      await pump();
      expect(controller.currentSentenceIndex, 0);
    });

    test('远程 play 在 stopped 后从最近句续播', () async {
      await startPlaying();
      engine.emitStart(2);
      await pump();
      await controller.stop();
      await pump();
      await controller.handleRemoteCommand(
        const TtsRemoteCommand(TtsRemoteCommandKind.play),
      );
      await pump();
      expect(controller.phase, TtsPlaybackPhase.playing);
      expect(engine.queues.last.utterances.first.index, 2);
    });
  });

  test('dispose 后停止引擎并忽略后续事件', () async {
    final localEngine = FakeTtsQueueEngine();
    final local = TtsQueueController(localEngine);
    await local.load(makeDoc());
    await local.play();
    await pump();
    local.dispose();
    await pump();
    expect(localEngine.stopCalls, greaterThanOrEqualTo(1));
    localEngine.emitStart(1);
    await pump();
    expect(local.currentSentenceIndex, 0);
    expect(await local.play(), isFalse);
  });
}
