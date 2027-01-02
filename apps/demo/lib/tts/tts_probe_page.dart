import 'dart:async';
import 'dart:convert';

import 'package:kit/kit.dart'
    show
        TtsDocument,
        TtsLanguage,
        TtsPlaybackPhase,
        TtsPlaybackPhaseX,
        TtsPlaybackOptions,
        TtsQueueController,
        TtsQueueEvent,
        TtsQueueFinishedEvent,
        TtsRate,
        TtsSentence,
        TtsSentenceFinishEvent,
        TtsSentenceStartEvent,
        TtsStateChangedEvent,
        TtsWordRangeEvent,
        TtsErrorEvent;
import 'package:kit/kit_ui.dart' as ui;
import 'package:material_ui/material_ui.dart';

import '../i18n/demo_strings.dart';

/// TTS 播客探针页：底座 `kit/tts` 播客级契约的最小实播验证页。
///
/// 验证：逐句入队 + 当前句高亮（onSentenceStart），暂停/续播、上一句/下一句、
/// 点句跳转、五档倍速（播放中切换从当前句重播）、结构化日志（后台续播靠
/// 生命周期 + 句子事件日志佐证）。事件日志同时 `debugPrint` 成
/// `[TTS-PROBE] {json}` 供模拟器外部采集。
class TtsProbePage extends StatefulWidget {
  const TtsProbePage({
    super.key,
    this.onBackClick,
    this.controller,
    this.document,
  });

  final VoidCallback? onBackClick;

  /// 测试/探针注入；默认 `MethodChannelTtsQueueEngine`（真实原生通道）。
  final TtsQueueController? controller;
  final TtsDocument? document;

  @override
  State<TtsProbePage> createState() => _TtsProbePageState();
}

class _TtsProbePageState extends State<TtsProbePage>
    with WidgetsBindingObserver {
  late final TtsQueueController _controller;
  bool _ownsController = false;
  StreamSubscription<TtsQueueEvent>? _sub;
  TtsDocument? _doc;
  bool _loaded = false;
  final List<String> _logLines = <String>[];
  int _logSeq = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsController = widget.controller == null;
    _controller =
        widget.controller ??
        TtsQueueController(
          ui.MethodChannelTtsQueueEngine(),
          options: const TtsPlaybackOptions(),
        );
    _controller.addListener(_onChanged);
    _sub = _controller.events.listen(_onEvent);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_doc != null) return;
    final strings = DemoStrings.of(context);
    final doc =
        widget.document ??
        TtsDocument.fromText(
          id: 'demo-podcast-probe',
          title: strings.ttsProbeTitle,
          text: strings.ttsProbeScript,
          languageTag: TtsLanguage.resolve(
            strings.ttsProbeScript,
            appLanguageTag: 'zh-CN',
          ),
        );
    _doc = doc;
    if (!_loaded) {
      _loaded = true;
      unawaited(_controller.load(doc, rate: _controller.rate));
      _writeLog('load', {
        'docId': doc.id,
        'sentences': doc.length,
        'contentHash': doc.contentHash,
        'estimatedMs': doc.estimatedDurationMs,
        'language': doc.languageTag,
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onChanged);
    unawaited(_sub?.cancel());
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _writeLog('lifecycle', {'state': state.name});
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _onEvent(TtsQueueEvent event) {
    final Map<String, Object?> payload = switch (event) {
      TtsStateChangedEvent(:final previous, :final current) => {
        'event': 'state',
        'from': previous.name,
        'to': current.name,
      },
      TtsSentenceStartEvent(:final sentenceIndex) => {
        'event': 'sentenceStart',
        'index': sentenceIndex,
      },
      TtsSentenceFinishEvent(:final sentenceIndex, :final reason) => {
        'event': 'sentenceFinish',
        'index': sentenceIndex,
        'reason': reason.name,
      },
      TtsWordRangeEvent(:final sentenceIndex, :final start, :final end) => {
        'event': 'wordRange',
        'index': sentenceIndex,
        'start': start,
        'end': end,
      },
      TtsQueueFinishedEvent() => {'event': 'queueFinished'},
      TtsErrorEvent(:final error) => {
        'event': 'error',
        'category': error.category.name,
        'messageKey': error.messageKey,
        'recoverable': error.recoverable,
      },
    };
    final name = payload.remove('event')! as String;
    _writeLog(name, payload);
    if (mounted) setState(() {});
  }

  void _writeLog(String event, Map<String, Object?> extra) {
    final doc = _doc;
    final current = _controller.currentSentenceIndex;
    final record = <String, Object?>{
      'seq': ++_logSeq,
      't': DateTime.now().toIso8601String(),
      'event': event,
      'phase': _controller.phase.name,
      'rate': _controller.rate.label,
      'rateKey': _controller.rate.name,
      'current': current,
      'total': doc?.length ?? 0,
      'sentence': (current != null && doc != null && current < doc.length)
          ? doc.sentences[current].displayText
          : null,
      'engine': _controller.capabilities.engine,
      ...extra,
    };
    final line = jsonEncode(record);
    // 结构化日志：外部按 `[TTS-PROBE]` 前缀采集。
    debugPrint('[TTS-PROBE] $line');
    _logLines.insert(0, line);
    if (_logLines.length > 8) _logLines.removeRange(8, _logLines.length);
  }

  Future<void> _act(Future<void> Function() action) async {
    await action();
  }

  Future<void> _onPlayPressed() async {
    if (_controller.phase == TtsPlaybackPhase.paused) {
      await _controller.resume();
      return;
    }
    if (_controller.isActive) return;
    await _controller.play(
      startIndex: _controller.lastSentenceIndex ?? 0,
    );
  }

  String _phaseLabel(DemoStrings strings, TtsPlaybackPhase phase) =>
      switch (phase) {
        TtsPlaybackPhase.idle => strings.ttsProbeStateIdle,
        TtsPlaybackPhase.loading => strings.ttsProbeStateLoading,
        TtsPlaybackPhase.playing => strings.ttsProbeStatePlaying,
        TtsPlaybackPhase.paused => strings.ttsProbeStatePaused,
        TtsPlaybackPhase.stopped => strings.ttsProbeStateStopped,
        TtsPlaybackPhase.finished => strings.ttsProbeStateFinished,
        TtsPlaybackPhase.error => strings.ttsProbeStateError,
        TtsPlaybackPhase.restarting => strings.ttsProbeStateRestarting,
      };

  @override
  Widget build(BuildContext context) {
    final strings = DemoStrings.of(context);
    final kit = ui.KitStringsScope.of(context);
    final tokens = ui.KitTheme.of(context);
    final doc = _doc;
    final phase = _controller.phase;
    final current = _controller.currentSentenceIndex;
    final showHighlight =
        phase == TtsPlaybackPhase.playing ||
        phase == TtsPlaybackPhase.paused ||
        phase == TtsPlaybackPhase.restarting;
    final caps = _controller.capabilities;
    final error = _controller.error;

    return Scaffold(
      body: ui.KitHeaderScaffold(
        header: ui.KitHeader(
          title: strings.ttsProbeTitle,
          leading1: widget.onBackClick == null
              ? null
              : IconButton(
                  icon: Icon(ui.themedIcon(context, Icons.arrow_back)),
                  tooltip: kit.back,
                  onPressed: widget.onBackClick,
                ),
        ),
        bodyBuilder: (context) => Column(
          children: [
            SizedBox(height: MediaQuery.paddingOf(context).top),
            Expanded(
              child: ListView(
                padding: ui.themedInsets(
                  context,
                  const EdgeInsets.fromLTRB(20, 8, 20, 24),
                ),
                children: [
                  ui.AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.ttsProbeIntro,
                          style: tokens.textTheme.bodySmall?.copyWith(
                            color: tokens.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        SizedBox(height: ui.themedSpace(context, 10)),
                        _infoRow(
                          strings.ttsProbeStateLabel,
                          _phaseLabel(strings, phase),
                          key: const Key('tts_probe_state'),
                        ),
                        _infoRow(
                          strings.ttsProbeCurrentLabel,
                          current == null || doc == null
                              ? '—'
                              : '${current + 1}/${doc.length}',
                          key: const Key('tts_probe_current'),
                        ),
                        _infoRow(
                          strings.ttsProbeRateLabel,
                          _controller.rate.label,
                          key: const Key('tts_probe_rate'),
                        ),
                        _infoRow(
                          strings.ttsProbeEngineLabel,
                          caps.engine,
                          key: const Key('tts_probe_engine'),
                        ),
                        _infoRow(
                          strings.ttsProbeCapabilitiesLabel,
                          'sentence=${caps.sentenceCallbacks} '
                              'word=${caps.wordCallbacks} '
                              'background=${caps.backgroundPlayback} '
                              'pauseResume=${caps.supportsPauseResume}',
                          key: const Key('tts_probe_caps'),
                        ),
                        if (error != null) ...[
                          SizedBox(height: ui.themedSpace(context, 6)),
                          Text(
                            kit.ttsErrorFor(error.messageKey),
                            key: const Key('tts_probe_error'),
                            style: tokens.textTheme.bodySmall?.copyWith(
                              color: tokens.colorScheme.error,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(height: ui.themedSpace(context, 12)),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ui.PrimaryButton(
                        key: const Key('tts_probe_play'),
                        text: phase == TtsPlaybackPhase.paused
                            ? strings.ttsProbeResume
                            : strings.ttsProbePlay,
                        compact: true,
                        onPressed: _onPlayPressed,
                      ),
                      ui.SecondaryButton(
                        key: const Key('tts_probe_pause'),
                        text: strings.ttsProbePause,
                        onPressed: phase == TtsPlaybackPhase.playing
                            ? () => _act(_controller.pause)
                            : null,
                      ),
                      ui.SecondaryButton(
                        key: const Key('tts_probe_stop'),
                        text: strings.ttsProbeStop,
                        onPressed: phase.isActive
                            ? () => _act(_controller.stop)
                            : null,
                      ),
                      ui.SecondaryButton(
                        key: const Key('tts_probe_prev'),
                        text: strings.ttsProbePrev,
                        onPressed: () => _act(_controller.previous),
                      ),
                      ui.SecondaryButton(
                        key: const Key('tts_probe_next'),
                        text: strings.ttsProbeNext,
                        onPressed: () => _act(_controller.next),
                      ),
                    ],
                  ),
                  SizedBox(height: ui.themedSpace(context, 12)),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final rate in TtsRate.values)
                        ui.KitFilterChip(
                          key: Key('tts_probe_rate_${rate.name}'),
                          title: rate.label,
                          isSelected: _controller.rate == rate,
                          onTap: () => _act(() => _controller.setRate(rate)),
                        ),
                    ],
                  ),
                  SizedBox(height: ui.themedSpace(context, 14)),
                  Text(
                    strings.ttsProbeSentencesLabel,
                    style: tokens.textTheme.titleSmall,
                  ),
                  SizedBox(height: ui.themedSpace(context, 6)),
                  if (doc != null)
                    for (final sentence in doc.sentences)
                      _buildSentenceTile(
                        context,
                        tokens,
                        sentence,
                        highlighted:
                            showHighlight && current == sentence.index,
                      ),
                  SizedBox(height: ui.themedSpace(context, 14)),
                  Text(
                    strings.ttsProbeEventsLabel,
                    style: tokens.textTheme.titleSmall,
                  ),
                  SizedBox(height: ui.themedSpace(context, 6)),
                  for (final line in _logLines)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        line,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.textTheme.bodySmall?.copyWith(
                          color: tokens.colorScheme.onSurfaceVariant,
                          fontFamily: 'monospace',
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value, {Key? key}) {
    final tokens = ui.KitTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: tokens.textTheme.bodyMedium?.copyWith(
                color: tokens.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              key: key,
              style: tokens.textTheme.bodyMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSentenceTile(
    BuildContext context,
    ui.ThemeTokens tokens,
    TtsSentence sentence, {
    required bool highlighted,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ui.AppCard(
        key: Key('tts_probe_sentence_${sentence.index}'),
        padding: const EdgeInsets.all(12),
        border: highlighted
            ? BorderSide(color: tokens.colorScheme.primary, width: 2)
            : null,
        onTap: () => _act(() => _controller.jumpTo(sentence.index)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '#${sentence.index + 1}',
                  style: tokens.textTheme.labelMedium?.copyWith(
                    color: highlighted
                        ? tokens.colorScheme.primary
                        : tokens.colorScheme.onSurfaceVariant,
                    fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                const Spacer(),
                Text(
                  '${(sentence.estimatedDurationMs / 1000).toStringAsFixed(1)}s',
                  style: tokens.textTheme.labelSmall?.copyWith(
                    color: tokens.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              sentence.displayText,
              style: tokens.textTheme.bodyMedium?.copyWith(
                fontWeight: highlighted ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
            if (sentence.text != sentence.displayText) ...[
              const SizedBox(height: 2),
              Text(
                sentence.text,
                style: tokens.textTheme.bodySmall?.copyWith(
                  color: tokens.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
