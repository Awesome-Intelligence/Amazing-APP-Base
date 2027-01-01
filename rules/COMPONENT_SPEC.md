# Android-Kit - Android 公共组件规范

> 版本：1.2.0
> 日期：2026-11-16
> 适用范围：Flutter 版（Dart + Widget），底座 `kit/` + 各 app

---

## 1. 设计令牌 (Design Tokens)

### 1.1 圆角半径

| Token | 值 | 用途 |
|-------|-----|------|
| `corner_radius` | 16dp | 卡片、容器 |
| `corner_radius_medium` | 12dp | 输入框、中按钮 |
| `corner_radius_small` | 10dp | 小元素 |
| `corner_radius_tertiary` | 8dp | 标签、Chip |
| `corner_radius_badge` | 4dp | 徽章、小指示器 |
| `corner_radius_editor` | 6dp | 文本输入区 |
| `corner_radius_large` | 20dp | 大卡片、浮层 |

> Token 数值与 `kit/lib/src/theme/` 下的 tokens 一致；dp 直接当逻辑像素用。

### 1.2 间距 (4pt Grid)

| Token | 值 | 用途 |
|-------|-----|------|
| `spacing1` | 4dp | 标签内间距 |
| `spacing2` | 8dp | 小元素间距 |
| `spacing3` | 12dp | 卡片内元素间距 |
| `spacing4` | 16dp | 页面边距、卡片间距 |
| `spacing5` | 20dp | 大区块间距 |
| `spacing6` | 24dp | 区块间间距 |
| `spacing8` | 32dp | 页面顶部/底部间距 |

### 1.3 阴影

| Token | 用途 |
|-------|------|
| `card_elevation` | 卡片阴影 |
| `elevated_elevation` | 悬浮元素 |
| `dragging_elevation` | 拖拽时 |

```dart
// Flutter 没有 res/values —— 阴影直接用 Material 的 elevation 数值：
// 卡片 2 / 悬浮 6 / 拖拽 8；需要按主题变化就用 kit 的 token（kit/lib/src/theme/kit_shapes.dart）。
```

### 1.4 字体

使用 Material 3 Typography（`kit/lib/src/theme/typography_tokens.dart`）：

| Style | 字号 / 行高 | 用途 |
|-------|-------------|------|
| `displayLarge` | 57 / 64 sp | 大标题 |
| `headlineLarge` | 32 / 40 sp | 页面标题 |
| `headlineMedium` | 28 / 36 sp | 区块标题 |
| `headlineSmall` | 24 / 32 sp | 次级标题 |
| `titleLarge` | 22 / 28 sp | 卡片标题 |
| `titleMedium` | 16 / 24 sp | 列表项标题 |
| `bodyLarge` | 16 / 24 sp | 正文 |
| `bodyMedium` | 14 / 20 sp | 次级正文 |
| `bodySmall` | 12 / 16 sp | 辅助说明 |
| `labelLarge` | 14 / 20 sp | 按钮文字 |
| `labelMedium` | 12 / 16 sp | 标签 |
| `labelSmall` | 11 / 16 sp | 徽章、计数 |

---

## 2. 颜色系统

### 2.1 语义颜色

> 注：本节色表源自早期 Mono 视觉规范（`Mono` 预设及 `Mono.*` 色槽常量已移除），
> 色值仍作通用 M3 参考；现行预设为 Swiss / E-Ink / iOS 26，运行时色值以 `KitTheme.of(context)` 为准。

**iOS 26 系统色四态（HIG「Color / Dark Mode / Accessibility」）**：
`theme/ios26_colors.dart` 的 `Ios26Colors` 提供分组背景三级（`systemGroupedBackground` / `secondarySystemGroupedBackground` / `tertiarySystemGroupedBackground`）、前景四级（`label` / `secondaryLabel` / `tertiaryLabel` / `quaternaryLabel`）、`placeholderText`、`opaqueSeparator`、`link`，以及 Apple 12 个系统色与灰阶的「浅 / 深 × 默认 / 增强对比度」四态变体。组件一律通过 `Ios26Colors.adaptive(hue, isDark:, highContrast:)` 与 `destructiveText` / `neutralCapsule` / `elevatedSurface` / `successAccent` / `warningAccent` / `selectedBlue` / `badgeRed` / `badgeForeground` 解析，禁止在 iOS 分支再写死系统色。对比度门槛：≤17pt 文字 ≥4.5:1、≥18pt 或粗体 ≥3:1、非文本图标与控件边界 ≥3:1；`KitApp` 通过 `Ios26KitThemeScope` 将 `MediaQuery.highContrast` 同步到 `KitTheme`，避免高对比下 Material 控件与 Kit 组件割裂。

| 用途 | 浅色模式 | 深色模式 | 来源 |
|------|----------|----------|------|
| Primary | #1D1915 | #E6E2DE | `Mono.primaryLight/Dark` |
| Success | #2D6A4F | #6BCB96 | `ExtendedColors.success` |
| Warning | #B75D00 | #FFB95C | `ExtendedColors.warning` |
| Error | #BA1A1A | #FFB4AB | `Mono.errorLight/Dark` |

> Primary 走单色（近黑 / 近白）主题；Success / Warning 是 Material 3 之外扩展的语义色，
> 通过 `MaterialTheme.extendedColors` 读取。

### 2.2 文本颜色

| 用途 | 浅色模式 | 深色模式 | 来源 |
|------|----------|----------|------|
| 主文本 `onSurface` | #1D1915 | #E7E3DF | `Mono.onSurfaceLight/Dark` |
| 次文本 `onSurfaceVariant` | #4C463F | #C8C3BE | `Mono.onSurfaceVariantLight/Dark` |
| 三级文本 `outline` | #7C756E | #918B84 | `Mono.outlineLight/Dark` |

### 2.3 背景颜色

| 用途 | 浅色模式 | 深色模式 | 来源 |
|------|----------|----------|------|
| 背景 `background` | #FDFAF6 | #15110D | `Mono.backgroundLight/Dark` |
| 次级背景 `surfaceVariant` | #E9E5E1 | #2F2A25 | `Mono.surfaceVariantLight/Dark` |
| 三级背景 `surfaceContainer` | #F1EDEA | #221D19 | `Mono.surfaceContainerLight/Dark` |

### 2.4 填充颜色

| 用途 | 浅色模式 | 深色模式 | 来源 |
|------|----------|----------|------|
| Fill | `outline` @ 20% | `outline` @ 36% | `Mono.outlineLight/Dark` |
| 次级填充 | `outline` @ 12% | `outline` @ 24% | `Mono.outlineLight/Dark` |

---

## 3. 按钮组件

### 3.1 主按钮 (PrimaryButton)

```
┌──────────────────────────┐
│        按钮文字           │
└──────────────────────────┘
```

**规格：**
- 高度：48dp
- 圆角：12dp
- 背景：Primary
- 文字：OnPrimary，14sp Medium
- 内边距：水平 24dp

**状态：**
- Default：Primary 背景
- Pressed：Primary @ 80% 亮度
- Disabled：Primary @ 38% 亮度

```dart
// kit/lib/src/ui/components/buttons.dart
  const PrimaryButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.enabled = true,
    this.expand = false,
  });
```

### 3.2 次要按钮 (SecondaryButton)

```
┌──────────────────────────┐
│        按钮文字           │
└──────────────────────────┘
```

**规格：**
- 高度：48dp
- 圆角：12dp
- 背景：Transparent
- 边框：1dp，Primary
- 文字：Primary，14sp Medium

```dart
// kit/lib/src/ui/components/buttons.dart
  const SecondaryButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.enabled = true,
    this.icon,
    this.expand = false,
  });
```

### 3.3 图标按钮 (IconButton)

```
┌────┐
│ +  │
└────┘
```

**规格：**
- 尺寸：48dp × 48dp
- 圆角：12dp
- 图标：24dp
- TouchTarget：48dp × 48dp

```dart
// kit/lib/src/ui/components/buttons.dart
  const FilledIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.enabled = true,
  });
```

### 3.4 图标按钮 (ScaleIconButton)

圆形图标按钮，**按下反馈用 M3 state layer**（onSurface 10% 圆角底），
不做缩放 —— M3 没有 "press scale" 这一条，按下反馈走 state layer。

> **未迁到 Flutter**：ScaleIconButton（带缩放动效的图标按钮）
>
> 旧实现备份在仓库外，本仓库不维护。
> 真的要这个组件，从备份里挑实现搬进 `kit/lib/src/ui/components/`。
> 清单见 [`FLUTTER_MIGRATION.md`](../FLUTTER_MIGRATION.md)。

---

## 4. 卡片组件

### 4.1 标准卡片 (Card)

```
┌─────────────────────────────────────┐
│                                     │
│           卡片内容                  │
│                                     │
└─────────────────────────────────────┘
```

**规格：**
- 圆角：16dp
- 内边距：16dp
- 背景：Surface
- 阴影：elevation 2dp

```dart
// kit/lib/src/ui/components/cards.dart
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.border,
  });
```

### 4.2 小卡片 (SmallCard)

```dart
// kit/lib/src/ui/components/cards.dart
  const SmallCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(12),
  });
```

### 4.3 记录卡片 (RecordCard)

> **未迁到 Flutter**：RecordCard（记录卡）
>
> 旧实现备份在仓库外，本仓库不维护。
> 真的要这个组件，从备份里挑实现搬进 `kit/lib/src/ui/components/`。
> 清单见 [`FLUTTER_MIGRATION.md`](../FLUTTER_MIGRATION.md)。

---

## 5. 筛选/标签组件

### 5.1 筛选芯片 (FilterChip)

```
┌─────────────┐
│  标签文字    │
└─────────────┘
```

**规格：**
- 圆角：8dp
- 内边距：水平 12dp，垂直 6dp
- 文字：14sp
- 选中态：Primary @ 15% 背景，Primary 文字
- 未选中态：SurfaceVariant 背景，OnSurfaceVariant 文字

```dart
// kit/lib/src/ui/components/chips.dart
  const KitFilterChip({
    super.key,
    required this.title,
    required this.isSelected,
    required this.onTap,
    this.leadingDotColor,
    this.leadingIcon,
  });
```

### 5.2 标签 (Tag)

```dart
// kit/lib/src/ui/components/tag_text.dart
  const TagText({
    super.key,
    required this.text,
    required this.color,
    this.isSelected = false,
    this.onTap,
    this.selectedIcon = Icons.check,
    this.showSelectedIcon = true,
  });
```

---

## 6. 空状态组件（两级）

大图标插图空态已移除；`IllustratedEmptyState` 仅保留为兼容入口，内部等价于 `EmptyState`。

### 6.1 整页空状态 (EmptyState / EmptyStates)

```dart
// kit/lib/src/ui/components/empty_state.dart
  const EmptyState({
    super.key,
    this.icon,          // 可选，24pt 次级色小图标（装饰性，排除读屏语义）
    required this.title,
    this.subtitle,
    this.actionTitle,
    this.onAction,
  });
```

- 整页空态：紧凑小图标 + 标题 + 说明 + 可选主操作，纵向居中；
- 预设走词表：`EmptyStates.contacts()` / `goals()` / `records()` /
  `noSearchResults(query)`（搜索无结果）/ `noFilterResults()`（筛选无结果），文案全部来自 `KitStrings`；
- 搜索无结果与筛选无结果分开，`KitListScreen` 用 `noResultsState` 与
  `noFilterResultsState` 两个入口，按 `searchQuery` / `selectedFilterIndex` 分流。

### 6.2 分组内空状态 (EmptyHintRow)

```dart
const EmptyHintRow(text: '还没有设置提醒时间');
```

分组卡里的一行次级提示（`onSurfaceVariant`），不画大图标、不给主操作。

---

### 6.3 字段行 (FieldRow / FieldGroup)

```dart
// kit/lib/src/ui/components/field_row.dart
const FieldRow(label: '主题风格', value: 'iOS 26');
const FieldGroup(title: '环境 / 版本', children: [FieldRow(...)]);
```

字段行范式：名称次级色 `onSurfaceVariant`、值正常色 `onSurface`；分组标题只分组（`FieldGroup.title`，
复用 `SettingsSectionHeader`，不承载值）；同语义字段全 App 用同一组件与同一取值口径
（如主题风格统一 `KitStrings.themeStyleName`、界面语言统一 `KitStrings.languageName`）；
大字号（文字缩放 > 1.375×）自动改上下排，名称在上、值在下。

---

## 7. 反馈组件

### 7.1 提示条

```dart
// kit/lib/src/ui/components/feedback.dart
  enum NoticeSeverity { info, success, warning, error }

  const AppNotice({
    super.key,
    required this.message,
    this.severity = NoticeSeverity.info,
    this.floating = false,
  });

  // 浮动弹一条（走 ScaffoldMessenger）
  void showAppNotice(
    BuildContext context, {
    required String message,
    NoticeSeverity severity = NoticeSeverity.info,
  });
```

级别 → 配色：`info` 用 `secondaryContainer`，`error` 用 `errorContainer`，
`success` / `warning` 用扩展色的 `successContainer` / `warningContainer`
（配套新增了 `onSuccessContainer` / `onWarningContainer`，保证文字 ≥4.5:1）。

### 7.2 加载指示器

```dart
// kit/lib/src/ui/components/feedback.dart
  const LoadingIndicator({super.key});

  const LoadingOverlay({
    super.key,
    required this.isLoading,
    required this.child,
  });
```

**iOS 26（HIG Progress indicators）**：不确定任务一律用原生 `CupertinoActivityIndicator`（12 辐条活动指示器），
不在 iOS 主题下用 Material `CircularProgressIndicator`；加载态需有 `Semantics(label: strings.loading, liveRegion: true)`。
确定任务用 `LinearProgressBar` 等确定型进度条（高 6pt、圆角 3pt），完成后由调用方移除。

---

## 8. 工具栏组件

### 8.1 悬浮工具栏 (FloatingToolbar)

> **未迁到 Flutter**：FloatingToolbar（悬浮工具栏）+ ToolbarIconButton
>
> 旧实现备份在仓库外，本仓库不维护。
> 真的要这个组件，从备份里挑实现搬进 `kit/lib/src/ui/components/`。
> 清单见 [`FLUTTER_MIGRATION.md`](../FLUTTER_MIGRATION.md)。

---

## 9. 统计组件

### 9.1 统计项 (StatItem)

```dart
// kit/lib/src/ui/components/stats.dart
  const StatItem({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  const StatsCard({super.key, required this.stats});
```

---

## 10. 菜单组件

### 10.1 溢出菜单按钮 (MenuButton)

```dart
// kit/lib/src/ui/components/menu.dart
  const SimpleMenuButton({
    super.key,
    required this.items,
    required this.onItemSelected,
    this.contentDescription,
    this.icon = Icons.more_vert,
  });

  const SimpleMenuItem({
    this.title = '',
    this.icon,
    this.trailingIcon,
    this.isDivider = false,
    this.destructive = false,
    this.subItems = const <SimpleMenuItem>[],
  });
```

**iOS 26 菜单 HIG 规矩**（已内建，其他主题同样受益）：
- 菜单符号放标题**左侧**（`leadingIcon`），尾部只放显式 `trailingIcon` 或子菜单箭头（子菜单箭头用 chevron 符号）；
- 破坏性项传 `destructive: true`：红字 + 红图标（浅色 `colorScheme.error` 已为高对比 `redTextLight`），危险操作配二次确认；
- 菜单行触控热区 ≥44pt（iOS 26 最小宽 180、高 44），内项圆角走 `themedConcentricRadius(outerRadius: 20, inset: 6)` = 14（外 20 − 内边距 6）精确同心，分割线 0.5pt 左右缩进 14；
- iOS 26 下 `SimpleMenuButton` 自带 44×44 玻璃圆钮（横向 `ellipsis` 符号），放进 `Header.menu` 直接透传不重复包壳；裸 `PopupMenuButton` 放进 `Header` 会自动包 44×44 玻璃圆钮。

---

## 11. 动画规范

动效时长与曲线**统一走** `kit/lib/src/theme/motion.dart` 的 `motionDuration` / `motionCurve` /
`motionDisabled` / `motionAllowsTransform`，iOS 26 分支另走 `ios26MotionDuration` / `ios26Spring` /
`ios26ReducedDissolveDuration` 与 `Ios26Motion`（底层 M3 时长档位取自 `M3Motion`）。
页面/组件里**不许手写** `tween` / `spring` 的时长与 easing 字面量 —— 需要新节奏就先加 token。
`motionDisabled` 已合并 `KitTheme.reducedMotion` 与系统 `MediaQuery.disableAnimations` / `reduceMotion`
（返回 true 时 `motionDuration` 为 `Duration.zero`）；iOS 26 的 `motionCurve` 返回 Apple smooth spring
等效曲线 `Ios26Motion.smooth`（旧名 `kLiquidGlassSpringCurve`）。

选型表（什么场景用哪个预设）在 `rules/GOOGLE_STYLE.md` §动效，**这里不重复**：两处维护必然漂移，
（这条规矩本身就是因为本文件曾长期写着一段代码里并不存在的 `AppAnimations` 才立的）。

### 11.1 Duration（M3 标准值）

常量都在 `M3Motion` 里（`kit/lib/src/theme/motion.dart`），Dart 侧是 `static const`。

| Token | 值 | 用途 |
|---|---|---|
| `M3Motion.short1` | 50ms | 选中 / 取消选中 |
| `M3Motion.short2` | 100ms | 简单状态切换 |
| `M3Motion.short3` | 150ms | 小组件出现 |
| `M3Motion.short4` | 200ms | 标准交互 |
| `M3Motion.medium1` | 250ms | 面板展开 |
| `M3Motion.medium2` | 300ms | 标准转场 |
| `M3Motion.medium3` | 350ms | 复杂转场 |
| `M3Motion.medium4` | 400ms | 全屏转场（启动页） |
| `M3Motion.long1` | 450ms | 强调动画 |
| `M3Motion.long2` | 500ms | 复杂强调 |
| `M3Motion.exitFade` | 90ms | 转场退场淡出（必须比位移快） |
| `M3Motion.fadeThroughIn` | 210ms | Fade Through 进场（叠 90ms 退场 = 300ms） |
| `M3Motion.fadeThrough` | 300ms | Fade Through 全程（退场 + 进场） |
| `M3Motion.fadeThroughInitialScale` | 0.92 | Fade Through 进场初始缩放 |

### 11.2 Easing

曲线也是 `M3Motion` 里的 `static const Curve`。

| Token | 曲线 | 用途 |
|---|---|---|
| `M3Motion.emphasized` | cubic-bezier(0.2, 0, 0, 1) | 强调 |
| `M3Motion.emphasizedDecelerate` | cubic-bezier(0.05, 0.7, 0.1, 1) | 进场 |
| `M3Motion.emphasizedAccelerate` | cubic-bezier(0.3, 0, 0.8, 0.15) | 退场 |

### 11.3 辅助函数

| 函数 | 作用 |
|---|---|
| `motionDuration(context, d)` | 系统关了动画时返回 `Duration.zero`，否则原样返回 |
| `directedCurve(parent, forward, reverse)` | 按方向换曲线（进场减速、退场加速） |
| `tweened(parent, begin, end, curve)` | 少写一层 `Tween` + `CurvedAnimation` |
| `lerp(a, b, t)` | 数值插值 |

### 11.4 组件级转场

底座**不内置路由**，转场只有两个现成组件（`kit/lib/src/ui/components/motion.dart`）：

| 场景 | 用什么 |
|---|---|
| 展开 / 收起 | `CollapsibleSection` —— 高度撑开 + 淡入，收起时反向 |
| 同位置内容整体替换（无关联） | `AnimatedContentSwitch` —— Fade Through：90ms 淡出 + 210ms 淡入并从 92% 放大 |
| 层级推进 / 返回（列表 → 详情） | 底座不管路由 —— app 自己写 `PageRouteBuilder`，位移量取 `M3Motion.medium2`；iOS 26 取 `Ios26Motion.standard`（320ms），旧页 28% 视差后退、新页从右侧整屏推入；每页必须包 `KitPageBackdrop`（路由不透明底衬），避免页面透明时转场透出旧页/旧玻璃层 |

### 11.5 减动效

系统「移除动画」命中时，**所有**动画退化为「直接跳到终态」：

- `AppTheme(reducedMotion: true)` / `KitApp(reducedMotion: true)` 注入开关；
- 读法：`KitTheme.reducedMotionOf(context)`（`kit/lib/src/theme/kit_theme.dart`）；
- `motionDuration(context, d)` 在开关打开时返回 `Duration.zero`；
- `CollapsibleSection` / `AnimatedContentSwitch` 内部已经判断，不用自己写分支。

### 11.6 iOS 26/27 Apple Motion（HIG「Motion」/「Meet Liquid Glass」）

- **弹簧物理**：Apple UI 过渡以 `spring(duration:bounce:)` 为核心，`Ios26Motion` 用 Flutter 的
  `SpringDescription.withDurationAndBounce`（与 SwiftUI 弹簧等价）提供 `snappy`（0.35s / bounce 0.15）、
  `morphCurve`（0.42s / 0.2）、`interactive`（0.25s / 0.1）；bounce 不超过 Apple 上限 0.4。
  **过冲曲线只用于纯位移/缩放**（`AnimatedPositioned` / `AnimatedScale` / `AnimatedAlign`），
  透明度与颜色插值必须用单调无过冲的 `Ios26Motion.smooth`，避免颜色插值越界与 opacity 断言失败。
- **节奏档位**：`press` 110ms（触摸即时响应）、`quick` 180ms（图标/显隐/Toast）、
  `standard` 320ms（展开/内容替换/进度/键盘避让/路由转场）、`morph` 420ms（标签栏选中泡跨标签形变）。
  路由转场：`Ios26PageTransitionsBuilder`（MaterialPageRoute）与 demo `route_transition.dart`
  （CustomTransitionPage / kitPageRoute）统一 320ms；新页包 `KitPageBackdrop` 不透明底衬并整屏右滑推入，
  旧页 28% 视差后退；减动效 150ms 无位移溶解（旧页透明度归零）。
  iOS 26 下通过 `ios26MotionDuration(context, Ios26Motion.xxx, fallback: m3)` 分发，其它主题不变。
- **Liquid Glass 动效原则**：玻璃靠折射/透射变化响应交互，不做整体 alpha 变淡；
  `LiquidGlass` 按压 110ms `interactive` 轻缩放（0.97）且 `AnimatedOpacity` 恒为 1.0；
  `AppBottomNavigation` 选中泡走单一悬浮平面的 morph 弹簧且可被后续点击中断；
  `ActionToast` 退场期 `IgnorePointer` 不拦截点击（可取消动效）。
- **Reduced Motion 分层**：Apple App Store「Reduced Motion 评估标准」要求**承载信息的状态变化**
  不直接硬切，而改为无位移 dissolve / highlight fade / color shift；纯装饰性与持续运动仍停用。
  `ios26ReducedDissolveDuration(context)` 仅在 iOS 26 + 减动效时返回 150ms，
  供 `CollapsibleSection` / `AnimatedContentSwitch` / `Calendar` / `AppBottomNavigation` / `ActionToast`
  做无位移淡入淡出；其它主题依旧硬切，持续脉动的 `Skeleton` 在减动效下完全静止。


---

## 12. 主题集成

### 12.1 Material 3 主题

```dart
// kit/lib/src/theme/app_theme.dart
  const AppTheme({
    super.key,
    this.style, // ThemeStyle?，null = 中性 M3 基准
    this.darkTheme,
    this.tokens,
    this.reducedMotion = false,
    required this.child,
  });
```

---

## 13. iOS 26 组件目录补充规范（HIG）

在 `ThemeStyle.ios26` 下，组件目录除满足上述通用规则外，还须遵守（均以 tokens 分支实现，不单独分叉一套组件）：

- **玻璃分层**：玻璃只出现在功能/浮层（顶栏按钮、悬浮底栏、工具栏搜索、`inToolbar: true`、浮动轻提示、弹窗外壳）；内容层（卡片、列表行、Chip、标签、内联搜索 `inToolbar: false`）用 `surface` 白卡或系统灰填充，严禁玻璃叠玻璃。
- **标签栏只做导航**：`AppBottomNavigation.items` 只放目的地；新建等动作放右侧独立玻璃圆钮 `trailingActionIcon` 或工具栏。底栏 `bottomPadding = viewPadding.bottom + 8`（无安全区 12），不侵入 Home Indicator 区域。角标红底白字椭圆（>99 显示 `99+`），选中实心 SF 符号。
- **开关与选择**：`ToggleRow` 在 iOS 26 暴露 `toggled` 语义（不设 `button: true`）并自带 `onTap`，整行热区 ≥44pt；开关按新版 iOS 系统设置实测 63×28 胶囊轨道（关闭态系统灰 3、开启态系统绿）+ 36×25 白色胶囊旋钮（内缩 1.5pt、极轻投影）。
- **设置行与图标砖**：`AppSettingsRow` 默认单行（标题 + 右侧同行灰色 `value` + 小号灰 chevron，行高 52pt）；副标题仅在确有说明必要时保留。`AppSettingsIcon` 为 27×27 近黑圆角砖（浅 `#1C1C1E` / 深 `#000000`）+ 语义彩色 SF 符号（蓝/绿/橙/灰为主，见 `settingsIconHue`），符号对砖底 ≥3:1；滚动后内联标题态 `Header(glassBackdrop: true)` 铺功能层导航玻璃底衬。
- **输入框**：`SimpleTextField` 单行非密码且有文字时尾部提供 44×44 清除按钮；`ComposerField` 无文字显示麦克风、有文字显示蓝色 `arrow.up` 发送圆钮，多行时按钮贴底对齐。
- **页面控制**：横向翻页场景传 `PageIndicator(axis: Axis.horizontal)`，当前页高亮胶囊、未选中圆点保持可见对比；竖排仅用于纵向全屏详情页侧边指示器。
- **无障碍回退**：所有模糊/玻璃/毛玻璃组件在 `reduceTransparencyOf(context)` 为 true 时不挂 `BackdropFilter`；位移与时长动画统一走 `motionDuration` / `motionAllowsTransform` / `motionDisabled`（合并系统与应用内减动效）；`Skeleton` 与装饰性图标排除读屏语义。
- **触控热区与对比度**：所有可点控件热区 ≥44×44pt（视觉小圆钮可用外层透明热区扩位）；浅色小字强调蓝用 `themedAccentTextColor`、`破坏性文字` 与 alert 胶囊、角标、设置图标彩色徽章、状态提示、菜单破坏性项、底栏选中蓝与角标红全部走 `Ios26Colors` 四态语义解析；四态标签色板（`ios26Light/Dark[HighContrast]TagColors`）在对应淡胶囊底上均 ≥4.5:1，非文字徽章与卡片底 ≥3:1，增强对比度下 prominent 按钮前景 ≥4.5:1；颜色不作为唯一信息载体（配图标/形状/文字）。
- **iOS 27 材质与无障碍演进**：`LiquidGlass` 采用更强的内容漫射、加深边缘与更亮镜面高光；`KitTheme.glassTintLevel`（`clear`/`regular`/`tinted`）对接系统「超透明 ↔ 完全着色」滑块，`KitTheme.reduceBrightness`（及 `AppTheme`/`KitApp`/`KitAppShell` 同名参数）对接 iOS 26.4「减少明亮效果」，开启后收敛镜面高光与按压闪亮；减动效下按压缩放与亮度跳变一律关闭；`ScrollEdgeEffect` 顶部边缘雾度加强，保证内容滚到悬浮栏下时文字可读。
- **内容层反馈与语义**：iOS 26 分支**所有**可点控件（含 `SmallSecondaryButton` / `TagText` / `KitFilterChip` / `ToggleRow` / `AddListItem` / `TodayBriefCard` / `Header` 标题与按钮组 / `Calendar` / `SelectDialog` / `ExpandedAvatarRow` / `ComposerField` 发送钮 / `Ios26AlertButtonBar`）统一走 `ios26PressHighlightColor(context)` 与 `splashColor: Colors.transparent`，彻底清零 Material 水波纹；`prominent: true` 的按压白色高亮在 `reduceBrightnessOf(context)` 下自动收敛为中性高亮；可点击 `LiquidGlass` 保底 44×44pt 热区；
  - 可点内容行（`AppCard` / `AppSettingsRow` / `AppIconTile` / `AppListItem` / `AppNotificationList`）iOS 26 下关闭水波纹、改系统按压高亮；`AppNotificationList` 分隔线 0.5pt 并缩进 37pt 对齐标题；`SelectDropdown` 菜单项 ≥44pt、勾选在标题左侧并带 `selected` 语义；`OfflineBanner` / `UpdateBanner` 提供 `liveRegion` 实时播报；装饰性图标/纹理（`IllustratedEmptyState` / `StatItem` / `UpdateDialog` / `UpdateRequiredPage` / `StatusMark` / `PaperTexture`）排除读屏语义。
- **菜单与标签栏（HIG Menus / Tab bars）**：`SimpleMenuItem.enabled = false` 在下拉菜单里显示变暗并不可点（上下文菜单则隐藏）；`SimpleMenuButton` 子菜单最多一层，第三层不再生成；`SelectDropdown` 浮层材质与 `SimpleMenuButton` 一致（0.94 不透明 + elevation 6）；`AppBottomNavigation` 在 iOS 26 下忽略 `BottomNavItem.alwaysFilled`，一律渲染成带文字标签的普通导航目的地，动作放 `trailingActionIcon`。
- **浮层分类（2027-01-01 体验规范批）**：少量互斥选项（设置行的主题风格 / 深浅模式 / 语言、演示开关等）在 iOS 26 下用 `SimpleMenuAnchor` 下拉菜单（行即触发器、当前项带勾选、点选即生效并收起），不再弹带「取消 / 确认」的 `SelectDialog`；`SelectDialog` 只留作非 iOS 主题的「先选后确认」/多选清单场景。`SimpleMenuAnchor` 与 `SimpleMenuButton` 共用同一浮层样式（`_ios26MenuStyle`）。弹窗外壳 `kitDialogShell` 的键盘避让与 `ChatComposerBar(liftForKeyboard: true)` 直接跟随 `MediaQuery.viewInsets`（不叠 `AnimatedPadding` —— 系统键盘本身已逐帧推入，叠加二次动画会「先冲过头再回落」）。完整分类审计见 `docs/EXPERIENCE_AUDIT_20270101.md`。
- **侧边栏入口层级**：`KitSidebarButton` 只在一级页面（分组根页）显示侧栏入口；页面在导航栈可返回（二级及更深）时自动改渲染返回按钮（`Icons.arrow_back` + 返回语义）；推挤 / 抽屉 / 常驻侧栏三形态一致；推挤式侧栏左缘唤出条在二级页（外壳路由被盖住或嵌套导航可返回）自动停用，左缘右滑留给返回手势。需要保留入口可显式 `showOnSecondLevel: true`（默认必须一级显示、二级隐藏）。
- **组件目录 / 模板页审计修正（2027-01-01）**：`Header` 二级页自动补的玻璃返回圆钮不再被 `removeLast()` 误删；`KitSidebarButton` 在 iOS 26 渲染 44×44 `LiquidGlass` 圆钮；`KitListScreen` 筛选胶囊行撑满左对齐、iOS 26 不再叠加第二段 top inset、网格视图底部留 `bottomInset + 104`、搜索激活 `KitSearchBar(autofocus: true)` 且「取消」在填充框外右侧；菜单浮层改不透明提升面（禁底层叠字）；`PageIndicator(axis: horizontal)` 等距等大圆点（当前页实心，不染色）；`SelectDropdown` 收起态不显示勾选、禁用变暗；`FieldRow` 值靠右对齐；`SettingsCard` 子项横向拉满并支持 `margin` / `dividerIndent`（默认 57，无图标字段行传 16）；`PrimaryButton(compact: true)` 44pt 紧凑档供与 `SmallSecondaryButton` 并排使用（样式区分主次而非尺寸）；`TodayBriefCard` 时间列按字号自适应不折行；`AppCalendar` 相邻月日期用不透明 `onSurfaceVariant`（≥4.5:1）；`KitCheckbox` iOS 26 为圆角方块（5pt）；`AvatarStack` 收起态 25% 重叠 + 底色描边。回归测试 `kit/test/ui/ios_hig_audit_test.dart`。
- **动效对齐 Apple HIG Motion**：`theme/motion.dart` 新增 `Ios26Motion` 弹簧体系（`snappy` / `morphCurve` / `interactive` / `smooth`）与 `ios26MotionDuration` / `ios26Spring` / `ios26ReducedDissolveDuration`；按压、标签栏形变、开关旋钮、Toast、日历翻页、进度、弹窗、骨架屏、引导页与侧栏全部接入 Apple 节奏；`LiquidGlass` 按压不再整体变淡、`ActionToast` 退场不拦截点击；减动效下 iOS 26 承载信息状态变化保留无位移溶解。
- **颜色对齐 Apple HIG Color**：`Ios26Colors` 补齐分组背景三级、前景四级与 Apple 12 系统色+灰阶的四态变体；`Ios26SystemHue` + `Ios26Colors.adaptive` 统一解析设置图标徽章（浅色不足 3:1 的原系统色换同色系 Accessible 加深色），状态提示、菜单破坏性色、alert 胶囊与突出按钮、弹窗提升面、底栏选中蓝与角标、Snackbar/Switch/Checkbox 全部接入四态；`ThemeTokens.highContrast` 与 `Ios26KitThemeScope` 让系统「增强对比度」实时同步到 Kit 组件；新增 `kit/test/theme/ios26_color_hig_test.dart`（11 例）锁定四态对比度。
- **无障碍与 Dynamic Type（2026-12-28 对齐）**：
  - **Bold Text**：`ios26ThemeTokens(..., boldText: true)` / `tokensFor(..., boldText: true)` 返回整体加粗一档的 iOS 26 排版（`ios26BoldTextTheme`，同步可变字体 `wght` 轴并保留 `opsz`）；`AppTheme` / `KitAppShell` / `Ios26KitThemeScope` / demo `Ios26AppShell` 自动读取 `MediaQuery.boldText` 并同步 `KitTheme` 与 `Theme`。组件显式 `fontWeight` 一律经 `accessibleFontWeight(context, …)` 或 `themedFontWeight`，避免覆盖加粗。
  - **Reduce Transparency**：`LiquidGlass` / `VibrancyBackdrop` / `ScrollEdgeEffect` 回退完全不透明实色（alpha 1.0，无 `BackdropFilter`）。demo 新增 `demo/accessibility` 原生通道 + `AccessibilityMonitor` 读取 `UIAccessibility.isReduceTransparencyEnabled`，启动/回前台刷新并传给 `Ios26AppShell.reduceTransparency`；`KitApp`/`AppTheme`/`KitAppShell` 均提供同名参数。
  - **Dynamic Type 200%**：`kitThemeData` 的 iOS 26 `iconTheme` 开启 `applyTextScaling`（固定尺寸色块徽章/发送圆钮显式关闭）；悬浮标签栏、Header 工具钮/胶囊、`PrimaryButton`/`SecondaryButton`、`KitSearchBar`、`KitFilterChip` 等改最小高度随文字增长；`StatsCard` 在大字号下改纵向单列且值不再省略号截断；`CardTitle` 尾部最宽 50% 自动换行。
  - **功能层浮动主按钮**：新增 `KitFloatingActionButton` —— iOS 26 用 Liquid Glass prominent 胶囊/圆球（其它主题回退为标准 `FloatingActionButton`），demo 示例页与模板页已接入。
  - 回归测试：`kit/test/theme/ios27_accessibility_dynamic_type_test.dart`（14 例）与 `apps/demo/test/ios27_accessibility_dynamic_type_test.dart`（9 例）。

## 附录：组件索引

所有视觉组件都封装在 `ui/components/` 下，页面不直接写原始 Material 组件。

| 组件 | 文件 |
|------|------|
| `KitFilterChip` | `kit/lib/src/ui/components/chips.dart` |
| `TagText` | `kit/lib/src/ui/components/tag_text.dart` |
| `IllustratedEmptyState` | `kit/lib/src/ui/components/empty_state.dart` |
| `AppNotice` / `NoticeSeverity` | `kit/lib/src/ui/components/feedback.dart` |
| `StatItem` | `kit/lib/src/ui/components/stats.dart` |
| `PrimaryButton` / `SecondaryButton` / `FilledIconButton` / `TextActionButton` | `kit/lib/src/ui/components/buttons.dart` |
| `AppCard` / `SmallCard` | `kit/lib/src/ui/components/cards.dart` |
| `SimpleTextField` | `kit/lib/src/ui/components/text_fields.dart` |
| `ConfirmDialog` / `DeleteConfirmDialog` / `InputDialog` / `SelectDialog` | `kit/lib/src/ui/components/dialogs.dart` |
| `SelectDropdown` | `kit/lib/src/ui/components/dropdowns.dart` |
| `Header` | `kit/lib/src/ui/components/header.dart` |
| `LinearProgressBar` / `CircularProgressIndicatorWithText` | `kit/lib/src/ui/components/progress.dart` |
| 设计令牌（尺寸） | `kit/lib/src/theme/kit_shapes.dart` |
| 颜色 / 排版 / 主题 | `kit/lib/src/theme/palettes.dart`、`typography_tokens.dart`、`theme_tokens.dart`、`app_theme.dart` |

> `ScaleIconButton` / `RecordCard` / `FloatingToolbar` **未迁**，见上文对应小节与
> [`FLUTTER_MIGRATION.md`](../FLUTTER_MIGRATION.md)。
