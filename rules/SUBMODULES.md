# 子模块（skills 上游镜像）

> **边界**：`skills/` 是第三方上游镜像的 **git submodule** —— 不是本仓库的一手源码。
> 它不参与构建、静态分析和文件行数门禁（`scripts/checks/file-size.sh` 等），也不要直接改里面的文件；
> 要改去上游仓库提 PR。子模块清单的唯一真相是仓库根的 `.gitmodules`，空目录用
> `git submodule update --init --recursive` 补齐（详见下文）。`kit/`、`scripts/` 等底座代码不属于 submodule。

`skills/` 下的第三方 skill 是**上游仓库的镜像**。它们用 git submodule 挂进来，
不是把文件抄进本仓库 —— 这样上游更新了能自动跟上，本仓库也不会被 14MB 的 SVG 参考库撑大。

| 目录 | 上游 | 形式 |
|---|---|---|
| `skills/android-skills/` | [android/skills](https://github.com/android/skills) | submodule |
| `skills/logo-design-skill/` | [kaankiziltug/logo-design-skill](https://github.com/kaankiziltug/logo-design-skill) | submodule |
| `skills/app-store-screenshots/` | [Forks-Awesome-Intelligence/app-store-screenshots](https://github.com/Forks-Awesome-Intelligence/app-store-screenshots) | submodule |
| `skills/guizang-social-card-skill/` | [Forks-Awesome-Intelligence/guizang-social-card-skill](https://github.com/Forks-Awesome-Intelligence/guizang-social-card-skill) | submodule |
| `skills/app-store-compliance/` | [mjmirza/app-store-compliance](https://github.com/mjmirza/app-store-compliance)（ORA 2.3） | submodule |
| `skills/modern-web-guidance/` | [GoogleChrome/modern-web-guidance](https://github.com/GoogleChrome/modern-web-guidance)（Apache-2.0） | submodule |
| `skills/ponytail/` | [DietrichGebert/ponytail](https://github.com/DietrichGebert/ponytail)（MIT） | submodule |
| `skills/ip-as-logo-skill/` | [s1dashu/ip-as-logo-skill](https://github.com/s1dashu/ip-as-logo-skill)（MIT） | submodule |
| `skills/apple-design-skill/` | [tzzs/apple-design-skill](https://github.com/tzzs/apple-design-skill)（MIT） | submodule |

---

## 一、为什么是 submodule

镜像上游有两条路：把文件抄进来（vendored），或者挂成 submodule。

| | 抄进来（vendored） | submodule |
|---|---|---|
| 上游更新了怎么跟上 | 手动 clone 一遍覆盖，容易忘 | Dependabot 自动开 PR |
| 本仓库体积 | +14MB / +1500 文件（logo 参考库） | 一个指针（60 字节） |
| 别人 clone 下来 | 直接就有文件 | **忘了 `--recurse-submodules` 就是空的** |
| 想改上游的东西 | 直接改，改乱了分不清谁改的 | 改不了，得去上游仓库改 |

选 submodule 的代价就是第三条：**空目录**。所以本仓库配了机器门禁兜着
（见「五、空目录是静默故障」）。

---

## 二、fork 模式下的注意事项 ★

本仓库的下游用法是 **fork + 在 `apps/` 里长自己的 app**。子模块有几件事必须知道：

### 1. clone 必须带 `--recurse-submodules`

```bash
git clone --recurse-submodules <本仓库地址> myapp
```

忘了的话 `skills/` 下那几个子模块目录会是**空目录**，
且 `git status` 不会报错 —— 一眼看不出来。补救：

```bash
git submodule update --init --recursive
```

### 2. `git pull upstream main` 之后要再跑一次

拉上游只更新**指针**，不会自动把子模块内容拉下来：

```bash
git pull upstream main
git submodule update --init --recursive
```

漏了第二步 → 指针指向新 commit，本地还是旧内容，`git status` 显示子模块 dirty。

### 3. 别在子模块目录里改文件

子模块里的文件属于**上游仓库**，不是你���的。直接改：

- 改动留在子模块自己的 git 里，**本仓库一个字节都存不下来**；
- 下次 `git submodule update` 直接被覆盖掉，改动无声消失；
- `git status` 只显示 `modified: skills/android-skills (modified content)`，看不出你改了什么。

要改上游的内容 → 去上游仓库提 PR。要在**本仓库**基于上游做定制 → 见第 4 条。

### 4. 想固定在某个版本 / 用自己的 fork

```bash
# 固定到某个 commit
cd skills/android-skills && git checkout <commit> && cd -
git add skills/android-skills && git commit -m "chore: 固定 android/skills 到 <commit>"

# 手动拉到上游最新
git submodule update --remote skills/android-skills
git add skills/android-skills && git commit -m "chore: 同步 android/skills"

# 改用自己维护的 fork（改的是 .gitmodules —— 底座路径，base-guard 会拦）
git submodule set-url skills/android-skills https://github.com/<你的账号>/skills.git
```

`git submodule update --remote` 走的是 `.gitmodules` 里 `branch =` 指定��分支；
没写 `branch` 就跟上游默认分支。

### 5. 上游的 PR 由 Dependabot 开

`.github/dependabot.yml` 里配了 `package-ecosystem: "submodules"`，
上游一有新的 commit，Dependabot 就开一个 PR 把指针挪过去。

**这个 PR 不会碰底座路径** —— `scripts/check-base-unchanged.sh` 里把子模块路径单独豁免了
（指针是上游的事，不是你的改动）。你 review 一下 diff（看的是「指针从 A 挪到 B」，
不是几百个文件的 diff），满意就合并。

---

## 三、常见命令

```bash
git submodule status                          # 看各子模块当前 commit（'-' = 没初始化，'+' = 和指针不一致）
git submodule update --init --recursive       # 初始化 / 对齐指针
git submodule update --remote skills/android-skills   # 拉上游最新
git submodule foreach 'git pull'              # 每个子模块里各自 pull
git submodule sync                            # .gitmodules 改了之后同步到 .git/config
```

---

## 四、子模块里的 skill 装出去长什么样

把 skills 装进目标项目时，**子模块里的 skill 目录位置由上游决定**，
不能靠 `cp` 的目录结构碰运气，要按下表显式映射：

| 源 | 装到目标项目的哪 |
|---|---|
| `skills/android-skills/` | `.claude/skills/android-skills/`（整包，skill 在 `<分类>/<名字>/SKILL.md`） |
| `skills/android-skills/` | `.agents/skills/`（整包，另一套 agent 的目录约定） |
| `skills/logo-design-skill/skills/logo-design/` | `.claude/skills/logo-design-skill/` |
| `skills/app-store-compliance/agent-os/skill/SKILL.md` + 仓库根的 `data/` `docs/` `references/` `scripts/` `templates/` | `.claude/skills/app-store-compliance/`（跑上游 `scripts/install.sh` 一次拷齐，别只拷 SKILL.md） |
| `skills/modern-web-guidance/skills/modern-web-guidance/` | `.claude/skills/modern-web-guidance/`（整包，含 `guides/`；上游 `SKILL.md` 默认走 `npx`，离线可直接读 guides） |
| `skills/ponytail/skills/ponytail/` + 同目录 5 个 `ponytail-*` | `.claude/skills/`（6 个 skill 整包；或给 WorkBuddy 装到 `.workbuddy/skills/`） |
| `skills/ponytail/AGENTS.md` | 目标项目根 `AGENTS.md`（always-on 规则，可选；纯文本规则，不需要 node） |
| `skills/ip-as-logo-skill/`（根 `SKILL.md` + `assets/`，整包） | `.claude/skills/ip-as-logo/`（skill 名取自 `SKILL.md` frontmatter；WorkBuddy 用 `.workbuddy/skills/ip-as-logo/`） |

注意 `logo-design-skill` 那行：上游是个多 skill 仓库，真正的 skill 在
`skills/logo-design/` 下（仓库根还有 `docs/` `evals/` `tests/` `tools/`），不是仓库根。
`app-store-compliance` 也是同理：SKILL.md 在 `agent-os/skill/`，但运行时读的是仓库根的
`data/` / `docs/` / `references/` / `scripts/`，**只拷 SKILL.md 会缺载荷**。
**改了上游布局，这里也要跟着改**，否则装出去的就是空的。

`ponytail` 不是单 skill 仓库，而是「规则集 + 6 个 skill + 多 agent 插件适配」：
`AGENTS.md` 是 always-on 规则（`lite/full/ultra/off` 由 hooks 切换），真正的 skill 在
`skills/` 下（主 skill + review / audit / debt / gain / help）。**只装 skill 或只拷
`AGENTS.md` 就能用，不需要 node**；想要模式自动注入才需要按上游 `INSTALL.md` 装 hooks
（依赖 node 在非交互 shell 的 PATH 里）。许可证 MIT。

`ip-as-logo-skill` 是标准单 skill 仓库：`SKILL.md` 就在仓库根，装的时候拷**整包**（含
`assets/`），目录名按 frontmatter 的 `ip-as-logo` 而不是仓库名。它本身不调 CLI，但要求
agent 接了顶级图像模型（优先 GPT Image 2，也支持 Seedance 5.0 Pro / Nano Banana Pro /
Nano Banana 2），没有就让用户启用或给 key，**不降级成 SVG**。许可证 MIT。

许可证：`app-store-compliance` 走 ORA 2.3（不是 MIT）。纳入本仓库作为上游镜像没问题；
分发到 fork 的 app 时保留上游 LICENSE / NOTICE 与署名，别把 playbook 本身单独卖。
详见 `skills/README.md` 的许可证段落。

---

## 五、空目录是静默故障

子模块没初始化时目录是空的，而 `cp -r` 空目录**不报错** ——
装出来的项目 skill 全没了，CI 也不会红。

所以 `scripts/ci.sh verify` 会跑 `scripts/checks/submodules.sh`（一道 `submodules` 门禁），
发现子模块目录是空的就直接失败，并提示跑 `git submodule update --init --recursive`。
CI 里对应的是 `verify` job 的 checkout 带 `submodules: true`。
