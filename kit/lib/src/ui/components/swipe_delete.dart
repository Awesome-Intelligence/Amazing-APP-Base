import 'package:material_ui/material_ui.dart';

import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';

/// 左滑删除露出的红底背景（图标 + 文案，靠右对齐）。
///
/// 配合 [KitSwipeDelete] 使用，也可单独传给 `Dismissible.background`。
/// 颜色取自 `colorScheme.error` / `onError`，圆角走 `tokens.shapes.medium`。
class KitSwipeDeleteBackground extends StatelessWidget {
  const KitSwipeDeleteBackground({
    super.key,
    required this.label,
    this.icon = Icons.delete_outline,
  });

  /// 删除动作文案（无障碍 + 可见文字，四语言由调用方传入）。
  final String label;

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final scheme = tokens.colorScheme;
    return Container(
      alignment: AlignmentDirectional.centerEnd,
      padding: const EdgeInsetsDirectional.only(end: 20),
      decoration: BoxDecoration(
        color: scheme.error,
        borderRadius: tokens.shapes.medium,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(themedIcon(context, icon), size: 20, color: scheme.onError),
          const SizedBox(width: 6),
          Text(
            label,
            style: tokens.textTheme.labelLarge?.copyWith(color: scheme.onError),
          ),
        ],
      ),
    );
  }
}

/// 左滑删除封装：`Dismissible(endToStart)` + [KitSwipeDeleteBackground]。
///
/// 列表条目统一走这一层，不再各页自己拼 Dismissible + 背景色；
/// 调用方负责二次确认 / 落盘（[onDelete] 在滑出完成后触发）。
class KitSwipeDelete extends StatelessWidget {
  const KitSwipeDelete({
    super.key,
    required this.dismissKey,
    required this.label,
    required this.onDelete,
    required this.child,
    this.backgroundKey,
    this.icon = Icons.delete_outline,
    this.confirmDismiss,
  });

  /// 传给 `Dismissible` 的 key（必须是稳定且唯一的列表项 key）。
  final Key dismissKey;

  /// 删除文案（背景上显示 + 读屏）。
  final String label;

  final VoidCallback onDelete;
  final Widget child;

  /// 背景组件 key（测试定位用）。
  final Key? backgroundKey;

  final IconData icon;

  /// 滑出前的二次确认（返回 true 才完成滑出并触发 [onDelete]；
  /// null 直接删除，保持既有调用方行为）。
  final Future<bool> Function()? confirmDismiss;

  @override
  Widget build(BuildContext context) {
    final confirm = confirmDismiss;
    return Dismissible(
      key: dismissKey,
      direction: DismissDirection.endToStart,
      confirmDismiss: confirm == null ? null : (_) => confirm(),
      onDismissed: (_) => onDelete(),
      background: KitSwipeDeleteBackground(
        key: backgroundKey,
        label: label,
        icon: icon,
      ),
      child: child,
    );
  }
}
