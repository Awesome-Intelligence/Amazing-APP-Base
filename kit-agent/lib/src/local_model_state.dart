/// 本地模型五态（+ 可选 error 态）。
///
/// 对应原 brief 的五态：未下载 / 下载中(progress) / 就绪 / 设备不支持(reason) /
/// 发热(thermal)。「发热」在 `AiAvailabilityReason` 里没有对应枚举值——为不破坏
/// 下游穷尽 switch，默认不加枚举值，由本状态承载并在状态行展示（见 docs/LOCAL_AI.md）。
sealed class LocalModelState {
  const LocalModelState();

  /// 模型文件齐全且在本地可用（发热时不是 ready）。
  bool get isReady => this is LocalModelReady;

  /// 是否正在下载（含 0 进度）。
  bool get isDownloading => this is LocalModelDownloading;

  /// 设备 / 平台是否能跑本地模型（不支持时不可下载）。
  bool get isDeviceSupported => this is! LocalModelDeviceUnsupported;

  /// 给日志 / 测试用的稳定短名。
  String get name => switch (this) {
    LocalModelNotDownloaded() => 'notDownloaded',
    LocalModelDownloading() => 'downloading',
    LocalModelReady() => 'ready',
    LocalModelDeviceUnsupported() => 'deviceUnsupported',
    LocalModelThermalThrottled() => 'thermal',
    LocalModelError() => 'error',
  };
}

/// 未下载：设备支持，但本地没有模型文件。
final class LocalModelNotDownloaded extends LocalModelState {
  const LocalModelNotDownloaded();

  @override
  bool operator ==(Object other) => other is LocalModelNotDownloaded;

  @override
  int get hashCode => (LocalModelNotDownloaded).hashCode;

  @override
  String toString() => 'LocalModelNotDownloaded()';
}

/// 下载中：进度 0.0 ~ 1.0（越界在状态机处夹住，这里断言兜底）。
final class LocalModelDownloading extends LocalModelState {
  const LocalModelDownloading(this.progress)
    : assert(progress >= 0 && progress <= 1, 'progress 必须在 0..1');

  final double progress;

  @override
  bool operator ==(Object other) =>
      other is LocalModelDownloading && other.progress == progress;

  @override
  int get hashCode => Object.hash(LocalModelDownloading, progress);

  @override
  String toString() => 'LocalModelDownloading(${progress.toStringAsFixed(2)})';
}

/// 就绪：模型已下载校验完成，可以推理。
final class LocalModelReady extends LocalModelState {
  const LocalModelReady();

  @override
  bool operator ==(Object other) => other is LocalModelReady;

  @override
  int get hashCode => (LocalModelReady).hashCode;

  @override
  String toString() => 'LocalModelReady()';
}

/// 设备不支持：硬件 / 系统 / 原生桥缺失。[reason] 是机器可读原因码
/// （如 `noBridge`、`lowMemory`、`osVersion`），UI 用本地化文案再包装。
final class LocalModelDeviceUnsupported extends LocalModelState {
  const LocalModelDeviceUnsupported(this.reason);

  final String reason;

  @override
  bool operator ==(Object other) =>
      other is LocalModelDeviceUnsupported && other.reason == reason;

  @override
  int get hashCode => Object.hash(LocalModelDeviceUnsupported, reason);

  @override
  String toString() => 'LocalModelDeviceUnsupported($reason)';
}

/// 发热：设备热状态 serious / critical，暂不推理（Trace 在生成前检查并跳过）。
final class LocalModelThermalThrottled extends LocalModelState {
  const LocalModelThermalThrottled();

  @override
  bool operator ==(Object other) => other is LocalModelThermalThrottled;

  @override
  int get hashCode => (LocalModelThermalThrottled).hashCode;

  @override
  String toString() => 'LocalModelThermalThrottled()';
}

/// 出错（可选态）：下载失败 / 校验失败 / 推理失败。
final class LocalModelError extends LocalModelState {
  const LocalModelError(this.message);

  final String message;

  @override
  bool operator ==(Object other) =>
      other is LocalModelError && other.message == message;

  @override
  int get hashCode => Object.hash(LocalModelError, message);

  @override
  String toString() => 'LocalModelError($message)';
}
