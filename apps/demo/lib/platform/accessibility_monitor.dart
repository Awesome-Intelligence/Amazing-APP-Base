import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 系统无障碍开关来源。Reduce Transparency 目前没有直接的 `MediaQuery` 字段
/// （`AccessibilityFeatures` 只覆盖 highContrast / boldText / reduceMotion 等），
/// 需要宿主经平台通道向系统查询 `UIAccessibility.isReduceTransparencyEnabled`。
abstract class AccessibilitySource {
  Future<bool> isReduceTransparencyEnabled();
}

/// iOS 原生实现：`demo/accessibility` 通道（见 `AppDelegate.swift`）。
///
/// 非 iOS / 通道未注册时抛 [MissingPluginException]，由 [AccessibilityMonitor]
/// 兜底为 false —— 不影响启动，也不影响其它平台。
class PlatformAccessibilitySource implements AccessibilitySource {
  const PlatformAccessibilitySource();

  static const MethodChannel channel = MethodChannel('demo/accessibility');

  @override
  Future<bool> isReduceTransparencyEnabled() async =>
      await channel.invokeMethod<bool>('isReduceTransparencyEnabled') ?? false;
}

/// 无障碍显示偏好状态机：启动查一次；从系统设置返回（前台恢复）时再查一次。
///
/// iOS 的「降低透明度 / 粗体文本 / 增强对比度」都在系统设置里切换，
/// 用户切回来时 app 会走 [AppLifecycleState.resumed]，因此刷新即可，
/// 不需要额外的原生通知监听。
class AccessibilityMonitor extends ChangeNotifier {
  AccessibilityMonitor({AccessibilitySource? source})
    : _source = source ?? const PlatformAccessibilitySource();

  final AccessibilitySource _source;
  bool _reduceTransparency = false;
  bool _started = false;
  bool _disposed = false;

  /// 系统「降低透明度」是否开启。
  bool get reduceTransparency => _reduceTransparency;

  Future<void> start() async {
    if (_started || _disposed) return;
    _started = true;
    await refresh();
  }

  Future<void> refresh() async {
    if (_disposed) return;
    try {
      final value = await _source.isReduceTransparencyEnabled();
      if (_disposed || value == _reduceTransparency) return;
      _reduceTransparency = value;
      notifyListeners();
    } catch (_) {
      // 平台实现缺失（测试 / 非 iOS / 通道不可用）按关闭处理，保持玻璃正常。
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
