# 数据格式跨端契约（批次 E2，2026-12-29）

> 适用范围：Flutter 端（`kit/lib/src/storage/`）与小程序端（`apps/demo/miniprogram/logic/`）
> 以及未来接入的其它客户端。两端读写同一份数据 / 备份时必须遵守同一套格式约定。
> 机器可验证部分由 `kit/test/storage/data_format_contract_test.dart`、
> `apps/demo/test/data_format_contract_test.dart` 与
> `apps/demo/miniprogram/test/data_format.test.js` 钉住。

## 一、文本编码与行尾（CRLF / BOM / 转义）

| 项 | 约定 | 实现 |
|---|---|---|
| 编码 | UTF-8 | 所有文本读写 |
| BOM | **读时容忍**（开头 `﻿` 剥掉）；**写时不带 BOM** | `normalizeDataText`（Dart）/ `normalizeText`（JS）；`JsonCodec` / `MarkdownCodec` / `BackupService.parse` 读前都会规范化 |
| 行尾 | **读时容忍** CRLF (`\r\n`) 与 CR (`\r`)，统一规范化为 LF；**写时只写 LF** | 同上；`MarkdownCodec` 正文 / `JsonCodec` / 备份 JSON 均先规范化 |
| Markdown frontmatter 字符串转义 | 双引号包裹；`\` → `\\`、`"` → `\"`、换行 → `\n`、回车 → `\r` | `MarkdownCodec` |
| 其它值 | 数字 / 布尔 / null 裸字面量；数组 / 对象紧凑 JSON 单行 | `MarkdownCodec` |
| 旧数据兼容 | 老版本“所有值都带引号”仍可读回字符串，业务用 `Fields` 宽松转换 | `MarkdownCodec` + `Fields` |
| 字段里的 CRLF | 字段值是字符串时按转义规则保真（`\r\n` 进 → `\r\n` 出）；不随文件行尾规范化 | `MarkdownCodec` 转义 / 反转义 |

- 写回的文本一律无 BOM + LF（Windows 编辑器产生的 CRLF/BOM 输入可读，但保存后归一）。
- JSON 备份文件（`BackupService`）读取前走 `normalizeDataText`，带 BOM / CRLF 也能解析。

## 二、未知字段保留透传

- **编解码层**：`MarkdownCodec` / `JsonCodec` 读入时把所有 frontmatter / `fields` 键收进 `StoredEntity.fields`，
  写回时原样输出 —— 不认识的键不丢。
- **业务层**：业务模型（demo 的 `Todo` / `AppNotification`）用 `extraFields` 承载本版本不认识的键
  （含另一端私有字段），写回时以「`...extraFields` + 本端管理的字段」拼回。
  删除 / 完成 / 改期 / 撤销恢复 / 整份替换 / 备份恢复都保留 `extraFields`。
- **备份层**：`BackupEnvelope` 把不认识的顶层键收进 `extra` 并随 `toJson()` 原样导出；
  `domains` 里未注册的数据域不解析、但随信封保留；demo 备份的 todo / notification 条目
  展开 `extraFields`，解析时把未知键收回 `extraFields`。
- **统一工具**：`mergePreservingUnknownFields(existing, managedKeys, managedValues)`（Dart）/
  `mergePreservingUnknown(existing, managedKeys, managedValues)`（JS）—— 只覆盖本端声明的托管键，其余原样保留。

## 三、私有字段：统一前缀 `_`，另一端忽略不丢

- 私有字段统一以 **单下划线 `_`** 开头（`privateFieldPrefix = '_'` / `PRIVATE_FIELD_PREFIX = '_'`）。
  任何一端新增仅自己使用的字段都必须带这个前缀。
- **另一端的行为**：
  - 忽略：业务逻辑不读取、不解释私有字段（`Fields.withoutPrivateFields()` 可得到去私有视图；
    小程序业务只读 `id` / `title` 等已知键）；
  - 不丢：读入 → 写回 / 备份往返时原样保留，不得因为重建对象而丢弃。
- 小程序端 `store.js` 的 `add` / `remove` 只改自己那一条，其余条目原样写回，未知与私有字段天然保留；
  将来若加“修改已有条目”，必须走 `mergePreservingUnknown`。

## 四、旧版本迁移：一次性导出、留标记、旧库不删

适用范围：换存储格式 / 换 codec（如旧 `.md` 实体 → 新 `.json` 实体）时。

- 机制：`LegacyDataMigration`（`kit/lib/src/storage/legacy_migration.dart`）+
  `FileEntityStore.readLegacyEntities`（只读旧格式文件，如 `.md`）。
- 步骤：
  1. 读标记（`StorageBackend` 里的 JSON，如 `migration-marker.json`）；
  2. 已有同 `id` 且 `version >= 当前版本` 的标记 → 跳过（**一次性**）；
  3. 否则调用 `exportLegacy` 读出旧库全部实体，逐条 `importCurrent` 写进新库；
  4. 全部成功后写标记：`{formatVersion, id, version, migratedAt, entityCount, legacyLeftIntact: true}`；
  5. **旧库不删**：迁移只读旧文件，不删除 / 不移动旧文件 / 旧目录。
- 失败语义：任何一条导出 / 写入失败都不会写标记，下次启动可重试（幂等）；
  损坏 / 不认识的标记按“尚未迁移”处理。
- 编码：标记文件本身也容忍 BOM / CRLF（读前 `normalizeDataText`）。

## 五、恢复前自动备份

- `BackupService.restore(snapshot)` / `restoreJson(raw)` 在写回任何数据域之前：
  1. `exportJson()` 导出**当前**完整数据信封；
  2. 存进 `lastAutoBackupJson`（内存快照，始终有）；
  3. 若构造时传了 `autoBackupSaver`，把该 JSON 交给回调落盘（demo 写到 `pre-restore-backup.json`）。
- **先备份、后覆盖**：自动备份失败（回调抛异常）时恢复中止，现有数据一点不动；
  解析 / 校验失败本来就不会进入 `restore`。
- demo 接线：`createDemoBackupService(..., autoBackupSaver: ...)` → `AppStorage.preRestoreBackup`；
  移动端 / 桌面为 `FileStorageBackend('pre-restore-backup.json')`，Web / 测试为内存后端。

## 六、往返测试覆盖（证据位置）

| 项 | 测试 |
|---|---|
| 转义（`\` / `"` / `\n` / `\r` / CRLF 字段值） | `kit/test/storage/data_format_contract_test.dart`「MarkdownCodec 往返」 |
| CRLF / BOM（Markdown / JSON / 备份 / 迁移标记） | 同上 +「JsonCodec 往返」「备份信封」「BackupService」 |
| 未知字段保留透传 | 同上 + `apps/demo/test/data_format_contract_test.dart`（TodoStore / 备份往返）+ JS `data_format.test.js` |
| 私有字段 `_` 另一端忽略不丢 | 同上（TodoStore 完成 / 改期 / 删除撤销 / 通知 / 备份 / 小程序 store 往返） |
| 迁移一次性导出 + 留标记 + 旧库不删 | `kit/test/storage/data_format_contract_test.dart`「旧版本迁移」 |
| 恢复前自动备份（含 saver 失败中止） | `kit/test/storage/data_format_contract_test.dart`「BackupService 恢复前自动备份」+ demo 备份测试 |
| BOM / CRLF 规范化边界 | Dart + JS 两端工具测试 |

## 七、未实现项（遗留，本轮不扩范围）

明确列出的“未实现”，不是已完成能力：

1. **小程序端备份文件导入 / 导出未实现**：小程序只用 `wx` storage 存结构化对象；
   没有面向用户的选择文件 / 导出 JSON 流程（Flutter 端已有）。跨端共享口径目前只覆盖字段保留约定。
2. **单文件配置类数据的未知字段保留未实现**：`settings.json` / `onboarding.json` /
   `membership.json` / `reminders.json` / `ai-consent.json` 等由各 `fromJson` 按已知键读取，
   重新保存时会丢未知键（实体类数据与备份信封已实现）。需要 schema 版本化迁移时再做。
3. **旧版本迁移未在 demo 启动流程接线**：`LegacyDataMigration` 机制与测试已就绪，
   但 demo 当前数据从首批起就是 `JsonCodec`（无旧 `.md` 实体库），启动时不跑迁移；
   真正有旧库的 app 在启动初始化里调用 `runOnce` 并传入 `migration-marker.json` 后端即可。
4. **私有字段不做加密 / 签名**：`_` 前缀只是命名约定与保留规则，不是安全边界；
   敏感数据保护（Keychain / 权限）属平台能力，未在本契约实现。
5. **没有跨端自动同步 / 双写**：两端各自读写本地存储，本契约只保证各自读写往返不丢字段；
   冲突合并、时间戳仲裁未实现。
6. **没有 schema 版本字段迁移框架**：目前只有 codec 换格式时的一次性实体导出；
   字段改名 / 类型收紧 / 枚举废弃仍按 ADR-0004 靠读取兜底。
7. **Markdown 写回保留原始行尾风格未实现**：读入 CRLF 后会统一成 LF 写出（契约如此约定）。
8. **二进制附件跨端契约未扩展**：`EntityStore.readBinary/writeBinary` 原样字节，
   本契约未新增附件元数据格式。
