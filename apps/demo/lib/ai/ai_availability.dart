import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:kit_agent/kit_agent.dart';

import 'ai_consent.dart';

/// demo 对 AI 可用性的统一接线。
///
/// 所有 AI 入口（聊天输入 / 发送等）只读 [current]，不各自判断信号；
/// 入口本身永远展示，不可用时由入口按 `AiAvailabilityReason` 提示原因。
///
/// 信号来源：
/// - [AiConsentController]：用户总开关（`userDisabled`）与同意状态（`consented`）；
/// - `configured`：由 [DemoApp] 启动时按「注入了 agentRuntime 或配了 API Key」设置；
/// - 地区 / 远程关停 / 设备支持 / 模型就绪：demo 没有对应产品能力，默认可用，
///   保留 [update] 让测试与后续真正接地区配置、远程开关、端侧模型时直接覆盖。
class DemoAiAvailability extends ChangeNotifier {
  factory DemoAiAvailability({
    required AiConsentController consent,
    bool regionAllowed = true,
    bool remotelyDisabled = false,
    bool deviceSupported = true,
    bool modelReady = true,
    bool configured = false,
  }) =>
      DemoAiAvailability._(
        consent,
        regionAllowed,
        remotelyDisabled,
        deviceSupported,
        modelReady,
        configured,
      );

  DemoAiAvailability._(
    this._consent,
    this._regionAllowed,
    this._remotelyDisabled,
    this._deviceSupported,
    this._modelReady,
    this._configured,
  ) {
    _consent.addListener(_onConsentChanged);
  }

  final AiConsentController _consent;
  bool _regionAllowed;
  bool _remotelyDisabled;
  bool _deviceSupported;
  bool _modelReady;
  bool _configured;

  AiAvailabilitySignals get signals => AiAvailabilitySignals(
        regionAllowed: _regionAllowed,
        remotelyDisabled: _remotelyDisabled,
        userDisabled: _consent.userDisabled,
        deviceSupported: _deviceSupported,
        modelReady: _modelReady,
        configured: _configured,
        consented: _consent.hasConsented,
      );

  /// 当前唯一可用性状态。
  AiAvailability get current => AiAvailability.evaluate(signals);

  /// 覆盖任意信号（输入未变的信号不触发通知）。
  void update({
    bool? regionAllowed,
    bool? remotelyDisabled,
    bool? deviceSupported,
    bool? modelReady,
    bool? configured,
  }) {
    var changed = false;
    if (regionAllowed != null && regionAllowed != _regionAllowed) {
      _regionAllowed = regionAllowed;
      changed = true;
    }
    if (remotelyDisabled != null && remotelyDisabled != _remotelyDisabled) {
      _remotelyDisabled = remotelyDisabled;
      changed = true;
    }
    if (deviceSupported != null && deviceSupported != _deviceSupported) {
      _deviceSupported = deviceSupported;
      changed = true;
    }
    if (modelReady != null && modelReady != _modelReady) {
      _modelReady = modelReady;
      changed = true;
    }
    if (configured != null && configured != _configured) {
      _configured = configured;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void _onConsentChanged() => notifyListeners();

  @override
  void dispose() {
    _consent.removeListener(_onConsentChanged);
    super.dispose();
  }
}
