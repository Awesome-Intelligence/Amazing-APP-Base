# ADR-0013：门禁逻辑集中在 `scripts/ci.sh`，workflow 只负责声明环境

- **状态**：已接受
- **日期**：2026-11-12
- **影响范围**：`scripts/ci.sh`、`.github/workflows/ci.yml`、`scripts/checks/`、`scripts/verify_*.py`

## 背景

底座被 fork 出去以后，每个下游都要自己加门禁：可能是「我的 app 不能出现某类代码」，
可能是「我的小程序端必须跑某批样例」。如果门禁逻辑写在 `.github/workflows/*.yml` 里，
那么每加一道门禁就要改一次 YAML —— 而 `.github/` 恰恰是底座路径，是「只新增、不改底座」圈起来的。

这会直接摧毁更新链：下游为了加一道自己的检查去改 workflow，下次 `git pull upstream main`
就撞上一次冲突。冲突不可怕，可怕的是它逼着人「下次别 pull 了，凑合用旧版本」。

同时还有第二个问题：CI 里能跑的门禁，本地不一定能跑。本地跑不通的门禁，
开发者会习惯性地绕过它，最后 CI 变成唯一裁判，反馈越来越慢。

## 决策

**门禁逻辑只写在 `scripts/ci.sh` 里，CI 和本地跑的是同一份脚本。**
workflow 只声明「在什么环境跑哪道门禁」——装哪个 Flutter 版本、checkout 带不带子模块、
用哪个 Node / Python，然后 `run: bash scripts/ci.sh <子命令>`。

`scripts/ci.sh` 的子命令：

| 子命令 | 干什么 |
|---|---|
| `bootstrap` | `flutter pub get`（workspace 根一次解析全部包） |
| `analyze` | `dart analyze` / `flutter analyze`，零 issue 才算过 |
| `test` | 各包单元测试 + widget 测试 |
| `verify` | 契约对齐 / 分层 / 密钥扫描 + `scripts/checks/` 下的自定义门禁 |
| `contract` | 小程序端动作表跑 `contract/actions.json`（`node --test`，零依赖） |
| `build` | 构建 demo（Web + Android debug） |
| `backend` | 网关类型检查 + 冒烟（`backend/` 不在时自动跳过） |
| `base-guard` | 底座保护（fork 必跑） |
| `all` | 提交前跑这个：bootstrap + analyze + verify + test + contract（+ backend） |

**下游加自己门禁的唯一方式**：往 `scripts/checks/` 放一个 `.sh`，退出码非 0 = 失败。
`ci.sh verify` 会自动跑它 —— 不用改 `ci.sh`，也不用改 `.github/workflows/`。
`scripts/checks/` 这一块刻意**不在** base-guard 的保护路径里，所以上游 `git pull` 不会冲掉下游那份
（上游只往那个目录加**自己命名的文件**，文件名不同就不会撞）。

`base-guard` 是个明确例外：它的逻辑在 `scripts/check-base-unchanged.sh`，
但**触发它的 workflow 单独放**（见 ADR-0014）。

## 后果

**得到什么**

- 下游加门禁零成本、零冲突：只加一个文件，`git pull upstream main` 不会因为 workflow 冲突。
- 本地与 CI 跑的是同一份脚本，提交前就能知道 CI 会不会红。
- 门禁的「唯一出处」是 `ci.sh`，不存在「CI 里那道检查是怎么实现的」这种追查问题。

**代价 / 限制**

- YAML 变得很薄，人看 CI 界面看不出「这道门禁到底查了什么」，得点进 `ci.sh`。
- `ci.sh` 本身成了关键路径，它坏了全仓都跑不了门禁 —— 所以它自己也在受保护路径里。
- `scripts/checks/` 里的自定义门禁**只在 `verify` 里跑**，没写进 `all` 的不会被本地跑到
  （`all` 走 verify，所以实际会被带上；但单独跑某个子命令时不会）。
- 门禁脚本是 bash，跨平台（Windows）需要 Git Bash 或 WSL。

**什么时候该推翻这个决定**

如果出现某道门禁**只能**在 CI 环境跑（需要特定的服务端、需要拉固定版本的构建镜像、
需要 GitHub 提供的凭据），那就为它单开一个 workflow，并在 `ci.sh` 里留一条
「本地跳过并说明原因」的入口。原则不变：**能本地跑的就不进 workflow**。

## 备选方案与为什么不选

| 方案 | 为什么不选 |
|---|---|
| 把门禁命令直接写进 `.github/workflows/ci.yml` | 下游加一道门禁就要改底座路径的 YAML，`git pull upstream main` 必冲突 —— 更新链当场断掉 |
| 门禁逻辑放 `melos` 之类的脚本编排工具 | 只是把同一层间接再套一层；Dart 3.6+ 的 pub workspace 已经够用，而「谁跳过哪个包」在两层编排下更难说清 |
| workflow 和本地各维护一份（本地一套 shell，CI 一套 YAML） | 两份实现必然漂移：本地那套没人维护，CI 变慢，开发者开始绕过 |
| 门禁写成一个 Dart 程序，用 `dart run` 调 | 要多一层运行时依赖，且 bash 脚本在「装依赖」这一步就更容易出问题；仓库现有惯例是 shell + Python 校验脚本 |
