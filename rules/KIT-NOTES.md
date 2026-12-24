# Kit 说明 —— 边界在哪、为什么这么取舍

这份文档给**接手 kit 的人**看：知道边界在哪，比知道里面有什么更重要。

> 配套文档：[`docs/PRODUCT-SHELL.md`](../docs/PRODUCT-SHELL.md)（产品外壳契约的正式规范，
> 〇.o 一节的完整版 + 迁移进度表 + 反例）· [`docs/adr/`](../docs/adr/)（每个取舍的决策记录）·
> [`docs/ENVIRONMENT.md`](../docs/ENVIRONMENT.md)（环境与踩坑）·
> [`docs/GETTING-STARTED.md`](../docs/GETTING-STARTED.md)（按角色的阅读路径）。

---

## 〇、形状：pub workspace，五个包

```
pubspec.yaml（workspace 根）
├── kit/              UI 组件 + 数据层（存储 / 设置 / 契约 / 版本检查 / 多语言）
├── kit-agent/        agent 契约 + dart_agent_core 封装 + 网关客户端
├── kit-membership/   会员 / 额度框架（纯 Dart，零依赖）
├── chat-demo/        桌面对话 demo（验证 kit + agent 链路）
└── apps/demo/        示例 app（fork 后你的 app 放 apps/<name>/）
```

依赖方向严格单向：`apps/* → kit / kit-agent / kit-membership`。
`scripts/verify_layers.py` 盯着这条线 —— 底座反向依赖 app 会直接失败。

**为什么用 pub workspace 而不是 melos**：Dart 3.6+ 原生支持 workspace，一次 `flutter pub get`
解析全部包，不额外引一个工具链。melos 的价值在跑脚本，而门禁脚本已经集中在 `scripts/ci.sh`，
再叠一层只会让「谁跳过哪个包」说不清。

## 〇.a 入口分层：`kit.dart` / `kit_io.dart` / `kit_ui.dart`

Dart 没有 source set，用**分入口导出**做编译期隔离：

| 入口 | 依赖 | 谁能用 |
|---|---|---|
| `package:kit/kit.dart` | 纯 Dart（dart:core / convert） | Web、CLI、单元测试 |
| `package:kit/kit_io.dart` | `dart:io`（文件实现） | 移动 / 桌面 / CLI |
| `package:kit/kit_ui.dart` | Flutter（主题 + 组件 + 文案） | Flutter app |

> 「纯 Dart」指的是**这个入口的编译单元**不引 Flutter / `dart:io`，
> 不是指 `kit` 包的依赖树里没有 Flutter —— `kit/pubspec.yaml` 仍然声明 Flutter 依赖。
> 真正零 Flutter 依赖的是 `kit-agent` 和 `kit-membership`。
> 小程序端是纯 JS，**不 import kit** —— 它跟 Flutter 端共享的是契约，不是代码。

`kit.dart` 一旦 import 了 `dart:io`，Web 构建直接挂 —— 所以文件实现（`FileEntityStore` /
`FileUpdateStateStore`）永远只在 `kit_io.dart` 里。app 侧需要「Web 退化成内存」时
用条件导出（见 demo 的 `update_state_store_factory.dart`）。

## 〇.b 主题：token 驱动，一套组件

「每种风格各写一组组件」这条路**刻意不走**（同一件事要写四遍，越维护越歪）：

- 只有一套组件，从 `KitTheme.of(context)` 取当前 tokens（颜色 / 扩展色 / 排版 / 圆角 / 标签色板）
- 加一种风格 = 加一套 tokens（`theme_tokens.dart` 里一个工厂），不写新组件
- 5 套预设：Mono / Swiss / Notion / EInk / macOS

**代价**：风格专属的视觉细节（毛玻璃的 vibrancy 层、E-Ink 的网点底纹）只能靠 tokens
表达，表达不了的就退化。要恢复某个风格的真·专属组件时，把它作为可选组件放到 `ui/components/`，
由 app 自己挑 —— 别塞回底座把所有风格都拖上。

主题色值/排版/ColorScheme **不手抄**：整套值是一次性脚本换算过来的，改的时候
照着现有值核对。注意 Flutter 的 `TextStyle.height` 是**字号倍数**，不是绝对行高。

## 〇.c 存储：引擎 + codec 两层

`EntityStore`（引擎：内存 / 文件 / 未来数据库）+ `StoreCodec`（格式：`.json` / `.md` / 自定义）。
字段是 `Map<String, Object?>`，`Fields` extension 做宽松转换（`intOr` / `boolOr` / `listOrEmpty`）。

**规矩**：格式不锁死 markdown；旧文件读不坏（解码失败回默认值，不抛）；
需要关系型查询再上 drift/sqlite，别一开始就上。

## 〇.d agent：契约在 kit-agent，引擎可换

| 文件 | 内容 |
|---|---|
| `agent_runtime.dart` | 契约：`session(skill, {approver})` → `send(input)` 返回 `Stream<AgentEvent>` |
| `skill_definition.dart` | skill = systemPrompt + 工具集 + 模型/maxTurns |
| `skill_tool.dart` | 工具基类：名字 + 描述 + JSON Schema + `execute(args)` + `requiresApproval` |
| `tool_approval.dart` | `Allow` / `AllowAlways`（本任务免确认）/ `Deny`（理由回给模型）+ `AllowAllApprover` |
| `agent_event.dart` | `Text`（**流式增量块**）/ `ToolUse` / `ToolDone` / `ToolFailed` / `Result` / `Error` |
| `chat_log.dart` | 事件 → 消息列表（UI 只认消息，不认事件） |
| `chat_log_persistence.dart` | 聊天消息序列化（`ChatLogCodec`）+ 落盘恢复（`ChatLogPersistence`）：只存完成态、200 条上限、坏数据降级 |
| `fake_agent_runtime.dart` | 假运行时：不联网、不花钱、不需要 key |
| `engine/dart_agent_runtime.dart` | 本机实现（`dart_agent_core`） |
| `engine/gateway_agent_runtime.dart` | 后端实现（HTTP + SSE） |

**为什么引擎放在单独的 `engine/`**：框架耦合集中在一个目录，换框架只动这两三个文件。
`dart_agent_core` 的 API 踩坑（都已在文件注释里写明）：

- 审批闸门接 `AgentHook.beforeToolCall`，返回 `ToolCallHookResult.proceed()` / `deny(reason:)` ——
  不是 `AgentController`（旧文档里写的那个是猜的）
- `functionCallRequest` 事件的 `data` 是 **`List<FunctionCall>`**，不是单个
- `functionCallResult` 事件的 `data` 是 **`FunctionExecutionResultMessage`**（含 `results` 列表）

后两条踩错会在**首次调用工具时**崩溃，而纯契约单测发现不了 —— 所以有
`integration_dart_agent_runtime_test.dart` 用脚本化假 LLM 跑真实 loop。

## 〇.e 审批闸门：执行前拦截，不是 UI 提示

`requiresApproval = true` 的工具，执行前一定先问 `ToolApprover`：不放行就**根本不执行**，
拒绝理由作为工具结果回到模型，模型自己改道。闸门接在 `dart_agent_core` 的工具执行钩子上，
不是 UI 上弹个提示 —— 提示可以被绕过，执行前拦截不行。

「本任务免确认」的范围是**一轮对话**（存在 session 的 `_allowAlways` 集合里）：
换 skill、重启 app 都得重新问。

## 〇.f 逻辑 api 化

UI 的按钮和 agent 的工具必须调**同一个** data 层函数，连结果文案都是同一句。
规范原文见 `rules/CLAUDE.template.md`；落地例子见 `apps/demo/lib/todo/todo_store.dart` +
`todo_skill.dart` + `todo_chat_page.dart`。

## 〇.g 检查更新

`kit/lib/src/update/`：`AppVersion`（semver 比较）+ `UpdateChecker`（节流 → 拉清单 → 比版本）
+ `HttpUpdateSource` / `GitHubReleaseSource` + `UpdateStateStore`。

**为什么拆这么细**：版本号来自网络，一条脏数据不能把 app 打崩 ——
`AppVersion.parseOrNull` 解析不出来就返 null；`UpdateChecker` 把所有异常兜成 `FailedResult`；
失败也记检查时间，否则离线用户每次冷启动都要白等一次超时。

UI 侧 `UpdateDialog` 的强制更新**不可关闭**（`PopScope(canPop: false)` +
`barrierDismissible: false`），点「立即更新」后**继续挡着**；没有下载地址时降级成可关闭 ——
不留死胡同。

## 〇.h 多语言

`KitStrings`（抽象类）+ 四个 const 子类：`_ZhStrings`（简中）/ `_EnStrings`（英）/
`_ZhHantStrings`（繁中，继承 `_ZhStrings`，只覆盖用词差异）/ `_JaStrings`（日文，全量实现），
外加 `KitStringsScope`。
**不引 intl/ARB**：底座文案只有几十条，走代码生成会让下游改一句话都得跑 build。
加一门语言 = 加一个子类；加一条文案 = 四个子类各加一行（漏一边就是英文界面里冒中文）。

`KitAppShell` 把 `AppSettings.language` 落到 `MaterialApp.locale`，
让 Material 内置控件（日期选择器、复制菜单）也跟着切 ——
**但 delegate 用的是 `material_ui` 自带的 `GlobalMaterialLocalizations.delegates`，
不是 `flutter_localizations`**：两边都有 `GlobalMaterialLocalizations`，一起 import 会
`ambiguous_import`。`flutter_localizations` 还留在 `kit/pubspec.yaml` 的依赖里，但 shell 不引用它。

## 〇.i 会员 / 付费

`kit-membership/` 纯 Dart、零依赖：`PlanCatalog` + `MembershipManager` + `MembershipStore` +
`UsageTracker`。付费墙/升级页 UI 在 `kit/lib/src/ui/membership/`（依赖方向反过来）。

| 规矩 | 为什么 |
|---|---|
| 档位表写在代码里，不从服务器下发 | 下发的话额度上限能被随便改 |
| 会员资格只认**已验过签**的购买 | 没验签的购买等于送会员 |
| 过期 / 没验签 / 找不到档位 → 按免费档算 | 一个分支就够，不用到处判 |
| 额度用 `consume()` 扣，不自己加 | 扣了才知道超没超，扣超了不动计数 |
| 平台 SDK 不进这个模块 | 公共层不留计费 |

## 〇.j 跨端契约

小程序端**不是** Flutter 的 target —— 它没有 VM，跑不了 agent。所以它**不含 agent**，
跨端共享的是**契约**（`apps/<name>/contract/actions.json`）而不是代码。
各端各实现一份动作表，跑同一批黄金样例：谁改了行为或文案，红的就是谁。
见 `rules/MULTI-CLIENT.md`。

## 〇.k 平台能力归 app 层

底座不写平台接口（跳转商店、桌面快捷方式、通知、传感器）。理由：底座要给所有 app 用，
一旦有平台代码就得为每个平台维护一份，且 fork 下游想换实现得改底座。

例外只有一个，且不碰任何系统 API：**站内消息**（`AppNotification` / `NotificationStore` /
`AppNotificationList`）——它只是 app 内部的数据模型和列表，真发系统通知（FCM / 本地通知）
照样归 app 层。

推送的**传输层**可以在底座（`NtfyClient` —— 纯 HTTP，不碰任何系统 API，和
`HttpUpdateSource` / `GitHubReleaseSource` 一个性质）；**平台层**（`flutter_local_notifications`
弹系统通知、`firebase_messaging` 收后台推送）留在 `apps/*`。分界线还是「有没有系统 API」。

## 〇.l Flutter 踩坑记录（改这块前先看）

| 坑 | 现象 | 处理 |
|---|---|---|
| redirecting factory 构造器不能带默认值 | `default_value_in_redirecting_factory_constructor` | 默认值放目标构造器 |
| `AssistChip` 在 3.50 不存在 | 编译报 undefined | 用 `ActionChip` |
| `Radio.groupValue/onChanged` 已弃用 | analyze 报警 | 用 `RadioGroup` 包住子树 |
| `FilterChip` 默认画勾 | 和设计不符 | `showCheckmark: false` |
| 横向滚动里的 chip 不能用 `Flexible` | 无界宽度断言 | label 直接 `Text` |
| `double.clamp()` 返回 `num` | 类型不匹配 | `.toDouble()` |
| `showModalBottomSheet` 没有 `surfaceTintColor` | 参数不存在 | `elevation: 0` |
| 无限动画让 `pumpAndSettle` 永远等不到静止 | 测试超时 | 用 `TickerMode(enabled:)` 停 ticker |
| `IndexedStack` 一次构建所有页 | 骨架屏动画让测试挂 | 换 `StatefulShellRoute.indexedStack`：没访问过的分支不构建，切走的分支 `Offstage` + ticker 停 |
| Dart 的 `Duration` 是绝对时长 | 夏令时切换那天日期偏移 | 日期加减用 `DateTime(y, m, d + n)` |
| `dart fix --apply` 会乱改 import | 一次性搞坏 5 个文件 | 别对全仓无脑跑 |
| `node --test test/` 不认目录 | 0 个测试 | 用 glob：`node --test "test/*.test.js"` |

## 〇.m 明确不做的

- **不做 expect/actual 式的平台接口层**（用户拍板）—— 平台能力归 app
- **搬业务架构**（Repository / DI 容器 / 路由框架）—— 这个规模用不上
- **9 个可选展示组件**（MarkdownEditor / FilterBottomSheet / AIComponents /
  NotificationsButton / CollapsingHeader / CheckinHeatmapCard / HorizontalDateBar /
  TagPickerBottomSheet / AvatarHero）—— 真用到再补；每个为什么没迁、搬回来要做什么，
  见 [`FLUTTER_MIGRATION.md`](../FLUTTER_MIGRATION.md)

## 〇.n 首次启动引导

`kit/lib/src/onboarding/`（状态，纯 Dart）+ `kit/lib/src/ui/onboarding/`（两种 UI）。

两种形态，按 Apple HIG 选：**默认半屏 sheet**（`FeatureIntroSheet`，主界面可见、
扫一眼就关），**全屏分页**（`OnboardingFlow`）只在必须认真读几页时用。最初只做了全屏
分页，对照 HIG 才发现方向反了：HIG 说"理想情况用户用着就懂"，多页卖点轮播是
Material 的模式、Apple 不推荐（NN/g 实验还显示读完轮播的人反而觉得更难）。

sheet 的排版照 iOS 提醒事项首次打开那张**逐像素对过**：左对齐大标题 + 纵向列表
（每条左边一组彩色小图标、右边粗体标题 + 灰色说明）+ 底部通栏胶囊「继续」。
中间经历过「居中图标卡 + 开始使用」的版本，用户拿真机截图指出不是那个形态，
才改成现在这样 —— 记下来是因为「iOS 风格」四个字太容易脑补成通用的 Material 轮播，
有参照图时按图排，别从概念推。

| 取舍 | 为什么 |
|---|---|
| 完成状态按**版本**记（`completedVersion`） | 大版本更新后想再介绍新功能，换个版本号即可，不用清数据 |
| 状态在 kit、UI 在 kit_ui、弹不弹在 app 层 Gate | 三件事各自单测；底座不猜 app 的启动时机和「介绍什么」 |
| sheet 的 Gate **保留 child**、不替换 | sheet 语义就是「主界面还在，顺带介绍」；全屏页那种"挡住底栏"在这里反而错 |
| 关闭即看过（按钮 / 下滑 / 点遮罩） | 统一在 `show()` 的 future 之后写盘一次，别在两条回调里各写一遍 |
| `show()` 里按钮点击自动 pop | 否则按钮只调了回调、sheet 不关，future 永不完成、写盘不触发（踩过） |
| 欢迎页排版照截图：大标题 + 3–5 条左对齐列表 + 胶囊按钮 | 图标组支持 1/2/4 个（单图标 / 并排 / 2x2 网格）；颜色由 app 给，底座只排版不硬编码 |
| 顶部 App 图标是可选 `appIcon`（任意 Widget） | 密码 App 那种有图标、提醒事项那种没有；底座只管居中+间距，图标内容由 app 给 |
| 内容列表可滚、按钮钉底 | 条目多或屏幕矮时不把按钮顶出屏幕；iOS 大 detent 也是这个行为 |
| 按钮文案用「继续」不是「开始使用」 | 系统那张页就是「继续」；「开始使用」留给全屏引导最后一页 |
| 全屏 `OnboardingFlow` 保留 | 必须授权才能用、或首次要读几页的场景仍需要；不是删掉 |
| 横向圆点私有、不并进 `PageIndicator` | 后者是竖排、给全屏纵向详情页用，场景不同别混 |
| 便捷方法放 extension 不放接口默认实现 | Dart 的 `implements` 不继承方法体，写进接口每个实现类都得抄 |

设置页「重新查看」再调一次 `FeatureIntroSheet.show(...)` 即可，绕过状态判断、也不改完成标记 —— 主动重看和首次引导是两件事。

## 〇.o 产品外壳契约：底座给机制，不给业务

这一层是从 iOS 版 Trace 的产品经验里剥出来的 —— 那个 app 证明了「低摩擦捕获 +
统一收件 + 多入口一致 + 动手可退」是 agent app 的正确形态。底座把这四条变成契约，
让任何 fork 出去的 app 默认就长这样。

| 机制 | 底座给 | app 给 |
|---|---|---|
| 写操作有结果、有退路 | `ActionResult` / `UndoRegistry` / `showUndoableResult` | 数据层返回 `ActionResult`，破坏性操作登记撤销 |
| 今日摘要是「一份」答案 | `BriefEntry` / `TodayBrief` / `todayBriefText` / `TodayBriefCard` | 自己的条目 → `BriefEntry` |
| 捕获只有一条路 | `RawCapture` / `CaptureIntent` / `CaptureParser` / `CaptureResolver` | 解析规则、业务 `kind` |
| 信任阶梯 | `AIConsentGate`（kit-agent）+ `FakeAgentRuntime` | 哪些输入允许上云 |

三条规矩：

| 规矩 | 为什么 |
|---|---|
| **底座不写业务词汇**（`kind` 由 app 定，底座不写「提醒 / 清单 / 笔记」） | 底座一旦有业务模型，所有下游 app 都被迫按它的世界观写代码 |
| **撤销闭包住在数据层**（`UndoRegistry`），UI 只负责把它接到提示条上 | 闭包挂在 widget 上会随页面销毁一起没了；agent 与 UI 触发的写操作要能共用同一个退路 |
| **各入口共用同一句**（`todayBriefText`） | 通知 / 小组件 / 锁屏 / 聊天首屏各写一遍，几天后必然各说各话 |

还没做的（刻意）：多模态进 agent 契约（README 已划出本轮范围）、平台能力
（语音 / OCR / Widget / 锁屏 / 定位）、统一的条目流数据模型 —— 后者一旦定下
`kind` 枚举就越界了，现在只给「条目 → `BriefEntry`」的映射口。

## 〇.p 同名 / 近名机制消歧 —— 「不是什么」一列

改代码前先确认自己拿的是哪一个：下面这些名字长得像，住的层和职责完全不同。
本表只做文档消歧，**不改任何代码路径**。

| 名字 | 住在哪 | 是什么 | 不是什么 |
|---|---|---|---|
| `format/`（`KitDateFormat` / `SafeNumber` / `MarkdownPlainText` / `LocalizedSort` / `KitLog`） | `kit/lib/src/format/`（纯 Dart） | 不依赖 `BuildContext` 的纯函数工具：日期格式化、安全数值、去 Markdown、排序、日志 | **不是** Flutter 展示层；这里不能 import `flutter/...` / `package:material_ui` |
| `ui/format/`（`date_display.dart` / `brief_text.dart`） | `kit/lib/src/ui/format/`（Flutter） | 从 `BuildContext` 取当前语言 / 主题后拼给人看的文案：相对时间、日期、今日摘要那一句 | **不是**纯 Dart 工具；不能从纯 Dart 层引用，也不该塞进 `format/` |
| `StorageBackend`（kit） | `kit/lib/src/storage/storage_backend.dart` | 单文件读写的接口（设置 / 引导 / 聊天记录一个文件一份） | **不是**多实体存储；整份覆盖，数据多了用 `EntityStore` |
| `StorageBackend`（kit-membership） | `kit-membership/lib/src/storage.dart` | membership 包自己声明的同形接口（包零依赖，不能依赖 kit） | **不是** kit 的 `StorageBackend` 类型；demo 里用 `MembershipStorageAdapter` 转发 |
| `EntityStore` / `MemoryEntityStore` / `FileEntityStore` | `kit/lib/src/storage/`（文件版在 `kit_io.dart`） | 按 `subdir + id` 存多个实体（待办 / 通知） | **不是**单文件 `StorageBackend`；不要拿它存一份设置 |
| `AppNotification` / `NotificationStore` / `AppNotificationList` | `kit/lib/src/notification/notification.dart` + `kit_ui` | **站内消息**的数据模型 / 仓库 / 列表组件（消息中心、底栏角标） | **不是**系统通知，也不负责推送传输；别和 Flutter 的 `Notification`（widget 树冒泡）混用 |
| `ReminderSchedule` | `kit/lib/src/notification/reminder_schedule.dart`（纯 Dart） | 每日提醒**计划**：时间点、去重、撤销、序列化 | **不是**系统调度；不碰 `flutter_local_notifications` |
| `ReminderService` | `apps/demo/lib/platform/reminder_service.dart`（app 层） | 把 `ReminderSchedule` 翻译成系统每日重复通知（平台能力归 app） | **不是**计划数据层；不负责增删时间点 |
| `PushService` | `apps/demo/lib/platform/push_service.dart`（app 层） | ntfy / FCM 拉取 → 落 `NotificationStore` + 弹系统通知 | **不是**站内消息数据层，也不是提醒计划；没配 `--dart-define` 时是哑的 |
| `UndoRegistry` / `ActionResult` | `kit/lib/src/action/`（纯 Dart） | **业务写操作**的撤销登记与「一句结果 + 撤销令牌」 | **不是**文本编辑器撤销；闭包在数据层存活，不挂 widget |
| `UndoHistory` | `kit/lib/src/ui/components/undo_history.dart`（Flutter） | **文本编辑器**的撤销 / 重做栈（文本 + 光标快照） | **不是**业务写操作撤销；和 `UndoRegistry` 互不相干 |
| `ActionContract` / `runActionSamples` | `kit/lib/src/contract/action_contract.dart` | 跨端共享的黄金样例契约（文案 / 动作名对齐） | **不是** `ActionResult`；它钉契约，不承载一次写操作 |
| `AIConsentGate` | `kit-agent/lib/src/ai_consent_gate.dart`（纯 Dart） | 首次把数据发给 AI 前的**同意状态机**（超时、并发、撤销） | **不是**启动引导，也不是 UI；`presentationStream` 只通知外层该弹什么 |
| `OnboardingGate` / `OnboardingFlow` / `FeatureIntroSheet` / `OnboardingStore` | demo 闸门 + `kit_ui` / `kit` | 首次启动**功能介绍**的闸门、全屏分页、半屏 sheet 与完成状态 | **不是** AI 同意，也不阻断主界面（半屏 sheet 保留 child） |
| `UpdateGate` | `apps/demo/lib/platform/update_gate.dart`（app 层） | 冷启动检查更新并弹 `UpdateDialog` | **不是**同意门 / 引导闸门；没配更新源就完全不检查 |
| `KitAppShell` vs `Ios26AppShell` | `kit/lib/src/ui/shell/` vs `apps/demo/lib/theme/` | 前者是底座通用外壳（token 驱动）；后者是 demo 自带的 iOS26 明暗双 token 外壳 | **不是**底座新增主题；demo 专有实现，fork 可删 |
| `SettingsStore` vs `SettingsScreen` | `kit/lib/src/settings/` vs `kit/lib/src/ui/settings/` | 前者纯 Dart 持久化；后者只做展示和回调 | **不是**同一个职责；`SettingsScreen` 自己不读盘 |
| `CaptureIntent` / `CaptureResolver` | `kit/lib/src/capture/`（纯 Dart） | 「一次输入 → 一个意图」的**捕获管线**（本地优先、模型兜底） | **不是** agent 的工具调用；demo 的「一句话变待办」走 `SkillTool`，没接这条管线 |
