import 'dart:async';

import 'package:kit_agent/kit_agent.dart';
import 'package:kit/kit.dart' hide MemoryStorageBackend;
import 'package:kit/kit_ui.dart' as ui;
import 'package:material_ui/material_ui.dart';

import '../i18n/demo_strings.dart';
import 'local_ai_demo_controller.dart';

/// 本地对话演示页：接 `LocalFirstAgentRuntime`（假本地 + 假云端）。
///
/// 演示路径：未就绪 → 提示下载（设置页）→ 就绪 → 本地流式 → 失败回退 / 报错；
/// 页内可切换三种路由策略与下一轮本地假回复脚本。**不调用真实模型**。
class LocalAiChatPage extends StatefulWidget {
  const LocalAiChatPage({
    super.key,
    required this.localAi,
    required this.onBackClick,
  });

  final LocalAiDemoController localAi;
  final VoidCallback onBackClick;

  @override
  State<LocalAiChatPage> createState() => _LocalAiChatPageState();
}

class _LocalAiChatPageState extends State<LocalAiChatPage> {
  static const SkillDefinition _demoSkill = SkillDefinition(
    id: 'local-ai-demo',
    name: 'Local AI Demo',
    description: 'Demo skill for the on-device chat sample',
    systemPrompt: 'You are a helpful demo assistant running on device.',
    tools: [],
  );

  final ChatLog log = ChatLog();
  final TextEditingController inputC = TextEditingController();
  late final AgentSession _session = widget.localAi.runtime.session(_demoSkill);
  late final StreamSubscription<List<ChatMessage>> _logSub;
  late final StreamSubscription<bool> _consentSub;
  bool _busy = false;
  bool _consentDialogOpen = false;

  @override
  void initState() {
    super.initState();
    widget.localAi.addListener(_onChanged);
    _logSub = log.stream.listen((_) => _onChanged());
    _consentSub = widget.localAi.consent.gate.presentationStream.listen((
      presented,
    ) {
      if (presented && mounted) unawaited(_presentConsentDialog());
    });
  }

  @override
  void dispose() {
    widget.localAi.removeListener(_onChanged);
    unawaited(_logSub.cancel());
    unawaited(_consentSub.cancel());
    _session.dispose();
    inputC.dispose();
    log.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _presentConsentDialog() async {
    if (_consentDialogOpen) return;
    _consentDialogOpen = true;
    final strings = ui.KitStringsScope.of(context);
    final agreed = await ui.ConfirmDialog.show(
      context,
      title: strings.aiConsentTitle,
      message: strings.aiConsentMessage,
      confirmText: strings.aiConsentAgree,
      dismissText: strings.aiConsentDeny,
    );
    _consentDialogOpen = false;
    widget.localAi.consent.resolve(agreed);
  }

  String _policyLabel(DemoStrings strings, LocalRoutingPolicy policy) =>
      switch (policy) {
        LocalRoutingPolicy.localOnly => strings.localAiPolicyLocalOnly,
        LocalRoutingPolicy.localPreferred =>
          strings.localAiPolicyLocalPreferred,
        LocalRoutingPolicy.cloudOnly => strings.localAiPolicyCloudOnly,
      };

  String _nextReplyLabel(DemoStrings strings, LocalAiNextReply reply) =>
      switch (reply) {
        LocalAiNextReply.normal => strings.localAiNextReplyNormal,
        LocalAiNextReply.failBeforeText => strings.localAiNextReplyFailBefore,
        LocalAiNextReply.failAfterText => strings.localAiNextReplyFailAfter,
      };

  Future<void> _pickPolicy() async {
    final strings = DemoStrings.of(context);
    const options = [
      LocalRoutingPolicy.localOnly,
      LocalRoutingPolicy.localPreferred,
      LocalRoutingPolicy.cloudOnly,
    ];
    final index = await ui.SelectDialog.show(
      context,
      title: strings.localAiPolicyRow,
      options: [for (final p in options) _policyLabel(strings, p)],
      selectedIndex: options.indexOf(widget.localAi.policy),
      immediate: true,
    );
    if (index != null) widget.localAi.setPolicy(options[index]);
  }

  Future<void> _pickNextReply() async {
    final strings = DemoStrings.of(context);
    const options = LocalAiNextReply.values;
    final index = await ui.SelectDialog.show(
      context,
      title: strings.localAiNextReplyRow,
      options: [for (final r in options) _nextReplyLabel(strings, r)],
      selectedIndex: options.indexOf(widget.localAi.nextReply),
      immediate: true,
    );
    if (index != null) widget.localAi.setNextReply(options[index]);
  }

  Future<void> _send() async {
    final text = inputC.text.trim();
    if (text.isEmpty || _busy) return;
    final strings = DemoStrings.of(context);
    final kit = ui.KitStringsScope.of(context);
    if (!widget.localAi.enabled) {
      log.system(strings.localAiDisabledHint);
      return;
    }

    var availability = widget.localAi.availability.current;
    if (availability.reason == AiAvailabilityReason.consentRequired) {
      final agreed = await widget.localAi.consent.ensureConsent();
      if (!agreed || !mounted) {
        log.system(
          kit.aiUnavailableMessage(AiAvailabilityReason.consentRequired),
        );
        return;
      }
      availability = widget.localAi.availability.current;
    }
    if (!availability.isAvailable) {
      final reason = availability.reason;
      // 本地专属原因（未下载 / 设备不支持）交给路由运行时：localPreferred 回退云端、
      // localOnly 报错；其余全局门控直接给出明确原因。
      if (reason != AiAvailabilityReason.modelNotReady &&
          reason != AiAvailabilityReason.deviceUnsupported) {
        log.system(kit.aiUnavailableMessage(reason));
        return;
      }
    }

    inputC.clear();
    setState(() => _busy = true);
    final history = chatHistoryTurns(log.completedMessages);
    log.user(text);
    widget.localAi.prepareNextLocalReply(
      failureMessage: strings.localAiFakeFailureMessage,
      partialText: strings.localAiFakePartialReply,
    );
    await for (final ev in _session.send(text, history: history)) {
      if (!mounted) break;
      log.onEvent(ev);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final strings = DemoStrings.of(context);
    final kit = ui.KitStringsScope.of(context);
    final tokens = ui.KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;

    return Scaffold(
      body: ui.KitHeaderScaffold(
        header: ui.KitHeader(
          title: strings.localAiChatTitle,
          leading1: IconButton(
            icon: Icon(ui.themedIcon(context, Icons.arrow_back)),
            tooltip: kit.back,
            onPressed: widget.onBackClick,
          ),
        ),
        bodyBuilder: (context) => Column(
          children: [
            SizedBox(height: MediaQuery.paddingOf(context).top),
            ui.SettingsCard(
              children: [
                ui.LocalAiStatusRow(state: widget.localAi.state),
                ui.AppSettingsRow(
                  icon: Icons.alt_route_outlined,
                  title: strings.localAiPolicyRow,
                  value: _policyLabel(strings, widget.localAi.policy),
                  onClick: _pickPolicy,
                ),
                ui.AppSettingsRow(
                  icon: Icons.tune_outlined,
                  title: strings.localAiNextReplyRow,
                  value: _nextReplyLabel(strings, widget.localAi.nextReply),
                  onClick: _pickNextReply,
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    ui.themedIcon(context, Icons.science_outlined),
                    size: 14,
                    color: tokens.colorScheme.onSurfaceVariant,
                  ),
                  SizedBox(width: ui.themedSpace(context, 6)),
                  Expanded(
                    child: Text(
                      strings.localAiDemoNotice,
                      style: tokens.textTheme.bodySmall?.copyWith(
                        color: tokens.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ui.ChatMessageList(
                messages: ui.mapChatMessages(log.messages),
                padding: ui.themedInsets(
                  context,
                  EdgeInsets.symmetric(horizontal: ios26 ? 16 : 8, vertical: 8),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                ios26 ? 16 : 8,
                4,
                ios26 ? 16 : 8,
                MediaQuery.paddingOf(context).bottom + (ios26 ? 12 : 8),
              ),
              child: Row(
                crossAxisAlignment: ios26
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: ui.ComposerField(
                      value: inputC.text,
                      controller: inputC,
                      onValueChange: (_) {},
                      placeholder: strings.localAiChatHint,
                      showMic: false,
                      onMicTap: () {},
                      micContentDescription: strings.localAiChatSend,
                      onSubmit: _send,
                    ),
                  ),
                  SizedBox(width: ui.themedSpace(context, 8)),
                  ui.FilledIconButton(
                    icon: ios26 ? Icons.arrow_upward : Icons.send,
                    tooltip: strings.localAiChatSend,
                    enabled: !_busy,
                    onPressed: _send,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
