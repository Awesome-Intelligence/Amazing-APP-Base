# ADR-0001：多包用 pub workspace 管理，不引 melos

- **状态**：已接受
- **日期**：2026-11-16
- **影响范围**：根 `pubspec.yaml`、`kit/`、`kit-agent/`、`kit-membership/`、`chat-demo/`、`apps/*`；以及所有需要解析依赖的入口（CI、`scripts/ci.sh`、下游 fork）

## 背景

底座不是一个 app，而是「底座 + 若干 app」的仓库：`kit`（UI + 数据层）、`kit-agent`（agent 契约）、
`kit-membership`（会员框架）、`chat-demo`（桌面验证 demo）、`apps/demo`（示例 app），
下游还要在 `apps/` 里长出自己的包。这么多 Dart 包放在一起，依赖怎么解析、怎么跑门禁，
一开始是没有共识的。

两条现实约束把选择压得很窄：

1. **根 `pubspec.yaml` 是受保护的底座路径**。下游 fork 后唯一允许做的事是在 `apps/` 下新增，
   碰根 pubspec 就会被 `base-guard` 拦下。所以「新增一个 app 要不要改根文件」必须是零成本的。
2. **门禁脚本已经集中在 `scripts/ci.sh`**，CI 和本地跑的是同一份。多包工具如果也带一套脚本编排，
   就会出现两套「跑哪些包」的口径。

## 决策

根 `pubspec.yaml` 用 Dart 原生的 pub workspace：

```yaml
workspace:
  - kit
  - kit-agent
  - kit-membership
  - chat-demo
  - apps/*
```

- 每个成员包的 `pubspec.yaml` 写 `resolution: workspace`，由根统一解析；
- `apps/*` 用**通配**：下游新增 app 不用改根 pubspec（`scripts/ci.sh` 也是扫 `apps/*/`，
  包清单不用注册），但新 app 自己的 pubspec **必须**写 `resolution: workspace`；
- 依赖方向严格单向 `apps/* → kit → kit-agent / kit-membership`，
  由 `scripts/verify_layers.py` 机器盯着，底座反向依赖 app 直接失败；
- 一次 `flutter pub get` 解析全部包，锁文件只有一份。

**不引 melos。** melos 的核心价值是脚本编排与 bootstrap，而这里脚本已经集中在
`scripts/ci.sh`；再叠一层工具链，只会让「谁跳过了哪个包」说不清。

## 后果

**得到什么**

- 零额外工具链：`flutter pub get` 一条命令解析全仓，CI 与本地环境一致。
- 新增 app 不用改根 pubspec，fork 下游「只新增、不改底座」的规矩才成立。
- 一份 `pubspec.lock`，依赖版本全仓一致；`verify_layers.py` 能把分层规则钉成机器检查。

**代价 / 限制**

- **`resolution: workspace` 漏写就直接报错**：不写这行，根 `pubspec.yaml` 的 `apps/*`
  不会把这个包纳入解析，`flutter pub get` 失败。新建 app 的人第一次一定会踩。
- fork 下游 `cp -r apps/myapp` 出来的包**默认不在 workspace 里**（根 pubspec 是受保护底座，
  下游改不了）：进它的目录单独 `flutter pub get` 也能跑，只是少一次全仓解析。
- SDK 约束跟着根走（当前 `^3.14.0`），下游环境必须够新；这是「一次解析全仓」的代价。
- workspace 成员清单在根文件里，加一个**不在 `apps/` 下**的包就必须改根 pubspec —— 那是底座改动。

**什么时候该推翻这个决定**

如果包的数量与职责继续增长，需要跨包独立发版、独立版本号，或需要 melos 那样的
「按包跑脚本 / 批量 bootstrap」语义，那么 workspace 就只解决了依赖解析，没解决发布编排。
届时该加的是一层**发布编排**，而不是把依赖解析换回 melos —— 依赖解析这件事，
Dart 已经做完了。

## 备选方案与为什么不选

| 方案 | 为什么不选 |
|---|---|
| melos | 多一套工具链与 bootstrap；脚本能力与 `scripts/ci.sh` 重复，两套「跑哪些包」的口径必然对不上 |
| 每个包独立 pubspec + path 依赖 | N 次 `flutter pub get`、N 份锁文件，依赖版本容易漂移；本地跑和 CI 跑出的解析结果不一定相同 |
| 单包 + 目录分层（一个 `kit` 包，底下分 `src/ui`、`src/agent`） | 没有包级依赖边界：`kit_ui` 想引 Flutter 就一定会被纯 Dart 消费者拖进去；下游也无法按需只引数据层 |
| pnpm / turbo / nx 这类非 Dart monorepo 工具 | 引入 Dart 生态之外的依赖与心智模型，fork 下游还要额外装一套东西；解决的问题（脚本编排）已有更合适的落点 |
| 用 `dependency_overrides` / path 依赖手写代替 workspace | 依赖图靠人维护，加一个包要改多份文件，正是 workspace 要消灭的那类手工同步 |
