import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:kit/kit.dart' show StorageBackend;
import 'package:kit_agent/kit_agent.dart';

/// 把 `AIConsentGate` 的同步读写回调接到异步单文件存储上。
///
/// 门本身（kit-agent）只给同步的 `read` / `write`，且不碰平台 API；
/// 这里启动时读一次缓存进内存，之后同步读，写入排队落盘（失败静默 ——
/// 同意记录丢一次最多下次再问一遍，不能把对话弄崩）。
class PersistedConsentStore {
  PersistedConsentStore(this._backend);

  final StorageBackend _backend;
  final Map<String, bool> _values = {};
  Future<void>? _loaded;
  Future<void> _pending = Future<void>.value();

  /// 读盘。重复调用只读一次；文件坏了当「没同意过」。
  Future<void> load() => _loaded ??= _load();

  Future<void> _load() async {
    try {
      final raw = await _backend.read();
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      for (final entry in decoded.entries) {
        if (entry.value is bool) {
          // 读盘前内存里已经有写入时以内存为准（避免慢读盘把刚改的开关盖回去）。
          _values.putIfAbsent('${entry.key}', () => entry.value as bool);
        }
      }
    } catch (_) {
      // 坏文件 = 没有同意记录：下次用 AI 前会重新征求。
    }
  }

  bool? read(String key) => _values[key];

  void write(String key, bool value) {
    _values[key] = value;
    final payload = jsonEncode(_values);
    _pending = _pending.then((_) async {
      try {
        await _backend.write(payload);
      } catch (_) {
        // 落盘失败不拦业务。
      }
    });
  }

  /// 等已排队的写入完成（测试用）。
  Future<void> flush() => _pending;
}

/// demo 对 `AIConsentGate` 的接线：加载落盘记录 + 转发同意/拒绝。
///
/// UI 侧监听 [gate.presentationStream] 弹同意框，用户响应后调 [resolve]；
/// 首次使用 AI 前调 [ensureConsent]，已同意则直接放行、不弹框。
///
/// 同一个落盘文件还存着用户的 AI 总开关（`aiDisabled`），供
/// `DemoAiAvailability` 作为「用户是否关闭」信号读取。
class AiConsentController extends ChangeNotifier {
  AiConsentController(StorageBackend backend)
      : _store = PersistedConsentStore(backend) {
    gate = AIConsentGate(read: _store.read, write: _store.write);
    // 启动就读盘：设置页 / 可用性状态不用等第一次发消息才看到落盘的开关。
    unawaited(_loadAndNotify());
  }

  final PersistedConsentStore _store;
  late final AIConsentGate gate;
  bool _disposed = false;

  static const String _disabledKey = 'aiDisabled';

  /// 用户是否在设置里关闭了 AI 功能。
  bool get userDisabled => _store.read(_disabledKey) == true;

  /// 设置页切换 AI 总开关（true = 关闭）。
  void setUserDisabled(bool disabled) {
    _store.write(_disabledKey, disabled);
    _notify();
  }

  /// 读盘后征求同意：已同意直接 true；未同意时由 UI 弹窗，返回用户选择。
  Future<bool> ensureConsent() async {
    await _store.load();
    final result = await gate.ensureConsent();
    _notify();
    return result;
  }

  /// 用户响应同意弹窗（落盘 + 通知可用性状态刷新）。
  void resolve(bool agreed) {
    gate.resolve(agreed);
    _notify();
  }

  /// 撤销同意（设置页关闭 AI 功能时调用）。
  void revoke() {
    gate.revoke();
    _notify();
  }

  bool get hasConsented => gate.hasConsented;

  Future<void> load() async {
    await _store.load();
    _notify();
  }

  Future<void> flush() => _store.flush();

  Future<void> _loadAndNotify() async {
    await _store.load();
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    gate.dispose();
    super.dispose();
  }
}
