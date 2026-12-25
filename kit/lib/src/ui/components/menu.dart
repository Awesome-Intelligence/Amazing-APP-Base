import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import 'liquid_glass.dart';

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
    this.subItems = const <SimpleMenuItem>[],
  });

  /// 分割线项的便捷构造。
  const SimpleMenuItem.divider()
    : title = '',
      icon = null,
      trailingIcon = null,
      isDivider = true,
      subItems = const <SimpleMenuItem>[];

  final String title;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool isDivider;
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
  });

  final List<SimpleMenuItem> items;
  final void Function(int parentIndex, int subIndex) onItemSelected;
  final String? contentDescription;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final s = KitStringsScope.of(context);
    final label = contentDescription ?? s.moreOptions;
    final ios26 = KitTheme.of(context).themeStyle == ThemeStyle.ios26;

    return MenuAnchor(
      style: ios26
          ? MenuStyle(
              backgroundColor: WidgetStatePropertyAll(
                KitTheme.of(context).colorScheme.surface
                    .withValues(alpha: 0.94),
              ),
              surfaceTintColor: const WidgetStatePropertyAll(
                Colors.transparent,
              ),
              elevation: const WidgetStatePropertyAll(8),
              minimumSize: const WidgetStatePropertyAll(Size(230, 0)),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
              ),
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(vertical: 6),
              ),
            )
          : null,
      menuChildren: [
        for (var i = 0; i < items.length; i++)
          if (items[i].isDivider)
            const Divider(height: 1)
          else
            _MenuRow(
              item: items[i],
              parentIndex: i,
              subIndex: -1,
              onSelected: onItemSelected,
            ),
      ],
      builder: (context, controller, _) {
        void toggle() =>
            controller.isOpen ? controller.close() : controller.open();
        if (ios26) {
          // iOS 26 工具栏菜单：横向三点（ellipsis）收在圆形液态玻璃钮里。
          return LiquidGlass(
            borderRadius: BorderRadius.circular(999),
            shadow: false,
            tintOpacity: KitTheme.of(context).isDark ? 0.32 : 0.85,
            onTap: toggle,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(
                themedIcon(context, Icons.more_horiz),
                size: 20,
                color: KitTheme.of(context).colorScheme.onSurface,
                semanticLabel: label,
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
    final itemIcon = item.icon;
    final leading = itemIcon == null || (ios26 && !item.hasSubMenu)
        ? null
        : Icon(themedIcon(context, itemIcon), size: 20);
    // iOS 上下文菜单把图标放在文字右侧，字号 17 regular。
    final trailing = ios26
        ? (itemIcon == null
              ? null
              : Icon(themedIcon(context, itemIcon), size: 20))
        : (item.trailingIcon == null
              ? null
              : Icon(themedIcon(context, item.trailingIcon!), size: 20));
    final text = Text(
      item.title,
      style: ios26 ? tokens.textTheme.bodyLarge : tokens.textTheme.bodyMedium,
    );

    if (item.hasSubMenu) {
      return SubmenuButton(
        leadingIcon: leading,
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
      onPressed: () => onSelected(parentIndex, subIndex),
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
        SimpleMenuItem(title: s.delete, icon: Icons.delete_outline),
      ],
      onItemSelected: (parentIndex, _) => switch (parentIndex) {
        0 => onEdit(),
        1 => onDelete(),
        _ => null,
      },
    );
  }
}
