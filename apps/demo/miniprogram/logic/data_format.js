// 跨端数据格式契约（小程序端实现）—— 与 kit/lib/src/storage/data_format.dart 同口径。
//
// 完整契约见 docs/DATA-FORMAT-CONTRACT.md：
// - 文本读入容忍 BOM 与 CRLF / CR，规范化后统一 LF；
// - 私有字段统一 `_` 前缀：业务逻辑忽略，但写回时原样保留；
// - 未知字段保留透传。
const PRIVATE_FIELD_PREFIX = '_'

function isPrivateField(key) {
  return typeof key === 'string' && key.startsWith(PRIVATE_FIELD_PREFIX)
}

function normalizeText(raw) {
  let text = String(raw === undefined || raw === null ? '' : raw)
  if (text.charCodeAt(0) === 0xfeff) text = text.slice(1)
  return text.replace(/\r\n/g, '\n').replace(/\r/g, '\n')
}

// 以 existing 为底：保留所有不在 managedKeys 里的未知 / 私有字段，再用 managedValues 覆盖本端管理的字段。
function mergePreservingUnknown(existing, managedKeys, managedValues) {
  const managed = new Set(managedKeys || [])
  const merged = {}
  Object.keys(existing || {}).forEach((key) => {
    if (!managed.has(key)) merged[key] = existing[key]
  })
  Object.assign(merged, managedValues || {})
  return merged
}

module.exports = {
  PRIVATE_FIELD_PREFIX,
  isPrivateField,
  normalizeText,
  mergePreservingUnknown,
}
