# 播客脚本契约（底座可复用资产）

> 2027-01-02 批 1：底座脚本数据模型 / 生成 prompt 契约 / TTS 前文本规范化。
> DayGet 批 2 只传参调用，不自造 prompt、不另写切句/规范化；播客 UI 与进度落盘归批 2，
> 原生 Info.plist / Manifest 接线与真机清单归批 3。系统 TTS 引擎契约见 [`TTS.md`](TTS.md)。

## 1. 数据模型（`kit/lib/src/podcast/podcast_script.dart`，`kit.dart` 导出）

```dart
class PodcastEpisode {
  final String id;                    // 稳定 id（模型解析缺省由内容哈希生成）
  final String topic;                 // 主题
  final String? title;                // 节目标题（模型可给）
  final PodcastDurationTier durationTier; // five(5) / ten(10) / fifteen(15) 分钟
  final PodcastDepth depth;           // intro（入门）/ advanced（进阶）
  final DateTime createdAt;           // UTC
  final PodcastStatus status;         // draft / generating / ready / failed
  final List<PodcastSentence> sentences;
}

class PodcastSentence {
  final String speaker;               // MVP 固定 'host'（单人）；字段预留双人播客二期
  final String text;                  // 文稿文本（显示 + 朗读原文）
  final int estimatedDurationMs;      // 预计朗读时长（1× 名义语速，缺省由 TtsDuration 估算）
  final int paragraphIndex;           // 可选段落号（默认 0；影响段落停顿）
}
```

- 时长档目标字数由 `TtsDuration` 反推（`PodcastDurationTier.targetChars`）：
  **5 分钟 → 1300 字、10 分钟 → 2600 字、15 分钟 → 3900 字**
  （公式 60×分钟 / 0.228 秒/字 的确切值：5→1316 / 10→2632 / 15→3947；prompt 取整到百位）。
- JSON：`episode.toJson()`（`version: 1`，`durationTier` 存分钟数 + 枚举名双写便于宽容读取）
  / `PodcastEpisode.fromJson(raw)` / `PodcastScriptCodec.encode|decode`。
  宽容解码：关键字段缺失返回 `null`；单句坏条目跳过。
- 校验：`PodcastScriptValidator.validate(episode)` → `List<PodcastIssue>`：
  `emptyTopic` / `emptySentences` / `multiSpeakerNotSupported`（MVP 单人）/ `sentenceTooLong`
  （单句 > 300 字）；`issue.messageKey = 'podcast.issue.<code>'`。
- 转朗读文档：`episode.toTtsDocument({normalizer, languageTag, rate})` →
  `TtsDocument`（逐句显示文本不变、朗读文本规范化、range 映射到以 `\n` 连接的原文，
  `rangesMatchDisplay` / `reconstructSource` 自检）。

## 2. 模型输出修复 / 拒绝口径（`PodcastScriptCodec.parseModelOutput`）

```dart
PodcastParseResult result = PodcastScriptCodec.parseModelOutput(
  rawModelOutput,
  topic: topic,
  durationTier: PodcastDurationTier.five,
  depth: PodcastDepth.intro,
);
// result.ok == true  → result.episode（+ result.warnings: List<PodcastIssue>）
// result.ok == false → result.userMessageKey（文案键）+ result.debugReason（只进日志）
```

**修复（成功 + 告警）**：

| 情况 | 处理 | 告警码 |
|---|---|---|
| 输出包了 markdown 代码围栏 / 前后有解释文字 | 剥围栏 / 截取第一个 `{` 到最后一个 `}` | `fencedOutputStripped` |
| JSON 尾逗号 | 去掉尾逗号重试 | `trailingCommaRepaired` |
| sentences 里是纯字符串 | 当作 `{speaker:'host', text:...}` | — |
| 空条目 / 非字符串条目 | 丢弃 | `emptyItemDropped` / `invalidItemDropped` |
| 单句 > 300 字 | 按切句规则拆成多句（软上限 100，保留显示文本不丢字） | `longSentenceSplit` |
| 多说话人（MVP 单人） | 统一归到第一个说话人 | `multiSpeakerCoerced` |
| 缺 / 非法 `estimatedDurationMs` | 用 `TtsDuration.estimateMs` 估算 | — |

**拒绝（只给文案键，不把原始报错给用户）**：

| 情况 | `userMessageKey` | 四语言文案（`KitStringsTts.podcastParseErrorFor`） |
|---|---|---|
| 空输出 / JSON 解析失败 | `podcast.error.unreadableOutput` | 这版脚本没读懂，请重新生成一次 |
| 根不是对象 | `podcast.error.invalidRoot` | 脚本格式不完整，请重新生成 |
| 没有 `sentences` 数组 | `podcast.error.missingSentences` | 脚本里没有逐句内容，请重新生成 |
| 清洗后一条不剩 | `podcast.error.emptyScript` | 脚本内容是空的，换个主题或重新生成试试 |

`debugReason` 只写日志/诊断，不展示给用户。

## 3. 生成 prompt 契约（`kit/lib/src/podcast/podcast_prompt.dart`）

```dart
PodcastPromptSpec spec = PodcastPromptBuilder.build(
  topic: '为什么天空是蓝的',
  duration: PodcastDurationTier.five,   // 5 / 10 / 15 分钟
  depth: PodcastDepth.intro,            // 入门 / 进阶
  languageTag: 'zh-Hans',               // en* 走英文模板
);
// spec.systemPrompt / spec.userPrompt / spec.combined
// spec.targetChars / minChars / maxChars（±10%）
```

- 模板内容（中文）：角色「口语播客主编」+ 主题 + 时长/目标字数（含 0.228 秒/字依据与确切字数）
  + 深度（入门：少术语先解释、生活类比；进阶：机制/数据/取舍/误区/边界）+
  风格（口语化 / **结论先行** / **去 AI 味** 套话黑名单 / 便于朗读：单句 ≤100 字、少括号斜杠、
  英文缩写用口语读法如 API→接口、数字日期百分比自然读法）+ 输出格式（只输出一个 JSON 对象，
  无 markdown 围栏，schema：`{"title":"...","sentences":[{"speaker":"host","text":"..."}]}`，
  `speaker` 固定 `host`，至少 8 句）。
- **批 2 接线**：把 `spec.systemPrompt` 放 system、`spec.userPrompt` 放 user 调模型；返回文本交
  `PodcastScriptCodec.parseModelOutput(raw, topic:, durationTier:, depth:)`；`result.ok`，用
  `result.episode`（`warnings` 可记日志/不打扰用户）；`!ok` 用
  `KitStringsScope.of(context).podcastParseErrorFor(result.userMessageKey!)` 展示（或 app 自有文案）。
  生成成功后可 `episode.toTtsDocument()` 交 `TtsQueueController.load/play`，高亮用
  `TtsSentenceStartEvent.sentenceIndex` 对 `TtsSentence.displayText`。
- **目标字数口径（批 2 prompt 直接用 `PodcastDurationTier.targetChars`）**：
  `5 → 1300`、`10 → 2600`、`15 → 3900`（区间 ±10%：1170–1430 / 2340–2860 / 3510–4290）。

## 4. TTS 前文本规范化（`kit/lib/src/tts/tts_text_normalizer.dart`）

**只改朗读文本（`TtsSentence.text` / `TtsNormalizedText.spokenText`），不改显示文本
（`displayText` / 文稿）**。规则顺序固定：

1. **版本号**：`v2.1.3` → `版本二点一点三`；裸 `2.1.3` → `二点一点三`（逐段逐位）；
2. **日期**：`2026-01-02` / `2026/12/31` → `二零二六年一月二日` / `二零二六年十二月三十一日`；
   中文日期年份逐位（`2026年1月2日` → `二零二六年一月二日`）；
3. **千分位**：`1,234` → `一千二百三十四`；
4. **百分比**：`12.5%` / `50％` → `百分之十二点五` / `百分之五十`；
5. **单位**：`MB→兆字节`、`GB→吉字节`、`KB→千字节`、`TB→太字节`、`MHz→兆赫兹`、
   `GHz→吉赫兹`、`kHz→千赫兹`、`ms→毫秒`、`km→千米`、`cm→厘米`、`mm→毫米`、`kg→千克`、
   `mAh→毫安时`、`℃/°C→摄氏度`（`87.5 MB` → `八十七点五兆字节`）；
6. **剩余独立数字**：`10005` → `一万零五`（含 十/百/千/万/亿 与零的规范读法、小数逐位）；
7. **英文缩写白名单**（大小写不敏感、长词优先；白名单外英文原样保留）：
   `API→接口`、`gRPC→G R P C`、`SQLite→S Q 莱特`、`FFmpeg→F F M P E G`、
   `HTTP→H T T P`、`HTTPS→H T T P S`、`URL→U R L`、`SDK→S D K`、`CPU→C P U`、
   `GPU→G P U`、`HTML→H T M L`、`CSS→C S S`、`SQL→S Q L`。

非 `zh*` 语言标签下原样返回（`spokenText == displayText`；多语言规则二期按语言补表）。

**显示文本与朗读文本的 range 对应关系（写清）**：

- `TtsSentence.start` / `end` 是**原文（displayText）的 UTF-16 范围**；
  `displayText == sourceText.substring(start, end)`；各句范围有序不重叠，
  `TtsDocument.reconstructSource()` 拼接后严格等于 `sourceText`（不丢字/不重字，单测覆盖）。
- `TtsSentence.text`（spokenText）是同一句规范化后的朗读文本，**与显示文本以句为单位一一对应**
  （同 `index`、`paragraphIndex`、`start`/`end`），长度通常不同，**不做字符级对齐**。
- 词级回调 `TtsWordRangeEvent.start/end` 是相对 **spokenText** 的 UTF-16 偏移；要落到显示文本
  高亮，先按 `sentenceIndex` 定位该句，再决定是否按句整句高亮（不要拿它去切 displayText）。
- 规范化只做一次（切句时对 `displayText` 生成 `spokenText`，后续重播/重跑同一句不重复改写）。

## 5. 进度记忆（`kit/lib/src/tts/tts_progress.dart`）

模型 `{docId, contentHash, sentenceIndex, updatedAt}`（`TtsProgress`，JSON 容错：坏数据返回
`null`）；`TtsDocument.contentHash` = FNV-1a 32 位（原文文本）。持久化由 app 层实现
`TtsProgressStore`（底座提供 `MemoryTtsProgressStore` 供测试/降级）。

`TtsProgressResolver.resolve(progress:, document:)` → `TtsResumeTarget{sentenceIndex, reason}`：

| 情况 | 结果 | reason |
|---|---|---|
| 无记录 / `docId` 不匹配 / 文档为空 | 0（从头） | `fresh` |
| 哈希一致且句号合法 | 记录句 | `exactMatch` |
| 哈希一致但句号越界 | 钳到末句 | `indexClamped` |
| **哈希不一致（文稿改过）** | 旧句号钳到新文档后取**所在段落的第一句**（回退最近段落起点） | `hashMismatchParagraph` |

## 6. 批 2 / 批 3 清单

**批 2（DayGet 播客 UI + 接线）**：

- 入口/页签/对话历史 UI（本批未做、无占位入口）；
- 调 `PodcastPromptBuilder.build` → 模型 → `PodcastScriptCodec.parseModelOutput` → 失败文案键走
  `KitStringsTts.podcastParseErrorFor`（或 DayGet 自有文案）→ 成功存 `PodcastEpisode`（`toJson`）；
- `episode.toTtsDocument()` → `TtsQueueController.load/play`，在 `sentenceStart` 高亮
  `displayText`；速度档用 `TtsRate.values` + `TtsRateCalibration`；
- 进度落盘：实现 `TtsProgressStore`（DayGet 存储层），节流保存 `controller.snapshotProgress()`，
  进入页 `TtsProgressResolver.resolve` 续播；
- 错误文案：`KitStringsTts.ttsErrorFor(error.messageKey)` 或 DayGet 自有文案。

**批 3（DayGet 原生接线 + 真机）**：

- iOS：把 demo Runner `AppDelegate.swift` 的 `kit/tts` 适配（整答 + `engine.*` + Now Playing +
  RemoteCommand + 打断/路由）合入 DayGet `ios/Runner/AppDelegate.swift`（保留 DayGet 现有
  keychain/document/secure_store 通道）；`Info.plist` 加 `UIBackgroundModes = [audio]`；
- Android：合入 `TtsEngineAdapter.kt` / `TtsPlaybackService.kt`（包名按 DayGet 调整）+
  `AndroidManifest.xml` 加 `FOREGROUND_SERVICE`、`FOREGROUND_SERVICE_MEDIA_PLAYBACK`、`WAKE_LOCK`、
  `<service .TtsPlaybackService foregroundServiceType="mediaPlayback">`、`<queries>` TTS_SERVICE；
- macOS Runner 如需播客级也按 iOS 适配（本批未做）；
- 按 [`TTS.md`](TTS.md)「待真机清单」逐项真机验证（锁屏/打断/耳机/听感/音色包/Android 前台服务与
  音频焦点）。

## 7. 遗留 / 已知限制

- Android `TextToSpeech` 无暂停 API：暂停/恢复为「停 + 当前句句首重播」近似；无词级回调；
  锁屏/MediaSession/前台服务真实机细节**待真机**；`setSpeechRate` 线性档位听感待真机复测；
- iOS 2× 档 rate 0.65 为插值，待真机复测；0.75× 受引擎下限影响实测 ~0.79×；
- `SQLite→S Q 莱特` / `FFmpeg→F F M P E G` / `API→接口` 读法待真机听感确认（白名单可改）；
- 英文句子目前不以 `.` 切句（按任务书口径只用 `。！？` 与换行；英文长行会走软标点/硬切）；
- 双人播客、云端 TTS、文档/标注转播客、音频文件导出均为二期，本批不做；
- 进度持久化 IO 归 app 层（本批只给模型/校验/回退/内存实现）。
