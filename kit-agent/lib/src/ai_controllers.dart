import 'dart:async';
import 'dart:convert';

import 'ai_availability.dart';
import 'ai_consent_gate.dart';

/// 一组零 Flutter 依赖的监听回调（与 Flutter `ChangeNotifier.addListener` 同形）。
///
/// kit-agent 是纯 Dart 包，不能 import `foundation.dart`；但 UI 侧（`initState`
/// 里 addListener / dispose 里 removeListener）想按 ChangeNotifier 的习惯用。
class _Listeners {
  final List<void Function()> _listeners = [];

  void add(void Function() listener) {
    if (!_listeners.contains(listener)) _listeners.add(listener);
  }

  void remove(void Function() listener) => _listeners.remove(listener);

  void notify() {
    for (final listener in List<void Function()>.of(_listeners)) {
      listener();
    }
  }

  void clear() => _listeners.clear();
}

/// 把 [AIConsentGate] 的同步读写回调接到异步单文件存储上。
///
/// 门本身只给同步的 `read` / `write`，且不碰平台 API；这里启动时读一次缓存进内存，
/// 之后同步读，写入排队落盘（失败静默 —— 同意记录丢一次最多下次再问一遍，
/// 不能把对话弄崩）。
///
/// 存储用两个回调注入（形状与 `kit` 的 `StorageBackend` 一致：
/// `Future<String?> Function() read` / `Future<void> Function(String?) write`），
/// 因为 kit-agent 不能反向依赖 kit。
class AiConsentStore {
  AiConsentStore({
    required Future<String?> Function() read,
    required Future<void> Function(String? content) write,
  })  : _read = read,
        _write = write;

  final Future<String?> Function() _read;
  final Future<void> Function(String? content) _write;
  final Map<String, bool> _values = {};
  Future<void>? _loaded;
  Future<void> _pending = Future<void>.value();

  /// 读盘。重复调用只读一次；文件坏了当「没同意过」。
  Future<void> load() => _loaded ??= _load();

  Future<void> _load() async {
    try {
      final raw = await _read();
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
        await _write(payload);
      } catch (_) {
        // 落盘失败不拦业务。
      }
    });
  }

  /// 等已排队的写入完成（测试用）。
  Future<void> flush() => _pending;
}

/// AI 同意门 + 同意落盘 + 用户总开关的底座接线。
///
/// 下游只做两件事：把存储后端的 `read` / `write` 回调注入进来；
/// UI 侧监听 [gate.presentationStream] 弹同意框，用户响应后调 [resolve]。
/// 首次使用 AI 前调 [ensureConsent]，已同意则直接放行、不弹框。
///
/// 同一个落盘文件还存着用户的 AI 总开关（默认键 `aiDisabled`），供
/// [AiAvailabilityController] 作为「用户是否关闭」信号读取。
class AiConsentController {
  AiConsentController({
    required Future<String?> Function() read,
    required Future<void> Function(String? content) write,
    String consentKey = 'aiConsentGiven',
    String disabledKey = 'aiDisabled',
    Duration timeout = const Duration(seconds: 30),
  })  : _store = AiConsentStore(read: read, write: write),
        _disabledKey = disabledKey {
    gate = AIConsentGate(
      read: _store.read,
      write: _store.write,
      consentKey: consentKey,
      timeout: timeout,
    );
    // 启动就读盘：设置页 / 可用性状态不用等第一次发消息才看到落盘的开关。
    unawaited(_loadAndNotify());
  }

  final AiConsentStore _store;
  final String _disabledKey;
  final _Listeners _listeners = _Listeners();
  late final AIConsentGate gate;
  bool _disposed = false;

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

  void addListener(void Function() listener) => _listeners.add(listener);

  void removeListener(void Function() listener) => _listeners.remove(listener);

  Future<void> _loadAndNotify() async {
    await _store.load();
    _notify();
  }

  void _notify() {
    if (!_disposed) _listeners.notify();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _listeners.clear();
    gate.dispose();
  }
}

/// AI 可用性的底座接线：把各输入信号汇总成唯一状态，并在变化时通知 UI。
///
/// 所有 AI 入口（聊天输入 / 发送等）只读 [current]，不各自判断信号；
/// 入口本身永远展示，不可用时由入口按 [AiAvailabilityReason] 提示原因。
///
/// 信号来源：
/// - [AiConsentController]：用户总开关（`userDisabled`）与同意状态（`consented`）；
/// - `configured`：由 app 按「注入了 agentRuntime 或配了 API Key」设置；
/// - 地区 / 远程关停 / 设备支持 / 模型就绪：没有对应产品能力时默认可用，
///   保留 [update] 让测试与后续真正接地区配置、远程开关、端侧模型时直接覆盖。
class AiAvailabilityController {
  factory AiAvailabilityController({
    required AiConsentController consent,
    bool regionAllowed = true,
    bool remotelyDisabled = false,
    bool deviceSupported = true,
    bool modelReady = true,
    bool configured = false,
  }) =>
      AiAvailabilityController._(
        consent,
        regionAllowed,
        remotelyDisabled,
        deviceSupported,
        modelReady,
        configured,
      );

  AiAvailabilityController._(
    this._consent,
    this._regionAllowed,
    this._remotelyDisabled,
    this._deviceSupported,
    this._modelReady,
    this._configured,
  ) {
    _consent.addListener(_onConsentChanged);
  }

  final AiConsentController _consent;
  final _Listeners _listeners = _Listeners();
  bool _regionAllowed;
  bool _remotelyDisabled;
  bool _deviceSupported;
  bool _modelReady;
  bool _configured;
  bool _disposed = false;

  AiAvailabilitySignals get signals => AiAvailabilitySignals(
        regionAllowed: _regionAllowed,
        remotelyDisabled: _remotelyDisabled,
        userDisabled: _consent.userDisabled,
        deviceSupported: _deviceSupported,
        modelReady: _modelReady,
        configured: _configured,
        consented: _consent.hasConsented,
      );

  /// 当前唯一可用性状态。
  AiAvailability get current => AiAvailability.evaluate(signals);

  /// 覆盖任意信号（输入未变的信号不触发通知）。
  void update({
    bool? regionAllowed,
    bool? remotelyDisabled,
    bool? deviceSupported,
    bool? modelReady,
    bool? configured,
  }) {
    var changed = false;
    if (regionAllowed != null && regionAllowed != _regionAllowed) {
      _regionAllowed = regionAllowed;
      changed = true;
    }
    if (remotelyDisabled != null && remotelyDisabled != _remotelyDisabled) {
      _remotelyDisabled = remotelyDisabled;
      changed = true;
    }
    if (deviceSupported != null && deviceSupported != _deviceSupported) {
      _deviceSupported = deviceSupported;
      changed = true;
    }
    if (modelReady != null && modelReady != _modelReady) {
      _modelReady = modelReady;
      changed = true;
    }
    if (configured != null && configured != _configured) {
      _configured = configured;
      changed = true;
    }
    if (changed) _notify();
  }

  void addListener(void Function() listener) => _listeners.add(listener);

  void removeListener(void Function() listener) => _listeners.remove(listener);

  void _onConsentChanged() => _notify();

  void _notify() {
    if (!_disposed) _listeners.notify();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _listeners.clear();
    _consent.removeListener(_onConsentChanged);
  }
}
