# Kit 说明 —— 边界在哪、为什么这么取舍

这份文档给**接手 kit 的人**看：知道边界在哪，比知道里面有什么更重要。

> 配套文档：[`docs/PRODUCT-SHELL.md`](../docs/PRODUCT-SHELL.md)（产品外壳契约的正式规范，
> 〇.o 一节的完整版 + 迁移进度表 + 反例）· [`docs/adr/`](../docs/adr/)（每个取舍的决策记录）·
> [`docs/ENVIRONMENT.md`](../docs/ENVIRONMENT.md)（环境与踩坑）·
> [`docs/GETTING-STARTED.md`](../docs/GETTING-STARTED.md)（按角色的阅读路径）。

---

## 〇、形状：pub workspace，五个包

```
pubspec.yaml（workspace 根）
├── kit/              UI 组件 + 数据层（存储 / 设置 / 契约 / 版本检查 / 多语言）
├── kit-agent/        agent 契约 + dart_agent_core 封装 + 网关客户端
├── kit-membership/   会员 / 额度框架（纯 Dart，零依赖）
├── chat-demo/        桌面对话 demo（验证 kit + agent 链路）
└── apps/demo/        示例 app（fork 后你的 app 放 apps/<name>/）
```

依赖方向严格单向：`apps/* → kit / kit-agent / kit-membership`。
`scripts/verify_layers.py` 盯着这条线 —— 底座反向依赖 app 会直接失败。

**为什么用 pub workspace 而不是 melos**：Dart 3.6+ 原生支持 workspace，一次 `flutter pub get`
解析全部包，不额外引一个工具链。melos 的价值在跑脚本，而门禁脚本已经集中在 `scripts/ci.sh`，
再叠一层只会让「谁跳过哪个包」说不清。

## 〇.a 入口分层：`kit.dart` / `kit_io.dart` / `kit_ui.dart`

Dart 没有 source set，用**分入口导出**做编译期隔离：

| 入口 | 依赖 | 谁能用 |
|---|---|---|
| `package:kit/kit.dart` | 纯 Dart（dart:core / convert） | Web、CLI、单元测试 |
| `package:kit/kit_io.dart` | `dart:io`（文件实现） | 移动 / 桌面 / CLI |
| `package:kit/kit_ui.dart` | Flutter（主题 + 组件 + 文案） | Flutter app |

> 「纯 Dart」指的是**这个入口的编译单元**不引 Flutter / `dart:io`，
> 不是指 `kit` 包的依赖树里没有 Flutter —— `kit/pubspec.yaml` 仍然声明 Flutter 依赖。
> 真正零 Flutter 依赖的是 `kit-agent` 和 `kit-membership`。
> 小程序端是纯 JS，**不 import kit** —— 它跟 Flutter 端共享的是契约，不是代码。

`kit.dart` 一旦 import 了 `dart:io`，Web 构建直接挂 —— 所以文件实现（`FileEntityStore` /
`FileUpdateStateStore`）永远只在 `kit_io.dart` 里。app 侧需要「Web 退化成内存」时
用条件导出（见 demo 的 `update_state_store_factory.dart`）。

## 〇.b 主题：token 驱动，一套组件

「每种风格各写一组组件」这条路**刻意不走**（同一件事要写四遍，越维护越歪）：

- 只有一套组件，从 `KitTheme.of(context)` 取当前 tokens（颜色 / 扩展色 / 排版 / 圆角 / **间距** / 标签色板）
- 加一种风格 = 加一套 tokens（`theme_tokens.dart` 里一个工厂）+ 在 `themed*` / 组件里按 `themeStyle` 分发，**不另起一套组件树**
- 3 套预设：Swiss / EInk / **iOS26**（Liquid Glass）；底座内部保留 `themeTokens(colorScheme: …)` 作为自定义品牌 tokens 的构造入口（`themeStyle` 为 `null`，不套预设特判），但**下游 app 不得使用**：主题门禁（`layer_guard` 规则 4）禁止在 `apps/*/lib` 自造 tokens/色板，下游只能在入口声明 `ThemeOptions` 选底座风格与开关（强调色等），见 `docs/THEME_OPTIONS.md`
- 默认值：`AppSettings` 默认 `swiss`（旧持久化值 `mono`/`notion`/`macOS` 自动回退 `swiss`）；`AppTheme` / `KitApp` 的 `style` 默认 `null`，走不套预设特判的中性 M3 tokens

**间距也是 token**（`KitSpacing`）：组件里**不写死** `EdgeInsets.all(16)` / `SizedBox(height: 12)`，
走 `themedInsets(context, …)` / `themedSpace(context, …)`（按密度换算，iOS26 与自定义品牌为 1，
瑞士 0.75、电子纸 1.25），新代码按槽位取 `tokens.spacing.md`。写死的那几处换主题时不变，
整屏节奏还是老样子 —— 就是「半套主题」。

**动效也按风格分发**（`motion.dart`）：`motionDisabled(context)`（减动效 / Swiss 硬切 / E-Ink 不刷新）
与 `motionAllowsTransform(context)`（iOS26 与自定义品牌允许位移缩放，Swiss / E-Ink 禁动画）。
iOS26 的曲线用 `motionCurve(context, fallback)`（弹簧近似曲线 `kLiquidGlassSpringCurve`）。
组件里判断「要不要动」用这两个，别直接读 `KitTheme.reducedMotionOf`。`motionDisabled` 已合并
`MediaQuery.disableAnimations` / `reduceMotion`；位移/曲线动画统一走 `motionCurve(context, fallback)`（iOS 26 返回 `kLiquidGlassSpringCurve`）。

**iOS 26 无障碍回退与对比度**：开启「降低透明度」或系统「增强对比度」时 `reduceTransparencyOf(context)` 为 true
（宿主平台通道值传 `KitAppShell.reduceTransparency` / `KitTheme.reduceTransparency`；`MediaQuery` 本身没有
`reduceTransparency` 字段，但 `MediaQuery.highContrast` 已内置合并）。回退开启时 `LiquidGlass` 不挂 `BackdropFilter`
（改高不透明实色底 + 清晰描边），`ScrollEdgeEffect` 退化为纯渐变。增强对比度色板由
`tokensFor(style, isDark, highContrast: true)` 产出，`KitApp` / `KitAppShell` 自动挂 `highContrastTheme`。
小号蓝字不要直接用 `#007AFF`（白底仅 4.02:1），用 `themedAccentTextColor(context)` / `Ios26Colors.blueTextLight`
（`#0062CE`）；浅色破坏性红字用 `Ios26Colors.redTextLight`（`#CE0013`）、深色用 `redTextDark`（`#FF7D74`），
保证 WCAG ≥4.5:1。

**iOS 26 玻璃只给功能层**（HIG 硬规矩）：`ThemeStyle.ios26` 下 `AppCard` 等**内容层**用普通白分组卡，
**不要**包 `LiquidGlass`（玻璃叠玻璃会糊、字对比度下降；`LiquidGlass` 自带 `_LiquidGlassScope` 防嵌套，子级玻璃会自动降级为无模糊填充）；
`LiquidGlass` 只给悬浮顶栏玻璃圆钮/胶囊、悬浮底栏（玻璃胶囊岛 + 白玻璃选中泡 + 可选右侧独立玻璃圆钮 `trailingActionIcon`）、
主按钮蓝色 prominent 玻璃（`SecondaryButton` 可用中性玻璃，但 `SmallSecondaryButton` 等**小号内容层按钮用灰填充胶囊不用玻璃**）、
弹窗外壳、`inToolbar: true` 的工具栏搜索胶囊、输入条浮层（开关为纯绿轨道+白圆钮，不用玻璃）。**内联在内容区的搜索框（`KitSearchBar` 默认 `inToolbar: false`）按 WWDC26 用标准灰填充圆角矩形，不套玻璃**；iOS 搜索框聚焦时尾部出现「取消」按钮（清空并收起键盘）。玻璃变体分 `LiquidGlassVariant.regular`（默认）与 `clear`（只用于照片/视频等富视觉背景，
无色时默认叠 **35% 暗层** `dimmingOpacity`）。材质本身带「模糊 + 饱和度增益（`ImageFilter.compose` + `ColorFilter.saturation`）」+
中性玻璃内部是**均匀半透明白染色**（默认浅 0.30 / 深 0.22，顶栏玻璃钮一致），**不要画顶部大白渐变**
（会变 2008 Aqua 塑料感）；`boxShadow` 灰投影默认关闭，只有悬浮 chrome 传 `shadow: true` 时才画极淡大弥散环境投影。
所有可点控件热区必须 **≥44×44pt**。
`LiquidGlass` 内部 child 包的是 `Align(widthFactor: 1, heightFactor: 1)`（收缩包裹内容），胶囊里不要再用 `Center` 撑宽。
高不透明度染色胶囊（`fillAlpha >= 0.62`，如实心蓝主按钮/发送球）要压低镜面内环与底部聚光（`_GlassRimPainter` 的 `solidFactor`），避免像老式 Aqua 高光塑料钮。
底色由 `LiquidGlassBackdrop` 垫（`KitAppShell` / `KitApp` 在 ios26 下自动挂）：浅底用接近 `#F2F2F7` 的干净微冷灰底 +
低饱和大尺度环境柔光，深底近黑 + 蓝紫环境光 —— **不要**铺满高饱和紫粉大色团（否则像彩色皮肤，不像原生 iOS）。
组件在 ios26 下还须遵守的 HIG 细节（均已内建分支，勿退回 Material 默认）：
导航栏 `Header` 在 iOS 26 高 56、**不铺整条磨砂背景条或发丝分隔线**，玻璃圆钮/胶囊直接浮在内容上；
trailing 相邻多个 `IconButton` 自动合并进同一颗玻璃胶囊分组（≤3 组），文字按钮转玻璃胶囊，
未传 `leading` 且可返回时自动补玻璃返回圆钮；图标默认 `onSurface` 单色，不用全员系统蓝；
需要主操作时用 `Header(prominentLabel: ..., onProminentTap: ..., prominentLoading: ...)`（trailing 最右、每栏最多一个的
强调色染底胶囊，禁用态退回中性底 + `onSurfaceVariant` 字）；关闭/返回标准页头用 `×` 或返回**符号**而非文字；
内容滚动穿过顶栏下方时，页面在栏下缘挂 `ScrollEdgeEffect`（羽化渐进模糊/渐隐），不要铺整条实色/磨砂长条。
大标题页（`KitListScreen` / `SettingsScreen` / demo `ShowcasePage` / `CatalogPage` / `GalleryPage`）首屏显示 34pt
`displayLarge` 大标题（Header title 传空），向下滚动超过阈值后收起大标题、在 Header 内联显示 17pt 标题并显示 `ScrollEdgeEffect`。
设置分组卡 `SettingsCard` 白底圆角 26（`tokens.shapes.medium`，单行卡近似 16），自动在行与行间插入 0.5pt 分隔线（左缩进 57 右端缩进 20，
外部传入 `extraSections` 同样生效，已显式传 `Divider` 的不重复插）；分组标题 13pt w400 `onSurfaceVariant` 灰字
（内边距 `fromLTRB(28, 22, 28, 8)`，与 26 外圆角 + 16 水平边距保持同心内缩进）；表单分组 `FormSection` 同用 26 圆角白卡 +
13pt `onSurfaceVariant` 灰标题；`KitFormScreen` 在 iOS 26 下左侧用 `×` 关闭符号（`tooltip: strings.close`）、右侧用 prominent「保存」；
设置行/开关行图标用 27×27 近黑圆角砖（浅 `#1C1C1E` / 深 `#000000`，圆角 `27*0.24`）+ 语义彩色 SF 符号（`AppSettingsIcon`，`settingsIconHue` 映射，未收录走系统灰）+ 小号灰 chevron；
`AppSettingsRow` 单行结构为标题 + 右侧同行灰色 `value` + chevron（副标题只留给必要的无障碍/行为说明）；滚动后内联标题用 `Header(glassBackdrop: true)` 铺功能层导航玻璃底衬。
底栏胶囊高 64、底边距 = 底部安全区 + 8pt（顶边距屏幕底 `safeBottom + 72pt`）；选中泡是白玻璃泡（深色白 0.14），选中蓝图标蓝字（深色选中用高亮蓝 `#55A6FF`，原色 `#0A84FF` 在深灰泡上太暗），未选中图标文字用 `onSurface` 单色；底栏图标 22pt 固定 25pt 图标盒 + 1pt 间距 + 11pt 标签，避免字形盒底紧贴中文标签。
确认/删除/单选/输入弹窗走 `kitDialogShell` 的 32 圆角高亮玻璃卡（宽 `min(屏宽-80, 284)`，**不套 `Dialog` 自带的 Material 壳**），全局 `dialogTheme.barrierColor` 在 ios26 下设为黑 0.14（浅雾遮罩，不用 black54 压灰布），
**标题 17pt w600 左对齐（标题旁不放垃圾桶等大图标）、正文 14pt 灰字左对齐**（HIG iOS 26 `alert-ios` 图），按钮用 `Ios26AlertButtonBar`
（取消/破坏性确认 = 浅灰 `#E5E5EA`（深 `#3A3A3E`）胶囊 + 黑字或红字，确认 = 蓝底白字胶囊，高 48、16pt w500 的**平坦实心胶囊**），
`kitDialogShell` 必须自带 `Align(alignment: center)`（`showDialog` 路由给的是全屏紧凑约束，不包 Align 会拉满整屏高），
单选用文字行 + 右侧蓝勾（不用 Radio 圆点）。
`KitCheckbox` 用圆形勾选圈；下拉 `SelectDropdown` 用灰填充无边框 + 右侧勾；`KitFilterChip` / `SelectableTag` 用自绘平坦胶囊
（未选中系统灰填充黑字、选中系统蓝填充白字，圆角全胶囊，不用 Material FilterChip 默认框线）；滑块轨道 10pt + 34×28 椭圆白玻璃圆钮；
聊天气泡按 iOS Messages：外发实色蓝底白字、接收 `#E9E9EB`（深 `#262628`）黑字、外角 22 / 内下角 6 不对称尾巴圆角；
`AppNotice` 浮动模式用单块玻璃胶囊 + 语义色 SF 图标（错误用 `redTextLight`、信息用 `themedAccentTextColor`）+ 正文，非浮动用低透明语义色底（SnackBar margin 底部 92 避让悬浮底栏）；`ActionToast` 用玻璃胶囊 + 44pt 撤销文字钮并底部避让 `92 + safeBottom`；
菜单按钮是圆形玻璃横三点 `ellipsis`，下拉/弹出菜单**符号放标题左侧**（`leadingIcon`）、尾部只放显式 `trailingIcon` 或子菜单箭头，
破坏性项红字红图标（`colorScheme.error` 浅底已为高对比红），行高 ≥44、内项圆角 `tokens.shapes.small`（12）与菜单外框 20 圆角同心，内边距左右 6。
菜单式设置行（2027-01-01）：少量互斥选项（主题风格 / 深浅模式 / 语言 / 演示开关）用 `SimpleMenuAnchor` 包住 `AppSettingsRow`（行即触发器、当前项带勾选、点选即生效），不要弹带「取消 / 确认」的 `SelectDialog`；`SelectDialog` 只留非 iOS 主题与多选清单。
弹窗 / 输入栏键盘避让直接跟 `MediaQuery.viewInsets` 走，**不叠 `AnimatedPadding`**（系统键盘动画已逐帧推进 inset，叠加会先冲过头再回落）。
悬浮 chrome 避让：`HomeShell` 在 ios26 下 `extendBody: true`，所以页面里固定在底部的输入条（如聊天输入栏）与 `FloatingActionButton`
必须给底栏让位——聊天输入胶囊底边留白精确取 `MediaQuery.paddingOf(context).bottom + 86`（在 `safeBottom + 72` 的底栏顶上方再留 14pt 净空气），输入胶囊高 50 与 50×50 发送圆钮垂直居中对齐；自定义 FAB location 上移 76pt；`KitListScreen` 筛选行在 ios26 下铺透明底，
不铺整条不透明白横条。`PopupMenuButton` 放进 `Header.menu` 也会被包成 44×44 玻璃圆钮。
`KitSfSymbols.ttf` 的字形坐标已按 1.25 倍缩放到「`Icon(size: S)` 即符号 pointSize = S」（生成时 AppKit 200pt 放进 1.28 倍画布，不放大字身就只有 0.78×S，
chevron 等小符号会明显偏小）；因此顶栏普通图标用 19pt、返回 chevron 用 25pt、底栏图标用 22pt；字形用 AppKit `.medium` 字重渲染（太细显得像 Material 细线图标），聊天底栏用圆润的 `message`/`message.fill`（`bubble.left` 偏方正）。
转场 `Ios26PageTransitionsBuilder` 继承 `CupertinoPageTransitionsBuilder`（从 `package:cupertino_ui/cupertino_ui.dart` 导入，
不要 import 已弃用的 `package:flutter/cupertino.dart`），以保留左缘右滑返回手势。

**字体栈也是 token**（`typography_tokens.dart`）：除 iOS 26 外各套预设配**系统字体族**栈
（Swiss 窄体无衬线、E-Ink 衬线），在 `tokensFor`
里用 `applyFontStack` 套上，找不到的字体族引擎静默跳过。
**iOS 26 例外**：底座打包了 SF Pro 可变字体子集（`KitSfPro` / `KitSfPro-Italic`，Latin + 标点，含 `wght` / `opsz` 轴，
中文走苹方 `PingFang SC` 回退）和 SF Symbols 图标字体（`KitSfSymbols`，74 个字形），
只增加约 360 KB，英文 / 数字字形与字重跨平台一致；授权说明见 `kit/assets/fonts/LICENSE-SF.txt`。
字体与图标字体只给 iOS 26 用，其他预设与自定义品牌不受影响。

**图标也按风格挑变体**（`kit_icons.dart`）：`themedIcon(context, Icons.xxx)` 在 iOS 26 下换成打包的官方
SF Symbols 矢量字形（选中态用 `.fill` 实心、未选中用线性，如 `house`/`house.fill`），
在 sharp（Swiss）/ outlined（E-Ink）之间挑，自定义品牌原样。
只覆盖底座用到的图标（表里没有的原样返回）；组件里画图标走 `themedIcon`，
但**构造函数默认值**（`this.icon = Icons.more_vert`）拿不到 context，只能在 build 里套。

**风格专属质感走可选组件**：`VibrancyBackdrop`（毛玻璃）与 `PaperTexture`（电子纸网点）
放在 `ui/components/`，由 app 自己挑 —— 用法是页面底色传 `Colors.transparent`
（`SettingsScreen` / `KitListScreen` / `KitFormScreen` 都有 `backgroundColor` 可覆盖），
把质感层垫在页面下面。别塞回 tokens：模糊和纹理不是 token 能表达的东西。

**代价**：风格专属的视觉细节（vibrancy 毛玻璃层、E-Ink 的网点底纹）无法用 tokens
表达，表达不了的就退化。要恢复某个风格的真·专属组件时，把它作为可选组件放到 `ui/components/`，
由 app 自己挑 —— 别塞回底座把所有风格都拖上。

主题色值/排版/ColorScheme **不手抄**：整套值是一次性脚本换算过来的，改的时候
照着现有值核对。注意 Flutter 的 `TextStyle.height` 是**字号倍数**，不是绝对行高。

## 〇.c 存储：引擎 + codec 两层

`EntityStore`（引擎：内存 / 文件 / 未来数据库）+ `StoreCodec`（格式：`.json` / `.md` / 自定义）。
字段是 `Map<String, Object?>`，`Fields` extension 做宽松转换（`intOr` / `boolOr` / `listOrEmpty`）。

**规矩**：格式不锁死 markdown；旧文件读不坏（解码失败回默认值，不抛）；
需要关系型查询再上 drift/sqlite，别一开始就上。

## 〇.d agent：契约在 kit-agent，引擎可换

| 文件 | 内容 |
|---|---|
| `agent_runtime.dart` | 契约：`session(skill, {approver})` → `send(input, {history})` 返回 `Stream<AgentEvent>`；`agent_history.dart` 提供 `AgentTurn` 与 `chatHistoryTurns`（本地 / 假 / 网关多轮上下文，旧调用不变） |
| `skill_definition.dart` | skill = systemPrompt + 工具集 + 模型/maxTurns |
| `skill_tool.dart` | 工具基类：名字 + 描述 + JSON Schema + `execute(args)` + `requiresApproval` |
| `tool_approval.dart` | `Allow` / `AllowAlways`（本任务免确认）/ `Deny`（理由回给模型）+ `AllowAllApprover` |
| `agent_event.dart` | `Text`（**流式增量块**）/ `ToolUse` / `ToolDone` / `ToolFailed` / `Result` / `Error` |
| `chat_log.dart` | 事件 → 消息列表（UI 只认消息，不认事件） |
| `chat_log_persistence.dart` | 聊天消息序列化（`ChatLogCodec`）+ 落盘恢复（`ChatLogPersistence`）：只存完成态、200 条上限、坏数据降级；消息带稳定 id 与 blocks/annotations/answers/extraFields（旧格式兼容，缺字段补默认） |
| `fake_agent_runtime.dart` | 假运行时：不联网、不花钱、不需要 key |
| `engine/dart_agent_runtime.dart` | 本机实现（`dart_agent_core`） |
| `engine/gateway_agent_runtime.dart` | 后端实现（HTTP + SSE） |

**为什么引擎放在单独的 `engine/`**：框架耦合集中在一个目录，换框架只动这两三个文件。
`dart_agent_core` 的 API 踩坑（都已在文件注释里写明）：

- 审批闸门接 `AgentHook.beforeToolCall`，返回 `ToolCallHookResult.proceed()` / `deny(reason:)` ——
  不是 `AgentController`（旧文档里写的那个是猜的）
- `functionCallRequest` 事件的 `data` 是 **`List<FunctionCall>`**，不是单个
- `functionCallResult` 事件的 `data` 是 **`FunctionExecutionResultMessage`**（含 `results` 列表）

后两条踩错会在**首次调用工具时**崩溃，而纯契约单测发现不了 —— 所以有
`integration_dart_agent_runtime_test.dart` 用脚本化假 LLM 跑真实 loop。

## 〇.e 审批闸门：执行前拦截，不是 UI 提示

`requiresApproval = true` 的工具，执行前一定先问 `ToolApprover`：不放行就**根本不执行**，
拒绝理由作为工具结果回到模型，模型自己改道。闸门接在 `dart_agent_core` 的工具执行钩子上，
不是 UI 上弹个提示 —— 提示可以被绕过，执行前拦截不行。

「本任务免确认」的范围是**一轮对话**（存在 session 的 `_allowAlways` 集合里）：
换 skill、重启 app 都得重新问。

## 〇.f 逻辑 api 化

UI 的按钮和 agent 的工具必须调**同一个** data 层函数，连结果文案都是同一句。
规范原文见 `rules/CLAUDE.template.md`；落地例子见 `apps/demo/lib/todo/todo_store.dart` +
`todo_skill.dart` + `todo_chat_page.dart`。

## 〇.g 检查更新

`kit/lib/src/update/`：`AppVersion`（semver 比较）+ `UpdateChecker`（节流 → 拉清单 → 比版本）
+ `HttpUpdateSource` / `GitHubReleaseSource` + `UpdateStateStore`。

**为什么拆这么细**：版本号来自网络，一条脏数据不能把 app 打崩 ——
`AppVersion.parseOrNull` 解析不出来就返 null；`UpdateChecker` 把所有异常兜成 `FailedResult`；
失败也记检查时间，否则离线用户每次冷启动都要白等一次超时。

UI 侧 `UpdateDialog` 的强制更新**不可关闭**（`PopScope(canPop: false)` +
`barrierDismissible: false`），点「立即更新」后**继续挡着**；没有下载地址时降级成可关闭 ——
不留死胡同。

## 〇.h 多语言

`KitStrings`（抽象类）+ 四个 const 子类：`_ZhStrings`（简中）/ `_EnStrings`（英）/
`_ZhHantStrings`（繁中，继承 `_ZhStrings`，只覆盖用词差异）/ `_JaStrings`（日文，全量实现），
外加 `KitStringsScope`。
**不引 intl/ARB**：底座文案只有几十条，走代码生成会让下游改一句话都得跑 build。
加一门语言 = 加一个子类；加一条文案 = 四个子类各加一行（漏一边就是英文界面里冒中文）。

`KitAppShell` 把 `AppSettings.language` 落到 `MaterialApp.locale`，
让 Material 内置控件（日期选择器、复制菜单）也跟着切 ——
**但 delegate 用的是 `material_ui` 自带的 `GlobalMaterialLocalizations.delegates`，
不是 `flutter_localizations`**：两边都有 `GlobalMaterialLocalizations`，一起 import 会
`ambiguous_import`。`flutter_localizations` 还留在 `kit/pubspec.yaml` 的依赖里，但 shell 不引用它。

**下游 app 自有文案**（2026-12-29 补全，详见 `docs/I18N.md` / ADR-0009 补记）：
同一条类继承路线，但独立类族 —— 下游定义 `abstract class DemoStrings extends AppStrings`
+ 每语言一个 `const` 子类（繁中继承简中只写差异），入口 `KitAppShell(appStrings: DemoStrings.forLanguage)`
（自定义外壳套 `AppStringsScope`），页面 `AppStringsScope.of<DemoStrings>(context)`。
**泛型注入不复用 `KitStringsScope`**：`KitStrings` 上百条抽象成员且实现私有，继承它会逼每个
语言子类重写底座文案。底座不提供 `intl` 风格的插值/复数框架，但纯 Dart 层补了
`KitNumberFormat` / `KitCurrencyFormat` / `KitRelativeTime` / `KitPluralRules`
（en one/other；zh/ja 只 other；日期仍用 `KitDateFormat`）。
`layer_guard` 规则 10（`hardcoded-zh`）拦 `apps/*/lib` 新增硬编码中文：
注释 / 日志 / 断言 / 异常 / 测试目录 / `lib/i18n/` 豁免，存量登记
`scripts/checks/i18n-guard-whitelist.tsv`（`max=N` 冻结行数，只减不增）。

## 〇.i 会员 / 付费

`kit-membership/` 纯 Dart、零依赖：`PlanCatalog` + `MembershipManager` + `MembershipStore` +
`UsageTracker`。付费墙/升级页 UI 在 `kit/lib/src/ui/membership/`（依赖方向反过来）。

| 规矩 | 为什么 |
|---|---|
| 档位表写在代码里，不从服务器下发 | 下发的话额度上限能被随便改 |
| 会员资格只认**已验过签**的购买 | 没验签的购买等于送会员 |
| 过期 / 没验签 / 找不到档位 → 按免费档算 | 一个分支就够，不用到处判 |
| 额度用 `consume()` 扣，不自己加 | 扣了才知道超没超，扣超了不动计数 |
| 平台 SDK 不进这个模块 | 公共层不留计费 |

## 〇.j 跨端契约

小程序端**不是** Flutter 的 target —— 它没有 VM，跑不了 agent。所以它**不含 agent**，
跨端共享的是**契约**（`apps/<name>/contract/actions.json`）而不是代码。
各端各实现一份动作表，跑同一批黄金样例：谁改了行为或文案，红的就是谁。
见 `rules/MULTI-CLIENT.md`。

## 〇.k 平台能力归 app 层

底座不写平台接口（跳转商店、桌面快捷方式、通知、传感器）。理由：底座要给所有 app 用，
一旦有平台代码就得为每个平台维护一份，且 fork 下游想换实现得改底座。

例外只有一个，且不碰任何系统 API：**站内消息**（`AppNotification` / `NotificationStore` /
`AppNotificationList`）——它只是 app 内部的数据模型和列表，真发系统通知（FCM / 本地通知）
照样归 app 层。

推送的**传输层**可以在底座（`NtfyClient` —— 纯 HTTP，不碰任何系统 API，和
`HttpUpdateSource` / `GitHubReleaseSource` 一个性质）；**平台层**（`flutter_local_notifications`
弹系统通知、`firebase_messaging` 收后台推送）留在 `apps/*`。分界线还是「有没有系统 API」。

## 〇.l Flutter 踩坑记录（改这块前先看）

| 坑 | 现象 | 处理 |
|---|---|---|
| redirecting factory 构造器不能带默认值 | `default_value_in_redirecting_factory_constructor` | 默认值放目标构造器 |
| `AssistChip` 在 3.50 不存在 | 编译报 undefined | 用 `ActionChip` |
| `Radio.groupValue/onChanged` 已弃用 | analyze 报警 | 用 `RadioGroup` 包住子树 |
| `FilterChip` 默认画勾 | 和设计不符 | `showCheckmark: false` |
| 横向滚动里的 chip 不能用 `Flexible` | 无界宽度断言 | label 直接 `Text` |
| `double.clamp()` 返回 `num` | 类型不匹配 | `.toDouble()` |
| `showModalBottomSheet` 没有 `surfaceTintColor` | 参数不存在 | `elevation: 0` |
| 无限动画让 `pumpAndSettle` 永远等不到静止 | 测试超时 | 用 `TickerMode(enabled:)` 停 ticker |
| `IndexedStack` 一次构建所有页 | 骨架屏动画让测试挂 | 换 `StatefulShellRoute.indexedStack`：没访问过的分支不构建，切走的分支 `Offstage` + ticker 停 |
| Dart 的 `Duration` 是绝对时长 | 夏令时切换那天日期偏移 | 日期加减用 `DateTime(y, m, d + n)` |
| `dart fix --apply` 会乱改 import | 一次性搞坏 5 个文件 | 别对全仓无脑跑 |
| `node --test test/` 不认目录 | 0 个测试 | 用 glob：`node --test "test/*.test.js"` |

## 〇.m 明确不做的

- **不做 expect/actual 式的平台接口层**（用户拍板）—— 平台能力归 app
- **搬业务架构**（Repository / DI 容器 / 路由框架）—— 这个规模用不上
- **9 个可选展示组件**（MarkdownEditor / FilterBottomSheet / AIComponents /
  NotificationsButton / CollapsingHeader / CheckinHeatmapCard / HorizontalDateBar /
  TagPickerBottomSheet / AvatarHero）—— 真用到再补；每个为什么没迁、搬回来要做什么，
  见 [`FLUTTER_MIGRATION.md`](../FLUTTER_MIGRATION.md)

## 〇.n 首次启动引导

`kit/lib/src/onboarding/`（状态，纯 Dart）+ `kit/lib/src/ui/onboarding/`（两种 UI）。

两种形态，按 Apple HIG 选：**默认半屏 sheet**（`FeatureIntroSheet`，主界面可见、
扫一眼就关），**全屏分页**（`OnboardingFlow`）只在必须认真读几页时用。最初只做了全屏
分页，对照 HIG 才发现方向反了：HIG 说"理想情况用户用着就懂"，多页卖点轮播是
Material 的模式、Apple 不推荐（NN/g 实验还显示读完轮播的人反而觉得更难）。

sheet 的排版照 iOS 提醒事项首次打开那张**逐像素对过**：左对齐大标题 + 纵向列表
（每条左边一组彩色小图标、右边粗体标题 + 灰色说明）+ 底部通栏胶囊「继续」。
中间经历过「居中图标卡 + 开始使用」的版本，用户拿真机截图指出不是那个形态，
才改成现在这样 —— 记下来是因为「iOS 风格」四个字太容易脑补成通用的 Material 轮播，
有参照图时按图排，别从概念推。

| 取舍 | 为什么 |
|---|---|
| 完成状态按**版本**记（`completedVersion`） | 大版本更新后想再介绍新功能，换个版本号即可，不用清数据 |
| 状态在 kit、UI 在 kit_ui、弹不弹在 app 层 Gate | 三件事各自单测；底座不猜 app 的启动时机和「介绍什么」 |
| sheet 的 Gate **保留 child**、不替换 | sheet 语义就是「主界面还在，顺带介绍」；全屏页那种"挡住底栏"在这里反而错 |
| 关闭即看过（按钮 / 下滑 / 点遮罩） | 统一在 `show()` 的 future 之后写盘一次，别在两条回调里各写一遍 |
| `show()` 里按钮点击自动 pop | 否则按钮只调了回调、sheet 不关，future 永不完成、写盘不触发（踩过） |
| 欢迎页排版照截图：大标题 + 3–5 条左对齐列表 + 胶囊按钮 | 图标组支持 1/2/4 个（单图标 / 并排 / 2x2 网格）；颜色由 app 给，底座只排版不硬编码 |
| 顶部 App 图标是可选 `appIcon`（任意 Widget） | 密码 App 那种有图标、提醒事项那种没有；底座只管居中+间距，图标内容由 app 给 |
| 内容列表可滚、按钮钉底 | 条目多或屏幕矮时不把按钮顶出屏幕；iOS 大 detent 也是这个行为 |
| 按钮文案用「继续」不是「开始使用」 | 系统那张页就是「继续」；「开始使用」留给全屏引导最后一页 |
| 全屏 `OnboardingFlow` 保留 | 必须授权才能用、或首次要读几页的场景仍需要；不是删掉 |
| 横向圆点私有、不并进 `PageIndicator` | 后者是竖排、给全屏纵向详情页用，场景不同别混 |
| 便捷方法放 extension 不放接口默认实现 | Dart 的 `implements` 不继承方法体，写进接口每个实现类都得抄 |

设置页「重新查看」再调一次 `FeatureIntroSheet.show(...)` 即可，绕过状态判断、也不改完成标记 —— 主动重看和首次引导是两件事。

## 〇.o 产品外壳契约：底座给机制，不给业务

这一层是从 iOS 版 Trace 的产品经验里剥出来的 —— 那个 app 证明了「低摩擦捕获 +
统一收件 + 多入口一致 + 动手可退」是 agent app 的正确形态。底座把这四条变成契约，
让任何 fork 出去的 app 默认就长这样。

| 机制 | 底座给 | app 给 |
|---|---|---|
| 写操作有结果、有退路 | `ActionResult` / `UndoRegistry` / `showUndoableResult` | 数据层返回 `ActionResult`，破坏性操作登记撤销 |
| 今日摘要是「一份」答案 | `BriefEntry` / `TodayBrief` / `todayBriefText` / `TodayBriefCard` | 自己的条目 → `BriefEntry` |
| 捕获只有一条路 | `RawCapture` / `CaptureIntent` / `CaptureParser` / `CaptureResolver` | 解析规则、业务 `kind` |
| 信任阶梯 | `AIConsentGate`（kit-agent）+ `FakeAgentRuntime` | 哪些输入允许上云 |

三条规矩：

| 规矩 | 为什么 |
|---|---|
| **底座不写业务词汇**（`kind` 由 app 定，底座不写「提醒 / 清单 / 笔记」） | 底座一旦有业务模型，所有下游 app 都被迫按它的世界观写代码 |
| **撤销闭包住在数据层**（`UndoRegistry`），UI 只负责把它接到提示条上 | 闭包挂在 widget 上会随页面销毁一起没了；agent 与 UI 触发的写操作要能共用同一个退路 |
| **各入口共用同一句**（`todayBriefText`） | 通知 / 小组件 / 锁屏 / 聊天首屏各写一遍，几天后必然各说各话 |

还没做的（刻意）：多模态进 agent 契约（README 已划出本轮范围）、平台能力
（语音 / OCR / Widget / 锁屏 / 定位）、统一的条目流数据模型 —— 后者一旦定下
`kind` 枚举就越界了，现在只给「条目 → `BriefEntry`」的映射口。

## 〇.p 同名 / 近名机制消歧 —— 「不是什么」一列

改代码前先确认自己拿的是哪一个：下面这些名字长得像，住的层和职责完全不同。
本表只做文档消歧，**不改任何代码路径**。

| 名字 | 住在哪 | 是什么 | 不是什么 |
|---|---|---|---|
| `format/`（`KitDateFormat` / `SafeNumber` / `MarkdownPlainText` / `LocalizedSort` / `KitLog`） | `kit/lib/src/format/`（纯 Dart） | 不依赖 `BuildContext` 的纯函数工具：日期格式化、安全数值、去 Markdown、排序、日志 | **不是** Flutter 展示层；这里不能 import `flutter/...` / `package:material_ui` |
| `ui/format/`（`date_display.dart` / `brief_text.dart`） | `kit/lib/src/ui/format/`（Flutter） | 从 `BuildContext` 取当前语言 / 主题后拼给人看的文案：相对时间、日期、今日摘要那一句 | **不是**纯 Dart 工具；不能从纯 Dart 层引用，也不该塞进 `format/` |
| `StorageBackend`（kit） | `kit/lib/src/storage/storage_backend.dart` | 单文件读写的接口（设置 / 引导 / 聊天记录一个文件一份） | **不是**多实体存储；整份覆盖，数据多了用 `EntityStore` |
| `StorageBackend`（kit-membership） | `kit-membership/lib/src/storage.dart` | membership 包自己声明的同形接口（包零依赖，不能依赖 kit） | **不是** kit 的 `StorageBackend` 类型；demo 里用 `MembershipStorageAdapter` 转发 |
| `EntityStore` / `MemoryEntityStore` / `FileEntityStore` | `kit/lib/src/storage/`（文件版在 `kit_io.dart`） | 按 `subdir + id` 存多个实体（待办 / 通知） | **不是**单文件 `StorageBackend`；不要拿它存一份设置 |
| `AppNotification` / `NotificationStore` / `AppNotificationList` | `kit/lib/src/notification/notification.dart` + `kit_ui` | **站内消息**的数据模型 / 仓库 / 列表组件（消息中心、底栏角标） | **不是**系统通知，也不负责推送传输；别和 Flutter 的 `Notification`（widget 树冒泡）混用 |
| `ReminderSchedule` | `kit/lib/src/notification/reminder_schedule.dart`（纯 Dart） | 每日提醒**计划**：时间点、去重、撤销、序列化 | **不是**系统调度；不碰 `flutter_local_notifications` |
| `ReminderService` | `apps/demo/lib/platform/reminder_service.dart`（app 层） | 把 `ReminderSchedule` 翻译成系统每日重复通知（平台能力归 app） | **不是**计划数据层；不负责增删时间点 |
| `PushService` | `apps/demo/lib/platform/push_service.dart`（app 层） | ntfy / FCM 拉取 → 落 `NotificationStore` + 弹系统通知 | **不是**站内消息数据层，也不是提醒计划；没配 `--dart-define` 时是哑的 |
| `UndoRegistry` / `ActionResult` | `kit/lib/src/action/`（纯 Dart） | **业务写操作**的撤销登记与「一句结果 + 撤销令牌」 | **不是**文本编辑器撤销；闭包在数据层存活，不挂 widget |
| `UndoHistory` | `kit/lib/src/ui/components/undo_history.dart`（Flutter） | **文本编辑器**的撤销 / 重做栈（文本 + 光标快照） | **不是**业务写操作撤销；和 `UndoRegistry` 互不相干 |
| `ActionContract` / `runActionSamples` | `kit/lib/src/contract/action_contract.dart` | 跨端共享的黄金样例契约（文案 / 动作名对齐） | **不是** `ActionResult`；它钉契约，不承载一次写操作 |
| `AIConsentGate` | `kit-agent/lib/src/ai_consent_gate.dart`（纯 Dart） | 首次把数据发给 AI 前的**同意状态机**（超时、并发、撤销） | **不是**启动引导，也不是 UI；`presentationStream` 只通知外层该弹什么 |
| `RatingPromptTracker` / `RatingPromptPolicy` | `kit/lib/src/growth/rating_prompt_policy.dart`（纯 Dart） | 评分引导的**本地发起策略与占位状态**（活跃天数、关键动作、冷却、每版本一次、365 天滚动预算） | **不是**系统评分框本身，也不知道系统有没有弹 / 用户评没评；`openStoreReviewPage` 等商店跳转归 app 层 |
| `OnboardingGate` / `OnboardingFlow` / `FeatureIntroSheet` / `OnboardingStore` | demo 闸门 + `kit_ui` / `kit` | 首次启动**功能介绍**的闸门、全屏分页、半屏 sheet 与完成状态 | **不是** AI 同意，也不阻断主界面（半屏 sheet 保留 child） |
| `UpdateGate` | `apps/demo/lib/platform/update_gate.dart`（app 层） | 冷启动检查更新并弹 `UpdateDialog` | **不是**同意门 / 引导闸门；没配更新源就完全不检查 |
| `KitAppShell` vs `Ios26AppShell` | `kit/lib/src/ui/shell/` vs `apps/demo/lib/theme/` | 前者是底座通用外壳（token 驱动）；后者是 demo 自带的 iOS26 明暗双 token 外壳 | **不是**底座新增主题；demo 专有实现，fork 可删 |
| `SettingsStore` vs `SettingsScreen` | `kit/lib/src/settings/` vs `kit/lib/src/ui/settings/` | 前者纯 Dart 持久化；后者只做展示和回调 | **不是**同一个职责；`SettingsScreen` 自己不读盘 |
| `CaptureIntent` / `CaptureResolver` | `kit/lib/src/capture/`（纯 Dart） | 「一次输入 → 一个意图」的**捕获管线**（本地优先、模型兜底） | **不是** agent 的工具调用；demo 的「一句话变待办」走 `SkillTool`，没接这条管线 |

### iOS 26 液态玻璃第六轮（按 iPhone 模拟器原生设置/Safari/提醒事项真机实拍校准）
- **中性玻璃不能刷成白漆**：`LiquidGlass` 中性默认 `tintOpacity` 为 `0.30`（浅）/ `0.22`（深），背景模糊饱和度增益 `1.95`（深 `1.6`）；顶栏玻璃钮/胶囊 `0.30`（深 `0.22`）、底栏与右侧独立圆钮 `0.26`（深 `0.20`）、输入胶囊 `0.42`、搜索胶囊 `0.38`，都要透出背景色。`shadow: true` 会画极淡大弥散环境投影（alpha 0.09 / blur 26 / offset y10 / spread -4），仅用于悬浮 chrome；实心/染色蓝玻璃也要保留镜面折射边（`peak` 0.68 / 深 0.46）与克制的底部内发光（浅色 0.20 / 深 0.10），不能做成无折射的哑光蓝贴纸。
- **顶栏内容铺底与滚动边缘（2026-12-26 更新）**：iOS 26 下 `KitListScreen`、`SettingsScreen`、`GalleryPage` 等用 `Stack`（列表铺满在下、`Header` 浮在上），`Header` **不再铺半透渐变或整条磨砂底衬**；大标题随滚动收起切内联标题，并在栏下缘挂 `ScrollEdgeEffect`（`ScrollEdgeEffect` 自带羽化模糊与雾色，减少透明度/高对比时纯渐变）——按 HIG 用渐进 scroll edge effect，不画底部硬发丝线。
- **壁纸与圆角**：`_Ios26Wallpaper` 用平滑竖向微渐变（中央 `#F2F2F7`，顶 `#F3F5FC` / 底 `#EEF3FB`），不用径向光斑（会在页面中央叠出蓝紫色团）。`KitShapes.ios26.medium` 为 **26**（对齐原生设置分组卡）、`large` 28、`extraLarge` 32；弹窗外框在 `dialog_shell.dart`（`kit_ui.dart` 直接导出）用 32、`blurSigma: 40`、`tintOpacity` 浅 0.86 / 深 0.84。
- **按钮与选择控件（2026-12-26 更新）**：`PrimaryButton` / `FilledIconButton` 蓝玻璃 prominent；`SecondaryButton` 用中性玻璃（黑字 w500），但**小号内容层** `SmallSecondaryButton` 不用玻璃、改 systemFill 灰胶囊 + 黑字（热区 ≥44）；`KitFilterChip` / `TagText`（可点）在 iOS 26 **不走 `LiquidGlass`**（避免横向滚动列表里一排玻璃叠玻璃/玻璃压内容），改用 `_Ios26FilledPill` 自绘平坦胶囊（未选 systemFill 灰、选中 primary 蓝底白字，视觉高 32、外热区 ≥44）或软色小标签 + 44pt 热区。`KitCheckbox` 按 HIG 用圆角方框、`BorderSide.none`。`ColorDot` 选中用「4pt 白间隙 + 1.5pt 外细环」而非紧贴色圆的黑粗边。
- **标签、徽章、图标块（2026-12-26 更新）**：iOS 26 下 `TagText` 去 `#` 前缀改软色底圆角小标签（底色 alpha 0.13）；`AppListItem` 数字徽章用 `primary` 浅底 + 强调字色（高对比文字蓝）；`AppIconTile` 在 iOS 26 去玻璃圆球，改 `Material` + `InkWell`（圆角 `shapes.small`）内 48×48 主色 12%（深 22%）alpha 圆角色块 + `themedAccentTextColor` 图标；`AppSettingsIcon` 为 27×27 近黑砖 + 语义彩色符号（`settingsTileColor` / `settingsSymbolColor`）；分组卡标题 13 regular `onSurfaceVariant`、左右缩进 28。

