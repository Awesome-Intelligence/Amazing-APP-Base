/// 跨端数据格式契约的共享常量与纯函数（Flutter / 小程序 / 其它客户端共用口径）。
///
/// 契约全文见 `docs/DATA-FORMAT-CONTRACT.md`。这里只放两端都需要的硬约定：
/// - 文本读写统一 UTF-8；读时容忍 BOM 与 CRLF / CR，写时统一无 BOM + LF；
/// - 私有字段统一用 `_` 前缀：业务逻辑忽略它，但存盘 / 备份 / 改已知字段时必须保留；
/// - 未知字段保留透传：这一端不认识的键原样留着，不许在读写往返里丢掉。

/// 私有字段统一前缀（单下划线）。任何一端新增仅自己使用的字段都必须带这个前缀。
const String privateFieldPrefix = '_';

/// 是否私有字段（以 `_` 开头）。另一端的业务逻辑应当忽略私有字段的内容。
bool isPrivateField(String key) => key.startsWith(privateFieldPrefix);

/// 规范化读入文本：去 BOM、CRLF / CR 统一成 LF。
///
/// 只用于解析前的规范化；实体里的字符串字段走各自的转义规则，不做行尾替换。
String normalizeDataText(String raw) {
  var text = raw;
  if (text.startsWith('﻿')) {
    text = text.substring(1);
  }
  return text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
}

/// 合并写回：以 [existing] 为底，保留所有不在 [managedKeys] 里的未知 / 私有字段，
/// 再用 [managedValues] 覆盖本端管理的字段。
///
/// 这是「未知字段保留透传 + 私有字段另一端忽略不丢」在业务写回点的统一实现：
/// 业务层只声明自己管的键，其余的一律原样带过。
Map<String, dynamic> mergePreservingUnknownFields({
  required Map<String, dynamic> existing,
  required Set<String> managedKeys,
  required Map<String, dynamic> managedValues,
}) {
  final merged = <String, dynamic>{};
  existing.forEach((key, value) {
    if (!managedKeys.contains(key)) merged[key] = value;
  });
  merged.addAll(managedValues);
  return merged;
}
