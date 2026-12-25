import 'dart:async';

import 'kit_log.dart';

/// 一条日志记录。
class LogEntry {
  final DateTime time;
  final KitLogLevel level;
  final String tag;
  final String message;

  const LogEntry({
    required this.time,
    required this.level,
    required this.tag,
    required this.message,
  });

  String format() {
    final t = time;
    String two(int n) => n.toString().padLeft(2, '0');
    final ts =
        '${two(t.hour)}:${two(t.minute)}:${two(t.second)}.'
        '${t.millisecond.toString().padLeft(3, '0')}';
    return '$ts [${level.name.toUpperCase()}] $tag: $message';
  }

  @override
  String toString() => format();
}

/// 日志尾部缓冲 —— 挂在现有 [KitLog.sink] 上，保留最近 [maxEntries] 条。
///
/// 复用 `KitLog` 的统一出口，不新造日志通道：dev tools 页看的就是这份尾巴，
/// 并且 [install] 会保留原有的 sink 继续转发（release / 其他接线不受影响）。
class KitLogBuffer {
  KitLogBuffer({
    this.maxEntries = 200,
    DateTime Function()? now,
    this.forwardToPreviousSink = true,
  }) : _now = now ?? DateTime.now;

  final int maxEntries;
  final bool forwardToPreviousSink;
  final DateTime Function() _now;

  final List<LogEntry> _entries = [];
  final StreamController<void> _changes = StreamController<void>.broadcast();
  void Function(KitLogLevel level, String tag, String message)? _previousSink;
  bool _installed = false;

  /// 最近日志（旧 → 新）。
  List<LogEntry> get entries => List.unmodifiable(_entries);

  /// 有新日志 / 清空时发事件（Dev tools 页用它刷新）。
  Stream<void> get changes => _changes.stream;

  bool get installed => _installed;

  void install() {
    if (_installed) return;
    _previousSink = KitLog.sink;
    KitLog.sink = _onLog;
    _installed = true;
  }

  void uninstall() {
    if (!_installed) return;
    if (KitLog.sink == _onLog) KitLog.sink = _previousSink;
    _previousSink = null;
    _installed = false;
  }

  void clear() {
    if (_entries.isEmpty) return;
    _entries.clear();
    _notify();
  }

  void _onLog(KitLogLevel level, String tag, String message) {
    _entries.add(
      LogEntry(time: _now(), level: level, tag: tag, message: message),
    );
    if (maxEntries > 0 && _entries.length > maxEntries) {
      _entries.removeRange(0, _entries.length - maxEntries);
    } else if (maxEntries <= 0) {
      _entries.clear();
    }
    _notify();
    if (forwardToPreviousSink) {
      _previousSink?.call(level, tag, message);
    }
  }

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }

  Future<void> dispose() async {
    uninstall();
    await _changes.close();
  }
}
