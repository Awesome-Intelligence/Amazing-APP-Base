import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:kit_agent/kit_agent.dart';

/// demo 里可一键模拟的本地模型五态（给设置页「模拟状态」用）。
enum LocalAiDemoState {
  notDownloaded,
  downloading,
  ready,
  unsupported,
  thermal,
}

/// 本地对话演示页：下一轮本地假回复的脚本。
enum LocalAiNextReply { normal, failBeforeText, failAfterText }

/// 本地 AI 演示控制器：把 FakeLocalModelPlatform → PlatformLocalModelProvider →
/// LocalFirstAgentRuntime 接成一条可交互的链路。
///
/// - 默认关闭（[enabled] = false）、默认策略保守（[policy] = cloudOnly），
///   不影响 demo 现有 AI 入口；
/// - 不联网、不调真实模型：本地走假平台，云端走 `FakeAgentRuntime`；
/// - 复用底座同意门 / 可用性控制器（不绕过）：可用性控制器以同一份
///   [AiConsentController] 为输入，`configured` 固定 true（本地不需要云端 key）。
class LocalAiDemoController extends ChangeNotifier {
  LocalAiDemoController({
    FakeLocalModelPlatform? platform,
    AgentRuntime? cloudRuntime,
    AiConsentController? consent,
  }) : platform =
           platform ??
           FakeLocalModelPlatform(
             autoDownload: true,
             downloadSteps: const [0.18, 0.36, 0.55, 0.74, 0.92, 1.0],
             downloadStepDelay: const Duration(milliseconds: 300),
           ),
       cloudRuntime = cloudRuntime ?? FakeAgentRuntime(),
       consent = consent ?? _memoryConsent() {
    _ownsConsent = consent == null;
    availability = AiAvailabilityController(
      consent: this.consent,
      configured: true,
    );
    provider = PlatformLocalModelProvider(
      spec: this.platform.spec,
      platform: this.platform,
    );
    runtime = LocalFirstAgentRuntime(
      local: provider,
      cloud: this.cloudRuntime,
      policy: policy,
      availability: availability,
      ensureConsent: this.consent.ensureConsent,
    );
    applyLocalModelStateToAvailability(availability, provider.state);
    _sub = provider.stateChanges.listen((state) {
      applyLocalModelStateToAvailability(availability, state);
      notifyListeners();
    });
    _initialCheck = _initialProbe();
  }

  static AiConsentController _memoryConsent() {
    String? raw;
    return AiConsentController(
      read: () async => raw,
      write: (content) async {
        raw = content;
      },
    );
  }

  final FakeLocalModelPlatform platform;
  final AgentRuntime cloudRuntime;
  final AiConsentController consent;
  late final AiAvailabilityController availability;
  late final PlatformLocalModelProvider provider;
  late final LocalFirstAgentRuntime runtime;
  late final StreamSubscription<LocalModelState> _sub;
  late final bool _ownsConsent;
  late final Future<void> _initialCheck;

  /// 首次设备 / 文件探测完成（测试等待用）。
  Future<void> get initialCheck => _initialCheck;

  /// 开关：默认关闭（下游默认零感知）。
  bool enabled = false;

  /// 路由策略：默认仅云端（保守，与现有行为一致）。
  LocalRoutingPolicy policy = LocalRoutingPolicy.cloudOnly;

  /// 未下载时是否已点「稍后」关掉下载提示。
  bool promptDismissed = false;

  /// 下一轮本地假回复脚本。
  LocalAiNextReply nextReply = LocalAiNextReply.normal;

  LocalModelState get state => provider.state;

  Future<void> _initialProbe() async {
    await provider.checkSupport();
    if (!provider.state.isDeviceSupported) notifyListeners();
  }

  void setEnabled(bool value) {
    if (enabled == value) return;
    enabled = value;
    if (!value) promptDismissed = false;
    notifyListeners();
  }

  void setPolicy(LocalRoutingPolicy next) {
    if (policy == next) return;
    policy = next;
    runtime.policy = next;
    notifyListeners();
  }

  void dismissPrompt() {
    if (promptDismissed) return;
    promptDismissed = true;
    notifyListeners();
  }

  void showPrompt() {
    if (!promptDismissed) return;
    promptDismissed = false;
    notifyListeners();
  }

  void setNextReply(LocalAiNextReply next) {
    if (nextReply == next) return;
    nextReply = next;
    notifyListeners();
  }

  Future<void> download() async {
    promptDismissed = false;
    notifyListeners();
    await provider.download();
  }

  Future<void> cancelDownload() => provider.cancelDownload();

  Future<void> deleteModel() => provider.deleteModel();

  /// 设置页「模拟本地模型状态」：用假平台把状态机推到指定状态。
  Future<void> setDemoState(LocalAiDemoState next) async {
    platform.setAutoDownload(false);
    switch (next) {
      case LocalAiDemoState.notDownloaded:
        await platform.cancelDownload(platform.spec);
        platform
          ..setInstalled(false)
          ..setThermalThrottled(false)
          ..setDeviceSupported(true);
        await provider.checkSupport();
      case LocalAiDemoState.downloading:
        await platform.cancelDownload(platform.spec);
        platform
          ..setInstalled(false)
          ..setThermalThrottled(false)
          ..setDeviceSupported(true);
        await provider.checkSupport();
        await provider.download();
        platform.emitProgress(0.42);
      case LocalAiDemoState.ready:
        await platform.cancelDownload(platform.spec);
        platform
          ..setDeviceSupported(true)
          ..setInstalled(true)
          ..setThermalThrottled(false);
        await provider.checkSupport();
      case LocalAiDemoState.unsupported:
        await platform.cancelDownload(platform.spec);
        platform
          ..setThermalThrottled(false)
          ..setDeviceSupported(false, reason: 'lowMemory');
        await provider.checkSupport();
      case LocalAiDemoState.thermal:
        await platform.cancelDownload(platform.spec);
        platform
          ..setDeviceSupported(true)
          ..setInstalled(true)
          ..setThermalThrottled(false);
        await provider.checkSupport();
        platform.setThermalThrottled(true);
        await Future<void>.microtask(() {});
    }
    await Future<void>.microtask(() {});
    notifyListeners();
  }

  /// 对话页发送前调用：按 [nextReply] 准备下一轮本地假回复脚本。
  void prepareNextLocalReply({
    required String failureMessage,
    required String partialText,
  }) {
    switch (nextReply) {
      case LocalAiNextReply.normal:
        platform.setReplies(const [
          FakeLocalReply.text(FakeLocalModelPlatform.defaultReplyText),
        ]);
      case LocalAiNextReply.failBeforeText:
        platform.setReplies([FakeLocalReply.failure(failureMessage)]);
      case LocalAiNextReply.failAfterText:
        platform.setReplies([
          FakeLocalReply.failure(failureMessage, partialText: partialText),
        ]);
    }
  }

  @override
  void dispose() {
    unawaited(_sub.cancel());
    provider.dispose();
    platform.dispose();
    availability.dispose();
    if (_ownsConsent) consent.dispose();
    super.dispose();
  }
}
