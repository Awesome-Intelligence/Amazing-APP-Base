import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// 把 connectivty 的结果列表归成「是否离线」。
///
/// connectivity_plus 约定：无网时返回单元素 `[none]`，正常时不会包含 `none`。
/// 空列表（异常兜底）也按离线算。
class OfflineStatus {
  const OfflineStatus._();

  static bool fromResults(List<ConnectivityResult> results) =>
      results.isEmpty ||
      results.every((result) => result == ConnectivityResult.none);
}

/// 可注入的连通性来源 —— 单测不碰平台通道。
abstract class ConnectivitySource {
  Future<bool> checkOffline();
  Stream<bool> get offlineChanges;
}

/// connectivity_plus 的实现。
class PluginConnectivitySource implements ConnectivitySource {
  PluginConnectivitySource([Connectivity? connectivity])
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  @override
  Future<bool> checkOffline() async =>
      OfflineStatus.fromResults(await _connectivity.checkConnectivity());

  @override
  Stream<bool> get offlineChanges =>
      _connectivity.onConnectivityChanged.map(OfflineStatus.fromResults);
}

/// 断网提示条的状态机：启动时查一次 + 订阅连通性变化。
///
/// **本地优先**：这个类只提供「是否离线」给顶部提示条用，不阻塞任何本地
/// 功能，也不拦截页面操作；网络恢复后自动回到在线状态、提示条消失。
/// 平台通道不可用（测试 / 不支持的平台）时按在线处理，绝不影响启动。
class ConnectivityMonitor extends ChangeNotifier {
  ConnectivityMonitor({ConnectivitySource? source})
    : _source = source ?? PluginConnectivitySource();

  final ConnectivitySource _source;
  StreamSubscription<bool>? _subscription;
  bool _offline = false;
  bool _started = false;
  bool _disposed = false;

  bool get offline => _offline;

  Future<void> start() async {
    if (_started || _disposed) return;
    _started = true;
    try {
      _subscription = _source.offlineChanges.listen(
        _apply,
        onError: (Object _) {},
      );
    } catch (_) {
      // 平台实现缺失：当作在线，不显示提示条。
    }
    try {
      _apply(await _source.checkOffline());
    } catch (_) {
      // 拿不到状态时保持在线（本地功能照常可用）。
    }
  }

  void _apply(bool offline) {
    if (_disposed || _offline == offline) return;
    _offline = offline;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
