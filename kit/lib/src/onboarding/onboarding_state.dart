import 'dart:convert';

import '../storage/storage_backend.dart';

/// 首次启动引导的完成状态。
///
/// 按**版本**记：大版本更新后想再介绍一次新功能，换个版本号传入即可，
/// 不用清数据。空版本（demo / 没有版本号时）退化为「看过一次就永久完成」。
class OnboardingState {
  const OnboardingState({this.completedVersion});

  /// 上次完成（或跳过）引导时对应的版本；null = 从没看过。
  final String? completedVersion;

  /// 当前版本是否已经看过引导。
  bool isCompleted(String version) => version.isEmpty
      ? completedVersion != null
      : completedVersion == version;

  Map<String, dynamic> toJson() => {'completedVersion': completedVersion};

  factory OnboardingState.fromJson(Map<String, dynamic> json) =>
      OnboardingState(completedVersion: json['completedVersion'] as String?);
}

/// 引导完成状态的持久化抽象。
///
/// 抽成接口是为了测试与各端落盘策略不同（Web 只能内存，移动端用文件）。
/// 跟 `UpdateStateStore` 一个套路：引擎只管读写这一份状态。
abstract class OnboardingStore {
  Future<OnboardingState> load();
  Future<void> save(OnboardingState state);
}

/// 便捷动作放在扩展里而不是接口默认实现：Dart 的 `implements` 不继承方法体，
/// 写进接口的话每个实现类都得抄一遍。扩展只依赖 [save]，各端自动就有了。
extension OnboardingStoreActions on OnboardingStore {
  /// 标记当前版本已看完（含「跳过」）。
  Future<void> complete(String version) =>
      save(OnboardingState(completedVersion: version));

  /// 清空完成状态 —— 设置页「重新查看引导」时用。
  Future<void> reset() => save(const OnboardingState());
}

/// 内存实现：测试 / 预览 / Web 不想落盘时用。
class MemoryOnboardingStore implements OnboardingStore {
  MemoryOnboardingStore([OnboardingState? initial])
      : _state = initial ?? const OnboardingState();

  OnboardingState _state;

  @override
  Future<OnboardingState> load() async => _state;

  @override
  Future<void> save(OnboardingState state) async => _state = state;
}

/// 单文件落盘实现：把一个 [OnboardingState] 写进 [StorageBackend]。
///
/// 注意：backend 的文件要和设置、检查更新等**分开**（各给各的 backend 实例），
/// 否则几个 JSON 会互相覆盖。移动端/桌面给 `FileStorageBackend`，
/// Web 给 localStorage 实现，都是同一个接口。
class StorageBackedOnboardingStore implements OnboardingStore {
  const StorageBackedOnboardingStore(this.backend);

  final StorageBackend backend;

  @override
  Future<OnboardingState> load() async {
    final raw = await backend.read();
    if (raw == null) return const OnboardingState();
    try {
      return OnboardingState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // 文件坏了就当没看过 —— 引导最多多弹一次，不能让启动崩掉。
      return const OnboardingState();
    }
  }

  @override
  Future<void> save(OnboardingState state) async {
    await backend.write(jsonEncode(state.toJson()));
  }
}
