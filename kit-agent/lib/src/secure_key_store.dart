/// 安全存储契约：API Key 只进平台安全区，不写普通文件、不写日志。
///
/// 底座只定接口（纯 Dart，无平台依赖）；平台实现由 app 注入：
/// - iOS：Keychain（例如 `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`）；
/// - Android：AndroidKeyStore AES/GCM 加密 + 私有 SharedPreferences 密文；
/// - 测试 / demo：内存实现 [MemorySecureKeyStore]，不落盘。
///
/// 与 `kit` 的 `StorageBackend` 分家的原因：Key 不能和普通设置混在一个文件里，
/// 也不该被备份导出带上（downstream 备份服务只收 `StorageBackend`）。
abstract interface class SecureKeyStore {
  /// 读一个 key 槽位；不存在返回 null。
  Future<String?> read(String key);

  /// 写入 / 覆盖一个 key 槽位。
  Future<void> write(String key, String value);

  /// 删除一个 key 槽位（幂等）。
  Future<void> delete(String key);
}

/// 内存实现：测试与 demo 用。进程退出即丢，不写磁盘。
class MemorySecureKeyStore implements SecureKeyStore {
  final Map<String, String> _values = {};

  /// 仅测试用：查看落进 store 的槽位数（不暴露值）。
  int get length => _values.length;

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }
}

/// 把 API Key 处理成可展示的掩码：只留品牌前缀与末 4 位，其余圆点。
///
/// 规则（四语言通用，不含文案）：
/// - 空 / 纯空白 → 空串（UI 显示「未配置」）；
/// - 长度 ≤ 4 → 全掩码（`••••`），避免短 key 被看光；
/// - 长度 ≤ 8 → `••••` + 末 2 位；
/// - 更长 → 前 3 位（如 `sk-`）+ `••••••` + 末 4 位。
String maskApiKey(String? apiKey) {
  final value = apiKey?.trim() ?? '';
  if (value.isEmpty) return '';
  if (value.length <= 4) return '••••';
  if (value.length <= 8) {
    return '••••${value.substring(value.length - 2)}';
  }
  final prefix = value.length >= 12 ? value.substring(0, 3) : '';
  return '$prefix••••••${value.substring(value.length - 4)}';
}
