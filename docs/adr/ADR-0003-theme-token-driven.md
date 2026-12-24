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

## 备选方案与为什么不选

| 方案 | 为什么不选 |
|---|---|
| 每种风格各写一组组件 | 同一件事写 N 遍，改一处要改 N 处；行为必然漂移。这是最初的方案，已被 tokens 取代 |
| 「位图主题」式四轴（曾用于旧实现） | 把视觉整体拍平成一张位图，状态、动效、无障碍全丢；已被 token 化取代 |
| 用 Material `Theme.of` + `ComponentTheme` 承载扩展值 | 底色、扩展语义色、圆角风格、标签色板不在 `ThemeData` 槽位里，塞进去要动大量 `ComponentTheme`，还受 `MaterialApp` 覆盖影响 |
| 用 `ThemeExtension` 在 `ThemeData` 里挂自定义字段 | 本质是同一思路的另一种实现，但要跟着 Material 的覆盖语义走；底座宁可自己持有一个 `InheritedWidget` |
| 主题由一份 JSON / 设计 token 文件驱动 | 设计侧可改，但失去编译期检查，排错只能靠猜；且多一层构建步骤，与「底座零构建负担」相悖 |
