import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import '../../theme/theme_tokens.dart';
import 'liquid_glass.dart';

/// iOS 26 菜单浮层样式：不透明提升面 + elevation 6 + 外圆角 20 + 竖向 6 内边距，
/// 内项圆角 14 与外框同心（`_MenuRow` 里统一用 `themedConcentricRadius`）。
///
/// 底从前几轮的 0.94 半透明改为不透明：浅色下底层文字会透过菜单浮层（截图可见
/// 底下按钮/标签文字与菜单项叠字），HIG Color / Materials 要求前景始终清晰可读。
/// [SimpleMenuButton]（工具栏横三点）与 [SimpleMenuAnchor]（设置行下拉）共用，
/// 保证两种触发器的浮层观感一致。非 iOS 26 返回 null（沿用 M3 默认样式）。
MenuStyle? _ios26MenuStyle(ThemeTokens tokens) {
  if (tokens.themeStyle != ThemeStyle.ios26) return null;
  return MenuStyle(
    backgroundColor: WidgetStatePropertyAll(
      tokens.ios26Surfaces.cardBackground,
    ),
    surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
    elevation: const WidgetStatePropertyAll(6),
    minimumSize: const WidgetStatePropertyAll(Size(230, 0)),
    // 外圆角 20、内菜单项圆角 12、竖向内边距 6~8，与外角保持同心关系。
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(vertical: 6, horizontal: 6),
    ),
  );
}

/// 把菜单项列表展开成 [MenuAnchor.menuChildren]（分割线 / 普通行 / 子菜单入口）。
List<Widget> _menuChildren(
  BuildContext context,
  List<SimpleMenuItem> items,
  void Function(int parentIndex, int subIndex) onItemSelected,
) {
  final ios26 = KitTheme.of(context).themeStyle == ThemeStyle.ios26;
  return [
    for (var i = 0; i < items.length; i++)
      if (items[i].isDivider)
        if (ios26)
          Divider(
            height: 1,
            thickness: 0.5,
            indent: 14,
            endIndent: 14,
            color: KitTheme.of(context).colorScheme.outlineVariant,
          )
        else
          const Divider(height: 1)
      else
        _MenuRow(
          item: items[i],
          parentIndex: i,
          subIndex: -1,
          onSelected: onItemSelected,
        ),
  ];
}

/// 一个菜单项。
///
/// [SimpleMenuItem.divider] 渲染成分割线（其余字段被忽略，也不会触发回调）；
/// [subItems] 非空时渲染成二级菜单入口。
@immutable
class SimpleMenuItem {
  const SimpleMenuItem({
    this.title = '',
    this.icon,
    this.trailingIcon,
    this.isDivider = false,
    this.destructive = false,
    this.enabled = true,
    this.selected = false,
    this.subItems = const <SimpleMenuItem>[],
  });

  /// 分割线项的便捷构造。
  const SimpleMenuItem.divider()
    : title = '',
      icon = null,
      trailingIcon = null,
      isDivider = true,
      destructive = false,
      enabled = true,
      selected = false,
      subItems = const <SimpleMenuItem>[];

  final String title;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool isDivider;

  /// 破坏性菜单项（删除/清空等）：按 HIG Menus 用红色文字与图标，并配二次确认。
  final bool destructive;

  /// HIG Menus：下拉菜单中不可用项要显示（变暗）而不是隐藏；上下文菜单例外。
  final bool enabled;

  /// 当前选中状态（HIG Menus 勾选标记）；无图标时勾选占左侧，有图标时放尾部。
  final bool selected;
  final List<SimpleMenuItem> subItems;

  bool get hasSubMenu => subItems.isNotEmpty;
}

/// 右上角「更多」菜单。
///
/// 用 M3 的 [MenuAnchor]：子菜单是真的嵌套浮层 —— 规范做法，
/// 也不用自己维护「哪个子菜单展开着」。
///
/// 回调形状：`(父项索引, 子项索引)`。顶层项子索引为 -1；
/// 父项索引都是在传入 [items] 里的位置（**含分割线**）。
class SimpleMenuButton extends StatelessWidget {
  const SimpleMenuButton({
    super.key,
    required this.items,
    required this.onItemSelected,
    this.contentDescription,
    this.icon = Icons.more_vert,
    this.label,
    this.maxLabelWidth = 140,
    this.compact = false,
  });

  final List<SimpleMenuItem> items;
  final void Function(int parentIndex, int subIndex) onItemSelected;
  final String? contentDescription;
  final IconData icon;

  /// 文字触发标签（如当前模型名 / 排序方式）：给了就渲染成
  /// `[标签 + 图标]` 的胶囊菜单钮（iOS 26 为液态玻璃胶囊，与工具栏其它
  /// 工具钮同层），而不是图标圆钮；null 保持图标按钮。
  final String? label;

  /// 文字触发时标签的最大宽度（超出省略），避免顶栏被长模型名撑爆。
  final double maxLabelWidth;

  /// 紧凑触发器：更小字号 / 更窄内边距 / 更小图标，把顶栏空间让给标题；
  /// 点击热区仍保底 44pt 高（HIG Buttons 最小可点尺寸），不缩小可点范围。
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = KitStringsScope.of(context);
    final label = contentDescription ?? s.moreOptions;
    final ios26 = KitTheme.of(context).themeStyle == ThemeStyle.ios26;

    return MenuAnchor(
      style: _ios26MenuStyle(KitTheme.of(context)),
      menuChildren: _menuChildren(context, items, onItemSelected),
      builder: (context, controller, _) {
        void toggle() =>
            controller.isOpen ? controller.close() : controller.open();
        final String? triggerLabel = this.label;
        if (triggerLabel != null && triggerLabel.isNotEmpty) {
          final tokens = KitTheme.of(context);
          final fg = tokens.colorScheme.onSurface;
          final text = ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxLabelWidth),
            child: Text(
              triggerLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: compact
                  ? tokens.textTheme.labelMedium?.copyWith(
                      fontSize: 12,
                      height: 16 / 12,
                      fontWeight: accessibleFontWeight(
                        context,
                        FontWeight.w600,
                      ),
                      color: fg,
                    )
                  : tokens.textTheme.bodyMedium?.copyWith(
                      fontSize: 16,
                      fontWeight: accessibleFontWeight(
                        context,
                        FontWeight.w500,
                      ),
                      color: fg,
                    ),
            ),
          );
          final glyph = Icon(
            themedIcon(context, icon),
            size: compact ? 14 : 18,
            color: fg,
          );
          final gap = SizedBox(width: compact ? 2 : 4);
          if (ios26) {
            return Semantics(
              button: true,
              label: contentDescription ?? triggerLabel,
              child: LiquidGlass(
                borderRadius: BorderRadius.circular(999),
                tintOpacity: tokens.isDark ? 0.22 : 0.30,
                blurSigma: 28,
                shadow: true,
                onTap: toggle,
                semanticLabel: contentDescription ?? triggerLabel,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [text, gap, glyph],
                    ),
                  ),
                ),
              ),
            );
          }
          // ui:allow-raw: 菜单文字触发器非 iOS 26 主题回退 Material TextButton
          return TextButton(
            onPressed: toggle,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [text, gap, glyph],
            ),
          );
        }
        if (ios26) {
          // iOS 26 工具栏菜单：横向三点（ellipsis）收在圆形液态玻璃钮里，
          // 中性玻璃保持通透（tintOpacity 与 Header 玻璃钮一致，不刷成不透明白漆）。
          return LiquidGlass(
            borderRadius: BorderRadius.circular(999),
            shadow: true,
            blurSigma: 28,
            tintOpacity: KitTheme.of(context).isDark ? 0.22 : 0.30,
            onTap: toggle,
            semanticLabel: label,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(
                themedIcon(
                  context,
                  icon == Icons.more_vert ? Icons.more_horiz : icon,
                ),
                size: 20,
                color: KitTheme.of(context).colorScheme.onSurface,
              ),
            ),
          );
        }
        return IconButton(
          icon: Icon(themedIcon(context, icon)),
          tooltip: label,
          onPressed: toggle,
        );
      },
    );
  }
}

/// 任意触发器 + 下拉菜单（iOS 26 系统设置「行形式」的 pull-down 菜单）。
///
/// 设置行当前值就显示在那里，点行弹出菜单：当前项带勾选标记、点选即生效并收起，
/// 不再弹一个带「取消 / 确认」的模态选择框（选择本来就是一步动作，不需要再确认）。
/// 浮层样式与 [SimpleMenuButton] 完全一致（`_ios26MenuStyle`），非 iOS 26 主题下
/// 仍可用（M3 默认菜单样式）；是否改用菜单由调用方按主题决定。
///
/// [builder] 拿到的 `toggle` 交给触发器（如 `AppSettingsRow.onClick`）调用即可。
class SimpleMenuAnchor extends StatelessWidget {
  const SimpleMenuAnchor({
    super.key,
    required this.items,
    required this.onItemSelected,
    required this.builder,
  });

  final List<SimpleMenuItem> items;
  final void Function(int parentIndex, int subIndex) onItemSelected;

  /// 触发器构建器：`builder(context, toggle)`，`toggle` 开/关当前菜单。
  final Widget Function(BuildContext context, VoidCallback toggle) builder;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      style: _ios26MenuStyle(KitTheme.of(context)),
      menuChildren: _menuChildren(context, items, onItemSelected),
      builder: (context, controller, _) => builder(
        context,
        () => controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}

/// 菜单里的一行：普通项 → [MenuItemButton]，有子项 → [SubmenuButton]。
///
/// 子菜单里的分割线直接跳过 —— [SubmenuButton] 的 menuChildren 只收可点项。
class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.item,
    required this.parentIndex,
    required this.subIndex,
    required this.onSelected,
  });

  final SimpleMenuItem item;
  final int parentIndex;
  final int subIndex;
  final void Function(int parentIndex, int subIndex) onSelected;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final accentRed = tokens.ios26Chrome.statusError;
    final fg = item.destructive
        ? accentRed
        : (ios26 && !item.enabled
              ? tokens.colorScheme.onSurfaceVariant.withValues(alpha: 0.5)
              : tokens.colorScheme.onSurface);
    final itemIcon = item.icon;
    // HIG「Menus」：下拉菜单中符号放在标题左侧；尾部只放显式 trailingIcon 或子菜单箭头。
    final check = Icon(
      themedIcon(context, Icons.check),
      size: 18,
      color: tokens.colorScheme.primary,
    );
    final leading = itemIcon == null
        ? (item.selected ? check : null)
        : Icon(themedIcon(context, itemIcon), size: 20, color: fg);
    final trailing = item.trailingIcon != null
        ? Icon(
            themedIcon(context, item.trailingIcon!),
            size: ios26 ? 18 : 20,
            color: fg,
          )
        : (item.selected && itemIcon != null ? check : null);
    final text = Text(
      item.title,
      style: (ios26 ? tokens.textTheme.bodyLarge : tokens.textTheme.bodyMedium)
          ?.copyWith(color: fg),
    );

    // HIG「Menus」：上下文/下拉菜单的子菜单最多一层，不继续递归出第三层。
    // 不可用的子菜单项退化为禁用菜单行（变暗显示，不展开）。
    if (item.hasSubMenu && subIndex == -1 && item.enabled) {
      return SubmenuButton(
        leadingIcon: leading,
        trailingIcon: trailing,
        submenuIcon: ios26
            ? WidgetStatePropertyAll<Widget>(
                Icon(
                  themedIcon(context, Icons.chevron_right),
                  size: 16,
                  color: tokens.colorScheme.onSurfaceVariant,
                ),
              )
            : null,
        style: ios26
            ? ButtonStyle(
                foregroundColor: WidgetStatePropertyAll(fg),
                minimumSize: const WidgetStatePropertyAll(Size(180, 44)),
                shape: WidgetStatePropertyAll(
                  RoundedRectangleBorder(
                    borderRadius: themedConcentricRadius(
                      context,
                      outerRadius: 20,
                      inset: 6,
                    ),
                  ),
                ),
              )
            : null,
        menuChildren: [
          for (var j = 0; j < item.subItems.length; j++)
            if (!item.subItems[j].isDivider)
              _MenuRow(
                item: item.subItems[j],
                parentIndex: parentIndex,
                subIndex: j,
                onSelected: onSelected,
              ),
        ],
        child: text,
      );
    }

    return MenuItemButton(
      leadingIcon: leading,
      trailingIcon: trailing,
      style: ios26
          ? ButtonStyle(
              foregroundColor: WidgetStatePropertyAll(fg),
              minimumSize: const WidgetStatePropertyAll(Size(180, 44)),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(
                  borderRadius: themedConcentricRadius(
                    context,
                    outerRadius: 20,
                    inset: 6,
                  ),
                ),
              ),
            )
          : null,
      onPressed: item.enabled ? () => onSelected(parentIndex, subIndex) : null,
      child: text,
    );
  }
}

/// 「编辑 / 删除」这一对最常用，单独给个壳。
class ActionMenuRow extends StatelessWidget {
  const ActionMenuRow({
    super.key,
    required this.onEdit,
    required this.onDelete,
  });

  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final s = KitStringsScope.of(context);
    return SimpleMenuButton(
      items: [
        SimpleMenuItem(title: s.edit, icon: Icons.edit_outlined),
        SimpleMenuItem(
          title: s.delete,
          icon: Icons.delete_outline,
          destructive: true,
        ),
      ],
      onItemSelected: (parentIndex, _) => switch (parentIndex) {
        0 => onEdit(),
        1 => onDelete(),
        _ => null,
      },
    );
  }
}
