# 系统朗读（TTS）契约

底座提供「整条回答朗读」的通用能力：**纯 Dart 契约与状态机在 `kit.dart`，Flutter
平台通道实现在 `kit_ui.dart`，原生发声由各 app 的 iOS / Android / macOS Runner
注册同名通道实现**。下游不自造一套 TTS 服务。

## 分层

| 层 | 位置 | 内容 |
|---|---|---|
| 文本处理 | `kit/lib/src/tts/tts_text.dart`（`kit.dart`） | `TtsText.prepare` 去 Markdown 记号、跳围栏代码块；`TtsText.chunk` 长文本分段（默认 400 字符/段，优先句末标点，单句超长再硬切）；`TtsLanguage.resolve` 按内容脚本判语言，判不出跟 app 语言（BCP-47，不写死中文） |
| 平台契约 | `kit/lib/src/tts/tts_service.dart`（`kit.dart`） | `TtsService`（`speak` / `stop`）、`TtsUnavailableException`、`TtsPlaybackState`、`TtsPlayer`（同一时刻只播一条、分段推进、状态回调、开始读另一条先停旧的、无文字返回 `false`）、`MemoryTtsService`（测试/降级） |
| 通道实现 | `kit/lib/src/tts/method_channel_tts_service.dart`（`kit_ui.dart`） | `MethodChannelTtsService('kit/tts')`：缺通道/平台报错转 `TtsUnavailableException`，`stop` 静默容错 |

## 通道协议（原生侧）

通道名：`kit/tts`。

- `speak` 参数 `{text: String, language?: String}`：`language` 是 BCP-47 标签
  （如 `zh-CN` / `zh-TW` / `ja-JP` / `en-US`，可为空走系统默认）。**该段播完或被
  `stop` 打断后 `result` 才完成**（`result(nil)`）；初始化失败 / 不支持返回
  `FlutterError`。
- `stop` 无参数：停止当前朗读，并让挂起的 `speak` 结果完成；没有在播也成功。

实现参考（下游 Runner）：

- iOS：`AVSpeechSynthesizer` + `AVSpeechSynthesizerDelegate`（`didFinish` / `didCancel`
  完成挂起的 `FlutterResult`）；
- Android：`android.speech.tts.TextToSpeech` + `UtteranceProgressListener`
  （`onDone` / `onError` / `onStop` 在主线程完成挂起的 `Result`）；
- macOS：`AVSpeechSynthesizer`（同一套 Swift 逻辑）；
- 无原生实现的平台：`MissingPluginException` → `TtsUnavailableException`，调用方
  给「当前设备不支持朗读」提示，不卡在朗读态。

## 最小接线

```dart
final player = TtsPlayer(const MethodChannelTtsService());
player.addListener(() => setState(() {}));
// 点朗读：在播则停，否则从该回答 Markdown 原文开始读
final ok = await player.toggle(
  itemId: message.id,
  text: message.text,
  languageTag: TtsLanguage.resolve(message.text, appLanguageTag: 'zh-CN'),
);
if (!ok) showAppNotice(context, message: nothingToReadLabel);
// 离开页面 / 重生成 / 编辑提问时：await player.stop();
```

状态：`player.state`（`isSpeaking` / `isSpeakingItem(id)` / `chunkIndex` /
`chunkCount`）驱动「朗读中 / 停止」按钮态。文本口径：围栏代码块整块跳过，
行内代码、标题、列表、链接只念文字，多处空白压成单个空格。

## 测试

- `kit/test/tts/tts_test.dart`：去壳/跳代码块/分段/语言选择/状态机（单条、切条、
  停止、无文字、不可用、dispose）。
- `kit/test/tts/method_channel_tts_service_test.dart`：通道参数透传、缺通道与
  平台报错转 `TtsUnavailableException`。
