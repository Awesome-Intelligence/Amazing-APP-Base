import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_extra.dart';
import '../../settings/theme_enums.dart' show ThemeStyle;
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import '../../theme/motion.dart';
import '../components/surfaces.dart';

/// 侧边栏 / 自适应导航共用的目的地模型。
///
/// 不放进路由分支号：底座不知道 app 用的是 go_router 分支还是自定义索引，
/// [group] 只决定侧栏里在哪一段前画分组标题。底栏形态下分组标题自然忽略
/// （底部标签栏本就不显示分组），所以 app 只需维护这一份目的地列表。
@immutable
class KitNavDestination {
  const KitNavDestination({
    required this.label,
    required this.icon,
    this.selectedIcon,
    this.badgeCount,
    this.group,
    this.tooltip,
    this.trailingLabel,
    this.showInBottomNavigation = true,
  });

  final String label;
  final IconData icon;
  final IconData? selectedIcon;

  /// 是否出现在窄屏底部标签栏（默认 `true`，保持向后兼容）。
  ///
  /// 设为 `false` 表示「侧栏专属」目的地（例如设置页）：宽屏 / 推挤 / 抽屉的
  /// 侧栏照常列出（索引、选中态不变），窄屏底栏过滤掉它。当前页恰是侧栏专属项时
  /// 底栏不高亮任何一项；点底栏项仍回调它在这份 [KitNavDestination] 列表里的原始索引。
  final bool showInBottomNavigation;

  /// 未读 / 待办角标；null 或 `<= 0` 不显示，超过 99 显示 `99+`。
  final int? badgeCount;

  /// 分组标题。**连续**相同的 group 归为一组，不跨段合并 ——
  /// 合并会改变条目视觉顺序，导致侧栏位置与路由分支对不上。
  final String? group;

  /// 折叠成窄 Rail 时的悬停提示；null 时用 [label]。
  final String? tooltip;

  /// 行尾可选说明（如 Trace 侧栏标签计数之外的档位文案）；
  /// 给了就显示在行尾，与 [badgeCount] 二选一（[badgeCount] 优先）。
  final String? trailingLabel;
}

/// 侧栏底部固定操作（设置、通知、会员入口等），不参与目的地选中索引。
@immutable
class KitSidebarAction {
  const KitSidebarAction({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.badgeCount,
    this.selected = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final int? badgeCount;
  final bool selected;
}

/// 通用侧边栏：Trace iOS 同款形态的通用组件（业务无关，声明式配置）。
///
/// 展开态对齐 iOS 系统「设置 / 侧边栏」的分组列表形态：
/// - **分组导航**：section 标题（小号灰字、大写变换）+ 每组一张 inset-grouped 卡
///   （圆角 / 卡片底色 / 发丝分隔线全部走 `KitTheme` token）；
/// - **行**：29pt 圆角图标砖（中性底 + 符号）+ 标题 + 可选行尾计数（Trace 计数位）
///   + 明确选中态（强调色底 tint + 加粗 + 强调色文字）；
/// - **顶部区**：`header` 槽位可放 app 名 / 头像（推荐 [KitSidebarProfile]）；
/// - **底部栏**：`bottomBar` 槽位可放 [KitSidebarBottomBar]（设置圆钮 + 搜索胶囊 +
///   新建圆钮，玻璃功能层），固定在列表下方不随列表滚动；
/// - **折叠态**：宽屏可折叠成 72pt 窄 Rail，只留图标 + 悬停提示。
///
/// 宽度口径分两套（不要把宽屏常驻的固定宽原样套到手机临时侧栏上）：
/// - **宽屏常驻（≥ 断点）**：展开态固定 [defaultExpandedWidth] = 288pt
///   （建议可调带 min 240 / ideal 288 / max 320，落在 iPad 侧栏常见 240–320
///   带内；840 断点处内容仍剩 552pt）；折叠 rail 固定 [defaultCollapsedWidth]
///   = 72pt（44pt 热区 + 两侧留白，对齐 M3 navigation rail 72–80 带）。显式传
///   `sidebarExpandedWidth` 时保持精确值（旧语义）。
/// - **窄屏临时（推挤 / 抽屉，< 断点）**：按可用宽度比例 [defaultNarrowWidthFraction]
///   = 0.82 计算，并夹在 [narrowMinWidth] 288 ~ [narrowMaxWidth] 360 之间，
///   再与「右侧至少露出 [narrowMinRevealWidth] 64pt 供点按关闭」取小；统一由
///   [resolveNarrowWidth] 求出，推挤容器 / 抽屉 / 侧栏本体三处共用同一个数。
///   窄屏临时侧栏本质是覆盖在内容上的历史抽屉，应与宽屏常驻的固定宽解耦。
///
/// 可单独放进任意 `Row` 使用，也可交给 `KitAdaptiveShell` / 统一入口 `KitShell`
/// 在宽屏自动挂载。所有颜色 / 圆角 / 间距 / 图标 / 动效都从 `KitTheme` 取，
/// 系统彩与简约黑白（iosPalette）只由 token 层解析，组件不做色板分支。
class KitSidebar extends StatelessWidget {
  const KitSidebar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.collapsed = false,
    this.onToggleCollapsed,
    this.header,
    this.collapsedHeader,
    this.footer,
    this.footerActions = const [],
    this.bottomBar,
    this.contentBuilder,
    this.expandedWidth = defaultExpandedWidth,
    this.collapsedWidth = defaultCollapsedWidth,
  });

  /// 宽屏常驻侧栏展开态默认宽（288，建议可调带 min 240 / ideal 288 / max 320）。
  static const double defaultExpandedWidth = 288;

  /// 宽屏折叠后的窄 Rail 宽度（72）。
  static const double defaultCollapsedWidth = 72;

  /// 窄屏临时侧栏（推挤 / 抽屉）占可用宽度的默认比例。
  static const double defaultNarrowWidthFraction = 0.82;

  /// 窄屏临时侧栏宽度下限（288）。
  static const double narrowMinWidth = 288;

  /// 窄屏临时侧栏宽度上限（360）。
  static const double narrowMaxWidth = 360;

  /// 窄屏侧栏打开时右侧至少露出的内容宽度（供点按 / 滑动关闭）。
  static const double narrowMinRevealWidth = 64;

  /// 显式传宽时极窄屏仍保证的侧栏最小宽（与右侧露出钳制取小）。
  static const double _narrowHardMinWidth = 120;

  /// 侧栏内容区在扣掉前沿安全区后至少保留的宽度（72 窄 Rail 至少要放下
  /// 8pt 留白 + 48pt 热区 + 8pt 留白 = 64pt）。
  static const double _minContentWidthAfterSafeInset = 64;

  /// 把可用宽度换算成窄屏临时侧栏的实际宽度。
  ///
  /// `clamp(availableWidth * fraction, narrowMinWidth, narrowMaxWidth)` 再与
  /// 「右侧至少露出 [narrowMinRevealWidth]」的上限 `max(120, availableWidth - 64)`
  /// 取小 —— 极窄屏上「露出 64 优先于下限 288」（如 320 宽屏 → 256）。
  /// [fraction] 非法（非有限 / ≤0 / ≥1）时按 [defaultNarrowWidthFraction] 处理，
  /// 其余钳制在 (0, 1) 内，绝不抛异常或让布局崩掉。
  static double resolveNarrowWidth(
    double availableWidth, {
    double fraction = defaultNarrowWidthFraction,
  }) {
    if (!availableWidth.isFinite || availableWidth <= 0) {
      return defaultExpandedWidth;
    }
    final f = !fraction.isFinite
        ? defaultNarrowWidthFraction
        : fraction.clamp(0.05, 0.99).toDouble();
    final scaled = (availableWidth * f)
        .clamp(narrowMinWidth, narrowMaxWidth)
        .toDouble();
    final revealCap = math.max(
      _narrowHardMinWidth,
      availableWidth - narrowMinRevealWidth,
    );
    return math.min(scaled, revealCap);
  }

  /// 显式侧栏宽度在窄屏下的实际生效值：保持精确值，仅在极窄屏按右侧最小露出
  /// 收窄（旧语义；[KitPushSidebar] 与外壳共用，保证容器宽与内部排版宽一致）。
  static double resolveExplicitNarrowWidth(
    double width,
    double availableWidth,
  ) {
    if (!availableWidth.isFinite || availableWidth <= 0) return width;
    return math.min(
      width,
      math.max(_narrowHardMinWidth, availableWidth - narrowMinRevealWidth),
    );
  }

  final List<KitNavDestination> items;

  /// 当前选中项下标；传越界值或负数视为「都不选中」（例如当前在独立详情页）。
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  final bool collapsed;
  final VoidCallback? onToggleCollapsed;

  /// 展开态顶部品牌区（App 名 / 头像等）。给了 [onToggleCollapsed] 时，
  /// 折叠开关会排在它的右侧同一行。
  final Widget? header;

  /// 折叠态顶部区域；不给则折叠时不渲染 header，把纵向空间留给目的地。
  final Widget? collapsedHeader;

  /// 底部自定义内容（会员额度卡 / 头像卡片等）。
  ///
  /// **只在展开态渲染**：72px 的窄 Rail 塞卡片必然溢出，折叠态只保留
  /// 紧凑的 [footerActions] 图标按钮。需要折叠态头像时，把它放进
  /// [footerActions] 或自行按宽度处理。
  final Widget? footer;

  final List<KitSidebarAction> footerActions;

  /// 底部固定栏（Trace 形态：设置圆钮 + 搜索胶囊 + 新建圆钮）。
  ///
  /// 由 [KitSidebarBottomBar] 提供；固定在列表下方，不随列表滚动。
  /// 折叠成窄 Rail 时不渲染（72pt 宽放不下三槽位）。
  final Widget? bottomBar;

  /// 自定义侧栏主体构建器：**替代**按 [items] 渲染的分组目的地列表
  /// （顶部 [header] / 底部 [footer] / [footerActions] / [bottomBar] 等其余槽位照常）。
  ///
  /// 参数 `collapsed` 表示当前是否为宽屏折叠后的窄 Rail（72pt），下游按需
  /// 渲染紧凑版（如只留图标）。`items` 仍须提供：窄屏底部标签栏仍按它渲染。
  ///
  /// 默认 `null` —— 按 [items] 渲染分组目的地列表（既有行为，向后兼容，下游零改动）。
  final Widget Function(BuildContext context, bool collapsed)? contentBuilder;

  final double expandedWidth;
  final double collapsedWidth;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final width = collapsed ? collapsedWidth : expandedWidth;
    final background = ios26
        ? tokens.ios26Surfaces.pageBackground
        : tokens.colorScheme.surface;
    final borderColor = ios26
        ? tokens.ios26Surfaces.separator
        : tokens.colorScheme.outlineVariant;

    return AnimatedContainer(
      duration: motionDuration(context, M3Motion.medium2),
      curve: motionCurve(context, M3Motion.emphasizedDecelerate),
      width: width,
      decoration: BoxDecoration(
        color: background,
        border: Border(right: BorderSide(color: borderColor, width: 0.5)),
      ),
      // 内部始终按「目标宽度」排版、外部按动画进度裁切：如果内部跟着当前动画宽度
      // 收缩，展开态的文字行会在中途被挤爆（RenderFlex overflow），图标也会左右乱跳。
      // centerStart 对齐保证图标列在折叠/展开全程位置固定，文字从右侧进出。
      child: ClipRect(
        child: OverflowBox(
          minWidth: width,
          maxWidth: width,
          alignment: AlignmentDirectional.centerStart,
          child: SizedBox(width: width, child: _buildBody(context, width)),
        ),
      ),
    );
  }

  /// 侧栏贴着屏幕「前沿」的物理边：只吃这一侧的水平安全区，另一侧是内容区
  /// 不是屏幕边缘不该再让出。并钳到至少保留 [_minContentWidthAfterSafeInset]
  /// —— 横屏 iPhone（≥840 宽屏）前沿安全区约 62pt，72pt 窄 Rail 全让出只剩
  /// 10pt，新建 / 设置图标会被裁没；钳后 Rail 只让 8pt（内容 64pt），展开态
  /// 288 仍正常让出 62pt（内容 226pt）。竖屏 / iPad / 桌面安全区为 0 或很小，
  /// 数值不变。
  double _leadingSafeInset(BuildContext context, double width) {
    final padding = MediaQuery.paddingOf(context);
    final raw = Directionality.of(context) == TextDirection.rtl
        ? padding.right
        : padding.left;
    final cap = math.max(0.0, width - _minContentWidthAfterSafeInset);
    return math.min(raw, cap);
  }

  Widget _buildBody(BuildContext context, double width) {
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final effectiveHeader = collapsed ? (collapsedHeader ?? header) : header;
    final showCollapsedHeader = !collapsed || collapsedHeader != null;
    final edgeInset = ios26 ? 12.0 : 8.0;
    final leadingInset = _leadingSafeInset(context, width);

    return SafeArea(
      left: false,
      right: false,
      child: Padding(
        padding: EdgeInsetsDirectional.only(start: leadingInset),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (onToggleCollapsed != null)
                Padding(
                  padding: themedInsets(
                    context,
                    EdgeInsetsDirectional.fromSTEB(
                      collapsed ? 8 : edgeInset,
                      8,
                      collapsed ? 8 : 4,
                      4,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: collapsed
                        ? MainAxisAlignment.center
                        : MainAxisAlignment.spaceBetween,
                    children: [
                      if (showCollapsedHeader && effectiveHeader != null)
                        Expanded(child: effectiveHeader)
                      else if (!collapsed)
                        const Spacer(),
                      IconButton(
                        key: const ValueKey('kit_sidebar_toggle'),
                        onPressed: onToggleCollapsed,
                        icon: Icon(
                          themedIcon(context, Icons.view_sidebar_outlined),
                          size: 20,
                        ),
                        color: tokens.colorScheme.onSurfaceVariant,
                        tooltip: collapsed
                            ? strings.navExpandSidebar
                            : strings.navCollapseSidebar,
                      ),
                    ],
                  ),
                )
              else if (showCollapsedHeader && effectiveHeader != null)
                Padding(
                  padding: themedInsets(
                    context,
                    EdgeInsetsDirectional.fromSTEB(
                      collapsed ? 16 : edgeInset,
                      collapsed ? 12 : 10,
                      collapsed ? 16 : edgeInset,
                      4,
                    ),
                  ),
                  child: effectiveHeader,
                ),
              Expanded(
                child: contentBuilder != null
                    ? contentBuilder!(context, collapsed)
                    : ListView(
                        padding: themedInsets(
                          context,
                          EdgeInsets.fromLTRB(
                            collapsed ? 8 : edgeInset,
                            8,
                            collapsed ? 8 : edgeInset,
                            8,
                          ),
                        ),
                        children: _buildEntries(context),
                      ),
              ),
              if (!collapsed && footer != null)
                Padding(
                  padding: themedInsets(
                    context,
                    const EdgeInsets.fromLTRB(12, 4, 12, 8),
                  ),
                  child: footer!,
                ),
              if (!collapsed && footerActions.isNotEmpty)
                Padding(
                  padding: themedInsets(
                    context,
                    EdgeInsets.fromLTRB(edgeInset, 0, edgeInset, 8),
                  ),
                  child: _buildActionCard(context),
                )
              else if (collapsed && footerActions.isNotEmpty)
                Padding(
                  padding: themedInsets(
                    context,
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final action in footerActions)
                        _SidebarRow(
                          icon: action.icon,
                          label: action.label,
                          badgeCount: action.badgeCount,
                          selected: action.selected,
                          collapsed: true,
                          onTap: action.onPressed,
                        ),
                    ],
                  ),
                ),
              if (!collapsed && bottomBar != null) bottomBar!,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionCard(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final cardColor = ios26
        ? tokens.ios26Surfaces.cardBackground
        : tokens.colorScheme.surface;
    final separatorInset = ios26 ? 16 + 29 + 12.0 : 16.0;
    return Material(
      color: cardColor,
      borderRadius: tokens.shapes.medium,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < footerActions.length; i++) ...[
            if (i > 0)
              HairlineSeparator(
                inset: separatorInset,
                color: ios26 ? tokens.ios26Surfaces.separator : null,
              ),
            _SidebarRow(
              icon: footerActions[i].icon,
              label: footerActions[i].label,
              badgeCount: footerActions[i].badgeCount,
              selected: footerActions[i].selected,
              collapsed: false,
              onTap: footerActions[i].onPressed,
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildEntries(BuildContext context) {
    final entries = <Widget>[];
    // 连续相同 group 归一组（不跨段合并，保证视觉顺序与路由索引一致）。
    final sections = <_SidebarSection>[];
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final group = (item.group == null || item.group!.isEmpty)
          ? null
          : item.group;
      if (sections.isEmpty || sections.last.group != group) {
        sections.add(_SidebarSection(group: group));
      }
      sections.last.indices.add(i);
    }

    for (var s = 0; s < sections.length; s++) {
      final section = sections[s];
      if (collapsed) {
        if (s > 0) {
          entries.add(SizedBox(height: themedSpace(context, 12)));
          entries.add(
            Padding(
              padding: themedInsets(
                context,
                const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              ),
              child: Divider(
                height: 1,
                color: KitTheme.of(context).colorScheme.outlineVariant,
              ),
            ),
          );
        }
        for (final i in section.indices) {
          entries.add(
            Padding(
              padding: themedInsets(
                context,
                const EdgeInsetsDirectional.only(bottom: 2),
              ),
              child: _buildItemRow(context, i, collapsed: true),
            ),
          );
        }
        continue;
      }

      if (section.group != null) {
        entries.add(
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              themedSpace(context, 4),
              themedSpace(context, s == 0 ? 4 : 16),
              themedSpace(context, 4),
              themedSpace(context, 6),
            ),
            child: Text(
              section.group!.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KitTheme.of(context).textTheme.bodySmall?.copyWith(
                color: KitTheme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: accessibleFontWeight(context, FontWeight.w500),
              ),
            ),
          ),
        );
      } else if (s > 0) {
        entries.add(SizedBox(height: themedSpace(context, 12)));
      }
      entries.add(_buildSectionCard(context, section));
    }
    return entries;
  }

  Widget _buildSectionCard(BuildContext context, _SidebarSection section) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final cardColor = ios26
        ? tokens.ios26Surfaces.cardBackground
        : tokens.colorScheme.surface;
    final separatorInset = ios26 ? 16 + 29 + 12.0 : 16.0;
    return Material(
      color: cardColor,
      borderRadius: tokens.shapes.medium,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var k = 0; k < section.indices.length; k++) ...[
            if (k > 0)
              HairlineSeparator(
                inset: separatorInset,
                color: ios26 ? tokens.ios26Surfaces.separator : null,
              ),
            _buildItemRow(context, section.indices[k], collapsed: false),
          ],
        ],
      ),
    );
  }

  Widget _buildItemRow(
    BuildContext context,
    int index, {
    required bool collapsed,
  }) {
    final item = items[index];
    return _SidebarRow(
      key: ValueKey('kit_sidebar_item_$index'),
      icon: item.icon,
      selectedIcon: item.selectedIcon,
      label: item.label,
      tooltip: item.tooltip ?? item.label,
      badgeCount: item.badgeCount,
      trailingLabel: item.trailingLabel,
      selected: index == selectedIndex,
      collapsed: collapsed,
      onTap: () => onSelected(index),
    );
  }
}

class _SidebarSection {
  _SidebarSection({required this.group});

  final String? group;
  final List<int> indices = <int>[];
}

/// 侧栏里的一行（目的地 / 底部固定操作共用一套绘制，保证视觉节奏一致）。
///
/// 展开态是 Trace iOS 同款形态：29pt 圆角图标砖 + 标题 + 行尾计数；
/// 折叠态退化为居中图标 + 悬停 Tooltip（窄 Rail）。
class _SidebarRow extends StatelessWidget {
  const _SidebarRow({
    super.key,
    required this.icon,
    required this.label,
    required this.collapsed,
    required this.onTap,
    this.selectedIcon,
    this.tooltip,
    this.badgeCount,
    this.trailingLabel,
    this.selected = false,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String label;
  final String? tooltip;
  final int? badgeCount;
  final String? trailingLabel;
  final bool selected;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final accent = themedAccentTextColor(context);
    final fg = selected
        ? accent
        : (ios26
              ? tokens.colorScheme.onSurface
              : tokens.colorScheme.onSurfaceVariant);
    final radius = themedControlRadius(context, tokens.shapes.small);
    final glyphIcon = Icon(
      themedIcon(
        context,
        selected && selectedIcon != null ? selectedIcon! : icon,
      ),
      size: collapsed ? 22 : (ios26 ? 16 : 22),
      color: collapsed
          ? (selected ? accent : tokens.colorScheme.onSurfaceVariant)
          : (ios26 ? (selected ? accent : tokens.colorScheme.onSurface) : fg),
      applyTextScaling: !ios26 || collapsed ? null : true,
    );

    if (collapsed) {
      final glyph = badgeCount != null && badgeCount! > 0
          ? Badge(
              backgroundColor: tokens.ios26Chrome.badgeBackground,
              textColor: tokens.ios26Chrome.badgeForeground,
              label: Text(badgeCount! > 99 ? '99+' : '$badgeCount'),
              child: glyphIcon,
            )
          : glyphIcon;
      return Tooltip(
        message: tooltip ?? label,
        child: Semantics(
          selected: selected,
          button: true,
          label: label,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: themedInsets(
                context,
                const EdgeInsets.symmetric(horizontal: 0),
              ),
              decoration: BoxDecoration(
                color: selected
                    ? tokens.colorScheme.primary.withValues(alpha: 0.12)
                    : null,
                borderRadius: radius,
              ),
              child: Center(child: glyph),
            ),
          ),
        ),
      );
    }

    Widget? trailing;
    if (badgeCount != null && badgeCount! > 0) {
      trailing = Text(
        badgeCount! > 99 ? '99+' : '$badgeCount',
        maxLines: 1,
        style: tokens.textTheme.bodySmall?.copyWith(
          color: selected ? accent : tokens.colorScheme.onSurfaceVariant,
          fontWeight: accessibleFontWeight(context, FontWeight.w400),
        ),
      );
    } else if (trailingLabel != null && trailingLabel!.isNotEmpty) {
      trailing = Text(
        trailingLabel!,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: tokens.textTheme.bodySmall?.copyWith(
          color: selected ? accent : tokens.colorScheme.onSurfaceVariant,
        ),
      );
    }

    final leading = ios26
        ? Container(
            width: 29,
            height: 29,
            decoration: BoxDecoration(
              color: tokens.colorScheme.surfaceContainerHigh,
              borderRadius: themedCorner(context, 7),
            ),
            alignment: Alignment.center,
            child: glyphIcon,
          )
        : glyphIcon;

    final content = Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        highlightColor: ios26
            ? tokens.colorScheme.onSurface.withValues(
                alpha: tokens.isDark ? 0.14 : 0.08,
              )
            : null,
        splashColor: ios26 ? Colors.transparent : null,
        child: Container(
          constraints: BoxConstraints(minHeight: ios26 ? 48 : 44),
          padding: themedInsets(
            context,
            EdgeInsetsDirectional.symmetric(
              horizontal: ios26 ? 16 : 12,
              vertical: ios26 ? 7 : 0,
            ),
          ),
          decoration: BoxDecoration(
            color: selected
                ? tokens.colorScheme.primary.withValues(alpha: 0.12)
                : null,
          ),
          child: Row(
            children: [
              leading,
              SizedBox(width: themedSpace(context, 12)),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      (ios26
                              ? tokens.textTheme.bodyLarge
                              : tokens.textTheme.labelLarge)
                          ?.copyWith(
                            color: fg,
                            fontWeight: accessibleFontWeight(
                              context,
                              selected ? FontWeight.w600 : FontWeight.w400,
                            ),
                          ),
                ),
              ),
              if (trailing != null) ...[
                SizedBox(width: themedSpace(context, 8)),
                trailing,
              ],
            ],
          ),
        ),
      ),
    );
    return content;
  }
}
