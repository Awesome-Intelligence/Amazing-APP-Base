# ADR-0018：fork 模式下「只新增、不改底座」，把更新链当作产品约束来保护

- **状态**：已接受
- **日期**：2026-11-06
- **影响范围**：整个仓库的路径布局（`kit/`、`kit-agent/`、`kit-membership/`、`chat-demo/`、`scripts/`、`.github/`、`rules/`、`backend/`、根 `pubspec.yaml`）、`CONTRIBUTING.md`、`.github/workflows/base-guard.yml`、`scripts/check-base-unchanged.sh`

## 背景

本仓库的定位是**底座**：下游各 app fork（或 clone）它，在 `apps/` 里长出自己的壳，靠 `git pull upstream main` 跟进底座更新。这条更新链是底座的核心产品价值 —— fork 出去之后还能持续拿到上游的修复、新组件、新门禁。

但更新链有一个单点：**冲突**。下游为了自己的 app 改了底座文件，下次 pull 就会撞上冲突。冲突本身不可怕，可怕的是它的后果：Git 冲突逼着人做选择，而人在赶进度时的默认选择是「解掉冲突、继续用」—— 底座从此分叉，下游拿不到上游更新，底座也就退化成了「一次性拷贝的骨架」。

更隐蔽的是**下游改底座往往是有正当理由的**：底座少一个能力、某个组件在自家 app 里不好用。于是每个人都在下游打补丁，每个人都在 pull 时解冲突，每个人最后都在维护一份「自己的底座」。底座的价值就是被这样吃掉的。

## 决策

**fork 模式的唯一规矩：只新增、不改底座。**

底座路径分五类（`CONTRIBUTING.md` 里的清单）：包（`kit/`、`kit-agent/`、`kit-membership/`、`chat-demo/`）、工作区（根 `pubspec.yaml`、`pubspec.lock`）、规范（`rules/`、`skills/`、`backend/`、`apps/demo/`）、门禁（`.github/`、`.gitmodules`、`scripts/ci.sh`、`scripts/check-base-unchanged.sh`、`scripts/verify_*.py`）、法务（`LICENSE`、`SECURITY.md`）。

**注意：真正被机器执行的是脚本里的那份清单** —— `scripts/check-base-unchanged.sh` 的
`PROTECTED_PATHS` 数组，文档与它不一致时**以脚本为准**（脚本目前覆盖 `kit/`、`kit-agent/`、`kit-membership/`、几个 `scripts/` 文件、`backend/`、`rules/`、`skills/`、根 `pubspec.yaml`、`.gitmodules`、`.github/`、`README.md`、`ARCHITECTURE.md`、`LICENSE`）。文档列得更全、脚本拦得略少 —— 想把差异补齐，就往 `PROTECTED_PATHS` 加一行。

配套的四件事：

| 事项 | 做法 |
|---|---|
| 规矩要**机器强制** | 上游 `.github/workflows/base-guard.yml` 用 `pull_request_target` 触发，PR 碰到底座路径 → 直接红，合并不进来 |
| 本地要能自查 | `bash scripts/ci.sh base-guard` 默认比对 `upstream` 远端的默认分支；提交前跑一遍，改了底座当场就知道。**它不在 `ci.sh all` 里** —— 上游自己改底座是正常的，塞进 `all` 会天天误报 |
| 底座能力不够怎么办 | **回上游提 PR**，别在下游打补丁。要加自己的门禁就往 `scripts/checks/<你的名字>.sh` 放（这块刻意不锁），要发自己的版就拷一份 `.github/workflows/release-<name>.yml`（新文件） |
| 加新 app 的姿势 | `cp -r apps/demo apps/myapp`，改 `pubspec.yaml` 的 `name`（并把 `test/` 里的 `package:demo/` 全替换掉），在 `pubspec.yaml` 里加一行 `resolution: workspace`（pub workspace 的硬要求，不写这行根 workspace 不会纳入这个包，`flutter pub get` 直接报错） |

**注意这条规矩和「底座只给机制、不给业务」是同一条纪律的两面**：
底座不含业务，所以下游要加业务只能往 `apps/` 里加；下游只往 `apps/` 加，所以底座不会因为某个下游的业务需求而变形。两边互为保证。

## 后果

**得到什么**

- 更新链成立：下游能一直 `git pull upstream main`，拿到上游的修复和新增能力。
- 底座不会分叉：所有下游跑在**同一份** `kit/` 上，底座修一个 bug，所有 app 一起受益。
- 「下游打补丁」这条路从一开始就是堵死的 —— 不是靠说教，是靠 PR 直接红。
- 底座与业务分离：底座可以服务于完全不同的产品领域（待办、记账、习惯养成）。

**代价 / 限制**

- 下游想改底座的**唯一路径是回上游提 PR**，要等上游评审和发布，慢。对「只在我这能用」的需求（一次性活动页、临时实验）来说，这个流程偏重。
- 下游拿不到「本地定制过的底座」，只能 fork 上游仓库 —— 想要定制版底座，唯一的办法是自己维护一个底座 fork，那等于放弃本仓库的更新链。
- 「只新增」意味着下游的**代码量会持续膨胀**在 `apps/` 里：废弃的页面、不再用的组件没人敢删（删了也可能被误认为是底座改动），久了 `apps/` 自己就成了一堆死代码。
- 根 `pubspec.yaml` 是底座，意味着 fork 下游通常**不能**把新 app 注册进 workspace —— `cp -r` 出来的 app 不在 workspace 解析里，只能在它自己的目录单独 `flutter pub get`（能跑，只是少一次全仓解析）。
- 规矩靠清单维护：清单漏了一条路径，就有一条漏网路径（清单以脚本里的 `PROTECTED_PATHS` 为准）。

**什么时候该推翻这个决定**

- 如果出现大量「只对某类下游有意义」的底座能力（例如某类行业特有的合规要求），那它本来就不该是公共底座的一部分 —— 该做的是**另开一个可选包**（例如 `kit-compliance/`），由需要的下游自己加进 workspace，而不是解锁 `kit/` 的可写。
- 如果底座演进到「下游必须改底座才能用」的程度，说明底座的抽象没站在正确的高度 —— 该改的是底座，不是这条规矩。
- 拷贝模式（`cp -r apps/demo` 一份自己改）在这个规矩下始终是合法选项：放弃更新链换完全的自由，是一条清晰的、有意识的选择，而不是默认路径。

## 备选方案与为什么不选

| 方案 | 为什么不选 |
|---|---|
| 下游可以改底座，靠 git 解决冲突 | 冲突逼人做选择，赶时间时默认是「解掉、继续用」—— 底座分叉，更新链名存实亡 |
| 下游改底座，但要求先给上游提一个「意向 PR」 | 流程成本一样，但门槛降了：底座还是会被改，只是多了一步登记 |
| 底座放一个 `patches/` 目录，下游把补丁打进来 | 本质还是各自维护底座；而且补丁要适配底座每次更新，冲突强度反而更高 |
| 底座做成 npm / pub 包，下游用版本号依赖 | 版本依赖解决不了「下游要改底座」的问题：改不了还是改不了，而且失去了「一份底座、多端多 app」的统一演进 |
| 把 `apps/` 也锁住（下游连示例 app 都不能动） | `apps/demo` 是底座的活文档（机制的实际用法示例），锁住它下游就没有参照；真正要守的是 `kit/` 等公共路径 |
| 干脆只提供拷贝模式，不做 fork 模式 | 拷贝一次就拿不到任何后续更新，底座退化成一次性模板 |
