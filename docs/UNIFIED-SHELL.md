# 统一应用外壳入口（`KitShell`）与 Trace 形态侧边栏

> 一句话：**主题层（`KitAppShell`）和导航层（`KitAdaptiveShell`）不再是两个下游要自己拼的入口；只声明一个 `KitShell(settings, navigation: KitShellNavigation(...))`，底座内部组装两层。手机宽度默认就能推开侧边栏（推挤式），关掉必须显式写 `KitNarrowSidebarMode.none`。**

---

## 一、为什么合并

之前下游要自己知道「还有第二层」：

```dart
KitAppShell(                         // 主题层
  settings: current,
  home: KitAdaptiveShell(            // 导航层：你得记得接
    narrowSidebarMode: KitNarrowSidebarMode.push, // 还得记得开，默认是 none
    destinations: [...],
    body: ...,
  ),
);
```

漏掉第二层，结果就是「主题、设置页都正常，但看不到侧边栏」（DayGet 实际踩过）。两层拆开还带来三个问题：

1. 能力默认关：`KitAdaptiveShell` 窄屏默认 `none`，手机只有底栏；
2. 导航层视觉要各自对主题（颜色/玻璃），双配色下容易对不齐；
3. 没有契约提示漏接。

统一入口后：

- **一行声明**：主题套系 + 要不要侧边栏/底栏 + 分组注入，底座内部组装；
- **能力默认可见**：窄屏默认 `KitNarrowSidebarMode.push`（推挤式），关闭需显式声明；
- **视觉消费 token**：导航层永远在 `KitTheme` 作用域内渲染（`system` / `mono` 双配色、玻璃、圆角、间距自动一致）；
- **旧入口保留兼容**，另给门禁提示（见第五节）。

---

## 二、统一入口长什么样

### 2.1 非路由 app（索引切分区，例如 DayGet）

```dart
KitShell(
  settings: current,
  themeOptions: myThemeOptions,          // 与之前完全一样：ThemeOptions
  appStrings: MyStrings.forLanguage,     // 可选：app 自有文案
  title: 'My App',
  navigation: KitShellNavigation(
    destinations: [
      KitNavDestination(label: '首页', icon: Icons.home_outlined, group: '应用'),
      KitNavDestination(label: '设置', icon: Icons.settings_outlined, group: '应用'),
    ],
    selectedIndex: index,
    onDestinationSelected: (i) => setState(() => index = i),
    sidebarHeader: KitSidebarProfile(title: 'My App', subtitle: '可选说明'),
    bottomBar: KitSidebarBottomBar(
      onSettings: _openSettings,
      onNew: _create,
      search: KitSidebarSearch(builder: (context, query) => _searchContent(query)),
    ),
    body: IndexedStack(index: index, children: pages),
  ),
);
```

### 2.2 路由 app（go_router `StatefulShellRoute`，例如 demo）

入口仍只声明一次（`KitShell(routerConfig: router, navigation: ...)`）；路由分支里挂底座提供的 `KitShellRoute`，只负责把分支索引绑给已经声明好的导航：

```dart
// app 入口
KitShell(
  settings: current,
  themeOptions: demoThemeOptions,
  appStrings: DemoStrings.forLanguage,
  routerConfig: router,
  navigation: KitShellNavigation(
    destinations: [...],                 // 分组 / 图标 / 角标
    sidebarHeader: KitSidebarProfile(title: 'Amazing Demo'),
    bottomBar: KitSidebarBottomBar(...),
  ),
)

// StatefulShellRoute.indexedStack(builder: ...)
HomeShell(navigationShell: navigationShell)
// → KitShellRoute(
//     selectedIndex: visibleBranches.indexOf(shell.currentIndex),
//     onDestinationSelected: (i) => shell.goBranch(visibleBranches[i]),
//     child: shell,
//   )
```

### 2.3 侧边栏入口按钮

页面里需要侧边栏入口时用 `KitSidebarButton`（对齐 Trace `SidebarLeadingButton`）：

```dart
Header(
  title: '首页',
  leading1: const KitSidebarButton(),      // 无外壳作用域时自动渲染为空
)
```

它读 `KitShellScope.maybeOf(context)`（由外壳自动挂载）：窄屏推开/收起推挤式侧栏，宽屏切换常驻侧栏折叠/展开；不再需要下游自己拼「断点判断 + `KitSidebarController.toggle()`」。

**层级规则（默认，2027-01-01 体验规范批）**：侧边栏只属于**一级页面**（各分组根页面）。
同样的 `KitSidebarButton` 放进二级及更深的页面时（所在 `Navigator` 可返回，
`canPop == true`）会自动隐藏侧栏入口、改渲染**返回按钮**（`Icons.arrow_back` +
「返回」提示，点击 `Navigator.maybePop`）—— 推挤 / 抽屉 / 常驻侧栏三种形态一致，
页面无需自己判断层级；确实需要二级页保留侧栏入口的下游可显式传
`KitSidebarButton(showOnSecondLevel: true)`（不推荐，默认必须一级显示、二级隐藏）。
二级页的左缘右滑归返回手势：推挤式侧栏的左缘唤出条在二级页（嵌套导航可返回，
或外壳路由被上层全屏路由盖住）自动停用，不再与返回手势抢手势；二级页请把返回
按钮放进页头（`KitSidebarButton` 自动就是返回，或页面自带的返回钮），左缘右滑是
系统返回手势的补充而不是唯一入口。

---

## 三、Trace 形态侧边栏

### 3.1 视觉结构

- **分组导航**：section 标题（小号灰字，大写变换）+ 每组一张 inset-grouped 卡（圆角/卡片底/发丝分隔线走 token）；
- **行**：29pt 圆角图标砖（中性底 + 符号）+ 标题 + 行尾计数（`badgeCount` 或 `trailingLabel`）；选中态 = 强调色底 tint（12%）+ 加粗 + 强调色文字/图标；
- **顶部区**：`sidebarHeader` 槽位，推荐 `KitSidebarProfile`（圆形头像/默认头像 + 名称 + 可选说明 + 可选 chevron）；**无 `subtitle` 时自动走紧凑形态**（头像 48→40、纵向内边距 12→8，约 72pt→56pt；有 subtitle 保持标准形态），下游零改动；
- **底部栏**：`KitSidebarBottomBar`（设置圆钮 48 + 搜索胶囊 + 新建胶囊「加号 + 可见文字标签」），固定在列表下方不随列表滚动，iOS 26 走 `LiquidGlass`，降低透明度/增强对比度自动回退实色；三槽位回调为 null 即隐藏；新建胶囊标签与无障碍名同源（`newTooltip`，默认 `KitStrings.sidebarNew`），可用宽 < 300（360/375 推挤侧栏、宽屏 288 侧栏）自动收一档（字号 `bodyMedium` 15→`labelMedium` 13、内边距 12→10、图标 18、间距 6→4），可用宽 < 240（横屏 iPhone 前沿安全区 62pt 后侧栏内容 226）再收极窄档（外边距 16→12、间距 8→6、新建胶囊内边距 10→8 / 图标 16 / 间距 3、搜索胶囊退化为 48pt 图标胶囊但保留「搜索」tooltip 与无障碍名）；并给搜索胶囊守住最小可用宽（常规 96 / 紧凑 84 / 极窄 48）；标签再长只在胶囊内单行省略，不挤压搜索；
- **折叠态**：宽屏可折叠成 72pt 窄 Rail，只留图标与悬停提示（底部栏折叠态隐藏；下游自定义主体 `contentBuilder(collapsed: true)` 自己渲染紧凑图标列）。
- **宽度口径（两态分开，统一由 `KitSidebar` 常量 + resolver 给出）**：
  - 宽屏常驻（`≥ breakpoint` 840）：展开态默认 `KitSidebar.defaultExpandedWidth = 288pt`（建议可调带 min 240 / ideal 288 / max 320；840 断点处内容仍剩 552pt），折叠 rail `defaultCollapsedWidth = 72pt`；
  - 窄屏临时（推挤 / 抽屉，`< 840`）：比例 `defaultNarrowWidthFraction = 0.82`，`KitSidebar.resolveNarrowWidth(availableWidth, {fraction})` = `clamp(availableWidth × fraction, 288, 360)` 再与 `max(120, availableWidth − 64)` 取小（右侧至少露出 64pt 供点按/滑动关闭；极窄屏露出 64 优先于下限 288）；参考值 `320→256 / 360→295.2 / 375→307.5 / 390→319.8 / 393→322.26 / 430→352.6 / 440→360 / 600→360 / 839→360`；
  - API：`KitShellNavigation.sidebarExpandedWidth` / `KitAdaptiveShell.sidebarExpandedWidth` / `KitPushSidebar.width` 均为 `double?` 默认 `null`（null = 走上面口径）；显式传值 = 旧语义精确宽度（宽屏 / 推挤 / 抽屉三形态共用，推挤仍按右侧露出 64pt 钳制）；新增 `sidebarNarrowWidthFraction`（默认 0.82，显式宽度优先，非法值钳制/回退不崩布局）；推挤容器 / 抽屉 / `KitSidebar.expandedWidth` 三处共用同一个实际宽；新增 `sidebarContentScrimOpacity`（`KitShellNavigation` / `KitAdaptiveShell` / `KitPushSidebar.contentScrimOpacity`，`double?` 默认 `null` = 底座口径 `KitPushSidebar.defaultContentScrimOpacity = 0.20`，显式传 0 关闭压暗）。
  - 为什么分开：桌面常驻侧栏的固定宽被原样套到手机临时推挤侧栏上时，手机 393pt 屏宽会占 65%（历史标题行还要扣外边距/内边距/菜单钮，真正可用不足 190pt）；窄屏临时侧栏本质是覆盖内容的历史抽屉，应按屏宽比例留出右侧关闭条。
  - 横屏安全区：`KitSidebar` 内部只吃前沿一侧的水平安全区并钳到至少保留 64pt 内容宽（横屏 iPhone 前沿 62pt：展开 288 → 内容 226，底栏不压扁；窄 Rail 72 只让 8 → 内容 64，图标不被裁）；竖屏 / iPad / 桌面不变。

### 3.2 搜索展开态

`KitSidebarSearch` 只提供壳与回调，**搜索内容由下游 `builder(context, query)` 注入**：

- 点搜索胶囊 → 全屏搜索页 `KitSidebarSearchPage`：顶部大标题 + 内容区 + 底栏原地；
- 搜索页底栏只有两个元素：搜索胶囊变成输入框（自动聚焦、**非空时胶囊内才出现清除 ×，只清字不退出**）+ 右侧文字「取消」按钮（`KitStrings.cancel`，四语言；热区 ≥44、与胶囊等高 48、iOS 26 同款玻璃胶囊；点取消退出搜索回侧栏）；
- **搜索页不渲染设置齿轮**：设置入口由侧栏底部栏齿轮与首页齿轮双保险承担；`KitSidebarSearchPage.onSettings` / `settingsTooltip` 仅为兼容保留并标注 `@Deprecated`，传了不生效；
- 状态 `KitSidebarSearchController`（`isPresented` / `query`）可观察；`onChanged` / `onSubmitted` 回调由下游接；
- 隐藏搜索槽位：`search: null`。

### 3.3 开合与手势

- 推挤式 `KitPushSidebar`：左缘 24pt 窄带右拖 **1:1 跟手**，松手按位移 + 速度预测落点（阈值 0.4）；侧栏或右侧露出区域左拖 1:1 跟手关闭（阈值 0.5）；点右侧露出区域关闭；**露出内容默认盖纯黑压暗遮罩**（`contentScrimOpacity` 默认 0.20，随动画进度 t 按 `opacity × t` 渐入渐出、拖动跟手同比例；遮罩只在内容区、不拦截侧栏内点击；`KitShellNavigation/KitAdaptiveShell.sidebarContentScrimOpacity` 透传，显式 0 关闭；深色同样纯黑压暗不发灰；宽屏常驻侧栏无遮罩）；收起后侧栏出可访问树（`Offstage` + `ExcludeFocus`）；动效走 `Ios26Motion.snappy`（0.35s / bounce 0.15 ≈ Trace `interactiveSpring(response: 0.34, dampingFraction: 0.86)`）；左缘手势排除页头区域（`safeAreaTop + 56`），不抢页头入口按钮；**二级页保留左缘返回手势、不做侧栏唤出**：外壳路由被上层全屏路由盖住（`ModalRoute.isCurrent == false`）或内容里的嵌套导航器可返回（`NavigationNotification.canHandlePop == true`）时，左缘唤出条不挂载（`edgeDragEnabled: false`）；二级页返回走页头返回钮 / 系统左缘右滑返回；
- 覆盖式 `KitNarrowSidebarMode.drawer`：`Scaffold.drawer`（`Drawer` 去圆角/投影、底色交给 `KitSidebar` 的 token 背景），点遮罩/条目收起；遮罩用 `Scaffold.drawer` 自带的 `DrawerController` barrier（随主题 `drawerTheme` 口径，不另叠 `contentScrimOpacity`）；与推挤式共用同一份 `KitSidebar` 内容；
- 系统返回键在推挤式打开时先收起侧栏（`PopScope`）。

### 3.5 自定义侧栏主体（`sidebarContentBuilder`）

侧栏不一定只放「目的地导航」：下游可用 `KitShellNavigation.sidebarContentBuilder`
（或 `KitAdaptiveShell.sidebarContentBuilder` / `KitSidebar.contentBuilder`）传入
`(context, collapsed) => Widget`，**替代**侧栏里的 destinations 列表（例如对话历史
列表 + 搜索 + 底部固定行）。

- 窄屏底部标签栏仍按 `destinations` 渲染（`showInBottomNavigation` 过滤规则不变）；
- 顶部 `sidebarHeader` / `footer` / `bottomBar` 等其它槽位照常；
- `collapsed == true`（宽屏折叠成 72pt 窄 Rail）时由下游渲染紧凑版；
- 在自定义主体里要收起窄屏推挤/抽屉侧栏：`KitShellScope.maybeOf(context)`
  → `!scope.isWide` 时调用 `scope.closeSidebar()`（宽屏不要折叠常驻侧栏）；
- 默认 `null` 完全保持既有 destinations 分组列表（下游零改动）。

### 3.4 与 Trace iOS 版的差异表

| 方面 | Trace iOS | 底座通用化 | 取舍理由 |
|---|---|---|---|
| 分组列表 | SwiftUI `List(.insetGrouped)` 系统绘制 | `KitSidebar` 用 token（`ios26Surfaces.cardBackground/pageBackground/separator`）手绘分组卡 + `HairlineSeparator` | 底座是 Flutter 多主题；分组卡/圆角/分隔线必须跟随 swiss/eInk/ios26 与 system/mono 两套色板，不能绑死系统 List |
| 行图标 | 29pt 圆角方块（r=7）+ 实心符号，中性灰底、主文字色 | 同尺寸同圆角（`29` / `themedCorner(7)`），底 `surfaceContainerHigh`、符号 `onSurface`；选中行用强调色 | 保留形态与尺寸；颜色改走 token 以兼容双配色/增强对比度 |
| 行尾 | 标签行显示计数，其它行显示 `chevron.right` | 目的地行显示 `badgeCount` / `trailingLabel` 计数，不画 chevron | 底座侧栏行是同级页签切换（不是 push 详情），画 chevron 会误导；`AppBottomNavigation` 也遵循同一语义 |
| 选中态 | Trace 侧栏是 push 入口，无选中高亮 | 强调色 12% tint + 加粗 + 强调色文字/图标 + `Semantics(selected)` | 底座导航是页签模型，必须有明确选中态（需求 1） |
| 资料行 | 头像 + 昵称 + 说明 + chevron（点击进资料） | `KitSidebarProfile`（可选头像/说明/onTap） | 业务文案与点击目标归下游 |
| 标签可展开组 | 标签组可展开、底部「管理标签」 | 不内置；分组由 `KitNavDestination.group` 声明 | 标签体系是 Trace 业务概念，不进底座（PRODUCT-SHELL 三条判据） |
| 底部栏 | 设置圆钮 + 搜索胶囊 + 新建菜单，48pt，`glassEffect(.regular.interactive())` | `KitSidebarBottomBar` 同布局 48pt，iOS 26 `LiquidGlass`（含降低透明度/增强对比度/透明度档位回退）；新建只留回调（可选图标/提示） | 菜单内容归下游；玻璃无障碍回退走底座既有 `LiquidGlass` 能力 |
| 搜索 | 全屏 `GlobalSearchView` 覆盖，底栏原地、胶囊变输入、右侧变 × | `KitSidebarSearchPage` 同形态；内容由 `builder(context, query)` 注入；`KitSidebarSearchController` 观察状态 | 底座只给壳与回调，搜索索引/内容归下游 |
| 抽屉开合 | `AppDrawer`：iPhone 推挤（全程 1:1 拖拽 + 预测落点 + 弹簧 0.34/0.86），iPad 不推挤，减弱动效只淡入淡出 | `KitPushSidebar` 推挤 1:1 + 预测阈值 + `Ios26Motion.snappy`；覆盖式走 `Scaffold.drawer`；宽屏常驻侧栏 | 底座同时支持宽屏常驻 + 窄屏推挤/覆盖两种模式；减动效走底座 `motionDisabled` 瞬时切换 |
| 抽屉宽度 | `min(340, 78% 屏宽)` | 窄屏默认 `resolveNarrowWidth`：0.82 屏宽夹 288–360、右侧至少露出 64pt（320 屏 → 256）；宽屏常驻展开 288、折叠 rail 72；显式 `sidebarExpandedWidth` 保持精确值（三形态共用）；`sidebarNarrowWidthFraction` 可调比例 | 宽屏常驻固定宽与窄屏临时按比例分开；显式传宽兼容既有下游与测试 |
| 打开手势 | 左缘 28pt、起点在导航栏下方 | 左缘 24pt、排除 `safeAreaTop + 56` | 同思路防抢页头入口按钮；宽度参数可配 |
| 文字 | SwiftUI 字阶 + 本地化 key | 全部走 `KitStrings` 四语言（`navSidebar` / `sidebarNew` / `search` / `searchHint` / `clear` / `close` / `settings`）；业务文案由下游 `AppStrings` 传 | 底座门禁 R10 / i18n 约定 |

---

## 四、旧入口兼容与迁移指南

旧两层入口**继续可用**，行为不变：

- `KitAppShell`（主题/文案/语言/无障碍外壳）——新增可选 `contentWrapper`（Navigator 之上再包一层）与 eInk 纸纹底；
- `KitAdaptiveShell`（宽屏常驻侧栏 / 窄屏推挤/抽屉 / 底栏）——新增 `sidebarBottomBar`、`showBottomNavigation`，默认 `narrowSidebarMode` 仍为 `none`（保持旧行为）；
- `KitPushSidebar` / `KitSidebar` / `KitSidebarAction` / `KitNavDestination` 公开 API 全部保留；`KitSidebar` 视觉升级为 Trace 形态，旧调用无需改代码；
- `KitShellRoute` 在脱离统一入口（找不到导航声明）时退化为直接渲染 `child`，不会崩。

### 迁移步骤

1. **入口**：把 `KitAppShell(settings, home: KitAdaptiveShell(...))` 改成 `KitShell(settings, navigation: KitShellNavigation(...))`；把原来传 `home` 的页面内容放进 `navigation.body`（路由 app 传 `routerConfig`，在分支外壳里用 `KitShellRoute`）。
2. **侧栏能力**：`narrowSidebarMode` 现在默认 `push`；如果产品确实不要手机侧边栏，显式写 `narrowSidebarMode: KitNarrowSidebarMode.none`。
3. **入口按钮**：页面里的自拼 `IconButton(toggle)` 换成 `KitSidebarButton`（或直接调 `KitShellScope.of(context).toggleSidebar()`）。
4. **底部栏**：把设置/搜索/新建入口接到 `KitSidebarBottomBar`（三槽位回调为 null 即隐藏），搜索内容用 `KitSidebarSearch(builder: ...)` 注入。
5. **顶部**：`sidebarHeader` 可换成 `KitSidebarProfile`（头像/名称/说明）。
6. **底部操作**：`sidebarFooterActions` 仍可用（旧样式保留）；新代码优先底部栏三槽位。

### 迁移示例（DayGet 同款）

```dart
// 旧
KitAppShell(
  settings: current,
  themeOptions: dayGetThemeOptions,
  appStrings: DayGetStrings.forLanguage,
  home: _DayGetShell(...), // 内部 KitAdaptiveShell(narrowSidebarMode: push, ...)
)

// 新
KitShell(
  title: 'DayGet',
  settings: current,
  themeOptions: dayGetThemeOptions,
  appStrings: DayGetStrings.forLanguage,
  navigation: KitShellNavigation(
    destinations: [...],
    selectedIndex: _section.index,
    onDestinationSelected: (i) => _select(DayGetSection.values[i]),
    sidebarHeader: const KitSidebarProfile(title: 'DayGet'),
    bottomBar: KitSidebarBottomBar(
      onSettings: () => _select(DayGetSection.settings),
      onNew: _openImport,
      newTooltip: s.navImport,
      newIcon: Icons.attach_file,
    ),
    body: IndexedStack(index: _section.index, children: pages),
  ),
)
```

---

## 五、门禁 R11：漏接导航层提示

`scripts/checks/layer_guard.py` 新增规则 11（`shell-missing-navigation`）：

- 扫 `apps/*/lib`（去注释、按 app 聚合）：用了 `KitAppShell(` 却找不到任何 `KitShell(` / `KitAdaptiveShell(` / `KitShellRoute(` / `KitShellNavigationView(` → 提示漏接侧边栏；
- 级别可配置：**默认 `warn`**（输出 ⚠ 提示，退出码仍 0）；`LAYER_GUARD_SHELL_MODE=error` 或 `--shell-mode error` 升级为失败；`LAYER_GUARD_SHELL_MODE=off` / `--shell-mode off` 关闭；
- 夹具测试：`kit/test/architecture/shell_guard_test.dart`（warn / error / off / 旧两层兼容 / 注释不算）。

---

## 六、实际落地验证

- demo：`apps/demo/lib/main.dart` 改用 `KitShell` + `KitShellNavigation`（侧栏分组、`KitSidebarProfile`、底部栏三槽位 + demo 搜索内容注入 `apps/demo/lib/shell/demo_search_results.dart`）；`apps/demo/lib/home_shell.dart` 退化为 `KitShellRoute` 绑定；示例页入口改用 `KitSidebarButton`。
- DayGet：合并底座最新 upstream 后迁移到 `KitShell`（详见 DayGet 仓提交与报告）。
- 门禁：`theme-guard-whitelist.tsv` 未新增；`i18n-guard-whitelist.tsv` 删除了已迁移的 `home_shell.dart` 行；R11 默认 warn，demo/DayGet 均为 0 提示。
