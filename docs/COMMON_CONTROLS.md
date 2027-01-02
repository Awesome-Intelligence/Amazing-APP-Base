# 通用控件补充：无底色图标钮 / 半屏浮层 / 左滑删除 / 可移除芯片 / 标注卡片槽位（2027-01-02）

> 来源：DayGet 去重审计（下游自造了一堆 `IconButton` / `showModalBottomSheet` /
> `Dismissible` 红底 / `InputChip` / 标注卡片；回流到底座成公共组件）。
> 全部走 `KitTheme` token、`themedIcon`，无自定义颜色分支。

## `KitIconButton`（`kit/lib/src/ui/components/kit_icon_button.dart`）

无底色（plain）图标按钮：返回、设置、附件、更多菜单等工具栏 / 页头 / 列表行尾的
纯图标操作（有实心圆底的发送 / 主操作用 `FilledIconButton`）。

| 参数 | 说明 |
|---|---|
| `icon` | 图标（经 `themedIcon`，iOS 26 换 SF Symbols 变体） |
| `onPressed` | `null` 即禁用：图标压暗（`themedDisabledContentColor`），读屏 `enabled: false` |
| `tooltip` | 必填：无障碍标签 + 悬停提示 |
| `iconSize` | 图标尺寸，默认 22 |
| `color` | 覆盖图标颜色；默认 `onSurface` / 禁用压暗 |
| `minSize` | 最小热区，默认 44（HIG Buttons / Accessibility ≥ 44×44pt） |

始终输出 `Tooltip` + `Semantics(button, enabled, label)`。

iOS 26 页头（`KitHeader` / `Header` 的 leading / action 槽位）里的 `KitIconButton`
与 raw `IconButton` 同口径自动套 44pt 玻璃圆钮（保留调用方 Key / tooltip / 禁用压暗）。

## `KitBottomSheet`（`kit/lib/src/ui/components/kit_bottom_sheet.dart`）

底部半屏浮层统一封装（`KitBottomSheet.show<T>(context, builder: ...)`），替代下游
手拼 `showModalBottomSheet` + `ui:allow-raw`：

- 顶部圆角 24 + 拖拽把手（`showHandle`，HIG Sheets / Grabber）；
- 实底 `colorScheme.surface`（不用半透明 `surfaceVariant`，避免透出下方输入栏）；
- 最大宽 `maxWidth`（默认 560）、最大高 `min(屏高 × maxHeightFactor, 屏高 − 键盘 − 顶部安全区 − 8)`
  （默认 0.62、下限 `minHeight` 180），超出内部滚动；
- 键盘弹起贴键盘上沿（`viewInsets.bottom` 让位）；底部 `SafeArea` 避 Home 指示条；
- 遮罩 `scrim` 12% 轻遮罩；`isDismissible` / `enableDrag` 可关；
- `onHeightChanged` 上报「浮层实际高度 + 键盘高度」（底部被遮住的总高度），
  调用方据此把划选句 / 关键内容滚到可见区居中；
- `contentPadding` 默认 `EdgeInsets.fromLTRB(16, 10, 16, 10)`（`themedInsets`）。

## `KitSwipeDelete` / `KitSwipeDeleteBackground`（`kit/lib/src/ui/components/swipe_delete.dart`）

列表条目左滑删除统一封装：`Dismissible(endToStart)` + 红底白字背景（`colorScheme.error` /
`onError`、`tokens.shapes.medium` 圆角、图标 + 文案靠右）。`KitSwipeDelete` 接收
`dismissKey`（稳定唯一）/ `label`（可见文案 + 读屏）/ `onDelete` / `child` /
`backgroundKey` / `confirmDismiss`（可选：返回 true 才完成滑出并触发 `onDelete`，false 弹回不删；不传直接删）。落盘由调用方在 `onDelete` 里处理。

## `KitRemovableChip`（`kit/lib/src/ui/components/removable_chip.dart`）

可移除的内容芯片（替代 Material 原生 `InputChip`）：前置图标 + 单行标签 + 尾部
删除钮；整颗胶囊最小高 44pt，删除钮 44×44 热区（`deleteKey` 可定位）；
`onDeleted: null` 为禁用态（压暗 + 读屏 `enabled: false`）；`deleteTooltip` 必填。

## 标注组件槽位扩展（不破坏既有调用方）

- **`AnnotationExpansionPanel`**：新增可选 `leading`（如「高亮」徽章）、`status`
  （状态小字标签）、`trailing`（替代默认「删除」按钮，如收进 ⋯ 菜单）、
  `showQuestionLabel`（false 时问题作为加粗主标题、不带「问题」标签）、
  `answerBuilder`（自定义答案渲染，如结论 / 依据分层）、`noAnswerBuilder`（有提问
  未回答时的自定义状态块，如重试按钮 / 生成中）、`noAnswerText`、
  `highlightBody`（纯高亮正文区）、`footerActions`（底部操作行）、`onTap`、
  `padding`、`quoteStyle`。默认参数下渲染与之前完全一致。
- **`AnnotationBadgeChip`**：`number` 改为可选（`null` = 无编号单行入口）、新增
  `supporting`（标题下方辅助行，如纯高亮前后文）、`trailing`（行尾状态 / 箭头）、
  `onLongPress`、`expand`（占满父宽）。

## `AiProviderSettingsPanel`：预设下自定义模型 ID

- `AiProviderSettingsController.selectCustomModelId(modelId)`（kit-agent）：非自定义
  端点下手动指定目录外的模型 ID（不校验目录、空串忽略；持久化在 `modelId` 槽）；
  自定义端点仍走 `setCustomModelId`。
- `AiProviderSettingsPanel(allowCustomModel: true, customModelLabel: ..., customModelTitle: ...,
  customModelHint: ...)`：模型选择弹窗末尾出现「自定义模型…」入口（`ValueKey('ai_model_picker_custom')`），
  点开 `InputDialog` 手填模型 ID；默认关闭，既有调用方不变。文案缺省用
  `KitStringsAiProviders.selectCustomModel`（四语言）。
