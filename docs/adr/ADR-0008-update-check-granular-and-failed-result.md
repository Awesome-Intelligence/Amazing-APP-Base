# ADR-0008：更新检查拆细，所有异常兜成 `FailedResult`

- **状态**：已接受
- **日期**：2026-11-12
- **影响范围**：`kit/lib/src/update/`（`app_version.dart`、`update_checker.dart`、`update_check_policy.dart`、`update_manifest.dart`、`update_result.dart`、`update_source.dart`、`update_state_store.dart`、`http_update_source.dart`、`github_release_source.dart`）、`kit_io.dart` 的 `FileUpdateStateStore`、`kit/lib/src/ui/` 的 `UpdateDialog`、`apps/demo` 的 `UpdateGate`

## 背景

检查更新这件事看着简单，实际上有几处容易翻车：

- **版本号和更新清单都来自网络**。一条脏数据（多一个逗号、字段类型变了）如果直接抛异常，
  就能把 app 在启动路径上打崩 —— 而更新检查是最不该打扰用户的功能；
- **清单是别人维护的**。GitHub Release 的格式随上游工具变化，不受本仓库控制；
- **离线是常态**。检查更新失败如果每次冷启动都重试一遍，用户每次启动都要白等一次超时；
- **但更新检查只是一次「有没有新版本」的询问**，不该负责通知、弹窗、下载 ——
  那是 UI 和 app 的决定。

## 决策

把这件事拆成几个各管一件事的小块，**任何异常都不外泄**：

| 部件 | 职责 |
|---|---|
| `AppVersion` | semver 解析与比较（`1.10.0 > 1.9.0`、`1.2.3-beta < 1.2.3`）；`parseOrNull` 解析不出来返 `null`，**不抛** |
| `UpdateChecker` | 只做三件事：**节流 → 拉清单 → 比版本**。不发通知、不弹窗、不下载 |
| `UpdateSource` | 清单来源：`HttpUpdateSource` / `GitHubReleaseSource` |
| `UpdateCheckPolicy` | 自动检查的最小间隔（默认 6 小时）；手动检查（`force: true`）不受它限制 |
| `UpdateStateStore` | 上次检查时间 / 跳过的版本；内存实现 + `FileUpdateStateStore`（在 `kit_io.dart`） |
| `UpdateResult` | 密封结果集：`UpToDate` / `Throttled` / `Skipped` / `Available(manifest, mandatory)` / `Failed(message)` |

两条核心规矩：

1. **所有异常兜成 `FailedResult`**：解析不了版本号 → `FailedResult`；拉清单抛异常 → `FailedResult`；
   连落盘失败这种意外也被 catch 成 `FailedResult`。**UI 只认结果类型，不需要接异常。**
2. **失败也记检查时间**：拉清单失败时照样写 `lastCheckedAtMillis` ——
   否则离线用户每次冷启动都要白等一次超时。

配套的 UI 决定（`UpdateDialog`）：**强制更新不可关闭**
（`PopScope(canPop: false)` + `barrierDismissible: false`），点「立即更新」后**继续挡着**；
没有下载地址时降级成可关闭 —— 不留死胡同。清单里的 `releaseNotes` 只当纯文本渲染，
不当 Markdown / HTML 执行。

## 后果

**得到什么**

- **一条脏数据不能把 app 打崩**：网络侧的一切不可信，解析失败只降级成一个结果值。
- 离线用户不受罚：失败也记时间，冷启动不再每次白等超时。
- 结果是**密封集合**，UI 侧穷举分支就能写完，异常不会漏到 widget 里。
- `UpdateChecker` 不碰 UI、不发通知，所以「什么时候弹窗、强制不强制」完全由 app 决定 ——
  这是底座不写业务的一部分。
- 手动检查走 `force: true`，绕过节流和「跳过此版本」，用户点了就有反馈。

**代价 / 限制**

- **拆得细的代价是概念多**：`update/` 下十来个小文件，用的人要先理解「源 / 策略 / 状态 / 结果」
  四层关系。第一次接入比「一个 `checkUpdate()` 搞定」慢。
- **`FailedResult` 把不同故障压成了同一类**：网络不通、清单格式错、落盘失败，用户和排查者
  看到的都是同一个类型，只靠 `message` 文本区分。
- **失败也记时间**意味着网络修好后仍要等下一个节流窗口才自动重试（手动检查可以立刻触发）。
- **当前版本号由 app 传进来**（`check(currentVersion)`），不是从包里读 —— kit 里没有构建配置
  概念、也不做平台接口。代价是每个端都要自己传对版本号，传错或传成不可解析的格式，
  会得到一个「当前版本号无法解析」的 `FailedResult`，而那其实是 app 的 bug，不是网络问题。
- **强制更新不可关闭**有把用户锁死的风险；「没有下载地址就降级成可关闭」是当前的兜底，
  但如果 app 同时给了强制标记和空地址，这层保护就失效了。

**什么时候该推翻这个决定**

如果更新检查要从「有没有新版本」升级成「后台下载并自动安装」，
`UpdateChecker` 的边界就要重划 —— 但**结果密封集**和**异常兜成结果值**这两条应当保留，
它们与功能范围无关。

## 备选方案与为什么不选

| 方案 | 为什么不选 |
|---|---|
| 一个 `checkUpdate()` 直接拉、解析、比较，异常照抛 | 一条脏数据就能在启动路径上把 app 打崩 —— 而更新检查是最不该有资格崩 app 的功能 |
| 失败时不记检查时间（下次照查） | 离线用户每次冷启动都要白等一次超时，体验和数据都受损 |
| 版本比较交给 `pub_semver` 之类的包 | 多一个依赖；而"解析失败"这一支照样要自己处理，并没有省事 |
| 失败时抛自定义异常，UI 用 try/catch 接 | UI 每个调用点都要重复异常处理；漏一处就是一个未捕获异常 |
| 更新检查整体放 app 层 | 每端各写一遍解析与比较，行为立刻分叉；且「强制不强制」会各写各的 |
| 直接解析 GitHub Release 的页面 / API，不落成统一清单 | 格式随上游工具变化，随时会坏；落成 `UpdateManifest` 后，上游变了只影响一个 `UpdateSource` |
