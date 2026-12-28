# 主题选项（ThemeOptions）

> 下游在入口声明一次 `ThemeOptions`，就能按需开/关底座的主题特性。
> **默认配置 = 当前默认主题行为**（全部开启、不加覆盖），不传 `ThemeOptions` 的旧代码完全不受影响。
> 每个开关都是跨平台一致的：Android 与 iOS 读同一份配置、走同一套回退；
> iOS 系统无障碍开关（Reduce Transparency / Increase Contrast / Bold Text）只是在配置之上叠加回退，
> 不会反过来让 Android 回退。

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
  accentColor: Color(0xFF00695C),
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
| `accentColor` | `Color?`，默认 `null`（用主题预置强调色） | 设回 `null` 立即回到当前风格的 `colorScheme.primary`。设置后覆盖 `primary` 并按亮度自动配 `onPrimary`（黑/白）；`themedAccentTextColor` 跟随；其余色槽不变。 | 双端一致 |
| `roundedCorners` | `bool`，默认 `true` | 全局改直角：tokens 用 `KitShapes.square`、`CornerStyle.square`，`themedPill` 与 `LiquidGlass` 外轮廓也改直角。Swiss / E-Ink 本来直角，关掉无变化。 | 双端一致 |
| `fontScaling` | `bool`，默认 `true` | 应用外壳把 `MediaQuery.textScaler` 固定为 `TextScaler.noScaling`（随文字缩放的图标一起停住）。 | 双端一致（Dynamic Type / Android fontScale 都停） |
| `animations` | `bool`，默认 `true` | `motionDisabled` 恒为真：时长归零、位移/缩放关闭，与用户设置 `AppSettings.reducedMotion` 是「或」关系。 | 双端一致 |
| `sfSymbols` | `bool`，默认 `true` | iOS 26 下 `themedIcon` 返回调用方传入的 Material 图标原形；Swiss sharp / E-Ink outlined 规则不受影响。 | 仅影响 iOS 26 风格；Android 既有图标行为不变、不退步 |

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
- 字体族覆盖（品牌字体目前走自定义 `ThemeTokens`）
- 阴影/描边强度、标签色板覆盖（品牌 tokens 已可做，是否提升为开关）
- 图标变体开关（除 iOS 26 SF Symbols 外的 Swiss sharp / E-Ink outlined 是否可单独关）
- 高对比度 / 粗体文本（系统无障碍 trait，不建议开放成可关）
