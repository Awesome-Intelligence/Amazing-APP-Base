/// kit —— Flutter 版通用层的**纯 Dart 数据层**。
///
/// 存储抽象、编解码、设置、跨端契约。
/// 这一层不依赖 Flutter，小程序端 / CLI / 契约校验都能直接用。
///
/// UI 层（主题 + 组件 + 文案）在 `package:kit/kit_ui.dart`。
///
/// 数据层导出（平台无关）：
/// - 存储抽象：`EntityStore` / `StoreCodec` / `StoredEntity`
/// - 编解码：`JsonCodec` / `MarkdownCodec`（读容忍 BOM/CRLF，写统一 LF）
/// - 数据格式契约工具：`normalizeDataText` / `isPrivateField` / `mergePreservingUnknownFields`
/// - 备份：版本化 JSON 信封 `BackupEnvelope` + `BackupService` / `BackupCodec`（恢复前自动备份）
/// - 旧库迁移：`LegacyDataMigration` / `MigrationMarker`（一次性导出、留标记、旧库不删）
/// - 文档导入契约：`DocumentFile` / `DocumentParseResult` / `DocumentImportException` /
///   `DocumentPicker` / `DocumentParser`（只有接口，实现归下游）
/// - 富文本文档与标注：`RichDocument` / `RichDocumentBlock` / `RichBlockParser` /
///   `RichContentBlock` / `RichBlockType` / `RichInlineStyle` / `RichInlineStyleRange` /
///   `TextAnnotation` / `AnnotationAnswer` / `AnnotationRange` / `AnnotationState` /
///   `AnnotationAnchor`（范围锚定级联）/ `AnnotationMigration`（旧块模型迁移）/
///   `circledNumber`
/// - 多标注批问契约：`BatchQuestionContract`（候选筛选 / 请求组装 / 容错解析）、
///   `BatchParseResult`
/// - 字段取值：`Fields` extension
/// - 内存实现：`MemoryEntityStore` / `MemoryStorageBackend`
/// - 设置：`AppSettings` / `SettingsStore` / `AppLanguage` / `ThemeStyle` / `AppearanceMode`
/// - 首次引导：`OnboardingState` / `OnboardingStore` / `MemoryOnboardingStore` /
///   `StorageBackedOnboardingStore`
/// - 跨端契约：`ActionContract` / `runActionSamples`
/// - 日期 / 数字 / 货币 / 相对时间 / 复数：`KitDateFormat` / `KitNumberFormat` /
///   `KitCurrency` / `KitCurrencyFormat` / `KitRelativeTime` / `KitPluralRules` /
///   `KitPluralCategory`（纯 Dart，不依赖 intl）
/// - 安全数值 / 文本：`SafeNumber` / `MarkdownPlainText` / `LocalizedSort` / `KitLog` /
///   `KitLogBuffer` / `LogEntry`
/// - 通知：`AppNotification` / `NotificationStore`
/// - 版本检查：`AppVersion` / `UpdateChecker` / `UpdateManifest` /
///   `HttpUpdateSource` / `GitHubReleaseSource` / `MemoryUpdateStateStore` /
///   `UpdateBannerPolicy`
/// - 增长小件：`RatingPromptPolicy` / `RatingPromptState` / `RatingPromptTracker` /
///   `RatingPromptDecision` / `StoreReviewLinks`
/// - 启动错误分类：`StartupFailureKind` / `StartupFailure` / `classifyStartupFailure`
///
/// 注意：文件版实现（`FileEntityStore` / `FileStorageBackend` /
/// `FileUpdateStateStore`）依赖 `dart:io`，不在此导出，桌面/移动端按需
/// `import 'package:kit/src/storage/file_entity_store.dart'`。
library kit;

export 'src/storage/stored_entity.dart';
export 'src/storage/json_codec.dart';
export 'src/storage/markdown_codec.dart';
export 'src/storage/fields.dart';
export 'src/storage/memory_entity_store.dart';
export 'src/storage/storage_backend.dart';
export 'src/storage/backup_service.dart';
export 'src/storage/data_format.dart';
export 'src/storage/legacy_migration.dart';

// 文件选择 / 文档导入契约（只有接口与错误类型，不引具体解析依赖）。
export 'src/import/document_import.dart';

// 连续富文本文档 + 标注锚定 + 多标注批问契约（纯 Dart，跨端可用）。
export 'src/rich/rich_document.dart';
export 'src/rich/rich_annotation.dart';
export 'src/rich/batch_question.dart';

export 'src/settings/app_language.dart';
export 'src/settings/theme_enums.dart';
export 'src/settings/app_settings.dart';

// 首次引导完成状态（纯 Dart，落盘实现由 app 注入 StorageBackend）。
export 'src/onboarding/onboarding_state.dart';

export 'src/contract/action_contract.dart';

// 产品外壳契约（底座给的是机制，不是业务）：
// - 写操作结果 + 撤销退路：`ActionResult` / `UndoRegistry`
// - 今日摘要（各入口共用同一句）：`BriefEntry` / `TodayBrief`
// - 捕获管线（一次输入 → 意图）：`RawCapture` / `CaptureIntent` / `CaptureParser` / `CaptureResolver`
export 'src/action/action_result.dart';
export 'src/action/undo_registry.dart';
export 'src/brief/today_brief.dart';
export 'src/capture/capture_intent.dart';

export 'src/format/kit_date_format.dart';
export 'src/format/kit_number_format.dart';
export 'src/format/kit_currency_format.dart';
export 'src/format/kit_relative_time.dart';
export 'src/format/kit_plural.dart';
export 'src/format/safe_number.dart';
export 'src/format/markdown_plain_text.dart';

// 系统朗读（TTS）：文本去壳/分段/语言选择 + 平台契约 + 单条播放状态机（纯 Dart）。
export 'src/tts/tts_text.dart';
export 'src/tts/tts_service.dart';
// 播客级 TTS 契约：音色/能力/倍速校准/时长预估/错误分类 + 切句文档 + 文本规范化
// + 进度记忆 + 队列引擎接口/原始回调闸门 + 队列控制器（纯 Dart）。
export 'src/tts/tts_types.dart';
export 'src/tts/tts_text_normalizer.dart';
export 'src/tts/tts_document.dart';
export 'src/tts/tts_progress.dart';
export 'src/tts/tts_engine.dart';
export 'src/tts/tts_queue_controller.dart';
// 播客脚本契约：节目/逐句模型 + JSON 校验降级 + 生成 prompt 模板。
export 'src/podcast/podcast_script.dart';
export 'src/podcast/podcast_prompt.dart';
export 'src/format/localized_sort.dart';
export 'src/format/kit_log.dart';
export 'src/format/kit_log_buffer.dart';
export 'src/deeplink/app_deep_link.dart';

// 增长小件（纯逻辑 + 存储状态，平台能力由 app 层接线）。
export 'src/growth/rating_prompt_policy.dart';
export 'src/growth/store_review_links.dart';

// 启动失败分类（映射大白话文案由 kit_ui 的 KitStrings 负责）。
export 'src/startup/startup_failure.dart';

// 通知（站内消息）。只有数据层：推送渠道是平台能力，归 app 层。
export 'src/notification/notification.dart';
export 'src/notification/reminder_schedule.dart';
export 'src/notification/notification_planner.dart';
// ntfy 推送客户端（纯 HTTP，不碰平台 API）。
export 'src/notification/ntfy_client.dart';

// 版本检查。
// 这一层同样平台无关：HTTP 客户端由 App 注入，落盘实现按平台选。
export 'src/update/app_version.dart';
export 'src/update/update_manifest.dart';
export 'src/update/update_result.dart';
export 'src/update/update_source.dart';
export 'src/update/update_state.dart';
export 'src/update/update_state_store.dart';
export 'src/update/update_check_policy.dart';
export 'src/update/update_banner_policy.dart';
export 'src/update/update_checker.dart';
export 'src/update/http_update_source.dart';
export 'src/update/github_release_source.dart';
