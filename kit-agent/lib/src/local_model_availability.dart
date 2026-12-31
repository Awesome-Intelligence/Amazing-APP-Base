import 'ai_controllers.dart';
import 'local_model_state.dart';

/// 把本地模型五态映射到现有 AI 可用性控制器的两个信号。
///
/// 映射口径（不改 `AiAvailabilityReason` 枚举，避免破坏下游穷尽 switch）：
/// - 未下载 / 下载中 / error → `modelReady = false`（原因 `modelNotReady`）
/// - 设备不支持 → `deviceSupported = false`（原因 `deviceUnsupported`）
/// - 发热 → `deviceSupported = true, modelReady = false`；枚举没有发热值，
///   由 `LocalModelState` 子状态在状态行展示（`modelNotReady` 挡住入口）
/// - 就绪 → `deviceSupported = true, modelReady = true`
///
/// 下游在拿到 provider 后调用一次，并在 `stateChanges` 上订阅后重调即可；
/// consent / 地区 / 远程开关仍由 `AiAvailabilityController` 原样把关。
void applyLocalModelStateToAvailability(
  AiAvailabilityController controller,
  LocalModelState state,
) {
  switch (state) {
    case LocalModelDeviceUnsupported():
      controller.update(deviceSupported: false, modelReady: false);
    case LocalModelReady():
      controller.update(deviceSupported: true, modelReady: true);
    case LocalModelNotDownloaded():
    case LocalModelDownloading():
    case LocalModelThermalThrottled():
    case LocalModelError():
      controller.update(deviceSupported: true, modelReady: false);
  }
}
