# 产品外壳契约 —— 底座给机制，不给业务

> 这一层是整个仓库里**产品价值最高、也最容易写坏**的一层。
> 它回答一个问题：**怎么让一个 fork 出去的 app，默认就是个好产品，而不是默认是个壳子。**

---

## 一、这一层是什么

底座不只是「一组通用零件」（按钮、卡片、存储）。它还提供一层**产品机制** ——
从 iOS 版 Trace 的产品经验里剥出来的、每个 agent app 都会撞上的那几件事。

Trace 那个 app 证明了一件事：**低摩擦捕获 + 统一收件 + 多入口一致 + 动手可退**
是 agent app 的正确形态。这四条被翻译成底座里的四组机制：

| 机制 | 底座给什么 | app 放什么 |
|---|---|---|
| **写操作一律有结果、有退路** | `ActionResult`（一句话结果 + 撤销令牌）、`UndoRegistry`（撤销登记表）、`showUndoableResult`（提示条接撤销） | 数据层返回 `ActionResult`；破坏性写操作登记一条撤销 |
| **今日摘要是「一份」答案** | `BriefEntry` / `TodayBrief`（数据口径）、`todayBriefText`（那句话的唯一出处）、`TodayBriefCard` | 把自己的条目映射成 `BriefEntry` |
| **捕获只有一条路** | `RawCapture` / `CaptureIntent` / `CaptureParser` / `CaptureResolver`（本地优先、模型兜底） | 解析规则与业务 `kind` |
| **信任阶梯** | `AIConsentGate`（上云前必须过）、`FakeAgentRuntime`（离线可用） | 哪些输入允许上云 |

**关键区别**：

| | 通用零件 | 产品外壳契约 |
|---|---|---|
| 解决什么 | 「这个按钮怎么画」 | **「这个 app 凭什么让人留下」** |
| 举例 | `KitCard`、日历、搜索框 | 「删掉的东西要能撤」「四个入口得说同一句话」 |
| 谁用得上 | 几乎所有 app | **每个 agent app 都会撞上** |

---

## 二、三条准入判据

一个能力该不该进这一层，只看这三条。**三条全过才进。**

| # | 判据 | 意思 | 判不过的典型 |
|---|---|---|---|
| 1 | **所有 app 都要吗** | 业务词汇不能进底座 | 「提醒 / 清单 / 笔记」这种模型 —— 只有一部分 app 有 |
| 2 | **与业务无关吗** | 底座给口径和机制，不给内容 | 「今日摘要」的口径要给，但「今天的待办 + 明天的会议」不给 |
| 3 | **能剥成纯 Dart 或通用组件吗** | 平台能力仍归 app 层，底座只留接缝 | 「锁屏实时活动」要碰系统 API —— 留契约，不留实现 |

> 这三条也是 `rules/KIT-NOTES.md` 〇.o 的原文。**判据在本仓库是硬规矩，不是建议。**

---

## 三、迁移进度表

iOS 版 Trace 的能力正在被**逐条**剥进底座。这张表是这件事的唯一进度记录。

| # | Trace 里的能力 | 底座里落成什么 | 状态 | 备注 |
|---|---|---|---|---|
| 1 | 写操作有反馈、有退路 | `ActionResult` + `UndoRegistry` + `showUndoableResult` | ✅ 已落地 | demo 已实证：删除可撤销，**agent 删的也能撤** |
| 2 | 今日摘要是「一份」答案 | `BriefEntry` / `TodayBrief` + `todayBriefText` + `TodayBriefCard` | ✅ 已落地 | 措辞在 `kit_ui`，因为 `KitStrings` 依赖 Flutter，纯 Dart 层引用不了 |
| 3 | 捕获只有一条路 | `RawCapture` / `CaptureIntent` / `CaptureParser` / `CaptureResolver` | ✅ 已落地 | 本地优先、模型兜底；`kind` 由 app 定 |
| 4 | 上云前的信任阶梯 | `AIConsentGate`（在 `kit-agent`） | ✅ 已落地 | 并发共用弹窗、超时只放行不落标记、可撤销 |
| 5 | 离线也能用 | `FakeAgentRuntime` | ✅ 已落地 | 不联网、不花钱、不需要 key |
| 6 | 数值健壮（NaN / 越界） | `SafeNumber` | ✅ 已落地 | 纯 Dart |
| 7 | 长文本截断要干净 | `MarkdownPlainText` | ✅ 已落地 | 先去 Markdown 标记再截断 |
| 8 | 本地排序要符合语言习惯 | `LocalizedSort` | ✅ 已落地 | 自然数字序 / 假名五十音 / 可注入汉字比较器 |
| 9 | 日志要能分类和脱敏 | `KitLog` | ✅ 已落地 | 分类日志 + `redact` 摘要 |
| 10 | 深链是唯一入口 | `AppDeepLink` | ✅ 已落地 | 生成 / 解析同源，拒绝路径穿越 |
| 11 | 每日提醒要可撤销 | `ReminderSchedule` | ✅ 已落地 | 多时间点、去重、撤销删除、稳定通知 ID；**平台调度归 app 层** |
| 12 | 备份要安全 | `ZipArchive` + `MarkdownBackupService`（`kit_io.dart`） | ✅ 已落地 | ZIP 备份 / 恢复前先备份；含路径穿越与 Zip Bomb 防护 |
| 13 | AI 输出不能脏 | `AIOutputCleaner` | ✅ 已落地 | 剥围栏 / 特殊 token / 重复段落 / 字段回抄；`ChatLog` 整轮结束时清洗 |
| 14 | 提示条不能被 sheet 盖住 | `ActionToastCenter` / `showUndoableActionToast` | ✅ 已落地 | Overlay 浮层、队列、去重、带撤销动作不被顶掉 |
| 15 | 首次启动要让人一眼懂 | `FeatureIntroSheet` / `OnboardingFlow` | ✅ 已落地 | 默认半屏 sheet（Apple HIG 思路），全屏分页保留 |
| 16 | 多模态进 agent 契约 | —— | ❌ 刻意不做 | `AgentEvent` / `ToolOutput` 仍是 text-only，本轮范围外 |
| 17 | 平台能力（语音 / OCR / Widget / 锁屏实时活动 / 定位） | —— | ❌ 归 app 层 | 底座只留契约接缝，见 `rules/KIT-NOTES.md` 〇.k |
| 18 | 统一的条目流数据模型 | —— | ❌ 刻意不做 | 一旦定下 `kind` 枚举就越界了。现在只给「条目 → `BriefEntry`」的映射口 |
| 19 | 多轮历史持久化 | `ChatLog.completedMessages` / `ChatLogPersistence` / `ChatLogCodec`（`kit-agent`） | ✅ 已落地 | 只落盘已完成消息，默认最近 200 条；存储用同形 `read`/`write` 回调注入 kit 的 `StorageBackend`；坏数据 / 版本不兼容丢弃降级；demo 已接文件落盘 |
| 20 | 服务端 skill 下发 | —— | ⏳ 待做 | `SkillDefinition` 随 app 打包；要热更新再加拉配置接口 |

> 状态含义：✅ 已落地 · ⏳ 待做 · ❌ 刻意不做 / 归 app 层（**不是遗漏，是判断**）。
> 「刻意不做」的那几条，各自的理由写在对应文件里，别当成 bug 修。

---

## 四、三条纪律

准入判据管「什么能进」，这三条管「进来之后不许长歪」。

### 1. 底座不写业务词汇

`CaptureIntent.kind` 由 app 定。底座不写「提醒 / 清单 / 笔记」这种词。

> **为什么**：底座一旦有业务模型，所有下游 app 都被迫按它的世界观写代码。
> 一个记账 app 和一个习惯养成 app 用同一个底座时，只有这样才不打架。

### 2. 撤销闭包住在数据层

`UndoRegistry` 在数据层，UI 只负责把它接到提示条上（`showUndoableResult`）。

> **为什么**：闭包挂在 widget 上会随页面销毁一起没了。agent 与 UI 触发的写操作
> 要能共用**同一个**退路 —— 所以撤销登记表必须活得比那一屏 UI 长。

### 3. 各入口共用同一句

通知、小组件、锁屏、聊天首屏都调 `todayBriefText`，谁都不自己拼一遍。

> **为什么**：四个入口各写一遍，几天后必然各说各话。同一份数据只有一处措辞，
> 才能保证「面板上写的」和「通知里推的」是同一句话。

---

## 五、反例：这些**不该**进底座

准入判据只说了「该进什么」，这里补上「不该进什么」——
这是 fork 的时候最容易越界的地方（底座是大家的，一被加业务词汇就废了）。

| 别做 | 为什么 |
|---|---|
| 在底座里写死 `CaptureIntent.kind` 的枚举（提醒/清单/笔记） | 判据 1 不过。只有一部分 app 有这些概念，写死就等于替下游做决定 |
| 搬 Repository / DI 容器 / 路由框架进底座 | 这个规模用不上。多一套抽象就多一套要跟着改的地方 |
| 做 expect/actual 式的平台接口层 | 判据 3 不过，而且底座一旦有平台代码，就得为每个平台维护一份 |
| 每种主题风格各写一组组件 | 早期走过这条路（同一件事写四遍，越维护越歪）。现在是 token 驱动：加风格 = 加一套 tokens |
| 把第三方 skill 抄进本仓库（vendored） | 会撑大仓库体积、上游更新跟不上。应该用 submodule 镜像，见 `rules/SUBMODULES.md` |
| 把门禁逻辑写进 `.github/workflows/` | 会和上游冲突。逻辑只在 `scripts/ci.sh`，workflow 只声明「在什么环境跑哪道门禁」 |
| 给底座加业务文案（「你的待办已过期」） | 底座只给机制和口径，具体措辞由 app 决定 |
| 在下游 fork 里直接改 `kit/` 打补丁 | 更新链就断了。底座能力不够就回上游提 PR，见 `CONTRIBUTING.md` |

---

## 六、怎么把一个新能力剥进底座

这是本层的实际操作流程。**别跳过第 1 步。**

| 步 | 做什么 | 判据 |
|---|---|---|
| 1 | **先确认它是产品机制，不是业务** | 在 iOS 版 Trace 里，这个东西解决的是「所有 agent app 都会撞上」的问题吗？ |
| 2 | **过三条准入判据** | 见第二节。三条全过才继续 |
| 3 | **剥成纯 Dart 层 + 可选 UI 层** | 数据/口径放 `kit/lib/src/`（纯 Dart，不引 Flutter）；界面放 `kit/lib/src/ui/`。纯 Dart 层**禁止** `import 'package:flutter/...'`，`kit.dart` **禁止** `import 'dart:io'` |
| 4 | **写测试** | 纯 Dart 机制要能不联网跑。写完先 `bash scripts/ci.sh analyze && bash scripts/ci.sh test` |
| 5 | **在 demo 里实证一遍** | demo 是底座的活文档。app 层怎么接、新机制怎么用，demo 里要有能跑的用法 |
| 6 | **写 CHANGELOG + 更新进度表** | 本文档第三节的表格加一行；`CHANGELOG.md` 的「未发布」段加一条 |

---

## 七、相关文档

| 文档 | 讲什么 |
|---|---|
| [`rules/KIT-NOTES.md`](../rules/KIT-NOTES.md) 〇.o | 本层的原始记录（更详细的取舍理由） |
| [`docs/LAYER-GUARD.md`](LAYER-GUARD.md) | 分工与回流规则 + 机器门禁（源码词表、公开入口、反依赖）+ 豁免清单 |
| [`docs/adr/ADR-0017-product-shell-contract.md`](adr/ADR-0017-product-shell-contract.md) | 「底座给机制不给业务」这个决策本身 |
| [`docs/DEMO.md`](DEMO.md) | demo 里这几组机制的实际用法 |
| [`docs/GETTING-STARTED.md`](GETTING-STARTED.md) | 我要开始写自己的 app，该读哪几篇 |
