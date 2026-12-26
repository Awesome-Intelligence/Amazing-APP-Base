# demo 状态摘要（给 agent 的速查版）

> 从 `docs/DEMO.md` 摘出，改 demo 现状时两处同步。细节与走查看 DEMO.md 对应节，不要整份读。

## demo 刻意没做的

**demo ≠ 底座的全部。** 下面这些底座支持（或规划了），但 demo 里看不到 —— 别把 demo 当成能力上限。

| 能力 | 底座里有 | demo 里为什么看不到 | 接上要做什么 |
|---|---|---|---|
| 网关模式（agent 跑在后端） | `AgentMode.gateway` + `GatewayAgentRuntime` | demo 只用 `AgentMode.local`（本机 loop，工具跑在用户设备上） | 改 `createAgentRuntime` 的 mode，传 `baseUrl` / `gatewayToken`；UI 一行不改 |
| Web 端持久化 | `StorageBackend` / `EntityStore` 接口 | Web 没有文件系统，`app_storage_factory_web.dart` 全退化成内存 → 刷新后待办 / 通知 / 引导 / 会员 / 提醒计划都会丢 | 自己实现 `window.localStorage` 版后端，接进 `app_storage_factory_web.dart` |
| 远程推送（ntfy / FCM） | kit 的 `NtfyClient` + 数据层；app 层的 `PushService` | 没配 `--dart-define` 时**远程推送**整条路是哑的（代码在，但不跑）；本地提醒通知不依赖它，已做 | 配 `--dart-define`；FCM 还要真实 Firebase 项目 |
| 检查更新 | `UpdateChecker` / `HttpUpdateSource` / `GitHubReleaseSource` / `UpdateBanner` / `UpdateRequiredPage` | 不配 `UPDATE_MANIFEST_URL` / `UPDATE_GITHUB_REPO` 就完全不检查；`UPDATE_MIN_SUPPORTED_VERSION` 默认关 | 配 `--dart-define`（清单源才支持强制更新；客户端最低版本门槛按需注入） |
| 真实支付 | `BillingProvider` 接口 + `kit-membership` 的商品目录 / 权益解析 / 升降档策略 / 付费墙四态 + `kit/lib/kit_billing.dart` 的 `GooglePlayBillingProvider` / `AppStoreBillingProvider`（官方 `in_app_purchase`） | 默认仍是 `DemoBilling` 假商店（本地价格写死、恒 `verified = true`）；`--dart-define=USE_REAL_BILLING=true` 才按平台切真通道（Android → Play，iOS / macOS → App Store）。**真机 Play / App Store 沙盒购买均未验证**（demo 没有后台商品）；回执默认信任商店本地回调（可注入 `verifyReceipt`，但未接服务端验签）；Play 插件不返回到期时间 / 宽限期，StoreKit 1 也不暴露到期时间，`grace` / `onHold` / 到期需服务端核对（StoreKit 2 有 `expirationDate`） | 配 Play / App Store Connect 商品与真机走一遍购买 / 升级 / 降级 / 恢复；接服务端回执验签与到期时间；沙盒 / 生产环境字段由服务端按交易 JWS 的 `environment` 区分 |
| 语音 / 剪贴板 / 截图捕获 | `CaptureSource.speech` / `clipboard` / `image` | 麦克风按钮只弹一句「语音输入暂未接入」 | 转写/读剪贴板是平台能力，归 app 层 |
| 通知动作的真机验证 | 已接 Android / iOS / macOS 动作按钮（代码 + Fake gateway 测试） | 真机弹通知 / 权限弹框 / 动作点击没有实机验证；Web / Linux 无定时，Linux / Windows 未配动作按钮 | 有真机时按上文「平台支持」表逐端走查 |
| 通知文案本地化 | 通知标题 / 正文 / 动作按钮目前是中文硬编码 | 跟 demo 页面一样只做了中文；底座 `KitStrings` 在 UI 层，通知调度层没有 context；规划器输出的相对时间（今天 / 还有 N 天）也是中文 | 把文案从 app 层配置注入调度层，再按当前语言取 |
| AI 地区 / 远程 / 设备 / 模型信号 | `AiAvailability` + 优先级状态机（kit-agent） | demo 只接了用户开关、配置、同意三路真实信号；地区允许、远程关停、设备支持、模型就绪固定为可用（没有对应产品能力） | 真实地区配置、远程开关、设备能力检测、端侧模型下载就绪后，接到 `DemoAiAvailability.update` |
| 软事件通知（失联 / 漏打卡） | `NotificationPlanner` 支持硬 / 软分级、每日上限、冷却期 | demo 只有待办业务，只接了到期 / 逾期硬事件；软事件规则有单测，没有 demo 入口 | 有对应业务时把事件以 `NotificationEventKind.soft` 喂给规划器即可 |
| 桌面小组件 / 锁屏实时活动 / 快捷指令 | `todayBriefText` 设计的下游投影 | 底座没实现，demo 也没有 | 各端自己做投影，**文案仍调同一句** |
| 全屏分页引导 | `OnboardingFlow` / `OnboardingPage` | demo 选的是半屏 `FeatureIntroSheet` | 想换就换，两者都在 kit_ui |
| 写操作撤销的多种 UI 形态 | `UndoRegistry` + `showUndoableResult` / `showUndoableActionToast` | demo 只用了「一条提示条 + 撤销」这一种形态 | 组件直接用。<br>（注意别和 kit 的 `UndoHistory` 搞混 —— 那是**文本编辑器**的撤销/重做，存的是「文本 + 光标」快照，跟写操作撤销是两回事） |

> 真实上架前逐条核对：[`STORE-LAUNCH-CHECKLIST.md`](STORE-LAUNCH-CHECKLIST.md)。

**demo 之外还有一份客户端**：`apps/demo/miniprogram/` 是一套完整的**微信小程序端**（`logic/store.js` 业务逻辑、`logic/actions.js` 动作表、`logic/storage.js` 存储适配、4 语言的 `i18n/`、`test/contract.test.js`）。它跑的是**同一份** `apps/demo/contract/actions.json`，所以两端行为和文案不会分叉；它**不含 agent 底座**（小程序没有 DOM/Skiko，见 `rules/MULTI-CLIENT.md`）。

## 增长小件 / 容错 / Dev tools（批次 D，2026-12-25）

- **评分引导（2026-12-26 升级为合规版）**：`RatingPromptPolicy` / `RatingPromptTracker`（kit 纯逻辑：使用跨度、跨天活跃天数、关键动作次数、冷却、每版本最多一次、365 天滚动预算 ≤3，串行队列防并发丢计数，`evaluate` 给出阻塞原因）。自动路径（`RatingPromptCoordinator`）在「完成待办」达标后**不弹自定义预询问框**，停顿 2 秒且页面仍在前台可视时原子占位并直接调系统评分框（`in_app_review`）；手动路径在设置页「帮助」常驻「去商店评价」入口，直达商店写评价页（iOS 需 `--dart-define=APP_STORE_ID=<纯数字>`），不走有配额的 `requestReview`。DevTools 可查看当前判定与阻塞原因。
- **更新提示**：非强制 → 顶部可关闭提示条（关闭后冷却 1 天，`UpdateBannerPolicy`）；强制 → 全屏页；`UPDATE_MIN_SUPPORTED_VERSION` 注入最低版本门槛，默认关。
- **分享**（`share_plus`）入口在设置页；**断网提示条**（`connectivity_plus`）只提示，不阻塞本地功能。
- **启动错误屏**：初始化失败展示大白话原因（分类文案走 `KitStrings`）+ Try again 重试；**Dev tools** 仅 debug 可见（环境/版本、功能开关一览、假商店状态切换、清空数据、日志尾巴）。

---
