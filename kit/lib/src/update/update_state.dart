/// 检查更新的本地状态 —— 够“自动发现”和提示条冷却用了。
/// - [lastCheckedAtMillis]：上次**尝试**检查的时间（失败也记）。节流靠它，
///   否则离线的用户每次冷启动都要等一次超时
/// - [skippedVersion]：用户点过“跳过此版本”的版本号；出现更新的版本时自动失效
/// - [bannerDismissedVersion] / [bannerDismissedAtMillis]：应用内更新提示条
///   被点 × 关闭的版本与时间（冷却期由 `UpdateBannerPolicy` 判定）
class UpdateState {
  final int lastCheckedAtMillis;
  final String? skippedVersion;
  final String? bannerDismissedVersion;
  final int bannerDismissedAtMillis;

  const UpdateState({
    this.lastCheckedAtMillis = 0,
    this.skippedVersion,
    this.bannerDismissedVersion,
    this.bannerDismissedAtMillis = 0,
  });

  UpdateState copyWith({
    int? lastCheckedAtMillis,
    String? skippedVersion,
    String? bannerDismissedVersion,
    int? bannerDismissedAtMillis,
  }) =>
      UpdateState(
        lastCheckedAtMillis: lastCheckedAtMillis ?? this.lastCheckedAtMillis,
        // 显式传 null 表示清掉，用 hasSkipped 区分“没传”和“传了 null”
        skippedVersion:
            skippedVersion == null ? this.skippedVersion : skippedVersion,
        bannerDismissedVersion: bannerDismissedVersion == null
            ? this.bannerDismissedVersion
            : bannerDismissedVersion,
        bannerDismissedAtMillis:
            bannerDismissedAtMillis ?? this.bannerDismissedAtMillis,
      );

  /// 清掉“跳过此版本”的记录（出现更新的版本时用）。
  UpdateState clearSkipped() => UpdateState(
        lastCheckedAtMillis: lastCheckedAtMillis,
        skippedVersion: null,
        bannerDismissedVersion: bannerDismissedVersion,
        bannerDismissedAtMillis: bannerDismissedAtMillis,
      );

  factory UpdateState.fromJson(Map<String, Object?> json) {
    final millis = json['lastCheckedAtMillis'];
    final skipped = json['skippedVersion'];
    final bannerVersion = json['bannerDismissedVersion'];
    final bannerAt = json['bannerDismissedAtMillis'];
    return UpdateState(
      lastCheckedAtMillis: millis is int ? millis : 0,
      skippedVersion: skipped is String && skipped.isNotEmpty ? skipped : null,
      bannerDismissedVersion:
          bannerVersion is String && bannerVersion.isNotEmpty
              ? bannerVersion
              : null,
      bannerDismissedAtMillis: bannerAt is int ? bannerAt : 0,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'lastCheckedAtMillis': lastCheckedAtMillis,
        if (skippedVersion != null) 'skippedVersion': skippedVersion,
        if (bannerDismissedVersion != null)
          'bannerDismissedVersion': bannerDismissedVersion,
        if (bannerDismissedAtMillis > 0)
          'bannerDismissedAtMillis': bannerDismissedAtMillis,
      };

  @override
  String toString() =>
      'UpdateState(last: $lastCheckedAtMillis, skipped: $skippedVersion, '
      'bannerDismissed: $bannerDismissedVersion@$bannerDismissedAtMillis)';
}
