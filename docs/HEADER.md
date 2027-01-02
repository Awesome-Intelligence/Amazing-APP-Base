# 统一页头 `KitHeader` 与磨砂玻璃

> 2027-01-02 落地：全站页头收敛为一个公共组件 `KitHeader` + 页面骨架
> `KitHeaderScaffold`；iOS 26 主题统一为「顶部透明 → 滚动后磨砂 + 分隔线」。
> 旧名 `Header` 保留为 `KitHeader` 的兼容子类（既有调用方零改动）。

## 组件

- `KitHeader`（`kit/lib/src/ui/components/kit_header.dart`）
  - **小标题**：`title` 在栏内居中（iOS 26 为 17pt Semibold = HIG Headline）。
  - **大标题**：`largeTitle: true`（仅 iOS 26）—— 顶部展示 34pt 大标题（HIG
    Large Title 34/41），滚过 12pt 后收起、栏内淡入 17pt 内联标题；回顶 ≤4pt
    恢复（滞回，边缘不抖）。收录/展开用同一个 180ms 进度驱动，即使页面可滚动
    距离不足一个大标题高度也能完整切换，不会半透明叠字。
  - **返回**：传了 `leading1` / `leading2` 用调用方的；没传且当前路由可返回时
    自动补标准返回钮（`automaticallyImplyLeading` 默认 `true`；iOS 26 为 44pt
    玻璃圆钮，其它主题为 `IconButton` + `arrow_back`，`tooltip` / 语义标签为
    `KitStrings.back`）。
  - **操作区**：`action1` / `action2` / `menu` 放 trailing（iOS 26 相邻图标自动
    合并为一颗玻璃胶囊）；`prominentLabel` 为唯一强调主操作（放最右侧、iOS 26
    为强调色染背景的玻璃胶囊、其它主题为 `FilledButton`，最小高 44pt）。
  - 其它：`titleIcon`、`onTitleClick`、`maxChars`（只截断内联标题，大标题按原文
    单行省略）、`glassBackdrop`（旧调用方显式开关，仍有效）。
- `KitHeaderScaffold`（`kit/lib/src/ui/components/kit_header_scaffold.dart`）
  - 统一承载 `header` + `bodyBuilder`，内置滚动监听与顶部留白注入：
    - **iOS 26**：内容铺满全屏（含状态栏与栏下），页头浮在上层；`bodyBuilder`
      拿到的 `MediaQuery.padding.top` = 系统安全区 + 栏高（56）+ 大标题高度（56，若开）。
      内容初始落在大标题下方，滚动时从玻璃栏下方穿过、透过材质隐约可见，不被截断。
    - **其它主题**：页头在 `Column` 里占位（64pt 实色顶栏），body 去掉顶部安全区，
      与旧布局一致，不回退。
- `KitHeaderFrost`（`kit/lib/src/ui/components/kit_header_frost.dart`）
  - 滚动后的磨砂材质层（含状态栏 + 56pt 栏高，`ClipRect` 裁到栏高，避免把整页
    下层内容一起模糊）：
    - `BackdropFilter`：`blur(20)` + 饱和重映射（浅 2.2 / 深 1.8）；
    - 半透明底雾：浅色 `0.70` / 深色 `0.74`（下层内容约 26–30% 隐约透出，不是实底遮住）；
    - 底缘 0.5pt 分隔线（`outlineVariant`）；
    - 「降低透明度 / 增强对比度」或 `ThemeOptions.glassEffects=false` 时退回不透明
      底色（`extras.background`）+ `outline` 分隔线，且不挂 `BackdropFilter`。
- `KitHeaderScrollScope`：`KitHeaderScaffold` 通过它为 `KitHeader` 提供 `scrolled`。
  `KitHeader` 单独使用（如放在页面自己的 `Column` 里）时保持顶部透明；旧参数
  `glassBackdrop: true` 仍可显式打开磨砂底。
- `KitHeaderLayoutDelegate` / `KitHeaderTitleContent` / `KitHeaderProminentAction`
  （`kit/lib/src/ui/components/kit_header_layout.dart`）：页头排版（标题居中、
  左右各留 ≥8pt 呼吸间距、long title 单行省略、RTL 镜像）。

## HIG 依据与数值出处

官方 HIG 原文（`https://developer.apple.com/design/human-interface-guidelines/<slug>`，
2027-01-02 联网核对）：

| 采用的数值 / 规则 | 数值 | 出处页面 |
|---|---|---|
| 触控热区 ≥44×44pt | 44×44pt（默认控件；最小 28×28pt） | `accessibility`（Mobility 表）、`buttons`（"hit region of at least 44x44 pt"） |
| 大标题字号 / 行高 | 34pt / 41pt（Large Title，强调 Bold） | `typography`（iOS Dynamic Type 表） |
| 内联标题字号 / 行高 / 字重 | 17pt / 22pt / Semibold（Headline） | `typography`（同上） |
| 正文对比度 | ≤17pt ≥4.5:1；≥18pt 或粗体 ≥3:1（WCAG AA） | `accessibility`（Vision 表） |
| 大标题随滚动切换为标准（内联）标题，回顶恢复 | 行为规则 | `toolbars`（"Use a large title…"） |
| 顶部不铺重底色，用滚动边缘效果区分工具栏与内容 | 行为规则 | `toolbars`（"Reduce the use of toolbar backgrounds and tinted controls"）、`layout`（"Differentiate controls from content"）、`scroll-views`（scroll edge effect） |
| 磨砂用 `regular` 变体（模糊 + 调亮度保证前景可读）；`clear` 仅用于照片/视频等富背景，亮背景需 35% 暗层 | 行为规则 | `materials` |
| 玻璃只用于功能层，不用于内容层；工具栏主操作最多一个且放 trailing | 行为规则 | `materials`、`toolbars` |
| 标准 Back / Close 符号（不用文字标签） | 行为规则 | `toolbars`（"Use the standard Back and Close buttons"） |
| 安全区（刘海 / 灵动岛）不让内容被遮挡 | 行为规则 | `layout`（Guides and safe areas） |

HIG 原文没有给出的实现常量（沿用底座既有值 / 平台约定，不在报告里冒充 HIG 数值）：

- iOS 26 栏高 56pt（底座既有；与 M3 顶栏 64pt 并列）；
- 大标题区域高度 56pt（34pt 文本 41pt 行高 + 上下 15pt 呼吸，底座取值）；
- 滚动阈值 12pt / 回顶阈值 4pt（滞回，底座取值）；
- 磨砂模糊 20pt、底雾浅 0.70 / 深 0.74（参照 HIG regular 材质「模糊 + 半透明」实现，底座取值）；
- 分隔线 0.5pt（iOS 分组列表发丝线口径，与 `AppNotificationList` 等一致）。

## 迁移清单（2027-01-02）

| 页面 / 模板 | 原实现 | 新实现 |
|---|---|---|
| `kit` `KitListScreen` | 非 iOS 26 `Header` 占位；iOS 26 自管 `_scrolled` + `CollapsibleSection` 大标题 + `ScrollEdgeEffect` + 内容被截在栏下 | `KitHeaderScaffold` + `KitHeader(largeTitle: !searchActive)`，内容从栏下穿过 |
| `kit` `KitFormScreen` | 两分支各写一套 `Header` + iOS 26 自管 `_scrolled`/`ScrollEdgeEffect` | `KitHeaderScaffold` + `KitHeader`（iOS 26 Close + prominent Save；其它主题返回 + 勾选） |
| `kit` `SettingsScreen` | `Header` + `_scrolled` + `glassBackdrop` + 列表内大标题 + `ScrollEdgeEffect` | `KitHeaderScaffold` + `KitHeader(largeTitle: true)` |
| demo `catalog_page` | `Header` + `_scrolled` + `glassBackdrop` + 列表内大标题 + `ScrollEdgeEffect` | `KitHeaderScaffold` + `KitHeader(largeTitle: true)` |
| demo `gallery_page` | 同上 | 同上 |
| demo `showcase_page` | 同上 | 同上 |
| demo `theme_options_page` | 同上 | 同上 |
| demo `ai_providers_page` | 同上 | 同上 |
| demo `rich_demo_page` | `Column[Header, Expanded(scroll)]`（无滚动材质） | `KitHeaderScaffold`（小标题 + 返回 + 操作区） |
| demo `local_ai_chat_page` | `Column[Header, …]` | `KitHeaderScaffold`（小标题 + 返回） |
| demo `todo_chat_page` | `Column[Header, …]` | `KitHeaderScaffold`（小标题 + 侧栏入口 + 操作区） |
| demo `notification_page` | `Column[Header, …]` | `KitHeaderScaffold`（小标题 + 文字操作区） |
| demo `reminder_page` | 非 iOS 26 系统 `AppBar`；iOS 26 `Column[Header, …]` | `KitHeaderScaffold` + `KitHeader`（自动返回） |
| demo `map_page` | 系统 `AppBar` | `KitHeaderScaffold` + `KitHeader`（自动返回；iOS 26 地图可延伸到透明页头下） |
| demo `templates_page` | 走 `KitListScreen` / `KitFormScreen` | 自动随模板升级 |
| demo `demo_settings_page` / `dev_tools_page` | 走 `SettingsScreen` | 自动随设置页升级 |

`ScrollEdgeEffect` 组件保留导出（其它自建页面 / 下游仍可用），底座页面不再各自拼装。

## 回归测试

- `kit/test/ui/kit_header_test.dart`（10 例）：大小标题 / 返回 / 操作区形态，顶部透明 →
  滚动磨砂 + 分隔线 + 回顶恢复，材质参数（模糊 20、底雾半透明 0.70/0.74、分隔线
  0.5pt、ClipRect 裁切），降低透明度 / 关玻璃回退，安全区与内容穿过不被截断，
  其它主题不回退，`Header` 兼容，模板静态检查。
- `apps/demo/test/header_common_test.dart`（18 例）：demo 全页静态检查（无散装
  `Header(` / `AppBar(` / `ScrollEdgeEffect(` / `_scrolled`），13 个路由均使用公共
  组件，目录页滚动切换与内容穿过，二级页返回 + 操作区，swiss 主题不回退。
- 更新：`kit/test/theme/ios26_hig_spec_test.dart`（列表 / 设置页改用 `KitHeader`
  断言）、`kit/test/theme/ios26_theme_test.dart`（栏高 56 用 `KitHeader.barKey` 量）、
  `kit/test/ui/templates_test.dart`（`KitHeader`）。
