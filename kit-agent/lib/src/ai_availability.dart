/// AI 可用性的纯逻辑状态机。
///
/// 放在 kit-agent 而不是 kit 数据层：AI 同意门（`AIConsentGate`）已经在这里，
/// 可用性是「同一个 AI 功能此刻为什么不能用」的唯一口径，跟着 AI 契约走；
/// kit-agent 是纯 Dart，Web / CLI / 单测都能直接用，不依赖 Flutter。
///
/// 调用方只读 [AiAvailability.evaluate] 的结果，不再在各页面自己 `if` 某一两个信号：
/// 入口始终展示，不可用时按 [AiAvailabilityReason] 给出唯一、明确的原因。
library;

/// 决定 AI 能否使用的输入信号。
///
/// 全部要求显式传入：少写一个信号就可能把「不能用」误判成「能用」。
class AiAvailabilitySignals {
  const AiAvailabilitySignals({
    required this.regionAllowed,
    required this.remotelyDisabled,
    required this.userDisabled,
    required this.deviceSupported,
    required this.modelReady,
    required this.configured,
    required this.consented,
  });

  /// 当前地区 / 法规是否允许使用 AI。
  final bool regionAllowed;

  /// 服务端是否远程关停（事故、成本或合规下架）。
  final bool remotelyDisabled;

  /// 用户是否自己关闭了 AI 功能。
  final bool userDisabled;

  /// 当前设备 / 平台是否支持 AI（例如端侧模型能力）。
  final bool deviceSupported;

  /// 本次要用的模型是否已就绪（端侧下载完成 / 远端探活通过）。
  final bool modelReady;

  /// 是否已配置（API Key / 网关地址等）。
  final bool configured;

  /// 用户是否已同意 AI 数据使用条款。
  final bool consented;
}

/// AI 可用性的唯一原因枚举（`available` 表示全通过）。
enum AiAvailabilityReason {
  regionUnavailable,
  remotelyDisabled,
  userDisabled,
  deviceUnsupported,
  modelNotReady,
  notConfigured,
  consentRequired,
  available,
}

/// 评估结果：一个唯一状态 [reason]（可读 [isAvailable]）。
class AiAvailability {
  const AiAvailability._(this.reason);

  final AiAvailabilityReason reason;

  bool get isAvailable => reason == AiAvailabilityReason.available;

  /// 全通过时的结果。
  static const AiAvailability available =
      AiAvailability._(AiAvailabilityReason.available);

  /// 按固定优先级评估，返回唯一原因。
  ///
  /// 顺序及理由（**合规类永远最前**，用户能自己处理的原因排在诊断类之后）：
  /// 1. `regionUnavailable` —— 地区 / 法规不允许时，其它任何条件都无意义，
  ///    也绝不能在受限地区把入口打开；合规优先级最高。
  /// 2. `remotelyDisabled` —— 厂商远程关停（事故 / 紧急下架）同样是合规与安全兜底，
  ///    高于用户和设备状态：即使本地看起来都正常也必须立刻停。
  /// 3. `userDisabled` —— 用户主动关闭是明确意图；此时不该再提示「没配 Key」
  ///    或「请同意」，尊重用户选择优先于一切诊断。
  /// 4. `deviceUnsupported` —— 硬件 / 平台硬能力不够，用户怎么设置都解决不了；
  ///    比「模型没就绪」「没配置」更根本。
  /// 5. `modelNotReady` —— 设备支持但模型资源还没准备好（下载 / 加载中），
  ///    是暂时状态，排在配置错误前：先等就绪比让用户反复检查配置更准确。
  /// 6. `notConfigured` —— 产品侧配置缺失（Key / 网关地址），用户可修，
  ///    且修好之后才轮到同意弹窗，所以排在同意之前。
  /// 7. `consentRequired` —— 最后一道门：前面条件都满足，只差用户同意；
  ///    同意后即可用，所以优先级最低。
  /// 8. `available` —— 全部通过。
  static AiAvailability evaluate(AiAvailabilitySignals signals) {
    if (!signals.regionAllowed) {
      return const AiAvailability._(AiAvailabilityReason.regionUnavailable);
    }
    if (signals.remotelyDisabled) {
      return const AiAvailability._(AiAvailabilityReason.remotelyDisabled);
    }
    if (signals.userDisabled) {
      return const AiAvailability._(AiAvailabilityReason.userDisabled);
    }
    if (!signals.deviceSupported) {
      return const AiAvailability._(AiAvailabilityReason.deviceUnsupported);
    }
    if (!signals.modelReady) {
      return const AiAvailability._(AiAvailabilityReason.modelNotReady);
    }
    if (!signals.configured) {
      return const AiAvailability._(AiAvailabilityReason.notConfigured);
    }
    if (!signals.consented) {
      return const AiAvailability._(AiAvailabilityReason.consentRequired);
    }
    return available;
  }

  @override
  bool operator ==(Object other) =>
      other is AiAvailability && other.reason == reason;

  @override
  int get hashCode => reason.hashCode;

  @override
  String toString() => 'AiAvailability(${reason.name})';
}
