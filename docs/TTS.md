# 系统朗读（TTS）契约

底座提供两档系统朗读能力，同属一套契约、共用同一条 `kit/tts` 通道：

1. **整答朗读**（批 B）：`TtsService` / `TtsPlayer` / `TtsText`——把一条 Markdown 回答去壳分段念出来；
2. **播客级朗读**（2027-01-02）：`TtsQueueController` / `TtsQueueEngine` / `TtsDocument` /
   `TtsTextNormalizer` / `TtsProgress` / `TtsError`——逐句队列、事件流、暂停/跳句/倍速、
   进度记忆、错误分类。云端 TTS 二期实现同一套 `TtsQueueEngine` 接口即可接入，**不另起第二套 TTS**。

纯 Dart 契约与状态机在 `kit.dart`，Flutter 平台通道实现在 `kit_ui.dart`，原生发声由各
app 的 iOS / Android / macOS Runner 注册同名通道实现（demo Runner 是底座活文档）。
旧 `TtsService` / `TtsPlayer` API 与行为**不变**（DayGet 整答朗读零改动不回退）。

## 分层

| 层 | 位置 | 内容 |
|---|---|---|
| 旧：文本处理 | `kit/lib/src/tts/tts_text.dart`（`kit.dart`） | `TtsText.prepare` 去 Markdown 记号/跳围栏代码块；`TtsText.chunk` 长文本分段（默认 400 字符/段）；`TtsLanguage.resolve` 按内容脚本判语言 |
| 旧：平台契约 + 单条播放器 | `kit/lib/src/tts/tts_service.dart`（`kit.dart`） | `TtsService`（`speak`/`stop`）、`TtsUnavailableException`、`TtsPlaybackState`、`TtsPlayer`、`MemoryTtsService` |
| 旧：通道实现 | `kit/lib/src/tts/method_channel_tts_service.dart`（`kit_ui.dart`） | `MethodChannelTtsService('kit/tts')`：`speak` / `stop` |
| 新：基础类型 | `kit/lib/src/tts/tts_types.dart`（`kit.dart`） | `TtsVoice` / `TtsVoiceQuality`、`TtsCapabilities`、`TtsRate`（五档）、`TtsRateCalibration`、`TtsDuration`、`TtsErrorCategory` / `TtsError`、`TtsRemoteCommand` |
| 新：切句文档 | `kit/lib/src/tts/tts_document.dart`（`kit.dart`） | `TtsSentence`（朗读文本/显示文本/UTF-16 range/段落/预计时长）、`TtsDocument`（`fromText` / `reconstructSource` / `rangesMatchDisplay` / `sentenceStartOffsetsMs`）、`TtsSegmenter`、`TtsPlaybackOptions`（句间/段落停顿）、`TtsContentHash`（FNV-1a 32 位） |
| 新：文本规范化 | `kit/lib/src/tts/tts_text_normalizer.dart`（`kit.dart`） | `TtsTextNormalizer.normalize` → `TtsNormalizedText{displayText, spokenText}`（规则见 `docs/PODCAST.md`） |
| 新：进度记忆 | `kit/lib/src/tts/tts_progress.dart`（`kit.dart`） | `TtsProgress`、`TtsProgressStore` / `MemoryTtsProgressStore`、`TtsProgressResolver`（哈希不一致回退最近段落起点） |
| 新：引擎 + 原始回调闸门 | `kit/lib/src/tts/tts_engine.dart`（`kit.dart`） | `TtsQueueEngine`、`TtsQueueRequest`、`TtsEngineUtterance`、事件 `TtsEngineEvent`、原始回调 `TtsRawEvent`、`TtsRawCallbackGate`（spike 两坑）、`FakeTtsQueueEngine` |
| 新：队列控制器 | `kit/lib/src/tts/tts_queue_controller.dart`（`kit.dart`） | `TtsQueueController`、`TtsPlaybackPhase`、`TtsQueueEvent`（`onSentenceStart` / `onSentenceFinish` / `onWordRange` / `onQueueFinished` / `onStateChanged` / `onError`，以事件流 + 监听器提供） |
| 新：通道实现 | `kit/lib/src/tts/method_channel_tts_queue_engine.dart`（`kit_ui.dart`） | `MethodChannelTtsQueueEngine('kit/tts')`：`engine.*` 命名空间 + `event` 回调 |
| 文案 | `kit/lib/src/i18n/kit_strings_tts.dart`（`kit_ui.dart`） | `KitStringsTts`：9 类 TTS 错误 + 4 类脚本解析拒绝文案（四语言），`ttsErrorFor(messageKey)` / `podcastParseErrorFor(messageKey)` |

## 播客级 TTS 契约 API 清单

```dart
// 引擎接口（系统 TTS 先行；云端 TTS 二期实现同一接口）
abstract interface class TtsQueueEngine {
  TtsCapabilities get capabilities;         // 句级/词级回调、后台、真暂停、倍速档、engine
  Stream<TtsEngineEvent> get events;
  Future<List<TtsVoice>> listVoices();
  Future<void> speakQueue(TtsQueueRequest request);
  Future<void> pause();
  Future<void> resume();
  Future<void> stop();
  Future<void> setRate(TtsRate rate);
  Future<void> dispose();
}

// 控制器（UI 只对接它）
class TtsQueueController {
  TtsQueueController(TtsQueueEngine engine, {TtsPlaybackOptions options});
  TtsPlaybackPhase get phase;               // idle/loading/playing/paused/stopped/finished/error/restarting
  TtsDocument? get document;
  int? get currentSentenceIndex;
  int? get lastSentenceIndex;
  TtsRate get rate;
  TtsError? get error;
  TtsCapabilities get capabilities;
  Stream<TtsQueueEvent> get events;         // 见下
  void addListener(void Function() listener);
  Future<void> load(TtsDocument document, {TtsRate? rate, TtsVoice? voice});
  Future<bool> play({int startIndex = 0});
  Future<void> pause();
  Future<void> resume();
  Future<void> stop();
  Future<void> jumpTo(int sentenceIndex);
  Future<void> next();
  Future<void> previous();
  Future<void> setRate(TtsRate rate);
  Future<void> handleRemoteCommand(TtsRemoteCommand command);
  TtsProgress? snapshotProgress({DateTime? now});
  void dispose();
}
```

事件流 `TtsQueueEvent`（sealed）：

| 事件 | 载荷 | 说明 |
|---|---|---|
| `TtsStateChangedEvent` | `previous` / `current` | 每次相位迁移 |
| `TtsSentenceStartEvent` | `sentenceIndex` | 当前句**只认 start（didStart）** |
| `TtsSentenceFinishEvent` | `sentenceIndex` / `reason(completed|cancelled)` | cancel 是终态 |
| `TtsWordRangeEvent` | `sentenceIndex` / `start` / `end` | UTF-16 偏移，相对该句**朗读文本（spokenText）**；系统无词级回调时不会发（Android / `wordCallbacks=false`） |
| `TtsQueueFinishedEvent` | — | 队列自然播完（整队取消不算） |
| `TtsErrorEvent` | `TtsError` | 分类 + `recoverable` + `messageKey` |

### 状态机

```
idle → loading → playing ⇄ paused → stopped | finished | error
                 ↑   │
                 └ restarting（jumpTo / next / previous / setRate 过渡态）
```

语义口径：

- `play({startIndex})`：从 `startIndex` 到文末整队交给引擎（入队条目带绝对句 index、`postDelayMs`、
  `startOffsetMs`）；空文档 → `error(textEmpty)`；
- `pause` / `resume`：仅 `playing` / `paused` 有效，其余状态忽略；
- `jumpTo` / `next` / `previous`：播放中/暂停中 → `restarting` → stop 旧队列 → 从目标句重入队 → `playing`；
  未在播时等价于 `play(startIndex: target)`；`next` 在末句不动，`previous` 在首句从头重播该句；
- `setRate`：**stop 后从当前句重入队，当前句从句首重播**（句中无缝变速不做）；暂停中切倍速保持
  `paused` 且恢复时也从当前句句首开始（重入队请求带 `startPaused: true`，原生在 `engine.queue`
  调用内直接停在暂停态、不先起音）；同档位 no-op；未播放时只更新档位；
- `stop`：为正在播的那句补发 `sentenceFinish(cancelled)`，状态进 `stopped`；之后迟到的平台回调忽略；
- 打断：`interruptionBegan` 时 `playing → paused`；`interruptionEnded(shouldResume=true)` 且非用户主动
  暂停 → `playing`；用户主动暂停后打断结束不自动恢复；原生 iOS 只在「确由在播触发」的打断 began
  才置 `ttsPausedByInterruption`（手动暂停后被打断不会自行续播）；
- 路由离开（`routeUnavailable`，耳机拔出）：映射为独立的 `TtsEngineRouteUnavailableEvent`，
  `playing → paused` 但**不记打断暂停**，之后 `interruptionEnded(shouldResume=true)` 也不会自动恢复
  （与原生 route 分支不置位对齐）；
- 远程命令 `handleRemoteCommand`：`play` / `pause` / `toggle` / `next` / `previous` /
  `seek(positionMs→最近句)`（按 `sentenceStartOffsetsMs` 定位）；
- 错误：`TtsEngineException` / 引擎 error 事件 → `error` 相位 + `TtsErrorEvent`；用户文案只经
  `KitStringsTts.ttsErrorFor(error.messageKey)` 取，原始错误只进 `debugDetail` 日志。

### 倍速校准表与时长常数

| UI 档位 | `TtsRate` | 名义倍速 | iOS 引擎 rate（`AVSpeechUtterance.rate`） | iOS 实测倍速 |
|---|---|---|---|---|
| 0.75× | `x075` | 0.75 | **0.2**（引擎下限） | ~0.79× |
| 1× | `x100` | 1.0 | **0.5** | 1.0× |
| 1.25× | `x125` | 1.25 | **0.55** | 1.42× |
| 1.5× | `x150` | 1.5 | **0.6**（取更接近 1.5× 者） | 1.74× |
| 2× | `x200` | 2.0 | **0.65**（插值 ≈ 2.0×，**待真机复测**） | ~2.0× |

- 依据：2026-12-31 模拟器 spike（`AVSpeechUtterance.rate` 非线性；`TtsRateCalibration.iosBasis`）。
- Android `TextToSpeech.setSpeechRate` 是**线性倍率**，直接传名义倍率
  `{0.75, 1.0, 1.25, 1.5, 2.0}`，不复用 iOS 数值；实际听感**待真机复测**（`androidBasis`）。
- 时长预估：`TtsDuration.secondsPerCharAt1x = 0.228`（spike 实测 0.224–0.232 秒/字取中点）；
  `estimateMs(text, rate)` 按字数 × 0.228 / 名义倍速；`sentenceStartOffsetsMs` 给累计时间轴。
- 目标字数（供批 2 prompt）：`charsForMinutes` 5→**1316** / 10→**2632** / 15→**3947**；
  prompt 取整百：`targetCharsForMinutes` 5→**1300** / 10→**2600** / 15→**3900**（±10%）。

### 错误分类

| 分类 | recoverable | messageKey | 场景 |
|---|---|---|---|
| `engineUnavailable` | false | `tts.error.engineUnavailable` | 无引擎 / 通道缺 / 无中文语音包 → 引导系统设置 |
| `voiceUnavailable` | true | `tts.error.voiceUnavailable` | 音色不可用 → 回退默认中文音色 |
| `audioSession` | true | `tts.error.audioSession` | AVAudioSession / 音频焦点失败 |
| `interrupted` | true | `tts.error.interrupted` | 系统打断，可恢复 |
| `textEmpty` | false | `tts.error.textEmpty` | 没有可朗读文字 |
| `sentenceTooLong` | false | `tts.error.sentenceTooLong` | 单句超平台上限/`speak` 失败 |
| `rateClamped` | true | `tts.error.rateClamped` | 倍速被钳到边界 |
| `cancelled` | true | `tts.error.cancelled` | 主动取消 |
| `unknown` | false | `tts.error.unknown` | 未归类 |

平台错误码映射见 `TtsError.fromPlatformCode`（`engine_unavailable` / `tts_init_failed` /
`voice_unavailable` / `audio_session_failed` / `interrupted` /
`text_empty` / `sentence_too_long` / `rate_clamped` / `cancelled` 等）。

## 通道协议（原生侧，通道名 `kit/tts`）

### 旧：整答朗读（保持兼容）

- `speak` 参数 `{text: String, language?: String}`：该段播完或 `stop` 后 `result(nil)`；
- `stop` 无参数：停止当前朗读并完成挂起 `speak`。

### 新：播客级队列（`engine.*` 命名空间，同一通道）

Dart → 原生：

| 方法 | 参数 | 返回 |
|---|---|---|
| `engine.listVoices` | — | `List<{id,name,languageTag,quality,isOffline}>` |
| `engine.queue` | `{generation:int, items:[{index,text,postDelayMs,startOffsetMs}], rate:double(已校准引擎值), ratePreset:String, title?, language?, voiceId?, estimatedDurationMs, startPaused:bool}` | `nil`（`startPaused=true`：本次调用内直接把队列停在暂停态，不先起音） |
| `engine.pause` / `engine.resume` / `engine.stop` | — | `nil` |
| `engine.setRate` | `{rate:double, ratePreset:String}` | `nil`（只更新后续入队；控制器负责 stop+重入队） |

原生 → Dart：同一 channel 调 `event`，载荷 map：

| `type` | 载荷 | 说明 |
|---|---|---|
| `start` / `finish` / `cancel` / `pause` | `generation,index` | 原始 delegate 回调原样上报（pause 会多 idx 触发，由 Dart 闸门丢弃） |
| `word` | `generation,index,start,end` | UTF-16 偏移（相对朗读文本） |
| `queueDone` | `generation` | 队列自然播完 |
| `error` | `generation,code,message` | `code` 用上面的语义化错误码；`message` 只进日志 |
| `interruptionBegan` / `interruptionEnded` | `generation[,shouldResume]` | 打断 |
| `routeUnavailable` | `generation` | 耳机拔出（暂停、不自动恢复；契约单列为路由暂停事件，不记打断暂停） |
| `remote` | `command(play|pause|toggle|next|previous|seek), positionMs?` | 锁屏/控制中心/线控命令 |

**spike 两个坑（Dart `TtsRawCallbackGate` + 原生两侧双保险，单测模拟）**：

1. **cancel 是终态**：`stopSpeaking` 对队列每句先 `didCancel` 再 `didFinish`；cancel 后同一句的
   finish/pause/word 全部抑制（原生在 cancel 时移出 utterance 表，Dart 闸门再兜一道）；
2. **pause 多 idx 不采信**：`didPause` 对当前句 + 所有排队句都触发；闸门丢弃 pause 事件，
   **当前句只认 `didStart`**（word 回调只接受已 start 的当前句）。

### iOS 原生实现（demo Runner `apps/demo/ios/Runner/AppDelegate.swift`）

- `AVSpeechSynthesizer` 逐句队列：每句 `AVSpeechUtterance(rate=校准值)` + `postUtteranceDelay`
  （`postDelayMs` = 句间/段落停顿）；新队列先 `stopSpeaking(.immediate)`，旧 utterance id 不在新表里，
  迟到回调自然忽略；
- `AVAudioSession`：`.playback` + mode `.spokenAudio`，队列开始前 `setActive(true)`；配置失败上报
  `audio_session_failed`；
- `UIBackgroundModes = [audio]`：声明在**底座 demo 的 `apps/demo/ios/Runner/Info.plist`**（底座活文档位置）。
  **下游 app（DayGet 批 3）需在自己的 `ios/Runner/Info.plist` 同步加同一项**；
- `MPNowPlayingInfoCenter`：标题（`title`）、时长预估（`estimatedDurationMs`）、elapsed 估算
  （按当前句 `startOffsetMs` + 计时器 0.5s 刷新）、`playbackRate`（按 `ratePreset` 折算的
  名义倍速，如 1.5×→1.5、暂停 0.0；`now_playing` 日志同口径，不再写死 1.00）；
- `MPRemoteCommandCenter`：play / pause / togglePlayPause / nextTrack / previousTrack /
  changePlaybackPosition（秒→毫秒）→ `remote` 事件交 Dart 控制器处理；
- `AVAudioSession.interruptionNotification`：began 且**确由在播触发**（`synth.isSpeaking`）→
  置 `ttsPausedByInterruption` + 暂停 + `interruptionBegan`（手动暂停态被打断不置位，打断结束
  不会自行续播）；ended 且 `shouldResume` 且确为打断暂停 → 恢复 sound +
  `interruptionEnded(shouldResume:true)`；
- `AVAudioSession.routeChangeNotification`：`oldDeviceUnavailable`（耳机拔出）→ 暂停 +
  `routeUnavailable`（不置 `ttsPausedByInterruption`，不自动恢复）；
- `engine.queue` 带 `startPaused=true`：**不立即 `synth.speak`**，先把待播句暂存，等
  `engine.resume` 才真正入队发声（实测 speak 后立即 pauseSpeaking 仍会触发 `didStart`，
  可能先起音；暂存待播做到暂停期间零回调零起音）；`engine.stop`/新队列/旧朗读会清暂存；
- 词级回调：`willSpeakRangeOfSpeechString` → `word` 事件。

### Android 原生实现（demo Runner `TtsEngineAdapter.kt` + `TtsPlaybackService.kt`）

- `TextToSpeech` + `UtteranceProgressListener`；`AudioAttributes(USAGE_MEDIA, CONTENT_TYPE_SPEECH)`；
- 逐句串联（`QUEUE_FLUSH` 单句 + `Handler` 按 `postDelayMs` 延迟下一句）——系统 `TextToSpeech`
  无逐句延迟参数，用串联补齐停顿层次；
- **暂停语义近似**：系统 `TextToSpeech` 没有暂停 API；`engine.pause` 停掉当前句、`engine.resume`
  从**当前句句首**重播（能力声明 `supportsPauseResume=false`，`wordCallbacks=false`）；
- 音频焦点：`AudioFocusRequest`（API 26+）/ 旧 API 兼容；`LOSS_TRANSIENT` → 暂停 +
  `interruptionBegan`，`GAIN` → 恢复 + `interruptionEnded(shouldResume:true)`，`LOSS` → 暂停不自动恢复；
- `MediaSession`（PlaybackState + Metadata + Callback）→ `remote` 事件；
- 前台服务 `TtsPlaybackService`（`foregroundServiceType="mediaPlayback"`，MediaStyle 通知挂
  MediaSession token），只在队列播放期间存活；暂停/恢复时原地刷新通知（文案 Playing/Paused、
  `ongoing` 随播放态）与 `PlaybackState`（PAUSED/PLAYING），`engine.queue(startPaused=true)`
  直接以暂停态启动前台通知（不起播）；
- 旧整答朗读 `speak` 的 `onDone` 按 `legacyUtteranceId` 校验，连续两次 `speak` 时旧句迟到的
  `onDone` 不会提前完成新请求；
- 引擎/语音包缺失降级：`TextToSpeech` 初始化失败 → `tts_init_failed`；语言不可用先退回系统默认语言，
  仍不可用 → `engine_unavailable`；
- `<queries>` 声明 `android.intent.action.TTS_SERVICE`（Android 11+ 包可见性）。

**Android 需同步的 manifest 项（底座 demo 已声明，下游 DayGet 批 3 同步、批 4 补 POST_NOTIFICATIONS）**：

```xml
<uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK"/>
<uses-permission android:name="android.permission.WAKE_LOCK"/>
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
<application>
  <service android:name=".TtsPlaybackService"
           android:exported="false"
           android:foregroundServiceType="mediaPlayback"/>
</application>
<queries>
  <intent><action android:name="android.intent.action.TTS_SERVICE"/></intent>
</queries>
```

**Android 13+（targetSdk ≥ 33）通知权限**：`POST_NOTIFICATIONS` 是运行时权限——只声明不请求时
通知栏 MediaStyle 通知与锁屏/控制中心媒体卡片不会显示（前台服务照常运行、播放不受影响）。
下游 app 若没有其他通知插件，需在**首次开播时**（API 33+、尚未授权、且此前没问过）用
`Activity.requestPermissions([POST_NOTIFICATIONS])` 请求；用户拒绝时保持可播放、不崩、不再反复弹
（持久化「已问过」标记，已授权则每次只查 `checkSelfPermission`），授权成功后对进行中的队列补发
一次通知。DayGet 批 4 的参考实现：`MainActivity.kt` 的 `dayget/notifications`
通道（`ensureNotificationPermission`，返回 `granted`/`denied`/`pending`）+ Dart
`PlaybackNotificationPermission.ensureOnFirstPlay()`（首次开播触发、拒绝弹一次降级提示）。

## 最小接线（播客）

```dart
final controller = TtsQueueController(MethodChannelTtsQueueEngine());
controller.addListener(() => setState(() {}));
controller.events.listen((event) { /* 高亮 / 进度 / 日志 */ });
final doc = episode.toTtsDocument();         // 或 TtsDocument.fromText(...)
await controller.load(doc, rate: TtsRate.x100);
final resume = TtsProgressResolver.resolve(
  progress: await progressStore.load(doc.id),
  document: doc,
);
await controller.play(startIndex: resume.sentenceIndex);
// 暂停/继续/上一句/下一句/跳句/倍速：
await controller.pause(); await controller.resume();
await controller.previous(); await controller.next(); await controller.jumpTo(i);
await controller.setRate(TtsRate.x125);
// 进度落盘（app 层实现 TtsProgressStore）：节流写 controller.snapshotProgress()
```

demo 探针页：`apps/demo/lib/tts/tts_probe_page.dart`，路由 `/tts`（逐句高亮、暂停/继续、
上一句/下一句、点句跳转、五档倍速、结构化 `[TTS-PROBE]` 日志）。

## 测试

- 旧契约回归：`kit/test/tts/tts_test.dart`、`kit/test/tts/method_channel_tts_service_test.dart`（未改）；
- 新契约：`kit/test/tts/tts_contract_test.dart`（音色/能力/校准表/时长/错误）、
  `tts_normalizer_test.dart`（spike 存疑清单用例集）、`tts_document_test.dart`（切句/range 还原/
  长句拆分/代理对/停顿）、`tts_progress_test.dart`（哈希回退）、`tts_engine_gate_test.dart`
  （cancel 终态 / pause 多 idx / 代次）、`tts_queue_controller_test.dart`（状态机/跳句/倍速/
  打断/远程命令）、`method_channel_tts_queue_engine_test.dart`（通道协议）、
  `kit/test/podcast/podcast_script_test.dart`（脚本模型/校验/降级/prompt）、
  `kit/test/i18n/kit_strings_tts_test.dart`（四语言文案键）。

## 待真机清单（模拟器证明不了，批 3 汇总交用户）

- 锁屏/控制中心 Now Playing 显示与远程按钮（play/pause/toggle/next/previous/seek）实机操作；
- 来电/闹钟/Siri/其它音频打断（interruption began/ended + shouldResume）真实行为；
- 耳机拔出（routeChange oldDeviceUnavailable）与蓝牙耳机切换；
- 真实听感：iOS 校准表（尤其 2× → rate 0.65 是否 ≈2.0×、0.75× 被引擎下限拉到 ~0.79×）、
  句子停顿层次是否自然；
- 文本规范化读法听感：`SQLite`→`S Q 莱特`、`FFmpeg`→`F F M P E G`、`API`→`接口`、
  版本号/日期读法是否自然；
- 中英文音色包安装/缺失（无中文语音包时的 `engineUnavailable` 引导）；
- Android：真实机锁屏/MediaSession/前台服务（Android 14+ 前台服务限制）、音频焦点
  打断恢复、暂停近似（从句首重播）听感、`setSpeechRate` 档位听感（线性假设待复测）——Android
  模拟器已实证可播（Google TTS，见 `~/dayget-podcast-batch1-shots-20270102/android-emulator-probe-log.txt`），
  但 spike Android 证据较薄，锁屏/打断**未验**。
