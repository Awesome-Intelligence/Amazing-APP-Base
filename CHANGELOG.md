# 更新日志

本项目遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，
版本号用 [语义化版本](https://semver.org/lang/zh-CN/)。

## [未发布]

### 新增
- **`KitSlider`（kit_ui 滑块封装，2027-01-02，DayGet 播客批 3 回流）**：封装 Material `Slider`（值/范围/分档/起止回调/禁用态/读屏标签与值格式化），外观走底座 `SliderTheme`（iOS 26 圆钮/10pt 圆角轨），作为下游 app 的合规滑块出口（LAYER-GUARD R5）；`kit/lib/src/ui/components/kit_slider.dart` + `kit_ui.dart` 导出 + `kit/test/ui/kit_slider_test.dart` 3 例。

### 变更
- **侧边栏 Juno 轮修复 5 条（2027-01-02，DayGet Juno 侧栏轮底座先行）**：
  - 推挤侧栏遮罩：`KitPushSidebar.contentScrimOpacity` 默认 0.0 → **`defaultContentScrimOpacity = 0.20`**（产品取值：浅色下侧栏/主界面边界可辨、露出条仍可点按拖动，深色纯黑压暗不发灰；随动画进度 t 按 `opacity × t` 渐入渐出、拖动 1:1 同比例；遮罩层加 key `kit_push_sidebar_scrim_dim`，覆盖在内容上、不拦侧栏内点击）；`KitAdaptiveShell.sidebarContentScrimOpacity` / `KitShellNavigation.sidebarContentScrimOpacity` 新增透传（`double?` 默认 `null` = 底座口径，显式 0 关闭）；宽屏常驻侧栏不加遮罩；抽屉形态沿用 `Scaffold.drawer` 自带 barrier（不叠第二层）。
  - 搜索页去双叉：右侧关闭圆钮 × 改为文字「取消」按钮（`KitStrings.cancel` 四语言复用；热区 ≥44、与胶囊等高 48 居中、iOS 26 同款 `LiquidGlass` 胶囊 / 非 iOS 主题实色胶囊；key `kit_sidebar_search_cancel`；点取消=退出搜索回侧栏）；旧 key `kit_sidebar_search_close` 移除；胶囊内清除 ×（`kit_sidebar_search_clear`）保留且仅在有输入时出现、只清字不退出。
  - 搜索页藏设置齿轮：`KitSidebarSearchPage` 不再渲染设置圆钮；`onSettings` / `settingsTooltip` 参数保留并标 `@Deprecated`（仅兼容，不生效）；侧栏底部栏齿轮与首页齿轮双保险不动；搜索行改「搜索胶囊 + 取消」左右 16 边距对齐。
  - 底部栏新建钮改胶囊：由纯图标圆钮改为「加号 + 可见文字标签」胶囊（key 仍 `kit_sidebar_bottom_new`；标签 = `newTooltip`，默认 `KitStrings.sidebarNew`；无障碍 label 与可见标签同源且不重复朗读；Tooltip 同文案）；可用宽 < 300 自动紧凑档（常规：`bodyMedium` 15 / 内边距 12 / 间距 6；紧凑：`labelMedium` 13 / 内边距 10 / 图标 18 / 间距 4），可用宽 < 240 再收极窄档（横屏 iPhone 前沿安全区 62pt 后侧栏内容 226：外边距 16→12、间距 8→6、新建胶囊内边距 10→8 / 图标 16 / 间距 3、搜索胶囊退化为 48pt 图标胶囊但保留 tooltip/无障碍「搜索」），搜索胶囊保留最小可用宽（常规 96 / 紧凑 84 / 极窄 48），超长标签在胶囊内单行省略不挤压搜索；rail 折叠态仍不渲染底部栏（既有行为）。
  - `KitSidebarProfile` 无 `subtitle` 自动紧凑形态：头像 48→40、图标 26→22、纵向内边距 12→8、头像间距 14→12（约 72pt→56pt），有 subtitle 保持标准形态；自动判定、下游零改动；标题单行省略不变。
  - 测试：新增 `kit/test/ui/sidebar_juno_round_test.dart` 21 例（遮罩默认/跟手/显式 0/深色/宽屏无遮罩 4、搜索页四语言取消与清除/无齿轮/双叉不复现 5、新建胶囊默认标签/语义/360·375·390·430 不溢出/宽屏长标签省略/横屏极窄档 226/rail 7、Profile 紧凑高度/长标题省略 2 等），`sidebar_trace_test` 搜索用例随新语义更新；`docs/UNIFIED-SHELL.md` 同步；搜索壳（`KitSidebarSearchController`/`KitSidebarSearch`/`KitSidebarSearchPage`）拆到 `kit/lib/src/ui/shell/kit_sidebar_search_page.dart`（`kit_ui.dart` 照常导出，公开 API 不变），`kit_sidebar_bottom_bar.dart` 446 行 / 新文件 395 行，守住 file-size 门禁。
- **TTS 契约/原生打磨（2027-01-02，DayGet 播客批 4 验收打回修复回流）**：
  - 契约：新增 `TtsEngineRouteUnavailableEvent`（`routeUnavailable` 不再复用 `TtsEngineInterruptionEvent`），控制器路由暂停只进 `paused`、不记「打断暂停」，后续 `interruptionEnded(shouldResume)` 不自动恢复（与原生 iOS 拔耳机语义对齐）；`TtsQueueRequest.startPaused` + `engine.queue` 透传 `startPaused`，暂停态切倍速/重建队列由原生在入队调用内直接停在暂停态（消除「先入队起音再 pause」）；`tts_queue_controller.dart` 重入队带 `startPaused: after == paused`（仍保留原 `engine.pause()` 调用兼容 Fake/旧引擎）。
  - 原生活文档（demo iOS `AppDelegate.swift` / Android `TtsEngineAdapter.kt` + `TtsPlaybackService.kt`）：iOS 打断 began 只在 `synth.isSpeaking` 时置 `ttsPausedByInterruption`（手动暂停后被打断不再自行续播）；Now Playing `playbackRate` 与日志按 `ratePreset` 折算真实名义倍速（不再写死 1.00）；`startPaused` 支持（iOS 暂存待播句、`engine.resume` 才 `speak`，实测 speak 后立即 pauseSpeaking 仍触发 `didStart`，暂存待播做到暂停期间零回调零起音）；Android 旧整答朗读 `onDone` 校验 `legacyUtteranceId`；前台通知在暂停/恢复时原地刷新文案（Playing/Paused）与 `ongoing`，并支持授权后补发通知；`engine.queue(startPaused=true)` 以暂停态起前台通知不发声。
  - 文档：`docs/TTS.md` 补 `POST_NOTIFICATIONS`（Android 13+ 运行时权限）与首次开播请求参考说明、路由暂停/startPaused/通知刷新口径。
  - 测试：kit 新增 3 例（路由暂停事件映射 + 通道 startPaused 透传；控制器暂停态 setRate `startPaused` 断言 + 路由暂停不参与打断恢复 2 例）。
- **TTS 通道引擎重建守卫（2027-01-02，DayGet 播客批 3 回流）**：`method_channel_tts_queue_engine.dart` 记录同通道名当前活跃引擎；旧引擎晚到 dispose 时不再清掉新引擎的原生事件处理器、也不再向原生发 `engine.stop`（避免切节目/重建页面把新队列串停）；当前活跃引擎 dispose 行为不变；`method_channel_tts_queue_engine_test.dart` 新增 1 例。
- **DayGet 播客 MVP 批 1：底座播客级 TTS 契约 + 系统 TTS 引擎适配 + 播客脚本/prompt/文本规范化（2027-01-02）**：
  - **TTS 契约扩展（kit 纯 Dart，`kit.dart` 导出；旧 `TtsService`/`TtsPlayer` 行为不变）**：
    - `tts_types.dart`：`TtsVoice`（id/name/languageTag/quality/isOffline）、`TtsCapabilities`（句级/词级回调、后台、真暂停、支持档位、engine）、`TtsRate` 五档 + `TtsRateCalibration`（iOS 校准表 0.75×→0.2 / 1×→0.5 / 1.25×→0.55 / 1.5×→0.6 / 2×→0.65；Android 线性独立映射 0.75/1.0/1.25/1.5/2.0，不复用 iOS 数值）、`TtsDuration`（0.228 秒/字 @1×，5/10/15 分钟 → 目标 1300/2600/3900 字，精确 1316/2632/3947）、9 类 `TtsErrorCategory`（recoverable + `messageKey` + `fromPlatformCode`，原始报错只进 debugDetail）、`TtsRemoteCommand`。
    - `tts_document.dart`：`TtsSentence`（朗读文本/显示文本/UTF-16 range/段落/预计时长）、`TtsDocument.fromText`（`reconstructSource` 拼接还原 / `rangesMatchDisplay` / `sentenceStartOffsetsMs`）、`TtsSegmenter`（。！？与换行切句、>100 字在 ，；： 再拆、硬切不拆代理对）、`TtsPlaybackOptions`（句间 160ms / 段落 420ms 可声明）、`TtsContentHash`（FNV-1a 32）。
    - `tts_text_normalizer.dart`：`TtsTextNormalizer`（版本号/日期/千分位/百分比/单位 MB→兆字节等/数字/英文缩写白名单 API→接口、gRPC、SQLite、FFmpeg 等；只改朗读文本，不改显示文本；以句为单位对应 range）。
    - `tts_progress.dart`：`TtsProgress{docId, contentHash, sentenceIndex, updatedAt}` + `TtsProgressStore`/`MemoryTtsProgressStore` + `TtsProgressResolver`（哈希不一致回退最近段落起点 / 从头）。
    - `tts_engine.dart`：`TtsQueueEngine` 接口 + `TtsQueueRequest`/`TtsEngineUtterance` + `TtsEngineEvent` + `TtsRawEvent` + `TtsRawCallbackGate`（spike 两坑：cancel 终态抑制后续 finish；pause 多 idx 不采信、当前句只认 didStart；旧代次丢弃）+ `FakeTtsQueueEngine`。
    - `tts_queue_controller.dart`：`TtsQueueController` 状态机 idle→loading→playing⇄paused→stopped|finished|error，jump/next/previous/setRate 走 restarting（setRate = stop 后从当前句重入队，当前句从句首重播；暂停中切倍速保持暂停）；打断（began→paused，ended+shouldResume 恢复，用户暂停不自动恢复）；远程命令（play/pause/toggle/next/previous/seek→最近句）；事件流 `onSentenceStart`/`onSentenceFinish(completed|cancelled)`/`onWordRange`/`onQueueFinished`/`onStateChanged`/`onError`；进度快照。
    - `method_channel_tts_queue_engine.dart`（`kit_ui.dart`）：同一 `kit/tts` 通道新增 `engine.listVoices/queue/pause/resume/stop/setRate` + 原生 `event` 回调，原始回调经闸门过滤。
    - 文案：`kit_strings_tts.dart`（`KitStringsTts`：9 类 TTS 错误 + 4 类脚本拒绝文案，四语言 + `ttsErrorFor`/`podcastParseErrorFor`）。
  - **平台 adapter（demo Runner = 底座活文档；下游 DayGet 批 3 同步）**：iOS `AppDelegate.swift` 加 `AVSpeechSynthesizer` 逐句队列 + `.playback/.spokenAudio` 音频会话 + `UIBackgroundModes=audio`（demo `Info.plist`）+ `MPNowPlayingInfoCenter`（标题/时长预估/elapsed 估算）+ `MPRemoteCommandCenter`（play/pause/toggle/next/previous/seek）+ 打断/耳机拔出处理；Android 新增 `TtsEngineAdapter.kt` + `TtsPlaybackService.kt`（`TextToSpeech` 串联队列 + `AudioAttributes(USAGE_MEDIA/CONTENT_TYPE_SPEECH)` + 音频焦点 + `MediaSession` + `mediaPlayback` 前台服务 + 语言缺失回退/engine_unavailable + `<queries>` TTS_SERVICE；暂停为从句首重播近似，`supportsPauseResume=false`、`wordCallbacks=false`，锁屏/打断待真机）；demo `AndroidManifest.xml` 加前台服务权限/服务声明。
  - **播客脚本契约**：`podcast_script.dart`（`PodcastEpisode`/`PodcastSentence` 模型 + JSON 编解码 + `PodcastScriptValidator` + `PodcastScriptCodec.parseModelOutput` 修复围栏/尾逗号/字符串条目/空条目/超长句拆句/多说话人归并 → 告警；拒绝只给 `podcast.error.*` 文案键 + 内部 debugReason；`toTtsDocument`）；`podcast_prompt.dart`（`PodcastPromptBuilder.build`：主题 + 时长档目标字数 + 深度入门/进阶 + 口语化/结论先行/去 AI 味/JSON 结构要求；zh/en 模板）。
  - **demo 探针页**：新增 `apps/demo/lib/tts/tts_probe_page.dart`（路由 `/tts`；逐句高亮、暂停/继续/停止、上一句/下一句、点句跳转、五档倍速、能力显示、`[TTS-PROBE]` 结构化日志）；`DemoStrings` 四语言加 TTS 探针文案（含多语言示例文稿）。
  - **文档**：`docs/TTS.md` 扩播客级契约/通道协议/校准表/错误分类/原生接线/待真机清单；新增 `docs/PODCAST.md`（模型/修复拒绝/prompt/规范化 range 对应/进度记忆/批 2·3 清单）；`docs/README.md` + `CLAUDE.md` 路由表。
  - 测试：kit 923 → **1028（+105）**：新增 `tts_contract_test`（15）、`tts_normalizer_test`（10）、`tts_document_test`（10）、`tts_progress_test`（9）、`tts_engine_gate_test`（13）、`tts_queue_controller_test`（24）、`method_channel_tts_queue_engine_test`（7）、`podcast_script_test`（14）、`kit_strings_tts_test`（3）；旧 TTS 回归全绿；底座合计 1373 → **1478**（kit 1028 / kit-agent 139 / kit-membership 76 / chat-demo 1 / demo 234）。
- **侧边栏宽度口径整改：宽屏常驻 288 / 窄屏临时按 0.82 屏宽夹 288–360（2027-01-02）**：
  - `KitSidebar`：`defaultExpandedWidth` 256 → **288**（建议可调带 min 240 / ideal 288 / max 320；840 断点处内容仍剩 552pt）、`defaultCollapsedWidth` 72 不变；新增 `defaultNarrowWidthFraction = 0.82`、`narrowMinWidth = 288`、`narrowMaxWidth = 360`、`narrowMinRevealWidth = 64` 与静态 resolver `resolveNarrowWidth(availableWidth, {fraction})` / `resolveExplicitNarrowWidth(width, availableWidth)`——`clamp(availableWidth × 0.82, 288, 360)` 再与 `max(120, availableWidth − 64)` 取小（320→256 / 360→295.2 / 375→307.5 / 390→319.8 / 393→322.26 / 430→352.6 / 440→360 / 600→360 / 839→360）；非法 fraction 钳制/回退不崩布局。
  - `KitAdaptiveShell.sidebarExpandedWidth` / `KitShellNavigation.sidebarExpandedWidth` / `KitPushSidebar.width` 改为 `double?` 默认 `null`：null 走统一口径（宽屏 288 / 窄屏 resolver），显式传值保持旧语义精确宽度（三形态共用；推挤仍按右侧露出 64pt 钳制）；新增 `sidebarNarrowWidthFraction`（默认 0.82）透传 `KitShellNavigation → KitAdaptiveShell`，显式宽度优先。推挤容器 / 抽屉 / `KitSidebar.expandedWidth` 三处共用同一个实际宽。
  - `KitSidebar` 内部安全区只吃**前沿**一侧的水平安全区（侧栏另一侧是内容区不是屏幕边缘，不再白扣 62pt），并钳到至少保留 64pt 内容宽——横屏 iPhone（≥840 宽屏、前沿安全区约 62pt）展开态 288 内容 226、底栏搜索胶囊不被压扁；72pt 窄 Rail 只让 8pt（内容 64pt），新建 / 设置图标不被裁没；竖屏 / iPad / 桌面安全区为 0 或很小，数值不变。
  - 文档 `docs/UNIFIED-SHELL.md` 同步口径表与参考值；测试新增 `kit/test/ui/sidebar_width_test.dart` 15 例（数值表 / 三形态 / 兼容 / 自定义比例 / 非法值 / 横屏安全区 / 独立 `KitPushSidebar`），既有写死 256 的断言改按 resolver 计算（`sidebar_content_slot_test` / `sidebar_trace_test` / `adaptive_shell_test` / demo `home_shell_adaptive_test`）。
- **通用控件补充：`KitIconButton` / `KitBottomSheet` / `KitSwipeDelete` / `KitRemovableChip` + 标注组件槽位 + 供应商面板自定义模型（2027-01-02）**：
  - 新增 `KitIconButton`（`kit/lib/src/ui/components/kit_icon_button.dart`）：无底色图标钮，44pt 热区、`tooltip` 必填 + `Semantics(button, enabled, label)`、`themedIcon`、禁用态压暗、只用主题 token；放进 iOS 26 `KitHeader` 槽位时与 raw `IconButton` 同口径套玻璃圆钮。
  - 新增 `KitBottomSheet`（`kit_bottom_sheet.dart`）：`KitBottomSheet.show<T>` 半屏浮层统一封装——顶部圆角 24 + 拖拽把手、实底、最大宽 560、最大高按可用高度（屏高 − 键盘 − 顶安全区）与 0.62 取小、内容内部滚动、键盘贴沿、底部安全区、`scrim` 12% 遮罩、`onHeightChanged` 上报「浮层高 + 键盘高」。
  - 新增 `KitSwipeDelete` / `KitSwipeDeleteBackground`（`swipe_delete.dart`）：`Dismissible(endToStart)` + `error/onError` 红底白字删除背景统一封装；`KitSwipeDelete.confirmDismiss` 可选滑出前二次确认（返回 false 弹回不删）。
  - 新增 `KitRemovableChip`（`removable_chip.dart`）：前置图标 + 单行标签 + 44pt 删除钮（`onDeleted: null` 禁用态、`deleteTooltip` 必填），替代 Material `InputChip`。
  - `AnnotationExpansionPanel` 新增可选槽位 `leading` / `status` / `trailing` / `showQuestionLabel` / `answerBuilder` / `noAnswerBuilder` / `noAnswerText` / `highlightBody` / `footerActions` / `onTap` / `padding` / `quoteStyle`；`AnnotationBadgeChip` 的 `number` 改为可选并新增 `supporting` / `trailing` / `onLongPress` / `expand`。默认参数渲染不变，既有调用方零改动。
  - `AiProviderSettingsController.selectCustomModelId`（kit-agent）：预设下允许目录外模型 ID；`AiProviderSettingsPanel` 新增 `allowCustomModel` + `customModelLabel` / `customModelTitle` / `customModelHint`，模型弹窗末尾提供「自定义模型…」入口（`ai_model_picker_custom`）；`KitStringsAiProviders.selectCustomModel` 四语言。
  - `AiProviderSettingsPanel.confirmClearKey` 可选清除 Key 前二次确认回调（返回 true 才清除，默认直接清除）。
  - 文档 `docs/COMMON_CONTROLS.md`（docs/README 索引同步）；测试新增 `kit/test/ui/kit_icon_button_test.dart`（3）、`kit_bottom_sheet_test.dart`（3）、`swipe_delete_removable_chip_test.dart`（4）、`annotation_panel_slots_test.dart`（4）、`ai_provider_custom_model_test.dart`（3）+ `kit-agent/test/ai_provider_settings_test.dart` +1。
- **统一页头 `KitHeader` + 页面骨架 `KitHeaderScaffold`：iOS 26 磨砂玻璃材质与滚动状态全站统一（2027-01-02）**：
  - 新增 `KitHeader`（`kit/lib/src/ui/components/kit_header.dart`）覆盖大标题 / 小标题 / 返回（无 leading 且可返回时自动补，44pt + 无障碍标签）/ 操作区（`action1/2`、`menu`、唯一 prominent 主操作）四类形态；旧 `Header` 保留为 `KitHeader` 兼容子类（字段与默认行为一致，下游零改动）；其它主题保持 64pt 实色居中顶栏不回退。
  - iOS 26 材质（`KitHeaderFrost`，`kit_header_frost.dart`）：顶部**透明**（单色玻璃圆钮浮在内容上）；滚动超过 12pt 切换为**半透明磨砂**（`BackdropFilter` 模糊 20 + 浅 0.70 / 深 0.74 底雾，内容透过隐约可见）+ **底缘 0.5pt 分隔线**，回顶 ≤4pt 恢复（滞回）；同一 180ms 进度同步驱动磨砂、分隔线、大标题上滑淡出与 17pt 内联标题淡入，不跳变；`ClipRect` 裁到栏高（否则 `BackdropFilter` 会把整页一起模糊）；降低透明度 / 增强对比度 / `glassEffects: false` 退回不透明底 + 清晰分隔线且不挂 `BackdropFilter`。
  - 新增 `KitHeaderScaffold`（`kit_header_scaffold.dart`）：统一滚动监听与顶部留白注入（iOS 26 = 安全区 + 56 + 大标题 56，内容初始落在大标题下方、滚动时从玻璃栏下穿过不被截断；其它主题页头在流内占位）。
  - 模板与 demo 全量收敛：`KitListScreen` / `KitFormScreen` / `SettingsScreen` 去掉各自 `_scrolled` + `glassBackdrop` + `ScrollEdgeEffect` 拼装；demo `catalog` / `gallery` / `showcase` / `theme_options` / `ai_providers` / `rich_demo` / `local_ai` / `todo` / `notification` / `reminder` / `map` 全部改走 `KitHeader`（其中 `reminder` / `map` 弃用系统 `AppBar`），不再有散装 header 残留。`KitHeader` 常量与布局 helper 拆分到 `kit_header_frost.dart` / `kit_header_layout.dart`（均经 `kit_ui.dart` 导出）。
  - 文档 `docs/HEADER.md`（HIG 数值出处对照表 + 迁移清单）；测试新增 `kit/test/ui/kit_header_test.dart` 10 例 + `apps/demo/test/header_common_test.dart` 18 例（含静态检查无散装 `Header(` / `AppBar(` / `ScrollEdgeEffect(` / `_scrolled`），更新 `ios26_hig_spec_test` / `ios26_theme_test` / `templates_test`。
- **消息操作行/编辑态的反馈与禁用态收口 + 锚点横排动作菜单（2027-01-02）**：
  - `KitMessageActionBar`：新增 `status` / `statusKey` 短暂状态文案槽位（已复制 / 正在朗读…），整行固定 `tapTarget`（44pt）高、状态文案贴在按钮右侧的行内槽位（单行、不换行），状态切换只换图标/颜色/内部浅底圆——按钮 44×44 槽位、行高与相邻元素位置不变，反馈出现/消失不引起消息列表跳动。
  - `KitMessageEditField`：提交动作改为主操作形态 `PrimaryButton`（紧凑档 44pt；取消保持 `SmallSecondaryButton`），靠样式而非尺寸区分主次（HIG Buttons）；新增 `WidgetsBindingObserver`，聚焦/键盘弹起收起（`didChangeMetrics`）时把整块编辑区（含主按钮）滚到可见区上方（`keepVisibleAtEnd` 最小滚动，不额外加键盘 padding，不双重避让）。
  - `ComposerField`：`enabled: false` 时输入文字与占位提示走 `themedDisabledContentColor` 压暗（可见但不可输入）；`busy` 停止钮独立渲染不受禁用影响。
  - `KitAdaptiveShell`：iOS 26 推挤模式始终保持 `Stack(MediaQuery(body) [+ 悬浮底栏])` 结构——临时隐藏底栏（`showBottomNavigation: false`）只增减 `Positioned` 子节点，页面子树不重建（State/滚动位置保留），底部留白在「胶囊占用高度」与「系统安全区」间切换。
  - 新增 `KitAnchoredMenu` / `KitAnchoredMenuController`（`kit_selection_menu.dart` 导出）：在任意屏幕锚点弹出与选区菜单同款 Liquid Glass 横排胶囊动作菜单（44pt 热区、发丝分隔），点项先收起再执行、点别处（全屏透明遮罩）收起；上方放不下自动翻到锚点下方、水平夹在安全区；用 `OverlayPortal` 挂 Overlay 不进 Navigator 路由栈（不触发 `canPop`/页头返回钮误判），宿主销毁自动移除。
  - `Header`（iOS 26）：玻璃图标钮保留调用方 `IconButton` 的 Key（单颗圆钮与相邻多颗分组按钮都给回），不再在重画时丢 Key；测试 `header_layout_test` +1。
  - `KitSidebarButton`：二级页判断改用页面路由自身 `ModalRoute.isFirst`（不再用 `Navigator.canPop()`），一级页上打开对话框/菜单等 PopupRoute 时不再被误判成二级页把侧栏入口变返回钮；测试 `sidebar_level_test` +1。
  - 测试：`message_action_bar_test` +2（主按钮形态 / 常态与反馈态同尺寸行高不变）、`composer_inline_send_test` +1（禁用态压暗 + 停止钮可用同位）、`floating_tab_bar_overlay_test` +1（底栏显隐 State 保留 / 留白切换）、`header_layout_test` +1、新增 `kit_action_menu_test.dart` 4 例。
- **iOS 26 悬浮胶囊底栏真正浮于内容之上（推挤式外壳）+ `ComposerField` 框内发送/停止状态机（2027-01-02）**：
  - `KitAdaptiveShell` 窄屏推挤式侧栏（`KitNarrowSidebarMode.push`，手机默认）在 iOS 26 下把底栏改为 `Stack` 叠放：页面铺满到屏幕底、胶囊底栏贴底悬浮（HIG Tab bars：tab bar floats above content；Materials：Liquid Glass 可透出下层内容），页面 `MediaQuery.paddingOf(context).bottom` 注入胶囊占用高度（`ios26FloatingTabBarExtent` = 胶囊 + 悬浮间距 + 底部安全区），列表最后一项可完整滚到胶囊上方、输入框用 `SafeArea` 自动停在胶囊上方；键盘弹起时胶囊随键盘移出视野（与系统底栏一致）且底部留白归零（不双重避让）。非 iOS 26 主题推挤模式保持原有「页面在上、不透明底栏在下」不回退。
  - `_Ios26FloatingTabBar`：左右悬浮边距 18→20（iOS 27 系统「照片」App 实机截图量测约 20pt）、选中项保持墨色 + 玻璃选中泡 + 实心符号 + 加重字重，未选中项弱化为 `onSurfaceVariant`（仍 ≥4.5:1 对比度）；图标切换加淡入淡出、文字颜色/字重走 `AnimatedDefaultTextStyle`，与选中泡位移一起形成连续过渡。
  - `ComposerField`（iOS 26 输入条）新增 `busy` / `onStop` / `stopLabel` / `allowEmptySend` / `sendKey` / `stopKey`：流式生成中框内发送位原位切停止钮（同 44pt 热区、同位置），发送钮隐藏、点按与键盘发送动作停用；`allowEmptySend` 允许空文字提交（如附件待发送）；空输入且不可发时沿用既有口径隐藏发送钮；默认值全部保持既有调用方行为不变。
  - 测试：新增 `kit/test/ui/floating_tab_bar_overlay_test.dart`（6 例：悬浮形态/透出滚动/选中态过渡/键盘/安全区/非 iOS 26 兼容）+ `kit/test/ui/composer_inline_send_test.dart`（5 例：隐藏/可发/附件空文字可发/停止同位/既有调用方不变）。
- **通用消息操作行 `KitMessageActionBar` + 提问原位编辑态 `KitMessageEditField`（2027-01-02）**：
  - 新增 `kit/lib/src/ui/agent/message_action_bar.dart`（`kit_ui.dart` 导出）：一排小图标动作（`KitMessageAction`：id / 本地化 label / icon / onPressed / enabled / visible / active / key），用于已完成回答的复制 / 重新生成 / 朗读或用户提问的编辑入口。每个按钮 44×44pt 触控热区（HIG Buttons / Accessibility）、图标 18pt 经 `themedIcon` 取主题变体、颜色只用 `KitTheme` token（常态 `onSurfaceVariant` / 激活 `primary` + 浅底圆点 / 禁用 `themedDisabledContentColor`），带 `Semantics(button, label, enabled, selected)` 与 `Tooltip`；`visible: false` 不占位、全部隐藏时收成空；按压反馈走 `ios26PressHighlightColor`。文案由调用方传入（不写死业务词），既有调用方零改动。
  - 新增 `kit/lib/src/ui/agent/message_edit_field.dart`（`kit_ui.dart` 导出）：预填原文的多行编辑框（复用 `SimpleTextField`）+ 取消 / 保存并重答（`SmallSecondaryButton`），空内容（去首尾空白）禁用保存、`busy` 时不可编辑 / 不可提交、`onSave` 回传去空白文本；文案由调用方传入。
  - 新增 `kit/test/ui/message_action_bar_test.dart`（5 例）。
- **系统朗读（TTS）契约 `TtsService` / `TtsPlayer` + `kit/tts` 平台通道（2027-01-02）**：
  - `kit/lib/src/tts/tts_text.dart`（`kit.dart` 导出）：`TtsText.prepare` 把 Markdown 回答去壳成可朗读文本（标题 / 列表 / 加粗 / 斜体 / 链接只留文字，行内代码念文字，**围栏代码块整块跳过**，空白压缩）；`TtsText.chunk` 长文本分段（默认 400 字符，优先句末标点 / 分号，单句超长再硬切并尽量退到空格 / 逗号）；`TtsLanguage.resolve` 按内容脚本（假名 / 谚文 / 汉字）判语言，判不出跟 app 语言标签（不写死中文）。
  - `kit/lib/src/tts/tts_service.dart`（`kit.dart` 导出）：`TtsService` 契约（`speak` / `stop`）、`TtsUnavailableException`、`TtsPlaybackState`、`TtsPlayer`（同一时刻只播一条：开始读新的先停旧的；分段顺序播放并回调状态；`toggle`；`stop` 立即复位空闲；无可读文字返回 `false`；平台不可用复位空闲并抛错；`dispose` 后静默）、`MemoryTtsService`（测试 / 降级，可挂起逐段完成）。
  - `kit/lib/src/tts/method_channel_tts_service.dart`（`kit_ui.dart` 导出）：`MethodChannelTtsService`（通道 `kit/tts`：`speak {text, language?}` 播完 / 被 `stop` 打断后返回、`stop`；缺通道 / 平台报错转 `TtsUnavailableException`，`stop` 静默容错）。
  - 文档 `docs/TTS.md`（分层、通道协议、原生侧参考实现、最小接线）；测试 `kit/test/tts/tts_test.dart`（10 例）+ `method_channel_tts_service_test.dart`（3 例）。
- **`Header` 标题与两侧按钮留 ≥8pt 呼吸间距（2027-01-02）**：
  - 页头布局在左右按钮组与标题之间各留至少 8pt（空当不足时不硬留）；长标题继续单行省略号收字，不被两侧按钮挤压、也不贴边；屏幕居中规则不变。覆盖 iOS 26 与其它主题。新增 `kit/test/ui/header_layout_test.dart` 1 例（swiss / ios26 长标题两侧间距 ≥8pt）。
- **`SimpleMenuButton.compact` 紧凑文字触发器（2027-01-02）**：
  - 文字触发胶囊菜单钮新增 `compact`（默认 `false`，既有调用方零改动）：更小字号（12pt 半粗）、更窄内边距（10pt）、更小图标（14pt），把顶栏空间让给标题；点击热区仍保底 44pt 高 × 44pt 宽（HIG Buttons），可点范围不缩小。用于对话页顶栏模型快切等空间紧的工具栏。新增 `kit/test/ui/composer_menu_slot_test.dart` 1 例。
- **侧边栏自定义主体槽位 + 输入框前置槽位 + 文字菜单触发（2027-01-01）**：
  - **`sidebarContentBuilder`（`KitSidebar.contentBuilder` / `KitAdaptiveShell` / `KitShellNavigation`）**：自定义侧边栏主体构建器 `(context, collapsed) => Widget`，提供时**替代**侧栏里的 destinations 分组列表（顶部 header / footer / bottomBar 等槽位照常；窄屏底部标签栏仍按 `destinations` 渲染），宽屏 / 推挤 / 抽屉三种形态共用；`collapsed` 表示宽屏折叠成 72pt 窄 Rail 供下游渲染紧凑版；默认 `null` 完全保持既有行为（下游零改动）。新增 `kit/test/ui/sidebar_content_slot_test.dart`（4 例）。
  - **`ComposerField.leading`**：输入框前置槽位（如附件 / 导入按钮），渲染在文本输入框左侧，iOS 26 与其它主题一致；默认 `null` 不占位。
  - **`SimpleMenuButton.label`**：文字触发胶囊菜单钮（标签 + 图标，iOS 26 为 `LiquidGlass` 胶囊，`maxLabelWidth` 默认 140 超长省略），用于工具栏当前模型名等；`label` 为 null 保持原图标圆钮。新增 `kit/test/ui/composer_menu_slot_test.dart`（2 例）。
- **iOS 主题组件目录 + 页面模板 HIG 逐项审计修复（2027-01-01）**：
  - **导航**：修复 `Header` iOS 26 自动返回钮被无条件 `removeLast()` 删掉的既有 bug（二级页 `/gallery`、`/templates` 等现在有 44pt 玻璃返回圆钮，图标 20pt 与其它工具钮一致）；`KitSidebarButton` 在 iOS 26 改为 44×44 `LiquidGlass` 圆钮，与页头其它工具钮同层同形。
  - **页面模板（`KitListScreen` / `templates_page`）**：iOS 26 列表屏去掉与 `Header` 内部 `SafeArea` 叠加的第二段 top inset；筛选胶囊行改为撑满宽度左对齐（不再被 Column 居中）；网格视图补 `bottomInset + 104` 底部安全区，最后一行不再被 FAB / Home Indicator 遮住；页面去掉外层重复的 80pt 底部留白与 `AboveFloatingTabBarFabLocation`（模板页压在根导航无底栏）；视图切换菜单改用 `SimpleMenuButton`（iOS 26 统一圆角 20 / 同心 14 / 行高 44 / 选中勾选 / 分隔线，弃用 M3 `PopupMenuButton`）；`KitSearchBar` 新增 `autofocus`，模板页点放大镜直接聚焦并把「取消」移到搜索填充框外右侧（HIG Search fields）。
  - **组件目录（`gallery_page` / `gallery_feedback_section`）**：去掉多处卡中套卡（AppCard 内嵌 SmallCard / SettingsCard / Calendar / TodayBriefCard / ToolApprovalCard），分组小标题改走 `onSurfaceVariant` 语义色并对齐 28pt 基线；`SettingsCard` 新增 `margin` 与 `dividerIndent`（默认 57）并让子项横向拉满（`EmptyHintRow` 不再居中、字段行卡片不再叠 32pt 缩进）；`FieldRow` 值改为真正靠右对齐；语言分组按钮改用本地化语言名（`KitStrings.languageName`）而非枚举名；列表行分隔线改 1 物理像素 `HairlineSeparator` 并按行文字起点缩进；底栏演示去掉标签栏旁「+」动作钮（HIG Tab bars：底栏只做导航）；菜单分组两个玻璃钮拆成两行并留间距；骨架屏左对齐；日历卡与其它卡片同宽。
  - **组件**：`PageIndicator` 横向页控改等距等大圆点（当前页实心 label 色，HIG Page controls），竖向胶囊保持兼容；`KitCheckbox` iOS 26 圆角 8→5（18pt 框上不再被削成正圆像 radio）；`SelectDropdown` iOS 26 收起态不再显示勾选（勾选只留在展开菜单）、禁用态文字/图标变暗；菜单与下拉浮层由 0.94 半透明改不透明提升面（底层文字不再透出叠字）；`TodayBriefCard` 时间列按当前字号实测宽度计算，`19:04` 不再折成两行；`AppCalendar` 相邻月份日期去掉 50% 透明度（对比度 ≥4.5:1）且选中/今天字重走 `accessibleFontWeight`；`ToolApprovalCard` 主操作 `PrimaryButton` 新增 `compact`（44pt）与其余小按钮同高（HIG Buttons：用样式不用尺寸区分主次）；`AvatarStack` 收起态重叠 25% 并加卡片底色描边，首字母不再被盖成残字。
  - 回归测试：新增 `kit/test/ui/ios_hig_audit_test.dart`（9 例）；更新 `ios26_components_hig_test.dart` 横向页控断言与 `ios26_theme_test.dart` 复选框断言。
- **体验规范批（HIG 审计对齐 + 浮层分类 + 侧边栏层级 + 键盘避让，2027-01-01）**：
  - **侧边栏入口层级**：`KitSidebarButton` 新增 `showOnSecondLevel`（默认 `false`）—— 一级页面（各分组根页）显示侧栏入口；所在导航栈可返回（二级及更深页面）时自动隐藏侧栏入口、改渲染返回按钮（`Icons.arrow_back` + 返回提示 + `Navigator.maybePop`），推挤 / 抽屉 / 常驻侧栏三种形态一致；`KitPushSidebar` 的左缘唤出条在二级页（外壳路由被盖住 `ModalRoute.isCurrent == false`，或内容里的嵌套导航可返回 `NavigationNotification.canHandlePop == true`）自动停用，左缘右滑留给返回手势；demo 三个分组根页（示例 / 对话 / 目录）统一挂侧边栏入口。新增 `kit/test/ui/sidebar_level_test.dart`（2 例）。
  - **浮层分类纠正（该是菜单的别弹窗）**：新增 `SimpleMenuAnchor`（`kit/lib/src/ui/components/menu.dart`，与 `SimpleMenuButton` 共用 `_ios26MenuStyle` 浮层样式）—— 任意触发器（如设置行）点开下拉菜单，当前项带勾选、点选即生效；iOS 26 下 `SettingsScreen` 的主题风格 / 深浅模式 / 界面语言与 demo 设置页「本地 AI 演示」的状态 / 路由策略改走菜单行（不再弹带「取消 / 确认」的 `SelectDialog`）；其它主题保持原 `SelectDialog` 流程。新增 `kit/test/ui/settings_picker_menu_test.dart`（3 例）；demo `todo_chat_page_test.dart` 的 iOS 26 切主题用例同步改菜单交互。demo 捕获预览弹窗在 iOS 26 下改走 `kitDialogShell` + `Ios26AlertButtonBar`（不再在 iOS 主题里用 M3 `AlertDialog`）。
  - **键盘避让不再二次动画（体验流畅度）**：`kitDialogShell`（iOS 26 弹窗外壳）与 `ChatComposerBar(liftForKeyboard: true)` 去掉叠加在 `MediaQuery.viewInsets` 之上的 `AnimatedPadding`（系统键盘本身已逐帧推进 inset，再叠一段 250/320ms 动画会让输入框/输入栏先冲过头再回落 —— 即「点输入时界面跳一下」），改为直接跟随 `viewInsets`；`dialog_shell.dart` 不再依赖 `motion.dart`。
  - **审计清单**：新增 `docs/EXPERIENCE_AUDIT_20270101.md`（浮层分类 / 弹窗视觉 iOS 化 / 导航与控件 / 三类体验流畅度逐项现状 vs HIG vs 改法 + 大改风险待拍板清单），同步 `docs/UNIFIED-SHELL.md`、`rules/KIT-NOTES.md`、`rules/COMPONENT_SPEC.md`。
- **侧栏专属目的地标记 `KitNavDestination.showInBottomNavigation`（2027-01-01）**：
  默认 `true`（下游零改动）；设为 `false` 的目的地只在侧栏（宽屏 / 推挤 / 抽屉）
  出现，窄屏底栏按标记过滤且点击回调映射回 `destinations` 原始索引；当前页是该
  侧栏专属项时底栏保持可见但不高亮任何一项（`AppBottomNavigation.selectedIndex`
  传 `-1`，iOS 26 不画选中泡、其它主题隐藏选中指示条；过滤后不足 2 项时不挂底栏）。
  测试：kit `adaptive_shell_test.dart` 新增 5 例。
- **修复 iOS 26 页面转场旧页残留（2026-12-31）**：新增 `KitPageBackdrop`
  （`kit/lib/src/ui/components/page_backdrop.dart`，与 `KitAppShell` / `Ios26AppShell` 同源的
  路由页不透明底衬）；`Ios26PageTransitionsBuilder` 时长由 Cupertino 默认 500ms 改为
  `Ios26Motion.standard`（320ms），旧页改 28% 视差后退（`Ios26Motion.smooth`），
  减动效改 150ms 无位移溶解且保留左缘右滑返回；demo `route_transition.dart` iOS 26 分支改为
  新页不透明整屏右滑推入 + 旧页视差后退（不再透明淡入、不再从新页缝隙透出旧页/旧玻璃层），
  其它主题旧页在退场段（前 30% ≈ 90ms）淡出；`CustomTransitionPage` / `kitPageRoute` 时长统一走
  `routeTransitionDuration`。测试：kit 新增 `ios26_page_transition_test.dart`（5 例）、
  demo 新增 `route_transition_test.dart`（7 例）。
- **新增通用选区横排菜单 `KitSelectionMenu`（2026-12-31）**：系统选字后的小横排
  胶囊玻璃菜单组件（`kit/lib/src/ui/rich/kit_selection_menu.dart`），`LiquidGlass`
  regular 材质、44pt 触控高度、17pt 字号、项间发丝分隔线；用 Flutter
  `TextSelectionToolbar` 锚点定位（选区上方优先，空间不足自动翻到下方）；
  `KitSelectionMenuItem` 由调用方传文案与回调（禁用项变灰且不可点）。底座
  `AnnotatableRichText` 的系统选区菜单改用该组件（标注提问 / 高亮 / 复制），
  新增通用文案 `selectionMenuCopyAction`（四语言）。
- **demo 首个 TestFlight 构建准备（2026-12-31）**：`apps/demo` 版本定为 `1.0.0+1`
  （`pubspec.yaml` + `demoAppVersion` 同步，新增版本台账 `apps/demo/RELEASE_LEDGER.md`）；
  iOS bundle id 与 Android applicationId/namespace 统一为
  `com.awesomeintelligence.basekit`（含 MainActivity 包路径、计费包名、备份 appId、
  地图 UA、通知 appUserModelId），系统显示名改为 Amazing-APP-Base；
  新增 `ios/Runner/PrivacyInfo.xcprivacy` 并接入 Runner target（自有代码不追踪、
  不收集、未用 Required Reason API，如实为空）；
  `Info.plist` 声明 `ITSAppUsesNonExemptEncryption=false`（只用系统 HTTPS）；
  公司 logo 图标生成脚本 `apps/demo/tool/generate_app_icons.py`
  （iOS 15 个尺寸 + Android 5 个密度，无 alpha）。

### 新增（向后兼容）
- **模型供应商扩展：国内五家 + 自定义端点 + 多凭据 + 连接测试（2026-12-31）**：
  - **kit-agent 预设目录**（`provider_catalog.dart`）：`ProviderModelPreset`（模型 ID + 显示名 + 上下文长度）；
    `ProviderAuthMethod`（bearer / x-api-key / x-goog-api-key）、`apiKeyEnvVar`、`docsUrl`、`note`；
    国内五家（DeepSeek / MiniMax / 通义千问 / 智谱 GLM / Kimi）模型目录按 2026-12-31 官方文档核实，
    国际三家上下文留 `null`（UI 显示「待核实」，不编造）；`models` / `defaultModel` 保留兼容。
  - **多凭据与连接测试**（`secure_key_store.dart` / `ai_connection_test.dart` / `ai_provider_settings.dart`）：
    `SecureKeyStore` 契约 + `MemorySecureKeyStore` + `maskApiKey`；`HttpAiConnectionTester`（OpenAI 兼容 /
    Anthropic / Gemini / Responses 最小请求，状态分类 + 脱敏 + 超时）+ `FakeAiConnectionTester`；
    `AiProviderSettingsController`（每供应商独立 key 槽位、选择持久化、自定义端点手填、连接测试
    状态机、`buildRuntimeConfig()`）。
  - **kit 组件**（`ai_providers.dart` / `ai_provider_settings_panel.dart` / `kit_strings_ai_providers.dart`）：
    `AiProviderSelector` / `AiModelCatalog` / 选择弹窗 / `AiApiKeyField` / `AiConnectionStatusRow` /
    `AiConnectionTestButton` / `AiProviderSettingsPanel`；四语言文案 43 条，双配色走 tokens。
  - **demo**：设置页 AI 分组新增「模型供应商」行（本地 AI 分组紧随其后对齐），新增
    `/settings/ai-providers` 演示页；`DemoStrings` 四语言加演示提示。测试：kit 788 → 804、
    kit-agent 114 → 138、apps/demo 205 → 209。文档 `docs/AI_PROVIDERS.md` + CLAUDE.md 阅读表。
- **统一应用外壳入口 `KitShell` + Trace 形态侧边栏（2026-12-29）**：
  - **统一入口**（`kit/lib/src/ui/shell/kit_shell.dart`）：`KitShell(settings, themeOptions, appStrings, navigation: KitShellNavigation(...))` 一次声明主题层 + 导航层，底座内部组装 `KitAppShell` + `KitAdaptiveShell`；侧边栏默认可见可开（窄屏 `narrowSidebarMode` 默认 `KitNarrowSidebarMode.push`，关闭需显式声明 `none`）；路由 app 传 `routerConfig` 并在分支里挂 `KitShellRoute`（只绑分支索引，导航配置仍在入口一处声明）。旧两层入口 `KitAppShell` / `KitAdaptiveShell` 保留兼容。
  - **`KitShellScope` / `KitSidebarButton`**（`kit_shell_scope.dart`）：外壳自动向内容区下发侧边栏开关能力，页头入口一行接入（对齐 Trace `SidebarLeadingButton`），独立渲染无作用域时渲染为空。
  - **Trace 同款侧边栏**（`kit_sidebar.dart` / `kit_sidebar_profile.dart`）：inset-grouped 分组卡 + section 标题（大写变换）+ 29pt 圆角图标砖（r=7）+ 标题 + 行尾计数（`badgeCount` / 新增 `trailingLabel`）+ 强调色选中态（tint + 加粗 + `Semantics(selected)`）；`KitSidebarProfile` 资料行（48pt 头像 + 名称/说明 + 可选 chevron）；折叠窄 Rail 兼容保留。颜色/圆角/分隔线/间距全走 `KitTheme` token（system/mono 双配色自动一致，无 palette 分支）。
  - **侧边栏底部栏**（`kit_sidebar_bottom_bar.dart`）：`KitSidebarBottomBar` 设置圆钮 + 搜索胶囊 + 新建圆钮三槽位（回调为 null 即隐藏；48pt ≥ HIG 44pt 触控目标），iOS 26 走 `LiquidGlass`（降低透明度/增强对比度/透明度档位自动回退），其它主题回退 `surfaceContainerHigh`；`KitSidebarSearch` / `KitSidebarSearchController` / `KitSidebarSearchPage` 提供 Trace 形态全屏搜索壳（底栏原地，胶囊变自动聚焦输入框 + 清除 ×，右侧圆钮变 × 关闭，内容由下游 `builder(context, query)` 注入）。
  - **开合手势与动效**（`kit_push_sidebar.dart` / `kit_adaptive_shell.dart`）：推挤式左缘 24pt 窄带右拖 1:1 跟手 + 速度预测落点（排除页头区域 `safeAreaTop+56`），侧栏/露出区域左拖 1:0 跟手关闭，点露出区域关闭；弹簧曲线改用 `Ios26Motion.snappy`（≈ Trace `interactiveSpring(response: 0.34, dampingFraction: 0.86)`）；覆盖式 `drawer` 用无圆角无投影 `Drawer` 并共用 `KitSidebar`；推挤打开时系统返回键先收侧栏；`KitAdaptiveShell` 新增 `sidebarBottomBar` / `showBottomNavigation`；`KitAppShell` 新增 `contentWrapper` 与 eInk 纸纹底（页面 Scaffold 统一透明）。
  - **文案**（`kit_strings_sidebar.dart` 扩展）：`navSidebar` / `sidebarNew` 四语言（简中/繁中/英/日）。
  - **门禁 R11**（`scripts/checks/layer_guard.py`）：`shell-missing-navigation` —— app 只接主题层 `KitAppShell` 未接导航层时提示漏接侧边栏；默认 warn（退出码 0），`LAYER_GUARD_SHELL_MODE=error` 或 `--shell-mode error` 升级失败，`off` 关闭；夹具 `kit/test/architecture/shell_guard_test.dart`。
  - **demo 迁移**：`apps/demo/lib/main.dart` 改用 `KitShell` + `KitShellNavigation`（`DemoStrings` 新增导航/搜索文案四语言；`KitSidebarProfile` 顶部、底部栏三槽位 + `DemoSearchResults` 搜索内容注入），`home_shell.dart` 退化为 `KitShellRoute` 绑定，示例页入口改 `KitSidebarButton`；`i18n-guard-whitelist.tsv` 移除已迁移的 `home_shell.dart` 行。文档见 `docs/UNIFIED-SHELL.md`。
- **底座多语言补全（2026-12-29，ADR-0009 补记）**：
  - **app 自有文案机制**（`kit/lib/src/i18n/app_strings.dart`）：`AppStrings` 抽象基类约定 + `AppStringsScope` 泛型注入（`AppStringsScope.of<T>(context)` / `maybeOf<T>`，缺作用域抛带说明的 `FlutterError`）；`KitAppShell` 新增可选 `appStrings: AppStrings Function(AppLanguage)` 参数（按实际生效语言注入，不传行为不变）。不复用 `KitStringsScope` 的理由见 `docs/I18N.md`。demo 新增 `apps/demo/lib/i18n/demo_strings.dart`（`DemoStrings` 四语言、繁中继承简中），目录页 `/catalog` 整体迁移作样板；`apps/demo/test/catalog_i18n_test.dart` 3 测（四语言渲染 + 运行时切语言）。
  - **格式 helper（纯 Dart，`package:kit/kit.dart`，不引 intl）**：`KitNumberFormat`（千分位 / 小数位按语言、分隔符可覆盖、NaN/∞ 安全）、`KitCurrency` / `KitCurrencyFormat`（符号前置/后置 + 空格 + 币种小数位、默认币种按语言、负数负号最前）、`KitRelativeTime`（刚刚/分钟/小时/天、未来镜像、超过 `maxDays` 回落 `KitDateFormat.shortDate`）、`KitPluralRules` / `KitPluralCategory`（en one/other，zh / zh-Hant / ja 仅 other）；`kit/test/format/kit_format_helpers_test.dart` 单测。
  - **文案门禁 R10**（`scripts/checks/layer_guard.py` `hardcoded-zh`）：扫 `apps/*/lib` 字符串字面量里的汉字；注释 / 日志 / 断言 / 异常信息 / 测试目录 / `lib/i18n/` 文案定义豁免；`// i18n:allow: 理由` 行级豁免；`scripts/checks/i18n-guard-whitelist.tsv` 逐文件白名单可带 `max=N` 冻结存量基线（新增即红、只减不增）；`--i18n-inventory` 导出清单。demo 存量 27 文件 565 行登记白名单（按批次迁移，清单见 `docs/I18N.md`）；`kit/test/architecture/i18n_guard_test.dart` 10 例夹具。
  - **文档**：新增 `docs/I18N.md`（app 文案、加语言、格式 helper、门禁与迁移批次、RTL 核查）；`docs/LAYER-GUARD.md`（R10 规则 + 白名单表）、`CLAUDE.md`（阅读表 + 硬约束）、ADR-0009 补记、`rules/KIT-NOTES.md`、`rules/CLAUDE.template.md`、`ARCHITECTURE.md`、`docs/README.md` 同步。
- **DayGet 对底座的 iOS 化诉求 A–G 回流（2026-12-29）**：
  - **A `AnnotatableRichText`**（`kit/lib/src/ui/rich/annotatable_rich_text.dart`）：连续富文本文档整段一个 `SelectableText.rich`，块/行内样式共用 `plainText` 坐标；圆角荧光高亮用 `CustomPainter` 按 `TextPainter.getBoxesForSelection(includeLineSpacingMiddle)` 逐行贴合行高绘制（不压字、不用灰矩形），颜色取 `tokens.ios26Surfaces.highlight / highlightPending`（system 荧光黄 / mono 中性灰，明暗自动适配）；选区停稳 450ms 回调 + 系统菜单「标注提问 / 高亮」备用入口；下方徽章行（`AnnotationBadgeChip`，圆底数字组件替代 ① 字符）+ 就近展开（`AnnotationExpansionPanel`，引用线 + 问题 + 回答 + 删除，不套卡）。
  - **B 连续文档与标注模型（纯 Dart，`package:kit/kit.dart`）**：`RichDocument` / `RichDocumentBlock` / `RichBlockParser` / `RichContentBlock` / `RichBlockType` / `RichInlineStyle` / `RichInlineStyleRange`（含 JSON 往返）；`TextAnnotation` / `AnnotationAnswer` / `AnnotationRange` / `AnnotationState` / `AnnotationAnchor`（偏移校验 → 上下文消歧 → 歧义 orphan）/ `AnnotationMigration`（旧块模型迁移，兼容旧键 `messageId`）/ `circledNumber`。
  - **C 多标注批问契约与复习列表**：纯 Dart `BatchQuestionContract`（候选筛选 / 提示词组装 / JSON 与编号纯文本回退解析 / 缺条多余计数）与 `BatchParseResult`；kit_ui `AnnotationReviewList` / `AnnotationReviewItem` / `AnnotationJumpTarget`（inset-grouped 分组卡 + 发丝分隔线 + 失配项不可跳）、`BatchQuestionBar`、`AnnotationNumberBadge`、`AnnotationBadgeChip`。
  - **D iOS 26 表面层级 token 与组件**：`Ios26Surfaces`（`pageBackground` / `cardBackground` / `nestedBackground` / `separator` / `opaqueSeparator` / `fill` / `highlight` / `highlightPending` / `glassBarTint` / `glassBarSolid` / `glassBarBorder`，按色板 × 明暗 × 增强对比度解析）挂到 `ThemeTokens.ios26Surfaces`；组件 `SurfacePanel` / `GroupedSection`（禁止卡中套卡，嵌套自动退化平铺）/ `HairlineSeparator`（1 物理像素）/ `QuoteIndent` / `GlassFloatingBar`；`AppCard` 改读 `cardBackground`。
  - **E 字阶与排版 token**：`Ios26TextStyle` 11 档（HIG iOS 默认表：Large Title 34/41 … Caption 2 11/13，含 M3 槽位缺的 Callout 16/21、Caption 1 12/16；字号 / leading / tracking / 常规与强调字重逐项对齐官方表）+ `ios26TypeStyle(style, emphasized, boldText, color)`；`KitTypography` 段距 token（`paragraphSpacing` / `headingSpacing` / `listItemSpacing` / `codeBlockPadding`，iOS 26 走 8pt 网格）挂到 `ThemeTokens.typography`。
  - **F 统一 SF 风格语义图标集**：`KitSymbols`（33 个语义名：attach / bookmark / lightbulb / handTap / mic / send / checkCircle / document / list …）、`KitIcon`、`KitIconSize`（13 / 17 / 22 / 28 四档对齐 HIG 字阶）；重新生成 `KitSfSymbols.ttf` 补齐 paperclip / bookmark / bookmark.fill / lightbulb / hand.tap / doc.text / list.bullet.rectangle / note.text / pin 等字形，全部统一 Medium 比例线宽；下游只选名不构造 `IconData`。
  - **G 聊天输入栏与空状态**：`ChatComposerBar`（iOS 26 玻璃胶囊 `ComposerField` + 发送圆钮随输入/忙碌变色禁用 + 语音入口 + 16pt 忙碌转圈 + 可选键盘上推；`ComposerField` 新增 `inlineSend` / `enabled` / `showMic`）与 `EmptyStateView`（图标圆底 + 标题 + 副标题 + 主/次行动）。
  - **门禁**：`scripts/checks/layer_guard.py` 新增 R8 `ui-raw-icon`（下游不得构造 `IconData` 自画图标）与 R9 `ui-raw-surface`（`Container` / `Material` / `BoxDecoration` 等 `color:` 不得直写 `Color(...)` / `Colors.xxx`，`Colors.transparent` 放行）；豁免同 R5 `// ui:allow-raw: 理由`；`kit/test/architecture/ui_guard_test.dart` 新增 5 例负/正例夹具。demo `onboarding/demo_onboarding.dart` 图标插画底登记理由。
  - **demo**：新增 `/rich-demo` 同场景页（`apps/demo/lib/showcase/rich_demo_page.dart`，目录页入口）：富文本 + 荧光高亮 + 徽章 + 就近展开 + 批问按钮 + 复习列表 + 输入栏 + 空状态切换；`apps/demo/test/rich_demo_page_test.dart` 2 例。
  - 详细说明见 `docs/IOS26_RICH_TEXT_AND_SURFACES.md`。

- **iOS 26 双配色：正常彩色版 + 简约黑白版（2026-12-29）**：
  - `ThemeOptions` 新增 `iosPalette: IosPalette.system | mono`（默认 `system`，现有 app 零感知；下游入口声明一行即可切换）。不新增 `ThemeStyle`、不复制组件：几何 / 圆角 / 玻璃 / 动效 / 排版全部共用，差异只在颜色 token 层。
  - `kit/lib/src/theme/ios26_palette.dart` 新增 `IosPalette`、`Ios26Chrome`（设置砖/符号、开关、角标、状态色、壁纸色调等 iOS 专属镀铬色）与 mono 四态色板（ColorScheme / Extras / ExtendedColors / 标签色）；`ios26ThemeTokens` / `tokensFor` / `KitAppShell` / `KitApp` / `AppTheme` / `KitAppShell`(demo) 全链路透传 palette。
  - mono 设计：黑砖白符号（深色反转白砖黑符号）、黑开关（深色白轨黑钮）、黑主按钮、灰阶标签/角标/壁纸；**最小语义**——危险/错误保留系统红，成功/警告转灰阶，靠图标 + 文案 + 读屏标签区分（HIG Color）。
  - 组件零调色板分支：`AppSettingsIcon` / `ToggleRow` / `AppNotice` / `ActionToast` / `Ios26AlertButtonBar` / 菜单 / `AppBottomNavigation` 角标 / `LiquidGlassBackdrop` 壁纸 / 输入填充全部改读 `tokens.ios26Chrome` 或既有 token 槽；`kit/test/theme/ios26_palette_test.dart` 新增对比度、复用、默认兼容与守卫测试（扫组件禁止 `IosPalette`/`iosPalette`/`Ios26Colors`）。
  - demo 主题选项页新增「简约黑白 iOS 配色」开关实时预览；`docs/THEME_OPTIONS.md` 补 `iosPalette` 开关与双配色差异表。
- **DayGet V1 回流优化批（2026-12-29）**：
  - **kit-agent 对话历史**：`AgentSession.send(input, {history})` 新增可选 `history`（`AgentTurn.user/assistant`，纯文本轮次）；本地 `DartAgentRuntime` / `FakeAgentRuntime` 同一 session 自动累积已完成轮次，网关在无 `sessionId`（新会话 / 重启恢复）时随请求发送 `history`（backend `invokeSkill` 接受并格式化进 prompt）；旧调用 `send(input)` 不变。新增 `agent_history.dart`（`AgentTurn` / `chatHistoryTurns(ChatLog 消息)` / `normalizeAgentHistory`：过滤 System/Error、去掉开头孤立助手、合并相邻同角色）；demo 与 chat-demo 发消息前把 `ChatLog.completedMessages` 转历史传入，重启后也能续上下文。
  - **AI 接入胶水进 kit-agent**：demo 原先自带的同意持久化与可用性控制器抽为公开 `AiConsentStore` / `AiConsentController` / `AiAvailabilityController`（`kit-agent/lib/src/ai_controllers.dart`，纯 Dart、无 Flutter 依赖，存储用 `read`/`write` 回调注入，形状同 kit `StorageBackend`；`addListener`/`removeListener` 与 ChangeNotifier 同形）。demo 删除 `apps/demo/lib/ai/` 重复实现，改为直接用底座控制器（落盘键 `aiConsentGiven` / `aiDisabled` 不变）。
  - **文件选择 / 文档导入契约（只做接缝）**：`kit/lib/src/import/document_import.dart` 新增 `DocumentFile`（元数据 + `effectiveExtension`）、`DocumentParseResult`、`DocumentImportErrorKind` / `DocumentImportException`、`DocumentPicker` 与 `DocumentParser` 接口（文档注释含 txt/md 实现示例与后续 PDF 接入方式）；**不引 PDF 等新依赖**，解析器实现归下游。
  - **ChatLog 稳定 id 与块 / 标注字段**：`ChatMessage` 新增稳定 `id`（自动生成、落盘保留；`AssistantChatMessage.withId` 供恢复用）、`blocks`（`ChatBlock` + `ChatInlineStyleRange`）、`annotations`（`ChatAnnotation` 含 `messageId`/`blockId`/`start`/`end`/`quote`/`prefix`/`suffix`/`question`/`answerId`/`state`）、`answers`（`ChatAnnotationAnswer`）与 `extraFields` 未知字段透传；旧落盘格式（无 id / blocks / annotations）照常读，缺 id 补生成、缺字段给默认空列表，重复/空 id 自动重生成、坏块坏标注跳过；格式版本仍为 1。
  - **KitStrings 通用文案**：新增 `kit_strings_ai.dart`（`KitStringsAiExtra` 扩展）补齐 AI 同意、对话、标注、批问、文档导入的中/繁/英/日文案（`aiConsentTitle/Message/Agree/Deny`、`chat*`、`annotation*`、`batchQuestion*`、`documentImport*` + `documentImportErrorMessage(DocumentImportErrorKind)`）；demo AI 同意弹窗改用文案条目。
  - **`ThemeOptions` accent 浅/深双色**：新增可选 `accentColorDark`（默认 `null` 沿用 `accentColor`，旧单色声明向后兼容）；浅色用 `accentColor`、深色优先 `accentColorDark`（`effectiveAccentColor(isDark:)`，`applyToTokens` 与 `themedAccentTextColor` 同步）；`copyWith` 支持哨兵清空。依据 HIG Color「自定义颜色应提供浅/深两套变体」；主题门禁 / layer_guard 未放宽。

- **批次 E2：数据格式跨端契约（2026-12-29）**：
  - 契约文档 `docs/DATA-FORMAT-CONTRACT.md`：CRLF/BOM/转义、未知字段保留透传、私有字段统一 `_` 前缀另一端忽略不丢、旧版本迁移一次性导出留标记旧库不删、恢复前自动备份；未实现项单列遗留。
  - 读入规范化：`JsonCodec` / `MarkdownCodec` / `BackupService.parse` 容忍 BOM 与 CRLF/CR，写回统一无 BOM + LF；新增 `kit/lib/src/storage/data_format.dart`（`normalizeDataText` / `isPrivateField` / `mergePreservingUnknownFields`）。
  - 未知 / 私有字段透传：`Todo` / `AppNotification` 增加 `extraFields`，完成 / 改期 / 删除撤销 / 通知已读 / demo 备份往返均保留；`BackupEnvelope` 保留未知顶层字段与未知数据域。
  - 恢复前自动备份：`BackupService` 在 `restore` 前导出当前数据到 `lastAutoBackupJson` 并调用 `autoBackupSaver`（失败则中止恢复）；demo 落到 `AppStorage.preRestoreBackup`（`pre-restore-backup.json`）。
  - 旧版本迁移：新增 `LegacyDataMigration` / `MigrationMarker` + `FileEntityStore.readLegacyEntities`（一次性导出、写标记、旧库不删）。
  - 小程序端新增 `logic/data_format.js` 与 `test/data_format.test.js`；Dart 两端新增往返测试覆盖 CRLF/BOM/转义/未知/私有/迁移标记/恢复前备份。

- **批次 E1：UI 范式 + 源码扫描门禁（2026-12-29）**：
  - 字段行范式：新增 `FieldRow` / `FieldGroup`（`kit/lib/src/ui/components/field_row.dart`）——名称次级色 `onSurfaceVariant`、值正常色 `onSurface`，分组标题只分组不承载值，大字号自动上下排；demo Dev tools 与组件目录接入，主题风格/界面语言统一走 `KitStrings` 名称口径。
  - 空状态两级：新增 `EmptyState`（整页原生控件式，去掉 100pt tint 圆底大图标，`IllustratedEmptyState` 保留为兼容入口）与 `EmptyHintRow`（分组一行次级提示）；`EmptyStates.noFilterResults()` 与 `noSearchResults()` 文案分开并进 `KitStrings` 四语言；`KitListScreen` 新增 `noFilterResultsState`，按搜索/筛选分流；模板/示例/提醒/组件目录接入。
  - 源码门禁（`scripts/checks/layer_guard.py` R5–R7）：Material 原语须带理由的 `// ui:allow-raw` 豁免、整页底色只许既定 token、已删除的 Mono/Notion/MacOS token 不许复活；demo 现有直用原语逐处标注理由；新增负例测试 `kit/test/architecture/ui_guard_test.dart` 与范式测试 `kit/test/ui/ui_patterns_test.dart`，故意违规会被拦。

- **主题门禁（`layer_guard` 规则 4）：下游只能用底座主题，不准自定义主题**（2026-12-29，用户硬规则）：
  - `scripts/checks/layer_guard.py` 新增 `check_app_themes`，扫 `apps/*/lib`：拦截 `theme-custom-tokens`（`ThemeTokens(` / `themeTokens(` / 自造 `ColorScheme`·`ExtendedColors`·`ColorSchemeExtras`·`KitShapes` / 继承 `ThemeTokens`）、`theme-bypass`（直接 `ThemeData(` / `kitThemeData(` / `tokensFor(` / `*ThemeTokens(` / `Theme.of(context).copyWith(`）、`theme-style`（`themeStyle: null`、空 `themeStyles: {}`、自造 `ThemeStyle`）。`Theme.of(context)` / `KitTheme.of(context)` 读取与 tokens 公开字段布局不算违规。
  - 接入 `ci.sh verify`（`scripts/checks/layer_guard.sh` 自动发现）与常规测试（`kit/test/architecture/layer_guard_test.dart`）。
  - 例外逐文件登记 `scripts/checks/theme-guard-whitelist.tsv`（路径/规则 id/理由，默认无白名单）；底座 demo 仅 `theme-bypass` 白名单 `apps/demo/lib/theme/ios26_app_shell.dart`、`ios26_theme.dart`（多主题演示，仅转调底座预设）。规则与例外流程同步 `CLAUDE.md`、`docs/THEME_OPTIONS.md`、`docs/LAYER-GUARD.md`、`rules/CLAUDE.template.md`、`rules/KIT-NOTES.md`、`README.md`。
- **设置行右侧值 `AppSettingsRow.value` 与 `Header.glassBackdrop`**（2026-12-29，纯新增可选参数，不破坏现有调用）：
  - `AppSettingsRow.value`：新版 iOS 系统设置单行结构——标题 + 右侧同行灰色状态值 + chevron；`subtitle` 仍保留，仅在确有说明必要（如无障碍说明）时使用。demo 设置页各状态行（主题风格/深浅模式/界面语言/导出备份）已改用它，主设置页行高统一到单行 52pt。
  - `Header.glassBackdrop`：iOS 26 滚动后内联标题态的功能层导航玻璃底衬（状态栏 + 56pt 栏高轻度模糊 + 底雾渐隐，降低透明度/关玻璃时退回不透明底色）；SettingsScreen / ThemeOptionsPage / 示例页 / 目录页 / 模板页已接入，修复内联标题与滚动内容重叠。
  - iOS 26 控件视觉第三批（对齐用户参考图）：`AppSettingsIcon` 由中性灰砖改回**近黑砖 + 语义彩色符号**（浅 `#1C1C1E` / 深 `#000000`，`settingsIconHue` 语义映射，符号对砖底 ≥3:1）；`ToggleRow` 开关按实测改为 63×28 胶囊轨道（关闭态系统灰 3 `#C7C7CC`/`#48484A`、开启系统绿）+ 36×25 白色胶囊旋钮（内缩 1.5pt、投影极轻）。
- **Demo 地图示例改用 `flutter_map`（OpenStreetMap 瓦片，免 Key / 免原生 SDK）**（2026-12-27，替代原腾讯地图方案）：
  - `apps/demo/lib/map/`：`flutter_map` 渲染底图（OSM 普通图 / Esri 卫星图）与点位覆盖物，保留联网同意门槛、相机控制（放大 / 缩小 / 回到中心 / 选点聚焦）与目录页 `/map` 入口；Android / iOS / Web / 桌面通用；配套 `apps/demo/test/map/map_page_test.dart` 与 Android 网络权限。
  - iOS 工程迁到纯 Swift Package Manager：移除 `flutter_tencent_map` 与 `Tencent-MapSDK` 后所有插件都走 SwiftPM，`pod deintegrate` 清掉 CocoaPods 集成，删除 `Podfile` / `Podfile.lock`，`Runner.xcworkspace` 只保留 `Runner.xcodeproj`；`docs/ENVIRONMENT.md` 同步去掉 CocoaPods 前置要求与相关故障条目。
- **组件目录 iOS 26/27 HIG 第三轮补齐的可选参数**（2026-12-26，纯新增不破坏现有调用）：
  - `LiquidGlassTintLevel`（`clear` / `regular` / `tinted`）：对接 iOS 27「设置 → Liquid Glass」超透明 ↔ 完全着色滑块；`KitTheme.glassTintLevel`、`AppTheme.glassTintLevel`、`KitApp.glassTintLevel`、`KitAppShell.glassTintLevel` 均可传入（默认 `regular`），所有玻璃组件统一按档位调整染色与漫射强度。
  - `reduceBrightness`：对接 iOS 26.4「减少明亮效果」，同上四个入口均可传入（默认 `false`，增强对比度自动联动），收敛镜面高光与按压亮度闪动。
  - `SimpleMenuItem.enabled`（默认 `true`）：对接 HIG Menus「下拉菜单不可用项要显示并变暗」，传 `false` 时菜单行变暗且不可点。

### 优化
- **颜色体系对齐 Apple HIG「Color / Dark Mode / Accessibility」（iOS 26/27）**（2026-12-27，仅 iOS 26 分支生效，纯新增 API 向后兼容）：
  1. **四态系统色与语义层级**：`Ios26Colors` 补齐分组背景三级、前景四级（`tertiaryLabel` / `quaternaryLabel` / `placeholderText` / `opaqueSeparator` / `link`）、Apple 12 系统色 + 灰阶的「浅 / 深 × 默认 / 增强对比度」变体（`Ios26SystemHue` + `Ios26Colors.adaptive`），以及 `destructiveText` / `neutralCapsule` / `elevatedSurface` / `successAccent` / `warningAccent` / `selectedBlue` / `badgeRed` / `badgeForeground` 语义解析。
  2. **对比度达标**：修正四态标签色板（原浅色 `clay` / `slate` / `rose` / `neutral` 与深色 `mauve` / `rose` 低于 4.5:1）并新增高对比标签色板；设置图标彩色徽章改为四态解析（原浅色绿/橙/青/黄/薄荷/灰2 对白卡低于 3:1）；状态提示、`ActionToast`、菜单破坏性项、alert 胶囊、弹窗提升面、底栏选中蓝与角标、Snackbar / Switch / Checkbox 全部接入四态；增强对比度下 prominent 按钮与角标数字均 ≥4.5:1。
  3. **高对比度联动**：`ThemeTokens.highContrast` 与新增 `Ios26KitThemeScope` 让 `KitApp` 内 `MediaQuery.highContrast` 实时驱动 `KitTheme` 色板，消除 Material 控件与 Kit 组件的高对比割裂。
  4. **回归测试与文档**：新增 `kit/test/theme/ios26_color_hig_test.dart`（11 例），同步 `rules/COMPONENT_SPEC.md` §2 / §13。
- **动效体系对齐 Apple HIG「Motion」与 Liquid Glass（iOS 26/27）**（2026-12-26，仅 iOS 26 分支生效）：
  1. **Apple 弹簧令牌**：`theme/motion.dart` 新增 `Ios26Motion`（`press` 110ms / `quick` 180ms / `standard` 320ms / `morph` 420ms / `dissolve` 150ms）与基于 `SpringDescription.withDurationAndBounce`（与 SwiftUI `spring(duration:bounce:)` 等价）的 `snappy` / `morphCurve` / `interactive` 弹簧曲线；新增 `ios26MotionDuration` / `ios26Spring` / `ios26ReducedDissolveDuration`，`motionCurve` 收敛为 Apple smooth 等效曲线（兼容旧名 `kLiquidGlassSpringCurve`）。
  2. **Liquid Glass 与形变**：`LiquidGlass` 按压改为 110ms 跟手轻缩放（0.97）且不再整体 alpha 变淡（保持折射光学完整性）；标签栏选中泡走 `morph` 弹簧且可中断；开关旋钮用 `snappy` 弹簧、轨道颜色用单调 `smooth`；`ActionToast` 退场期 `IgnorePointer` 不拦截点击，并自监听 center 保证退场动画可靠触发。
  3. **全组件节奏统一与减动效分层**：按压、日历翻页、进度、弹窗、骨架屏（iOS 26 幅度收敛至 1.0 ↔ 0.72）、引导页、侧栏、回顶滚动统一走 Apple 档位；iOS 26 减动效下承载信息的状态变化改为 150ms 无位移溶解（Apple Reduced Motion 评估标准），其它主题行为不变。
  4. **回归测试**：新增 `kit/test/theme/ios26_motion_hig_test.dart`（11 个用例），同步 `rules/COMPONENT_SPEC.md` §11.6。
- **组件目录（`kit/lib/src/ui/components/`）iOS 26/27 HIG 第四轮逐元素收尾**（2026-12-26，iOS 分支精准生效）：
  1. **按压反馈与水波纹清零**：`KitTheme` 新增 `ios26PressHighlightColor(context, prominent:)` 统一系统按压高亮；所有 iOS 26 分支的可点控件（含 `SmallSecondaryButton` / `TagText` / `KitFilterChip` / `ToggleRow` / `AddListItem` / `TodayBriefCard` / `Header` 标题与按钮组 / `Calendar` / `SelectDialog` / `ExpandedAvatarRow` / `ComposerField` 发送钮 / `Ios26AlertButtonBar`）关闭 Material 水波纹、保留按压态；`Ios26AlertButtonBar` 主按钮的白色按压高亮在 iOS 26.4「减少明亮效果」下收敛为中性高亮。
  2. **触控热区与自定义按钮**：可点击 `LiquidGlass` 保底 44×44pt 热区；`ComposerField` 发送钮改 `Material + InkWell` 补按压态（读屏双击与普通点击均只触发一次）。
  3. **菜单与标签栏（HIG Menus / Tab bars）**：`SimpleMenuButton` 支持不可用项变暗、子菜单限一层；`SelectDropdown` 浮层材质与菜单一致；`AppBottomNavigation` 在 iOS 26 下忽略 `alwaysFilled`，一律渲染带文字标签的普通导航目的地。
  4. **动效 token 与回归测试**：`Skeleton._PulseBox` / `LoadingOverlay` 时长与曲线统一走 `motionDuration` / `motionCurve`；新增 `kit/test/theme/ios26_hig_round4_test.dart`（8 个用例）锁定上述规范。
- **组件目录（`kit/lib/src/ui/components/`）全量对齐 iOS 26/27 最新 HIG（第三轮，iOS 26 分支精准生效）**（2026-12-26）：
  1. **Liquid Glass 演进（WWDC26 / iOS 27）**：`LiquidGlass` 提升下层复杂内容漫射（饱和重映射 + 模糊）、加深外缘并增加底部暗边、提亮镜面高光；`ScrollEdgeEffect` 加强顶部边缘雾度与漫射；`VibrancyBackdrop` 在 iOS 26 下改用干净系统分组灰底与中性柔光，避免彩色容器色污染玻璃折射；`ActionToast` / 浮动 `AppNotice` 补环境投影。
  2. **深色系统色与对比度**：`AppSettingsIcon` 补深色模式系统色板（如 `blueDark` / `redDark`），符号优先原生白、对比不足 3:1（亮橙/亮绿）时自动换黑；`AppListItem` 优先级徽章浅底数字自动加深至 ≥4.5:1；`SelectDropdown` 选中勾与 `AppSettingsRow` 配色走可读强调色。
  3. **内容层与列表类组件**：`AppSettingsRow` / `AppIconTile` / `AppCard` / `AppListItem` / `AppNotificationList` 在 iOS 26 关闭水波纹、改系统按压高亮并补齐 44pt 热区与 button 语义；`AppListItem` 进度条统一走 `LinearProgressBar`（6pt / 3pt 圆角、走减动效 token）；`AppNotificationList` 分隔线改 0.5pt 缩进 37pt 对齐标题、标题单行省略；`SelectDropdown` 修复未选中时 hint 重复绘制、菜单项 ≥44pt 且勾选移至标题左侧并带 `selected` 语义；`UpdateDialog` / `UpdateRequiredPage` / `UpdateBanner` 图标走 SF 符号映射与连续圆角，并补 `liveRegion` 实时播报；`IllustratedEmptyState` / `StatItem` / `StatusMark` / `PaperTexture` 等装饰元素排除读屏语义。
  4. **回归测试**：新增 `kit/test/theme/ios27_components_hig_test.dart`（12 个用例），锁定透明度滑块三档、减少明亮效果、深色系统色对比、热区与按压态、下拉菜单、列表分隔线与无障碍语义。
- **组件目录（`kit/lib/src/ui/components/`）按 Apple 最新 HIG 逐项收尾（iOS 26 分支精准生效）**（2026-12-26）：
  1. **搜索体验（WWDC26 Session 292 / HIG Search fields）**：`KitSearchBar` 材质由位置决定——内联在内容区（`inToolbar: false`）改用标准灰填充圆角矩形（`fillLight`/`fillDark` + 12pt 圆角）**不再套玻璃**，工具栏（`inToolbar: true`）保留玻璃胶囊；获得焦点且启用时出现「取消」按钮，点按清空查询并收起键盘退出搜索；`enabled == false` 时禁用清除与内联筛选按钮；`SearchToggleButton` 在 iOS 26 下固定 ≥44×44 热区。
  2. **底部标签栏（HIG Tab bars）**：`AppBottomNavigation` 修复底部内边距只写 `8` 导致胶囊侵入 Home Indicator 安全区的问题，现在 `padding.bottom = viewPadding.bottom + 8`（无安全区时 12pt）；右侧独立玻璃圆钮在 `minimized` 时同步高度；标签栏文案明确仅用于导航目的地，动作按钮请用 `trailingActionIcon`。
  3. **不确定进度与系统控件（HIG Progress indicators）**：iOS 26 下 `LoadingIndicator`、`LoadingOverlay`、`LoadingDialog`、`Header` prominent loading、`StartupErrorScreen` 重试态由 Material `CircularProgressIndicator` 换成原生 `CupertinoActivityIndicator`，并配 `Semantics(label: loading, liveRegion: true)`；`LoadingOverlay` 玻璃圆盘保留 64×64 尺寸；`CircularProgressIndicatorWithText` 补齐注释承诺的等宽数字（`tabularFigures`）并统一走 `motionCurve` / `motionDuration`。
  4. **触控热区与无障碍语义**：`ToggleRow` iOS 26 去掉 `button: true` 改纯 `toggled` 开关语义并补外层 `onTap`（修复 `excludeSemantics` 后读屏双击无法切换）；日历日期格补 `onTap`/`selected` 语义、窄屏（如 320pt）点击区高 ≥44pt、今天文字用加深蓝；`TodayBriefCard` 可点条目行高 ≥44pt；`UserAvatar` 修复首字母取 `textTheme` 黑色压蓝底的问题（默认 `onPrimary` 白字、字号按直径 0.40 缩放）；`AvatarStack` / `ExpandedAvatarRow` 头像点击区与删除角标透明热区补足 ≥44×44，且展开态点单个头像不再触发外层整组收起；`ActiveFiltersBar` iOS 26 改内容层填充胶囊，删除按钮独立提供 44×44 热区；骨架屏加 `ExcludeSemantics`；`ActionToast` 仅当动作确为「撤销」时才拼撤销读屏前缀。
  5. **输入与聊天条（HIG Text fields）**：`SimpleTextField` iOS 26 单行非密码输入框有内容时提供尾部 44×44 清除按钮；`ComposerField` iOS 26 多行时按钮贴底对齐（`crossAxisAlignment.end`），无文字显示麦克风、有文字显示蓝色 `arrow.up` 发送圆钮（44×44 热区），与 HIG Messages 交互一致。
  6. **对比度、圆角与无障碍回退**：`AppNotice` 成功浅色图标改用高对比绿（`extendedColors.success`）；`AnswerChip` 文字改用 `themedAccentTextColor`；`TagText` iOS 26 12pt 彩色文字在浅底纹上自动保证 ≥4.5:1 对比度；菜单内项圆角用 `themedConcentricRadius(outerRadius: 20, inset: 6)` 精确等于 14（外 20 − 内边距 6）并改 0.5pt 缩进分隔线，显式传入自定义 `icon` 时尊重调用方；`StatsCard` iOS 26 底色改 `surface`（白分组卡）、`StartupErrorScreen` 与 `UpdateRequiredPage` 背景改 `extras.background`；`LiquidGlass` 焦点描边圆角跟随组件 `borderRadius`；`VibrancyBackdrop` 在降低透明度时去掉模糊改近实色底；`dialog_shell` 键盘避让动画、`ScrollToTopControllerEffect`、`AnimatedContentSwitch`（转场途中开启减动效立即收尾）统一接入减动效 token。
  7. **弹窗细节与 Demo 目录示例**：`Ios26AlertButtonBar` 按钮文字用 `FittedBox(scaleDown)` 防长语言折行撑爆胶囊；Demo `GalleryPage`「删除」菜单项补 `destructive: true`、底栏示例移除动作型 `alwaysFilled`「新建」标签（改纯导航目的地 + 右侧独立玻璃圆钮）、`SelectableTag` 状态与筛选 Chip 解耦、错误输入框改为可交互恢复的真实校验示例、列表行分组在 iOS 下消除双重内边距并补 0.5pt 分隔线、统计卡独立成组、分页点展示横向模式。测试同步：Header loading 断言更新为 `CupertinoActivityIndicator`，新增 `kit/test/theme/ios26_components_hig_test.dart`（15 个用例）锁定上述规范。
- **iOS 26（Liquid Glass）主题按 Apple 最新 HIG 全面对齐（tokens、材质、组件、模板与 demo）**（2026-12-26）：
  1. **排版与对比度 tokens**：`ios26TextTheme` 字距（tracking）逐项对齐官方 point 表（如 34pt `+0.40`、28pt `+0.38`、22pt `-0.26`、20pt `-0.45`、17pt `-0.43`、15pt `-0.23`、13pt `-0.08`），Large Title 34/w700、Title 1 28/w700、Title 2 22/w600、Headline 17/w600；新增小号文字专用加深蓝 `Ios26Colors.blueTextLight`（`#0062CE`，白底 5.42:1，替代白底仅 4.02:1 的 `#007AFF`）与破坏性文字红 `redTextLight`（`#CE0013`）/ `redTextDark`（`#FF7D74`），浅色 `colorScheme.error` 同步用高对比红；`themedAccentTextColor(context, smallText: ...)` 统一取可读强调字色。
  2. **增强对比度（Increase Contrast）与降低透明度（Reduce Transparency）**：`tokensFor(style, isDark, {highContrast})` 与 `ios26ThemeTokens(..., highContrast: true)` 提供整套 HC 色板（ColorScheme / Extras / Extended）；`KitApp`、`KitAppShell`、demo `Ios26AppShell` 接入 `highContrastTheme` / `highContrastDarkTheme`，并把 `MediaQuery.highContrast`、`disableAnimations`、`reduceMotion` 自动合并进 tokens、`KitTheme.reducedMotion` 与玻璃回退。`KitTheme` 新增 `reduceTransparency` 及顶层 `reduceTransparencyOf(context)`（`KitTheme.reduceTransparency` 或系统 `MediaQuery.highContrast` 任一开启即为 true）；`motionDisabled` 同时合并 `MediaQuery.disableAnimations` / `reduceMotion`。
  3. **材质层 `LiquidGlass` 与滚动边缘效果**：新增 `LiquidGlassVariant { regular, clear }`，`clear` 无色玻璃按 HIG 默认叠 **35% 暗层**（`dimmingOpacity` 可调）；内置 `_LiquidGlassScope` **防玻璃嵌套**，子级玻璃自动降级为填充/vibrancy 材质（只保留一层 `BackdropFilter`）；降低透明度/高对比回退时不挂 `BackdropFilter`，改用高不透明实色底 + 清晰描边；可点击玻璃带 button 语义、`semanticLabel`、键盘焦点/回车激活与按压回弹（减动效时关闭缩放）。新增公开组件 `ScrollEdgeEffect`（渐进模糊羽化 + 颜色雾，降低透明度时退化为纯渐变），用于顶栏下缘滚动过渡，不铺整条磨砂长条。
  4. **工具栏、底栏、弹窗与菜单**：`Header`（iOS 26）高 56 不铺背景条，trailing 相邻 `IconButton` 自动合并为一颗玻璃胶囊分组（图标单色），新增 `prominentLabel` / `onProminentTap` / `prominentLoading`（强调色染背景的主操作胶囊放最右、每栏最多一个，禁用态退回中性底 + `onSurfaceVariant` 灰字）；`AppBottomNavigation` 图标优先实心映射、新增 `minimized` 参数、徽标为系统红椭圆 `#FF3B30` 白字；弹窗外壳抽到 `dialog_shell.dart`（`kitDialogShell`，`kit_ui.dart` 直接导出），iOS 26 用 32（`extraLarge`）连续圆角玻璃卡、`blur 40`、宽 ≤284pt 并支持键盘弹起滚动避让，破坏性确认按钮改浅灰胶囊 + `redTextLight`/`redTextDark` 红字；`menu.dart` 菜单符号移到标题**左侧**、破坏性项红字红图标、行高 ≥44、内项圆角 `shapes.small`（12）与外框 20 保持同心。
  5. **内容层去玻璃与 ≥44pt 触控热区**：`SmallSecondaryButton`、`KitFilterChip`、`TagText`（可点版）、`ToggleRow`、`AppIconTile`、设置行、`StatsCard`、`StatItem`、`AppSettingsIcon` 等去掉玻璃或白卡套白卡，改系统灰填充胶囊/圆角色块；可点小件（含 `TextActionButton`、更新横幅关闭钮、通知/表单控件、demo 待办行勾选与操作钮）热区全部补足 **≥44×44pt**；`ToggleRow` 合并整行开关语义避免读屏重复朗读；`Calendar` 今天改浅色圆底高亮、选中实心蓝；`ActionToast` iOS 26 改玻璃胶囊 + 44pt 撤销按钮并避让悬浮底栏；`LoadingOverlay` 去蓝色遮罩改中性薄雾 + 玻璃圆盘转圈并支持 `blocking`；`AppNotice` 浮动模式单块玻璃包裹、错误/信息文字走高对比色；`ToolApprovalCard` 改标准白卡 + 琥珀细描边 + `Wrap` 主次按钮防溢出；Onboarding、FeatureIntroSheet、UpgradeSheet、ChatStepsFold、全局按钮/开关/滑块/菜单/底部弹层等 `kitThemeData` 子主题同步 HIG 尺寸与曲线（`motionCurve`）。
  6. **模板与 demo 页面**：`KitListScreen`、`SettingsScreen` 与 demo `ShowcasePage` / `CatalogPage` / `GalleryPage` 支持 34pt 大标题随滚动收起切换为栏内 17pt 标题并显示 `ScrollEdgeEffect`；`SettingsCard` 在 iOS 26 下自动在行与行间插入 0.5pt 分隔线（左缩进 57、自动跳过已有 `Divider`），`SettingsSectionHeader` 用 `onSurfaceVariant` 与同心内缩进；`KitFormScreen` 在 iOS 26 下用 `×` 关闭符号（tooltip 走 `KitStrings.close`）+ trailing prominent「保存」（`saveEnabled`/`saveLoading` 自动禁用）+ 26 圆角白卡分组与滚动边缘效果；demo `Ios26AppShell` 支持 `reduceTransparency` 与 HC 主题、`route_transition.dart` iOS 26 走横向推入 + 旧页视差（减动效时仅淡入淡出）。

### 变更（破坏性）与移除
- **`kit-agent` `ChatMessage` 子类构造不再 `const`**（2026-12-29，配合稳定 id）：
  - `UserChatMessage` / `SystemChatMessage` / `ErrorChatMessage` 去掉 `const`，新增可选命名参数 `id:`；`AssistantChatMessage` 保持可选位置参数文本，新增命名构造 `AssistantChatMessage.withId(text, {id})` 供恢复时指定 id。
  - 迁移：调用方去掉 `const` 即可（`UserChatMessage('x')`）；`ChatLog.user/onEvent/system` 与 `ChatLogCodec.decode` 自动分配 / 恢复 id，无需改业务代码。旧落盘格式完全兼容。

- **移除三套主题预设：单色（`mono`）、文档（`notion`）、毛玻璃（`macOS`）**，预设收敛为
  `swiss`（瑞士）、`eInk`（电子纸）、`ios26`（iOS 26）三套（2026-12-25）。
  - 删除 `ThemeStyle.mono` / `ThemeStyle.notion` / `ThemeStyle.macOS`，以及
    `monoThemeTokens` / `notionThemeTokens` / `macOSThemeTokens`。
  - 删除公开色板与 token 常量：`Mono` / `Notion` / `MacOS` 类，`NotionLightExtended` /
    `NotionDarkExtended` / `MacOSLightExtended` / `MacOSDarkExtended`，mono / notion / macOS
    各自的 `ColorScheme`、`ColorSchemeExtras` 与标签色板常量，`notionTextTheme` /
    `macOSTextTheme`，`KitShapes.notion` / `KitShapes.macOS`，`KitSpacing.mono` /
    `KitSpacing.notion` / `KitSpacing.macOS`。
  - 迁移方式：M3 圆角 / 间距改用 `KitShapes.m3` / `KitSpacing.m3`；通用标签色用
    `lightTagColors` / `darkTagColors`；品牌配色用 `themeTokens(colorScheme: …)`。
  - `ThemeTokens.themeStyle` 改为 `ThemeStyle?`：`themeTokens()` 默认 `null`（自定义品牌，
    不触发任何预设特判）；`tagColorsFor` 参数同步放宽为 `ThemeStyle?`。
  - 默认风格：`AppSettings` 默认改为 `ThemeStyle.swiss`（旧配置里已持久化的 `mono` /
    `notion` / `macOS` 字符串读取时自动回退为 `swiss`）；`AppTheme` / `KitApp` 的 `style`
    参数改为 `ThemeStyle?`（默认 `null`），不传 `style` 与 `tokens` 时使用不套预设特判的中性
    M3 tokens（圆角 / 动效 / 图标保持通用 M3 行为，不触发 Swiss 直角禁动画或 sharp 图标）。
  - 保留 `VibrancyBackdrop`（可选毛玻璃质感组件，不再绑定主题枚举）与 `monoTextTheme`
    （基础 M3 排版，`themeTokens()` 默认排版）。多语言主题名同步精简为三套。

### 修复
- **iOS 模拟器构建报 `Unsupported Swift architecture` / 链接到真机 slice**（2026-12-27）：
  根因是腾讯地图 SDK 二进制没有 arm64 模拟器切片（arm64 是真机切片、模拟器只有
  x86_64），Xcode 27 / iOS 27 模拟器只支持 arm64。已通过换用 `flutter_map` 并从 iOS
  工程移除 CocoaPods / `Tencent-MapSDK` 解决，详见上方新增条目。

### 新增
- **自适应导航侧栏与外壳 `KitAdaptiveShell` / `KitSidebar`（kit_ui，纯新增非破坏）**（2026-12-26）：
  - 新增公开类型：`KitNavDestination`（目的地：label / icon / selectedIcon / badgeCount / group / tooltip）、`KitSidebarAction`（侧栏底部固定操作：设置、通知等，带 `onPressed` / `badgeCount` / `selected`）、`KitSidebar`（可独立放进 `Row` 使用的侧栏）、`KitAdaptiveShell`（窄屏 `AppBottomNavigation` 底栏、宽度 `>= breakpoint`（默认 840）时切换为侧栏的外壳）。
  - 侧栏能力：分组标题（连续同组合并，不跨段合并；折叠态退化为组间留白与细线）、折叠为窄 Rail（展开态 ↔ 72 窄 Rail，内部按目标宽度排版 + 外层裁切，动画过程不挤爆文字也不移动图标列）、角标（>99 显示 `99+`）、底部 `footer`（仅展开态显示，防窄 Rail 溢出）与 `footerActions`、折叠态 Tooltip；`KitStringsExtra` 补 `navCollapseSidebar` / `navExpandSidebar` 四语言词条。
  - 路由解耦与交互：只回传 `onDestinationSelected(index)`（再点当前项同样回调），不绑 go_router；键盘快捷键 `Cmd/Ctrl+B` 折叠、`Cmd/Ctrl+1..9` 切目的地（`enableNumberShortcuts` 可关），在输入框聚焦（不抢 `Cmd+B` 加粗）或外壳被弹窗/根 Navigator 上层页面盖住（检查 `ModalRoute` 的 `isCurrent` / `offstage` 与 `TickerMode`）时不响应。样式全走 `KitTheme` tokens（圆角 / 间距密度 / 字重 / `themedIcon` / `themedAccentTextColor` / `motionDuration`），支持三套预设与自定义品牌主题。
  - 窄屏侧栏模式与推挤组件：`KitAdaptiveShell` 新增 `narrowSidebarMode`（`KitNarrowSidebarMode.none / drawer / push`，默认 `none` 保持纯底栏）与 `sidebarController`（`KitSidebarController`，`open() / close() / toggle()`）。`drawer` 为覆盖式抽屉（也可配合 `scaffoldKey` 调 `openDrawer()`）；`push` 模式由新公开组件 `KitPushSidebar` 实现——侧栏滑入并把当前页面**连同底栏**整体往右顶开（不盖遮罩），点击右侧露出内容、左滑或在左缘右滑即可开合；平移只改 `Transform`，页面子树不重建。两种模式下点侧栏条目或底部固定操作都会先收回侧栏再执行回调。
  - 接入与测试：`apps/demo` 的 `HomeShell` 改由 `KitAdaptiveShell` 驱动（保留 `StatefulShellRoute` 分支映射、`PopScope` 三段返回与 iOS 26 `extendBody`；宽屏底部新增「设置」入口；窄屏采用 `KitNarrowSidebarMode.push` 且返回键优先收回推开的侧栏）。示例页 Header 左侧新增「侧边栏」按钮：窄屏点击把当前页往右顶开，宽屏点击折叠/展开常驻侧栏。新增 `kit/test/ui/adaptive_shell_test.dart`（13 例）与 `apps/demo/test/home_shell_adaptive_test.dart`（2 例）。
- **引导去商店评价体系升级（合规优先 + 策略内核，2026-12-26）** ——
  1. **修正不合规的自动流程（demo 行为变更）**：批次 D1 的自动流程是「弹自定义对话框问『喜欢这个应用吗？』→ 用户点『去评分』按钮 → 调 `requestReview()`」。这同时踩了 Google Play 两条红线（禁止在系统评分卡前问意见类预询问问题；禁止用按钮/CTA 触发 In-App Review API）。现改为：关键动作达标 → **无自定义预询问框**，经过 `settleDelay`（默认 2 秒）自然停顿 → 确认页面仍在可视前台（`TickerMode` enabled、`ModalRoute` 未 offstage、App `resumed`）→ `tryClaimPrompt` **原子占位** → 直接调系统评分框。等待期间切走页面/弹窗/退后台则放弃且**不烧配额**；重复触发自动合并。
  2. **两条路径彻底分开（app 层 `AppReviewGateway`）**：`requestInAppReview()` 只请求系统原生评分框，设备不支持时**不自动跳商店**；`openStoreReviewPage()` 用于手动常驻入口，直达商店写评价页（iOS/macOS `openStoreListing` 带 `action=write-review`，Android 由插件读包名），返回 `bool` 供失败提示。设置页「帮助」新增常驻「去商店评价」行（文案走 `KitStrings.rateAppTitle` 等，四语言齐全）。
  3. **策略内核增强（kit 纯 Dart，向后兼容）**：`RatingPromptPolicy` 新增可选参数 `minActiveDays`（默认 2，跨自然日活跃天数，防同一天刷次数）、`maxRequestsPerYear`（默认 3，`0` 不限）与 `yearlyWindow`（默认 365 天滚动窗口，防高频发版打满 iOS 年度 3 次配额）；新增 `evaluate` 返回 `RatingPromptDecision`（含 `RatingPromptBlockReason` 可解释原因）与 `RatingPromptTracker.tryClaimPrompt`（原子检查+占位）。`RatingPromptTracker` 所有读写走串行队列，修复并发 `recordKeyAction` 丢计数问题；旧 JSON 无新字段可读并自动迁移。
  4. **商店链接纯函数 `StoreReviewLinks`（kit 纯 Dart）**：`appStoreWriteReviewUrl`（带 `action=write-review`，校验纯数字 ID，拒绝把 bundle id 拼进 `id...`）/ `appStorePageUrl` / `playStoreListingUrl` / `playStoreMarketUri`。修正原 demo 把 `appStoreId` 写死为 `'com.example.todo'`（bundle id 格式）导致 iOS 商店页打不开的问题。
  5. **配置与可观测**：iOS/macOS 手动跳商店需注入 `--dart-define=APP_STORE_ID=<纯数字ID>`（Web 端手动入口可选 `--dart-define=REVIEW_STORE_URL=<https链接>`）；demo DevTools 新增「评分引导」卡片展示活跃天数、上次发起时间与当前阻塞原因。`KitStrings.ratingPromptTitle/Message/Confirm/Dismiss` 保留兼容但标 `@Deprecated`（不再用于自动预弹窗）；`requestDemoReview({InAppReview? review})` 与 `maybePromptRating(...)` 签名保留可用。
  - **迁移提示**：`RatingPromptPolicy` 默认 `minActiveDays` 为 2。下游若自行构造 `RatingPromptState(...)` 做单测且没传 `activeDayCount`（默认 0），期望放行时需补 `activeDayCount: 2`（或把 `minActiveDays` 显式设为 0）；通过 `RatingPromptTracker` 正常使用时会自动累计活跃天数。若想让旧测试保持原语义，可传 `minActiveDays: 0`。
  6. **测试与文档**：kit 策略/链接单测与 demo 网关/流程测试覆盖预算、并发占位、切走放弃配额、手动入口隔离；`docs/STORE-LAUNCH-CHECKLIST.md` 新增评分与评论合规清单。
- **批次 D1：增长小件（2026-12-25）** ——
  1. **评分弹窗**（自动流程已于 2026-12-26 升级，见上方条目）：kit 纯逻辑 `RatingPromptPolicy` / `RatingPromptTracker`；demo 接 `in_app_review`。
  2. **更新提示**：kit `UpdateBannerPolicy` + `UpdateChecker.dismissBanner/shouldShowBanner`（关闭冷却落盘）；kit_ui 新增 `UpdateBanner`（顶部可关闭细条）与 `UpdateRequiredPage`（强制更新全屏页）；`UpdateGate` 接配置注入的最低版本门槛 `UPDATE_MIN_SUPPORTED_VERSION`（默认关）。
  3. **分享**：demo 设置页接 `share_plus`（`ShareService` 可注入），文案走 `KitStrings`。
  4. **断网提示条**：kit_ui `OfflineBanner` + demo `ConnectivityMonitor`（`connectivity_plus`），离线顶部细条提示、恢复自动消失，本地功能不受阻。
  5. **测试**：评分触发策略、更新提示关闭冷却、断网状态与提示条、分享入口。
- **批次 D2：启动错误屏 + Dev tools 页（2026-12-25）** ——
  1. **启动错误屏**：kit 纯逻辑 `classifyStartupFailure`（存储不可用 / 数据损坏 / 未知）+ `KitStrings.startupErrorMessage` 四语言文案；kit_ui `StartupErrorScreen`（大白话原因 + Try again 重试）；demo `DemoStartupGate` 接管启动初始化，失败不白屏不崩。
  2. **Dev tools 页**：仅 debug 构建可见（设置页入口与 `/dev-tools` 路由都走 `devToolsVisible` 守卫，release 不出现）；含环境/版本信息、功能开关一览、假商店状态切换（`DemoBilling` 结果场景 + 档位）、清空数据、日志尾巴（复用 `KitLog.sink` 的 `KitLogBuffer`）。
  3. **测试**：启动错误分类与文案、错误屏失败/重试成功、Dev tools release 不可见守卫、清空数据/日志尾巴。
- **批次 C2：事件型通知规划器（2026-12-25）** ——
  1. **`NotificationPlanner`**（kit，纯 Dart 纯函数）：事件（硬 / 软、完成状态、
     模板参数）→ 应排程 / 应撤销两组；硬事件不受软限量，软事件每日上限 + 全局冷却；
     完成 / 改期 / 删除旧通知进撤销组；相对时间文案按触发时刻计算；输出确定性排序，
     总量受待发上限截断且硬事件优先；通知 ID 含触发 / 到期时刻，改期自动换代。
  2. **demo 通知接线**：待办到期 / 逾期映射为硬事件走规划器生成排程（含「今天」等
     相对时间文案），投递仍走现有 `ReminderService`；每日固定提醒保留原逻辑。
  3. **测试**：规划器硬软分级 / 软限量冷却 / 完成改期撤销 / 触发时刻文案 /
     确定性排序 / 上限截断；演示待办通知仍按规划器排程。
- **批次 C1：AI 可用性统一口径（2026-12-25）** ——
  1. **`AiAvailability`**（kit-agent，纯 Dart）：输入地区允许 / 远程关停 /
     用户关闭 / 设备支持 / 模型就绪 / 已配置 / 已同意七个信号，按固定优先级
     （合规类最前，理由写在代码注释）输出唯一原因枚举；kit 文案层补四语言
     不可用原因与设置页 AI 开关文案。
  2. **demo AI 接线**：`DemoAiAvailability` 统一读可用性状态，设置页加 AI 总开关
     （落盘到 `ai-consent.json`）；所有 AI 入口始终展示，不可用时点发送明确提示原因
     （替换页面内自判），同意门与额度扣减仍在其后。
  3. **测试**：`AiAvailability` 优先级矩阵 / 全可用 / 每原因一例；demo 入口
     始终展示、设置开关落盘、四语言原因文案。
- **批次 B：备份导出/导入 + 权益真锁定；一句话转待办走捕获管线（2026-12-25）** ——
  1. **kit 通用备份**：`BackupEnvelope` / `BackupCodec` / `BackupService`
     （版本化 JSON 信封：formatVersion / exportedAt / appId / app 注册的数据域
     payload；底座不认识业务字段）；导入先校验版本 / appId / 全部数据域再写回，
     坏文件明确抛 `BackupFormatException`、不覆盖现有数据。
  2. **demo 备份接线**：设置页「导出备份 / 导入备份」，覆盖待办 / 通知 / 设置 /
     会员 / 额度 / 提醒 / 引导 / AI 同意 / 聊天记录；导出走平台通道（Android SAF、
     iOS 分享、macOS 保存面板，Web 下载），导入选文件 → 校验 → 确认后覆盖；
     权益锁定：导出查 `export`、主题风格查 `themes`（`SettingsScreen` 新增
     可选闸门回调），免费档直接弹现有升级面板；导入不锁（拿回自己的数据不收费）。
  3. **一句话转待办**：新增 `LocalTodoCaptureParser` 接 `CaptureResolver`，
     本地解析日期 / 时刻 / 相对时间 / 优先级 / `#标签`，解析不出结构化字段时
     降级纯标题待办（不调模型）；创建前弹出识别结果预览（标题可改、可取消）；
     `TodoStore.add` 增加 `priority` / `tags` 并落盘，与 agent 工具共用。
  4. **测试**：kit 备份信封往返 / 版本拒绝 / 坏文件不覆盖；demo 备份往返、
     权益锁定（免费 / 高级 / 专业）与导入不锁、坏文件不覆盖；捕获规则每类 +
     组合句 + 纯标题 + 空标题、预览取消/确认。
- **商店对接 S4：上架清单文档（2026-12-25）** ——
  新增 `docs/STORE-LAUNCH-CHECKLIST.md`，把 Google Play / App Store / 通用侧
  真实踩过的坑写成可勾选清单（base plan 周期、可售国家送审、升降档参数、
  封闭测试 12 人 14 天、购买确认、App Store 商务税务与国区 ICP / AIGC 申报、
  付费墙四态、权益解析、服务端验签缺口等）；`docs/DEMO-STATUS.md`、
  `CLAUDE.md`、`docs/README.md` 补链接。
- **商店对接 S3：App Store 真支付接入与 demo 接线（2026-12-25）** ——
  1. **`AppStoreBillingProvider`**（`kit/lib/kit_billing.dart`，kit 的 Flutter 层；
     `kit-membership` 保持纯 Dart 零依赖）：用官方 `in_app_purchase` 的 StoreKit 侧
     （`in_app_purchase_storekit`）实现 `BillingProvider`，与 Play 版同层导出。
     `products()` 按商品目录 `appStoreId` 查询、本地化价格、查不到缺席不报错，
     商店报错抛出交给付费墙 `storeUnavailable`；`purchase()` 订阅与终身版统一
     `buyNonConsumable`，订阅组内升降档按 `planChangeStrategy` 的 App Store 行为
     （升级立即生效、降级下周期生效；不构造 Play 式替换参数，注释写明差异与
     终身版不自动取消原订阅）；`purchaseStream` 处理 pending（不激活、不 finish）、
     purchased/restored 验签后调 `completePurchase` 确认交易（不确认会重复投递）、
     canceled/error 映射 `PurchaseResult` 并 finish 失败交易；`restorePurchases()`
     恢复后喂 `resolveEntitlement`；提供 `appStoreSubscriptionManagementUri` /
     `subscriptionManagementUri` 构造 App Store 订阅管理 URL；非 iOS / macOS
     平台构造不崩、查价抛明错、购买/恢复返回失败；StoreKit 2 透传 `expirationDate`；
     沙盒 / 生产环境差异（沙盒账号、交易环境字段、服务端验签）注释写明。
  2. **demo 接线**（`apps/demo`）：按平台自动选 provider（Android → Play，
     iOS / macOS → App Store），`USE_REAL_BILLING` 开关保持，默认 `DemoBilling`
     假商店不变（商品文案按逻辑 id 索引，按当前平台输出商店 id）；
     `demoStorePlatform` 按运行时平台选目录。
  3. **测试**：新增 `kit/test/billing/app_store_billing_provider_test.dart`
     （假平台接口：查价缺席、购买确认交易、pending 不激活、取消/错误映射、
     降级保留旧订阅、恢复取最高档、URL 构造）。
  - **边界**：**真机 App Store 沙盒购买未验证**；回执默认信任商店本地回调
    （可注入 `verifyReceipt`，未接服务端验签）；StoreKit 1 不暴露到期时间 /
    续订标记，StoreKit 2 透传 `expirationDate`，`grace` / `onHold` 与交易环境
    （Sandbox / Production）需服务端按 JWS 核对。
- **商店对接 S2：Google Play 真支付接入与 demo 接线（2026-12-25）** ——
  1. **`GooglePlayBillingProvider`**（`kit/lib/kit_billing.dart`，kit 的 Flutter 层；
     `kit-membership` 保持纯 Dart 零依赖）：用官方 `in_app_purchase` 实现
     `BillingProvider`。`products()` 按商品目录查询、查不到的商品缺席不报错、
     商店报错抛出交给付费墙 `storeUnavailable`；订阅查询用产品 id，回执还原
     `订阅id:basePlanId`；`purchase()` 走 `buyNonConsumable`（订阅 / 终身都非消耗型），
     已有订阅时按 `planChangeStrategy` 传新 API 的 `replacementMode`（不传旧
     `prorationMode`，两者同传会抛异常）；purchaseStream 处理 pending（不激活、不确认）、
     purchased/restored 调 `completePurchase` 确认发货、error / canceled 映射到对应
     `PurchaseResult`；`restorePurchases()` 收齐后用 `resolveEntitlement` 选最高档；
     提供 `googlePlaySubscriptionManagementUri` / `subscriptionManagementUri` 构造
     订阅管理页 URL（包名参数化）；非 Android 平台构造不崩、查价抛明错、购买/恢复返回失败；
     可注入 `verifyReceipt` 做服务端校验（默认信任商店本地回调，见下方边界）。
  2. **demo 接线与权益映射修正**（`apps/demo`）：`--dart-define=USE_REAL_BILLING=true`
     切真 provider，默认仍 `DemoBilling`；`MembershipManager` 新增可选
     `productCatalog` / `platform`，配置后不再把 `PurchaseResult.productId` 当 `planId`，
     改走商品目录 + `resolveEntitlement` 映射（`DemoBilling` 回执也改回商店商品 id）。
  3. **测试**：新增 `kit/test/billing/google_play_billing_provider_test.dart`
     （假平台接口：查价缺席、购买确认发货、pending 不激活、取消/错误映射、
     升档替换参数只传一套、恢复取最高档、URL 构造）与 MembershipManager 映射用例；
     `scripts/checks/verify_exports.py` 登记 `kit_billing.dart` 入口。
  - **边界**：**真机 Play 购买未验证**（demo 没有 Play 后台商品）；未接服务端回执验签；
    Play 插件不返回到期时间 / 宽限期（`grace` / `onHold` 需服务端补齐）；App Store 在 S3。
- **商店对接 S1：商品目录、权益解析、升降档策略、付费墙降级状态（2026-12-25）** ——
  全部落在 `kit-membership`（纯 Dart、零新增依赖）与 `apps/demo` 示例接线；
  **未接真实商店插件**（Play Billing / StoreKit 仍未接入，无真机支付验证）：
  1. **商品目录**（`kit-membership/lib/src/product_catalog.dart`）：新增
     `StoreProduct` / `ProductCatalog` / `BillingPeriod` / `StorePlatform`。
     逻辑商品 id 与平台商店 id 分离（Google Play 订阅用 `订阅id:basePlanId`
     区分月付 / 年付 base plan，App Store 用商品 id；平台 id 为 null = 该平台不上架）；
     构造时校验重复逻辑 id / 档位+周期 / 同平台商店 id；按平台、档位+周期、
     商店 id 查询。demo 在 `apps/demo/lib/demo_membership.dart` 声明示例目录
     （高级 / 专业各月付、年付，加专业终身），补 `product_catalog_test.dart`。
  2. **权益解析**（`kit-membership/lib/src/entitlement.dart`）：新增
     `StorePurchaseStatus` / `StorePurchase` / `EffectiveEntitlement` 与纯函数
     `resolveEntitlement`。多订阅取最高档、宽限期保留权益、过期 / 退款 / 暂停降回免费、
     终身版永久且压过订阅、未知商品 id 忽略；按平台把商店 id 反查回逻辑商品。
     补 `entitlement_test.dart`。
  3. **升降档策略矩阵**（`kit-membership/lib/src/change_strategy.dart`）：新增
     `PlanChangeType` / `ChangeTiming` / `PlayReplacementMode` /
     `AppStoreChangeBehavior` / `ChangeBlocker` / `PlanChangeStrategy` 与纯函数
     `planChangeStrategy`。覆盖新购、同档月升年、跨档升级 / 降级、订阅转终身、
     同商品续订、不可变更；Play 升级用 `CHARGE_PRORATED_PRICE`（年付→更高档月付改用
     `WITH_TIME_PRORATION`）、降级用 `DEFERRED`；App Store 升级立即按比例退款、
     降级下周期生效、终身非消耗型不自动取消原订阅。补 `change_strategy_test.dart`。
  4. **付费墙降级状态**（`kit-membership/lib/src/paywall_state.dart`）：
     `PaywallAvailability` 四态（`available` / `partial` / `noneAvailable` /
     `storeUnavailable`）+ `PaywallItem` / `PaywallState` + 纯函数
     `buildPaywallState` + `queryPaywallState`。匹配按平台商店 id 优先、逻辑 id 兜底；
     平台未上架商品不进 expected；商店多返回的未知商品忽略；`storeUnavailable` 时
     即使传入非空商品也全部置灰；目录为空 / 本平台无商品归 `noneAvailable`；
     `queryPaywallState` 把 provider 抛出的异常收成 `storeUnavailable`；`items` 只读；
     提供 `selectableItems` / `unavailableItems` / `showUnavailableNotice` /
     `showPartialNotice` / `byLogicalId` / `isSelectable`。
     demo 接线（`apps/demo/lib/todo/todo_chat_page.dart`、`demo_billing.dart`）：
     打开 `UpgradeSheet` 前先 `queryPaywallState` 按四态决定开面板或给区分提示；
     `DemoBilling.products()` 与 `demoProductCatalog` 的 Play 商店 id 对齐并给本地价格，
     默认走 `available`；升级面板是档位级 UI，同档月付 / 年付 / 终身只出一行
     （月付 > 年付 > 终身）；购买闭环仍走真实 `MembershipManager`，假商店把商店商品 id
     映射回 planId 返回（`MembershipManager` 目前把 `PurchaseResult.productId` 当 planId
     激活，注释写明这是假商店简化）。新增 `kit-membership/test/paywall_state_test.dart`
     与 demo 的 `partial` / `noneAvailable` / `storeUnavailable` 提示分支测试。
  - **边界**：S1 只做纯 Dart 数据模型与 demo 假商店接线；Play Billing / StoreKit
    真实插件、真实回执验签 / 地区过滤、真机支付验证都不在本次范围内。
- **批次 A：demo 产品外壳收尾（2026-12-24 ~ 2026-12-25）** —— 六件事真正落到 demo，
  只改 `apps/demo/` 与文档，没改底座公开 API：
  1. **数据落盘**：新增 `AppStorage` + 条件导出工厂（移动端 / 桌面 `FileEntityStore` /
     `FileStorageBackend`，Web 退化成内存）；待办、通知、设置、引导、会员、额度、聊天记录、
     AI 同意、提醒计划各用独立后端 / 文件；坏 JSON 与字段类型不对优雅降级；
     `DemoStore` 改为持有共享 `TodoStore` / `MembershipManager`；补内存 / 文件往返与重启 widget 测试。
  2. **聊天记录持久化**：`ChatLogPersistence` / `ChatLogCodec` + `chat_log_storage_factory`
     落 `chat-history.json`，启动恢复、消息变化自动落盘（详见下条 2026-12-24 条目）。
  3. **欢迎页文案诚实化 + 四种语言**：删掉未实现的自动归类 / 共享 / 标签等文案，换成
     聊天建待办、删除可撤销、每日提醒、聊天记录重启保留；文案按当前界面语言取
     （简中 / 繁中 / 英 / 日），不往底座 `KitStrings` 塞业务词；测试检查未实现功能词。
  4. **AI 同意门**：新增 `AiConsentController` / `PersistedConsentStore`，首次发消息前说明
     内容会发给 AI 服务并征得同意，选择落盘；拒绝时不扣额度、不调模型，本地待办 / 撤销 / 提醒照常；
     坏同意文件按未同意处理。
  5. **深链路由表**：新增 `apps/demo/lib/deep_link_routes.dart`：`AppDeepLink` 生成 / 解析 +
     白名单路由表（`trace://todo` / `notifications` / `gallery` / `templates` / `settings` /
     `settings/reminders` / `trace://todo/<id>`）；未知 / 损坏 / 穿越 payload 降级首页；
     提醒通知、推送系统通知、冷启动与前台点击都经 `openDemoDeepLink` 跳转（接前五件的路由表，不另建一套）。
  6. **本地通知系统收尾**：
     - 新增 `NotificationService` 总编排 + `LocalNotificationGateway` 平台抽象
       （`flutter_local_notifications` 实现 + 测试假实现）+ `ReminderScheduleStore`
       （`reminders.json`，带版本，坏数据 / 版本不符回默认）+ `NotificationPermissionController` /
       `NotificationPermissionCard`。
     - 权限：冷启动、进通知 / 提醒页、回前台只查询状态不弹系统框；只在用户主动开启每日提醒、
       添加时间、点「开启通知」/「重新授权」时请求；已授权不重复请求；被拒给「重新授权」+
       「去系统设置」，系统设置打不开时给文字引导。
     - 调度与恢复：每日时间点 + 单条待办 `remindAt`（存在待办实体字段里）；重启从磁盘恢复计划
       并重排，过期 / 已完成的待办不排；重排只取消自己的 ID 区间（每日 `1000+分钟`、
       待办 `10000+稳定哈希`、稍后提醒 `3000`）；Android 精确闹钟不可用时降级为
       `inexactAllowWhileIdle`；按 IANA 时区用日历字段推进跨 DST（Android / iOS / macOS 原生
       MethodChannel `demo/timezone`，其它平台按偏移 / 缩写兜底）。
     - 待办变更同步：`TodoStore` 新增 `changes` 变化流与 `complete` / `reschedule`；
       新建 / 改期 / 完成 / 删除 / 撤销自动取消或重排，待办页列表跟着刷新；不留孤儿通知。
     - 通知动作：「完成」「稍后提醒」接通 `TodoStore.complete` / `reschedule` 与每日稍后通知；
       冷启动动作同样处理；待办已删除后点「稍后提醒」不再生成孤儿通知。
     - 原生配置：Android 清单补 `POST_NOTIFICATIONS` / `VIBRATE` / `RECEIVE_BOOT_COMPLETED` /
       `SCHEDULE_EXACT_ALARM` 与定时 / 开机恢复 / 动作 receivers；Android `MainActivity`、
       iOS `AppDelegate`、macOS `MainFlutterWindow` 提供时区通道。
     - 测试：`notification_service_test`、`notification_actions_test`、`notification_permission_ui_test`、
       `deeplink_routing_test`、`notification_page_test`、`data_persistence_test` 覆盖权限时机、
       重启恢复、过期不误发、自动同步、动作按钮、深链跳转、已读未读落盘。
     - **已知限制（诚实记录）**：Web 与 Linux 的插件不支持 `zonedSchedule`（异常被调度队列兜住，
       不排程）；动作按钮只在 Android / iOS / macOS 配置，Linux / Windows 未配置；
       真机弹通知 / 权限弹框 / 动作点击没有在当前环境实机验证，只到代码 + 单元 / widget 测试层；
       通知标题 / 正文 / 动作按钮文案暂为中文硬编码；ntfy / FCM **远程推送**仍需 `--dart-define`，
       未配置时不跑（与本地通知互不依赖）。
- **聊天记录持久化（2026-12-24）**：
  - `kit-agent` 新增 `ChatLogPersistence` / `ChatLogCodec`（纯 Dart）：把已完成消息序列化成带版本的
    JSON 落盘并在启动时恢复；存储用与 `kit` 的 `StorageBackend` 同形的 `read` / `write` 回调注入
    （移动端 / 桌面接 `FileStorageBackend`，Web 接内存实现，下游只改 app 侧一行）。
  - `ChatLog` 新增 `completedMessages` / `completedStream` / `restore()`：流式中间态不进已完成视图、
    不落盘；整轮 `AgentEventResult` 或被中断前的半截助手气泡不算完成；System / Error 是终态消息，
    一并持久化（操作结果与失败原因重启后仍在）。
  - 历史默认只保留最近 200 条（写入与恢复都截断）；JSON 损坏、版本不兼容或单条消息结构不对时
    优雅降级（丢弃 / 跳过，不抛异常），读写异常也不影响启动与对话。
  - demo 已接：`apps/demo/lib/platform/chat_log_storage_factory.dart` 条件导出（移动端 / 桌面
    `FileStorageBackend` → `chat-history.json`，Web 退化为内存），`main.dart` 注入 `DemoApp` →
    `TodoChatPage`，启动恢复历史、消息变化自动落盘，杀掉 app 重开聊天记录仍在。
    （待办 / 通知 / 会员等随后在批次 A 接入 `AppStorage` 文件落盘，见上条。）
- **底座新增「产品外壳契约」（2026-12-22）** —— 把 iOS 版 Trace 的产品经验剥成**通用机制**
  进底座（底座给机制，不给业务）：
  - `kit` 纯 Dart：`ActionResult`（写操作的一句话结果 + 撤销令牌）与 `UndoRegistry`
    （撤销登记表：闭包活得比那一屏 UI 长、令牌只能用一次、过期就撤不成）；
  - `kit` 纯 Dart：`BriefEntry` / `TodayBrief` —— 今日摘要的**数据口径**
    （只收今天的、正在进行 / 接下来 / 还剩几件）；`kit_ui`：`todayBriefText`
    （那句话的唯一出处）+ `TodayBriefCard`（摘要卡）；
  - `kit` 纯 Dart：`RawCapture` / `CaptureIntent` / `CaptureParser` / `CaptureResolver`
    —— 捕获管线：一次输入 → 一个意图，**本地优先、模型兜底**（`kind` 由 app 定义，
    底座不规定业务类型）；
  - `kit_ui`：`showUndoableResult` —— 把结果提示和撤销退路接起来；
  - demo 实证：`TodoStore` 的写操作改返回 `ActionResult`；删除给撤销退路，
    **agent 删掉的东西也能撤**；待办面板头部换成今日摘要那一句；
    组件目录页加了摘要卡。
- **吸收 iOS 版 Trace 的工程能力（2026-12-22）**：
  - `kit` 纯 Dart 层新增 `SafeNumber`（NaN / 越界防护、epoch 毫秒上下界）、
    `MarkdownPlainText`（先去 Markdown 标记再截断）、`LocalizedSort`（自然数字序 +
    假名五十音 + 可注入汉字比较器）、`KitLog`（分类日志 + `redact` 摘要）、
    `AppDeepLink`（生成 / 解析同源，拒绝路径穿越）、`ReminderSchedule`（多时间点、
    去重、撤销删除、稳定通知 ID）。
  - `kit_io.dart` 新增 `ZipArchive`（store / deflate + CRC32 + 路径穿越防护 +
    防 Zip Bomb）与 `MarkdownBackupService`（导出 ZIP、恢复前整目录备份）。
  - `kit-agent` 新增 `AIOutputCleaner`（剥围栏 / 特殊 token / 重复段落 / 字段回抄），
    `ChatLog` 在整轮结束时自动清洗（流式阶段不动）；新增 `AIConsentGate`
    （并发共用弹窗、超时只放行不落同意标记、可撤销）。
  - `kit_ui` 新增 `ActionToastCenter` / `showUndoableActionToast`：Overlay 浮层、
    队列、去重、带撤销动作不被顶掉，sheet / dialog 之上仍可见。新增文案走
    `kit_strings_extra.dart` 扩展，不改 `kit_strings.dart` 基线文件。
  - demo 删除待办给出「撤销」退路；设置页新增「每日提醒」，app 层用
    `ReminderService` 接 `zonedSchedule` 实现每日重复（平台能力归 app 层）。
- **界面语言扩到四种**（2026-12-18）：`AppLanguage` 新增 `traditionalChinese`（zh-Hant）
  与 `japanese`（ja）。`KitStrings` 增加对应文案类——繁中继承简体、只覆盖用词差异，
  日文全量实现；`KitDateFormat` 支持日文「日月火水木金土」。跟随系统改用
  `AppLanguage.fromLocale()` 读 scriptCode / countryCode 区分繁简，避免繁体落回简体。
  小程序端同步增加 `zh-Hant.js` / `ja.js`。

### 变更（破坏性）
- **demo 的 `TodoStore` 写操作返回 `ActionResult`**（2026-12-22）：`add` / `remove`
  从返回 `String` 改成返回 `ActionResult`（文案 + 撤销令牌）——
  工具、动作表、UI 统一读 `result.text`，破坏性写操作统一走 `UndoRegistry`。
  连带 UI 文案变化：删除提示从「已删除「买牛奶」」改成「已删除」——
  和契约钉住的那句、模型看到的那句一致（同一份数据的文本格式只有一处）。
- **`SkillDefinition.model` 从 `String` 改为 `String?`**（2026-12-05）：默认值不再是
  硬编码的 `claude-sonnet-4-5`，改由 provider 决定（Anthropic / Bedrock 默认
  `claude-opus-5-5`，OpenAI / Gemini / 兼容端点必须显式给 `model`）。新增可选
  `provider` 字段；直接读 `skill.model` 当 `String` 的下游代码要改用
  `resolveModelId(skill.provider ?? runtimeProvider, skill.model)`。
- **提示条统一成 `AppNotice`**（2026-11-19）。`AppSnackbar` / `showAppSnackbar` 删除，
  换成 `AppNotice` / `NoticeSeverity` / `showAppNotice`：
  - 级别 `info` / `success` / `warning` / `error`，图标 + 容器色一起变；
  - 内联形态走级别容器色（`successContainer` / `warningContainer` / `errorContainer` /
    `secondaryContainer`），浮动形态走 M3 SnackBar 的 `inverseSurface`；
  - 圆角一律 `shapes.small`，不再写死 28dp。
  - `ToolApprovalCard` 的配色改从同一套映射取（`warning` 级），
    聊天里的错误消息从裸 `⚠️` 文本换成 `AppNotice(error)`。
- **底座全量重写为 Flutter/Dart（2026-11-16）**。旧实现备份在仓库外
  `E:/Awesome Intelligence/kmp-legacy-backup/`，不再演进。包结构：
  `kit/` / `kit-agent/` / `kit-membership/` / `chat-demo/` / `apps/demo/`。
  依赖管理换成 **pub workspace**（根 `pubspec.yaml` 一次 `flutter pub get` 解析全部包）。
- **agent 运行时换成 `dart_agent_core`**。契约保持不变：
  `AgentRuntime` / `AgentSession` / `SkillDefinition` / `SkillTool` / `AgentEvent` / `ToolApprover` / `ChatLog` /
  `SkillContract` / `SkillSamples`。审批闸门改接 `AgentHook.beforeToolCall`，
  语义仍是「执行前拦截、拒绝理由作为工具结果回给模型」。
- **主题从「每种风格一组组件」改成 token 驱动**：一套组件 + 5 套 `ThemeTokens`（Mono / Swiss / Notion / EInk / macOS）。
  风格专属组件集不再搬 —— 架构上已被 tokens 取代。
- **门禁换套**：`analyze` / `test` / `contract` / `verify` / `base-guard`，全部收在 `scripts/ci.sh`。
  `verify-kit.py` / `verify-i18n.py` / `verify-skills.py` / `merge_strings.py` / `install-kit.sh` /
  `new_app.py` 删除。新增 `verify_contract.py` / `verify_layers.py` / `checks/no-hardcoded-secrets.sh`。
- **平台覆盖扩到四端**：Android / iOS / Desktop / **Web**。

### 新增（续）
- **多模型 provider 接入**（2026-12-05）：端上 `kit-agent` 新增 `ModelProvider` 与
  `createModelClient`，支持 Anthropic / Bedrock / OpenAI Chat Completions /
  OpenAI Responses / Gemini / 任意 OpenAI 兼容端点；skill 可用 `provider` / `model`
  覆盖运行时默认值。网关新增 `model_provider.ts`，支持 `anthropic` / `bedrock` /
  `compat`（Anthropic 兼容代理），skill frontmatter 也可按 skill 覆盖。默认模型统一到
  `defaultModelId` / `DEFAULT_GATEWAY_MODEL`，修掉 local / gateway / demo 默认值不一致。
  `AgentEvent` / `ToolOutput` 契约不变（仍只覆盖文本 + 工具调用）。
- **backend 网关暴露为标准 MCP Server**（2026-12-04）：`POST /mcp` 走 Streamable HTTP，
  每个 skill 自动映射成一个 Tool（含 input/output schema）、一个 Prompt（SKILL.md 正文 + 入参）
  和一份 Resource（`gateway://skills` / `gateway://skills/<id>`）。沿用网关的 Bearer token
  与限流；MCP 调用无状态、只回终态事件；默认只放 localhost 的 Host/Origin，`MCP_ENABLED=false`
  可关闭。冒烟用假 invoke 覆盖三类原语与 HTTP 鉴权，不花钱不联网。
  同时用 `overrides` 把间接依赖 `cross-spawn` 升到 7.1.0（修复 critical 命令注入告警）。
- **接入 `modern-web-guidance` 子模块**（2026-12-03）：Google Chrome 等维护的现代 Web
  平台指南（277 特性 / 214 篇），Apache-2.0；同步补全技能清单与安装映射。适用于手写
  HTML/CSS/浏览器端 JS，不替代 Flutter 组件规范。
- **接入 `app-store-compliance` 子模块**（2026-12-01）：App Store / Google Play 拒审知识库 +
  提交前扫描守卫，明确支持 Flutter / Dart；配套更新 `skills/README.md` `rules/SUBMODULES.md`
  等技能清单。上游许可证是 ORA 2.3（营收 ≤ 2000 万美元免费商用，需保留署名），不是 MIT。
- **接入业界现成的推送栈**（2026-11-20）：
  - **ntfy** —— 传输层在底座：`kit` 新增 `NtfyClient`（纯 HTTP、零凭据，
    和 `HttpUpdateSource` 一个性质）。助手回复可以推到 ntfy，app 轮询取回。
  - **flutter_local_notifications**（app 层）—— 收到消息弹真正的系统通知。
    Android 需要 `compileSdk 37` + core library desugaring，已在
    `apps/demo/android/app/build.gradle.kts` 配好。
  - **firebase_messaging / FCM**（app 层）—— 应用被杀也能到的后台推送。
    用 `FirebaseOptions` 从 `--dart-define` 注入，**不需要 google-services.json**；
    客户端 `POST /v1/devices` 登记 token 到网关。
  - **网关**：新增 `POST /v1/notify` 与 `POST /v1/devices`；调用带 `notify: true`
    时，助手回复完成（或出错）会推给该用户（ntfy + FCM 各一条通道）。
  - 凭据全走环境变量 / `--dart-define`，代码里不写死。
- **`KitAppShell` / `KitApp` 支持自带路由**：给 `routerConfig`（`go_router` 的 `RouterConfig` 等）
  就走 `MaterialApp.router`，主题和文案照样注入到路由里的每个页面 —— 底座仍然不内置路由。
- **demo 换成 `go_router` 嵌套导航**：四个页签各占一个分支（`StatefulShellRoute.indexedStack`），
  切页签不重建页面（栈和滚动位置都留着）、深链直达 `/todo` `/notifications` `/gallery` `/templates`、
  web 上 URL 跟着页签走。返回键三段语义：退分支内的页 → 回第一个页签 → 才退出 app。
- **扩展色补 `onSuccessContainer` / `onWarningContainer`**（5 套主题 × 明暗 = 10 个值）。
  之前只有容器底色、没有配套前景色 —— 成功/警告提示条拿强调色当文字色，
  在自己的底上普遍达不到 4.5:1（`theme_tokens_test.dart` 现在会逐套卡这条）。
- **`chat-demo/` 换成 Flutter 桌面应用**：`--fake` 走本地假运行时（不联网、不花钱、不需要 key）。
- **`kit-agent` 补 `FakeAgentRuntime` + `AllowAllApprover`**。
- **`kit/lib/src/update` 版本检查模块**：`AppVersion`（semver，含 `1.10.0 > 1.9.0`、`1.2.3-beta < 1.2.3`）/
  `UpdateChecker`（节流 → 拉清单 → 比版本，失败也记时间）/ `HttpUpdateSource` / `GitHubReleaseSource` /
  `UpdateDialog`（强制更新不可关闭）+ demo 的 `UpdateGate`。
- **跨端契约闭环**：`apps/demo/contract/actions.json` + Dart 动作表 + 小程序端动作表，两端跑同一批黄金样例；
  `runAsyncActionSamples` 适配 async 业务层。
- **会员框架 + 付费墙 UI**：`kit-membership` 纯逻辑（档位表 / 额度 / 落盘 / 验签），UI 在 `kit/lib/src/ui/membership/`
  （`MembershipPaywall` / `QuotaPaywall` / `UpgradeSheet`）。
- **i18n**：`KitStrings`（中文 / English 两个 const 子类）+ `KitStringsScope`，运行时切换，
  Material 内置控件文案跟着切（`flutter_localizations`）。
- **`FLUTTER_MIGRATION.md`**（新）：**未迁组件清单** —— 哪些组件故意没做、为什么，
  以及「想搬一个组件回来要做什么」。
- **`scripts/verify_gateway.py`**（新）：跨语言比对网关协议 —— 抓 `backend/src/agent.ts` 的事件名与字段，
  跟 Dart 端的映射表对齐，不一致直接失败（跑在 `ci.sh verify`）。
- **`ci.sh backend` 子命令**（新）：`npm run check`（类型检查）+ `npm run smoke`（冒烟），
  挂进 `ci.sh all` 和 CI 的 `Backend (gateway)` job。
- **`kit/lib/src/ui/agent/chat_message_mapper.dart`**（新）：运行态消息 → 展示态消息的**唯一**映射。
  之前 `chat-demo` 和 `apps/demo` 各写一份 `_uiMessages()`，早晚会分叉。
- **站内消息（通知）数据层 + 列表**：`kit/lib/src/notification/notification.dart`
  （`AppNotification` / `NotificationStore`，落在 `EntityStore` 上，内存 / 文件通用）+
  `kit/lib/src/ui/components/notification_list.dart`（`AppNotificationList`，含空态与未读点）。
  demo 底栏角标改成真实未读数（原来写死 `badgeCount: 3`），多一个「通知」页签。
  **不含平台推送** —— FCM / 系统通知归 app 层。

### 修复
- **网关事件映射对不上**：后端发 `start` / `text` / `tool` / `result{output}`，
  而 Dart 端认的是 `tool_use` / `tool_done` / `tool_failed` / `result{text}` —— 工具调用和
  结束标记在链路上直接丢了。后端改成发 kit 的 `AgentEvent` 词表（`result` 同时带 `text` 和
  `output`），Dart 端补齐映射；`kit-agent/test/gateway_protocol_test.dart` 用假 SSE 钉住每种事件。
- **`sessionId` 取不到**：续接用的 sessionId 之前从 `result` 里读，而后端从来不发 ——
  现在由 `start` 事件带，Dart 端改从 `start` 取，续接才真正生效。
- **根 `pubspec.yaml` 的 workspace 成员**：从逐个列包改成 `apps/*` 通配，新 app 不用改根 pubspec
  （新 app 的 pubspec 必须写 `resolution: workspace`）；`chat-demo` 移出「底座」名单。
- **`verify_contract.py` 不写死文件名**：动作表改成按约定找（`lib/**/*actions*.dart` /
  `miniprogram/logic/**/*actions*.js`），app 换文件名不用改这个脚本。
- **`verify_layers.py` 漏了 `export`**：只看 `import` 的话，`export 'package:app/...'` 能绕过分层检查。
- **旧构建残留清理**：`kit-membership/api/desktop/kit-membership.api`、`kit-membership/build.gradle.kts`
  删除；`rules/COMPONENT_SPEC.md` 里的旧版代码示例换成 Flutter 实现的真签名。
- **子模块门禁丢了**：文档写着 `ci.sh` 有一道 `submodules` 门禁，脚本里其实没有 —— 补回
  `scripts/checks/submodules.sh`（`verify` 会跑），CI 的 `verify` job checkout 带 `submodules: true`。
- **base-guard 没豁免子模块路径**：文档说挪子模块指针不算「改底座」，脚本里没这条 —— 补上；
  顺带修掉「clone 没带 `--recurse-submodules`」时子模块目录显示成已删除的误报。
- **`install-kit.sh` 的悬空引用**：该脚本在迁移时已删，`skills/README.md` / `rules/SUBMODULES.md`
  里还写着它 —— 改成按 fork 模式说明怎么拷 skill。
- **`ci.yml` 里多出来的一道 `base-guard` job**（迁移时误加）：和 `.github/workflows/base-guard.yml`
  重复，且有两个问题 —— 上游自己改底座的 PR 会在它上面误报红；更要命的是它用 `pull_request` 触发、
  checkout 的是 PR 的代码，fork 改一下 `check-base-unchanged.sh` 就把自己放过去了（正是
  `base-guard.yml` 用 `pull_request_target` 要避开的洞）。删掉，底座保护只留 `base-guard.yml` 一处。
- **`.github/actions/setup-gradle` 删除**：旧时代的 composite action，迁移后没有任何 workflow
  引用它 —— Flutter 用 `subosito/flutter-action`，不需要它。
- **旧实现残留清理**：底座里约 100 处「对应旧版某类」的对照注释、README 的旧版对照表、
  CHANGELOG 的旧实现历史段全部删除；`FLUTTER_MIGRATION.md` 改写为「未迁组件清单」；
  `.github/CODEOWNERS` 里指向已删除目录（`/kit-agent-koog/`）和已不存在的锁文件
  （`/gradle/libs.versions.toml`）的死规则修正。
- **规范里的旧实现 API 清干净**：`rules/GOOGLE_STYLE.md` / `rules/COMPONENT_SPEC.md` 里
  一整套只存在于旧实现的动效 API（`fastSpatial()` / `NavTransitions` / `LocalReducedMotion` /
  `Modifier.animateItem` / `M3Motion.fadeThrough()` 等）与 Kotlin 代码块，按 Dart 侧真实实现
  重写（`M3Motion` 时长 / 曲线令牌、`motionDuration`、`CollapsibleSection`、
  `AnimatedContentSwitch`、`KitTheme.reducedMotionOf`）；`skills/README.md` 里指向旧目录树的
  动效令牌路径改正；`scripts/_template.py` 里没人用的 `escape_kotlin` 删除。

### 文档
- **`docs/DEMO.md` 按批次 A 现状改写（2026-12-25）**：「demo 刻意没做的」表删掉已过时的
  「数据落盘」「深链」两行，改为 Web 端持久化、远程推送（明确与本地通知分开）、通知动作真机验证、
  通知文案本地化；新增「本地通知与提醒（已接）」小节（权限时机、调度落盘 / 重启恢复、待办同步、
  动作按钮、平台支持表、权限区分与未实机验证说明）；更正引导 / 数据落盘 / 通知页仍用内存实现的
  旧说法；更新文件与测试速查表。
- **新增 `docs/` 文档体系**（2026-12-24）：把散在各处的说明性文档收成一份地图。
  - `docs/README.md` —— 文档地图（按「教程 / 怎么用 / 参考 / 为什么」四类分）。
  - `docs/GETTING-STARTED.md` —— **按角色的阅读路径** + 30 分钟上手时间表 + 最容易踩的坑。
    仓库文档齐全但**没有入口**，新来的不知道从哪读起，这篇补上这个缺口。
  - `docs/DEMO.md` —— demo 走查：四个页签各演示底座的哪块机制、三条主线怎么跑通
    （低摩擦捕获 / 写操作有退路 / 多入口一致）、demo 刻意没做什么。
  - `docs/PRODUCT-SHELL.md` —— **产品外壳契约的正式规范**：三条准入判据、iOS Trace 能力的
    **迁移进度表**（已落地 / 待做 / 刻意不做）、三条纪律、**反例**（哪些不该进底座）、
    把一个新能力剥进底座的操作流程。此前这套判据只散在 `rules/KIT-NOTES.md` 〇.o 和
    CHANGELOG 的一段散文里。
  - `docs/ENVIRONMENT.md` —— 各端前置条件矩阵 + **症状 → 根因对照表**
    （iOS 三个坑、子模块空目录、workspace 解析、代理等）。
  - `docs/RELEASING.md` —— 版本号规则、封版六步、破坏性变更怎么写、下游怎么对齐。
  - `docs/adr/` —— 18 篇架构决策记录（背景 / 决策 / 后果 / **备选方案与为什么不选**）。
    把「为什么不那样做」从 `rules/KIT-NOTES.md` 的散文里拆出来，变成可检索的决策记录。
- **新增根目录 `CLAUDE.md`** —— AI agent 的入口：先读哪几份、哪些是硬约束（会被门禁拦）、
  哪些是设计纪律（评审拦）、常见任务怎么做。此前给 AI 的规范只有
  `rules/CLAUDE.template.md`（那是给新 app 抄的模板），agent 进来不会自动加载任何东西。
- **`README.md` 加「文档地图」一节**，并在快速开始、产品外壳契约两处加了指路；
  开头补一句「微信小程序端是另一套纯 JS 客户端」，免得让人以为小程序也是 Dart 产物。
- **`CONTRIBUTING.md` 加「写文档」一节**：什么改动该写在哪篇；并明确
  **`docs/` 和 `CLAUDE.md` 不在底座保护范围内**（下游可自由改、可加自己的文档），
  而 `README.md` / `ARCHITECTURE.md` 是底座路径。
- **`CHANGELOG.md` 修一处结构错**：未发布段里第二个 `### 新增` 改成 `### 新增（续）`。
- **清掉 KMP 时代的残留描述与垃圾**（2026-12-24）：仓库已是纯 Flutter/Dart，
  旧实现的痕迹只剩几处文字和几个文件，顺手清干净。
  - `SECURITY.md` 的漏洞上报链接指向一个已不存在的旧仓库名（`KMP-Skill-APP`），
    改成当前的 `Amazing-APP-Base` —— 那个链接点进去是 404。
  - `FLUTTER_MIGRATION.md` / `rules/COMPONENT_SPEC.md` 里指向 Windows 盘符的
    旧备份路径（`E:/...kmp-legacy-backup/`）改成「仓库外的旧实现备份」；
    `docs/adr/ADR-0012` 里「KMP 时代那套 expect/actual」改成「旧实现那套」。
  - `apps/demo/android/gradle.properties` 的注释还写着旧 Windows 路径，
    改成当前路径说明（路径含空格这个前提没变，绕行方案照旧）。
  - 根 `pubspec.yaml` 的包名 `android_kit_workspace`（KMP 时代的旧名）
    改成 `amazing_app_base_workspace`。
  - 删掉根目录残留的临时文件 `询问自动睡眠定时功能.miora` 与空目录 `apps/demo/build 2`。
  - `apps/demo/pubspec.yaml` 补上 `timezone` 依赖声明（`reminder_service.dart`
    直接 import 它，之前只靠传递依赖，静态分析会报 `depend_on_referenced_packages`）。
