# ADR-0002：`kit` 分入口导出（`kit.dart` / `kit_io.dart` / `kit_ui.dart`）做编译期隔离

- **状态**：已接受
- **日期**：2026-11-16
- **影响范围**：`kit/lib/kit.dart`、`kit/lib/kit_io.dart`、`kit/lib/kit_ui.dart`；所有 `import 'package:kit/...'` 的代码（`apps/*`、`chat-demo`、脚本与工具链）

## 背景

底座里同时住着三类东西：

- 纯逻辑：存储抽象、设置、契约、版本比较、日期格式化；
- 平台相关实现：文件读写（`FileEntityStore`、`FileUpdateStateStore`）；
- Flutter 表现层：主题、组件、文案。

它们的**编译环境不一样**。`dart:io` 在 Web 上不存在；`package:flutter` 在纯 Dart 的
工具链（脚本、单测、非 Flutter 宿主）里不存在。而底座明确要跑 Web，还要给小程序端
（另一套 JS 客户端）提供同源的动作语义 —— 跨端共享的是**契约**，但契约本身在 Dart 侧
也希望不被平台依赖污染。

Dart 没有 Java 那样的 source set，也没有编译期可见的「模块边界」。解决办法必须是
「不同的 import 路径 = 不同的编译单元」。

## 决策

用**分入口导出**代替 source set，一个包三个公开入口：

| 入口 | 依赖 | 谁能用 |
|---|---|---|
| `package:kit/kit.dart` | 纯 Dart（只用核心库） | 任何不引 Flutter 的上下文：Web、小程序工具链、CLI、单元测试 |
| `package:kit/kit_io.dart` | `dart:io`（文件实现） | 移动 / 桌面 / CLI |
| `package:kit/kit_ui.dart` | Flutter（主题 + 组件 + 文案） | Flutter app |

配套的两条硬规矩：

- **文件实现只出现在 `kit_io.dart`**（`file_entity_store.dart`、`file_update_state_store.dart`、
  `zip_archive.dart`、`markdown_backup_service.dart`）。`kit.dart` 一旦 import 了 `dart:io`，
  Web 构建直接挂。
- **纯 Dart 层不 import `package:flutter/...`**。`kit_ui.dart` 是唯一允许碰 Flutter 的入口。

Web 端需要文件版能力的替代品（检查更新的状态落盘）时，用**条件导出**给一份退化实现
（demo 的 `update_state_store_factory.dart`：Web 用内存实现，桌面 / 移动用文件实现）。

## 后果

**得到什么**

- 平台依赖是**编译期**问题，不是运行时问题：装错入口会在编译时报 undefined，而不是上线才发现。
- Web 构建永远拉不进 `dart:io`；小程序 / 工具链侧拉不进 Flutter。
- `kit_ui.dart` 的导出面（组件、主题、文案）是 app 唯一真正依赖的面，可以按语义整体演进。

**代价 / 限制**

- **一个包三个入口，导出面要同步维护**：加一个公共 API 要先想清楚它属于哪一层（纯逻辑 /
  IO / UI），放错位置就是依赖面被收窄或被扩散。
- 「`kit.dart` 禁 `dart:io`」这条规矩**没有门禁自动卡**（`scripts/` 下没有对应检查），
  靠 code review 和 `CONTRIBUTING.md` 的代码风格条目约束；真出问题要到 Web 构建时才发现。
- 注意一个容易误判的点：`kit` 包的 pubspec 仍然声明了 Flutter 依赖，所以「纯 Dart 消费者」
  在**依赖解析**阶段仍需要 Flutter SDK 在场。真正做到零 Flutter 的是独立成包的
  `kit-agent` 与 `kit-membership`。分入口解决的是**编译单元**的隔离，不是依赖树的隔离。
- 三个入口的文档要各写一遍，`kit_io.dart` / `kit_ui.dart` 的头部注释都重复了同一段理由。

**什么时候该推翻这个决定**

如果底座将来要支持一个「既没有 Flutter 也没有 `dart:io`」的宿主（纯 Dart CLI、Serverless），
而 `kit` 包的 Flutter 依赖成为障碍，那就该把纯逻辑层**拆成独立的包**（如 `kit_core`），
而不是继续在一个包里靠入口躲。此时下游改 import 路径的成本，就是当年避免拆包所省下的成本。

## 备选方案与为什么不选

| 方案 | 为什么不选 |
|---|---|
| 单入口 + `dart:io` 直接 import | Web 直接编不过；为了一个平台牺牲另外两个端 |
| 单入口 + 条件导入（`if (dart.library.io)`） | 条件导入能解决 `dart:io` 与 stub 之分，但解决不了 Flutter —— `package:flutter` 是编译期包依赖，import 了就是进了编译单元 |
| expect/actual 式的平台接口层 | 明确不做（见 `rules/KIT-NOTES.md` 〇.m，用户拍板）：平台能力归 app 层，底座不替每个平台维护一份实现 |
| 拆成三个独立包（`kit_core` / `kit_io` / `kit_ui`） | 依赖边界确实更硬，但 import 路径从一条变三条，下游改一处要动全部文件；同一件事的名字分裂成三个，认知负担高于收益 |
| 把文件实现下沉到 app 层 | 移动 / 桌面端开箱即用的文件存储没了，每个下游都要重写一遍，属于把底座的活推给下游 |
