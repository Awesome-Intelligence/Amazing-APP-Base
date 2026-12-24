import 'action_result.dart';

/// 撤销回调：执行撤销，返回撤销后的结果文案。
///
/// 回调自己负责把数据写回去 —— 底座不知道业务怎么存，只管「到点了就跑一次」。
typedef UndoCallback = Future<String> Function();

/// 撤销登记表 —— 把「撤销退路」从 UI 挪到数据层。
///
/// 为什么进底座：
/// - **闭包活得比那一屏 UI 长**。用户可能切了页、过了几秒才点「撤销」，
///   挂在 widget 上的闭包会随页面销毁一起没了；
/// - **同一个写操作可能由多个入口触发**（UI 按钮 / agent 工具 / 通知），
///   谁触发都拿到同一个令牌，撤销只认令牌、不认来源；
/// - **撤销有时间窗**。过期后数据可能已被后续操作覆盖，这时候再撤回去
///   反而更糟 —— 所以宁可撤不成，也不能撤出一个更糟的状态。
class UndoRegistry {
  UndoRegistry({
    this.ttl = const Duration(minutes: 10),
    this.maxEntries = 50,
  });

  /// 撤销令牌的有效期。过期后 [undo] 返回 null（撤不成）。
  final Duration ttl;

  /// 同时最多保留几个可撤销操作；超了先丢最老的。
  final int maxEntries;

  final Map<String, _UndoEntry> _entries = {};
  int _seq = 0;

  /// 当前还能撤销的操作数。
  int get length {
    _purge();
    return _entries.length;
  }

  /// 登记一个可撤销的写操作，返回带令牌的结果。
  ///
  /// 调用方拿到的 [ActionResult.text] 直接给 UI 和模型，
  /// 令牌存进 [ActionResult.undoToken] 交给 UI 挂撤销按钮。
  ActionResult record(String text, UndoCallback undo) {
    _purge();
    final token = _nextToken();
    _entries[token] = _UndoEntry(undo, DateTime.now().add(ttl));
    while (_entries.length > maxEntries) {
      _entries.remove(_entries.keys.first);
    }
    return ActionResult(text, token);
  }

  /// 执行撤销。返回撤销后的文案；令牌不存在或已过期 → null（**不执行**）。
  Future<String?> undo(String token) async {
    final entry = _entries.remove(token);
    if (entry == null) return null;
    if (DateTime.now().isAfter(entry.expiresAt)) return null;
    return entry.undo();
  }

  /// 这个令牌现在还能不能撤。
  bool canUndo(String token) {
    _purge();
    final entry = _entries[token];
    return entry != null && !DateTime.now().isAfter(entry.expiresAt);
  }

  /// 丢掉全部退路（用户清空数据、退出登录等场景）。
  void clear() => _entries.clear();

  String _nextToken() {
    _seq++;
    return 'undo.${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}.$_seq';
  }

  void _purge() {
    final now = DateTime.now();
    _entries.removeWhere((_, e) => now.isAfter(e.expiresAt));
  }
}

class _UndoEntry {
  _UndoEntry(this.undo, this.expiresAt);

  final UndoCallback undo;
  final DateTime expiresAt;
}
