import 'dart:async';

/// AI 同意门 —— 首次使用 AI 前明示并征得同意，拒绝则 AI 功能保持关闭。
///
/// 移植自 iOS 版 `AIConsent.swift`，但只保留纯 Dart 状态机，不绑任何 UI：
/// - UI 层监听 [presentationStream]，看到 true 时弹同意框，用户响应后调 [resolve]；
/// - 并发触发共用同一个弹窗（[waiters] 一次只放行一批）；
/// - 超时兜底只放行、不写同意标记、也不关闭 AI 开关：调用方回退本地文案，
///   下次触发会重新问，避免弹窗没显示出来就把功能永久关掉；
/// - 同意 / 拒绝通过 [onGranted] / [onDenied] 通知宿主（例如触发本地模型下载）。
///
/// 存储由 [read] / [write] 注入：App 可接 `shared_preferences` 或文件实现，
/// 单测直接用内存 Map，不碰平台 API。
class AIConsentGate {
  AIConsentGate({
    this.timeout = const Duration(seconds: 30),
    bool? Function(String key)? read,
    void Function(String key, bool value)? write,
    void Function()? onGranted,
    void Function()? onDenied,
    String consentKey = 'aiConsentGiven',
  })  : _read = read ?? ((_) => null),
        _write = write ?? ((_, __) {}),
        _onGranted = onGranted,
        _onDenied = onDenied,
        _consentKey = consentKey;

  final Duration timeout;
  final bool? Function(String key) _read;
  final void Function(String key, bool value) _write;
  final void Function()? _onGranted;
  final void Function()? _onDenied;
  final String _consentKey;

  final List<Completer<bool>> _waiters = [];
  final StreamController<bool> _presentation =
      StreamController<bool>.broadcast();
  Timer? _timeoutTimer;
  int _requestID = 0;
  bool _isPresented = false;
  bool _disposed = false;

  /// 当前是否有同意弹窗待用户响应。
  bool get isPresented => _isPresented;

  /// 弹窗呈现状态流：true = 需要弹，false = 可以关。
  Stream<bool> get presentationStream => _presentation.stream;

  /// 是否已同意（静默功能只看这个，不弹窗）。
  bool get hasConsented => _read(_consentKey) == true;

  /// 用户主动触发 AI 前调用：已同意直接 true，否则弹窗征求同意。
  Future<bool> ensureConsent() {
    if (_disposed) return Future.value(false);
    if (hasConsented) return Future.value(true);
    final id = ++_requestID;
    _isPresented = true;
    _presentation.add(true);
    final completer = Completer<bool>();
    _waiters.add(completer);
    _timeoutTimer?.cancel();
    _timeoutTimer = Timer(timeout, () => _timeOut(id));
    return completer.future;
  }

  /// 用户响应同意弹窗：落盘并按结果唤醒全部等待者。
  void resolve(bool agreed) {
    if (_disposed) return;
    _timeoutTimer?.cancel();
    _timeoutTimer = null;
    _write(_consentKey, agreed);
    if (!agreed) _onDenied?.call();
    _finish(agreed);
    if (agreed) _onGranted?.call();
  }

  /// 撤销同意（设置页关闭 AI 功能时调用）。
  void revoke() {
    _write(_consentKey, false);
  }

  /// 释放资源：超时兜底放行等待者，避免调用方永远挂起。
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _timeoutTimer?.cancel();
    _finish(false);
    _presentation.close();
  }

  void _timeOut(int id) {
    if (id != _requestID || _waiters.isEmpty) return;
    // 只放行、不写标记 —— 用户其实还没回答过。
    _finish(false);
  }

  void _finish(bool result) {
    _isPresented = false;
    if (!_presentation.isClosed) _presentation.add(false);
    final pending = List<Completer<bool>>.from(_waiters);
    _waiters.clear();
    for (final c in pending) {
      if (!c.isCompleted) c.complete(result);
    }
  }
}
