# 底座体验规范审计（HIG 对齐 + 浮层分类 + 侧边栏层级 + 体验流畅度）

> 2027-01-01，Amazing-APP-Base 体验规范批（董事长需求 1/2/3）。对象：`kit` UI 组件、
> 统一外壳 `KitShell` / 侧边栏、`apps/demo`；`DayGet` 特有接线只在批次报告登记，本仓不改。
> 本文先给审计清单（现状 vs 规范 vs 改法），文末列出本轮已落地项、待办与需董事长拍板的大改项。
>
> iOS 主题转场旧页残留已于 2026-12-31 晚修复并 push（`5167d6f`），本批只复核不复做。

---

## 0. 规范来源与核实状态（先说明「依据是什么」）

| 来源 | 用法 | 状态 |
|---|---|---|
| `skills/apple-design-skill/SKILL.md` + `references/` | 仓库内官方 HIG 蒸馏（components / layout / accessibility / materials-color / typography-symbols / patterns-gestures / platforms / principles） | 已通读并按路由引用 |
| `references/hig-sitemap.md` | 官方 HIG 页面索引（`alerts` / `action-sheets` / `menus` / `context-menus` / `sheets` / `popovers` / `modality` 等 slug） | 索引可用；**在线原文本轮未能重新拉取**（headless 会话无网络抓取权限：WebFetch 域名校验失败、curl 需审批） |
| `rules/COMPONENT_SPEC.md` §13、`rules/KIT-NOTES.md` | 仓库前几轮已核实的 iOS 26/27 实测数值与决定（alert 284pt 宽 / 32 连续圆角 / 48pt 实心胶囊 / 27pt 图标砖 / 52pt 行高 / 63×28 开关 / 四态对比度…） | 引用，本轮未改这些既有实测值 |
| 本轮代码现状 | `kit/lib/src/ui/**`、`apps/demo/lib/**` 逐文件读码 | 已盘点 |

**如实声明**：浮层分类规则中，凡 `references/` 有原文出处的（组件清单、44pt 热区、
对比度、Dynamic Type、菜单符号在左 / 可用性变暗 / 子菜单最多一层、手势返回必须有返回按钮
等）是 grounded；`alerts / action-sheets / menus / popovers / sheets` 的完整官方条目本轮
**没能联网复核**，下表规则沿用 sitemap 的归类与仓库已落地决定。标「待联网复核」的条目，
联网恢复后需按 HIG 原文再核一次数值/措辞，不凭记忆改既有数值。

---

## 1. 浮层分类规则（Alert / Action Sheet / Menu / Sheet / Popover 各归其位）

| 类别 | 何时用（核心判据） | 何时不该用 | grounding |
|---|---|---|---|
| **Alert（弹窗）** | 必须让人知晓或确认的关键信息/后果性动作（删除确认、不可逆操作、权限/同意、强制更新）；按钮少（取消 + 主操作；破坏性用 destructive 角色且**不作默认/不加粗**）；正文短 | 让用户从多个选项里挑一个；列出多个平级动作；展示可编辑表单 | `components.md` Buttons（Primary 不给破坏性、每屏 1–2 个、44pt）；`accessibility.md`；仓库已核实 `KIT-NOTES.md` alert 段 |
| **Action Sheet（动作表）** | 从一个任务上下文里**选动作**（取消提醒 / 修改时间…）、确认破坏性动作、破坏性项单独标红 + 独立取消 | 关键信息告知（用 Alert）；少量互斥设置项（用 Menu） | sitemap `action-sheets`（**待联网复核**原文措辞） |
| **Menu（下拉 / 上下文菜单）** | 少量互斥选项（当前项带勾选）、一组动作；触发于工具栏按钮或**设置行（pull-down）**；不可用项显示变暗；符号在标题左侧；子菜单最多一层；点选即生效 | 需要连续确认的高风险变更；大段表单 | `components.md`（工具栏/Menus 引用）；`KIT-NOTES.md` 菜单段（已核实） |
| **Sheet（半屏/整屏面板）** | 自成一体的一次任务：多字段输入、会员升级/功能导览、富内容；可下滑关闭 | 一句话确认（用 Alert）；少量互斥选项（用 Menu） | sitemap `sheets` / `modality`（**待联网复核**） |
| **Popover（气泡浮层）** | iPad / regular 宽度下锚定到触发控件的小浮层，点外部收起 | 手机 compact 宽度（改用 Sheet 或 Menu） | sitemap `popovers`（**待联网复核**） |

---

## 2. 逐处浮层清单（该是菜单/动作表的别做成弹窗）

| # | 位置 | 现状 | HIG 判定 | 改法 / 状态 |
|---|---|---|---|---|
| 1 | `kit/.../settings/settings_screen.dart` 主题风格 / 深浅模式 / 界面语言 | 点行弹 `SelectDialog`（选项列表 + 取消/确认；非 immediate） | 少量互斥选项 + 行内已有当前值 → 应为 **Menu**（pull-down） | **本轮已改**：iOS 26 走 `SimpleMenuAnchor` + `AppSettingsRow`（当前项勾选、点选即生效）；非 iOS 主题保留原 `SelectDialog` |
| 2 | `apps/demo/lib/settings/demo_settings_page.dart` 本地 AI 演示「模拟状态 / 路由策略」 | 点行弹 `SelectDialog(immediate: true)` | 同上，少量互斥选项 → **Menu** | **本轮已改**：iOS 26 走 `SimpleMenuAnchor` 菜单行；其它主题保留原 immediate 选择框 |
| 3 | `apps/demo/lib/todo/todo_chat_page.dart` `_setTodoReminder`（取消提醒 / 修改时间 / 关闭） | 裸 `AlertDialog`（M3）三按钮，iOS 26 下也是 M3 弹窗 | 一个任务上下文的**动作选择** → **Action Sheet**（或菜单），不该是 Alert | **未改，待办**：底座缺 `KitActionSheet`（见 §5 大改项 1）；demo 该处还有硬编码中文，需走 `DemoStrings` |
| 4 | `apps/demo/lib/capture/capture_preview_dialog.dart` 捕获结果预览 | 裸 `AlertDialog`（M3 壳 + M3 按钮），iOS 26 下也是 M3 样式 | 弹窗内容应走底座 iOS 26 玻璃弹窗外壳；多字段编辑长期可考虑 Sheet | **本轮已改**：iOS 26 分支走 `kitDialogShell` + `Ios26AlertButtonBar`（标题/正文/胶囊按钮），非 iOS 保持 `AlertDialog`；文案去重保持 `i18n` 基线不增行 |
| 5 | `apps/demo/lib/todo/todo_chat_page.dart` AI 同意弹窗 | iOS 26 已走 `ConfirmDialog`；非 iOS 保留 `AlertDialog`（`ui:allow-raw`） | 首次使用前的关键同意 → **Alert**（合理） | 符合；保留 |
| 6 | `apps/demo/lib/gallery/gallery_page.dart` 组件目录 | 逐个演示 `ConfirmDialog / SelectDialog / DeleteConfirmDialog / InputDialog / UpgradeSheet` | 这是组件样板页，故意展示全部弹窗 | 保留（文档注明样板用途） |
| 7 | `kit/.../components/ai_providers.dart` 供应商 / 模型选择（`showDialog`） | 选择弹窗（单选列表） | 选项多（模型目录可达十余项）可留在选择页/弹窗；若选项 ≤4 更适合 Menu | **待办/评估**：模型列表超过菜单容量，保留弹窗合理；供应商 4 项可评估改菜单（避免一刀切） |
| 8 | `kit/.../membership/upgrade_sheet.dart`、`onboarding/feature_intro_sheet.dart` | `showModalBottomSheet` | 自成一体任务 → **Sheet**（合理） | 符合；动效/材质见 §4 动效（待改） |
| 9 | `kit/.../components/update_dialog.dart` | `showDialog(UpdateDialog)` | 强制/提示更新需确认 → **Alert**（合理） | 符合 |
| 10 | `kit/.../dialogs.dart` `LoadingDialog` | 模态加载弹窗 | 模态进度可接受；阻塞态必须给出说明 | 符合（小项：可选改为非模态遮罩，见 §4） |
| 11 | `kit/.../feedback.dart` `showAppNotice`、`action_toast.dart` | 浮动提示 / 撤销 toast | 瞬时反馈非模态 → 不入上面五类 | 符合 |
| 12 | `kit/.../rich/kit_selection_menu.dart` 选区横排菜单 | `TextSelectionToolbar` + 玻璃胶囊，44pt、17pt、项间发丝 | 选区上下文菜单 → **上下文菜单 / 横排菜单**（符合；菜单项文案由调用方给） | 符合 |
| 13 | iPad / regular 宽度锚定浮层 | 底座无 Popover 组件（统一用菜单/弹窗/Sheet 兜底） | regular 宽度可用 Popover 承载二级内容 | **缺口**，见 §5 大改项 2 |

---

## 3. 弹窗视觉 iOS 化（现状 vs 规范 vs 改法）

| 项 | 现状（代码位置） | 规范（来源/既有核实值） | 改法 / 状态 |
|---|---|---|---|
| 外壳宽度 | `dialog_shell.dart`：宽 `min(屏宽-80, 284)` | iOS 原生 alert 约 270–284pt（前轮已核实） | 已对齐 |
| 圆角与材质 | `tokens.shapes.extraLarge`（32 连续圆角）+ `LiquidGlass(blur 40, tint=elevatedSurface, 0.84/0.86)`；增强对比度 0.96；降低透明度回退不透明 | 玻璃只用于功能浮层；Dark Mode 用提升色表达层级 | 已对齐 |
| 遮罩 | `app_theme.dart` ios26 `dialogTheme.barrierColor` 黑 0.14 浅雾 | iOS 26 弹窗背后仍可辨认内容 | 已对齐（前轮核实） |
| 标题/正文 | `ConfirmDialog`：17pt w600 居中、正文 14pt 灰居中；`SelectDialog` / `InputDialog`：标题 17pt w600 **左对齐**、正文左对齐 | HIG alert 文案层级；标题对齐方式需以官方 iOS 26 `alert-ios` 图为准 | **不一致，待联网复核**：同族弹窗标题对齐两套（居中 vs 左对齐），核实后统一（本轮未改，不动既有实测值） |
| 按钮层级 | `Ios26AlertButtonBar`：并排等宽高 48pt 平坦实心胶囊；取消/破坏性 = 中性胶囊 + 黑/红字；确认 = 蓝底白字（增强对比度走四态）；破坏性**不加粗**、非破坏性确认加粗 | HIG Buttons：Primary 不给破坏性；每栏一个主操作；44pt 起（此处 48 更高） | 已对齐（H1 提交 `9881800` 锁定） |
| 长文案 | 胶囊内 `FittedBox(scaleDown)` 不折行 | 避免截断/溢出 | 已对齐 |
| 间距 | 标题区 `fromLTRB(20,22,20,0)`；按钮栏 `fromLTRB(16,20,16,16)`；取消/确认间距 10 | 8pt 网格 | 基本对齐（10pt 间距为实测近似，保留） |
| 选择列表（非 iOS 或复杂清单） | `SelectDialog` ios26：灰底分组列表 + 蓝勾 + 取消/确认横排 | 单选用文字行 + 右侧勾（不用 Radio 圆点） | 已对齐（H1/H3） |
| 输入弹窗 | `InputDialog` ios26：左对齐标题 + 填充输入框 + 胶囊按钮栏 | 输入表单靠近弹窗尺寸上限可上滚 | 已对齐；**未 autofocus**（见 §4-A） |
| 安全区 | `kitDialogShell` 仅用 `viewInsets.bottom`，未考虑横屏/顶部安全区 | 内容不得被灵动岛/状态栏遮挡 | **待办**：短横屏下 32pt 边距可能进入状态栏区域，建议改为 `MediaQuery.paddingOf` 合成边距（本轮未改，需真机/横屏截图验证） |
| 动效 | 弹窗路由默认 `showDialog` 转场；`dialog_shell` 曾用 320ms `AnimatedPadding` 避让键盘 | Apple 节奏见 `motion.dart` `Ios26Motion` | 键盘避让已改直接跟随 `viewInsets`（见 §4-A）；弹窗进出场曲线是否用 `Ios26Motion.smooth` 待复核（Flutter `DialogRoute` 默认 fade+scale） |

---

## 4. 导航 / 控件 / 无障碍逐项

| 项 | 现状 | 规范（来源） | 改法 / 状态 |
|---|---|---|---|
| 导航栏 / 工具栏（`header.dart`） | iOS 26：56pt、玻璃圆钮 44pt、相邻圆钮并组成胶囊、trailing 主操作 prominent 胶囊每栏最多一个、滚动后 `glassBackdrop` 内联标题 + `ScrollEdgeEffect` | `components.md` Toolbars：三区（leading/center/trailing）、主操作 trailing、不相对于内容做重底色 | 已对齐；**侧边栏入口层级本轮已改**（见下条） |
| 侧边栏入口层级 | `KitSidebarButton` 以前在任何页面都显示侧边栏入口；demo 只有示例页挂入口 | 侧边栏属于顶层导航容器（`components.md` Sidebars）；二级页应只留返回（`patterns-gestures.md`：层级导航必须保留返回按钮） | **本轮已落地**：`KitSidebarButton` 在导航栈可返回（二级页）自动改渲染返回按钮（`showOnSecondLevel` 默认 false，可配）；推挤 / 抽屉 / 常驻三形态一致；`KitPushSidebar` 左缘唤出条在二级页自动停用（`ModalRoute.isCurrent == false` 或嵌套导航 `NavigationNotification.canHandlePop`），**二级页不做侧栏手势唤出**，左缘右滑留给返回；demo 示例 / 对话 / 目录三个分组根页统一挂侧栏入口 |
| 列表行（`AppSettingsRow` / `AppListItem`） | 单行 52pt、图标砖 27、灰值同行右对齐（maxWidth 150）、小灰 chevron；分隔线 0.5pt 左缩进 57 右 20；按压高亮无波纹 | `components.md` Lists：行文简洁、选中/勾选反馈；触控 ≥44pt | 已对齐；副作用核对：设置行值对齐与长语言 FittedBox 既有测试保留 |
| 开关（`toggle_row.dart`） | 63×28 胶囊轨道 + 36×25 白色旋钮，关闭系统灰 3，开启系统绿 | 前轮按系统设置实测值（`ios-controls-v3`）；≥44pt 热区 | 已对齐 |
| 分段控件（UISegmentedControl 对应物） | 底座无独立分段控件；互斥筛选由 `KitFilterChipRow` / `SelectDropdown` / `SimpleMenuAnchor` 承担 | `components.md` 未含分段控件；HIG `segmented-controls`（**待联网复核**） | **缺口**：少量互斥选项已用菜单/下拉/胶囊筛选覆盖；若产品要 iOS 分段控件外观，见 §5 大改项 3 |
| 上下文菜单 | 文本选区有 `KitSelectionMenu`；列表行无通用长按上下文菜单（demo 用 `ActionMenuRow` / 菜单按钮 / 左滑删除） | HIG `context-menus`（**待联网复核**）；菜单子层最多一层 | **缺口**，见 §5 大改项 9 |
| 手势返回 | `Ios26PageTransitionsBuilder` 继承 Cupertino 转场保留左缘右滑；`KitPushSidebar` 左缘唤出条本轮在二级页停用 | `patterns-gestures.md`：层级导航保留返回按钮，边缘手势是补充不是唯一入口 | 已对齐 / 本轮已改；**待验证**：嵌套 Navigator 内推二级页的返回手势与唤出条不抢手势（新增 `sidebar_level_test.dart` 覆盖，待跑） |
| 安全区 | Header 仅 top；底栏 `safeBottom+8`；聊天输入底边留 `safeBottom+86` 避让悬浮底栏；弹窗边距见 §3 | dynamic island / Home 指示条 | 大部分已对齐；弹窗横屏安全区待办 |
| 动态字体 | 200% 下：图标 `applyTextScaling`（固定色块徽章显式关）、最小高度随文字长高、StatsCard 转单列、CardTitle 尾部换行、Bold Text 经 `accessibleFontWeight` | `accessibility.md`：支持 ≥200%、最小 11pt、避免截断 | 已对齐（前轮落地 + 既有测试）；新菜单行用 `bodyLarge` 随文字缩放，尺寸自适 |
| 深色模式 / 双配色（system / mono） | 所有组件读 `tokens.ios26Chrome` / `ios26Surfaces` / 四态 `Ios26Colors`，无 palette 分支；mono 仅换色板（危险红/成功警告按最小语义保留） | `materials-color.md`：颜色语义一致、深浅 + 增强对比度各自查；不要只靠颜色 | 已对齐；本轮新增菜单行 / 捕获预览 / 侧栏返回钮全部走既有 token，无新颜色常量 |
| 双配色一致性核对 | `SimpleMenuAnchor` 复用 `SimpleMenuButton` 的 `_ios26MenuStyle`；选中勾颜色 `colorScheme.primary`（mono 下为单色）；`Ios26AlertButtonBar` 走 chrome 四态 | 同上 | 符合（待测试确认） |

---

## 5. 体验流畅度逐项（问题 / 根因 / 改法 / 证据）

### A. 输入键盘避让跳变

| # | 问题 | 根因 | 改法 / 状态 | 证据 |
|---|---|---|---|---|
| A1 | iOS 26 弹窗里点输入框，弹窗先冲高再回落 | `kitDialogShell` 用 `AnimatedPadding` 再动一次 320ms，而系统键盘已逐帧改 `MediaQuery.viewInsets` —— 两段动画叠加 | **本轮已改**：ios26 弹窗外壳改直接 `Padding` 跟随 `viewInsets`（`dialog_shell.dart`） | 代码改动；待模拟器录屏/实测 |
| A2 | `ChatComposerBar(liftForKeyboard: true)` 自绘宿主输入栏跳变 | 同上：`AnimatedPadding`（250ms）叠在系统键盘 inset 动画上，且 0/非0 切换时长 180/250 会中途换时长 | **本轮已改**：直接 `Padding(bottom: inset)` 跟随（`chat_composer_bar.dart`） | 代码改动；demo 未见 `liftForKeyboard: true` 调用点（下游用），需下游真机验证 |
| A3 | demo 对话页 / 本地 AI 页输入 | 使用 `Scaffold.resizeToAvoidBottomInset` 默认 + 底部 `ComposerField`，随 `viewInsets` 逐帧收缩 | 符合，未改 | — |
| A4 | `InputDialog` 打开后不自动聚焦 | `TextField` 无 `autofocus`，用户需再点一次输入框；不跳变但多一步 | **待评估**：是否 autofocus 需按「弹窗用于输入」场景决定（HIG 模式：输入框弹窗一般可自动聚焦），本轮未改 | 代码现状 |
| D | DayGet 特有接线（选句弹提问框、标注输入键盘态） | 在 DayGet 侧 | **只登记报告，不在本批改 DayGet** | 见批次报告 |

### B. 标注浮层跳变

| # | 问题 | 根因 | 改法 / 状态 | 证据 |
|---|---|---|---|---|
| B1 | 划选/高亮后正文整体重排、滚动位置或选字状态可能闪动 | `AnnotatableRichTextState._resetSelection()` 通过递增 `_selectionEpoch` 换掉 `SelectableText.rich` 的 `Key`，整棵 `SelectableText` 被重建 | **待办（中型改动）**：改为保持 key 稳定、仅由 `EditableText` controller/selection 折叠选区，避免重建；需核对 `annotatable_rich_text` 既有测试与 DayGet 迁移 | `annotatable_rich_text.dart` `_resetSelection` / `ValueKey('selectable-$_selectionEpoch-…')` |
| B2 | 展开/收起标注详情时下方内容瞬间位移 | 展开面板直接插进 `Column`（无高度动画），`SizedBox(6)` 硬切 | **待办**：用 `CollapsibleSection`（ios26 走 `Ios26Motion.standard`，减动效 dissolve）包裹 `AnnotationExpansionPanel`；需改测试 | `annotatable_rich_text.dart` build 里 `if (expanded != null) ...` |
| B3 | 选区横排菜单位置/材质 | `KitSelectionMenu` 用 `TextSelectionToolbar` 优先选区上方、空间不足翻下方，玻璃胶囊 regular，44pt，拖动中由 Flutter 隐藏 | 符合，未改 | `kit_selection_menu.dart` |
| D | DayGet 特有（提问框浮层高度/滚动余量/键盘总遮挡上报） | DayGet `AnnotationComposer` 接线 | **只登记报告**；底座侧已有建议（见报告） | 见批次报告 |

### C. 动画曲线 / 时长

| # | 项 | 现状 | 规范 / 判据 | 改法 / 状态 |
|---|---|---|---|---|
| C1 | 页面转场 | `Ios26PageTransitionsBuilder`（standard 320ms / smooth 视差）+ demo `buildRouteTransition`；`5167d6f` 已修旧页残留 | HIG Motion：iOS 26 标准 320ms smooth spring | 已修（不在本批重复）；本批复核代码路径无回退 |
| C2 | 侧栏开合 | `Ios26Motion.snappy` 弹簧；跟手 1:1 + 速度预测；减动效瞬时 | `motion.dart` | 符合 |
| C3 | `UpgradeSheet` / `FeatureIntroSheet` | `showModalBottomSheet` 默认 M3 转场曲线（约 250ms） | iOS 26 面板应走 Apple 节奏 | **待办**：给底部 sheet 统一 `sheetAnimationStyle` / 自定义 `Ios26Motion.smooth` 进出场；改动面中等，需截动效帧验证 |
| C4 | `CollapsibleSection` / `AnimatedContentSwitch` | 已按 `Ios26Motion.standard/quick` + 减动效 dissolve | `motion.dart` 注释 | 符合 |
| C5 | 隐式动画散点 | `toggle_row` / `bottom_navigation` / `kit_sidebar` 等 `AnimatedContainer/AnimatedSwitcher` 是否全部走 `motionDuration`/`ios26MotionDuration` | HIG Motion / 减动效 | 抽查后未见新增硬编码时长；**逐组件复核留待后续** |

### D. 布局间距 / 对齐不一致（逐屏）

| 屏 | 现状 | 发现 | 改法 / 状态 |
|---|---|---|---|
| `SettingsScreen` iOS 26 | 大标题 34、分组标题 `fromLTRB(28,22,28,8)`、卡片外边距 16 + 行内边距 16 = 内容起点 32；分隔线左缩进 57 | 分组标题 28 与卡片文字起点 32 差 4pt（属实测近似值） | 记录，未改（改会动既有实测规范） |
| demo 示例 / 目录 / 对话 / 设置 | 大标题页顶部 `top + 56 + 4`；Header leading 12 / trailing 12 | 本轮对话 / 目录页新增 leading 侧栏钮后，标题居中会在剩余空间里居中（`_HeaderLayoutDelegate` 先量左右再夹），不会压住；需截图复核 | 本轮已加；**待截图复核** |
| demo 组件目录（gallery） | 头部与卡片自带 padding 16 | 与设置页一致 | 符合 |
| `AppSettingsRow` 新建菜单行 | 菜单行复用同一行结构（行高 52 / chevron / 值），浮层与 `SimpleMenuButton` 同圆角（外 20 / 内 14 同心） | 菜单弹出位置由 `MenuAnchor` 贴行动画 | 本轮已改；**待截图复核** |
| demo 捕获预览 | iOS 26 改 `kitDialogShell`（标题 17 / 正文行间距 6~14 / 胶囊栏） | 与其它 alert 同壳 | 本轮已改 |

---

## 6. 本轮已落地改动一览

| 文件 | 改动 |
|---|---|
| `kit/lib/src/ui/shell/kit_shell_scope.dart` | `KitSidebarButton.showOnSecondLevel`（默认 false）；二级页自动改返回按钮 |
| `kit/lib/src/ui/shell/kit_adaptive_shell.dart` | `NavigationNotification` 监听 → 嵌套二级页停用推挤侧栏左缘唤出 |
| `kit/lib/src/ui/shell/kit_push_sidebar.dart` | 外壳路由非当前（被盖住）时左缘唤出条不挂 |
| `kit/lib/src/ui/components/menu.dart` | `_ios26MenuStyle` 抽出 + `SimpleMenuAnchor`（任意触发器下拉菜单） |
| `kit/lib/src/ui/settings/settings_screen.dart` | iOS 26 三个选择行改菜单（含主题权益闸门 `canChangeThemeStyle` 保留） |
| `apps/demo/lib/settings/demo_settings_page.dart` | iOS 26 本地 AI 演示状态 / 策略改菜单 |
| `apps/demo/lib/capture/capture_preview_dialog.dart` | iOS 26 捕获预览走 `kitDialogShell` + `Ios26AlertButtonBar` |
| `apps/demo/lib/catalog/catalog_page.dart`、`todo/todo_chat_page.dart` | 分组根页补侧边栏入口（与示例页一致） |
| `kit/lib/src/ui/components/dialog_shell.dart`、`chat_composer_bar.dart` | 键盘避让去二次动画 |
| `kit/test/ui/sidebar_level_test.dart`（新，2 例）、`settings_picker_menu_test.dart`（新，3 例） | 新增测试；`apps/demo/test/todo_chat_page_test.dart` iOS 26 切主题用例改菜单交互 |
| `docs/UNIFIED-SHELL.md`、`rules/COMPONENT_SPEC.md`、`rules/KIT-NOTES.md`、`CHANGELOG.md` | 同步用法与规则 |

## 7. 待办与需董事长拍板的大改项

| # | 项 | 为什么算大改 / 风险 | 建议 |
|---|---|---|---|
| 1 | 新增 `KitActionSheet` 并替换 demo 提醒三选一弹窗 | 新组件 + 交互（底部弹出、破坏性红、取消独立胶囊、减动效）+ 测试；下游可能已有自己的动作弹窗 | 建议做 `KitActionSheet.show(context, actions: [...])`，iOS 走底部动作表，非 iOS 走 M3 底部 sheet；demo 提醒项先切 |
| 2 | iPad / regular 宽度 Popover 浮层 | 底座无锚定浮层能力；牵涉定位/旋转/点外收起/多主题 | 需要时单独做 `KitPopover`，或先统一用菜单替代 |
| 3 | 新增 `KitSegmentedControl`（UISegmentedControl 等价物） | 新视觉组件 + 三主题 + 四态 + 动画 | 目前筛选/互斥选项已被 Chip / 菜单 / 下拉覆盖，无强需求可暂缓 |
| 4 | `AnnotatableRichText` 选区重置不重建 + 展开面板动画（§4-B1/B2） | 动富文本选区状态机，影响 DayGet 迁移与既有测试 | 下一批单独做，先在模拟器录屏对比 |
| 5 | 底部 Sheet 转场与材质统一走 `Ios26Motion` + iOS 26 玻璃面板外观 | 影响 UpgradeSheet / FeatureIntroSheet 及下游使用中的 sheet | 单独小批，带动效截帧验证 |
| 6 | 弹窗标题对齐统一（居中 vs 左对齐）+ 安全区合成边距 | 需按 HIG 官方 iOS 26 页面复核，不能凭记忆改 | 等联网恢复后核对原文，再统一 |
| 7 | `InputDialog` 是否 autofocus、弹窗进出场曲线对齐 `Ios26Motion` | 改变现有输入弹窗行为/观感 | 拍板后小改 |
| 8 | 列表行上下文菜单（长按）通用组件 | 新交互组件，影响触摸/读屏/桌面右键 | 需要时再加 |
| 9 | 真 Liquid Glass / 原生 UIKit 控件嵌入 | 前一轮审计已列入待拍板（`docs/IOS_THEME_ALIGNMENT_20261228.md` §5），改动面最大 | 维持前结论：建议只做单控件 PoC |
| 10 | DayGet 特有接线问题 | 不在本仓改 | 见批次报告的 DayGet 登记表 |
