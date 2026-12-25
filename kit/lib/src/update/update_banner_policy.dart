import 'update_state.dart';

/// 应用内更新提示条的关闭冷却策略 —— 纯逻辑、可注入时钟。
///
/// 场景：非强制更新不弹模态框，只在顶部显示一条可关闭的细条。用户点 ×
/// 关闭后进入冷却期（默认 1 天）：期间同一版本不再打扰，冷却结束或出现
/// 更新的版本时再提示。
class UpdateBannerPolicy {
  final Duration dismissCooldown;

  const UpdateBannerPolicy({this.dismissCooldown = const Duration(days: 1)});

  bool shouldShow(
    UpdateState state, {
    required String latestVersion,
    required int nowMillis,
  }) {
    if (state.bannerDismissedVersion != latestVersion) return true;
    final dismissedAt = state.bannerDismissedAtMillis;
    if (dismissedAt <= 0) return true;

    final elapsed = nowMillis - dismissedAt;
    // 时钟回拨时保守地继续冷却（和 UpdateChecker 的节流方向相反：
    // 节流放行是为了不永远卡住；提示条继续冷却只是为了少打扰一次）。
    if (elapsed < 0 || elapsed < dismissCooldown.inMilliseconds) return false;
    return true;
  }
}
