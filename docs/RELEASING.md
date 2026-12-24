# 版本与发版

> 这份文档管两件事：**底座自己怎么发版**，和**下游 fork 怎么知道自己该对齐到哪一版**。

---

## 一、现状

| 项 | 现在的状态 |
|---|---|
| `pubspec.yaml` 里的 version | `0.1.0`（根 / `kit` / `apps/demo` 各写一份，**目前是手工同步的**） |
| `CHANGELOG.md` | 只有 `## [未发布]` 一段 —— **底座还没发过版** |
| git tag | 无 |
| 下游 fork 怎么对齐 | 只能 `git pull upstream main` 跟 commit，**没有版本号可对齐** |

这就是当前的实际情况，不是事故，是「还没走到那一步」。
下面写清楚**走到那一步时该怎么做**，省得到时候现想。

---

## 二、版本号规则

用 [语义化版本](https://semver.org/lang/zh-CN/)：

```
MAJOR.MINOR.PATCH
  │     │    └── 补丁：不改任何公开 API。修 bug、加内部实现。
  │     └─────── 次版本：向后兼容地新增公开 API。加新组件、加新主题 tokens。
  └───────────── 主版本：破坏性变更。改了公开 API 的签名、删了东西、改了行为。
```

**对这个仓库的判定标准**：下游 fork 是靠 `git pull upstream main` 更新的，
所以**任何让下游编译不过或行为改变的改动，都是破坏性的**，哪怕只改了一个默认值。

历史上已经发生过三次（`CHANGELOG.md` 里都有记录）：

| 变更 | 影响面 |
|---|---|
| `TodoStore.add` / `remove` 返回值从 `String` 改成 `ActionResult` | 下游所有调用点 |
| `SkillDefinition.model` 从 `String` 改成 `String?` | 直接读 `skill.model` 的代码 |
| `AppSnackbar` / `showAppSnackbar` 删除，换成 `AppNotice` | 所有提示条调用点 |

> **这三次都是「小改动，大影响」** —— 一行签名变了，下游一片要改。
> 所以主版本号不是按「改了多少」来定的，是按「下游要改多少」来定的。

---

## 三、封版流程

底座发一版，走这六步：

| 步 | 做什么 | 怎么检查 |
|---|---|---|
| 1 | 跑全部门禁 | `bash scripts/ci.sh all` |
| 2 | 跑一次多端构建 | `bash scripts/ci.sh build` |
| 3 | 把 `CHANGELOG.md` 的 `## [未发布]` 改成一个正式版本号，日期写今天 | 标题格式 `## [1.0.0] - 2026-12-24` |
| 4 | 把 `pubspec.yaml` / `kit/pubspec.yaml` / `apps/demo/pubspec.yaml` 的 version 改成同一个号 | 三处必须一致 |
| 5 | 打 tag | `git tag -a v1.0.0 -m "1.0.0"` && `git push origin v1.0.0` |
| 6 | 在 `CHANGELOG.md` 顶部加一行链接 | `[1.0.0]: https://github.com/<仓库>/compare/v0.1.0...v1.0.0` |

**每次发版都要重新开一个空的 `## [未发布]` 段**，不然下次改动不知道往哪写。

---

## 四、破坏性变更怎么写

`CHANGELOG.md` 里破坏性变更单开一节（`### 变更（破坏性）`），
**每条都要带「下游要改什么」**，而不是只说「什么变了」。

反例（只说了改了什么）：
> `TodoStore` 写操作返回 `ActionResult`。

正例（说了改了什么 + 怎么改）：
> **demo 的 `TodoStore` 写操作返回 `ActionResult`**（2026-12-22）：`add` / `remove`
> 从返回 `String` 改成返回 `ActionResult`（文案 + 撤销令牌）——
> 工具、动作表、UI 统一读 `result.text`，破坏性写操作统一走 `UndoRegistry`。
> 连带 UI 文案变化：删除提示从「已删除「买牛奶」」改成「已删除」——
> 和契约钉住的那句、模型看到的那句一致（同一份数据的文本格式只有一处）。

> **为什么这么要求**：下游看到 CHANGELOG 就得知道「我要不要改我的代码、改哪一行」。
> 只说「返回类型变了」，下游得自己翻 diff 才知道工作量。

---

## 五、下游 fork 怎么对齐

两种方式，各有取舍：

### 方式 A：跟 commit（现在唯一的方式）

```bash
git pull upstream main
git submodule update --init --recursive   # 别忘了这步，pull 只更新指针
```

| 优点 | 缺点 |
|---|---|
| 永远是最新 | **不知道自己在哪一版上**；出了新问题不好二分 |
| 不用管版本号 | 上游一次发版可能含大量改动，下游一次性全吃进去 |

### 方式 B：跟 tag（底座发版后可用）

```bash
git fetch upstream --tags
git log --oneline upstream/v1.0.0..HEAD   # 看自己比底座新版本多了什么
```

| 优点 | 缺点 |
|---|---|
| 能明确说「我在 1.0.0 之上」 | 上游没发版就没 tag 可跟 |
| 升级时可以挑版本，而不是全量跟 | 需要上游先建立发版节奏 |

> **建议**：底座连续发 2–3 个版本后，下游 fork 就可以开始用 tag 对齐。
> 在那之前跟 commit 也没问题。

### 底座改了公开 API 时，下游怎么办

| 情况 | 怎么办 |
|---|---|
| 下游用了被改的 API | 跟着 `CHANGELOG.md` 的「变更（破坏性）」改 —— 那里写了下游要怎么改 |
| 下游没用 | 不用动，但**仍然要跑一遍 `bash scripts/ci.sh all`** —— 公开 API 的改动可能影响编译 |
| 下游想要底座还没有的能力 | **回上游提 PR**，别在下游 `kit/` 里打补丁 —— 打了补丁，下次 pull 就冲突，更新链就断了 |

---

## 六、相关文档

| 文档 | 讲什么 |
|---|---|
| [`CONTRIBUTING.md`](../CONTRIBUTING.md) | 门禁清单、底座保护、改公开 API 的规矩 |
| [`rules/SUBMODULES.md`](../rules/SUBMODULES.md) | `git pull` 之后为什么还要 `submodule update` |
| [`CHANGELOG.md`](../CHANGELOG.md) | 改了什么、哪些是破坏性变更 |
