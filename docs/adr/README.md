# 架构决策记录（ADR）

> 19 篇。每一个「为什么不那样做」的决定，都在这里。

---

## 这套东西解决什么问题

仓库里有很多决定散在 `rules/KIT-NOTES.md` 的散文里 —— 能读懂，但**检索不到**，
也看不出一个决定**付出了什么代价**。

ADR 把每个决定单独记一篇，格式固定：

```markdown
# ADR-000N：<一句话标题>

- **状态**：已接受
- **日期**：
- **影响范围**：

## 背景          ← 当时遇到什么问题、什么约束
## 决策          ← 定了什么、怎么做
## 后果          ← 得到什么 / 代价是什么 / 什么情况下该被推翻
### 备选方案与为什么不选
```

**每篇都有「备选方案与为什么不选」** —— 这是 ADR 相对普通文档的唯一增量：
它不只说「我们选了什么」，还说「我们没选什么、为什么」。
下次有人想换掉这个决定时，这一节能告诉他要付出什么。

---

## 索引

### 底座形状

| # | 决策 | 一句话 |
|---|---|---|
| [0001](ADR-0001-pub-workspace-not-melos.md) | 多包用 pub workspace 管理，不引 melos | Dart 3.6+ 原生支持；门禁脚本已集中在 `ci.sh`，再叠一层说不清「谁跳过哪个包」 |
| [0002](ADR-0002-kit-entry-split.md) | `kit` 分三个入口导出做编译期隔离 | `kit.dart` / `kit_io.dart` / `kit_ui.dart` —— Web 构建永远拉不进 `dart:io` |
| [0003](ADR-0003-theme-token-driven.md) | 主题 token 驱动：一套组件 + 多套 tokens | 「每种风格一组组件」这条路刻意不走 —— 同一件事写四遍，越维护越歪 |
| [0004](ADR-0004-storage-engine-and-codec.md) | 存储分「引擎 + codec」两层，格式不锁死 | 旧文件读不坏（解码失败回默认值，不抛）；要关系型查询再上 drift/sqlite |
| [0009](ADR-0009-i18n-class-inheritance-no-intl.md) | 文案走类继承，不引 intl / ARB | 底座文案只有几十条，走代码生成会让下游改一句话都得跑 build |

### agent 运行时

| # | 决策 | 一句话 |
|---|---|---|
| [0005](ADR-0005-agent-contract-in-kit-agent.md) | agent 契约放 `kit-agent`，运行时引擎可换 | 框架耦合集中在一个目录，换框架只动两三个文件 |
| [0006](ADR-0006-approval-gate-before-execution.md) | 危险工具的闸门在**执行前**拦截 | 提示可以被绕过，执行前拦截不行。拒绝理由回给模型，让它自己改道 |
| [0007](ADR-0007-logic-as-api.md) | 逻辑 api 化：UI 与 agent 工具调同一个数据层实现 | 一份实现两处用，行为不会分叉。最常见的分叉是「agent 删的待办和用户删的不一样」 |
| [0008](ADR-0008-update-check-granular-and-failed-result.md) | 更新检查拆细，所有异常兜成 `FailedResult` | 版本号来自网络，一条脏数据不能把 app 打崩 |

### 多端、平台与付费

| # | 决策 | 一句话 |
|---|---|---|
| [0010](ADR-0010-membership-plan-in-code.md) | 会员：档位表写进代码、只认验签、额度用 `consume()` 扣 | 档位下发的话额度上限能被随便改；没验签的购买等于送会员 |
| [0011](ADR-0011-miniprogram-is-separate-client.md) | 微信小程序是独立客户端，跨端共享**契约**而非代码 | 小程序没有 Dart VM，跑不了 agent；跨端共享物是「动作名 + 结果文案」 |
| [0012](ADR-0012-platform-capabilities-belong-to-app.md) | 平台能力归 app 层，不做 expect/actual 平台接口层 | 底座一旦有平台代码，就得为每个平台维护一份，下游想换实现还得改底座 |

### 流程、门禁与分发

| # | 决策 | 一句话 |
|---|---|---|
| [0013](ADR-0013-gate-logic-in-ci-sh.md) | 门禁逻辑集中在 `scripts/ci.sh`，workflow 只声明环境 | fork 加自己的门禁放 `scripts/checks/`，改了 workflow 会跟上游冲突 |
| [0014](ADR-0014-base-guard-pull-request-target.md) | base-guard 用 `pull_request_target` + 独立 workflow | fork 改不动这个 workflow，所以绕不过去 —— 把「只新增不改底座」变成机器强制 |
| [0015](ADR-0015-skills-as-git-submodules.md) | `skills/` 下的第三方 skill 用 git submodule 镜像上游 | vendored 会撑大仓库体积、上游更新跟不上；submodule 的代价是「空目录」这个静默故障 |
| [0018](ADR-0018-fork-add-only-never-modify-base.md) | fork 模式下「只新增、不改底座」 | 底座改了 pull 就冲突，更新链就断。底座能力不够回上游提 PR，别在下游打补丁 |

### 产品形态

| # | 决策 | 一句话 |
|---|---|---|
| [0016](ADR-0016-onboarding-default-half-sheet.md) | 首次启动引导默认半屏 sheet，全屏分页保留不删 | Apple HIG：理想情况用户用着就懂，引导是补救。多页卖点轮播是 Material 模式，Apple 不推荐 |
| [0017](ADR-0017-product-shell-contract.md) | 产品外壳契约：底座给机制、不给业务 | 让 fork 出去的 app 默认就是好产品，而不是默认是个壳子 |
| [0019](ADR-0019-on-device-local-ai-contract.md) | 端侧本地 AI 先落纯 Dart 契约，原生实现后置 | 契约/状态机/路由/UI 先冻结让下游能接；iOS MLX 原生与承载位置另排检查点 2；避免与 `AgentMode.local` 语义混淆 |

---

## 怎么写一篇新的

1. **先在 `rules/KIT-NOTES.md` 里记下这个取舍** —— 顺手写，别攒着。
2. 值得单独立 ADR 的判断标准：**这个决定未来可能被质疑**。
   （「以后要不要改成 X」是个真问题 → 写 ADR；「这个函数叫什么」不是。）
3. 从下一个编号开始，文件名 `ADR-NNNN-<短横线 slug>.md`。
4. **「备选方案与为什么不选」不能省** —— 没有这一节，就只是一篇普通笔记。
5. 写完把索引表补上。

**状态怎么标**：

| 状态 | 什么时候用 |
|---|---|
| 已接受 | 现在生效着 |
| 已废弃 | 被后来的 ADR 取代了（写清是哪一篇） |
| 已取代 | 这个决定本身没错，是外部条件变了（比如 Flutter 出了原生 workspace） |
