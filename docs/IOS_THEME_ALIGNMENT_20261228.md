# iOS 主题对齐最新规范（iOS 27 / Liquid Glass，2026-12-28）

> 本文记录对底座 `kit` 主题/组件与 `apps/demo` 在 iOS 上的逐项审计、差距清单、
> 本轮落地改动、未做的大改评估与验证结果。多数 iOS 26/27 能力已在 2026-12-25 ~
> 12-27 的前四轮落地，本轮重点是补齐审计中剩余的**必须改**项（数字截断、
> Reduce Transparency 不透明回退与系统接线、Bold Text、Dynamic Type 200%、
> SF Symbols 随文字缩放、功能层浮动主按钮玻璃化）。

---

## 一、规范基线摘要（2026-12-28 核查）

- 当前最新 iOS 27（27.3.1，2026-12-21）；Liquid Glass（iOS 26 引入、27 精修）是
  强制基线；iOS 27 SDK 构建时忽略 `UIDesignRequiresCompatibility`。
- **两层模型**：内容层不透明、标准材质；功能层（导航栏/标签栏/工具栏/浮动控件）
  才用 Liquid Glass 浮在内容之上；**玻璃绝不用于内容层**（列表/卡片/单元格），
  不叠玻璃（glass-on-glass）。
- **标签栏/导航栏**：内嵌浮动胶囊（距边约 21pt），内容从其下滚动，滚动可收缩；
  搜索可独立成岛；大标题 34pt 滚动收为 17pt semibold；内容滚到玻璃栏下有
  scroll edge effect（HIG 2026-06-08：优先 automatic 样式）。
- **iOS 27 透明度滑杆**（ultraclear ↔ fully tinted）全区间可读，不能依赖透视；
  Reduce Transparency / Increase Contrast 仍须独立适配。
- **铬层单色为主**，每屏至多一个主操作色（涂在控件背景）；同心圆角。
- **触控目标 44×44pt**（绝对最小 28×28，命中区仍应 44）；带边框控件周围约 12pt 间距。
- **字体**：Body 17pt、最小 11pt、Large Title 34pt；Dynamic Type 支持至 AX5，
  至少 200% 放大不截断不重叠。
- **对比度**：≤17pt 文字 4.5:1，≥18pt 或粗体 3:1，深浅双模式均查；自定义色提供
  light / dark / Increase Contrast 值。
- **无障碍**：Reduce Motion（大位移/缩放/视差换淡入）、Reduce Transparency、
  Increase Contrast、Bold Text、Differentiate Without Color；VoiceOver 每控件有标签。
- **安全区**：状态栏/灵动岛/Home 指示条/圆角；内容延伸到边缘、从浮动栏下穿过。
- **SF Symbols 风格图标随文字缩放**；App 图标分层（default/dark/clear/tinted）。
- **Flutter 现状**：SDK 内 Material/Cupertino 已拆为 `material_ui` / `cupertino_ui`
  独立包（本仓库已迁移）；真 Liquid Glass 需原生 UIKit/SwiftUI 嵌入或第三方包，
  Dart 自绘只能近似。

---

## 二、审计结论

- 前四轮已落地：两层模型/glass-on-glass 防护、`LiquidGlass` 变体与三档着色、
  34→17 大标题收起、`ScrollEdgeEffect`、浮动胶囊标签栏、同心圆角、四态系统色
  （浅/深 × 默认/增强对比度）、44pt 热区、Reduce Motion 弹簧档位、语音朗读语义、
  安全区、内容层去玻璃、`material_ui`/`cupertino_ui` 迁移。
- 本轮审计发现的缺口（已修）：见下面「必须改」1–6 与「建议改」。
- 仍未做的较大改动：见第五节「未做大改清单」。

---

## 三、差距清单

### 3.1 必须改（本轮已修）

| # | 文件位置 | 审计时现状 | 规范要求 | 改法（已落地） |
|---|---|---|---|---|
| 1 | `kit/lib/src/ui/components/stats.dart` | iOS 26 的 `StatItem` 用 20pt `titleLarge` + `TextOverflow.ellipsis`，3 列横排下长金额直接显示 `¥866...` / `¥11,5...`（见 `before-showcase.png`）；200% 放大后必然截断 | 关键信息优先；至少 200% 不截断不重叠 | 值改用 17pt semibold + `FittedBox(scaleDown)` 兜底不出现省略号；`StatsCard` 在文字放大（`scale(17) > 23`，约 >1.35×）时改为纵向单列，200% 时每条占满整行 |
| 2 | `kit/lib/src/ui/components/liquid_glass.dart`、`vibrancy_backdrop.dart`、`scroll_edge_effect.dart` | Reduce Transparency 回退仍是 0.94 / 0.92 / 0.96 半透明底；`ScrollEdgeEffect` 栏缘 0.95 | Reduce Transparency 下玻璃改**不透明**标准材质，不依赖透视 | `LiquidGlass._buildSolidBody` 回退 alpha 固定 1.0；`VibrancyBackdrop` 不透明底色；`ScrollEdgeEffect` 栏缘用不透明底色（1.0）再渐隐；均跳过 `BackdropFilter` |
| 3 | `apps/demo/ios/Runner/AppDelegate.swift`、`apps/demo/lib/platform/accessibility_monitor.dart`、`apps/demo/lib/main.dart`、`apps/demo/lib/theme/ios26_app_shell.dart` | Flutter `MediaQuery` 无 Reduce Transparency 字段，demo 的 `Ios26AppShell.reduceTransparency` 从未被赋值，系统开关不生效 | 系统 Reduce Transparency 须实际联动 | 新增原生通道 `demo/accessibility` 读 `UIAccessibility.isReduceTransparencyEnabled`；Dart 侧 `AccessibilityMonitor` 启动/回前台刷新；`DemoApp` 用 `ListenableBuilder` 传给 `Ios26AppShell.reduceTransparency`；`KitApp` 也补齐 `reduceTransparency` 参数 |
| 4 | `kit/lib/src/theme/typography_tokens.dart`、`theme_tokens.dart`、`kit_theme.dart`、`app_theme.dart`、`kit_app_shell.dart`、demo `ios26_app_shell.dart` 及各组件显式 `fontWeight` | 全仓未读取 `MediaQuery.boldText`；Bold Text 不生效 | 适配系统 Bold Text | 新增 `ios26BoldTextTheme`（w400→600、w500→600、w600→700、w700→800，并同步可变字体 `wght` 轴，保留 `opsz`）；`tokensFor` / `ios26ThemeTokens` 新增 `boldText` 参数；`KitAppShell` / `AppTheme` / `Ios26KitThemeScope` / demo `Ios26AppShell` 读取 `MediaQuery.boldText` 并同步 `KitTheme` + `Theme`；组件显式字重改走 `accessibleFontWeight`（不改其它主题既有字重） |
| 5 | `kit/lib/src/theme/app_theme.dart`、`header.dart`、`bottom_navigation.dart`、`buttons.dart`、`search_bar.dart`、`text_fields.dart`、`chips.dart`、`cards.dart`、`settings_rows.dart`、`list_items.dart`、各显式尺寸组件 | Flutter `Icon` 默认不随文字缩放；标签栏 64pt/标签图标槽 28×25、Header 44pt 圆钮/按钮、Primary/Secondary 按钮 50pt 定高、搜索框 44pt 定高、筛选胶囊 32pt 定高、`CardTitle` 尾部内容无约束——200% 会裁切或溢出（`CardTitle` 实测溢出 202px） | Dynamic Type 至少 200% 不截断不重叠；SF Symbols 随文字缩放 | `kitThemeData` 的 iOS 26 `iconTheme` 开启 `applyTextScaling: true`；固定尺寸色块徽章/发送圆钮/设置图标显式 `applyTextScaling: false` 避免撑爆；Header 嵌套 `IconTheme` 补 `applyTextScaling: true`；标签栏胶囊按文字/图标高度增长、图标槽动态；Header 圆形按钮与 prominent/文字操作改最小高 44 随文字长高；按钮改 `minHeight`；搜索框/筛选胶囊改 `minHeight`；`CardTitle` 尾部最宽 50% 自动换行；`StatsCard` 见 #1 |
| 6 | `kit/lib/src/ui/components/buttons.dart`、`apps/demo/lib/showcase/showcase_page.dart`、`templates/templates_page.dart` | demo 的 `FloatingActionButton` 是 M3 蓝色实心贴纸（`before-showcase.png` / `before-templates.png`），浮动主操作属功能层却未用玻璃 | 功能层浮动控件使用 Liquid Glass | 新增 `KitFloatingActionButton`：iOS 26 渲染 Glass prominent 胶囊/圆球（系统蓝染色 + 镜面折射边 + 环境投影，最小 56、随 Dynamic Type 放大、减动效/减少明亮效果沿用 `LiquidGlass` 规则），其它主题原样回退 M3 `FloatingActionButton`；demo 示例页与模板页改用 |

### 3.2 建议改（本轮评估/部分落地）

| 项 | 文件位置 | 现状 / 处理 |
|---|---|---|
| 标签栏胶囊最小化高度与 Dynamic Type 联动 | `kit/lib/src/ui/components/bottom_navigation.dart` | 已随 #5 处理（`minimized` 时高度 54 起，按图标缩放增长） |
| 搜索框取消按钮 / 文本动作 / 表单小标题等显式字重跟随 Bold Text | `search_bar.dart`、`form_screen.dart`、`settings_screen.dart`、`dropdowns.dart`、`dialogs.dart`、`ios26_alert.dart`、`tool_approval_card.dart`、`action_toast.dart`、`update_banner.dart`、`offline_banner.dart`、`empty_state.dart`、`upgrade_sheet.dart`、`feature_intro_sheet.dart`、`onboarding_flow.dart`、demo 页面 | 已改走 `accessibleFontWeight` / `themedFontWeight`；品牌页脚 `brand_footer.dart` 按「不改已定设计」保持原样 |
| 图标固定徽章不随文字放大 | `settings_rows.dart`（29pt 设置徽章）、`text_fields.dart`（32pt 发送圆钮） | 有意保留固定视觉尺寸并显式 `applyTextScaling: false`，避免撑爆方形/圆形色块；文字仍随 Dynamic Type 放大 |
| 地图页浮动圆钮（放大/缩小/定位/卫星） | `apps/demo/lib/map/map_page.dart` | 该文件属于工作区既有未提交改动，本轮不触碰；其 `FloatingActionButton.small` 尚未换 `KitFloatingActionButton`，留待后续 |
| demo 默认主题 | `kit/lib/src/settings/app_settings.dart`（默认 `ThemeStyle.swiss`） | 未改默认值（避免影响现有用户与测试）；是否在 iOS 上默认选 `ios26` 属产品决策，待拍板 |
| `LiquidGlassBackdrop` 底层渐变 | `liquid_glass.dart` | 现状是不透明微冷灰渐变（内容层不透明），可读性不依赖透视；保留既有真机实拍校准结果 |
| 系统 Liquid Glass 透明度滑杆读取 | `kit_theme.dart` / `theme_tokens.dart` | 已有 `LiquidGlassTintLevel`（clear/regular/tinted）与三档参数入口；iOS 未提供公开读取 API，按要求由宿主按系统偏好传入，当前 demo 未接（无公开 API 可读） |

### 3.3 不适用 / Flutter 跨端取舍

| 项 | 不适用原因 |
|---|---|
| 真 Liquid Glass 折射/透镜原生物理 | Flutter 自绘只能用模糊 + 饱和 + 镜面边近似，无法复刻 UIKit/SwiftUI 的实时折射；真实现需原生嵌入或第三方包（见第五节评估），属大改待拍板 |
| `material_ui` / `cupertino_ui` 迁移 | 本仓库已完成：`kit`/`demo` 依赖官方独立包，`grep` 全仓无 `package:flutter/material.dart` / `package:flutter/cupertino.dart` 残留；无需再迁，后续只随 Flutter 版本升级 |
| `UIDesignRequiresCompatibility` | iOS 27 SDK 构建时系统忽略；且 Flutter 自绘 UI 不依赖 UIKit 兼容开关，无需改 plist |
| 原生导航控制器/`UITabBarController` 的 automatic scroll edge 样式 | Flutter 无对应原生栏；已用 `Header` + `ScrollEdgeEffect` + `LiquidGlass` 近似 automatic 顶缘效果，未引入原生导航壳 |
| App 图标分层（default/dark/clear/tinted） | 不是技术不适用，而是**资产改动待拍板**：现有图标为白底 Flutter logo 单层 1024px，缺 dark/tinted/layered 资源；需设计确认后重出资产（见第五节） |
| 不同色盲模式下的色彩区分 | 现有组件以「颜色 + 图标/文字/形状」承载语义（如收支带箭头与正负号、状态带图标、选中态带勾选/实心），无仅靠色相传递的关键信息；`ColorDot` 色板本身是颜色选择内容 |

---

## 四、已落地改动与文件清单

### 4.1 主题与无障碍基础设施（kit）

- `kit/lib/src/theme/typography_tokens.dart`：新增 `ios26BoldTextTheme`、`boldTextFontWeight`（同步 `wght` 可变轴）。
- `kit/lib/src/theme/theme_tokens.dart`：`ThemeTokens.boldText`、`themeTokens`/`tokensFor`/`ios26ThemeTokens` 新增 `boldText`。
- `kit/lib/src/theme/kit_theme.dart`：新增 `accessibleFontWeight(context, fallback)`；`themedFontWeight` 优先响应 Bold Text。
- `kit/lib/src/theme/app_theme.dart`：`kitThemeData` 为 iOS 26 开启 `iconTheme.applyTextScaling`；`AppTheme`/`Ios26KitThemeScope` 跟随 `MediaQuery.boldText`；`KitApp` 补齐 `reduceTransparency` 参数并传到 `KitTheme`。
- `kit/lib/src/ui/shell/kit_app_shell.dart`：`tokensFor` 传 `boldText`；builder 内用解析后的 tokens 同步套 `Theme`，让 Material 控件也跟随粗体/增强对比度。

### 4.2 组件层

- `kit/lib/src/ui/components/liquid_glass.dart`：Reduce Transparency 回退实色 alpha=1.0。
- `kit/lib/src/ui/components/vibrancy_backdrop.dart`：降低透明度回退不透明底色。
- `kit/lib/src/ui/components/scroll_edge_effect.dart`：降低透明度栏缘不透明起步。
- `kit/lib/src/ui/components/stats.dart`：`StatItem` 不截断长数字；`StatsCard` 大字号纵向单列。
- `kit/lib/src/ui/components/buttons.dart`：iOS 26 按钮随 Dynamic Type 长高；新增 `KitFloatingActionButton`（玻璃浮动主操作，跨主题回退 M3 FAB）。
- `kit/lib/src/ui/components/bottom_navigation.dart`：悬浮标签栏高度/图标槽随 Dynamic Type 增长。
- `kit/lib/src/ui/components/header.dart`：工具栏图标 `applyTextScaling: true`、圆形按钮/胶囊最小高 44 随文字增长。
- `kit/lib/src/ui/components/cards.dart`：`CardTitle` 尾部约束最宽 50%，不再溢出。
- `kit/lib/src/ui/components/chips.dart`、`tag_text.dart`、`search_bar.dart`、`text_fields.dart`、`list_items.dart`、`settings_rows.dart`、`toggle_row.dart`、`ios26_alert.dart`、`dialogs.dart`、`dropdowns.dart`、`action_toast.dart`、`update_banner.dart`、`offline_banner.dart`、`empty_state.dart`：Bold Text 字重跟随 + 固定高度改最小高度/显式关闭徽章图标缩放。
- `kit/lib/src/ui/agent/tool_approval_card.dart`、`membership/upgrade_sheet.dart`、`onboarding/feature_intro_sheet.dart`、`onboarding/onboarding_flow.dart`、`settings/settings_screen.dart`、`templates/form_screen.dart`：显式字重改走 `accessibleFontWeight`。

### 4.3 demo

- `apps/demo/ios/Runner/AppDelegate.swift`：新增 `demo/accessibility` 方法通道（`isReduceTransparencyEnabled`）。
- `apps/demo/lib/platform/accessibility_monitor.dart`（新）：无障碍偏好状态机 + 平台来源抽象。
- `apps/demo/lib/main.dart`：启动/回前台刷新 `AccessibilityMonitor`，传给 `Ios26AppShell`。
- `apps/demo/lib/theme/ios26_app_shell.dart`：传入 `boldText` 解析 tokens，并用解析后的 tokens 同步 `Theme`。
- `apps/demo/lib/showcase/showcase_page.dart`、`templates/templates_page.dart`：浮动主按钮改用 `KitFloatingActionButton`。
- `apps/demo/lib/gallery/gallery_feedback_section.dart`、`todo/todo_panel.dart`：显式字重跟随 Bold Text。

### 4.4 测试

- `kit/test/theme/ios27_accessibility_dynamic_type_test.dart`（新，14 例）：Reduce Transparency 不透明回退（3）、Bold Text（4）、Dynamic Type 200% 与图标缩放（7）。
- `apps/demo/test/ios27_accessibility_dynamic_type_test.dart`（新，9 例）：无障碍通道与 `DemoApp` 接线（3）、6 个主要页面 200% 不溢出（6）。
- `apps/demo/test/support.dart`：测试辅助 `pumpDemoApp` 增加可选 `accessibility` 注入。

### 4.5 文档

- 本文件；`rules/COMPONENT_SPEC.md` §13 与 `kit/lib/kit_ui.dart` 组件清单同步。

---

## 五、未做大改清单（待拍板）

| 候选方案 | 做法 | 收益 | 代价 / 风险 | 本轮结论 |
|---|---|---|---|---|
| 第三方真 Liquid Glass 包（如 `adaptive_liquid_glass`、`adaptive_platform_ui` 一类） | 引入 pub 依赖，用其原生/自绘玻璃控件替换 `LiquidGlass` 与导航/标签栏 | 更接近原生折射/高光，省自绘维护 | 第三方维护与版本兼容风险（Flutter 3.50 / `material_ui` 拆分后的适配未知）、包体积/性能、iOS 26+ 特性在 Android/Web 需完整回退、样式与现有 token 体系（三主题 + 自定义品牌）割裂、需重新验收全部组件与测试；违反「不擅自加依赖」 | **未引入，待拍板**；若要上，建议先做 PoC 只替换浮动标签栏/工具栏，保留 `ThemeStyle` 与 token 分支 |
| 原生嵌入 UIKit/SwiftUI 控件（PlatformView / 原生导航壳 / `UITabBarController`） | 写 Swift 侧 `UINavigationController` / glass tab bar / `UIVisualEffectView` 并桥接路由 | 100% 系统材质与 automatic scroll edge | 需重写路由与页面宿主、跨平台分叉（Web/Android 维护两套）、PlatformView 性能与测试成本高、与 go_router 嵌套导航冲突、仓库现测试大量依赖 Flutter 树 | **未做，待拍板**；只建议未来单独做 tab bar 级原生嵌入选型，不做全壳重写 |
| `material_ui` / `cupertino_ui` 迁移 | 把 `package:flutter/material.dart` / `cupertino.dart` 换成官方独立包 | 跟进 Flutter 3.47+ 拆分 | 本仓库**已完成**（`kit` 依赖 `material_ui ^1.11.0`、`cupertino_ui ^1.1.7`；`demo` 依赖 `material_ui`；全仓无旧 import），无需动作 | **已完成，不适用** |
| App 图标分层（default / dark / clear / tinted） | 用 Xcode 27 Icon Composer 或 `Contents.json` appearance 补 dark/tinted 与分层图标资源 | iOS 18+/26 主屏深色/着色图标一致 | 现有资产仅白底 Flutter logo 单层 PNG；改资产需设计确认（品牌图形/配色/透明层），自动生成易破坏品牌；且 `project.pbxproj` 等 iOS 工程文件当前有既有未提交改动 | **未改资产，待拍板**；建议设计输出 SVG/分层后统一生成 |
| 平台默认主题= iOS 26 | 在 `AppSettings` 或 demo 首启时按平台设默认 `ios26` | iOS 用户开箱即符合平台规范 | 会改变现有默认（Swiss）与测试预期，属产品决策；底座应保持跨端中立 | **未改，待拍板** |
| 系统 Liquid Glass 透明度滑杆自动读取 | 读系统偏好并喂给 `KitTheme.glassTintLevel` | 跟随 iOS 27 系统设置 | iOS 未提供公开读取 API；需私有/不支持手段，审核风险；当前已提供声明式参数供宿主注入 | **未做**（保留参数入口） |

---

## 六、验证结果

> 命令均在仓库根目录对应包内执行；本次改动为跨包/改公开导出，额外跑 `bash scripts/ci.sh verify`。

- `kit`: `flutter analyze` → No issues；`flutter test` → **596 例全绿**（原 582 + 新增 14）。
- `apps/demo`: `flutter analyze` → No issues；`flutter test` → **180 例全绿**（原 171 + 新增 9）。
- Android 构建：`flutter build apk --debug`（`apps/demo`）→ 通过，产出 `build/app/outputs/flutter-apk/app-debug.apk`。
- iOS 构建：`flutter build ios --no-codesign`（`apps/demo`）→ 通过，产出 `build/ios/iphoneos/Runner.app`（24.5MB，含新增 `demo/accessibility` 原生通道 Swift 代码）。
- `bash scripts/ci.sh verify` 分项：契约动作名 / 底座无反向依赖 / 网关协议 / 公开入口 export / 文件行数 / submodules 均通过；`no-hardcoded-secrets.sh` 在本机递归扫描 `backend/node_modules` 时长时间卡住（既有脚本行为，与本次改动无关），按同一正则排除 `build/`、`.dart_tool/`、`node_modules/`、`.git/` 复扫无命中。
- iOS 模拟器截图：iPhone 18 Pro（iOS 27.2）同一设备、同一设置（iOS 26 主题 / 浅色 / 中文）截取 6 个主要页面前后对照，存 `/tmp/ios-theme-shots-20261228/`：
  - `before-showcase.png` / `after-showcase.png`（示例页：统计长数字不再截断、FAB 改玻璃胶囊）
  - `before-todo.png` / `after-todo.png`（对话页）
  - `before-catalog.png` / `after-catalog.png`（目录页）
  - `before-gallery.png` / `after-gallery.png`（组件目录）
  - `before-settings.png` / `after-settings.png`（设置页）
  - `before-templates.png` / `after-templates.png`（模板屏：FAB 改玻璃圆球）
  - 截图说明：通过临时截图入口指定路由 + 预置 `settings.json`/`onboarding.json` 截取；临时入口已删除，未进提交。
