# 上手 —— 从哪儿开始读

> 这个仓库有二十多份文档。**别从头读。**
> 这篇只解决一个问题：按你的角色，先读哪几份。

---

## 一、按角色选路径

### 角色 A：我要 fork 出去做自己的 app（最常见）

**目标**：在 `apps/myapp/` 里长出一个能上架的 app。

| 顺序 | 读什么 | 读它干什么 | 大概耗时 |
|---|---|---|---|
| 1 | [`docs/DEMO.md`](DEMO.md) | 先看 demo 能做出什么。demo 是底座的活文档，你最终要写的东西长这样 | 10 min |
| 2 | [`docs/PRODUCT-SHELL.md`](PRODUCT-SHELL.md) | 底座给机制不给业务 —— 知道哪些现成能用，哪些要你自己写 | 10 min |
| 3 | [`README.md`](../README.md) 的「fork 模式」「业务只该出现在两个地方」两节 | fork 的唯一规矩、代码该长在哪 | 5 min |
| 4 | [`rules/CLAUDE.template.md`](../rules/CLAUDE.template.md) | 写代码的规范全文（分层、逻辑 api 化、文案） | 20 min |
| 5 | [`CONTRIBUTING.md`](../CONTRIBUTING.md) | 加 app、加小程序端、加自己的一道门禁，各怎么操作 | 15 min |

**读完就能动手了。** 第一个任务建议：把 `apps/demo` 拷成 `apps/myapp`，改个名字，
然后在 `apps/myapp/lib/` 里加一个自己的 Store + Skill，跑通 `bash scripts/ci.sh all`。

```bash
# fork 后拿到子模块（不 clone --recurse-submodules 的话 skills/ 是空的，且 git status 不报错）
git clone --recurse-submodules <本仓库地址> myapp
cd myapp
cp -r apps/demo apps/myapp
# 改 apps/myapp/pubspec.yaml 的 name（顺便把 test/ 里的 package:demo/ 全替换掉）
# 改 apps/myapp/pubspec.yaml 加一行 resolution: workspace  ← 必须！
```

> ⚠️ `resolution: workspace` 不写，`flutter pub get` 直接报错。
> 细节见 [`README.md`](../README.md)「fork 模式」。

---

### 角色 B：我要给 app 写 agent skill

**目标**：让 app 有个能对话、能调用本机能力的 assistant。

| 顺序 | 读什么 | 读它干什么 |
|---|---|---|
| 1 | [`ARCHITECTURE.md`](../ARCHITECTURE.md) 的「agent 运行时」「写一个 skill」「危险工具的闸门」三节 | 契约长什么样、闸门在哪、事件怎么流 |
| 2 | [`apps/demo/lib/todo/todo_skill.dart`](../apps/demo/lib/todo/todo_skill.dart) | 一个真 skill 的样子 |
| 3 | [`rules/KIT-NOTES.md`](../rules/KIT-NOTES.md) 〇.d / 〇.e / 〇.f | 契约与引擎为什么这么分、闸门为什么拦在执行前 |
| 4 | [`rules/CLAUDE.template.md`](../rules/CLAUDE.template.md)「逻辑 api 化」一节 | **最重要的一节**：UI 的按钮和 agent 的工具必须调同一个函数 |

**skill 没有编译期保障**，所以配黄金样例：

```dart
skill.violations()    // 静态体检：id/描述为空、工具重名、工具名不是 snake_case
skill.runSamples(...) // 黄金样例：工具名 + 入参 + 期望返回，不调模型、不花钱、不联网
```

样例就是 skill 的「类型检查」。照抄 `apps/demo/test/` 里的写法。

---

### 角色 C：我要改底座（上游维护者）

**目标**：给所有下游加能力，且不破坏更新链。

| 顺序 | 读什么 | 读它干什么 |
|---|---|---|
| 1 | [`rules/KIT-NOTES.md`](../rules/KIT-NOTES.md) | **最重要的一份** —— 边界在哪、为什么这么取舍、踩过什么坑 |
| 2 | [`docs/PRODUCT-SHELL.md`](PRODUCT-SHELL.md) 第二节 | 三条准入判据 —— 决定这个能力该不该进底座 |
| 3 | [`docs/adr/`](adr/README.md) | 每个决策的来龙去脉、代价、以及什么情况下该被推翻 |
| 4 | [`CONTRIBUTING.md`](../CONTRIBUTING.md) | 门禁怎么跑、破坏性变更怎么写 |
| 5 | [`rules/GOOGLE_STYLE.md`](../rules/GOOGLE_STYLE.md) / [`rules/COMPONENT_SPEC.md`](../rules/COMPONENT_SPEC.md) | 代码与组件的具体规范 |

**改底座的硬约束**（三行，记住就行）：

1. 纯 Dart 层（`kit.dart` / `kit-agent` / `kit-membership`）**禁止** `import 'package:flutter/...'`
2. `kit.dart` **禁止** `import 'dart:io'`（Web 编不过）；文件实现放 `kit_io.dart`
3. 破坏性改名要写进 `CHANGELOG.md` 并给迁移说明 —— 下游是 fork 关系，没有二进制兼容门禁

---

### 角色 D：我只想知道这东西能做出什么产品

| 顺序 | 读什么 |
|---|---|
| 1 | [`docs/DEMO.md`](DEMO.md) |
| 2 | [`docs/PRODUCT-SHELL.md`](PRODUCT-SHELL.md) 第一节 —— 「通用零件 vs 产品外壳契约」的对比表 |
| 3 | [`README.md`](../README.md) 的「一句话架构」和「特性」两节 |

---

## 二、30 分钟时间表

如果你现在就想动手，按这个顺序，每一步都有可验证的结果：

| 分钟 | 做什么 | 怎么知道成了 |
|---|---|---|
| 0–5 | `git clone --recurse-submodules` + `flutter pub get` | `apps/demo` 目录在，`kit/` 也在 |
| 5–15 | `cd chat-demo && flutter run -d macos --dart-entrypoint-args --fake` | 出现一个能对话的窗口。`--fake` 不联网、不花钱、不需要 key —— **先用它摸底，不要一上来就配 API key** |
| 15–25 | `cd apps/demo && flutter run -d macos` | 看到四个页签：待办 / 站内消息 / 组件画廊 / 模板 |
| 25–30 | `bash scripts/ci.sh all` | 全绿。**这一条过了，说明你的环境是好的** |

> 环境有问题（尤其 iOS）直接查 [`docs/ENVIRONMENT.md`](ENVIRONMENT.md)，
> 那里按端列了前置条件和症状对照表。

---

## 三、文档地图

| 文档 | 什么时候看 |
|---|---|
| [`README.md`](../README.md) | 仓库是干什么的、有哪些能力、门禁有哪些 |
| [`ARCHITECTURE.md`](../ARCHITECTURE.md) | 三块东西的边界、依赖方向、网关协议、数据层/UI 层目录 |
| [`rules/KIT-NOTES.md`](../rules/KIT-NOTES.md) | **边界与取舍**（接手底座的人必读） |
| [`rules/CLAUDE.template.md`](../rules/CLAUDE.template.md) | 写代码的规范（给 AI 也给新人） |
| [`rules/MULTI-CLIENT.md`](../rules/MULTI-CLIENT.md) | 微信小程序端怎么和 Flutter 端对齐 |
| [`rules/SUBMODULES.md`](../rules/SUBMODULES.md) | `skills/` 的 submodule 怎么用、怎么同步 |
| [`rules/GOOGLE_STYLE.md`](../rules/GOOGLE_STYLE.md) / [`rules/COMPONENT_SPEC.md`](../rules/COMPONENT_SPEC.md) / [`rules/FILE-SIZE.md`](../rules/FILE-SIZE.md) | 具体代码规范 |
| [`CONTRIBUTING.md`](../CONTRIBUTING.md) | 加 app / 加小程序 / 加门禁 / 本地跑 iOS 构建 |
| [`FLUTTER_MIGRATION.md`](../FLUTTER_MIGRATION.md) | 哪些组件**故意没做**、为什么、想搬回来要做什么 |
| [`docs/DEMO.md`](DEMO.md) | demo 能做出什么 |
| [`docs/PRODUCT-SHELL.md`](PRODUCT-SHELL.md) | 产品外壳契约：底座给机制不给业务 |
| [`docs/ENVIRONMENT.md`](ENVIRONMENT.md) | 各端前置条件、症状对照根因 |
| [`docs/RELEASING.md`](RELEASING.md) | 版本号、封版、fork 怎么对齐 |
| [`docs/adr/`](adr/README.md) | 每个架构决策的背景、代价、备选方案 |
| [`CHANGELOG.md`](../CHANGELOG.md) | 改了什么、哪些是破坏性变更 |

---

## 四、几条最容易踩的坑

新来的基本都踩这几个，先记住：

| 坑 | 症状 | 正解 |
|---|---|---|
| 忘了 `--recurse-submodules` | `skills/` 下是空目录，**`git status` 不报错** | `git submodule update --init --recursive` |
| 子包没写 `resolution: workspace` | `flutter pub get` 报错 | `apps/<name>/pubspec.yaml` 加这一行 |
| 进了子包目录单独 `pub get` | workspace 解析不对 | 只在仓库根跑一次 `flutter pub get` |
| 在 `kit/` 里 import 了 Flutter | Web 构建挂 | 纯 Dart 层不许引 Flutter；UI 放 `kit_ui.dart` |
| 在 `kit.dart` 里 import `dart:io` | Web 构建挂 | 文件实现放 `kit_io.dart` |
| `node --test test/` | 0 个测试 | 用 glob：`node --test "test/*.test.js"` |
| 在下游 fork 里直接改 `kit/` | `git pull upstream` 冲突，更新链断 | 底座能力不够，回上游提 PR |
| 只想「加个 API key 试试」 | 白折腾 | `chat-demo --fake` 不联网不花钱，先用它摸底 |
