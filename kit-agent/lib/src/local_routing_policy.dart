/// 本地 → 云端回退路由策略。
///
/// - [localOnly]：只走本地；本地不可用 / 失败 → [AgentEventError]，绝不静默走云端。
/// - [localPreferred]：本地就绪走本地，否则走云端；本地在**尚未输出任何文本前**
///   失败回退云端，已输出部分文本后失败则报错不拼接（避免串台）。
/// - [cloudOnly]：完全走云端，行为与现有 runtime 一致（默认保守值）。
enum LocalRoutingPolicy {
  localOnly,
  localPreferred,
  cloudOnly;

  /// 配置 / 日志用的稳定短名。
  String get id => switch (this) {
    localOnly => 'local-only',
    localPreferred => 'local-preferred',
    cloudOnly => 'cloud-only',
  };

  static LocalRoutingPolicy fromId(String? id) {
    final value = id?.trim().toLowerCase() ?? '';
    for (final policy in values) {
      if (policy.id == value || policy.name.toLowerCase() == value) {
        return policy;
      }
    }
    return cloudOnly;
  }
}
