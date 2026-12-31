# 模型供应商接入指南（国内模型 + 自定义端点 + 多凭据）

> 2026-12-31 批次。面向下游 app：接云端模型供应商（Anthropic / OpenAI / Gemini +
> 国内五家 DeepSeek / MiniMax / 通义千问 / 智谱 GLM / Kimi + 任意 OpenAI 兼容自定义端点），
> 包含供应商预设、模型目录、多凭据安全存储契约、连接测试、设置页组件与 demo 样板。
>
> 与 `docs/LOCAL_AI.md`（端侧本地模型）是两件事：本批管**云端 API Key + 端点**；
> 本地模型入口（开关 / 下载 / 五态状态）仍是 `LocalAi*` 组件，不重复。两批在设置页
> 的分组结构已对齐：**AI 分组（总开关 + 模型供应商入口）→ 本地 AI 分组 → 本地 AI 演示控制**。

## 0. 一句话上手（下游最小接线）

```dart
// 1) 安全存储：实现 3 个方法的 SecureKeyStore（iOS Keychain / Android Keystore）
final keyStore = MyKeychainKeyStore(); // 见 §3

// 2) 控制器：非敏感选择落普通配置，Key 走安全存储；连接测试默认真实 HTTP
final aiProviders = AiProviderSettingsController(
  keyStore: keyStore,
  readConfig: () async => (await storage.aiProviders.read()),
  writeConfig: (content) => storage.aiProviders.write(content),
  // 测试可注入 FakeAiConnectionTester
);
await aiProviders.ready;

// 3) 设置页里一行接入（或整段塞进 SettingsScreen.extraSections）
AiProviderSettingsPanel(controller: aiProviders),

// 4) 运行时：配置完整才返回；否则 null
final cfg = aiProviders.buildRuntimeConfig();
if (cfg != null) {
  final runtime = DartAgentRuntime(
    apiKey: cfg.apiKey,
    baseUrl: cfg.baseUrl,
    provider: cfg.provider,
  );
}
```

设置页 AI 分组与本地 AI 批对齐（下游一次接完，不接两次）：

```dart
extraSections: [
  SettingsSectionHeader(title: s.aiSettingsSection),
  SettingsCard(children: [
    ToggleRow(/* AI 总开关 */),
    AppSettingsRow(
      icon: Icons.cloud_outlined,
      title: s.aiProvidersSection,
      value: '${providerLabel} · ${modelLabel}',
      onClick: () => context.push('/settings/ai-providers'),
    ),
  ]),
  // 本地 AI（docs/LOCAL_AI.md）：紧接在 AI 分组之后
  SettingsSectionHeader(title: s.localAiTitle),
  SettingsCard(children: [LocalAiToggleRow(...), LocalAiStatusRow(...)]),
]
```

## 1. 组成

### kit-agent（纯 Dart，无 Flutter）

| 文件 | 内容 |
|---|---|
| `provider_catalog.dart` | `ProviderPreset` / `ProviderModelPreset` / `ProviderAuthMethod` / `providerCatalog` / `providerPresetById` / `customEndpointPresetId` |
| `secure_key_store.dart` | `SecureKeyStore` 契约、`MemorySecureKeyStore`、`maskApiKey()` |
| `ai_connection_test.dart` | `AiConnectionTestRequest` / `AiConnectionTestResult` / `AiConnectionTestStatus` / `AiConnectionTester` / `HttpAiConnectionTester` / `FakeAiConnectionTester` / `redactSecrets()` |
| `ai_provider_settings.dart` | `AiProviderSelection` / `AiProviderRuntimeConfig` / `AiProviderStatus` / `AiProviderSettingsController` |

### kit（Flutter）

| 文件 | 内容 |
|---|---|
| `ui/components/ai_providers.dart` | `AiProviderSelector` / `AiModelCatalog` / `AiProviderPickerDialog` / `AiModelPickerDialog` / `AiApiKeyField` / `AiConnectionStatusRow` / `AiConnectionTestButton` / `formatModelContextLength` / `aiModelContextText` |
| `ui/settings/ai_provider_settings_panel.dart` | `AiProviderSettingsPanel`：整段设置面板（供应商+模型+自定义端点+Key+连接测试+可用状态） |
| `i18n/kit_strings_ai_providers.dart` | `KitStringsAiProviders` 四语言 extension（简/繁/英/日） |

### demo 样板

- `apps/demo/lib/settings/ai_providers_page.dart`：`/settings/ai-providers` 演示页，直接复用 `AiProviderSettingsPanel`
- `apps/demo/lib/settings/demo_settings_page.dart`：AI 分组新增「模型供应商」行；本地 AI 分组紧接其后
- `apps/demo/lib/demo_store.dart`：`aiProviders` 控制器（演示用内存安全存储 + 真实 HTTP 连接测试）

## 2. 供应商预设与官方核实来源（2026-12-31）

所有 preset 含：`id` / `label` / `protocol` / `baseUrl` / `authMethod` / `apiKeyEnvVar` /
`consoleHost` / `docsUrl` / `modelCatalog`（模型 ID + 显示名 + 上下文长度）/ `note`。
自定义端点 `customEndpointPresetId = 'custom-endpoint'`，`baseUrl` 与模型目录为空，由用户手填。

**口径说明**：官方只标名义值（`1M` / `256K` / `200K` / `128K`）时，`contextLength` 按 1000
进制记（1M = 1,000,000）；能查到精确值（如通义千问 qwen4-max = 1,000,000）的按原文记。
国际三家本轮**未逐条核实上下文**，`contextLength` 留 `null`（UI 显示「上下文待核实」），不编造。

| 供应商 id | label | 协议 | Base URL | 鉴权 | 环境变量 | 模型目录（ID → 显示名 / 上下文） | 官方来源（docsUrl） |
|---|---|---|---|---|---|---|---|
| `anthropic` | Anthropic | anthropic | `https://api.anthropic.com` | `x-api-key` | `ANTHROPIC_API_KEY` | `claude-opus-5-5` / `claude-sonnet-5-5` / `claude-haiku-5-5`（上下文待核实） | https://docs.anthropic.com |
| `openai` | OpenAI | openAi | `https://api.openai.com` | Bearer | `OPENAI_API_KEY` | `gpt-5` / `gpt-5-mini` / `gpt-4.1` / `gpt-4o-mini`（上下文待核实） | https://platform.openai.com/docs |
| `gemini` | Google Gemini | gemini | `https://generativelanguage.googleapis.com` | `x-goog-api-key` | `GEMINI_API_KEY` | `gemini-2.5-flash` / `gemini-2.5-pro` / `gemini-2.0-flash`（上下文待核实） | https://ai.google.dev/gemini-api/docs |
| `deepseek` | DeepSeek | openAiCompatible | `https://api.deepseek.com` | Bearer | `DEEPSEEK_API_KEY` | `deepseek-flash`（DeepSeek Flash，1M） / `deepseek-v4-pro`（DeepSeek V4 Pro，1M） | https://api-docs.deepseek.com/quick_start/pricing |
| `minimax` | MiniMax | openAiCompatible | `https://api.minimax.cn/v1` | Bearer | `MINIMAX_API_KEY` | `MiniMax-M4`（1M） / `MiniMax-M4-Highspeed`（1M） / `MiniMax-M3.1-Flash`（1M） / `MiniMax-M3`（1M） | https://platform.minimaxi.com/docs/api-reference/text-openai-api |
| `qwen` | 通义千问 | openAiCompatible | `https://dashscope.aliyuncs.com/compatible-mode/v1` | Bearer | `DASHSCOPE_API_KEY` | `qwen4-max`（1M） / `qwen3.7-plus`（1M） / `qwen3.8-flash`（1M） | https://help.aliyun.com/zh/model-studio/compatibility-of-openai-with-dashscope |
| `zhipu` | 智谱 GLM | openAiCompatible | `https://open.bigmodel.cn/api/paas/v4` | Bearer | `ZHIPU_API_KEY` | `glm-5.4`（1M） / `glm-5.3`（1M） / `glm-5.3-flash`（1M） / `glm-4.7`（200K） / `glm-4.6`（200K） / `glm-4.5-air`（128K） | https://docs.bigmodel.cn/cn/guide/start/model-overview |
| `kimi` | Kimi | openAiCompatible | `https://api.moonshot.cn/v1` | Bearer | `MOONSHOT_API_KEY` | `kimi-k3`（1M） / `kimi-k3.1-pro`（1M） / `kimi-k3.2-flash`（1M） / `kimi-k2.7-code`（256K） / `kimi-k2.6`（256K） | https://platform.kimi.com/docs/api/models-overview |
| `custom-endpoint` | 自定义端点 | openAiCompatible | 用户填写 | Bearer（可空 Key） | — | 用户手填模型 ID | — |

核实记录（2026-12-31 抓取官方页面）：

- **DeepSeek** `quick_start/pricing`：当前模型表为 `deepseek-flash`（V4.1 Flash 承接，1M，最大输出 384K）
  与 `deepseek-v4-pro`（1M，384K）；旧名 `deepseek-chat` / `deepseek-reasoner` 已不在当前型号表，未收录。
- **MiniMax** `text-openai-api`（平台中国站文档）：`OPENAI_BASE_URL=https://api.minimax.cn/v1`；
  表格列出 MiniMax-M4 / M4-Highspeed / M3.1-Flash / M3，上下文窗口均为 1,000,000。
  （旧目录里的 `api.minimaxi.com/v1` 已按官方当前文档改为 `api.minimax.cn/v1`。）
- **通义千问** `compatibility-of-openai-with-dashscope.md`：官方目前推荐业务空间专属域名
  `https://{WorkspaceId}.cn-beijing.maas.aliyuncs.com/compatible-mode/v1`，旧通用域名
  `https://dashscope.aliyuncs.com/compatible-mode/v1` 仍可用（preset 用旧通用域名保证开箱可用，
  写入 `ProviderPreset.note` 提示可换专属域名）；模型来自 `models.md` / `text-generation-model`
  与 `qwen4-max.md`（qwen4-max 上下文 1,000,000；qwen3.7-plus / qwen3.8-flash 1M、最大输出 128K）。
- **智谱** `model-overview.md` 与 `openai/introduction.md`：base URL
  `https://open.bigmodel.cn/api/paas/v4/`；上下文列 1M / 200K / 128K；模型 ID 小写
  `glm-5.4` / `glm-5.3` / `glm-5.3-flash` / `glm-4.7` / `glm-4.6` / `glm-4.5-air`。
- **Kimi / Moonshot** `api/models-overview.md` 与 `api/overview.md`：base URL
  `https://api.moonshot.cn/v1`（国际站为 `https://api.moonshot.ai/v1`，Key 分区域）；
  K3 系列（`kimi-k3` / `kimi-k3.1-pro` / `kimi-k3.2-flash`）上下文 1M，
  K2 系列（`kimi-k2.7-code` / `kimi-k2.6`）256K。

## 3. 多凭据与安全存储

- **每供应商独立槽位**：`AiProviderSettingsController.slotFor(providerId)` =
  `ai_provider.<providerId>.api_key`；换供应商不串 key，清除某家不影响其它家。
- **契约**：`SecureKeyStore { read(key), write(key, value), delete(key) }`。底座提供
  `MemorySecureKeyStore`（demo / 测试用，进程退出即丢）；**真实 app 必须注入平台安全存储**：
  - iOS：Keychain，建议 `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`；
  - Android：AndroidKeyStore AES/GCM + 私有 SharedPreferences 密文；
  - 下游已有原生通道可直接适配（例如 DayGet 的 `dayget/secure_store`）：

```dart
class DayGetSecureKeyStore implements SecureKeyStore {
  const DayGetSecureKeyStore(this._channel);
  final MethodChannel _channel;
  @override
  Future<String?> read(String key) =>
      _channel.invokeMethod<String>('readKey', {'key': key});
  @override
  Future<void> write(String key, String value) =>
      _channel.invokeMethod<void>('writeKey', {'key': key, 'value': value});
  @override
  Future<void> delete(String key) =>
      _channel.invokeMethod<void>('clearKey', {'key': key});
}
```

- **非敏感配置**：`providerId` / `modelId` / `customBaseUrl` / `customModelId` 落普通配置文件
  （JSON），**绝不含 API Key**。
- **掩码显示**：`maskApiKey(key)` 只留前 3 位 + 末 4 位（`sk-••••••7890`）；短 key 全掩码。
- **不泄漏**：`AiProviderRuntimeConfig.toString()` 把 key 打成 `***`；连接测试响应/异常
  经 `redactSecrets()` 抹掉 key 与 `Bearer …` / `sk-…` 片段并截断 200 字。
- **不进备份**：Key 走 `SecureKeyStore`，不经过 `StorageBackend`，下游备份导出不会带上。

## 4. 连接测试

- `HttpAiConnectionTester` 发一次**最小请求**（1 token、非流式）：
  - OpenAI / OpenAI 兼容：`POST {base}/chat/completions`，`Authorization: Bearer`；
  - Anthropic：`POST {base}/v1/messages`，`x-api-key` + `anthropic-version: 2023-06-01`；
  - Gemini：`POST {base}/v1beta/models/{model}:generateContent`，`x-goog-api-key`；
  - OpenAI Responses：`POST {base}/responses`；Bedrock 标记 `unsupported`。
- 结果分类（`AiConnectionTestStatus`）：`success` / `unauthorized`(401) / `forbidden`(403) /
  `notFound`(404) / `rateLimited`(429) / `serverError`(5xx) / `requestError`(其它 4xx) /
  `networkError` / `timeout` / `invalidConfiguration` / `unsupported`。
- 配置不完整（缺 baseUrl / 模型 / 非自定义端点缺 key / URL 非 http(s)）**本地直接返回**
  `invalidConfiguration`，不发网络请求；自定义端点允许空 Key（本地 OpenAI 兼容服务）。
- 可用状态 `AiProviderStatus`：`notConfigured` → `configured` → 测试后 `verified` / `failed`；
  改供应商/模型/端点/Key 会清掉旧测试结果。
- 测试用 `FakeAiConnectionTester`（可编排结果 + 记录请求），不联网、不花钱。
- 真实失败态验收：demo 里填任意非空假 Key 选 DeepSeek 等预设后点「测试连接」，会对官方端点
  发起真实请求并展示 401 鉴权失败（不调用真实付费模型成功路径）。

## 5. 设置页组件

- `AiProviderSelector` / `AiModelCatalog`：可嵌入列表（≥52/56pt 行高、选中勾与语义）；
  对应的 `AiProviderPickerDialog` / `AiModelPickerDialog` 开箱即用。
- `AiApiKeyField`：掩码状态行 + 密码输入 + 显示/隐藏（44pt）+ 保存/清除 + 控制台提示 + 安全说明；
  提交后立刻清空输入，不回显原文。
- `AiConnectionStatusRow`：未配置 / 已配置 / 测试中 / 连接正常（含延迟）/ 失败（本地化标题 +
  原因 + 服务端摘要）；`AiConnectionTestButton` 测试中禁用并显示进行时文案。
- `AiProviderSettingsPanel`：把上述串成完整分组（供应商卡 → 自定义端点卡 → Key 卡 → 连接测试卡），
  `showHeader` 控制是否自带「模型供应商」标题。
- 文案：`KitStringsAiProviders`（四语言，43 条）；全部走 `KitTheme` tokens 与 `AppSettingsIcon`
  （system / mono 双配色自动一致，组件内无 `IosPalette` 分支）。

## 6. 地区 / 合规注意（只提示，不下结论，需法务/合规确认）

> 以下是接入国内模型供应商时通常会被问到的点，**不构成法律意见**，上线前请按目标市场法务意见核实。

- **生成式 AI 服务管理 / AIGC 备案**：面向中国境内公众提供生成式 AI 服务，服务提供者通常涉及
  大模型备案/登记及算法备案、内容标识等要求；调用已备案模型 API 是否仍需 app 侧备案、备案主体
  与边界，取决于产品形态与上线地区——**本批只提示，不下结论**。App Store 国区上架时可能有额外
  资质/备案信息要求，按当年规则核对。
- **跨境与数据出境**：使用国内端点（DeepSeek / MiniMax / 通义千问 / 智谱 / Kimi）默认数据发往
  境内服务商；使用国际端点（Anthropic / OpenAI / Gemini）涉及数据出境。用户输入与业务数据会
  发送到所选供应商，隐私政策需明示接收方、目的与保存期限；同意门（`AiConsentController`）仍走
  底座既有流程。
- **实名与账号**：国内平台要求 API Key 对应实名/企业账号，Key 由用户自备时由用户承担账号与额度
  责任；不要内置平台 Key。
- **内容安全与未成年人**：若产品面向公众或未成年人，需评估内容安全审核、防沉迷与举报渠道。
- **供应商条款差异**：各家对内容审核、保留期、地域限制、模型下线周期（如 `moonshot-v1` 系列
  旧模型已停止新开）不同；模型目录是快照，上线前复查官方文档。
- **Key 安全**：Key 必须走 `SecureKeyStore`，不进日志/备份/崩溃上报；本批已做掩码与脱敏，
  平台安全存储仍由 app 原生实现负责。

## 7. 未做 / 待核实（不编造）

1. **真实 Key 连通性未验证**：只验证了假 Key 的真实 401 错误路径与状态分类；各家真实 Key 下的
   chat/tool calling/流式兼容性、限流表现、国内网络的 TLS 可达性未测（不调用付费模型）。
2. **国际三家上下文长度**留空（`contextLength == null`），UI 显示「上下文待核实」。
3. **Qwen 业务空间专属域名**未作为默认（需用户 WorkspaceId）；preset 用旧通用域名并附 note。
4. **MiniMax 区域端点**：preset 用官方中国站文档的 `https://api.minimax.cn/v1`；国际站
   `api.minimax.io` 未单独做预设（可用自定义端点）。
5. **原生安全存储未在底座实现**（只定契约 + 内存实现）；下游需注入 Keychain / Keystore 实现。
6. **平台模型列表自动拉取**（`GET /models`）未做；目录是 2026-12-31 官方文档快照。
7. **流式/工具调用兼容标签**：目录只标协议与上下文，未逐家标注 tool calling/图片/思考参数差异。
8. **Android / iOS 真机**：模拟器截图仅 ios26 双配色明暗；其它主题仅 widget 测试渲染。
9. demo 的 Key 与选择为内存态（不持久化）；真实 app 应接 `SecureKeyStore` + 配置存储。
