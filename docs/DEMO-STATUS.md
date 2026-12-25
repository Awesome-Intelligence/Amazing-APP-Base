# demo 状态摘要（给 agent 的速查版）

> 从 `docs/DEMO.md` 摘出，改 demo 现状时两处同步。细节与走查看 DEMO.md 对应节，不要整份读。

## demo 刻意没做的

**demo ≠ 底座的全部。** 下面这些底座支持（或规划了），但 demo 里看不到 —— 别把 demo 当成能力上限。

| 能力 | 底座里有 | demo 里为什么看不到 | 接上要做什么 |
|---|---|---|---|
| 网关模式（agent 跑在后端） | `AgentMode.gateway` + `GatewayAgentRuntime` | demo 只用 `AgentMode.local`（本机 loop，工具跑在用户设备上） | 改 `createAgentRuntime` 的 mode，传 `baseUrl` / `gatewayToken`；UI 一行不改 |
| Web 端持久化 | `StorageBackend` / `EntityStore` 接口 | Web 没有文件系统，`app_storage_factory_web.dart` 全退化成内存 → 刷新后待办 / 通知 / 引导 / 会员 / 提醒计划都会丢 | 自己实现 `window.localStorage` 版后端，接进 `app_storage_factory_web.dart` |
| 远程推送（ntfy / FCM） | kit 的 `NtfyClient` + 数据层；app 层的 `PushService` | 没配 `--dart-define` 时**远程推送**整条路是哑的（代码在，但不跑）；本地提醒通知不依赖它，已做 | 配 `--dart-define`；FCM 还要真实 Firebase 项目 |
| 检查更新 | `UpdateChecker` / `HttpUpdateSource` / `GitHubReleaseSource` / `UpdateDialog` | 不配 `UPDATE_MANIFEST_URL` / `UPDATE_GITHUB_REPO` 就完全不检查 | 配 `--dart-define`（清单源才支持强制更新） |
| 真实支付 | `BillingProvider` 接口 + `kit-membership` 的商品目录 / 权益解析 / 升降档策略 / 付费墙四态 + `kit/lib/kit_billing.dart` 的 `GooglePlayBillingProvider` / `AppStoreBillingProvider`（官方 `in_app_purchase`） | 默认仍是 `DemoBilling` 假商店（本地价格写死、恒 `verified = true`）；`--dart-define=USE_REAL_BILLING=true` 才按平台切真通道（Android → Play，iOS / macOS → App Store）。**真机 Play / App Store 沙盒购买均未验证**（demo 没有后台商品）；回执默认信任商店本地回调（可注入 `verifyReceipt`，但未接服务端验签）；Play 插件不返回到期时间 / 宽限期，StoreKit 1 也不暴露到期时间，`grace` / `onHold` / 到期需服务端核对（StoreKit 2 有 `expirationDate`） | 配 Play / App Store Connect 商品与真机走一遍购买 / 升级 / 降级 / 恢复；接服务端回执验签与到期时间；沙盒 / 生产环境字段由服务端按交易 JWS 的 `environment` 区分 |
| 捕获管线 | `RawCapture` / `CaptureIntent` / `CaptureParser` / `CaptureResolver`（本地优先、模型兜底） | **完全没接** —— demo 的「一句话变待办」走的是 agent 工具，不是捕获管线 | 写一个 `CaptureParser` 实现，喂 `CaptureResolver.resolve()` |
| 语音 / 剪贴板 / 截图捕获 | `CaptureSource.speech` / `clipboard` / `image` | 麦克风按钮只弹一句「语音输入暂未接入」 | 转写/读剪贴板是平台能力，归 app 层 |
| 通知动作的真机验证 | 已接 Android / iOS / macOS 动作按钮（代码 + Fake gateway 测试） | 真机弹通知 / 权限弹框 / 动作点击没有实机验证；Web / Linux 无定时，Linux / Windows 未配动作按钮 | 有真机时按上文「平台支持」表逐端走查 |
| 通知文案本地化 | 通知标题 / 正文 / 动作按钮目前是中文硬编码 | 跟 demo 页面一样只做了中文；底座 `KitStrings` 在 UI 层，通知调度层没有 context | 把文案从 app 层配置注入调度层，再按当前语言取 |
| 桌面小组件 / 锁屏实时活动 / 快捷指令 | `todayBriefText` 设计的下游投影 | 底座没实现，demo 也没有 | 各端自己做投影，**文案仍调同一句** |
| 全屏分页引导 | `OnboardingFlow` / `OnboardingPage` | demo 选的是半屏 `FeatureIntroSheet` | 想换就换，两者都在 kit_ui |
| 会员权益实际生效 | 档位表里有 `export` / `themes` 权益 | demo 里权益只影响额度数字和提示文案，**没有真的锁住主题或导出** | 在入口处查 `membership.has('export')` |
| 写操作撤销的多种 UI 形态 | `UndoRegistry` + `showUndoableResult` / `showUndoableActionToast` | demo 只用了「一条提示条 + 撤销」这一种形态 | 组件直接用。<br>（注意别和 kit 的 `UndoHistory` 搞混 —— 那是**文本编辑器**的撤销/重做，存的是「文本 + 光标」快照，跟写操作撤销是两回事） |

> 真实上架前逐条核对：[`STORE-LAUNCH-CHECKLIST.md`](STORE-LAUNCH-CHECKLIST.md)。

**demo 之外还有一份客户端**：`apps/demo/miniprogram/` 是一套完整的**微信小程序端**（`logic/store.js` 业务逻辑、`logic/actions.js` 动作表、`logic/storage.js` 存储适配、4 语言的 `i18n/`、`test/contract.test.js`）。它跑的是**同一份** `apps/demo/contract/actions.json`，所以两端行为和文案不会分叉；它**不含 agent 底座**（小程序没有 DOM/Skiko，见 `rules/MULTI-CLIENT.md`）。

---
