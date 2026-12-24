# ADR-0010：会员/付费——档位表写进代码、资格只认验签、额度用 `consume()` 扣

- **状态**：已接受
- **日期**：2026-11-12
- **影响范围**：`kit-membership/`（纯 Dart 框架）、`kit/lib/src/ui/membership/`（付费墙 / 升级页 UI）、`apps/*`（各端自己实现 `BillingProvider`）

## 背景

底座要能被下游 fork 出去长自己的付费 app，但「钱怎么收」这件事在每个平台都不一样：
Android 是 Play Billing，iOS 是 StoreKit，桌面根本没有商店。底座要能复用，就必须把
「谁是会员、能用多少」和「怎么付钱」拆开。

同时有三个风险必须提前堵死：

1. 额度上限如果能被别人改，用户随便改一下就无限用；
2. 购买凭证如果没校验就开会员，等于白送会员；
3. 额度如果让业务自己加减，必然出现「超了还能用」的分支散落各处。

底座还要同时服务纯 Dart 层（Web / 小程序工具链 / 单元测试），所以会员模块不能拖 Flutter 进来。

## 决策

`kit-membership/` 做成**纯 Dart、零依赖**的框架，只回答两个问题：当前是什么档、还能用多少；
支付通道由各端 app 自己实现 `BillingProvider`（`products()` / `purchase()` / `restorePurchases()`）注入。

三条硬规矩：

| 规矩 | 落地方式 |
|---|---|
| 档位表写在代码里，不从服务器下发 | `PlanCatalog` 是一张业务侧配的表（`Plan` / `QuotaLimit` / `QuotaPeriod.daily\|total`），编译期可查；构造时强制必须有一个 `tier == 0` 的免费档 |
| 会员资格只认**已验过签**的购买 | `Membership.verified` 为 false 的付费档，`MembershipManager.effectivePlan` 一律回落到免费档；`PurchaseSuccess.verified` 为 false 时 `purchase()` 返回 `PurchaseFailed('购买结果未通过校验')` |
| 过期 / 没验签 / 找不到档位 → 一律按免费档算 | `effectivePlan` 里三行判断收成一个分支，业务代码不需要到处判 |

额度只走 `MembershipManager.consume(key, [amount])`：先 `check()`，超了返回 `AccessBlocked`
（带 `BlockReason.quotaExceeded`）且**不动计数**；没超才调 `UsageTracker.consume()` 落盘。
UI 要显示「今日剩 N 次」用 `remaining(key)`，不要自己读计数器。

付费墙 / 升级页 UI 放在 `kit/lib/src/ui/membership/`（`paywall.dart` / `upgrade_sheet.dart`），
消费的是 `kit-membership` 的 `PlanOption`——依赖方向是 `kit → kit-membership`，不反过来。

## 后果

**得到什么**

- 会员判定只有一条路径：`effectivePlan` + `consume`。业务代码不需要写「如果过期怎么办」。
- 额度是「先扣才知道超没超」，不会漏扣，也不会扣出负数。
- 纯 Dart 零依赖：Web / 小程序工具链 / 单测都能编，`kit-membership` 不 import Flutter。
- 平台 SDK 一个都不进这个模块，`kit-membership` 依赖树是空的。

**代价 / 限制**

- 改档位（提价、加额度）必须发版，不能热调。运营想临时给用户加额度只能靠试用码 / 运营发码走 `activate()`。
- 各端要各写一遍 `BillingProvider`，验签逻辑也得各端自己接，框架只认 `verified` 这个布尔。
- 每天重置的额度按**本地日历日**算（`UsageTracker._epochDays`），跨时区用户或改系统时间能影响计数。

**什么时候该推翻这个决定**

如果产品真的需要「不发版就调额度 / 远程开关某项权益 / 灰度定价」，那说明档位表已经是运营数据而不是代码常量，
届时应当引入一个**带签名、可离线缓存**的远程配置源，而不是简单改成服务器明文下发——那等于把额度上限交给服务器，
比现在多一个攻击面，但少一个运营约束。

## 备选方案与为什么不选

| 方案 | 为什么不选 |
|---|---|
| 档位表由服务器下发（热更新定价 / 额度） | 额度上限变成可远程改的数字，等于把「能不能用」交给一个可能出错的接口；离线时也没法判定 |
| 会员状态只存本地布尔，不验签 | 没验签的购买等于送会员；恢复购买 / 换设备场景无法证明来源 |
| 让业务自己加减额度（框架只给 `check`） | 「扣了才知道超没超」会漏；多处调用点各扣各的，计数必然漂移 |
| 把平台支付 SDK 收进 `kit-membership` | 公共层留计费：Play Billing / StoreKit 只在对应平台可用，进来就得为每个平台维护一份，Web 直接编不过 |
| 会员框架放在 `kit` 里而不是独立包 | `kit` 依赖 Flutter，纯 Dart 侧（Web / 小程序工具链 / 单测）就再也用不了会员判定 |
