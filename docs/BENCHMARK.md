# 业界 starter kit 对标（2026-12-25）

对标对象：Very Good CLI（免费开源，架构骨架）、ShipFlutter / The Flutter Kit / ApparenceKit（付费，Firebase/Supabase 登录 + RevenueCat 订阅配方）、Fluttee/Flutter-App-Template（开源，功能开关式模板）。

结论：业界 kit 卖的是「账号 + 云后端 + 订阅」SaaS 外壳，与本底座「本地优先、无账号、数据在用户手里、国区合规、agent 契约」路线相反。核心手搓是路线决定的；缺口在增长小件与工程纪律，可逐项吸收，不换底座、不买 kit。

## 我们有、kit 没有
- agent 契约与工具审批、聊天持久化；捕获管线本地规则；事件型通知规划器；AI 可用性单一口径状态机；备份信封与权益真锁定；升降档策略矩阵与付费墙四态；四语言词表；分层/导出/文件大小门禁。

## kit 有、我们缺（按价值排）
1. RevenueCat 适配器（可选）：回执验签、到期/宽限期、跨平台权益、收入数据。接在现有 BillingProvider 抽象后增量加；国区数据出境需评估，默认不启用。
2. 新 app 脚手架脚本：一条命令改名/换 bundle id/换图标（对标 new_app.sh、brand.yaml），fork 演练时一并验证。
3. 增长小件：评分弹窗（in_app_review）、强制/应用内更新提示、分享（含二维码）、图标快捷方式、app links、带设备信息的反馈入口、断网提示条。
4. 启动错误屏（Try again）与 debug Dev tools 页。
5. 功能开关正式化：每个可选能力一个开关、空配置可跑、SAMPLE_DATA 模式截商店图。
6. 商店截图自动化与 landing（隐私/条款页模板）。
7. 崩溃/分析可选层：默认关、用户开关、只 release 发送（对标「Share usage data」开关）；国区默认关。
8. 消耗品购买（金币/额度包）与去广告一次性商品的现成路径。

## 明确不吸收
- 账号体系（Supabase/Firebase 登录、删号流程）：与无账号路线冲突；真有 app 需要时在 app 层加。
- 广告（AdMob）：与产品定位冲突，除非某 app 明确要广告变现。
- Firebase 远程配置/推送：国区不可用，远程配置走自研加密签名路线（Trace 经验），推送走本地通知规划器。
