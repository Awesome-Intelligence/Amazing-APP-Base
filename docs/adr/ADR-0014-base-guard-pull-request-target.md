# ADR-0014：base-guard 用 `pull_request_target` + 独立 workflow，把「只新增不改底座」变成机器强制

- **状态**：已接受
- **日期**：2026-11-12
- **影响范围**：`.github/workflows/base-guard.yml`、`scripts/check-base-unchanged.sh`、`scripts/ci.sh base-guard`、`CONTRIBUTING.md`「fork 模式的唯一规矩」

## 背景

底座的下游用法是 fork + 在 `apps/` 里长出自己的 app，靠 `git pull upstream main` 跟进更新。
这条更新链能成立，靠一条规矩：**只新增、不改底座**。

这条规矩如果只写在文档里，等于没有：改了底座，pull 上游就冲突，
而人面对冲突的默认选择是「解掉冲突」，解着解着底座就分叉了。必须让机器来拦。

难点在于「谁来执行检查」这件事本身是可以被 PR 作者控制的。如果检查脚本放在 PR 分支里跑，
PR 作者顺手改一下脚本就能把自己放过去——这等于让被检查者自己定义检查。

## 决策

用**独立的 workflow + `pull_request_target` 触发**执行底座保护检查：

`.github/workflows/base-guard.yml` 的关键点：

- 触发器是 `pull_request_target`，不是 `pull_request`。`pull_request_target` 永远运行
  **base 分支**的 workflow 文件，PR 改不动它 —— 改了 workflow 就等于把检查删了，绕不过去。
- `permissions: contents: read`，只 `git fetch` + `git diff`，**不 checkout PR 代码、不执行 PR 里的任何东西**，
  避免 `pull_request_target` 常见的「偷 key 执行任意代码」风险。
- 两个 job 分工：
  - `guard` —— 外部 fork 提给上游的 PR：比对 base sha ↔ PR head，碰底座路径就失败；
  - `guard-self` —— fork 自己仓库里的 PR：额外 fetch 上游默认分支，按上游的底座清单比对，
    提前在 fork 侧就拦下（条件是本仓库自身有 `repository.parent`）。

检查逻辑在 `scripts/check-base-unchanged.sh`，**唯一真相是脚本里的 `PROTECTED_PATHS` 清单**
（`kit/`、`kit-agent/`、`kit-membership/`、`scripts/ci.sh`、`scripts/check-base-unchanged.sh`、
`scripts/verify_*.py`、`backend/`、`rules/`、`skills/`、根 `pubspec.yaml`、`.gitmodules`、
`.github/`、`README.md`、`ARCHITECTURE.md`、`LICENSE`）。想加一条就往那儿加一行。

两个刻意的设计：

1. **子模块路径单独豁免** —— 从 `.gitmodules` 读出子模块路径，指针挪动不算「改底座」，
   否则 Dependabot 每周开的同步 PR 都会被拦死。
2. **`BASE_GUARD_BYPASS=1` 才跳过** —— 且它会明说「本次跳过」，不假装检查过。
   静默打勾比没有门禁更糟：CI 日志是绿的，实际什么都没查。

本地自查入口是 `bash scripts/ci.sh base-guard`（默认比对 `upstream` 远端的默认分支）。
它**不在 `ci.sh all` 里** —— 上游自己改底座是正常的，塞进 `all` 会天天误报。

## 后果

**得到什么**

- 「只新增、不改底座」从口头约定变成 PR 合不进来的硬约束。
- 检查脚本由 base 分支决定，PR 作者无法通过改检查来放行自己。
- 上游作者改底座不受影响（`guard` job 对同仓库 PR 跳过），两边都不误报。

**代价 / 限制**

- 维护两套入口（workflow 里的 base-sha 比对 + 本地的工作区自查），两者行为要一致；
  改动 `PROTECTED_PATHS` 时两边不用改（脚本是同一份），但触发方式不同。
- `pull_request_target` 天然是高危触发器，所以这个 workflow 必须**永远不执行 PR 里的代码**——
  这条纪律得靠人守，没有第二道机器检查。
- 底座路径清单是**目录级**的（`kit/` 整棵子树）。想在 `kit/` 里给下游开个口子，只能靠改清单 ——
  而改清单本身就是改底座，得回上游提 PR。
- fork 自己仓库里的 PR 只能被动等 CI 跑完才知道有没有碰底座。

**什么时候该推翻这个决定**

如果底座将来要给下游开「允许在 `kit/` 里加自己的扩展点」这类口子，
那清单就该从目录级改成「路径 + 允许前缀」的形式，或者引入一个显式的
`base-allow.json` 声明文件。但这条不能由下游自己声明 —— 否则等于 PR 作者给自己开门，
回到「被检查者自己定义检查」的老路。

## 备选方案与为什么不选

| 方案 | 为什么不选 |
|---|---|
| 在 `ci.yml` 里加一个 base-guard job（`pull_request` 触发） | `pull_request` 跑的是 PR 的代码：改一下 `check-base-unchanged.sh` 就能放行自己，检查形同虚设 |
| 靠 CODEOWNERS 强制审阅底座文件 | 靠人守，可以被「不小心点合并」绕过；而且它管的是「谁来审」，不是「能不能改」 |
| 靠 git 钩子（pre-commit / pre-push）本地拦 | 钩子可以 `--no-verify` 跳过，也不覆盖别人提的 PR；对上游仓库更完全无用 |
| 直接禁止 fork，要求用模板复制（拷贝模式） | 拷贝模式拿不到底座的后续更新，底座的价值就只剩「一次性骨架」 |
