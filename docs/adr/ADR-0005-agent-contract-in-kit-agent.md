# ADR-0005：agent 契约放 `kit-agent`，运行时引擎可换

- **状态**：已接受
- **日期**：2026-11-16
- **影响范围**：`kit-agent/lib/src/`（契约层 + `engine/`）、`kit/lib/src/ui/agent/`（`chat_message_mapper.dart`）、`backend/`（网关 SSE 协议）、`apps/*` 的 skill

## 背景

底座要同时支持两种 agent 部署形态：**本机跑 loop**（`dart_agent_core`，工具在用户设备上执行）
和**后端跑 loop**（`backend/` 网关，HTTP + SSE）。两种形态的事件流要能被同一套 UI 消费，
否则换部署形态就要改界面。

同时底座换 agent 框架的频率并不低：上一版底座用的是另一套 agent SDK，迁移到 Flutter 时
换成了 `dart_agent_core`。如果 UI 直接依赖某个框架的事件类型，换框架就要动 UI、
动所有 skill、动所有 app。

还有一条不能破的线：`kit-agent` 必须是**纯 Dart**（不引 Flutter），这样 agent 逻辑能跑在
后台 isolate 和纯 Dart 单测里。

## 决策

契约与引擎分离，契约固定，引擎可换：

| 层 | 位置 | 内容 |
|---|---|---|
| 契约 | `kit-agent/lib/src/` | `agent_runtime.dart`（`session(skill, {approver})` → `send(input)` 返回 `Stream<AgentEvent>`）、`skill_definition.dart`（skill = systemPrompt + 工具集 + provider/model + maxTurns）、`skill_tool.dart`（工具基类）、`tool_approval.dart`、`tool_output.dart`、`agent_event.dart`、`chat_log.dart`（事件 → 消息列表） |
| 引擎 | `kit-agent/lib/src/engine/` | `dart_agent_runtime.dart`（本机，`dart_agent_core`）、`gateway_agent_runtime.dart`（后端 SSE）、`model_client_factory.dart`（provider → LLMClient 的**唯一**映射点） |

配套的硬规矩：

- **框架耦合集中在一个目录**。换框架只动 `engine/` 里这两三个文件，契约与 UI 不动。
- **契约不随 provider 变化**：`AgentEvent` 与 Anthropic / OpenAI / Gemini / Bedrock /
  兼容端点无关，换模型协议栈不用动 UI。
- **`kit-agent` 不能依赖 `kit`**（那会把 Flutter 拖进契约包）。反向依赖成立且只有一处：
  `kit` 依赖 `kit-agent`，为了把「运行态消息 → 展示态消息」的映射放在底座
  （`kit/lib/src/ui/agent/chat_message_mapper.dart`），避免每个 app 各写一份。
- **`AgentEvent.Text` 是流式增量块**，`AgentEvent.Result.text` 是拼好的完整回复、只用来标记「说完了」，
  别再追加一遍。
- **skill 没有编译期保障**，补两道可跑的检查：`skill.violations()`（静态体检：空字段、工具重名、
  工具名不是 snake_case）与 `skill.runSamples(...)`（黄金样例，不调模型、不花钱、不联网）。

## 后果

**得到什么**

- 换 agent 框架 / 换部署形态的改动面被关在 `engine/` 里，UI 和 skill 不用动。
- 底座自带**假运行时**（`FakeAgentRuntime`）：不联网、不花钱、不需要 key，
  demo、测试、CI 都能跑完整链路。
- `kit-agent` 纯 Dart，agent 逻辑能在后台 isolate 和纯 Dart 单测里跑，不被 Flutter 绑住。
- 事件 → 展示态消息的映射只有一份，不会出现「chat-demo 和 apps/demo 各写一份 `_uiMessages()`」。

**代价 / 限制**

- **契约成了双肩挑**：每个事件语义都要在两种 runtime 上对齐一次。网关协议会漂移，
  所以钉了三道检查：`scripts/verify_gateway.py`（跨语言比对 TS 事件名与字段）、
  `kit-agent/test/gateway_protocol_test.dart`（假 SSE 喂进解析器）、TS 侧 `GatewayEvent`
  是可辨识联合（加事件必须补分支，编译期发现漏）。
- **纯契约单测发现不了引擎层的错**。`dart_agent_core` 的三个已知坑就是这么踩出来的：
  审批闸门接的是 `AgentHook.beforeToolCall`、返回 `ToolCallHookResult.proceed()` / `deny(reason:)`；
  `functionCallRequest` 事件的 `data` 是 `List<FunctionCall>` 而不是单个；
  `functionCallResult` 事件的 `data` 是 `FunctionExecutionResultMessage`。
  后两条踩错要到**首次调用工具时**才崩 —— 所以必须有 `integration_dart_agent_runtime_test.dart`
  用脚本化假 LLM 跑真实 loop。
- **契约目前是 text-only**：`ToolOutput` 只有 `ToolOutput.text`，多模态没进契约。
- `kit → kit-agent` 这条依赖容易被误读成「agent 逻辑在 kit 里」，需要靠文档和 review 守住。

**什么时候该推翻这个决定**

如果 agent 框架本身稳定到五年不用换，契约层就变成了纯粹的转发开销，可以考虑直接用框架的类型。
但这个前提几乎不成立 —— 更现实的变化是**多模态进契约**（图像 / 语音 / 文件）：
届时应该扩展 `AgentEvent` 与 `ToolOutput`，而不是把框架类型漏进契约，
这样既保住旧事件语义不变，也不破坏 UI 与 provider 的解耦。

## 备选方案与为什么不选

| 方案 | 为什么不选 |
|---|---|
| 把 agent 循环直接放进 `kit` | `kit` 依赖 Flutter，契约包会被 Flutter 拖住；agent 逻辑也就跑不了纯 Dart 单测和后台 isolate |
| 契约放 app 层，每个 app 自己定义事件 | UI 与 agent 的语义在各 app 之间必然分叉；底座也没法提供统一的 `chat_log`、审批闸门、清洗 |
| 直接把 `dart_agent_core` 的类型当契约 | 换框架 = 改 UI + 改所有 skill + 改所有 app，抽象等于没做 |
| 只做本机运行时，不做网关 | 需要服务端能力（跑 shell、长时任务、集中管控 prompt、集中管控凭据）时无处可去 |
| 把契约层和引擎层拆成两个包 | 多一个包换不来实质收益 —— 引擎已经在 `engine/` 目录里隔离，框架耦合已经集中 |
