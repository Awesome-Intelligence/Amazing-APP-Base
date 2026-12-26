# ADR-0003：主题 token 驱动 —— 一套组件 + 多套 tokens

- **状态**：已接受
- **日期**：2026-11-16
- **影响范围**：`kit/lib/src/theme/`、`kit/lib/src/ui/components/`、`kit/lib/src/ui/shell/kit_app_shell.dart`；以及所有写界面的 app

## 背景

底座预置了 5 套视觉风格（Mono / Swiss / Notion / EInk / macOS），下游还会自己加品牌风格。
最早的做法是**每种风格各写一组组件** —— 同一个「卡片」写五遍，同一个「按钮」写五遍。
结果就是：改一个交互细节要改五处，越维护越歪，最后五套风格之间的行为开始漂移
（同一个按钮在 Notion 下能点、在 EInk 下不能点）。

同时底座要支持运行时切换风格（不只是编译期选一套），以及跟随系统深浅。

## 决策

**只有一套组件**，风格差异全部下沉到 `ThemeTokens`：

| 层 | 内容 |
|---|---|
| `ThemeTokens` | 四轴：颜色（`colorScheme`）/ 扩展语义色（`extendedColors`）/ 排版（`textTheme`）/ 形状（`shapes`）；外加标签色板 `tagColors`、圆角风格 `cornerStyle`、明暗 `isDark` |
| `KitTheme` | 独立的 `InheritedWidget`，把当前 tokens 注入 widget 树；组件用 `KitTheme.of(context)` 取 |
| 预设 | `monoThemeTokens` / `swissThemeTokens` / `notionThemeTokens` / `eInkThemeTokens` / `macOSThemeTokens`，由 `tokensFor(style, isDark)` 按风格 + 明暗选 |

配套规矩：

- **组件不写死视觉常量**：圆角走 `themedCorner` / `themedRadius`，间距、层级色、语义色同理；
- **app 做品牌主题不用改 kit**：在自己的模块里造一个 `ThemeTokens`，配 `kitThemeData(tokens)` 用；
- **风格专属组件不进底座**：确实需要某个风格的专属组件（如毛玻璃的 vibrancy 层）时，
  把它作为可选组件放到 `ui/components/`，由 app 自己挑 —— 别塞回底座把所有风格都拖上。

## 后果

**得到什么**

- 加一种风格 = 加一套 tokens（`theme_tokens.dart` 里一个工厂），**不写新组件**。
- 组件行为只有一份：五套风格下的交互、状态、无障碍表现天然一致，不会各说各话。
- 运行时切风格、跟随系统深浅都能只换 tokens，不重建组件树。
- 品牌色留在 app 层：下游做自己的视觉，不需要回上游改底座（底座路径受 `base-guard` 保护）。

**代价 / 限制**

- **风格专属的视觉细节表达不了就退化**。tokens 描述的是「颜色 / 排版 / 圆角 / 语义色」，
  毛玻璃的 vibrancy 层、E-Ink 的网点底纹这类东西塞不进数据结构，真要就只能做成独立组件
  （而且得由 app 提供，否则所有风格都要背上它）。
- **tokens 会膨胀**：每加一个语义色要在 5 套预设 × 明暗 = 10 处补值，颜色对比度也得逐套核对。
  这是「一套组件」省下的组件代码，转移成 token 的维护量。
- **纪律靠人守**：组件作者随手写死 `BorderRadius.circular(28)`，那一处就与主题脱钩，
  换风格时看起来像「半套主题」。没有 lint 强制。
- 两个具体坑：主题色值 / 排版 / `ColorScheme` **不手抄**（整套值是一次性脚本换算过来的，
  改的时候照现有值核对）；Flutter 的 `TextStyle.height` 是**字号倍数**、不是绝对行高。
- `KitTheme` 不复用 Material 的 `Theme.of`：底色、扩展语义色、圆角风格、标签色板都不在
  `ThemeData` 的槽位里，硬塞进去要改一堆 `ComponentTheme`，还会被 `MaterialApp` 的覆盖行为干扰。
  代价是底座同时维护两套「主题取值」心智。

**什么时候该推翻这个决定**

如果某套风格需要的专属视觉多到 tokens 表达不了（例如整套插画风格、真毛玻璃层），
正确的动作是**把该风格从「预设」升格为 app 层的独立组件集**，而不是回到「每种风格一组组件」
—— 后者意味着所有风格都要重写一遍。

## 后续补充（2026-12-25）：间距轴 + 动效策略

原决策里的「四轴」只覆盖颜色 / 排版 / 形状 / 语义色，补两处后仍然只有一套组件：

- **间距轴 `KitSpacing`**（`theme_tokens.dart` 的第五个字段）：密度 + 五档槽位。
  组件不再写死 `EdgeInsets.all(16)` / `SizedBox(height: 12)`，改走 `themedInsets` / `themedSpace`。
  预设密度：Mono / Notion / macOS = 1，Swiss = 0.75（紧网格），E-Ink = 1.25（留白与触控目标放大）。
  代价照旧：底座组件全量改了一遍（约 190 处），app 层自己写的间距不会跟着变。
- **动效按风格分发**（`motion.dart`）：`motionDisabled`（减动效 / Swiss 硬切 / E-Ink 不刷新）
  与 `motionAllowsTransform`（只有 Mono 允许位移缩放；Notion / macOS 只变色）。
  此前五套风格共用一套 M3 动效，「风格差异」只在静态画面上。

字体族与图标集仍**没有**主题化（macOS 标题写了 `serif`，其余跟系统默认；图标全是同一套 Material），
真要做就得打包字体 / 换图标集，代价与收益要单独评估。

## 后续补充二（2026-12-25）：字体栈 + 图标变体 + 质感组件

仍然只有一套组件，补的是「tokens 之外的表达手段」：

- **字体栈**（`typography_tokens.dart`）：5 套预设各配一套**系统字体族**栈 —— Swiss 窄体无衬线
  （Helvetica Neue → Arial → Roboto Condensed）、Notion / E-Ink 衬线（Songti SC → Noto Serif CJK → serif）、
  macOS 只有 display / headline 衬线、Mono 不指定。在 `tokensFor` 里用 `applyFontStack` 套上。
  其余 5 套不打包字体：找不到的字体族引擎静默跳过，字形因此取决于系统。
  （后续更新：iOS 26 已打包 SF Pro 可变子集，见文末「后续补充四」。）
- **图标变体**（`kit_icons.dart`）：`themedIcon(context, Icons.xxx)` 在 Material Icons 的
  sharp（Swiss）/ rounded（macOS）/ outlined（Notion、E-Ink）之间挑，Mono 原样。
  只覆盖底座用到的 19 个基础图标（表里没有的原样返回），不引入第二套图标字体。
- **质感组件**（可选）：`VibrancyBackdrop`（毛玻璃）与 `PaperTexture`（电子纸网点）——
  原决策里「tokens 表达不了就退化」的两项，现在以可选组件落地，app 自己挑；
  配套给 `SettingsScreen` / `KitListScreen` / `KitFormScreen` 加了 `backgroundColor`，
  让页面能透明、把质感层透出来。

至此五套风格的差异覆盖：颜色 / 排版 / 形状 / 间距 / 动效 / 字体栈 / 图标变体 / 质感层。
仍未主题化：打包字体（字形跨平台一致）、图标集整体更换。

### 再补充：第 6 套预设 iOS 26（Liquid Glass）— 材质做成组件分支，不塞进 tokens

`ThemeStyle.ios26` 加入枚举末尾（不动旧枚举顺序，`AppSettings` 按 name 持久化兼容），
tokens 给齐苹果系统色 / SF Pro 字体栈与 HIG 字号 / 连续圆角桶 / 胶囊控件；**液态玻璃材质**
（实时模糊、半透明染色、镜面边缘高光、按压回弹）放在可选组件 `LiquidGlass` 与 `LiquidGlassBackdrop`，
由组件在 `themeStyle == ios26` 时分支调用，**仍不写第二套组件树**。

同时按 Apple HIG 只让**功能浮层**用玻璃：悬浮胶囊底栏（自绘滑动气泡）、主按钮（蓝玻璃）与次按钮
（无色玻璃蓝字）、弹窗外壳、磨砂页头、iOS 绿开关；**内容层** `AppCard` 用普通材质白卡。
`kitThemeData` 在 `ios26` 下给整套 Material 原生控件换 iOS 子主题（无涟漪绿开关、胶囊按钮/底部弹层、
0.5pt 分隔线）并全局换 `Ios26PageTransitionsBuilder`（右滑 + 28% 视差 + smooth-spring 曲线）。

## 后续补充四：iOS 26 打包 SF Pro 与官方 SF Symbols（按纯 iOS 场景处理）

- **SF Pro 打包**：`kit/assets/fonts/KitSfPro.ttf` / `KitSfPro-Italic.ttf` 从系统 `SFNS.ttf` / `SFNSItalic.ttf`
  子集化（Latin + 常用标点）并钉住 `wdth=100`、保留 `wght`（100–900）与 `opsz`（17–96，默认 17）可变轴，
  合计约 328 KB。`ios26TextTheme` 的 15 档样式直接指定 `packages/kit/KitSfPro` 与对应 `opsz` / `wght` 轴值，
  中文回退首位为苹方 `PingFang SC`（苹方是 Apple 官方系统字体，无需打包中文字库）。
- **SF Symbols 打包**：`KitSfSymbols.ttf` 用 AppKit `NSImage(systemSymbolName:)` 渲染最终合成符号后
  potrace 矢量描边成字体（68 个符号，约 30 KB，白底遮罩镂空保留），`kSfSymbolIcons` 把 266 个
  Material `Icons.*` 常量映射过去（含 `_rounded`/`_outlined`/`_sharp` 变体归并，选中态 `.fill` 实心、未选中线性）。
  重新生成脚本在 `scripts/sf_assets/`（`render_sf_bitmaps.swift` + `build_sf_assets.py`）。
- **作用域**：仅 `ThemeStyle.ios26` 生效（`themedIcon` 与 `ios26TextTheme`），其余 5 套主题字体与图标不变。
  字体与符号仅限 Apple 平台 App 的 UI 使用，许可说明随包附在 `kit/assets/fonts/LICENSE-SF.txt`。

## 后续补充五：iOS 26 液态玻璃精修（去塑料白渐变、去灰投影板、对齐真实 HIG 渲染）

对照 Apple HIG `materials`（`materials-ios-liquid-glass-over-light/clear`）、`alerts`（`alert-ios`）、
`toolbars`（`toolbars-icons-no-outline-correct`）与官方真机截图精修：

- **玻璃材质**：去掉内部白色线性渐变水亮层与厚发光白圈；改为均匀半透明染色 + 模糊/饱和度合成滤镜 +
  1pt 锐利镜面折射细边 + 底部内壁柔焦折射亮带；**彻底不画 `boxShadow`**（灰投影在胶囊下会形成脏灰底托）。
  `LiquidGlass` 内部用 `Align(widthFactor: 1, heightFactor: 1)` 收缩包裹子项，避免 `Center` 在宽松约束下把胶囊拉满整行。
- **背景**：`LiquidGlassBackdrop` 改为接近系统分组灰 `#F2F2F7` 的微冷环境底（深色近黑微蓝环境光），玻璃有微色可折射、
  白分组卡依然像原生 iOS；不再用高饱和紫粉大色团染整页。
- **细节形态**：主按钮/蓝圆钮为平坦 system blue（无白圈），次按钮与小号按钮为中性玻璃 + 黑字；
  筛选/标签/答复 Chip 统一全胶囊形态（灰填充黑字 / 蓝填充白字）；弹窗按钮为 48pt 高 17pt w600 平坦实心胶囊（取消灰底黑字、
  确认蓝底白字、破坏性灰底红字），`kitDialogShell` 自带 `Align` 居中；聊天气泡换 iOS Messages 蓝/灰不对称尾巴气泡。
- **SF Symbols 光学尺寸**：`build_sf_assets.py` 把字形相对字身中心放大 1.25 倍，使 Flutter `Icon(size: S)` 对应真实符号
  pointSize S；顶栏图标 19pt、返回 chevron 25pt、底栏图标 23pt。补齐 `rectangle.on.rectangle` / `arrow.up` / `lock` 等映射。
- **悬浮避让**：`extendBody: true` 的 ios26 外壳下，聊天输入条底部留白 82pt、`templates` 新增 FAB 上移 76pt（配蓝色圆形
  `floatingActionButtonTheme`），`PopupMenuButton` 也包成 44×44 玻璃圆钮。

## 备选方案与为什么不选

| 方案 | 为什么不选 |
|---|---|
| 每种风格各写一组组件 | 同一件事写 N 遍，改一处要改 N 处；行为必然漂移。这是最初的方案，已被 tokens 取代 |
| 「位图主题」式四轴（曾用于旧实现） | 把视觉整体拍平成一张位图，状态、动效、无障碍全丢；已被 token 化取代 |
| 用 Material `Theme.of` + `ComponentTheme` 承载扩展值 | 底色、扩展语义色、圆角风格、标签色板不在 `ThemeData` 槽位里，塞进去要动大量 `ComponentTheme`，还受 `MaterialApp` 覆盖影响 |
| 用 `ThemeExtension` 在 `ThemeData` 里挂自定义字段 | 本质是同一思路的另一种实现，但要跟着 Material 的覆盖语义走；底座宁可自己持有一个 `InheritedWidget` |
| 主题由一份 JSON / 设计 token 文件驱动 | 设计侧可改，但失去编译期检查，排错只能靠猜；且多一层构建步骤，与「底座零构建负担」相悖 |

---

### 后续修订（2026-12-25）：预设收敛为 3 套

Mono（单色）、Notion（文档）、macOS（毛玻璃）三套预设已整体移除：`ThemeStyle` 只保留
`swiss` / `eInk` / `ios26`；对应的 `monoThemeTokens` / `notionThemeTokens` / `macOSThemeTokens`
及专属色板、排版、圆角桶一并删除。迁移要点：

- `AppSettings` 默认风格改为 `ThemeStyle.swiss`（旧持久化配置里存了 `mono` / `notion` /
  `macOS` 的，读取时匹配不到枚举名，自动回退默认风格）；`AppTheme` / `KitApp` 的 `style`
  改为可空 `ThemeStyle?`（默认 `null`），默认走不套预设特判的中性 M3 tokens。
- 自定义品牌入口 `themeTokens()` 的 `ThemeTokens.themeStyle` 改为可空（默认 `null`），
  表示「不套任何预设的风格特判」，动效与标签色走通用 M3 基准（替代原先借用 `mono` 的做法）。
- `VibrancyBackdrop` 作为**可选质感组件**保留导出（不再绑定某个主题枚举），`monoTextTheme`
  作为基础 M3 排版常量保留（`themeTokens()` 默认排版）。

## 后续补充六（2026-12-26）：iOS 26 对齐最新 HIG —— 对比度双 tokens、无障碍回退与玻璃边界

按 Apple HIG 最新修订（Liquid Glass、Toolbars、Tab bars、Menus、Typography、Color、Accessibility）
全面校准 iOS 26。依然只有一套组件树，但 tokens 增加了「对比度维度」，材质与滚动过渡补了明确边界：

- **高对比度也是 tokens 的一维**：`tokensFor(style, isDark, {highContrast = false})` 与
  `ios26ThemeTokens(isDark, highContrast: ...)` 产出「增强对比度」整套 tokens（ColorScheme、
  ColorSchemeExtras、ExtendedColors 一起换），`KitApp` / `KitAppShell` 通过 MaterialApp 原生
  `highContrastTheme` / `highContrastDarkTheme` 自动挂载。组件内不手写 HC 判断换色，取 `KitTheme` 即可。
- **文字可读色与填充色分离**：系统蓝 `#007AFF`（白底 4.02:1）与系统红 `#FF3B30`（白底 3.55:1）仍是
  **填充色 / 图标色**（`primary`、badge 底、按钮底），但**小号文字**走 `themedAccentTextColor` /
  `Ios26Colors.blueTextLight`（`#0062CE`）、破坏性文字走 `redTextLight`（`#CE0013`）/ `redTextDark`
  （`#FF7D74`），确保正文/胶囊文字 WCAG ≥4.5:1（UI 图形 ≥3:1）。`ios26TextTheme` 的 letterSpacing 对齐
  官方 point tracking 表（24pt 以下负字距、24pt 起正字距），Typography 桶对齐官方 Large 基准。
- **无障碍回退统一入口**：Flutter `MediaQuery` 没有 `reduceTransparency` 字段，因此由
  `KitTheme.reduceTransparency` 承接宿主平台通道值，顶层 `reduceTransparencyOf(context)` 合并
  `KitTheme.reduceTransparency` 与 `MediaQuery.highContrast`；`highContrastOf` 读 `MediaQuery.highContrast`；
  `motionDisabled` 合并 `KitTheme.reducedMotion` 与 `MediaQuery.disableAnimations` / `reduceMotion`。
  开启回退后，`LiquidGlass` 不挂 `BackdropFilter`（改高不透明实色底 + 清晰描边），`ScrollEdgeEffect`
  退化为纯颜色渐变；组件不各自读裸 `MediaQuery` 重复实现。
- **Liquid Glass 材质层职责与硬边界**：
  1. `LiquidGlassVariant.regular`（默认，功能浮层通用）与 `clear`（只浮在照片/视频等富视觉背景上；
     无色时按 HIG 默认叠 `dimmingOpacity` 35% 暗层）；
  2. **防 glass-on-glass**：`_LiquidGlassScope` 标记子树已在玻璃内，内层 `LiquidGlass` 自动降级为
     无模糊填充/vibrancy 层（不嵌套模糊，保留按压态与圆角），组件作者即使套错也不会叠出双模糊；
  3. **玻璃只属于功能层**：导航栏玻璃钮/胶囊、悬浮底栏、prominent 主按钮、菜单钮、弹窗外壳、搜索/输入胶囊；
     列表行、白分组卡、小尺寸内容按钮（`SmallSecondaryButton`）、筛选 Chip、可点标签、审批卡小按钮等
     **内容层**一律用实色 / `systemFill` 填充材质，不靠玻璃制造层次（卡片浮在 `#F2F2F7` 灰底上即可）；
  4. **工具栏与滚动边缘**：`Header` 在 iOS 26 不铺整条磨砂底/分隔线，相邻 trailing `IconButton` 合并为
     一颗玻璃胶囊（≤3 组、图标单色）；`prominentLabel` 是每栏最多一个的 trailing 强调色染底主按钮，
     禁用态退回中性底灰字；需要分割滚动内容时用 `ScrollEdgeEffect`（羽化渐进模糊/渐隐，非整条磨砂板）。
     大标题页（`KitListScreen` / `SettingsScreen` / demo 主页）滚动时把 34pt 大标题切换为栏内 17pt 标题。
- **其它 token 化细节**：弹窗外壳独立到 `dialog_shell.dart`（由 `kit_ui.dart` 直接导出以满足
  `verify_exports.py` 直接导出检查），iOS 26 用 `shapes.extraLarge`（32）圆角与同心内按钮；
  分组卡圆角统一 `shapes.medium`（26）、`SettingsCard` 自动补 0.5pt 分隔线（indent 57）；
  菜单符号在标题左侧、破坏性项用 `colorScheme.error`（浅底已为高对比红）且内项圆角走 `shapes.small`；
  所有可点控件触控热区 ≥44×44pt；位移/曲线动画统一走 `motionDuration` / `motionCurve`。
