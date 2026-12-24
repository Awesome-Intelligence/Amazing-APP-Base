# ADR-0012：平台能力归 app 层，不做 expect/actual 式平台接口层

- **状态**：已接受
- **日期**：2026-11-16
- **影响范围**：`kit/`（底座）、`apps/*`（各端 app）、`kit/lib/src/notification/`、`kit/lib/src/deeplink/`

## 背景

底座是给所有下游 app 共用的，任何进了底座的东西都要为每个平台维护一份。
平台能力（跳转应用商店、创建桌面快捷方式、发系统通知、读传感器、语音采集、OCR、
Widget / 锁屏实时活动、定位）恰好就是这一类：每个平台的 API 都不一样，
一旦底座开始写平台代码，就得为每个平台各写一份实现，并且每加一个平台就要再写一遍。

更实际的问题是 fork：下游想换一种实现（例如换一种快捷方式方案、或换推送通道），
如果实现写在底座，就只能改底座——而底座是「只新增、不改底座」的地界。

同期还有两个诱惑：
一是把旧实现那套 `expect/actual` 平台接口层搬到 Flutter 里，做成「底座统一抽象、app 提供实现」；
二是把业务架构（Repository / DI 容器 / 路由框架）整套搬进底座，觉得「迟早要用」。

## 决策

**底座不写任何平台接口层**（不做 expect/actual 式抽象），平台能力一律归 app 层。
这条是用户直接拍板的。

分界线是**有没有碰系统 API**：

| 类型 | 归谁 | 例子 |
|---|---|---|
| 碰系统 API | app 层 | `flutter_local_notifications` 弹系统通知、`firebase_messaging` 收后台推送、语音采集、OCR、Widget、锁屏实时活动、定位、跳转商店、桌面快捷方式 |
| 不碰系统 API 的纯数据 / 纯 HTTP | 底座 | `AppNotification` / `NotificationStore` / `AppNotificationList`（站内消息）、`ReminderSchedule`（每日提醒计划）、`NtfyClient`（纯 HTTP）、`AppDeepLink`（深链生成 / 解析） |

站内消息是唯一被点名保留的例外：它只是 app 内部的数据模型和列表。
真发系统通知照样归 app 层 —— `ReminderSchedule` 只描述「每天几点提醒什么」，
**平台调度归 app 层**（demo 里是 `apps/demo/lib/platform/reminder_service.dart`）。

同理，**不搬业务架构**：Repository / DI 容器 / 路由框架在这个规模用不上，
搬进来等于给底座塞一层没人维护的抽象。以及**不搬那 9 个可选展示组件**
（MarkdownEditor / FilterBottomSheet / AIComponents / NotificationsButton / CollapsingHeader /
CheckinHeatmapCard / HorizontalDateBar / TagPickerBottomSheet / AvatarHero）——真用到再补，
每个为什么没迁、搬回来要做什么，记在 `FLUTTER_MIGRATION.md`。

## 后果

**得到什么**

- 底座保持平台无关：加一个新平台不需要在底座写任何条件编译。
- 下游换实现不需要碰底座，`git pull upstream main` 不会因为平台适配而冲突。
- 底座体积和依赖树保持干净：`kit` 里没有平台插件，纯 Dart 层（`kit.dart`）依旧 Web 可编。

**代价 / 限制**

- 每个 app 要自己写一遍平台接线（推送注册、通知调度、快捷方式），重复代码落在 `apps/*` 里，
  下游之间不共享。
- 底座**没有**现成的平台能力可复用，app 想做「发系统通知」得先自己接一遍 SDK。
- 底座给不了跨 app 一致的平台行为 —— 各端推送文案、通知样式会不一样。

**什么时候该推翻这个决定**

只有当「同一个平台能力」在**所有**下游 app 里的实现都一模一样、且都不可省时，
才值得把它抽到底座。判据还是那条：碰不碰系统 API。碰的一律留在 app 层；
不碰的（像站内消息这样纯数据模型）留在底座。

## 备选方案与为什么不选

| 方案 | 为什么不选 |
|---|---|
| 做 expect/actual 式平台接口层，底座定抽象、app 填实现 | 抽象会随第一个 app 的实现定型；app 想换实现还是得改底座（抽象本身是底座），等于把改动换个地方。KMP 时代那套已经证明了成本大于收益 |
| 底座直接封装 `flutter_local_notifications` / `firebase_messaging` | 底座于是有了平台依赖：Web 编不过，纯 Dart 入口被污染，每个平台的差异都要在底座里分叉 |
| 把业务架构（Repository / DI / 路由框架）搬进底座 | 这个规模用不上；搬进来后每个 app 都要绕着底座那套抽象写，抽象很快就和第一个 app 的形状绑死 |
| 把 9 个可选展示组件一起搬进底座 | 「可选」就意味着大部分 app 不用；搬进来底座就长期背着没人维护的代码，每个都要单独测 |
