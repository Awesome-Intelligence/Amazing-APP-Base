# ADR-0015：`skills/` 下的第三方 skill 用 git submodule 镜像上游

- **状态**：已接受
- **日期**：2026-11-02
- **影响范围**：`skills/`、`.gitmodules`、`scripts/checks/submodules.sh`、`rules/SUBMODULES.md`、`.github/dependabot.yml`

## 背景

`skills/` 下有一批第三方 skill：android/skills、logo-design-skill、app-store-screenshots、
guizang-social-card-skill、app-store-compliance、modern-web-guidance、ponytail、ip-as-logo-skill。
它们是**别人的仓库**，本仓库只是用它们。

问题在于这些仓库的体量：logo 参考库一个就是 14MB / 1500 个文件量级。
把它们拷进本仓库，本仓库会被撑大；而且这些 skill 有自己的更新节奏——
上游修了 bug、换了依赖、改了目录布局，本仓库都会落后。

同时还要满足两条硬要求：
一是要能**拿到上游更新**（自动最好）；
二是**分发到下游 app 时不能丢载荷**（有些 skill 的 `SKILL.md` 只是入口，
运行时还读仓库根的 `data/` / `docs/` / `references/` / `scripts/`，只拷 `SKILL.md` 会缺东西）。

## 决策

**镜像上游用 git submodule，不 vendored（把文件抄进本仓库）。**
每个 skill 一个 submodule，`.gitmodules` 里记 `path` / `url` / `branch`（部分镜像不写 `branch`，跟上游默认分支）。

配套的四件事：

| 事项 | 做法 |
|---|---|
| 跟上上游更新 | `.github/dependabot.yml` 里配 `package-ecosystem: "submodules"`，上游有 commit 就自动开 PR 挪指针 |
| 指针挪动不算改底座 | `scripts/check-base-unchanged.sh` 从 `.gitmodules` 读出子模块路径，**单独豁免** —— Dependabot 的 PR 因此不会被拦 |
| 空目录是静默故障 | `scripts/checks/submodules.sh` 是 `ci.sh verify` 里的一道门禁：子模块目录为空就失败，并提示 `git submodule update --init --recursive`；CI 的 `verify` job checkout 带 `submodules: true` |
| 装到下游 app 时别丢载荷 | `rules/SUBMODULES.md` 给出**显式映射表**（源目录 → 目标项目哪个位置），不靠 `cp` 碰运气；上游改了布局，映射表跟着改 |

选 submodule 的代价写在明处：clone 忘了 `--recurse-submodules`，那些目录就是**空的**，
而且 `git status` **不会报错**，一眼看不出来。所以才有上面那道机器门禁兜着。

## 后果

**得到什么**

- 本仓库不被 14MB 的参考库撑大 —— 一个子模块指针只有几十字节。
- 上游更新自动跟上：Dependabot 开 PR，review 的是「指针从 A 挪到 B」这一个 diff，不是几百个文件的 diff。
- 许可证归属清晰：上游 LICENSE / NOTICE 与署名随上游镜像走（`app-store-compliance` 是 ORA 2.3，
  不是 MIT，分发时不能把 playbook 本身单独卖）。

**代价 / 限制**

- clone 必须带 `--recurse-submodules`；`git pull upstream main` 之后还要再跑一次
  `git submodule update --init --recursive`（pull 只更新指针，不拉内容）。忘了就出现「指针是新的、内容是旧的」。
- **不能在子模块目录里改文件**：改动存在上游仓库自己的 git 里，本仓库一个字节都存不下，
  下次 `git submodule update` 直接被覆盖。`git status` 只显示 `modified: skills/xxx (modified content)`，
  看不出改了什么。
- 装到目标项目时不能简单 `cp -r` —— 子模块里的 skill 目录位置由上游决定，
  映射表得手工维护，上游改布局就失效。

**什么时候该推翻这个决定**

如果某个 skill 需要的定制**每次都要改**，那它其实已经不是「镜像」而是「本仓库的作品」了 ——
那时候应该把它 fork 成自有仓库（`git submodule set-url` 指向自己的 fork），
或者干脆从 `skills/` 里移出去、作为独立包发布。规则仍然是：镜像的东西不本地改。

## 备选方案与为什么不选

| 方案 | 为什么不选 |
|---|---|
| vendored：把上游文件直接抄进本仓库 | 本仓库被撑大（+14MB / +1500 文件）；上游更新要手动 clone 覆盖，很容易忘；抄进来的版本再也说不清是哪一版 |
| 用脚本在构建时 `curl` 下载上游内容 | 离线构建就没法用；下载失败时静默产出空目录；版本不可复现（拉到什么算什么） |
| 用 monorepo / subtree：把上游历史合并进本仓库 | 合并后无法干净地「跟上上游」；同步上游要么 rebase 要么重复引入冲突，比 submodule 麻烦 |
| 干脆不要这些第三方 skill | 它们是仓库实际在用的能力（设计、截图、合规检查）；删掉等于放弃这批工具 |
