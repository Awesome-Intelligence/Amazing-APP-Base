# 分工门禁 —— 底座与应用层的边界怎么守

> 一句话：**通用能力进底座，业务进应用层；应用层只用底座公开入口，底座不写业务词、不反依赖 app。**
> 机制分三层：结构隔离（目录布局）+ 机器门禁（本页的 `layer_guard` + 既有门禁）+ 规范回流（本页第二、四节）。

---

## 一、职责分工

| 层 | 位置 | 放什么 | 不许做什么 |
|---|---|---|---|
| 底座 | `kit/`、`kit-agent/`、`kit-membership/` | 所有 app 共用的机制、组件、数据层、门禁脚本 | 不许写具体 app 名 / 业务词；不许反向依赖 `apps/*`；不许藏着只有某个 app 才认的默认值（历史豁免见第六节） |
| 应用层 | `apps/<name>/`（业务放 `lib/`，测试放 `test/`） | 自己的业务模型、页面、skill、平台能力接线 | 不许直接 import 底座内部实现文件（`package:kit/src/...`）；只能用公开入口 |
| 示例 | `apps/demo/` | 底座的活文档（机制的实际用法） | 同应用层；示例自己的业务可以随便写 |
| 下游 fork | `apps/<你的 app>/` + `scripts/checks/<你的门禁>.sh` | 自己的业务和自己的门禁 | 不许改底座路径（`scripts/check-base-unchanged.sh` 的 `PROTECTED_PATHS` 会拦）；通用能力要回上游 |

判断一个能力该不该进底座，先过 [`PRODUCT-SHELL.md`](PRODUCT-SHELL.md) 第二节的三条准入判据：**所有 app 都要吗、与业务无关吗、能剥成纯 Dart 或通用组件吗**。三条全过才进底座。

---

## 二、回流规则：通用需求先回底座，再同步下游

| 场景 | 怎么做 |
|---|---|
| 需求**所有 app 都要**（或至少多个下游会撞上） | **先回上游底座**：在上游仓库改 `kit/` 等底座路径 + 写测试 + 写文档 → 提 PR / 合并 → 下游 `git pull upstream main` 同步，**不要在 fork 里打补丁** |
| 需求**只对一个 app 成立** | 留在 `apps/<name>/`；即使代码看起来通用也不进底座（判据 1 不过） |
| 下游发现底座少一个能力 | 回上游提 PR；临时绕路也只能写在 `apps/<name>/`，同步时把绕路代码删掉 |
| 下游想加自己的检查 | 放 `scripts/checks/<名字>.sh`（这块刻意不锁，上游 `git pull` 不会冲掉） |
| 上游修 bug / 新增组件 | 下游 `git pull upstream main` 即可同时受益；不需要各自再改一遍底座 |

**为什么不许下游改底座**：改了 `kit/` 等路径，下次 pull 必冲突；冲突时默认解掉继续用，底座就分叉了，更新链就断了。完整理由见 [`adr/ADR-0018-fork-add-only-never-modify-base.md`](adr/ADR-0018-fork-add-only-never-modify-base.md)。

### 回流步骤（上游视角）

1. 确认需求过三条准入判据（见上）。
2. 在 `kit/` / `kit-agent/` / `kit-membership/` 实现，补测试。
3. `bash scripts/ci.sh all` 全绿（含本页的分工门禁）。
4. 更新 `CHANGELOG.md`；公开 API 破坏性改名写迁移说明。
5. 在 `apps/demo/` 实证一遍（demo 是底座的活文档）。
6. 合并后下游执行同步：

```bash
git fetch upstream
git merge upstream/main        # 或 git pull upstream main；应零冲突
git submodule update --init --recursive
bash scripts/ci.sh all
```

### 「同步零冲突 = 没私改」的校验

`git pull` 零冲突是**现象**，不是**证明**（下游可能改了底座但没跟上冲突，或者改动很小没撞上）。机器证明用下面两条，**两条都过才算没私改底座**：

```bash
# 1) 底座路径保护门禁：有改动碰到底座路径就红
bash scripts/ci.sh base-guard --base upstream/main
# 期望输出：base-guard: 没有改动碰到底座路径

# 2) 显式列出相对上游改过的底座路径（应输出为空）
git diff --name-only upstream/main...HEAD -- \
  kit kit-agent kit-membership scripts/ci.sh scripts/check-base-unchanged.sh \
  scripts/verify_contract.py scripts/verify_layers.py scripts/verify_gateway.py \
  backend rules skills pubspec.yaml .gitmodules .github README.md ARCHITECTURE.md LICENSE
```

结论：**同步零冲突 + `base-guard` 通过 + 上面 `git diff` 为空 = 没有私改底座，更新链完好。**
若任一条不满足：把改动挪回 `apps/<name>/` 或 `scripts/checks/<名字>.sh`，通用部分回上游 PR。

---

## 三、源码扫描门禁（`layer_guard`）

规则实现只有一份：`scripts/checks/layer_guard.py`。入口有两个，都会跑同一份规则：

- `scripts/checks/layer_guard.sh` —— `scripts/ci.sh verify` 自动发现执行（`ci.sh all` 的一部分）
- `kit/test/architecture/layer_guard_test.dart` —— 常规 `flutter test` 里执行（`ci.sh test` 的一部分）

单独跑 / 只读检查下游：

```bash
bash scripts/checks/layer_guard.sh
python3 scripts/checks/layer_guard.py
python3 scripts/checks/layer_guard.py --root /path/to/DayDayUP   # 不改对方仓库
```

### 规则清单（分工 R1–R3 + 主题 R4 + UI 范式 R5–R9 + 文案 R10 + 外壳导航接线 R11）

| 规则 | 扫什么 | 违规（红） | 通过条件 |
|---|---|---|---|
| **R1 应用层只用公开入口** | `apps/*` 下所有 `.dart`（`lib/`、`test/` 等）的 `import` / `export` / `part` 指令 | 出现 `package:kit/src/...`、`package:kit_agent/src/...`、`package:kit_membership/src/...` 或其他非公开入口；或相对路径逃逸到 `kit/` / `kit-agent/` / `kit-membership/` | 只能用公开入口：`package:kit/kit.dart`、`kit_io.dart`、`kit_ui.dart`、`kit_billing.dart`；`package:kit_agent/kit_agent.dart`；`package:kit_membership/membership.dart` |
| **R2 底座不写具体 app 名 / 业务词** | `kit/lib`、`kit-agent/lib`、`kit-membership/lib` 的代码与字符串字面量（**先去掉注释**，注释里的出处/反例不算） | 出现具体 app 名：`DayDayUp`（含 `daydayup` / `day_day_up` 等变体）、`Trace`；业务词：`待办`、`提醒`、`清单`（`版本清单` 是 update manifest 通用译名，规则本身放行）、`笔记`、`todo` | 命中词表即失败；可在 `EXEMPTIONS` 里按「文件 + 行正则 + 理由」做精确豁免 |
| **R3 底座不反依赖 app** | `kit/`、`kit-agent/`、`kit-membership/` 的 `lib` + `test` + `pubspec.yaml` | 底座 `import` / `export` 了 `apps/*` 的包名；相对路径逃逸到 `apps/`；`pubspec.yaml` 的 `path` 依赖指向 `apps/...` | 无任何指向 `apps/*` 的依赖 |
| **R4 下游不得自定义主题** | `apps/*/lib` 下所有 `.dart`（去注释后逐行；只扫 `lib`，不扫测试） | `theme-custom-tokens`：`ThemeTokens(` / `themeTokens(` / `ColorScheme(`（含 `.fromSeed` 等工厂）/ `ExtendedColors(` / `ColorSchemeExtras(` / `KitShapes(` / 继承实现 `ThemeTokens`（自定义 tokens、品牌色板）；`theme-bypass`：`ThemeData(`（含 `.from/.light/.dark`）/ `kitThemeData(` / `tokensFor(` / `swissThemeTokens(` / `eInkThemeTokens(` / `ios26ThemeTokens(` / `Theme.of(context).copyWith(`；`theme-style`：`themeStyle: null`、空 `themeStyles: {}`、自造 `ThemeStyle` 类/枚举 | 下游只在入口声明 `ThemeOptions(themeStyles: {...})` 选底座风格与开关，经 `KitApp` / `KitAppShell` / `AppTheme` 落地；`Theme.of(context)` / `KitTheme.of(context)` 读取与 tokens 公开字段布局不算违规（只拦定义主题，不拦使用主题）；例外逐文件登记白名单并写明理由 |
| **R5 Material 原语须标豁免** | `apps/*/lib` 下 `.dart`（去注释后逐行；只扫 `lib`，不扫测试） | 直接使用 Material 原语（按钮 `FilledButton`/`ElevatedButton`/`OutlinedButton`/`TextButton`、`Card`、`TextField`/`TextFormField`、`AlertDialog`/`Dialog`、`DropdownButton`/`DropdownButtonFormField`、`AppBar`、`LinearProgressIndicator`/`CircularProgressIndicator`、`SnackBar`/`ScaffoldMessenger`/`showSnackBar`、`ListTile`、`Switch`/`Checkbox`/`Radio`/`Slider`、`PopupMenu*`/`CheckedPopupMenuItem`、`FloatingActionButton`、`ChoiceChip`、`showDialog`/`showTimePicker`/`showDatePicker`/`showModalBottomSheet`），且同一行 / 上一行 / 下一行没有带理由的 `// ui:allow-raw: <理由>` | 优先用 `kit_ui` 封装；确需直接用的（系统 picker 等）写 `// ui:allow-raw: 理由` 并在本节豁免表登记；空理由不算豁免 |
| **R6 整页底色只许既定 token** | `kit/lib` + `apps/*/lib` 的 `Scaffold` / `KitListScreen` / `KitFormScreen` / `SettingsScreen` / `KitAdaptiveShell` 的 `backgroundColor:`（`apps` 还扫 `ColoredBox(color:)`） | 底色表达式只许 `Colors.transparent`、`tokens.extras.background`、`tokens.colorScheme.surface`（或 `null` / 透传参数）；出现 `Color(0x...)`、`Color.from*`、`Ios26Colors.*`、其它 `Colors.*`、其它 `tokens.*` 即失败 | 页面统一透明或走主题底色（由外壳 `LiquidGlassBackdrop` / `PaperTexture` / 主题 `extras.background` 铺底），不写死整页颜色 |
| **R7 已删除 token 不许复活** | `kit/lib`、`kit-agent/lib`、`kit-membership/lib`、`apps/*/lib` 的代码（去注释；不扫注释与文档） | 出现已移除的 `Mono` / `Notion` / `MacOS` 类与 `*ThemeTokens` / `*TextTheme` / `*Extended` / `KitShapes.notion|macOS` / `KitSpacing.mono|notion|macOS` / `ThemeStyle.mono|notion|macOS` | 预设只保留 `swiss` / `eInk` / `ios26`；通用标签色用 `lightTagColors` / `darkTagColors`，M3 圆角/间距用 `KitShapes.m3` / `KitSpacing.m3` |
| **R8 下游不自画图标** | `apps/*/lib` 下 `.dart`（去注释后逐行） | 构造 `IconData(`；同一行 / 上一行 / 下一行没有带理由的 `// ui:allow-raw: <理由>` | 图标只从底座选名：`KitSymbols` + `KitIcon` / `Icon(themedIcon(context, Icons.xxx))`（iOS 26 自动走打包 SF Symbols，其它主题走变体）；确需例外标 `// ui:allow-raw: 理由` |
| **R9 下游不自调表面颜色** | `apps/*/lib` 下 `.dart` 的 `Container` / `ColoredBox` / `Material` / `DecoratedBox` / `BoxDecoration` 的 `color:` 表达式（去注释；用括号配平解析） | 表达式里直接出现 `Color(...)` / `Colors.xxx`（`Colors.transparent` 与 `widget.xxx` 透传放行），且无 `// ui:allow-raw: 理由` | 表面颜色只读 `tokens.ios26Surfaces` / `tokens.colorScheme` 等 token，用 `SurfacePanel` / `GroupedSection` / `HairlineSeparator` / `QuoteIndent` / `GlassFloatingBar`；确需插画/示例例外标 `// ui:allow-raw: 理由` |
| **R10 下游不硬编码中文文案** | `apps/*/lib` 下 `.dart` 的字符串字面量（跳过 `//` 与 `/* */` 注释、raw/三引号字符串按 Dart 语法解析；`lib/i18n/` 下的 app strings 定义目录不算） | 字符串字面量含汉字（U+3400–U+9FFF），且不在日志（`KitLog.*` / `debugPrint` / `print` / `developer.log`）、断言（`assert`）、异常构造（`*Exception` / `*Error` / `FlutterError`）里、没有 `// i18n:allow: 理由`、也不在白名单 `scripts/checks/i18n-guard-whitelist.tsv` 内 → `hardcoded-zh` | 界面文案走 app 自己的 `AppStrings` 类族（`AppStringsScope.of<T>(context)`，见 `docs/I18N.md`）；存量按文件登记白名单，带 `max=N` 冻结命中行数，超过（新增硬编码）即失败；`--i18n-inventory` 可导出现有清单 |
| **R11 外壳导航接线提示** | `apps/*/lib` 下 `.dart`（去注释后按 app 聚合） | 用了主题层 `KitAppShell(`，却在整个 app 的 `lib/` 里找不到任何导航层入口（`KitShell` / `KitAdaptiveShell` / `KitShellRoute` / `KitShellNavigationView`）→ `shell-missing-navigation` | 统一入口 `KitShell(..., navigation: KitShellNavigation(...))` 一次声明主题 + 导航；旧两层 `KitAppShell` + `KitAdaptiveShell` / `KitShellRoute` 仍兼容。默认 **warn**（输出提示、退出码 0）；`LAYER_GUARD_SHELL_MODE=error` 或 `--shell-mode error` 升级为失败，`off` 关闭；见 `docs/UNIFIED-SHELL.md` |

> R10 为什么豁免日志 / 断言 / 异常：这些是开发期文本（用户界面看不到），翻译它们收益低、还会把 `catch` 里的排障信息弄成多语言。测试代码放 `test/`（不扫 `lib/`）或写 `// i18n:allow: 测试夹具`。

> R2 为什么只扫代码不扫注释：注释里有「移植自 iOS 版 Trace 的设计」「底座不规定是提醒/清单/笔记」这类出处与反例说明，它们是文档而不是产品词汇；真正会污染下游的是标识符、默认值和界面字符串。测试夹具（如 `trace://` 样例）同理不在 R2 扫描范围（只扫各包 `lib/`）。

### 误报处理：修规则，不关门禁

- **不许**用 `exit 0` / 跳过整条规则 / 注释掉检查来「修」误报。
- 先问是不是规则写得太宽：把误报收窄成更精确的匹配（例如 `todo` 用大小写显式字符类，避免命中 `toDouble`；`清单` 用负向后行放行 `版本清单`）。
- 确实是合法存量（如历史公开 API 默认值）：在 `scripts/checks/layer_guard.py` 的 `EXEMPTIONS` 加一条**精确到文件 + 行正则**的豁免，写清 `reason`，并同步更新本页第六节的豁免表。不得用整文件 / 整目录豁免掩盖新泄漏。
- 新增具体 app 名或业务词：改 `APP_NAME_PATTERNS` / `BUSINESS_WORD_PATTERNS`，并在本页规则表写清楚。

### 豁免清单

| 位置 | 匹配 | 规则 | 理由 |
|---|---|---|---|
| `kit/lib/src/deeplink/app_deep_link.dart` | 行内含 `scheme = 'trace'` | R2（app 名 Trace） | `AppDeepLink` 的历史默认 scheme 是公开 API 默认值；改动会破坏现有深链与下游配置，属兼容豁免。新代码不得再用 `trace`；将来要改默认值按破坏性变更写 `CHANGELOG.md` 并给迁移说明 |

> 规则本身放行的字面词：`版本清单`（update manifest 的通用译名，不是业务「清单」）。这是正则 `(?<!版本)清单` 的一部分，不是逐文件豁免。

### 主题门禁（R4）白名单

主题规则（R4）的例外**不在** `EXEMPTIONS` 里写死，而是逐文件登记在
`scripts/checks/theme-guard-whitelist.tsv`（**默认无白名单**）：

- 格式：`仓库相对路径<TAB>规则id（theme-custom-tokens / theme-bypass / theme-style，逗号分隔或 *）<TAB>理由`
- 缺理由、未知规则 id 直接判门禁失败；按文件 + 规则 id 放行（放行了 `theme-bypass` 仍拦该文件里的自定义 tokens）
- 新条目必须同步到本页下表；**不得整目录豁免、不得为某个 app 放宽规则本身**
- 下游 fork 不要复制底座 demo 的条目（DayGet 等下游应为 0 条白名单）

| 文件 | 放行规则 | 理由 |
|---|---|---|
| `apps/demo/lib/theme/ios26_app_shell.dart` | `theme-bypass` | demo 是底座活文档：同一外壳里切换 Swiss/E-Ink/iOS26 全部底座预设并铺流光壁纸/纸纹；只调用底座预设 `tokensFor` / `ios26ThemeTokens` 与 `kitThemeData` 并套 `ThemeOptions`，不定义任何自定义 tokens |
| `apps/demo/lib/theme/ios26_theme.dart` | `theme-bypass` | demo 保留的历史兼容别名/委托入口（`ios26Tokens` → 底座 `ios26ThemeTokens`），仅转调底座预设，不定义自定义 tokens |

### UI 范式门禁（R5–R9）与 `// ui:allow-raw` 豁免

- R5 的豁免不另设白名单文件：在违规行同一行 / 上一行 / 下一行写
  `// ui:allow-raw: <理由>` 即可（`dart format` 可能把行尾注释换到下一行）。
  空理由或只写 `// ui:allow-raw` 不算豁免，门禁会明确报“必须写明理由”。
- 当前 `apps/demo` 已登记的 `// ui:allow-raw` 豁免集中在：
  `capture/capture_preview_dialog.dart`（捕获预览复合弹窗）、`todo/todo_chat_page.dart`
  （非 iOS 同意弹窗、提醒三选一弹窗、系统日期/时间 picker、工具审批裸 `Dialog` 容器、
  输入栏 16pt 内联转圈）、`reminder_page.dart`（系统时间 picker、`ListTile` 时间行、
  非 iOS `AppBar`）、`map/map_page.dart`（地图页 `AppBar` / small FAB / `ChoiceChip`）、
  `templates/templates_page.dart`（需要勾选态的视图切换菜单）、
  `onboarding/demo_onboarding.dart`（欢迎页 App 图标插画底，非界面表面；R9）。
- 新代码优先用 `kit_ui` 封装；新增 `// ui:allow-raw` 要在评审时说明为什么现有组件覆盖不了。
- R6 / R7 无豁免：确需新页面底色 token 走 `ThemeTokens` 公开字段并更新本文件；
  已删除预设要恢复按破坏性变更回 `CHANGELOG.md`，不能偷偷复活。
- R8 / R9 与 R5 同一套 `// ui:allow-raw: <理由>` 行级豁免（空理由不算）；下游新增例外
  优先用底座组件而不是豁免。

### 文案门禁（R10）与 `// i18n:allow` / 白名单

- 存量登记：`scripts/checks/i18n-guard-whitelist.tsv`
  - 格式：`仓库相对路径<TAB>规则id（hardcoded-zh，或 *）<TAB>理由[<TAB>max=存量命中行数]`
  - `max=N` 冻结该文件当前命中行数：**新增一行硬编码中文就超过基线、门禁失败**；
    迁移完一个文件就删掉对应行（只减不增）。缺理由 / 未知规则 id / 非法第四列直接失败。
  - 单行临时例外：同一行 / 上一行 / 下一行写 `// i18n:allow: <理由>`（空理由不算）。
  - 导出现有清单：`python3 scripts/checks/layer_guard.py --i18n-inventory`。
  - 下游 fork 不要复制底座 demo 的条目；自己按自己的迁移清单登记。
- 当前 `apps/demo` 存量（2026-12-29 盘点：27 个文件 / 565 行；样板页 `catalog/catalog_page.dart`
  已迁移并清零，不在表内）：

| 文件（`apps/demo/lib/` 下） | 存量行数 | 批次 / 备注 |
|---|---|---|
| `gallery/gallery_page.dart` | 132 | 批次 1（组件目录） |
| `dev/dev_tools_page.dart` | 63 | 批次 2（设置 / 开发者工具） |
| `showcase/showcase_page.dart` | 42 | 批次 1（示例页） |
| `capture/todo_capture_parser.dart` | 40 | 批次 4（解析关键词，非界面展示） |
| `templates/templates_page.dart` | 27 | 批次 1（页面模板示例） |
| `onboarding/demo_onboarding.dart` | 26 | 批次 2（首次引导） |
| `showcase/rich_demo_page.dart` | 25 | 批次 1（示例页） |
| `todo/todo_chat_page.dart` | 23 | 批次 3（待办 / 对话） |
| `settings/demo_settings_page.dart` | 21 | 批次 1（设置页） |
| `demo_billing.dart` | 19 | 批次 4（假商店商品文案） |
| `membership/upgrade_flow.dart` | 19 | 批次 2（会员 / 升级流程） |
| `capture/capture_preview_dialog.dart` | 13 | 批次 3（捕获 / 待办） |
| `todo/todo_panel.dart` | 13 | 批次 3（待办 / 对话） |
| `notifications/notification_permission_card.dart` | 12 | 批次 2（通知权限） |
| `todo/todo_store.dart` | 12 | 批次 3（待办数据示例） |
| `platform/reminder_service.dart` | 11 | 批次 4（提醒服务文案） |
| `gallery/gallery_feedback_section.dart` | 10 | 批次 1（组件目录） |
| `reminder/reminder_page.dart` | 10 | 批次 2（提醒页） |
| `map/map_page.dart` | 9 | 批次 5（地图页） |
| `todo/todo_skill.dart` | 9 | 批次 3（待办 skill 提示词 / 工具描述） |
| `platform/local_notification_gateway.dart` | 8 | 批次 4（平台通知示例渠道） |
| `map/map_model.dart` | 6 | 批次 5（地图示例数据） |
| `notifications/notification_page.dart` | 3 | 批次 2（通知） |
| `platform/notification_service.dart` | 2 | 批次 4（通知服务文案） |
| `platform/push_service.dart` | 2 | 批次 4（推送服务文案） |
| `main.dart` | 1 | 批次 1（app 标题） |

---

## 四、现有守卫覆盖盘点与缺口

> 本仓库里没有名为 `base-guard` 的 Dart 测试；「base-guard」指 `scripts/check-base-unchanged.sh` 及其 workflow。下面的盘点把既有脚本、自动发现门禁和测试放在一起看。

### 已有覆盖

| 门禁 | 位置 | 查什么 | 覆盖范围 |
|---|---|---|---|
| **base-guard 路径保护** | `scripts/check-base-unchanged.sh` + `.github/workflows/base-guard.yml` + `ci.sh base-guard` | 改动是否落在 `PROTECTED_PATHS`（`kit/`、`kit-agent/`、`kit-membership/`、`scripts/ci.sh`、`verify_*.py`、`backend/`、`rules/`、`skills/`、根 `pubspec.yaml`、`.gitmodules`、`.github/`、`README.md`、`ARCHITECTURE.md`、`LICENSE`） | PR（`pull_request_target`）+ 本地工作区；子模块指针移动作豁免；**只看路径，不看文件内容**；**不在 `ci.sh all` 里**（上游改底座是正常的） |
| **分层反依赖（脚本）** | `scripts/verify_layers.py`（`ci.sh verify` 调用） | 底座 `pubspec.yaml` 的 `path:` 依赖是否指向 `apps/`；底座 `lib/` 的 `import/export 'package:<app名>/'` | 只扫 `lib/` 和 `package:` 形式；**不扫 `test/`、不扫相对路径、不扫 `part`、不扫应用层 import 底座内部** |
| **公开入口对齐** | `scripts/checks/verify_exports.py`（`ci.sh verify` 调用） | `kit` / `kit-agent` 的 `lib/src/**` 是否都被公开入口 export，export 路径是否存在 | 保证「公开导出清单」完整；**不拦应用层绕过入口直接 import `src/`** |
| **自定义门禁发现** | `scripts/ci.sh verify` 自动跑 `scripts/checks/*.sh` | 密钥、文件行数、子模块非空等 | 之前没有任何 `.sh` 扫源码分工边界 |
| **常规测试** | `ci.sh test` 逐包 `flutter test` / `dart test` | 功能单测 | 之前没有架构/边界类测试 |

### 本次补齐的缺口

| 缺口 | 之前的状态 | 现在 |
|---|---|---|
| 应用层 import 底座内部实现 | 无任何检查；`verify_exports.py` 只管导出有没有漏，不拦 `package:kit/src/...` | R1（`layer_guard`）：`apps/*` 所有 Dart 文件只许公开入口，相对路径逃逸也拦 |
| 底座源码出现具体 app 名 / 业务词 | 无检查（只有文档纪律） | R2（`layer_guard`）：扫底座 `lib/` 代码与字符串，命中词表即红；精确豁免需理由 |
| 底座反依赖 app 的边角 | 只查 `lib/` 的 `package:` 导入和 pubspec `path:` | R3（`layer_guard`）：`lib` + `test` + `part` + 相对路径 + pubspec 全覆盖 |
| 门禁在常规测试里跑 | 只有 `ci.sh verify` 跑脚本 | `kit/test/architecture/layer_guard_test.dart` 在 `flutter test` 里跑同一脚本；删脚本会让测试红 |
| 分工与回流规则成文 | 散在 `PRODUCT-SHELL.md` / `ADR-0018` / `CONTRIBUTING.md` | 本页集中写明分工、回流、同步零冲突校验、门禁规则与豁免 |

### 仍不在本门禁范围（刻意划界）

- **纯 Dart 层禁 Flutter / `kit.dart` 禁 `dart:io`**：属编译期硬约束（Web 构建 + analyze 发现），不归本源码扫描。
- **业务文案是否该进 `KitStrings` / `AppStrings`**：归哪一层需要人判断，靠 `PRODUCT-SHELL.md` 评审；R2 只做词表级兜底，R10 只拦「硬编码中文」这一种形态（文案放错类不归机器管）。
- **base-guard 的 `PROTECTED_PATHS` 与文档清单漂移**：脚本仍是唯一真相，改清单时同步 `CONTRIBUTING.md`。
- **`scripts/checks/` 刻意不锁**：下游可以在那里放自己的门禁；底座自带的 `layer_guard.py` 被删除时，`kit/` 里的 Dart 测试会兜底报警。

---

## 五、相关文档

| 文档 | 讲什么 |
|---|---|
| [`PRODUCT-SHELL.md`](PRODUCT-SHELL.md) | 三条准入判据 + 业务词纪律 |
| [`adr/ADR-0018-fork-add-only-never-modify-base.md`](adr/ADR-0018-fork-add-only-never-modify-base.md) | 为什么下游只能新增、不许改底座 |
| [`adr/ADR-0014-base-guard-pull-request-target.md`](adr/ADR-0014-base-guard-pull-request-target.md) | base-guard 的触发方式与防绕过 |
| [`../CONTRIBUTING.md`](../CONTRIBUTING.md) | 门禁怎么跑、破坏性变更怎么写 |
| [`../ARCHITECTURE.md`](../ARCHITECTURE.md) | 依赖方向与分层结构 |
