# iOS 26 富文本 / 标注 / 表面层级 / 排版 / 图标 / 输入栏（A–G 回流）

> 来源：DayGet 第一屏截图看出来的 iOS 化诉求，通用能力回流到底座。
> 下游只声明主题（`ThemeOptions`）并选用这里的 token 与组件；**不自己调灰底、
> 不自画图标、不自造字阶**（`layer_guard` R8/R9 与主题门禁 R4 兜底）。
> 数值均按 `skills/apple-design-skill` 路由查 Apple HIG 原文（Typography / Color /
> Materials / SF Symbols / Layout / Text fields）。

## 总览

| 诉求 | 底座落点 |
|---|---|
| A 连续富文本 + 自由划线 + 荧光高亮 + 徽章 + 就近展开 | `kit_ui`：`AnnotatableRichText` / `AnnotationBadgeChip` / `AnnotationNumberBadge` / `AnnotationExpansionPanel` |
| B 连续文档模型 + 标注模型 / 锚定算法 | `package:kit/kit.dart`（纯 Dart）：`RichDocument` / `RichBlockParser` / `TextAnnotation` / `AnnotationAnchor` / `AnnotationMigration` |
| C 多标注批问契约 + 标注复习列表 | 纯 Dart `BatchQuestionContract` / `BatchParseResult`；`kit_ui`：`AnnotationReviewList` / `AnnotationReviewItem` / `AnnotationJumpTarget` / `BatchQuestionBar` |
| D iOS 26 表面层级 token + 组件 | `Ios26Surfaces`（`tokens.ios26Surfaces`）；`SurfacePanel` / `SurfaceLayer` / `GroupedSection` / `HairlineSeparator` / `QuoteIndent` / `GlassFloatingBar`；`AppCard` 改读 `cardBackground` |
| E 字阶与排版 token | `Ios26TextStyle` 11 档 + `ios26TypeStyle(...)`；`KitTypography`（`tokens.typography` 段距） |
| F SF Symbols 风格语义图标集 | `KitSymbols` / `KitIcon` / `KitIconSize`（SF Symbols 字体统一 Medium 比例线宽） |
| G 聊天输入栏 + 空状态 | `ChatComposerBar`（复用并扩展 `ComposerField`）/ `EmptyStateView` |

## D：表面层级 token

`Ios26Surfaces.resolve(palette, isDark, highContrast)` 解析后挂到
`ThemeTokens.ios26Surfaces`（与 `Ios26Chrome` 同模式：组件不判断色板）：

| 槽位 | 语义 | system 浅 / 深 | 说明 |
|---|---|---|---|
| `pageBackground` | `systemGroupedBackground` | `#F2F2F7` / `#000000` | 整页分组底 |
| `cardBackground` | `secondarySystemGroupedBackground` | `#FFFFFF` / `#1C1C1E` | 分组卡（`GroupedSection` / `SurfacePanel(card)` / `AppCard`） |
| `nestedBackground` | `tertiarySystemGroupedBackground` | `#FFFFFF` / `#2C2C2E` | 组内再分组（默认用缩进/引用线，不套卡） |
| `separator` | `separator` | `#E5E5EA` / `#38383A` | 发丝线；增强对比度换 `opaqueSeparator` |
| `opaqueSeparator` | `opaqueSeparator` | `#C6C6C8` / `#38383A` | 不透明分隔线 |
| `fill` | tertiary fill | `rgba(118,118,128,0.12)` / `0.24` | 输入/胶囊中性填充 |
| `highlight` | 荧光高亮 | 系统黄 `#FFE066` 45% / `#FFD60A` 30% | mono 改中性灰半透明 |
| `highlightPending` | 待确认选区 | 同色更实一档 | 保持文字可读（深色白字 ≥4.5:1） |
| `glassBarTint` / `glassBarSolid` / `glassBarBorder` | 浮层玻璃 | 中性白/`#1C1C1E` / 卡片底 / 分隔线 | `GlassFloatingBar` 与 `LiquidGlass` 回退 |

组件约定：

- `GroupedSection`：inset-grouped 分组卡，子项之间自动插 `HairlineSeparator`
  （默认左缩进 16）；**禁止卡中套卡** —— 嵌套时内层自动退化平铺（debug 打警告）；
- `HairlineSeparator`：iOS 26 用 `1 / devicePixelRatio`（1 物理像素），其它主题 0.5；
- `QuoteIndent`：3pt 左侧引用线 + 缩进，组内嵌套不套卡；
- `GlassFloatingBar`：`LiquidGlass(regular)` + 胶囊 + 极淡投影，非 iOS 26 回落
  `surfaceContainerHigh`；仅用于浮在内容之上的功能层（HIG Materials）；
- `SurfacePanel(layer:)`：`page` / `card` / `nested` 三档表面。

## E：字阶与排版 token

HIG Typography iOS/iPadOS 默认表（字号 / leading / tracking）：

| 档位 | 字号 | leading | tracking | 常规 / 强调字重 |
|---|---|---|---|---|
| `largeTitle` | 34 | 41 | +0.40 | 400 / 700 |
| `title1` | 28 | 34 | +0.38 | 400 / 700 |
| `title2` | 22 | 28 | -0.26 | 400 / 700 |
| `title3` | 20 | 25 | -0.45 | 400 / 600 |
| `headline` | 17 | 22 | -0.43 | 600 / 600 |
| `body` | 17 | 22 | -0.43 | 400 / 600 |
| `callout` | 16 | 21 | -0.31 | 400 / 600 |
| `subhead` | 15 | 20 | -0.23 | 400 / 600 |
| `footnote` | 13 | 18 | -0.08 | 400 / 600 |
| `caption1` | 12 | 16 | 0.0 | 400 / 600 |
| `caption2` | 11 | 13 | +0.06 | 400 / 600 |

```dart
final style = ios26TypeStyle(
  Ios26TextStyle.body,
  emphasized: true,
  boldText: tokens.boldText,
  color: tokens.colorScheme.onSurface,
);
```

段距 / 块间距走 `tokens.typography`（`KitTypography`）：iOS 26 为
`paragraphSpacing 8 / headingSpacing 6 / listItemSpacing 4 / codeBlockPadding 10`
（8pt 网格；HIG 只规定行距/字距，段距属于设计 token 取整）；其它主题沿用
`KitTypography.m3`（12/8/4/8）。既有 `ios26TextTheme` 15 槽位映射不变。

## F：统一语义图标集

- `KitSymbols` 33 个语义名（`attach` / `bookmark` / `bookmarkFilled` /
  `lightbulb` / `handTap` / `mic` / `arrowUp` / `checkCircle` / `document` /
  `list` / `edit` / `trash` / `sparkles` / `message` / `questionAnswer` …）；
- `KitIcon(KitSymbols.attach, size: KitIconSize.small)`：只给档位不给任意值；
- `KitIconSize`：`small 13` / `medium 17` / `large 22` / `extraLarge 28`，对齐
  HIG 字阶（Footnote / Body / Title 2 / Title 1）与 SF Symbols 的三种官方比例
  （small / medium / large 相对相邻文字大写高度）；
- 字形来自打包的 `KitSfSymbols.ttf`：`scripts/sf_assets/build_sf_assets.py` 用
  AppKit `NSImage(systemSymbolName:)` 统一按 Medium 比例渲染（同一线宽），本次
  补齐 `paperclip` / `bookmark` / `bookmark.fill` / `lightbulb` / `hand.tap` /
  `doc.text` / `list.bullet.rectangle` / `note.text` / `doc.plaintext` / `pin` /
  `bubble.left.and.bubble.right`；
- 下游只选名：`apps/*/lib` 禁止构造 `IconData`（R8）。

## A：`AnnotatableRichText`

```dart
AnnotatableRichText(
  document: RichDocument.parse(markdown, documentId: 'doc-1'),
  annotations: annotations,                 // List<TextAnnotation>
  annotationNumbers: numbers,               // id -> 1..N
  answers: answers,                         // id -> AnnotationAnswer
  expandedAnnotationId: expandedId,         // 就近展开
  pendingRange: pending,                    // 待确认高亮
  onSelectionSettled: (range) { ... },
  onAnnotationTap: (annotation) { ... },
  onAskRequested: (range) { ... },
  onHighlightRequested: (range) { ... },
  onDeleteAnnotation: (annotation) { ... },
)
```

- 整段一个 `SelectableText.rich`，选区偏移 == `document.plainText` 偏移；
- 高亮：自定义 `CustomPainter` 用同一 `TextSpan` / 宽度 / `TextScaler` 布局，
  `getBoxesForSelection(BoxHeightStyle.includeLineSpacingMiddle)` 逐行画圆角
  （半径 4，水平外扩 1pt）半透明底，画在文字下层；**不设置**
  `TextStyle.backgroundColor`，不是不透明灰块；
- 徽章：`AnnotationBadgeChip`（`AnnotationNumberBadge` 圆底数字 + 问题摘要 +
  答案预览 + 勾选图标，最小 44pt）；`circledNumber` 仅保留给纯文本导出；
- 就近展开：`AnnotationExpansionPanel` 紧接正文下方，顶部分隔线，引用句走
  `QuoteIndent`，不套卡；删除按钮可空；
- 选区停稳 `selectionSettleDelay = 450ms`；系统菜单「标注提问 / 高亮」可选。

## B / C：数据模型与批问契约（纯 Dart）

- `RichDocument.parse(raw, documentId:)`：Markdown → `plainText` + `blocks` +
  `inlineStyles`（块 id `documentId-b{index}`；支持 heading / paragraph /
  listItem / code / table 与 bold / italic / code / strikethrough / link）；
  `toJson` / `fromJson` 往返。
- `TextAnnotation.create(...)` 截取 quote + ≤32 上下文；`fromJson` 兼容旧键
  `messageId`，旧块模型条目返回 null 交给 `AnnotationMigration.fromLegacyJson`。
- `AnnotationAnchor.anchor(annotation:, text:)`：偏移+quote 校验 → 全文 quote +
  prefix/suffix 消歧 → 最高分唯一才重锚，歧义/找不到 → `orphan`（不静默丢、
  不错锚）。
- `BatchQuestionContract`：`candidates`（active 且有非空问题）、`buildPrompt`
  （1..N 编号 + 原文 6000 字截断）、`parse`（JSON 数组 / ```json 围栏 /
  `answers` 包装 / `index` 别名；失败回退 `1.` / `[1]` / `【1】` / `①` 纯文本；
  缺条进 `missingIds`，多余计入 `ignoredExtra`）。
- `AnnotationReviewList`：按 `documentId` 分组的 inset-grouped 列表，失配项
  显示「原文已变化，无法定位」且不可跳；`onJump(AnnotationJumpTarget)`；
  空列表走 `EmptyState`。`BatchQuestionBar` 渲染「批量提问 N」+ 忙碌/结果/错误。

## G：`ChatComposerBar` 与 `EmptyStateView`

- `ChatComposerBar`：`ComposerField`（iOS 26 液态玻璃胶囊 + 语音键，传
  `inlineSend: false`）+ 右侧 `FilledIconButton` 发送钮：
  有非空文本且不忙碌 → 强调色可点；空 / 禁用 / 忙碌 → 禁用灰；
  忙碌时右侧 16pt `CircularProgressIndicator`；`SafeArea` 避开 Home 指示条；
  `liftForKeyboard: true` 时自叠 `viewInsets.bottom`（Scaffold 已 resize 时保持 false）。
- `EmptyStateView`：64pt 中性圆底 + `KitIcon`（`KitIconSize.extraLarge`）+
  Title 级标题 + Body 级副标题 + 最多一个 `PrimaryButton` + 可选 `TextActionButton`，
  限宽 360 居中；分组内提示仍用 `EmptyHintRow`，紧凑页内空态用 `EmptyState`。

## 门禁与 demo

- `layer_guard` R8（`ui-raw-icon`）：`apps/*/lib` 禁止 `IconData(`；
  R9（`ui-raw-surface`）：`Container` / `ColoredBox` / `Material` /
  `DecoratedBox` / `BoxDecoration` 的 `color:` 禁止直写 `Color(...)` /
  `Colors.xxx`（`Colors.transparent` 放行）；豁免同 R5 `// ui:allow-raw: 理由`。
- demo：`/rich-demo`（`apps/demo/lib/showcase/rich_demo_page.dart`）同场景展示
  A–G；右上角可切空状态；`?empty=1` 直接进空状态（截图用）。
- 下游（如 DayGet）同步后：删掉自己那份 `AnnotatableText` / 标注模型 / 批问解析 /
  手调灰底与手画图标，改为 import `package:kit/kit.dart` 与
  `package:kit/kit_ui.dart`；模型字段 `messageId` → `documentId`（`fromJson`
  兼容旧键，落盘后可按新键写）。
