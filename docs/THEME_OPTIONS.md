# 主题选项（ThemeOptions）

> 下游在入口声明一次 `ThemeOptions`，就能按需开/关底座的主题特性。
> **默认配置 = 当前默认主题行为**（全部开启、不加覆盖），不传 `ThemeOptions` 的旧代码完全不受影响。
> 每个开关都是跨平台一致的：Android 与 iOS 读同一份配置、走同一套回退；
> iOS 系统无障碍开关（Reduce Transparency / Increase Contrast / Bold Text）只是在配置之上叠加回退，
> 不会反过来让 Android 回退。

## 下游硬规则（主题门禁强制）

**基于本底座开发的 app 必须用底座里的主题，不准自己额外定义主题。**

- 只能用底座预置风格（`ThemeStyle.swiss` / `eInk` / `ios26`），在入口声明
  `ThemeOptions(themeStyles: {...})` 选用的风格与开关；主题必须经底座入口落地
  （`KitApp` / `KitAppShell` / `AppTheme`）。
- 禁止在 `apps/<name>/lib` 里：
  - 自定义主题 tokens：`ThemeTokens(...)` / `themeTokens(...)` / 自造 `ColorScheme`、
    `ExtendedColors`、`ColorSchemeExtras`、`KitShapes`、自定义品牌色板、继承 `ThemeTokens`；
  - `themeStyle: null`、空的 `themeStyles: {}`、自造主题风格声明；
  - 绕过 `ThemeOptions` 直接定义主题：`ThemeData(...)` / `ThemeData.from/light/dark`、
    `kitThemeData(...)`、`tokensFor(...)` / `*ThemeTokens(...)`、`Theme.of(context).copyWith(...)`。
- 允许（门禁只拦「定义主题」，不拦「使用主题」）：`Theme.of(context)` / `KitTheme.of(context)`
  读取当前主题、用底座 tokens 的公开字段（颜色/排版/圆角/间距等）做布局、在 `ThemeOptions`
  上 `copyWith` 声明强调色等开关。
- 机器门禁：`scripts/checks/layer_guard.py` 规则 4（`theme-custom-tokens` / `theme-bypass` /
  `theme-style`），`bash scripts/ci.sh verify` 与常规 `flutter test`（`kit/test/architecture/layer_guard_test.dart`）
  都会执行。
- 例外流程：确有需要时逐文件登记在 `scripts/checks/theme-guard-whitelist.tsv`
  （`路径<TAB>规则id<TAB>理由`），并同步 `docs/LAYER-GUARD.md` 豁免表；**默认无白名单**，
  不得整目录豁免，也不得为某个 app 放宽规则本身。底座 `apps/demo` 因需演示多主题切换，
  在 `theme-bypass` 规则下白名单了 `theme/ios26_app_shell.dart` 与 `theme/ios26_theme.dart`
  （仅转调底座预设，不定义自定义 tokens）。
- 品牌差异优先用底座已开放的开关（如 `accentColor` 强调色、`roundedCorners` 等）；表达不了的
  需求回上游底座提，不要在 app 层私藏自定义 tokens。

## 入口声明

```dart
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';

// 自己的 app：关掉不需要的特性（不写就是全开）
const myThemeOptions = ThemeOptions(
  glassEffects: false,      // 不要 Liquid Glass / 毛玻璃，统一实色
  glassBackdrop: false,     // 不要 iOS 26 流光壁纸底
  brandFooter: false,       // 不要设置页底部品牌页脚
  darkMode: false,          // 只做浅色
  accentColor: Color(0xFF00695C),      // 浅色强调色（也是未配深色时的默认）
  // accentColorDark: Color(0xFF80CBC4), // 可选：深色强调色（HIG：自定义色给浅/深两套）
  // iosPalette: IosPalette.mono,        // 可选：iOS 26 改简约黑白灰阶（默认 system 彩色）
);

// 带 AppSettings 的标准外壳
KitAppShell(
  settings: settings,
  themeOptions: myThemeOptions,
  home: HomePage(),
);

// 一步到位的主题入口
KitApp(style: ThemeStyle.ios26, themeOptions: myThemeOptions, home: HomePage());

// 自己写 MaterialApp 时：AppTheme + kitThemeData
AppTheme(style: ThemeStyle.swiss, themeOptions: myThemeOptions, child: ...);
// 若关掉了 fontScaling，记得在 MaterialApp.builder 里调用
// themeOptions.wrapMediaQuery(context, child)。
```

`KitTheme.optionsOf(context)` 可随时读到当前生效的配置；默认配置下所有组件行为与之前一致。

## 开关清单

| 开关 | 类型 / 默认值 | 关掉后的回退表现 | 双端一致性 |
|---|---|---|---|
| `themeStyles` | `Set<ThemeStyle>`，默认 `{swiss, eInk, ios26}` | 设置页只列出启用的风格；当前设置指向被关掉的风格时，回退到 `ThemeStyle.values` 顺序里第一个仍启用的风格（默认 Swiss）。至少保留一种。 | 双端同一套风格列表与回退顺序 |
| `glassEffects` | `bool`，默认 `true` | `LiquidGlass` / `VibrancyBackdrop` / `ScrollEdgeEffect` 全部退化为不透明实色材质：不挂 `BackdropFilter`、不画镜面高光，保留圆角、按压反馈与无障碍语义（与「降低透明度」同一回退路径）。 | 双端一致；iOS 系统 Reduce Transparency 仍可在此之上独立触发相同回退 |
| `glassBackdrop` | `bool`，默认 `true` | `LiquidGlassBackdrop` 不再画渐变壁纸，改为主题纯底色 `tokens.extras.background`。 | 双端一致（Android 选 iOS 26 主题同样生效） |
| `paperTexture` | `bool`，默认 `true` | `PaperTexture` 不画网点，只渲染 child，背景保留纯底色。 | 双端一致 |
| `darkMode` | `bool`，默认 `true` | 无论系统深浅与 `AppearanceMode` 如何一律浅色；设置页隐藏「深浅模式」入口。 | 双端一致 |
| `brandFooter` | `bool`，默认 `true` | `BrandFooter` 返回空 widget 不占位（含公司 logo/文字字标，整块不占位）；demo 设置页同时隐藏「关于」分组。只关公司 logo 留文字用 `BrandFooter(showBrandLogo: false)`，不影响其它主题特性。 | 双端一致 |
| `accentColor` | `Color?`，默认 `null`（用主题预置强调色） | 浅色强调色；设回 `null` 回到当前风格的 `colorScheme.primary`。设置后覆盖 `primary` 并按亮度自动配 `onPrimary`（黑/白）；`themedAccentTextColor` 跟随；其余色槽不变。只写这一项时深色也沿用同一色（旧单色声明向后兼容）。 | 双端一致 |
| `accentColorDark` | `Color?`，默认 `null`（沿用 `accentColor`） | 深色模式强调色：设置后仅深色下覆盖 `primary` / `onPrimary`，浅色仍用 `accentColor`（HIG Color：自定义颜色应给浅/深两套变体；`accentColor` 为 null 时浅色保持主题预置色）。 | 双端一致 |
| `roundedCorners` | `bool`，默认 `true` | 全局改直角：tokens 用 `KitShapes.square`、`CornerStyle.square`，`themedPill` 与 `LiquidGlass` 外轮廓也改直角。Swiss / E-Ink 本来直角，关掉无变化。 | 双端一致 |
| `fontScaling` | `bool`，默认 `true` | 应用外壳把 `MediaQuery.textScaler` 固定为 `TextScaler.noScaling`（随文字缩放的图标一起停住）。 | 双端一致（Dynamic Type / Android fontScale 都停） |
| `animations` | `bool`，默认 `true` | `motionDisabled` 恒为真：时长归零、位移/缩放关闭，与用户设置 `AppSettings.reducedMotion` 是「或」关系。 | 双端一致 |
| `sfSymbols` | `bool`，默认 `true` | iOS 26 下 `themedIcon` 返回调用方传入的 Material 图标原形；Swiss sharp / E-Ink outlined 规则不受影响。 | 仅影响 iOS 26 风格；Android 既有图标行为不变、不退步 |
| `iosPalette` | `IosPalette`，默认 `system` | iOS 26 使用的配色方案：`system` 为系统彩色（系统蓝强调、近黑砖彩符、绿开关、红角标）；`mono` 为简约黑白灰阶（黑砖白符号、黑开关、黑主按钮、灰阶标签/壁纸），深色模式反转。只换颜色 token，几何/圆角/玻璃/动效/排版完全共用；其它风格忽略此开关。 | 双端一致（Android 选 iOS 26 风格同样生效） |

## iOS 26 双配色：一个风格，两套色板

`iosPalette: system | mono` 是最大复用约定：不新增 `ThemeStyle`、不复制组件，
`ThemeTokens` 的几何 / 圆角 / 排版 / 间距 / 动效 / 玻璃全部共用，**差异只出现在颜色 token 层**。

| 颜色槽 | `system`（默认） | `mono`（简约黑白） |
|---|---|---|
| 强调 / 主按钮 / 选中态 / 链接 | 系统蓝 `#007AFF`（深 `#0A84FF`，高对比另有加深/提亮） | 浅 `#000000` / 深 `#FFFFFF`（onPrimary 反转） |
| 设置图标砖（底 + 符号） | 近黑砖 `#1C1C1E`（深 `#000000`）+ 语义彩色符号 | 浅色黑砖白符号 / 深色反转白砖黑符号 |
| 开关开启态 | 系统绿（高对比用 successAccent） | 浅色黑轨 + 白钮 / 深色白轨 + 黑钮（关闭态仍系统灰轨道） |
| 标签标签色板 | 六色语义标签（rose / sage / …） | 同一中性墨色（浅 `#1C1C1E` / 深 `#F2F2F7`，高对比纯黑/白） |
| 未读角标 | 系统红 | 黑白反转（浅黑底白字 / 深白底黑字） |
| 进度条 | 复用主操作色 / 中性墨色 | 同左，随 `primary` 自动变黑白 |
| 流光壁纸色调 | 微冷灰蓝渐变 | 纯中性灰阶渐变 |
| 语义状态色（提示条/alert/菜单/审批卡） | 成功绿 / 警告橙 / 危险红 | **最小语义**：危险/错误保留红（破坏性、不可逆操作要有颜色警示）；成功/警告转灰阶（浅/深不同灰阶），状态由图标 + 文案 + 读屏标签区分（HIG Color：不要只靠颜色传递信息） |

实现约束：调色板选择与分支只写在 `kit/lib/src/theme/ios26_palette.dart` 的 token
组装处；`tokens.ios26Chrome` 携带设置砖/开关/角标/状态/壁纸等 iOS 专属镀铬色，
组件只读 token 字段，不判断色板。守卫测试 `kit/test/theme/ios26_palette_test.dart`
扫 `kit/lib/src/ui`（除主题入口 `shell/`）禁止出现 `IosPalette` / `iosPalette` /
`Ios26Colors`，确保组件零分支。

### 与现有无障碍参数的关系

`reduceTransparency` / `reduceBrightness` / `glassTintLevel` 是系统 trait 或宿主注入的偏好，保持原参数不变。
`ThemeOptions` 是**下游产品级开关**，两者可以叠加：

- `glassEffects: false` 时，不管系统开关如何都走不透明回退；
- `glassEffects: true` 时，系统 Reduce Transparency / Increase Contrast 仍会触发同样的回退。

## demo 实时预览

`apps/demo` 在入口声明 `const demoThemeOptions = ThemeOptions();`（与默认值一致），
并在 设置 → 主题选项 提供逐项开关页面（`apps/demo/lib/settings/theme_options_page.dart`）：
拨动任意开关会立即更新 `DemoStore.themeOptions`，整棵应用树按新配置重绘，页面顶部的预览卡同时展示
强调色、圆角、玻璃与品牌页脚的变化。该页只用于演示，不落盘。

## 待拍板（本轮未加入）

以下维度不是现有主题面，或属于产品决策，本轮只列清单、未擅自加开关：

- 间距密度（`KitSpacing` 目前已随风格固定，是否允许独立覆盖）
- 玻璃透明度档位（`LiquidGlassTintLevel` 已有参数入口，是否进 `ThemeOptions` 统一声明）
- 平台默认主题（iOS 首启默认 `ios26`，Android 默认 Swiss —— 属产品决策）
- 字体族覆盖（自定义 `ThemeTokens` 现在被主题门禁禁止；要品牌字体需在底座加开关）
- 阴影/描边强度、标签色板覆盖（底座内部 tokens 已可做；下游自定义 tokens 已被主题门禁禁止，是否提升为 `ThemeOptions` 开关）
- 图标变体开关（除 iOS 26 SF Symbols 外的 Swiss sharp / E-Ink outlined 是否可单独关）
- 高对比度 / 粗体文本（系统无障碍 trait，不建议开放成可关）
