/// 深链的唯一生成 / 解析出处。
///
/// 移植自 iOS 版 `TraceDeepLink.swift` 的设计：小组件、系统搜索、快捷指令、
/// 推送通知都通过同一份解析器进入 App，避免各入口各写一套字符串拼接。
///
/// 格式：`trace://<host>[/<segment>...]`
/// - `trace://todo` → host=todo, segments=[]
/// - `trace://goal/6f1c...` → host=goal, segments=[6f1c...]
/// - `trace://tag/重要%20目标` → host=tag, segments=[重要 目标]
///
/// 生成与解析都走 [Uri]，中文 / 空格由标准百分号编码负责；
/// 解析时拒绝空 host、路径穿越段（`..` / `.`）与 scheme 不匹配的 URL。
class AppDeepLink {
  const AppDeepLink(this.host, [this.segments = const [], this.scheme = 'trace']);

  /// 协议名（默认 `trace`）。
  final String scheme;

  /// 第一段：通常是页签或实体类型。
  final String host;

  /// 后续路径段（已解码）。
  final List<String> segments;

  /// 给 go_router 用的路径：`/todo` / `/goal/6f1c...`。
  String get path =>
      segments.isEmpty ? '/$host' : '/$host/${segments.join('/')}';

  /// 序列化成深链 URL。
  String toUri() {
    final encoded = segments.map(Uri.encodeComponent).join('/');
    return Uri(
      scheme: scheme,
      host: host.toLowerCase(),
      path: encoded.isEmpty ? '' : '/$encoded',
    ).toString();
  }

  /// 解析一条深链；不合法返回 null。
  static AppDeepLink? parse(String raw, {String scheme = 'trace'}) {
    final trimmed = raw.trim();
    // Uri.parse 会把 `..` 折叠掉，所以在解析前先按原始路径拒绝穿越段。
    final rawPath = trimmed.split('?').first.split('#').first;
    if (RegExp(r'/(?:\.\.?)(?:/|$)').hasMatch(rawPath)) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;
    if (uri.scheme.toLowerCase() != scheme.toLowerCase()) return null;
    final host = uri.host.toLowerCase();
    if (host.isEmpty || !RegExp(r'^[a-z0-9][a-z0-9_-]*$').hasMatch(host)) {
      return null;
    }
    final segments = uri.pathSegments;
    if (segments.any((s) => s.isEmpty || s == '.' || s == '..')) return null;
    return AppDeepLink(host, segments, scheme);
  }

  /// 从应用内路径（如 go_router 的 `/todo`）生成同协议深链。
  static AppDeepLink? fromPath(
    String path, {
    String scheme = 'trace',
  }) {
    final parts = path.split('/').where((s) => s.isNotEmpty).toList();
    if (parts.isEmpty) return null;
    return AppDeepLink(parts.first.toLowerCase(), parts.skip(1).toList(), scheme);
  }

  @override
  bool operator ==(Object other) =>
      other is AppDeepLink &&
      other.scheme == scheme &&
      other.host == host &&
      _segmentsEqual(other.segments, segments);

  @override
  int get hashCode => Object.hash(scheme, host, Object.hashAll(segments));

  @override
  String toString() => toUri();

  static bool _segmentsEqual(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
