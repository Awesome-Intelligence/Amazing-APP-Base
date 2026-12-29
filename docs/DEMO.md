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

demo 是 Flutter 端的一个普通 app，可以跑在 Web / iOS / Android / macOS / Windows 上。**不需要**任何配置就能跑起来 —— 不配 `--dart-define` 时，AI 对话、**远程推送**（ntfy / FCM）、检查更新这几条路是哑的；支付走本地假商店 `DemoBilling`（不联网、不扣费，真实商店插件 Play Billing / StoreKit 仍未接入），会员购买闭环能完整走通。其余功能（待办增删/完成/撤销、单条待办提醒、每日提醒、本地通知、组件目录、模板屏、主题语言切换、引导）全都能玩。本地通知的定时排程依赖平台插件：Android / iOS / macOS / Windows 支持；Web 与 Linux 的插件不支持 `zonedSchedule`（异常被兜住，不排程，见下文「本地通知与提醒」）。

### 可选的 `--dart-define`

| 变量 | 打开什么 | 不配会怎样 | 代码位置 |
|---|---|---|---|
| `ANTHROPIC_API_KEY` | agent 真的调模型 | 输入框发出去没有回复；**列表增删、撤销、额度面板照常可用** | `apps/demo/lib/todo/todo_chat_page.dart` |
| `NTFY_SERVER` + `NTFY_TOPIC`（可选 `NTFY_TOKEN`） | ntfy 轮询拉取 → 站内消息 + 系统通知 | 这条通道整个不存在 | `apps/demo/lib/platform/push_service.dart` |
| `FIREBASE_API_KEY` / `FIREBASE_APP_ID` / `FIREBASE_SENDER_ID` / `FIREBASE_PROJECT_ID` | FCM 后台推送（app 被杀也能到） | 同上；还要有真实 Firebase 项目 | `apps/demo/lib/platform/push_service.dart` |
| `GATEWAY_URL`（可选 `GATEWAY_TOKEN`） | 把 FCM token 登记到后端网关 | 网关不知道往哪儿推 | `apps/demo/lib/platform/push_service.dart` |
| `UPDATE_MANIFEST_URL` | 检查更新（清单源，**支持最低版本强制更新**） | 完全不检查更新 | `apps/demo/lib/platform/update_gate.dart` |
| `UPDATE_GITHUB_REPO` | 检查更新（GitHub Release 源） | 同上（两个都不配就不检查） | `apps/demo/lib/platform/update_gate.dart` |

> 表里的 ntfy / FCM 是 **远程推送**，与本地提醒通知无关 —— 本地通知（每日提醒、单条待办提醒、通知动作按钮）不需要任何 `--dart-define` 就能用。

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
| 示例（页签 1） | 组件拼在一起是什么产品：一个真能点的业务页（统计卡、预算进度、筛选、列表、增删、提示条） | `apps/demo/lib/showcase/showcase_page.dart` |
| 对话（页签 2） | agent 事件流 + 打字机、危险工具审批闸门、会员额度闸门、写操作撤销、今日摘要一句话、聊天记录持久化、单条待办提醒 | `apps/demo/lib/todo/todo_chat_page.dart` |
| 目录（页签 4） | 组件与模板的索引页：点进去是组件目录 / 模板屏 | `apps/demo/lib/catalog/catalog_page.dart` |
| 组件目录（目录页进去） | kit 已迁移组件的全量清单 —— 切风格/深浅/语言后一眼看出谁没跟上主题 | `apps/demo/lib/gallery/gallery_page.dart` |
| 模板屏（目录页进去） | 页面结构范式：`KitListScreen`（搜索接管页头、筛选、三种视图、双空态）+ `KitFormScreen` | `apps/demo/lib/templates/templates_page.dart` |
| 通知（**暂时下线**，无底栏入口） | 站内消息数据层（`NotificationStore`，已落盘）、未读数驱动底栏角标、点开即已读、全部已读 / 清空、通知权限引导卡 | `apps/demo/lib/notifications/notification_page.dart` |
| 设置（浮在页签之上） | 通用设置（外观/动效/语言）+ app 自定义分区（`extraSections`） | `apps/demo/lib/app_router.dart` 的 `/settings` |
| 每日提醒 | 提醒计划纯 Dart（时间点/去重/撤销/序列化）+ 单条待办提醒 + app 层系统调度（权限 / 动作按钮 / 重启恢复） | `apps/demo/lib/reminder/reminder_page.dart`、`apps/demo/lib/platform/notification_service.dart`、`reminder_service.dart` |
| 首次启动引导 | 半屏 `FeatureIntroSheet` 闸门，主界面照常可见 | `apps/demo/lib/onboarding/onboarding_gate.dart`、`apps/demo/lib/onboarding/demo_onboarding.dart` |

导航外壳 `HomeShell` 使用底座 `KitAdaptiveShell`（窄屏底栏 / 宽屏可折叠侧栏，默认断点 840，宽屏底部带「设置」固定入口，支持 `Cmd/Ctrl+B` 折叠与 `Cmd/Ctrl+1..3` 切页签；窄屏 `narrowSidebarMode: push` 推挤模式，示例页左上角有「侧边栏」按钮——窄屏点击把当前页面连同底栏往右顶开、再点露出区域或左滑收回，宽屏点击折叠/展开常驻侧栏）承载三个页签（示例 / 对话 / 目录），分支由 `StatefulShellRoute.indexedStack` 驱动（`apps/demo/lib/app_router.dart`）：**一个分支一个独立 Navigator**，切页签不重建页面、栈和滚动位置都留着，深链直接落到对应页签，web 上 URL 跟着页签走。分支 2（`/blank`）是**预留的空位**，侧栏和底栏都不显示它 —— 加新模块时只改 `HomeShell` 的 `_visibleBranches` 与目的地列表，路由不用动。组件目录、模板屏和通知页不占分支，挂在根导航器上（`parentNavigatorKey: _rootNavigatorKey`），从目录页推上去、也可以被深链直接打开。设置页同理，浮在页签之上。通知 payload 统一走 `apps/demo/lib/deep_link_routes.dart` 的深链路由表（`AppDeepLink` 生成 / 解析）。

---

## 四个页签分别是什么

| 页签 | 标签 | 页面类 | 一句话 | 底座机制 |
|---|---|---|---|---|
| 1 | 示例 | `ShowcasePage` | 装成记账 app 的首页：统计卡 + 预算进度 + 筛选 + 流水 + 记一笔 | `kit_ui` 的卡片 / 统计卡 / 进度条 / 筛选 chip / 列表行 / 弹窗 / 提示条 |
| 2 | 对话 | `TodoChatPage` | 待办面板 + 对话区 + 输入框 | agent skill、工具审批、额度闸门、撤销、摘要 |
| 3 | —（预留，底栏不显示） | `BlankPage` | 空位，给以后的新模块 | — |
| 4 | 目录 | `CatalogPage` | 组件与模板的索引，点进去分别是组件目录 / 模板屏 | `AppCard` + 图标 + 路由推进 |

底栏只显示页签 1 / 2 / 4 —— 页签 3 是空位。组件目录（`GalleryPage`）和模板屏（`TemplatesPage`）不再是页签，是从目录页推上去的整屏；通知页（`NotificationPage`）暂时下线，**底栏和目录页都没有入口**，只能靠深链 `/notifications` 进。

### 页签 1 · 示例

组件目录讲「单个组件长什么样」，模板屏讲「页面结构长什么样」，这一页讲第三件事：**组件拼在一起是什么产品**。它装成一个记账 app 的首页（`ShowcasePage`），页面上每个元素都来自底座的 `kit_ui`，业务数据是页面自己的假数据 —— 下游 fork 照这个骨架换成自己的业务即可。

| 演示什么 | 怎么体现 | 底座机制 |
|---|---|---|
| 统计卡 | 三个数字一排：支出 / 收入 / 笔数 | `StatsCard` + `StatItemData` |
| 进度条 + 超支态 | 预算用了多少，超过了就换成 error 色并给一句提醒 | `LinearProgressBar` |
| 筛选真的筛 | 顶部分类 chip，点一下列表真的少几条 | `KitFilterChipRowIndexed` |
| 列表行 | 标题 + 备注 + 分类标签 + 金额 | `AppListItem` + `TagText` |
| 卡片容器 | 概览卡 / 预算卡 | `AppCard` + `CardTitle` |
| 真的能新增 | 右下角「记一笔」→ 输金额 → 进列表 + 成功提示条 | `InputDialog` + `showAppNotice` |
| 真的能看详情 | 点一条流水 → 提示条给出备注 | `showAppNotice` |
| 空态 | 筛选到没有数据的那一档，出筛选无结果文案（与搜索无结果分开） | `EmptyStates.noFilterResults` / `EmptyStates.noSearchResults` |

金额按「分」存（浮点数记账会掉精度，真实项目都这么存）。

### 页签 2 · 对话：待办 + AI 对话

三层结构：页头（标题「待办助手」+ 档位徽标「免费版 · 剩 N 次」+ 「升级/档位」按钮 + 设置图标）→ 待办面板（列表 + 单条提醒 / 完成 / 删除 + 今日摘要一行 + 「删最后一个」）→ 对话区（`ChatMessageList`）+ 输入条（`ComposerField`）。

演示的七件事：

| 演示什么 | 怎么体现 | 底座机制 |
|---|---|---|
| 流式打字机 | 说话时回复逐字出现 | `AgentEventText` 增量 → `ChatLog` → `kit_ui` 的 `ChatMessageList` |
| 危险工具要先批准 | agent 删待办时弹一张审批卡（显示工具名、参数、风险说明，可拒绝 / 允许一次 / 本任务免确认） | `SkillTool.requiresApproval` + `ToolApprover` + `ToolApprovalCard` |
| 人和 agent 共用一份数据 | agent 加的待办立刻出现在面板列表里 | 同一个 `TodoStore` + `EntityStore` |
| AI 有额度 | 免费档每天 3 次，超了弹额度付费墙 | `MembershipManager.consume('ai')` + `QuotaPaywall` |
| 写操作有退路 | 删除 / 完成都给出「撤销」提示条 | `ActionResult` + `UndoRegistry` + `showUndoableResult` |
| 聊天记录重启还在 | 聊过 / 操作过的消息落盘，杀掉 app 重开仍在 | `ChatLogPersistence` + `ChatLogCodec`（`kit-agent`）+ kit 的 `StorageBackend` |
| 待办提醒与通知同步 | 列表行可设 / 改 / 取消提醒时间、完成待办；通知动作也走同一个 store，对应系统通知自动取消或重排 | `TodoStore.changes` → `NotificationService`（重排前按 ID 区间清旧通知） |

面板上「添加待办」「完成」「删最后一个」和 agent 的 `add_todo` / `delete_todo` 工具，**调的是同一个函数**（详见主线 B）；通知动作的「完成」「稍后提醒」也调同一个 `TodoStore.complete` / `reschedule`。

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
- `main.dart` 启动时解析出后端，注入 `DemoApp` → 路由 → `TodoChatPage`；页面 `initState` 调 `attach()` 恢复历史，`dispose` 收尾。
- 其余数据也各自落盘：`AppStorage` 给每类数据配一份后端 —— 待办 / 通知用 `FileEntityStore`（按 `todos/`、`notifications/` 子目录存实体）；设置 / 引导 / 会员 / 额度 / AI 同意 / 聊天记录 / 提醒计划各用独立的单文件 `FileStorageBackend`（单文件整份覆盖，不能共用一份）。坏的 JSON / 类型不对的字段优雅降级，不拦启动。Web 上统一退化成内存实现（刷新后丢）。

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

### 通知页（暂时下线）

**当前没有入口** —— 底栏和目录页都不露出它，只能靠深链 `/notifications` 进（深链路由表里仍然保留这条路径）。代码和测试都在，等产品上决定要不要恢复入口。

消息中心 + 通知权限入口。数据在 `DemoStore.notifications`（底座的 `NotificationStore`，移动端 / 桌面用 `FileEntityStore` 落盘），底栏角标和这页列表读的是同一份未读数。

| 演示什么 | 说明 |
|---|---|
| 站内消息数据层 | 落 `EntityStore`；移动端 / 桌面是 `FileEntityStore`（重启保留），Web 退化成内存 |
| 未读数 → 角标 | `store.unread` 同时喂给底栏 `badgeCount` 和页面 |
| 点开即已读 / 全部已读 / 清空 | `NotificationStore.markRead` / `markAllRead` / `remove`，已读 / 未读状态重启后保留 |
| 通知权限引导 | 页顶 `NotificationPermissionCard`：未开启给「开启通知」，被拒给「重新授权」+「去系统设置」；已授权不占地方、也不重复请求 |
| 消息从哪来 | ① agent 每一轮回复自动落一条（「助手回复完成」）② 通知动作（每日提醒点「完成」）写一条确认反馈 ③ ntfy / FCM 远程推送（需 `--dart-define`） |

> **远程推送**（ntfy / FCM）仍需配置；**本地通知**（每日提醒 / 单条待办提醒、通知动作按钮）不需要配置，见下节。
> 平台能力归 app 层（见 `rules/KIT-NOTES.md` 〇.k）。

#### 本地通知与提醒（已接）

`NotificationService`（`apps/demo/lib/platform/notification_service.dart`）是本地通知的总编排：权限、调度、点击跳转、动作按钮、推送弹系统通知都从这一处走。

| 机制 | 现在的行为 | 代码 |
|---|---|---|
| 权限时机 | 冷启动、进通知页、回到前台**只查询状态**（不弹系统框）；真正请求只在用户主动打开每日提醒开关、添加提醒时间、点「开启通知」/「重新授权」时；已授权不再请求 | `notification_permission.dart`、`notification_permission_card.dart`、`reminder_page.dart` |
| 被拒引导 | 通知页与提醒页都显示权限卡：被拒时有「重新授权」+「去系统设置」；打不开系统设置时给文字引导 | `NotificationPermissionCard` |
| 调度与落盘 | 每日时间点存 `reminders.json`（`ReminderScheduleStore`，带版本，坏数据 / 版本不符回默认计划）；单条待办的 `remindAt` 存在待办实体字段里；启动时先恢复计划再重排，过期 / 已完成的待办不排 | `reminder_service.dart`、`reminder_schedule_store.dart`、`todo_store.dart` |
| 待办变更同步 | 新建 / 改期 / 完成 / 删除 / 撤销都会发 `TodoStore.changes`，`NotificationService` 自动重排并取消对应旧通知；重排只取消自己的 ID 区间（每日 `1000+分钟`、待办 `10000+稳定哈希`、稍后提醒 `3000`），不动别的通知 | `notification_service.dart`、`todo_store.dart` |
| 通知动作 | 「完成」→ 待办 `TodoStore.complete`（与列表按钮同一个函数，可撤销）；「稍后提醒」→ 待办改期到 10 分钟后并重排；每日提醒「完成」→ 记一条站内消息；每日提醒「稍后提醒」→ 排一条 10 分钟后的单次通知；冷启动点击 / 动作同样处理 | `notification_service.dart`、`local_notification_gateway.dart` |
| 深链跳转 | 每日提醒 payload `trace://showcase`（首页）；待办提醒 `trace://todo/<id>`（落到待办页）；推送系统通知 `trace://notifications`；点击经 `openDemoDeepLink` → 路由表解析，未知 / 损坏 / 穿越回首页；动作按钮不触发导航 | `deep_link_routes.dart`、`main.dart` |
| 时区 / DST | 按 IANA 时区用日历字段推进下一次触发（跨夏令时不偏一小时）；Android / iOS / macOS 原生 MethodChannel `demo/timezone` 提供时区标识；其它平台按偏移 / 缩写兜底匹配 | `reminder_service.dart` + `MainActivity.kt` / `AppDelegate.swift` / `MainFlutterWindow.swift` |
| Android 精确闹钟 | 有权限用 `exactAllowWhileIdle`；`canScheduleExactNotifications` 不可用时降级为 `inexactAllowWhileIdle` | `local_notification_gateway.dart`、`reminder_service.dart` |

**平台支持要说清楚**（代码已按能力降级，不假装全平台都有）：

| 平台 | 定时提醒（`zonedSchedule`） | 动作按钮（完成 / 稍后提醒） |
|---|---|---|
| Android | 支持；精确闹钟未授权时降级非精确 | 支持（`AndroidManifest` 声明权限与 receivers，动作唤起 app 主 isolate 处理） |
| iOS | 支持 | 支持（Darwin notification category + `foreground` 选项） |
| macOS | 支持 | 支持（同上） |
| Windows | 插件支持 `zonedSchedule` | **未配置**动作按钮（没传 windows details） |
| Linux | **不支持**：插件 `zonedSchedule` 抛 `UnimplementedError`，被调度队列兜住记日志，不排程 | **未配置**动作按钮 |
| Web | **不支持**：插件 `zonedSchedule` 抛 `UnsupportedError`，被兜住，提醒不会按时弹 | 浏览器支持不一，且排程不可用，实际不出现 |

两个诚实说明：

- **权限状态区分**：iOS / macOS / Android 的查询接口只能判断「开 / 关」，分不清「还没问过」和「已拒绝」——重启后先显示「未开启」，用户点一次请求仍被拒才切到「已被关闭」并给系统设置入口。
- **验证范围**：系统通知真的弹出、权限弹框、动作按钮点击、锁屏定时这些真机行为**没有在 CI / 当前环境实机验证**，只到代码 + 单元 / widget 测试层（Fake gateway 覆盖了调度、恢复、动作、跳转逻辑）。

### 目录页 · 组件目录

不是一个「示例页」，是**主题联动的检查表**：单元测试只能证明「点得动」，证明不了「三套预设风格下都好看」。所有组件摆在同一个滚动流里，切主题 / 切深浅 / 切语言之后一眼就能看出哪块写死了圆角、哪块用了硬编码颜色。

分组：按钮、卡片、标签与选择、输入、列表行、日历、骨架屏、空状态、反馈与进度、菜单与下拉、头像、统计卡、今日摘要、底部导航 + 分页指示器、弹窗、会员、对话、工具审批、语言。

两个值得注意的点：

- 标签颜色传的是**色名**（`'sage'`）不是 `Color` —— 组件自己按主题取色，这样换风格时标签跟着变。
- 「会员」「对话」「工具审批」三组是**静态样例**，用于一眼看清付费墙、审批卡、工具步骤折叠长什么样；真正跑起来的会员流程在「对话」页的页头。

### 目录页 · 模板屏

看的是**页面结构**，不是单个组件：搜索怎么接管页头、筛选怎么切、空态有几种、网格/日历怎么换。所有业务列表页照这个结构抄。

| 演示什么 | 怎么体现 |
|---|---|
| 搜索接管页头 | 点放大镜 → 页头变成搜索框，输入即过滤 |
| 筛选与搜索共存 | 顶部 `全部/家人/同事/朋友/宠物`，选「宠物」是**有筛选但没结果**那一支空态 |
| 三种视图 | 页头一个按钮循环切 列表 → 网格 → 日历；也可以从右上角菜单选 |
| 双空态 | `EmptyStates.contacts()`（没数据） vs `EmptyStates.noSearchResults(query)`（搜索无结果）/ `EmptyStates.noFilterResults()`（筛选无结果） |
| 表单页范式 | 点条目进 `KitFormScreen`：分节、必填校验、保存后回填列表；新增/编辑共用一套 |

---

## 三条主线

这三条是 demo 的骨架 —— 走通这三条，就知道底座给的「产品外壳契约」怎么用。

### 主线 A · 低摩擦捕获：说一句话变待办

**怎么操作**
1. 切到「对话」页签，在底部输入框说一句「记一下：周五交周报」，发送。
2. agent 收到后调 `add_todo` 工具 → 待办面板列表多一条 → 面板头部那行今日摘要跟着变。
3. 这一轮结束后，助手回复落成一条**站内通知**（「对话」页签角标 +1；通知页本身暂时没有底栏入口）。

**演示了底座的哪块机制**

| 机制 | 底座给出什么 | demo 怎么用 |
|---|---|---|
| agent skill | `SkillDefinition`（人设 + 工具列表） | `todo_skill.dart` 的 `todoSkill(store)` |
| 工具 | `SkillTool` + JSON Schema | `AddTodoTool` / `ListTodosTool` / `DeleteTodoTool` |
| 事件流 | `AgentSession.send()` 返回 `Stream<AgentEvent>` | `ChatLog.onEvent` 把事件变成消息，UI 只认消息不认事件 |
| 额度闸门 | `MembershipManager.consume('ai')` | **发消息之前**先扣额度；超了直接拦（不改计数），弹额度付费墙 |
| 危险工具审批 | `SkillTool.requiresApproval` + `ToolApprover` | `delete_todo` 标了 `requiresApproval = true`，执行前弹审批卡 |
| 数据落盘 | `EntityStore`（`StoredEntity` + `Fields`） | `TodoStore` 由 `AppStorage` 注入 `FileEntityStore`（移动端 / 桌面；Web 内存），重启保留；`remindAt` 存在实体字段里 |
| 结果文案 | `ActionResult.text` | 人看到的提示和模型看到的 `ToolOutput.text` 是**同一句** |

**代码在哪**
`apps/demo/lib/todo/todo_chat_page.dart` 的 `_send()`；`apps/demo/lib/todo/todo_skill.dart`；`apps/demo/lib/todo/todo_store.dart`。

**一处要分清**：demo 的「添加待办」输入框走的是底座的**捕获管线**（`CaptureResolver` / `CaptureIntent` + `LocalTodoCaptureParser` 本地规则，不调模型），解析结果预览确认后才创建；底部对话输入框仍走 agent 工具。两边最终都调同一个 `TodoStore.add`。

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
1. 「对话」页签 → 面板头部那行小字，就是今日摘要（正在做什么 / 接下来是什么 / 还剩几件）。
2. 「目录」页 → 「组件目录」→「今日摘要」分组 → `TodayBriefCard` 卡片顶部是同一句话。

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
| 完成状态持久化 | `MemoryOnboardingStore` / `StorageBackedOnboardingStore` | demo 用 `StorageBackedOnboardingStore` + `AppStorage.onboarding`（移动端 / 桌面 `FileStorageBackend`，重启不重弹；Web 退化为内存） |

**代码在哪**
`apps/demo/lib/onboarding/onboarding_gate.dart`（app 层闸门 —— **它不替换 child**，sheet 的语义就是「主界面已经在那儿，顺带介绍几个点」）；`apps/demo/lib/onboarding/demo_onboarding.dart`（内容）。

设置页里还有一条「**重新查看引导**」：直接在当前页弹同一张 sheet，绕开状态判断、也不改完成标记（语义是「用户主动要看」，跟启动闸门分开）。

> 底座还有全屏分页版引导（`OnboardingFlow` / `OnboardingPage`），demo 用的不是它 —— 半屏 sheet 不打断用户，是 demo 的选择。

---

## 设置页里有什么

设置页由底座的 `SettingsScreen` 渲染通用部分，demo 通过 `extraSections` 追加自己的分区。

| 分区 | 项 | 说明 | 代码位置 |
|---|---|---|---|
| 外观 | 主题风格 | 3 套：`swiss` / `eInk` / `ios26` | kit 的 `SettingsScreen` |
| 外观 | 深浅模式 | 跟随系统 / 强制浅色 / 强制深色 | 同上 |
| 外观 | 减少动效 | 关掉后所有转场时长归零（`motionDuration`） | 同上 |
| 语言 | 界面语言 | 跟随系统 / 简体中文 / 繁体中文 / 英文 / 日文，**实时切换**（不用重启） | 同上 |
| 帮助（demo 追加） | 重新查看引导 | 在当前页弹同一张引导 sheet | `apps/demo/lib/app_router.dart` |
| 帮助（demo 追加） | 每日提醒 | 进 `/settings/reminders` → `ReminderPage` | `apps/demo/lib/reminder/reminder_page.dart` |

**每日提醒页**做什么：通知权限状态卡 + 总开关 + 每天若干个时间点（`ReminderSchedule` 纯 Dart 管时间点、去重、撤销、通知 ID 与序列化）+ 「添加提醒时间」（`showTimePicker`）+ 删掉一个时间点后给一条**可撤销**的提示条。系统定时是 app 层（`ReminderService` + `NotificationService`：重排前先按 ID 区间取消旧的、重启后从 `reminders.json` 恢复并重排、Android 精确闹钟不可用时降级；单条待办提醒在待办列表行里设置。Web / Linux 插件不支持 `zonedSchedule`，异常被兜住、不排程）。

**三件不在设置页、但你一定会找的东西**：

| 你想找的 | 它在哪 | 为什么不在设置页 |
|---|---|---|
| 会员 / 订阅 | 「对话」页页头的「升级」（免费档）或「档位」（已付费）按钮 → 先 `queryPaywallState` 查付费墙四态，再开 `UpgradeSheet` 或给提示 | 升级入口贴着「花钱」的地方（页头显示着「剩 N 次」），比塞进设置更深 |
| 付费墙 | 额度用尽时自动弹 `QuotaPaywall`；组件目录也有静态样例 | 付费墙只回答「为什么被挡住」，档位对比属于升级面板 —— 两段分开是刻意的 |
| 检查更新 | 启动时自动检查（`UpdateGate`），不是设置页里的按钮 | 更新检查不该打扰正在用 app 的人；没配 `--dart-define` 就完全不检查 |

会员这块 demo 演示的是完整链路：`MembershipManager`（真 `MembershipManager` + `MembershipStore` + `UsageTracker`）+ 档位表 `demoPlanCatalog` + 商品目录 `demoProductCatalog`（高级 / 专业各月付、年付，外加专业终身；当前演示平台 `demoStorePlatform = googlePlay`）+ 假商店 `DemoBilling`（商品 id 与目录里的 Play 商店 id 对齐、价格文案来自商店、买完要验签、恢复购买是独立入口）。档位表写在代码里而不是服务器下发 —— 下发的话额度上限能被随便改。

打开升级面板前先走 `queryPaywallState(catalog: demoProductCatalog, platform: demoStorePlatform, provider: billing)`，按返回的四态决定：

- `available`：目录里本平台商品全查到，正常开 `UpgradeSheet`；
- `partial`：只展示查得到的档位，并在面板说明里提示「部分方案当前地区不可售」；
- `noneAvailable`：提示「当前地区暂不可购买」，不弹空面板；
- `storeUnavailable`（查询抛异常 / 无网络）：提示「商店暂时不可用，请稍后重试」，和「地区不卖」区分开，也不弹空面板。

`UpgradeSheet` 是档位级 UI，同档位的月付 / 年付 / 终身只展示一行（取舍：月付 > 年付 > 终身，标题和价格仍用商店给的本地化文案）。购买 / 恢复购买仍走真实 `MembershipManager` 闭环，但 `DemoBilling` 在返回 `PurchaseSuccess` 前把商店商品 id 映射回 `planId` —— 因为 `MembershipManager` 目前直接把 `PurchaseResult.productId` 当 planId 激活，这是假商店的简化，接真实商店时应由权益解析层（`resolveEntitlement` / `ProductCatalog`）映射。**真实商店插件（Play Billing / StoreKit）仍未接入，真机支付也未验证。**

---

## demo 刻意没做的

**demo ≠ 底座的全部。** 下面这些底座支持（或规划了），但 demo 里看不到 —— 别把 demo 当成能力上限。

| 能力 | 底座里有 | demo 里为什么看不到 | 接上要做什么 |
|---|---|---|---|
| 网关模式（agent 跑在后端） | `AgentMode.gateway` + `GatewayAgentRuntime` | demo 只用 `AgentMode.local`（本机 loop，工具跑在用户设备上） | 改 `createAgentRuntime` 的 mode，传 `baseUrl` / `gatewayToken`；UI 一行不改 |
| Web 端持久化 | `StorageBackend` / `EntityStore` 接口 | Web 没有文件系统，`app_storage_factory_web.dart` 全退化成内存 → 刷新后待办 / 通知 / 引导 / 会员 / 提醒计划都会丢 | 自己实现 `window.localStorage` 版后端，接进 `app_storage_factory_web.dart` |
| 远程推送（ntfy / FCM） | kit 的 `NtfyClient` + 数据层；app 层的 `PushService` | 没配 `--dart-define` 时**远程推送**整条路是哑的（代码在，但不跑）；本地提醒通知不依赖它，已做 | 配 `--dart-define`；FCM 还要真实 Firebase 项目 |
| 检查更新 | `UpdateChecker` / `HttpUpdateSource` / `GitHubReleaseSource` / `UpdateDialog` | 不配 `UPDATE_MANIFEST_URL` / `UPDATE_GITHUB_REPO` 就完全不检查 | 配 `--dart-define`（清单源才支持强制更新） |
| 真实支付 | `BillingProvider` 接口 + `kit-membership` 的商品目录 / 权益解析 / 升降档策略 / 付费墙四态 + `GooglePlayBillingProvider` / `AppStoreBillingProvider` | 默认 `DemoBilling` 是假商店（本地价格写死、恒 `verified = true`）；`--dart-define=USE_REAL_BILLING=true` 才按平台切真通道（Android → Play，iOS / macOS → App Store）。**真机 Play / App Store 沙盒购买未验证**；回执默认信任商店本地回调，未接服务端验签与到期时间核对 | 配后台商品真机走购买 / 升降档 / 恢复；接服务端回执验签、到期时间与交易环境区分 |
| 语音 / 剪贴板 / 截图捕获 | `CaptureSource.speech` / `clipboard` / `image` | 麦克风按钮只弹一句「语音输入暂未接入」 | 转写/读剪贴板是平台能力，归 app 层 |
| 通知动作的真机验证 | 已接 Android / iOS / macOS 动作按钮（代码 + Fake gateway 测试） | 真机弹通知 / 权限弹框 / 动作点击没有实机验证；Web / Linux 无定时，Linux / Windows 未配动作按钮 | 有真机时按上文「平台支持」表逐端走查 |
| 通知文案本地化 | 通知标题 / 正文 / 动作按钮目前是中文硬编码 | 跟 demo 页面一样只做了中文；底座 `KitStrings` 在 UI 层，通知调度层没有 context | 把文案从 app 层配置注入调度层，再按当前语言取 |
| 桌面小组件 / 锁屏实时活动 / 快捷指令 | `todayBriefText` 设计的下游投影 | 底座没实现，demo 也没有 | 各端自己做投影，**文案仍调同一句** |
| 全屏分页引导 | `OnboardingFlow` / `OnboardingPage` | demo 选的是半屏 `FeatureIntroSheet` | 想换就换，两者都在 kit_ui |
| 写操作撤销的多种 UI 形态 | `UndoRegistry` + `showUndoableResult` / `showUndoableActionToast` | demo 只用了「一条提示条 + 撤销」这一种形态 | 组件直接用。<br>（注意别和 kit 的 `UndoHistory` 搞混 —— 那是**文本编辑器**的撤销/重做，存的是「文本 + 光标」快照，跟写操作撤销是两回事） |

**demo 之外还有一份客户端**：`apps/demo/miniprogram/` 是一套完整的**微信小程序端**（`logic/store.js` 业务逻辑、`logic/actions.js` 动作表、`logic/storage.js` 存储适配、4 语言的 `i18n/`、`test/contract.test.js`）。它跑的是**同一份** `apps/demo/contract/actions.json`，所以两端行为和文案不会分叉；它**不含 agent 底座**（小程序没有 DOM/Skiko，见 `rules/MULTI-CLIENT.md`）。

---

## 相关文件速查

| 文件 | 内容 |
|---|---|
| `apps/demo/lib/main.dart` | 根：设置状态 + 路由 + `PushService` + `NotificationService`（启动恢复提醒计划），交给 `Ios26AppShell` 定主题/语言 |
| `apps/demo/lib/app_router.dart` | 页签的分支 + 组件目录 / 模板屏 / 通知 / 设置 / 提醒页的路由 |
| `apps/demo/lib/home_shell.dart` | 底栏 + 返回键三段语义 |
| `apps/demo/lib/demo_store.dart` | 全局状态（设置 + 站内消息 + 待办 + 会员 + AI 同意 + 未读数） |
| `apps/demo/lib/todo/todo_store.dart` | 业务数据与业务动作（`add` / `complete` / `reschedule` / `remove` / `summary` + `changes` 变化流） |
| `apps/demo/lib/todo/todo_skill.dart` | agent 的 skill 定义与三个工具 |
| `apps/demo/lib/todo/todo_actions.dart` | 契约动作表（Flutter 端实现） |
| `apps/demo/lib/showcase/showcase_page.dart` | 页签 1：示例页（记账 app 首页） |
| `apps/demo/lib/catalog/catalog_page.dart` | 页签 4：组件与模板的索引页 |
| `apps/demo/lib/todo/todo_chat_page.dart` | 页签 2：待办 + 对话 + 单条提醒 / 完成 |
| `apps/demo/lib/notifications/notification_page.dart` · `notification_permission_card.dart` | 消息中心 + 通知权限引导卡（暂时下线，无底栏入口） |
| `apps/demo/lib/deep_link_routes.dart` | 深链路由表白名单 + `AppDeepLink` payload 生成 / 解析 + 通知点击入口 |
| `apps/demo/lib/gallery/gallery_page.dart` | 组件目录（从目录页进去） |
| `apps/demo/lib/templates/templates_page.dart` | 模板屏（从目录页进去） |
| `apps/demo/lib/onboarding/onboarding_gate.dart` · `onboarding/demo_onboarding.dart` | 首次启动引导闸门与内容（四语言） |
| `apps/demo/lib/reminder/reminder_page.dart` | 每日提醒设置页（权限卡 + 时间点增删撤销） |
| `apps/demo/lib/platform/notification_service.dart` | 本地通知总编排：权限 / 调度 / 点击跳转 / 动作按钮 / 推送弹系统通知 |
| `apps/demo/lib/platform/reminder_service.dart` · `reminder_schedule_store.dart` | 系统定时调度 + 提醒计划落盘（`reminders.json`） |
| `apps/demo/lib/platform/local_notification_gateway.dart` · `notification_permission.dart` | 平台通知接口（`flutter_local_notifications` 实现 / 测试假实现）+ 权限状态控制器 |
| `apps/demo/lib/platform/app_storage*.dart`（`app_storage_factory*.dart`） | 每类数据的落盘后端：移动端 / 桌面文件实现，Web 内存 |
| `apps/demo/lib/platform/update_gate.dart` | 启动时检查更新 |
| `apps/demo/lib/platform/chat_log_storage_factory.dart`（+ `_io` / `_web`） | 聊天记录落盘后端：移动端 / 桌面 `FileStorageBackend`，Web 内存 |
| `kit-agent/lib/src/chat_log_persistence.dart` | 聊天消息序列化（`ChatLogCodec`）+ 落盘恢复（`ChatLogPersistence`） |
| `apps/demo/lib/platform/push_service.dart` | ntfy / FCM 远程推送 → 站内消息 + 经 `NotificationService` 弹系统通知（需配置） |
| `apps/demo/lib/demo_billing.dart` | 假商店（商品与 `demoProductCatalog` 的 Play 条目对齐） |
| `apps/demo/lib/demo_membership.dart` | demo 档位表 + 商品目录（逻辑商品 / Play 与 App Store 商店 id）+ 假商店平台 |
| `kit-membership/lib/src/paywall_state.dart` | 付费墙四态 `buildPaywallState` / `queryPaywallState`（纯 Dart，UI 直接照状态渲染） |
| `apps/demo/lib/theme/ios26_theme.dart` · `ios26_app_shell.dart` | demo 的 iOS26 外壳（使用底座 `ThemeStyle.ios26` 预设 + `LiquidGlassBackdrop`） |
| `apps/demo/contract/actions.json` | 跨端契约（两端共享的黄金样例） |
| `apps/demo/test/` | 钉住行为的单测（见下） |
| `apps/demo/main_tour.dart` | 临时巡检入口：把主要页面逐个截图落盘（跑完即可删） |

### 被单测钉住的行为

| 测试文件 | 钉住了什么 |
|---|---|
| `test/todo_contract_test.dart` | 契约样例的返回文案必须包含 `expect` 片段 |
| `test/todo_chat_page_test.dart` | 首屏渲染、主题切换不崩、添加 / 删除待办 |
| `test/templates_page_test.dart` | 搜索接管页头、筛选、视图切换、空态分支、表单回填 |
| `test/notification_page_test.dart` | 空态、点开即已读、全部已读、清空、权限引导卡 |
| `test/notification_permission_ui_test.dart` | 权限请求时机、被拒引导、已授权不重复请求、回到前台刷新 |
| `test/notification_service_test.dart` · `notification_actions_test.dart` | 权限状态、调度落盘与重启恢复（过期 / 完成不误发）、待办变更自动同步、深链 payload、完成 / 稍后动作（含冷启动与边界） |
| `test/deeplink_routing_test.dart` | 深链路由表白名单、待办 id 深链、通知点击跳转（含冷启动）、未知 payload 降级首页 |
| `test/data_persistence_test.dart` | 待办 / 通知已读未读 / 引导 / 会员 / 提醒计划内存与文件往返、杀掉 app 重开恢复 |
| `test/onboarding_gate_test.dart` · `onboarding_content_test.dart` | 看过就不弹、版本变化才重弹；欢迎页四语言且不含未实现功能词 |
| `test/ai_consent_test.dart` | AI 同意门：同意 / 拒绝 / 已同意落盘 / 坏文件 |
| `test/reminder_page_test.dart` | 删掉提醒时间点能撤销 |
| `test/membership_flow_test.dart` | 升级 → 查付费墙四态 → 买 → 档位和额度真的变；`partial` / `noneAvailable` / `storeUnavailable` 提示分支、假商店与目录对齐 |
| `test/update_gate_test.dart` | 检查更新的交互（不联网） |
| `test/chat_history_persistence_test.dart` | 杀掉 app 重开后聊天记录恢复、`FileStorageBackend` 文件恢复链路 |
| `test/ios26_theme_test.dart` | 明暗两套 token 独立 |
| `test/support.dart` | 起一个完整 demo app 的公共脚手架（可注入假通知网关 / 时区 / 存储） |

---

**下一步**：看懂了 demo 想知道「底座为什么这么切」，读 [`PRODUCT-SHELL.md`](PRODUCT-SHELL.md)（底座给机制、不给业务的三条准入判据）和 [`../rules/KIT-NOTES.md`](../rules/KIT-NOTES.md)（边界与取舍）。要动手 fork，`cp -r apps/demo apps/myapp` 然后照 [`../CONTRIBUTING.md`](../CONTRIBUTING.md) 改。
