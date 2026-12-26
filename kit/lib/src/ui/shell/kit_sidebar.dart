import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_extra.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import '../../theme/motion.dart';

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
  });

  final String label;
  final IconData icon;
  final IconData? selectedIcon;

  /// 未读 / 待办角标；null 或 `<= 0` 不显示，超过 99 显示 `99+`。
  final int? badgeCount;

  /// 分组标题。**连续**相同的 group 归为一组，不跨段合并 ——
  /// 合并会改变条目视觉顺序，导致侧栏位置与路由分支对不上。
  final String? group;

  /// 折叠成窄 Rail 时的悬停提示；null 时用 [label]。
  final String? tooltip;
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

/// 通用侧边栏：分组标题、角标、底部固定区、可折叠为窄 Rail。
///
/// 可单独放进任意 `Row` 使用，也可交给 `KitAdaptiveShell` 在宽屏自动挂载。
/// 所有颜色 / 圆角 / 间距 / 图标 / 动效都从 `KitTheme` 取，不为某套风格单写样式。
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
    this.expandedWidth = 256,
    this.collapsedWidth = 72,
  });

  static const double defaultExpandedWidth = 256;
  static const double defaultCollapsedWidth = 72;

  final List<KitNavDestination> items;

  /// 当前选中项下标；传越界值或负数视为「都不选中」（例如当前在独立详情页）。
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  final bool collapsed;
  final VoidCallback? onToggleCollapsed;

  /// 展开态顶部品牌区（App 名 / Logo 等）。给了 [onToggleCollapsed] 时，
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

  final double expandedWidth;
  final double collapsedWidth;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final width = collapsed ? collapsedWidth : expandedWidth;

    return AnimatedContainer(
      duration: motionDuration(context, M3Motion.medium2),
      curve: motionCurve(context, M3Motion.emphasizedDecelerate),
      width: width,
      decoration: BoxDecoration(
        color: tokens.colorScheme.surface,
        border: Border(
          right: BorderSide(color: tokens.colorScheme.outlineVariant),
        ),
      ),
      // 内部始终按「目标宽度」排版、外部按动画进度裁切：如果内部跟着当前动画宽度
      // 收缩，展开态的文字行会在中途被挤爆（RenderFlex overflow），图标也会左右乱跳。
      // centerStart 对齐保证图标列在折叠/展开全程位置固定，文字从右侧进出。
      child: ClipRect(
        child: OverflowBox(
          minWidth: width,
          maxWidth: width,
          alignment: AlignmentDirectional.centerStart,
          child: SizedBox(width: width, child: _buildBody(context)),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);
    final effectiveHeader = collapsed ? (collapsedHeader ?? header) : header;
    final showCollapsedHeader = !collapsed || collapsedHeader != null;

    return SafeArea(
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (onToggleCollapsed != null)
              Padding(
                padding: themedInsets(
                  context,
                  EdgeInsetsDirectional.fromSTEB(collapsed ? 8 : 12, 8, 8, 4),
                ),
                child: Row(
                  mainAxisAlignment: collapsed
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.spaceBetween,
                  children: [
                    if (showCollapsedHeader && effectiveHeader != null)
                      Flexible(child: effectiveHeader)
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
                  const EdgeInsets.fromLTRB(16, 12, 16, 4),
                ),
                child: effectiveHeader,
              ),
            Expanded(
              child: ListView(
                padding: themedInsets(
                  context,
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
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
            if (footerActions.isNotEmpty)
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
                        collapsed: collapsed,
                        onTap: action.onPressed,
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildEntries(BuildContext context) {
    final entries = <Widget>[];
    String? lastGroup;
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final group = item.group;
      if (group != null && group.isNotEmpty && group != lastGroup) {
        if (entries.isNotEmpty) {
          // 组间留白代替文字分割线，折叠态也能看出分段。
          entries.add(SizedBox(height: themedSpace(context, 12)));
          if (collapsed) {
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
        }
        if (!collapsed) {
          entries.add(
            Padding(
              padding: themedInsets(
                context,
                const EdgeInsets.fromLTRB(12, 8, 12, 4),
              ),
              child: Text(
                group,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KitTheme.of(context).textTheme.labelMedium?.copyWith(
                  color: KitTheme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: themedFontWeight(context, FontWeight.w600),
                ),
              ),
            ),
          );
        }
        lastGroup = group;
      }
      entries.add(
        Padding(
          padding: themedInsets(
            context,
            const EdgeInsetsDirectional.only(bottom: 2),
          ),
          child: _SidebarRow(
            key: ValueKey('kit_sidebar_item_$i'),
            icon: item.icon,
            selectedIcon: item.selectedIcon,
            label: item.label,
            tooltip: item.tooltip ?? item.label,
            badgeCount: item.badgeCount,
            selected: i == selectedIndex,
            collapsed: collapsed,
            onTap: () => onSelected(i),
          ),
        ),
      );
    }
    return entries;
  }
}

/// 侧栏里的一行（目的地或底部操作共用一套绘制，保证视觉节奏一致）。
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
    this.selected = false,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String label;
  final String? tooltip;
  final int? badgeCount;
  final bool selected;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final fg = selected
        ? themedAccentTextColor(context)
        : tokens.colorScheme.onSurfaceVariant;
    final radius = themedControlRadius(context, tokens.shapes.small);

    Widget glyph = Icon(
      themedIcon(
        context,
        selected && selectedIcon != null ? selectedIcon! : icon,
      ),
      size: 22,
      color: fg,
    );
    if (badgeCount != null && badgeCount! > 0) {
      glyph = Badge(
        backgroundColor: tokens.colorScheme.error,
        textColor: tokens.colorScheme.onError,
        label: Text(badgeCount! > 99 ? '99+' : '$badgeCount'),
        child: glyph,
      );
    }

    final Widget content = Semantics(
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: themedInsets(
            context,
            EdgeInsetsDirectional.symmetric(horizontal: collapsed ? 0 : 12),
          ),
          decoration: BoxDecoration(
            color: selected
                ? tokens.colorScheme.primary.withValues(alpha: 0.12)
                : null,
            borderRadius: radius,
          ),
          child: collapsed
              ? Center(child: glyph)
              : Row(
                  children: [
                    glyph,
                    SizedBox(width: themedSpace(context, 12)),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.textTheme.labelLarge?.copyWith(
                          color: fg,
                          fontWeight: themedFontWeight(
                            context,
                            selected ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );

    if (!collapsed) return content;
    return Tooltip(message: tooltip ?? label, child: content);
  }
}
