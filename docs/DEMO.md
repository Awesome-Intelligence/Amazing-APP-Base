# demo 走查 —— 底座到底能做出什么东西

`apps/demo/` 是一个待办助手 app（「待办助手」）。它同时是**两样东西**：

- **参考实现** —— 你 fork 底座做自己的 app，照着它长：怎么建路由、怎么把业务数据落到底座、怎么接 agent、怎么写「写操作有退路」。
- **底座的活文档** —— 每一屏都在演示底座的一条机制。想知道「这个底座能不能做出我那个 app」，不是去读 `kit/` 的 API 文档，是打开 demo 点一遍。

> 仓库里还有第二个 demo：`chat-demo/`（根目录）—— 那是**桌面对话 demo**，只验证 kit + agent 链路，不联网不花钱，不演示 app 结构。本文说的是 `apps/demo/`。

---

## 怎么跑

```bash
cd apps/demo && flutter run -d chrome    # 或 ios / android / macos / windows
```

demo 是 Flutter 端的一个普通 app，可以跑在 Web / iOS / Android / macOS / Windows 上。**不需要**任何配置就能跑起来 —— 不配 `--dart-define` 时，AI 对话、推送、检查更新、支付这几条路是哑的，其余功能（待办增删、撤销、组件目录、模板屏、主题语言切换、引导、提醒设置）全都能玩。

### 可选的 `--dart-define`

| 变量 | 打开什么 | 不配会怎样 | 代码位置 |
|---|---|---|---|
| `ANTHROPIC_API_KEY` | agent 真的调模型 | 输入框发出去没有回复；**列表增删、撤销、额度面板照常可用** | `apps/demo/lib/todo/todo_chat_page.dart` |
| `NTFY_SERVER` + `NTFY_TOPIC`（可选 `NTFY_TOKEN`） | ntfy 轮询拉取 → 站内消息 + 系统通知 | 这条通道整个不存在 | `apps/demo/lib/platform/push_service.dart` |
| `FIREBASE_API_KEY` / `FIREBASE_APP_ID` / `FIREBASE_SENDER_ID` / `FIREBASE_PROJECT_ID` | FCM 后台推送（app 被杀也能到） | 同上；还要有真实 Firebase 项目 | `apps/demo/lib/platform/push_service.dart` |
| `GATEWAY_URL`（可选 `GATEWAY_TOKEN`） | 把 FCM token 登记到后端网关 | 网关不知道往哪儿推 | `apps/demo/lib/platform/push_service.dart` |
| `UPDATE_MANIFEST_URL` | 检查更新（清单源，**支持最低版本强制更新**） | 完全不检查更新 | `apps/demo/lib/platform/update_gate.dart` |
| `UPDATE_GITHUB_REPO` | 检查更新（GitHub Release 源） | 同上（两个都不配就不检查） | `apps/demo/lib/platform/update_gate.dart` |

带上推送与更新一起跑：

```bash
cd apps/demo && flutter run -d android \
  --dart-define=ANTHROPIC_API_KEY=sk-... \
  --dart-define=NTFY_SERVER=https://ntfy.sh \
  --dart-define=NTFY_TOPIC=my-app \
  --dart-define=GATEWAY_URL=http://127.0.0.1:8787 \
  --dart-define=GATEWAY_TOKEN=xxx \
  --dart-define=UPDATE_GITHUB_REPO=owner/repo
```

demo 里的当前版本号是常量 `demoAppVersion = '1.2.0'`（`apps/demo/lib/main.dart`），真项目从 `package_info_plus` 读 —— 检查更新只拿它跟清单里的 `latestVersion` 比，来源不影响逻辑。

### 页面 → 底座能力 → 代码位置

| 页面 | 演示了底座的哪块机制 | 代码位置 |
|---|---|---|
| 待办（页签 1） | agent 事件流 + 打字机、危险工具审批闸门、会员额度闸门、写操作撤销、今日摘要一句话、聊天记录持久化 | `apps/demo/lib/todo/todo_chat_page.dart` |
| 通知（页签 2） | 站内消息数据层（`NotificationStore`）、未读数驱动底栏角标、点开即已读 | `apps/demo/lib/notifications/notification_page.dart` |
| 组件（页签 3） | kit 已迁移组件的全量清单 —— 切风格/深浅/语言后一眼看出谁没跟上主题 | `apps/demo/lib/gallery/gallery_page.dart` |
| 模板（页签 4） | 页面结构范式：`KitListScreen`（搜索接管页头、筛选、三种视图、双空态）+ `KitFormScreen` | `apps/demo/lib/templates/templates_page.dart` |
| 设置（浮在页签之上） | 通用设置（外观/动效/语言）+ app 自定义分区（`extraSections`） | `apps/demo/lib/app_router.dart` 的 `/settings` |
| 每日提醒 | 提醒计划纯 Dart（时间点/去重/撤销）+ app 层系统调度 | `apps/demo/lib/reminder/reminder_page.dart`、`apps/demo/lib/platform/reminder_service.dart` |
| 首次启动引导 | 半屏 `FeatureIntroSheet` 闸门，主界面照常可见 | `apps/demo/lib/onboarding/onboarding_gate.dart`、`apps/demo/lib/onboarding/demo_onboarding.dart` |

底栏四个页签由 `StatefulShellRoute.indexedStack` 驱动（`apps/demo/lib/app_router.dart`）：**一个分支一个独立 Navigator**，切页签不重建页面、栈和滚动位置都留着，深链直接落到对应页签，web 上 URL 跟着页签走。设置页不在任何分支里 —— 它挂在根导航器上（`parentNavigatorKey: _rootNavigatorKey`），返回时回到原来的页签。

---

## 四个页签分别是什么

| 页签 | 标签 | 页面类 | 一句话 | 底座机制 |
|---|---|---|---|---|
| 1 | 待办 | `TodoChatPage` | 待办面板 + 对话区 + 输入框 | agent skill、工具审批、额度闸门、撤销、摘要 |
| 2 | 通知 | `NotificationPage` | 站内消息列表 + 全部已读 | `NotificationStore` + `AppNotificationList` + 角标 |
| 3 | 组件 | `GalleryPage` | kit 组件的可视化清单（按 20 个分组铺开） | `kit_ui` 的组件 + 主题 token 联动 |
| 4 | 模板 | `TemplatesPage` | 列表页 + 表单页的页面结构范式 | `KitListScreen` / `KitFormScreen` |

### 页签 1 · 待办

三层结构：页头（标题「待办助手」+ 档位徽标「免费版 · 剩 N 次」+ 「升级/档位」按钮 + 设置图标）→ 待办面板（列表 + 今日摘要一行 + 「删最后一个」）→ 对话区（`ChatMessageList`）+ 输入条（`ComposerField`）。

演示的六件事：

| 演示什么 | 怎么体现 | 底座机制 |
|---|---|---|
| 流式打字机 | 说话时回复逐字出现 | `AgentEventText` 增量 → `ChatLog` → `kit_ui` 的 `ChatMessageList` |
| 危险工具要先批准 | agent 删待办时弹一张审批卡（显示工具名、参数、风险说明，可拒绝 / 允许一次 / 本任务免确认） | `SkillTool.requiresApproval` + `ToolApprover` + `ToolApprovalCard` |
| 人和 agent 共用一份数据 | agent 加的待办立刻出现在面板列表里 | 同一个 `TodoStore` + `EntityStore` |
| AI 有额度 | 免费档每天 3 次，超了弹额度付费墙 | `MembershipManager.consume('ai')` + `QuotaPaywall` |
| 写操作有退路 | 删除后底部出现「撤销」提示条 | `ActionResult` + `UndoRegistry` + `showUndoableResult` |
| 聊天记录重启还在 | 聊过 / 操作过的消息落盘，杀掉 app 重开仍在 | `ChatLogPersistence` + `ChatLogCodec`（`kit-agent`）+ kit 的 `StorageBackend` |

面板上「添加待办」「删最后一个」和 agent 的 `add_todo` / `delete_todo` 工具，**调的是同一个函数**（详见主线 B）。

#### 聊天记录持久化（已接）

机制在 `kit-agent`（纯 Dart），落盘后端由 app 注入 —— 和 kit 的 `StorageBackend` 同形：

| 层 | 给什么 | 负责什么 |
|---|---|---|
| `ChatLog` | `completedMessages` / `completedStream` / `restore()` | 把「已完成消息」和流式中间态分开：打字机增量阶段不触发落盘，整轮结束（`AgentEventResult`）或终态消息（用户 / 系统 / 错误）才推 completed 流 |
| `ChatLogCodec` | `encode` / `decode` | 消息 ↔ JSON（带 `version`）；默认只留最近 200 条；JSON 坏了 / 版本对不上返回空列表、坏条目跳过，不抛异常 |
| `ChatLogPersistence` | `attach()` / `save()` / `dispose()` | 启动时读盘恢复，之后监听 completed 流自动串行写盘；读写异常都静默降级，不让 app 崩 |

**System / Error 也会落盘**：它们是终态消息而不是流式中间态 —— System 记着操作结果（已添加 / 已删除 / 购买结果），Error 记着这一轮为什么没回复；丢掉它们重启后的历史会和用户当时看到的不一致。流式途中被打断的半截助手气泡不落盘。

demo 怎么接的：

- `apps/demo/lib/platform/chat_log_storage_factory.dart` 用条件导出分平台：移动端 / 桌面用 `FileStorageBackend`（`getApplicationSupportDirectory()/chat-history.json`），Web 退化成 `MemoryStorageBackend`（`dart:io` 不会进 Web 构建）。
- `main.dart` 启动时解析出后端，注入 `DemoApp` → 路由 → `TodoChatPage`；页面 `initState` 调 `attach()` 恢复历史，`dispose` 收尾。待办 / 通知 / 会员仍是内存实现，不共用聊天记录这份 backend（单文件后端整份覆盖，必须各用各的文件）。

下游 fork 的使用方式（一行都不用改 `ChatLog` 的事件处理）：

```dart
final backend = FileStorageBackend('$dir/chat-history.json');
final history = ChatLogPersistence(
  log: log,
  read: backend.read,
  write: backend.write,
);
await history.attach(); // 启动时：恢复历史 + 开始自动落盘
// dispose 时：await history.dispose();
```

### 页签 2 · 通知

纯展示页。数据在 `DemoStore.notifications`（底座的 `NotificationStore`），底栏角标和这页列表读的是同一份未读数。

| 演示什么 | 说明 |
|---|---|
| 站内消息数据层 | 落 `EntityStore`，内存实现给 demo，文件实现（`FileEntityStore`）给真机 |
| 未读数 → 角标 | `store.unread` 同时喂给底栏 `badgeCount` 和页面 |
| 点开即已读 / 全部已读 | `NotificationStore.markRead` / `markAllRead` |
| 消息从哪来 | ① agent 每一轮回复自动落一条（「助手回复完成」）② ntfy / FCM 推来的（需 `--dart-define`） |

> 这一页**不含平台推送**。FCM / 系统通知是平台能力，归 app 层（见 `rules/KIT-NOTES.md` 〇.k）。

### 页签 3 · 组件

不是一个「示例页」，是**主题联动的检查表**：单元测试只能证明「点得动」，证明不了「五套风格下都好看」。所有组件摆在同一个滚动流里，切主题 / 切深浅 / 切语言之后一眼就能看出哪块写死了圆角、哪块用了硬编码颜色。

分组：按钮、卡片、标签与选择、输入、列表行、日历、骨架屏、空状态、反馈与进度、菜单与下拉、头像、统计卡、今日摘要、底部导航 + 分页指示器、弹窗、会员、对话、工具审批、语言。

两个值得注意的点：

- 标签颜色传的是**色名**（`'sage'`）不是 `Color` —— 组件自己按主题取色，这样换风格时标签跟着变。
- 「会员」「对话」「工具审批」三组是**静态样例**，用于一眼看清付费墙、审批卡、工具步骤折叠长什么样；真正跑起来的会员流程在页签 1 的页头。

### 页签 4 · 模板

看的是**页面结构**，不是单个组件：搜索怎么接管页头、筛选怎么切、空态有几种、网格/日历怎么换。所有业务列表页照这个结构抄。

| 演示什么 | 怎么体现 |
|---|---|
| 搜索接管页头 | 点放大镜 → 页头变成搜索框，输入即过滤 |
| 筛选与搜索共存 | 顶部 `全部/家人/同事/朋友/宠物`，选「宠物」是**有筛选但没结果**那一支空态 |
| 三种视图 | 页头一个按钮循环切 列表 → 网格 → 日历；也可以从右上角菜单选 |
| 双空态 | `EmptyStates.contacts()`（没数据） vs `EmptyStates.noSearchResults(query)`（有条件没结果） |
| 表单页范式 | 点条目进 `KitFormScreen`：分节、必填校验、保存后回填列表；新增/编辑共用一套 |

---

## 三条主线

这三条是 demo 的骨架 —— 走通这三条，就知道底座给的「产品外壳契约」怎么用。

### 主线 A · 低摩擦捕获：说一句话变待办

**怎么操作**
1. 切到「待办」页签，在底部输入框说一句「记一下：周五交周报」，发送。
2. agent 收到后调 `add_todo` 工具 → 待办面板列表多一条 → 面板头部那行今日摘要跟着变。
3. 这一轮结束后，助手回复落成一条**站内通知**（「通知」页签多一条，底栏角标 +1）。

**演示了底座的哪块机制**

| 机制 | 底座给出什么 | demo 怎么用 |
|---|---|---|
| agent skill | `SkillDefinition`（人设 + 工具列表） | `todo_skill.dart` 的 `todoSkill(store)` |
| 工具 | `SkillTool` + JSON Schema | `AddTodoTool` / `ListTodosTool` / `DeleteTodoTool` |
| 事件流 | `AgentSession.send()` 返回 `Stream<AgentEvent>` | `ChatLog.onEvent` 把事件变成消息，UI 只认消息不认事件 |
| 额度闸门 | `MembershipManager.consume('ai')` | **发消息之前**先扣额度；超了直接拦（不改计数），弹额度付费墙 |
| 危险工具审批 | `SkillTool.requiresApproval` + `ToolApprover` | `delete_todo` 标了 `requiresApproval = true`，执行前弹审批卡 |
| 数据落盘 | `EntityStore`（`StoredEntity` + `Fields`） | `TodoStore` 用 `MemoryEntityStore`，真机换 `FileEntityStore` |
| 结果文案 | `ActionResult.text` | 人看到的提示和模型看到的 `ToolOutput.text` 是**同一句** |

**代码在哪**
`apps/demo/lib/todo/todo_chat_page.dart` 的 `_send()`；`apps/demo/lib/todo/todo_skill.dart`；`apps/demo/lib/todo/todo_store.dart`。

**一处要分清**：demo 里「一句话变待办」走的是 **agent 工具**，不是底座的**捕获管线**（`CaptureResolver` / `CaptureIntent`）。捕获管线（打字 / 语音 / 剪贴板 / 截图 / 外部入口 → 一条解析管线 → 一个意图）在 kit 里是有的，demo 没接 —— 底座的立场是「本地规则优先、模型兜底」，等你真有「一句话解析成结构化字段」的需求时再接（见后文「demo 刻意没做的」）。

### 主线 B · 写操作有退路：删除有撤销，**agent 删的也能撤**

**怎么操作（两条路，结果一样）**

| 路径 | 操作 | 会发生什么 |
|---|---|---|
| UI 删 | 面板右上「删最后一个」，或列表行尾的删除图标（先弹 `DeleteConfirmDialog`） | 底部出现一条提示：「已删除」+「撤销」按钮 |
| agent 删 | 让 agent 删掉某条待办 | 先弹 `ToolApprovalCard`（工具名 + 参数 + 风险说明），允许后同样出现「已删除」+「撤销」 |

两条路点「撤销」，待办都原样回来。

**演示了底座的哪块机制**

关键在**「UI 按钮和 agent 工具调同一个 `TodoStore.remove`」**这件事上：

```
UI 的「删最后一个」  ──┐
                       ├──►  TodoStore.remove(id)   ← 唯一的一份删除逻辑
agent 的 delete_todo ──┘        │
                                ├─ 删数据
                                └─ undo.record('已删除', 恢复闭包)  →  ActionResult(text, undoToken)
                                                                    │
                       ┌────────────────────────────────────────────┘
                       ▼
              UndoRegistry（令牌 + 10 分钟 TTL + 最多 50 条）
```

| 机制 | 底座给出什么 | 为什么这么设计 |
|---|---|---|
| `ActionResult` | 一句文案 + 可选的撤销令牌 | 规矩是**文案只有一份** —— 人（UI 提示条）和模型（工具返回值）读同一个 `text`，不会各写一遍 |
| `UndoRegistry` | 撤销闭包住在**数据层**，不挂在 widget 上 | 闭包活得比那一屏 UI 长：用户切了页、过了几秒才点「撤销」，挂在 widget 上的闭包早随页面销毁了 |
| 同一个写操作多入口触发 | 撤销**只认令牌、不认来源** | 谁触发（UI / agent / 通知）都拿到同一个令牌 |
| 撤销有时间窗 | TTL 10 分钟、同时最多 50 条 | 过期后数据可能已被后续操作覆盖，撤回去反而更糟 —— 宁可撤不成，也不撤出一个更糟的状态 |
| 撤销撤不成时 | `registry.undo(token)` 返回 null，**静默失败** | 不弹「撤销失败」比弹一句更不打扰 |

**agent 删的也能撤，具体怎么做到的**（`todo_chat_page.dart` 的 `_send()`）：

1. 发消息前先记下 `undoBefore = store.lastAction?.undoToken`；
2. 这一轮跑完，比较 `store.lastAction` 的令牌有没有变；
3. 变了 = agent 这一轮动了数据 → `showUndoableResult(context, action, store.undo)` 把撤销提示条挂上。

因为 agent 的 `delete_todo` 工具和 UI 按钮走的是同一个 `remove`，令牌落在**同一个登记表**里，所以 UI 这边不用区分「这动作是谁干的」，直接拿 `lastAction` 就能挂撤销。

**契约钉住的是文案**：`apps/demo/contract/actions.json` 里每个 action 的 `expect` 片段必须出现在返回文案里，改一边忘了改另一边，`apps/demo/test/todo_contract_test.dart` 就红。Flutter 端的动作表在 `apps/demo/lib/todo/todo_actions.dart`，小程序端在 `apps/demo/miniprogram/logic/actions.js` —— 两端跑的是**同一份 JSON**。

### 主线 C · 多入口一致：今日摘要在各入口是同一句

**怎么操作**
1. 待办页签 → 面板头部那行小字，就是今日摘要（正在做什么 / 接下来是什么 / 还剩几件）。
2. 切到「组件」页签 → 「今日摘要」分组 → `TodayBriefCard` 卡片顶部是同一句话。

**演示了底座的哪块机制**

| 层 | 底座给出什么 | 分工 |
|---|---|---|
| 纯 Dart 层 | `TodayBrief.from(entries, now:)` | 只管**口径**：哪些条目算今天的、「正在进行」怎么判定、没定时间的排在后面。底座不知道你的条目是待办还是日程 |
| 措辞层 | `kit_ui` 的 `todayBriefText(brief, strings)` | 只管**这一句话怎么拼**。文案要本地化，`KitStrings` 住在 Flutter 层，纯 Dart 层引用不了，所以措辞在 `kit_ui` |

所以底座的规矩是：**数据一份，措辞一句，各入口只负责渲染**。demo 里两处入口（面板头部、摘要卡片）走的是同一个 `todayBriefText(brief, KitStringsScope.of(context))`（卡片组件内部那一句在 `kit/lib/src/ui/components/today_brief_card.dart`）。

底座的设计意图还更远：聊天首屏、通知正文、桌面小组件、锁屏实时活动、快捷指令的回答，都应该调这一个函数，否则几天后它们就会各说各话（时间格式不同、「接下来」口径不同、有的漏了逾期的条目）。

> 诚实说明当前 demo 的投影范围：demo 只做了**面板头部**和**摘要卡片**两个入口。通知页的正文目前是助手回复原文，**不是**摘要 —— 真要做「通知正文 = 今日摘要」，在 `NotificationStore.add(body: todayBriefText(...))` 那一处换成同一句即可。

**代码在哪**
`apps/demo/lib/todo/todo_chat_page.dart` 的 `_briefText` getter；底座在 `kit/lib/src/brief/today_brief.dart` 与 `kit/lib/src/ui/format/brief_text.dart`。

### 主线 D · 首次启动引导：半屏 sheet，主界面照常可见

**怎么操作**：首次冷启动 → 主界面**已经在那里**（不是全屏遮住），底部弹一张卡片：黑圆角方块图标 + 一句大标题「欢迎使用待办助手」+ 四条功能介绍（图标组 / 粗体标题 / 灰色说明）+ 底部「继续」。点「继续」、下滑关掉、或点遮罩关闭 —— 都算「看过」，写盘。

**演示了底座的哪块机制**

| 机制 | 底座给出什么 | demo 怎么用 |
|---|---|---|
| 半屏功能介绍 | `FeatureIntroSheet` / `FeatureIntroItem`（图标组、标题、说明、着色） | `demo_onboarding.dart` 给内容（图标和颜色属于**内容**，由 app 给；底座只管排版、弹起、写盘） |
| 一次性闸门 | `OnboardingStore` / `OnboardingState` | 按**版本**记（`completedVersion`）：大版本更新后想再介绍一次，换版本号即可，不用清数据 |
| 完成状态持久化 | `MemoryOnboardingStore` / `StorageBackedOnboardingStore` | demo 用内存版（重启 app 会再弹一次）；真机用 `StorageBackedOnboardingStore` + `FileStorageBackend` |

**代码在哪**
`apps/demo/lib/onboarding/onboarding_gate.dart`（app 层闸门 —— **它不替换 child**，sheet 的语义就是「主界面已经在那儿，顺带介绍几个点」）；`apps/demo/lib/onboarding/demo_onboarding.dart`（内容）。

设置页里还有一条「**重新查看引导**」：直接在当前页弹同一张 sheet，绕开状态判断、也不改完成标记（语义是「用户主动要看」，跟启动闸门分开）。

> 底座还有全屏分页版引导（`OnboardingFlow` / `OnboardingPage`），demo 用的不是它 —— 半屏 sheet 不打断用户，是 demo 的选择。

---

## 设置页里有什么

设置页由底座的 `SettingsScreen` 渲染通用部分，demo 通过 `extraSections` 追加自己的分区。

| 分区 | 项 | 说明 | 代码位置 |
|---|---|---|---|
| 外观 | 主题风格 | 5 套：`mono` / `swiss` / `notion` / `eInk` / `macOS` | kit 的 `SettingsScreen` |
| 外观 | 深浅模式 | 跟随系统 / 强制浅色 / 强制深色 | 同上 |
| 外观 | 减少动效 | 关掉后所有转场时长归零（`motionDuration`） | 同上 |
| 语言 | 界面语言 | 跟随系统 / 简体中文 / 繁体中文 / 英文 / 日文，**实时切换**（不用重启） | 同上 |
| 帮助（demo 追加） | 重新查看引导 | 在当前页弹同一张引导 sheet | `apps/demo/lib/app_router.dart` |
| 帮助（demo 追加） | 每日提醒 | 进 `/settings/reminders` → `ReminderPage` | `apps/demo/lib/reminder/reminder_page.dart` |

**每日提醒页**做什么：总开关 + 每天若干个时间点（`ReminderSchedule` 纯 Dart 管时间点、去重、撤销、通知 ID）+ 「添加提醒时间」（`showTimePicker`）+ 删掉一个时间点后给一条**可撤销**的提示条。系统定时是 app 层（`ReminderService`：重排前先按 ID 区间取消旧的，不留残留；Web 上不支持系统定时，异常被兜住）。

**三件不在设置页、但你一定会找的东西**：

| 你想找的 | 它在哪 | 为什么不在设置页 |
|---|---|---|
| 会员 / 订阅 | 待办页签页头的「升级」（免费档）或「档位」（已付费）按钮 → `UpgradeSheet` | 升级入口贴着「花钱」的地方（页头显示着「剩 N 次」），比塞进设置更深 |
| 付费墙 | 额度用尽时自动弹 `QuotaPaywall`；组件页签也有静态样例 | 付费墙只回答「为什么被挡住」，档位对比属于升级面板 —— 两段分开是刻意的 |
| 检查更新 | 启动时自动检查（`UpdateGate`），不是设置页里的按钮 | 更新检查不该打扰正在用 app 的人；没配 `--dart-define` 就完全不检查 |

会员这块 demo 演示的是完整链路：`MembershipManager`（真 `MembershipManager` + `MembershipStore` + `UsageTracker`）+ 假商店 `DemoBilling`（价格文案来自商店、买完要验签、恢复购买是独立入口）。档位表写在代码里而不是服务器下发 —— 下发的话额度上限能被随便改。

---

## demo 刻意没做的

**demo ≠ 底座的全部。** 下面这些底座支持（或规划了），但 demo 里看不到 —— 别把 demo 当成能力上限。

| 能力 | 底座里有 | demo 里为什么看不到 | 接上要做什么 |
|---|---|---|---|
| 网关模式（agent 跑在后端） | `AgentMode.gateway` + `GatewayAgentRuntime` | demo 只用 `AgentMode.local`（本机 loop，工具跑在用户设备上） | 改 `createAgentRuntime` 的 mode，传 `baseUrl` / `gatewayToken`；UI 一行不改 |
| 数据落盘（待办 / 通知 / 引导 / 会员） | `FileEntityStore` / `FileStorageBackend` / `StorageBackedOnboardingStore` | 这几块 demo 仍用内存实现（`MemoryEntityStore` / `MemoryStorageBackend` / `MemoryOnboardingStore`）→ **重启后待办、通知、引导状态都会丢**（**聊天记录已经接上文件落盘**，见上文「聊天记录持久化（已接）」） | 待办 / 通知 / 引导换掉 `apps/demo/lib/main.dart` 里对应的 backend；会员还涉及 `MembershipStore` / `UsageTracker` 的 backend |
| ntfy / FCM 推送 | kit 的 `NtfyClient` + 数据层；app 层的 `PushService` | 没配 `--dart-define` 时整条路是哑的（代码在，但不跑） | 配 `--dart-define`；FCM 还要真实 Firebase 项目 |
| 检查更新 | `UpdateChecker` / `HttpUpdateSource` / `GitHubReleaseSource` / `UpdateDialog` | 不配 `UPDATE_MANIFEST_URL` / `UPDATE_GITHUB_REPO` 就完全不检查 | 配 `--dart-define`（清单源才支持强制更新） |
| 真实支付 | `BillingProvider` 接口 | `DemoBilling` 是假商店：价格写死、恒 `verified = true` | 接 Play Billing / StoreKit，实现 `BillingProvider` |
| 捕获管线 | `RawCapture` / `CaptureIntent` / `CaptureParser` / `CaptureResolver`（本地优先、模型兜底） | **完全没接** —— demo 的「一句话变待办」走的是 agent 工具，不是捕获管线 | 写一个 `CaptureParser` 实现，喂 `CaptureResolver.resolve()` |
| 语音 / 剪贴板 / 截图捕获 | `CaptureSource.speech` / `clipboard` / `image` | 麦克风按钮只弹一句「语音输入暂未接入」 | 转写/读剪贴板是平台能力，归 app 层 |
| 深链 | kit 的 `AppDeepLink` | demo 没接（提醒通知的 payload 写死成 `'/todo'` 字符串，但没有深链路由表） | 建一张路径 → 路由的表 |
| 桌面小组件 / 锁屏实时活动 / 快捷指令 | `todayBriefText` 设计的下游投影 | 底座没实现，demo 也没有 | 各端自己做投影，**文案仍调同一句** |
| 全屏分页引导 | `OnboardingFlow` / `OnboardingPage` | demo 选的是半屏 `FeatureIntroSheet` | 想换就换，两者都在 kit_ui |
| 会员权益实际生效 | 档位表里有 `export` / `themes` 权益 | demo 里权益只影响额度数字和提示文案，**没有真的锁住主题或导出** | 在入口处查 `membership.has('export')` |
| 写操作撤销的多种 UI 形态 | `UndoRegistry` + `showUndoableResult` / `showUndoableActionToast` | demo 只用了「一条提示条 + 撤销」这一种形态 | 组件直接用。<br>（注意别和 kit 的 `UndoHistory` 搞混 —— 那是**文本编辑器**的撤销/重做，存的是「文本 + 光标」快照，跟写操作撤销是两回事） |

**demo 之外还有一份客户端**：`apps/demo/miniprogram/` 是一套完整的**微信小程序端**（`logic/store.js` 业务逻辑、`logic/actions.js` 动作表、`logic/storage.js` 存储适配、4 语言的 `i18n/`、`test/contract.test.js`）。它跑的是**同一份** `apps/demo/contract/actions.json`，所以两端行为和文案不会分叉；它**不含 agent 底座**（小程序没有 DOM/Skiko，见 `rules/MULTI-CLIENT.md`）。

---

## 相关文件速查

| 文件 | 内容 |
|---|---|
| `apps/demo/lib/main.dart` | 根：设置状态 + 路由 + `PushService`，交给 `Ios26AppShell` 定主题/语言 |
| `apps/demo/lib/app_router.dart` | 四个页签的分支 + 设置页 + 提醒页的路由 |
| `apps/demo/lib/home_shell.dart` | 底栏 + 返回键三段语义 |
| `apps/demo/lib/demo_store.dart` | 全局状态（设置 + 站内消息 + 未读数） |
| `apps/demo/lib/todo/todo_store.dart` | 业务数据与业务动作（`add` / `remove` / `summary`） |
| `apps/demo/lib/todo/todo_skill.dart` | agent 的 skill 定义与三个工具 |
| `apps/demo/lib/todo/todo_actions.dart` | 契约动作表（Flutter 端实现） |
| `apps/demo/lib/todo/todo_chat_page.dart` | 页签 1：待办 + 对话 |
| `apps/demo/lib/notifications/notification_page.dart` | 页签 2：消息中心 |
| `apps/demo/lib/gallery/gallery_page.dart` | 页签 3：组件目录 |
| `apps/demo/lib/templates/templates_page.dart` | 页签 4：列表/表单模板 |
| `apps/demo/lib/onboarding/onboarding_gate.dart` · `onboarding/demo_onboarding.dart` | 首次启动引导闸门与内容 |
| `apps/demo/lib/reminder/reminder_page.dart` · `platform/reminder_service.dart` | 每日提醒（底座计划 + app 层系统调度） |
| `apps/demo/lib/platform/update_gate.dart` | 启动时检查更新 |
| `apps/demo/lib/platform/chat_log_storage_factory.dart`（+ `_io` / `_web`） | 聊天记录落盘后端：移动端 / 桌面 `FileStorageBackend`，Web 内存 |
| `kit-agent/lib/src/chat_log_persistence.dart` | 聊天消息序列化（`ChatLogCodec`）+ 落盘恢复（`ChatLogPersistence`） |
| `apps/demo/lib/platform/push_service.dart` | ntfy / FCM → 站内消息 + 系统通知 |
| `apps/demo/lib/demo_billing.dart` | 假商店 |
| `apps/demo/lib/theme/ios26_theme.dart` · `ios26_app_shell.dart` | demo 自带的 iOS26 主题与外壳（挂在 `macOS` 风格位上） |
| `apps/demo/contract/actions.json` | 跨端契约（两端共享的黄金样例） |
| `apps/demo/test/` | 钉住行为的单测（见下） |
| `apps/demo/main_tour.dart` | 临时巡检入口：把主要页面逐个截图落盘（跑完即可删） |

### 被单测钉住的行为

| 测试文件 | 钉住了什么 |
|---|---|
| `test/todo_contract_test.dart` | 契约样例的返回文案必须包含 `expect` 片段 |
| `test/todo_chat_page_test.dart` | 首屏渲染、主题切换不崩 |
| `test/templates_page_test.dart` | 搜索接管页头、筛选、视图切换、空态分支、表单回填 |
| `test/notification_page_test.dart` | 空态、点开即已读、全部已读 |
| `test/onboarding_gate_test.dart` | 看过就不弹、版本变化才重弹 |
| `test/reminder_page_test.dart` | 删掉提醒时间点能撤销 |
| `test/membership_flow_test.dart` | 升级 → 买 → 档位和额度真的变 |
| `test/update_gate_test.dart` | 检查更新的交互（不联网） |
| `test/chat_history_persistence_test.dart` | 杀掉 app 重开后聊天记录恢复、`FileStorageBackend` 文件恢复链路 |
| `test/ios26_theme_test.dart` | 明暗两套 token 独立 |
| `test/support.dart` | 起一个完整 demo app 的公共脚手架 |

---

**下一步**：看懂了 demo 想知道「底座为什么这么切」，读 [`PRODUCT-SHELL.md`](PRODUCT-SHELL.md)（底座给机制、不给业务的三条准入判据）和 [`../rules/KIT-NOTES.md`](../rules/KIT-NOTES.md)（边界与取舍）。要动手 fork，`cp -r apps/demo apps/myapp` 然后照 [`../CONTRIBUTING.md`](../CONTRIBUTING.md) 改。
