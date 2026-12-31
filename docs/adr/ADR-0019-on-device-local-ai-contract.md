# ADR-0019：端侧本地 AI 先落纯 Dart 契约，原生实现后置

- **状态**：已接受
- **日期**：2026-12-31
- **影响范围**：`kit-agent/lib/src/local_*.dart`、`kit-agent/lib/src/fake_local_model_platform.dart`、`kit/lib/src/ui/components/local_ai.dart`、`kit/lib/src/i18n/kit_strings_local_ai.dart`、`docs/LOCAL_AI.md`、`apps/demo/lib/local_ai/`

## 背景

产品要求「参考 Trace iOS 把内置本地 AI 做进底座，下游一行启用」：抽象层、状态机、
场景参数、本地→云端回退、UI 组件（下载提示/进度/开关/状态行）、demo 样板、文档，
原生端是 MLX + Qwen3 1.7B 4-bit（约 1GB 下载、SPM 依赖、真机才跑得动）。

一次交付「纯 Dart 契约 + iOS 原生」风险高：原生端要引 MLX/SPM、处理下载校验与体积，
且原生代码放哪（底座共享插件 vs 下游 Runner）尚未拍板；同时下游（DayGet 等）需要
先能接 UI、状态机、路由策略和门控口径，不被原生进度阻塞。

另有一个命名坑：既有 `AgentMode.local` 指「端上直连云端 API（key 在端上）」，
不是本地推理；新接口必须用 on-device 语义词，否则下游容易误配。

## 决策

分两检查点交付：

1. **检查点 1（本 ADR）**：底座提供纯 Dart 契约层（`LocalModelSpec` / 五态
   `LocalModelState` / `LocalGenerationOptions` / `LocalModelProvider` /
   `LocalModelPlatform` / `LocalRoutingPolicy`）、状态机与 `LocalFirstAgentRuntime`
   路由、`FakeLocalModelPlatform`、kit UI 组件（四语言、双配色 token 驱动）、
   demo 样板与接入指南。平台桥契约先定（通道 `kit/local_model` +
   `kit/local_model/events`），默认 `UnsupportedLocalModelPlatform` 返回
   `deviceUnsupported(noBridge)` 而不崩。
2. **检查点 2**：按同一契约实现 iOS MLX 原生端（下载/校验/存储/删除、懒加载、
   空闲卸载、发热/内存压力），并评估/拍板原生承载位置与 Android 方案。

关键约束：

- **不复用 `AgentMode.local` 语义**：新接口统一 `Local*` 命名，文档显式区分。
- **门控不绕过**：`AiConsentController` / `AiAvailabilityController`（含地区与远程开关）
  原样生效；`LocalModelState` 映射到既有信号，**不新增 `AiAvailabilityReason` 枚举值**
  （发热用状态子状态承载），避免破坏下游穷尽 `switch`。
- **路由规则写死并有测试**：`cloudOnly` 默认；`localOnly` 失败绝不静默走云端；
  `localPreferred` 首字前失败回退云端、首字后失败报错不拼接。
- **UI 只用 token**：组件零 `palette` 分支；文案走 `KitStrings` 四语言。

## 后果

- 下游现在就能接设置页组件、状态机与路由策略，默认 `cloudOnly` / 开关关闭，现有行为零变化。
- 检查点 1 没有真模型推理：demo/测试只验证状态机、UI 与假流式；真模型推理与原生下载
  校验留给检查点 2 真机验证，不拿假数据冒充。
- 平台桥消息格式已冻结为文档契约，检查点 2 的 Swift 端只能按它实现；若要改契约需同步改
  Dart 适配层与文档。
- `AiAvailabilityReason` 没有「发热」值：状态行能展示发热，但 `AiAvailability` 层面只能
  表现为 `modelNotReady`；若产品要求独立原因码，需要另开 ADR 并评估下游 switch 影响。

### 备选方案与为什么不选

| 方案 | 为什么不选 |
|---|---|
| 一次做完纯 Dart + iOS MLX 原生 | 原生依赖/体积/承载位置未拍板，会把下游接入与 UI 验收一起拖住；拆两检查点可先冻结契约和口径 |
| 直接扩展现有 `AgentMode.local` / `ModelProvider` 枚举 | `AgentMode.local` 语义是端上连云端；混用会让下游把「本地推理」误配成「云端直连」；枚举新增值也会破坏下游穷尽 switch |
| 用 Pigeon / 代码生成定义平台通道 | 新增生成步骤与构建依赖，且本批约定不引新第三方依赖；手写 MethodChannel/EventChannel 契约足够小、跨检查点稳定 |
| 用 WebView / 服务端代理模拟本地推理 | 违背「本地推理不上传」的合规前提，也无法离线；只适合 demo，不适合底座契约 |
