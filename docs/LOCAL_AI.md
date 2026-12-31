# 本地 AI（端侧模型）接入指南

> 检查点 1（2026-12-31）：**纯 Dart 抽象层 + kit UI + demo 样板**。
> 没有真模型推理，也不含 iOS / Android 原生实现（检查点 2）。demo 用
> `FakeLocalModelPlatform` 驱动全部状态与对话流；真模型推理未验证。

## 0. 先分清：`Local*` 与 `AgentMode.local`

| 名字 | 含义 | 说明 |
|---|---|---|
| `AgentMode.local`（既有） | **端上直连云端 API**（API Key 在端上） | 不是本地推理，模型仍在云端 |
| `LocalModelProvider` / `LocalModelPlatform` / `LocalModelAgentRuntime` / `LocalFirstAgentRuntime`（本层） | **端侧模型推理**（模型文件在本机，不联网） | 统一 `Local*` 前缀，避免误配 |

本地推理**不上传**输入与输出；但同意门、地区门控、远程关停、用户总开关仍照常生效（见 §6）。

## 1. 组成

### kit-agent（纯 Dart，无 Flutter）

| 文件 | 内容 |
|---|---|
| `local_model_spec.dart` | `LocalModelSpec`：模型规格 + `validationErrors()/validate()` |
| `local_model_state.dart` | `LocalModelState` 密封类：五态 + 可选 error |
| `local_generation_options.dart` | `LocalGenerationOptions`：输出上限 / 超时 / 输入截断 |
| `local_model_provider.dart` | `LocalModelProvider` 抽象 + `LocalGenerationRequest` / `LocalDeviceSupport` |
| `local_model_platform.dart` | `LocalModelPlatform` 平台桥抽象 + `LocalPlatformStatus` / `LocalPlatformEvent` + `UnsupportedLocalModelPlatform` |
| `local_routing_policy.dart` | `LocalRoutingPolicy`：`localOnly` / `localPreferred` / `cloudOnly` |
| `local_model_state_machine.dart` | 状态机（事件驱动、非法迁移忽略） |
| `local_model_manager.dart` | `PlatformLocalModelProvider`：平台桥 → `LocalModelProvider`（截断/超时/清洗/状态机） |
| `local_model_availability.dart` | `applyLocalModelStateToAvailability()`：五态 → `AiAvailabilityController` 信号 |
| `local_model_agent_runtime.dart` | `LocalModelAgentRuntime`：本地 provider 适配成 `AgentRuntime`（仅本地） |
| `local_first_agent_runtime.dart` | `LocalFirstAgentRuntime`：本地 + 云端路由与回退 |
| `fake_local_model_platform.dart` | `FakeLocalModelPlatform` + `FakeLocalReply` + 示例规格 `fakeLocalModelSpec` |

`SkillDefinition` 新增可选 `localOptions`（单 skill 覆盖场景参数，默认 null）。

### kit（Flutter 层）

- `LocalAiToggleRow`：本地 AI 开关行（复用 `ToggleRow`）
- `LocalAiStatusRow`：五态 + error 状态行（标题 + 原因说明）
- `LocalAiDownloadPrompt`：模型下载提示（模型名 / 大小 / Wi‑Fi 提示 / 下载 / 稍后）
- `LocalAiDownloadProgress`：下载进度（进度条 / 百分比 / 取消）
- 文案：`kit_strings_local_ai.dart`（extension `KitStringsLocalAi`，四语言）；导出在 `kit_ui.dart`
- 说明：仓库的 `kit_strings.dart` 已超 file-size 基线（只减不增），所以新文案沿用
  `kit_strings_ai.dart` 的 extension 写法（四语言并排 + 测试逐条断言），不是抽象类新增成员。

### demo 样板

- `apps/demo/lib/local_ai/local_ai_demo_controller.dart`：假平台 → provider → `LocalFirstAgentRuntime`；默认关闭、默认 `cloudOnly`
- `apps/demo/lib/local_ai/local_ai_chat_page.dart`：`/local-ai` 本地对话演示页
- `apps/demo/lib/settings/demo_settings_page.dart`：设置页「本地 AI」分组 + 「本地 AI 演示控制」分组

## 2. 模型规格 `LocalModelSpec`

| 字段 | 必填 | 说明 |
|---|---|---|
| `id` | ✓ | 稳定 ID（存储目录 / 状态键），非空 |
| `displayName` | ✓ | 展示名 |
| `version` | ✓ | 权重/目录版本 |
| `quantization` | ✓ | 量化格式（如 `4bit`、`q4_K_M`） |
| `sizeBytes` | ✓ | 模型文件总大小（> 0） |
| `sha256` | ✓ | 64 位小写十六进制 |
| `downloadUrl` | ✓ | 必须 `https://` |
| `estimatedRuntimeMemoryBytes` | | 预估运行内存（仅展示/诊断） |
| `minimumPhysicalMemoryBytes` | | 最低物理内存（设备准入；Trace 取 4_500_000_000） |
| `minimumOsVersion` | | 最低系统版本（仅展示/诊断） |
| `licenseName` | | 许可证名（如 `Apache-2.0`） |

`validationErrors()` 返回全部问题，`validate()` 失败抛 `ArgumentError`。真实模型的
下载源 / sha256 / 许可待产品确认；`fakeLocalModelSpec` 是示例值（不可下载）。

## 3. 五态状态机

状态（`LocalModelState`）：`LocalModelNotDownloaded` / `LocalModelDownloading(progress)` /
`LocalModelReady` / `LocalModelDeviceUnsupported(reason)` / `LocalModelThermalThrottled` /
`LocalModelError(message)`。

| 当前态 | 事件 | 新态 |
|---|---|---|
| 任意 | `LocalSupportChecked`（不支持） | `DeviceUnsupported(reason)` |
| 任意 | `LocalSupportChecked`（支持 + 已装 + 发热） | `ThermalThrottled` |
| 任意 | `LocalSupportChecked`（支持 + 已装） | `Ready` |
| 任意 | `LocalSupportChecked`（支持 + 未装） | `NotDownloaded` |
| `NotDownloaded` / `Error` | `LocalDownloadStarted` | `Downloading(0)` |
| `Downloading` | `LocalDownloadProgressed(p)` | `Downloading(clamp(p, 0, 1))`（NaN → 0） |
| `Downloading` | `LocalDownloadFinished` | `Ready` |
| `Downloading` | `LocalDownloadCancelled` | `NotDownloaded` |
| `Downloading` | `LocalDownloadFailed(msg)` | `Error(msg)` |
| 任意 | `LocalDeleted` | `NotDownloaded`（设备不支持时保持 `DeviceUnsupported` 且保留原因） |
| `Ready` | `LocalThermalUpdated(true)` | `ThermalThrottled` |
| `ThermalThrottled` | `LocalThermalUpdated(false)` | `Ready`（其它态不受发热事件影响） |

其余迁移一律忽略（非法迁移为 no-op）。状态只在真的变化时推 `stateChanges`（广播流，不重放当前值，
先读 `state`）。

### 与 `AiAvailabilityController` 的映射

`applyLocalModelStateToAvailability(controller, state)`：

| 本地状态 | `deviceSupported` | `modelReady` | 得到的 `AiAvailabilityReason`（其余信号正常时） |
|---|---|---|---|
| 未下载 / 下载中 / error | true | false | `modelNotReady` |
| 设备不支持 | false | false | `deviceUnsupported` |
| 发热 | true | false | `modelNotReady`（枚举不新增发热值；状态行用 `LocalModelState` 展示发热） |
| 就绪 | true | true | `available`（仍受 consent / 地区 / 远程开关约束） |

**不新增 `AiAvailabilityReason` 枚举值**：避免破坏下游穷尽 `switch`；是否新增列入待拍板。
本地模式不需要云端 API Key，下游在本地模式下应把 `configured` 置 true（否则会卡在 `notConfigured`）。

## 4. 场景参数 `LocalGenerationOptions`

默认值对齐 Trace `LocalAIEngine.swift` 的保守上限（按最大场景取，而不是逐场景复制）：

| 参数 | 默认 | Trace 出处 |
|---|---|---|
| `maxInputChars` | 4000 | `LocalAIEngine.swift:30` `maxInputCharacters = 4_000` |
| `maxOutputTokens` | 512 | `LocalAIEngine.swift:160-186` 场景 256–512 |
| `timeout` | 60s | `LocalAIEngine.swift:188-197` 场景 30/45/60s |

覆盖层级：`LocalModelAgentRuntime(options: 全局默认)` → `SkillDefinition.localOptions`
（单 skill 覆盖）→ `LocalGenerationRequest.options`（直接调 provider 时的单次显式参数）。

- 输入截断按 Unicode code points（`truncateLocalInput`）；Trace Swift `String.prefix(4000)` 按字素簇，
  中文/英文等价，组合 emoji 计数略有差异。
- 输出上限透传到平台桥请求（由原生推理实现生效）；Dart 层不强按字符数截断。
- 超时由 Dart 层 `Stream.timeout` 强制：到时发 `AgentEventError` 并结束本轮。
- 清洗：流式 `AgentEventText` 原样增量；整轮 `AgentEventResult.text` 过 `AIOutputCleaner.clean`
  （与 `ChatLog` 在 Result 时清洗的口径一致）。

## 5. 路由策略 `LocalRoutingPolicy`

`LocalFirstAgentRuntime(local, cloud, policy: ...)`，`policy` 可运行时切换（下一次 `send` 生效）。
默认 `cloudOnly`（保守，现有行为零变化）。

| 策略 | 规则 |
|---|---|
| `cloudOnly` | 完全走 `cloud`；不调用本地 provider |
| `localOnly` | 只走本地；本地未就绪 / 设备不支持 / 发热 / 本地失败 / 门控未过 → `AgentEventError`，**绝不静默走云端** |
| `localPreferred` | 本地 `Ready` → 走本地；本地未就绪 / 下载中 / 设备不支持 / 发热 / error → 走 `cloud`；本地**尚未输出任何文本前**失败 → 回退 `cloud`（不暴露本地错误）；**已输出部分文本后**失败 → `AgentEventError`，不拼接云端回答 |

门控顺序（`LocalFirstAgentRuntime.send`）：

1. `ensureConsent`（若注入）：拒绝 → `AgentEventError`，本地与云端都不执行；
2. 全局门控（`availability` 注入时）：`regionUnavailable` / `remotelyDisabled` / `userDisabled` /
   `consentRequired` / `notConfigured` → `AgentEventError`，**不因 `localPreferred` 绕过**；
3. 本地专属原因 `deviceUnsupported` / `modelNotReady` → 交给路由：`localPreferred` 回退云端、
   `localOnly` 报错、`cloudOnly` 交给云端 runtime；
4. `LocalModelAgentRuntime` 内部再按同一 `availability` / `ensureConsent` 复核（防直接使用仅本地运行时绕门）。

`availabilityMessage` 可注入本地化文案（如 `KitStrings.aiUnavailableMessage`）；不传时回退
`'AI 不可用：<reason.name>'`。

## 6. 合规与门控

- **本地推理不上传**：输入与输出只在本机；UI 文案 `KitStringsLocalAi.localAiOnDeviceNotice` /
  `localAiToggleSubtitle` 明示。
- **同意门复用**：`AiConsentController.ensureConsent`（首次使用前明示，拒绝则本地/云端都不执行）。
- **地区 / 远程关停 / 用户总开关**：继续走 `AiAvailabilityController`，本地不绕门（受限地区本地推理同样不启用）。
- 是否允许本地模式在用户拒绝云端同意条款后使用，属于产品决策（待拍板）；当前实现按「同意门对 AI 统一生效」处理。

## 7. 平台桥契约（检查点 2 按此实现原生端）

通道名（单一前缀，不与 `demo/backup`、`dayget/*` 冲突）：

- `MethodChannel('kit/local_model')`
- `EventChannel('kit/local_model/events')`

方法（Dart → 原生）：

| 方法 | 参数 | 返回 |
|---|---|---|
| `checkSupport` | `{specId: String, spec: Map}` | `{supported: bool, reason?: String, installed: bool, thermalThrottled: bool}` |
| `download` | `{spec: Map}`（按下表字段） | `void`（异步，进度/结果走事件流） |
| `cancelDownload` | `{specId: String}` | `void` |
| `deleteModel` | `{specId: String}` | `void` |
| `generate` | `{requestId: String, specId: String, input: String, systemPrompt?: String, options: {maxOutputTokens: int, timeoutMs: int, maxInputChars: int}, history: [{role: 'user'|'assistant', text: String}]}` | `void`（文本/结果走事件流） |

`spec` Map 字段：`id / displayName / version / quantization / sizeBytes / sha256 / downloadUrl /
estimatedRuntimeMemoryBytes? / minimumPhysicalMemoryBytes? / minimumOsVersion? / licenseName?`。

事件（原生 → Dart，`EventChannel('kit/local_model/events')`，每条是 Map）：

| `type` | 字段 | 对应 Dart 事件 |
|---|---|---|
| `downloadProgress` | `specId, progress (0..1)` | `LocalPlatformDownloadProgress` |
| `downloadCompleted` | `specId` | `LocalPlatformDownloadCompleted` |
| `downloadCancelled` | `specId` | `LocalPlatformDownloadCancelled` |
| `downloadFailed` | `specId, message` | `LocalPlatformDownloadFailed` |
| `modelDeleted` | `specId` | `LocalPlatformModelDeleted` |
| `thermalChanged` | `throttled: bool` | `LocalPlatformThermalChanged` |
| `text` | `requestId, text` | `AgentEventText` |
| `result` | `requestId, text` | `AgentEventResult` |
| `error` | `requestId, message` | `AgentEventError` |

原生端职责（检查点 2）：下载/校验（SHA-256）/存储/删除/断点/网络提示；懒加载与空闲卸载
（Trace 60s）；发热与内存压力（Trace serious/critical 跳过并在恢复后 event 通知）；取消与超时；
`<think>` 推理段剥离（Trace `stripReasoning`）。

## 8. 下游启用步骤（最小示例）

```dart
// 1) 规格（真实数值待产品写入；示例见 fakeLocalModelSpec）
const spec = LocalModelSpec(
  id: 'qwen3-1.7b-4bit',
  displayName: 'Qwen3 1.7B · 4-bit',
  version: '2026-09',
  quantization: '4bit',
  sizeBytes: 984 * 1024 * 1024,
  sha256: '<64位sha256>',
  downloadUrl: 'https://<https下载源>',
  minimumPhysicalMemoryBytes: 4500000000,
  licenseName: 'Apache-2.0',
);

// 2) provider（检查点 2 前默认 Unsupported → 设备不支持 noBridge，不崩）
final local = PlatformLocalModelProvider(
  spec: spec,
  platform: const UnsupportedLocalModelPlatform(), // 检查点 2: 换成 NativeLocalModelPlatform()
);
unawaited(local.checkSupport());
local.stateChanges.listen((s) {
  applyLocalModelStateToAvailability(aiAvailability, s); // 与同意门/地区门共用口径
});

// 3) 一行启用：本地优先，保留现有云端 runtime 兜底
final runtime = LocalFirstAgentRuntime(
  local: local,
  cloud: existingCloudRuntime,
  policy: LocalRoutingPolicy.localPreferred, // 默认 cloudOnly = 行为不变
  availability: aiAvailability,
  ensureConsent: aiConsent.ensureConsent,
  availabilityMessage: (r) => KitStringsScope.of(context).aiUnavailableMessage(r),
);
// 之后把 runtime 交给现有聊天页即可；事件仍是 AgentEventText → AgentEventResult / AgentEventError。
```

设置页 UI（任选组合，全部消费主题 token，双配色/明暗自动适配）：

```dart
LocalAiToggleRow(isChecked: enabled, onCheckedChange: ...),
LocalAiStatusRow(state: local.state),
if (state is LocalModelNotDownloaded)
  LocalAiDownloadPrompt(
    modelName: spec.displayName,
    modelSizeBytes: spec.sizeBytes,
    onDownload: local.download,
    onLater: ...,
  ),
if (state is LocalModelDownloading)
  LocalAiDownloadProgress(modelName: spec.displayName, progress: state.progress, onCancel: local.cancelDownload),
```

## 9. 测试与 demo

- `kit-agent/test/local_model_contract_test.dart`：规格校验/状态态/参数默认与覆盖/Unsupported/策略枚举
- `kit-agent/test/local_model_state_test.dart`：状态机全部迁移与非法迁移、平台 provider 下载/取消/删除/发热/超时/截断/清洗/上限透传、可用性映射
- `kit-agent/test/local_model_runtime_test.dart`：门控（用户关闭/地区/同意/设备/未就绪）、三策略全部分支、首字前回退、首字后不回退、运行时切换策略
- `kit/test/i18n/kit_strings_local_ai_test.dart`：四语言齐全、英文不落中文
- `kit/test/ui/local_ai_test.dart`：四个组件各态、四语言、明暗 × system/mono（ios26）及 swiss/eInk 渲染、44pt 触控、无 palette 分支（由 `ios26_palette_test` 守卫）
- `apps/demo/test/local_ai_test.dart`：设置页分组交互（开关/提示/稍后/五态模拟/策略）、对话页本地流式/回退云端/首字后报错/仅本地报错/关闭提示/英文

demo 手动演示：设置页最下方「本地 AI」分组（开关、状态行、下载提示/进度）+「本地 AI 演示控制」
（模拟五态、路由策略、删除模型）→「本地对话演示」进 `/local-ai`（假本地 + 假云端，策略/下一轮回复切换）。
`FakeLocalModelPlatform` 自动下载步长与延迟可配；手动模式用 `setDemoState` / `emitProgress` / `completeDownload`。

## 10. 检查点 2 待接项（本检查点未做）

1. iOS 原生：MLX + Qwen3 1.7B 4-bit（以 Trace 现码为准）按 §7 契约实现 `LocalModelPlatform`；下载/校验/存储/删除/断点/Wi‑Fi 提示；懒加载、空闲 60s 卸载、热状态与内存压力。
2. 原生代码承载位置（底座共享插件包 vs 下游 Runner 模板复制）待拍板；底座当前无插件包先例（需核实结论见报告）。
3. 模型规格真实化：下载源 / sha256 / 许可 / 最低系统与内存（下载式、默认不预装）。
4. 真机验证步骤与真模型推理（模拟器跑不动要明说）。
5. 发热是否新增 `AiAvailabilityReason` 枚举值（默认不增）。
6. 本地 AI 同意门是否免同意（默认复用同意门）。
7. Android 方案评估结论见检查点 1 报告（不写实现）。

## 11. Trace 参考源对照（只读，未改 Trace 仓库）

Trace 路径：`Trace-APP-IOS/Trace/AI/Local/`。检查点 1 已核对：

| 项 | Trace 文件:行 | 本层对应 |
|---|---|---|
| 输入截断 4000 | `LocalAIEngine.swift:30` | `LocalGenerationOptions.defaultMaxInputChars = 4000` |
| 空闲卸载 60s | `LocalAIEngine.swift:32,120-127` | 检查点 2 原生实现 |
| 发热检查 serious/critical → 跳过 | `LocalAIEngine.swift:44-48` | `LocalModelThermalThrottled` + 状态机 |
| 场景输出上限 256–512 / temperature 0.4/0.6 / topP 0.9 / repetitionPenalty 1.05 | `LocalAIEngine.swift:160-186` | 输出上限默认 512（其余参数留给检查点 2 原生） |
| 场景超时 30/45/60s | `LocalAIEngine.swift:188-197` | 默认 60s |
| `<think>` 剥离 | `LocalAIEngine.swift:201-207` | 检查点 2 原生；Dart 侧 `AIOutputCleaner` 兜底 |
| 设备准入内存 4_500_000_000 | `LocalAIModelSpec.swift:12-28` | `minimumPhysicalMemoryBytes` |
| 规格字段（id/displayName/licenseName/minimumPhysicalMemory/repositoryPath/files[size,sha256]） | `LocalAIModelSpec.swift:39-52` | `LocalModelSpec` 字段 |
| 模型清单 Qwen3 1.7B 4-bit、Apache 2.0、约 984MB | `LocalAIModelSpec.swift:56-119` | 示例值 `fakeLocalModelSpec`（标注示例） |
| 下载源顺序 modelscope / hf-mirror / huggingface 按地区 | `LocalAIModelSpec.swift:136-156` | 检查点 2 原生下载源 |
| 存储目录 LocalAI/{Models,Staging,Resume} | `LocalAIModelSpec.swift:166-211` | 检查点 2 原生 |
| 状态枚举 unsupported/notDownloaded/downloading/retrying/verifying/ready/failed | `LocalAIModelManager.swift:13-22` | 五态 + error（retrying/verifying 归入下载流程内的进度阶段，Dart 层不单列） |
| 自动重试 5 次、退避 2s→30s | `LocalAIModelManager.swift:33-37` | 检查点 2 原生 |
| 启动初态检查 supported/ready/notDownloaded | `LocalAIModelManager.swift:87-93` | `checkSupport()` → `LocalSupportChecked` |
| 下载/取消（断点数据）/删除 | `LocalAIModelManager.swift:159-225` | `LocalModelProvider.download/cancelDownload/deleteModel` |
| 磁盘空间检查 | `LocalAIModelManager.swift:511-521` | 检查点 2 原生（失败走 `LocalDownloadFailed` → error） |
| 进度上报间隔 0.2s | `LocalAIModelManager.swift:568` | 原生实现节流 |
| 下载确认文案（混合/仅本机 + 蜂窝提示） | `LocalAIDownloadPrompt.swift:8-19` | `LocalAiDownloadPrompt`（Wi‑Fi 提示文案） |
| 下载确认 400ms 延迟 | `LocalAIDownloadPrompt.swift:29-36` | 检查点 2 / 下游弹窗时机自定 |
