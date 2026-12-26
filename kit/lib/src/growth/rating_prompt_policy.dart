import 'dart:async';
import 'dart:convert';

import '../storage/storage_backend.dart';

/// 评分请求被本地策略拦截的原因。
///
/// 系统评分框（iOS StoreKit / Play In-App Review）**不会**告诉我们它到底弹没弹、
/// 用户评没评；本地唯一能自己保证的是「不要在不合适的时机和太密的频率去请求」。
/// 把「为什么现在不请求」显式返回，DevTools 和单测就不用对着一个 bool 瞎猜。
enum RatingPromptBlockReason {
  /// 还没初始化过「首次看到 app」的时间。
  notInitialized,

  /// 首次使用至今的时间跨度不够（[RatingPromptPolicy.minUsageDays]）。
  insufficientUsageDays,

  /// 跨自然日活跃天数不够（[RatingPromptPolicy.minActiveDays]）。
  insufficientActiveDays,

  /// 累计关键动作次数不够（[RatingPromptPolicy.minKeyActions]）。
  insufficientKeyActions,

  /// 当前版本已经发起过一次评分请求。
  alreadyPromptedVersion,

  /// 距离上次发起还在冷却期内（含时钟回拨的保守处理）。
  cooldown,

  /// 365 天滚动窗口内的请求预算已用完（防高频发版打满年度配额）。
  yearlyBudgetExceeded,
}

/// 一次评分请求资格判定的结果。
class RatingPromptDecision {
  final bool allowed;
  final RatingPromptBlockReason? blockReason;

  const RatingPromptDecision.allow()
      : allowed = true,
        blockReason = null;

  const RatingPromptDecision.blocked(RatingPromptBlockReason reason)
      : allowed = false,
        blockReason = reason;
}

/// 评分引导的本地状态（可序列化，落盘走 [StorageBackend]）。
///
/// 旧字段（1.0 批次 D1 起）保持不变，旧 JSON 可以直接读：
/// - [firstSeenAtMillis]：第一次使用的时间（算使用跨度的起点）
/// - [keyActionCount]：关键动作累计次数（demo 里是「完成待办」）
/// - [lastPromptedAtMillis]：上次**向系统发起**评分请求的时间（不代表系统一定显示了）
/// - [promptedVersion]：上次发起请求时的版本号（每版本最多一次）
///
/// 新增字段：
/// - [activeDayCount] / [lastActiveDayKey]：跨多少个不同的自然日真正活跃过，
///   防止「同一天狂点几次就凑够使用门槛」；
/// - [requestTimestampsMillis]：最近一年内的请求时间戳，用来算滚动年度预算。
class RatingPromptState {
  final int firstSeenAtMillis;
  final int keyActionCount;
  final int lastPromptedAtMillis;
  final String? promptedVersion;
  final int activeDayCount;
  final String? lastActiveDayKey;
  final List<int> requestTimestampsMillis;

  const RatingPromptState({
    this.firstSeenAtMillis = 0,
    this.keyActionCount = 0,
    this.lastPromptedAtMillis = 0,
    this.promptedVersion,
    this.activeDayCount = 0,
    this.lastActiveDayKey,
    this.requestTimestampsMillis = const [],
  });

  RatingPromptState copyWith({
    int? firstSeenAtMillis,
    int? keyActionCount,
    int? lastPromptedAtMillis,
    String? promptedVersion,
    int? activeDayCount,
    String? lastActiveDayKey,
    List<int>? requestTimestampsMillis,
  }) =>
      RatingPromptState(
        firstSeenAtMillis: firstSeenAtMillis ?? this.firstSeenAtMillis,
        keyActionCount: keyActionCount ?? this.keyActionCount,
        lastPromptedAtMillis: lastPromptedAtMillis ?? this.lastPromptedAtMillis,
        promptedVersion: promptedVersion ?? this.promptedVersion,
        activeDayCount: activeDayCount ?? this.activeDayCount,
        lastActiveDayKey: lastActiveDayKey ?? this.lastActiveDayKey,
        requestTimestampsMillis:
            requestTimestampsMillis ?? this.requestTimestampsMillis,
      );

  factory RatingPromptState.fromJson(Map<String, Object?> json) {
    int readInt(String key) {
      final v = json[key];
      return v is int && v >= 0 ? v : 0;
    }

    final version = json['promptedVersion'];
    final dayKey = json['lastActiveDayKey'];
    final rawTimestamps = json['requestTimestampsMillis'];
    return RatingPromptState(
      firstSeenAtMillis: readInt('firstSeenAtMillis'),
      keyActionCount: readInt('keyActionCount'),
      lastPromptedAtMillis: readInt('lastPromptedAtMillis'),
      promptedVersion:
          version is String && version.trim().isNotEmpty ? version.trim() : null,
      activeDayCount: readInt('activeDayCount'),
      lastActiveDayKey:
          dayKey is String && dayKey.isNotEmpty ? dayKey : null,
      requestTimestampsMillis: rawTimestamps is List
          ? <int>[
              for (final t in rawTimestamps)
                if (t is int && t > 0) t,
            ]
          : const [],
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'firstSeenAtMillis': firstSeenAtMillis,
        'keyActionCount': keyActionCount,
        if (lastPromptedAtMillis > 0) 'lastPromptedAtMillis': lastPromptedAtMillis,
        if (promptedVersion != null) 'promptedVersion': promptedVersion,
        if (activeDayCount > 0) 'activeDayCount': activeDayCount,
        if (lastActiveDayKey != null) 'lastActiveDayKey': lastActiveDayKey,
        if (requestTimestampsMillis.isNotEmpty)
          'requestTimestampsMillis': requestTimestampsMillis,
      };

  @override
  String toString() =>
      'RatingPromptState(firstSeen: $firstSeenAtMillis, actions: $keyActionCount, '
      'activeDays: $activeDayCount, lastPrompted: $lastPromptedAtMillis, '
      'version: $promptedVersion, yearlyRequests: ${requestTimestampsMillis.length})';
}

/// 评分引导的触发策略 —— **纯逻辑、可注入时钟**，不碰 Flutter / 平台通道。
///
/// 同时满足以下条件才允许向系统发起评分请求：
/// 1. 首次使用至今满 [minUsageDays] 天；
/// 2. 在至少 [minActiveDays] 个不同自然日里活跃过；
/// 3. 关键动作累计达到 [minKeyActions] 次；
/// 4. 当前版本还没发起过（每版本最多一次）；
/// 5. 距离上次发起已过 [cooldown]；
/// 6. 最近 [yearlyWindow]（默认 365 天）内发起次数少于 [maxRequestsPerYear]
///    （默认 3 次，对齐 App Store 的 365 天 3 次上限；设 0 表示不限制）。
///
/// 注意：这只是**本地发起资格**，不代表系统一定会显示评分卡 ——
/// 苹果和 Google 都在系统侧有独立配额，且 API 不会回调「是否展示」。
class RatingPromptPolicy {
  final int minUsageDays;
  final int minKeyActions;
  final Duration cooldown;
  final int minActiveDays;
  final int maxRequestsPerYear;
  final Duration yearlyWindow;

  const RatingPromptPolicy({
    this.minUsageDays = 3,
    this.minKeyActions = 5,
    this.cooldown = const Duration(days: 90),
    this.minActiveDays = 2,
    this.maxRequestsPerYear = 3,
    this.yearlyWindow = const Duration(days: 365),
  });

  RatingPromptDecision evaluate(
    RatingPromptState state, {
    required String version,
    required int nowMillis,
  }) {
    if (state.firstSeenAtMillis <= 0) {
      return const RatingPromptDecision.blocked(
        RatingPromptBlockReason.notInitialized,
      );
    }

    final usageMillis = nowMillis - state.firstSeenAtMillis;
    final minUsageMillis = minUsageDays * Duration.millisecondsPerDay;
    if (usageMillis < minUsageMillis) {
      return const RatingPromptDecision.blocked(
        RatingPromptBlockReason.insufficientUsageDays,
      );
    }

    if (state.activeDayCount < minActiveDays) {
      return const RatingPromptDecision.blocked(
        RatingPromptBlockReason.insufficientActiveDays,
      );
    }

    if (state.keyActionCount < minKeyActions) {
      return const RatingPromptDecision.blocked(
        RatingPromptBlockReason.insufficientKeyActions,
      );
    }

    if (state.promptedVersion == version) {
      return const RatingPromptDecision.blocked(
        RatingPromptBlockReason.alreadyPromptedVersion,
      );
    }

    if (state.lastPromptedAtMillis > 0) {
      final elapsed = nowMillis - state.lastPromptedAtMillis;
      // 时钟回拨（now < lastPrompted）保守地当作还在冷却，避免反复请求。
      if (elapsed < 0 || elapsed < cooldown.inMilliseconds) {
        return const RatingPromptDecision.blocked(
          RatingPromptBlockReason.cooldown,
        );
      }
    }

    if (maxRequestsPerYear > 0 &&
        _recentRequestCount(state, nowMillis) >= maxRequestsPerYear) {
      return const RatingPromptDecision.blocked(
        RatingPromptBlockReason.yearlyBudgetExceeded,
      );
    }

    return const RatingPromptDecision.allow();
  }

  bool shouldPrompt(
    RatingPromptState state, {
    required String version,
    required int nowMillis,
  }) =>
      evaluate(state, version: version, nowMillis: nowMillis).allowed;

  /// 统计窗口内已发起的请求数；兼容没有 [RatingPromptState.requestTimestampsMillis]
  /// 的旧存档（那时只有 [RatingPromptState.lastPromptedAtMillis]）。
  int _recentRequestCount(RatingPromptState state, int nowMillis) {
    final windowMs = yearlyWindow.inMilliseconds;
    bool inWindow(int t) {
      final delta = nowMillis - t;
      return delta >= 0 && delta < windowMs;
    }

    final recent = state.requestTimestampsMillis.where(inWindow).toList();
    final last = state.lastPromptedAtMillis;
    if (last > 0 && inWindow(last) && !recent.contains(last)) {
      recent.add(last);
    }
    return recent.length;
  }

  /// 把窗口外的旧时间戳清掉，避免列表随使用时间无限增长。
  List<int> pruneTimestamps(List<int> timestamps, int nowMillis) {
    final windowMs = yearlyWindow.inMilliseconds;
    return <int>[
      for (final t in timestamps)
        if (t > 0 && nowMillis - t >= 0 && nowMillis - t < windowMs) t,
    ];
  }
}

/// 把 [RatingPromptPolicy] 接到存储上的状态管理器。
///
/// 所有公开读写方法都走**同一个串行队列**：
/// 旧实现里两个并发的 `recordKeyAction()` 都会读到同一个旧 `_state` 再各自加 1，
/// 最后落盘只剩 1 次；并发 `shouldPrompt` + `markPrompted` 也会同时通过检查。
/// 串行队列保证计数不丢、占位原子。
///
/// 时钟可注入，单测不依赖 `DateTime.now()`。
class RatingPromptTracker {
  final StorageBackend backend;
  final RatingPromptPolicy policy;
  final int Function() nowMillis;

  RatingPromptState _state;
  bool _loaded = false;
  Future<void> _queueTail = Future<void>.value();

  RatingPromptTracker({
    required this.backend,
    this.policy = const RatingPromptPolicy(),
    int Function()? nowMillis,
    RatingPromptState? initialState,
  })  : nowMillis = nowMillis ?? _systemNow,
        _state = initialState ?? const RatingPromptState(),
        _loaded = initialState != null;

  static int _systemNow() => DateTime.now().millisecondsSinceEpoch;

  static String _dayKey(int millis) {
    final dt = DateTime.fromMillisecondsSinceEpoch(millis);
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d';
  }

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _queueTail = _queueTail.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  /// 读状态。首次读时记下「第一次看到 app」的时间和第一个活跃自然日。
  ///
  /// 文件不存在 / 坏了 / 读盘抛异常都当全新状态 —— 评分提示丢一次没关系，
  /// 不能因为它把 app 启动弄崩。
  Future<void> load() => _enqueue(_ensureLoaded);

  Future<void> _ensureLoaded() async {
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
    final now = nowMillis();
    var dirty = false;
    if (loaded.firstSeenAtMillis <= 0) {
      loaded = loaded.copyWith(firstSeenAtMillis: now);
      dirty = true;
    }
    // 旧存档没有 activeDayCount：至少已经有 firstSeen，说明当天在用，补 1 个活跃日。
    if (loaded.activeDayCount <= 0) {
      loaded = loaded.copyWith(
        activeDayCount: 1,
        lastActiveDayKey: loaded.lastActiveDayKey ?? _dayKey(now),
      );
      dirty = true;
    }
    if (dirty) await _save(loaded);
    _state = loaded;
    _loaded = true;
  }

  /// 记录一次关键动作（demo 里 = 完成一条待办）；跨到新自然日会累加活跃天数。
  Future<void> recordKeyAction() => _enqueue(() async {
        await _ensureLoaded();
        final now = nowMillis();
        final todayKey = _dayKey(now);
        final isNewDay = _state.lastActiveDayKey != todayKey;
        _state = _state.copyWith(
          keyActionCount: _state.keyActionCount + 1,
          activeDayCount: isNewDay
              ? _state.activeDayCount + 1
              : _state.activeDayCount,
          lastActiveDayKey: todayKey,
        );
        await _save(_state);
      });

  /// 只记录「今天活跃过」，不增加关键动作次数。
  ///
  /// 给「使用门槛既看活跃天数、又看特定动作」的 app 在非关键动作会话里调用；
  /// 同一天重复调用不会重复加天数。
  Future<void> recordActiveDay() => _enqueue(() async {
        await _ensureLoaded();
        final todayKey = _dayKey(nowMillis());
        if (_state.lastActiveDayKey == todayKey) return;
        _state = _state.copyWith(
          activeDayCount: _state.activeDayCount + 1,
          lastActiveDayKey: todayKey,
        );
        await _save(_state);
      });

  /// 当前版本的完整判定结果（含被拦截原因）。
  Future<RatingPromptDecision> evaluate(String version) =>
      _enqueue(() async {
        await _ensureLoaded();
        return policy.evaluate(
          _state,
          version: version,
          nowMillis: nowMillis(),
        );
      });

  /// 当前版本该不该向系统发起评分请求。
  Future<bool> shouldPrompt(String version) async =>
      (await evaluate(version)).allowed;

  /// 原子「检查 + 占位」：满足条件时立刻记下已发起并落盘，返回 true；否则 false。
  ///
  /// 自动引导应该在**真正准备调用平台 API 前那一刻**调它，而不是在弹任何 UI
  /// 之前调 —— 这样等待停顿期间用户切走页面 / 退后台，不会白白烧掉本版本配额。
  Future<bool> tryClaimPrompt(String version) => _enqueue(() async {
        await _ensureLoaded();
        final now = nowMillis();
        final decision = policy.evaluate(
          _state,
          version: version,
          nowMillis: now,
        );
        if (!decision.allowed) return false;
        await _recordPrompt(version, now);
        return true;
      });

  /// 手动标记「已向系统发起过这个版本的请求」。
  ///
  /// 绕过 `tryClaimPrompt` 自己判断了时机时用；新代码优先用 `tryClaimPrompt`。
  Future<void> markPrompted(String version) => _enqueue(() async {
        await _ensureLoaded();
        await _recordPrompt(version, nowMillis());
      });

  Future<void> _recordPrompt(String version, int now) async {
    final pruned = policy.pruneTimestamps(
      <int>[..._state.requestTimestampsMillis, now],
      now,
    );
    _state = _state.copyWith(
      lastPromptedAtMillis: now,
      promptedVersion: version,
      requestTimestampsMillis: pruned,
    );
    await _save(_state);
  }

  /// 清空状态（dev tools「清空数据」/ 重置测试用）。
  Future<void> reset() => _enqueue(() async {
        final now = nowMillis();
        _state = RatingPromptState(
          firstSeenAtMillis: now,
          activeDayCount: 1,
          lastActiveDayKey: _dayKey(now),
        );
        _loaded = true;
        await _save(_state);
      });

  Future<RatingPromptState> current() => _enqueue(() async {
        await _ensureLoaded();
        return _state;
      });

  Future<void> _save(RatingPromptState state) async {
    try {
      await backend.write(jsonEncode(state.toJson()));
    } catch (_) {
      // 落盘失败不拦用户：内存里仍已占位，本次会话也不会反复请求。
    }
  }
}
