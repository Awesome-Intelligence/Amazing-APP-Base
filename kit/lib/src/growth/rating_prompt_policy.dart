import 'dart:convert';

import '../storage/storage_backend.dart';

/// 评分弹窗的本地状态（可序列化，落盘走 [StorageBackend]）。
///
/// 只记四件事：
/// - [firstSeenAtMillis]：第一次看到这个 app 的时间（算「使用天数」的起点）
/// - [keyActionCount]：关键动作累计次数（demo 里是「完成待办」）
/// - [lastPromptedAtMillis]：上次真的弹出评分框的时间（冷却期靠它）
/// - [promptedVersion]：上次弹评分框时的版本号（每版本最多一次）
class RatingPromptState {
  final int firstSeenAtMillis;
  final int keyActionCount;
  final int lastPromptedAtMillis;
  final String? promptedVersion;

  const RatingPromptState({
    this.firstSeenAtMillis = 0,
    this.keyActionCount = 0,
    this.lastPromptedAtMillis = 0,
    this.promptedVersion,
  });

  RatingPromptState copyWith({
    int? firstSeenAtMillis,
    int? keyActionCount,
    int? lastPromptedAtMillis,
    String? promptedVersion,
  }) =>
      RatingPromptState(
        firstSeenAtMillis: firstSeenAtMillis ?? this.firstSeenAtMillis,
        keyActionCount: keyActionCount ?? this.keyActionCount,
        lastPromptedAtMillis: lastPromptedAtMillis ?? this.lastPromptedAtMillis,
        promptedVersion: promptedVersion ?? this.promptedVersion,
      );

  factory RatingPromptState.fromJson(Map<String, Object?> json) {
    int readInt(String key) {
      final v = json[key];
      return v is int && v >= 0 ? v : 0;
    }

    final version = json['promptedVersion'];
    return RatingPromptState(
      firstSeenAtMillis: readInt('firstSeenAtMillis'),
      keyActionCount: readInt('keyActionCount'),
      lastPromptedAtMillis: readInt('lastPromptedAtMillis'),
      promptedVersion:
          version is String && version.trim().isNotEmpty ? version.trim() : null,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'firstSeenAtMillis': firstSeenAtMillis,
    'keyActionCount': keyActionCount,
    if (lastPromptedAtMillis > 0) 'lastPromptedAtMillis': lastPromptedAtMillis,
    if (promptedVersion != null) 'promptedVersion': promptedVersion,
  };

  @override
  String toString() =>
      'RatingPromptState(firstSeen: $firstSeenAtMillis, actions: $keyActionCount, '
      'lastPrompted: $lastPromptedAtMillis, version: $promptedVersion)';
}

/// 评分弹窗的触发策略 —— **纯逻辑、可注入时钟**，不碰 Flutter / 平台通道。
///
/// 四条同时满足才弹：
/// 1. 使用天数达到 [minUsageDays]（从第一次看到 app 算起）
/// 2. 关键动作次数达到 [minKeyActions]
/// 3. 距离上次弹出已过 [cooldown]
/// 4. 当前版本还没弹过（每版本最多一次）
///
/// 为什么用「天数 + 动作次数」而不是一启动就弹：刚装上的用户还没体验到价值，
/// 这时要评分只会得到一个低分或直接关掉。
class RatingPromptPolicy {
  final int minUsageDays;
  final int minKeyActions;
  final Duration cooldown;

  const RatingPromptPolicy({
    this.minUsageDays = 3,
    this.minKeyActions = 5,
    this.cooldown = const Duration(days: 90),
  });

  bool shouldPrompt(
    RatingPromptState state, {
    required String version,
    required int nowMillis,
  }) {
    if (state.firstSeenAtMillis <= 0) return false;

    final usageMillis = nowMillis - state.firstSeenAtMillis;
    final minUsageMillis = minUsageDays * Duration.millisecondsPerDay;
    if (usageMillis < minUsageMillis) return false;

    if (state.keyActionCount < minKeyActions) return false;

    // 每个版本只弹一次 —— 哪怕冷却期已经过了，用户已经在当前版本评过/拒绝过。
    if (state.promptedVersion == version) return false;

    if (state.lastPromptedAtMillis > 0) {
      final elapsed = nowMillis - state.lastPromptedAtMillis;
      // 时钟回拨（now < lastPrompted）也保守地当作还在冷却，避免反复弹。
      if (elapsed < 0 || elapsed < cooldown.inMilliseconds) return false;
    }

    return true;
  }
}

/// 把 [RatingPromptPolicy] 接到存储上：负责读写状态、记录关键动作、标记已弹。
///
/// 策略本身是纯函数（[RatingPromptPolicy]），这里只管状态生命周期。
/// 时钟可注入，单测不依赖 `DateTime.now()`。
class RatingPromptTracker {
  final StorageBackend backend;
  final RatingPromptPolicy policy;
  final int Function() nowMillis;

  RatingPromptState _state;
  bool _loaded = false;

  RatingPromptTracker({
    required this.backend,
    this.policy = const RatingPromptPolicy(),
    int Function()? nowMillis,
    RatingPromptState? initialState,
  }) : nowMillis = nowMillis ?? _systemNow,
       _state = initialState ?? const RatingPromptState(),
       _loaded = initialState != null;

  static int _systemNow() => DateTime.now().millisecondsSinceEpoch;

  /// 读状态。首次读时记下「第一次看到 app」的时间。
  ///
  /// 文件不存在 / 坏了 / 读盘抛异常都当全新状态 —— 评分提示丢一次没关系，
  /// 不能因为它把 app 启动弄崩。
  Future<void> load() async {
    if (_loaded) return;
    RatingPromptState loaded = const RatingPromptState();
    try {
      final raw = await backend.read();
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          loaded = RatingPromptState.fromJson(
            Map<String, Object?>.from(decoded),
          );
        }
      }
    } catch (_) {
      loaded = const RatingPromptState();
    }
    if (loaded.firstSeenAtMillis <= 0) {
      loaded = loaded.copyWith(firstSeenAtMillis: nowMillis());
      await _save(loaded);
    }
    _state = loaded;
    _loaded = true;
  }

  /// 记录一次关键动作（demo 里 = 完成一条待办）。
  Future<void> recordKeyAction() async {
    await load();
    _state = _state.copyWith(keyActionCount: _state.keyActionCount + 1);
    await _save(_state);
  }

  /// 当前版本该不该弹评分框。
  Future<bool> shouldPrompt(String version) async {
    await load();
    return policy.shouldPrompt(_state, version: version, nowMillis: nowMillis());
  }

  /// 记下「已经弹过这个版本」—— 无论用户点了去评分还是暂不，
  /// 同一个版本都不会再弹。
  Future<void> markPrompted(String version) async {
    await load();
    _state = _state.copyWith(
      lastPromptedAtMillis: nowMillis(),
      promptedVersion: version,
    );
    await _save(_state);
  }

  /// 清空状态（dev tools「清空数据」/ 重置测试用）。
  Future<void> reset() async {
    _state = RatingPromptState(firstSeenAtMillis: nowMillis());
    _loaded = true;
    await _save(_state);
  }

  Future<RatingPromptState> current() async {
    await load();
    return _state;
  }

  Future<void> _save(RatingPromptState state) async {
    try {
      await backend.write(jsonEncode(state.toJson()));
    } catch (_) {
      // 落盘失败不拦用户：这次不弹下次再说。
    }
  }
}
