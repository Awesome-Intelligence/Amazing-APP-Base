import 'package:kit/kit.dart' show ThemeStyle;
import 'package:kit/kit_ui.dart' as ui;
import 'package:material_ui/material_ui.dart';

import 'todo_store.dart';

/// 首页顶部待办面板（从 `TodoChatPage` 拆出，控制单文件行数并聚焦列表交互）。
///
/// iOS 26 下用 Reminders 风自然高度行（左列圆形勾选 + 底部添加行），
/// 其他主题保持原固定高度滚动列表不变。
class TodoPanel extends StatelessWidget {
  const TodoPanel({
    super.key,
    required this.todos,
    required this.briefText,
    required this.onAdd,
    required this.onComplete,
    required this.onSetReminder,
    required this.onDelete,
    required this.onDeleteLast,
  });

  final List<Todo> todos;
  final String briefText;
  final VoidCallback onAdd;
  final ValueChanged<Todo> onComplete;
  final ValueChanged<Todo> onSetReminder;
  final ValueChanged<Todo> onDelete;
  final VoidCallback onDeleteLast;

  @override
  Widget build(BuildContext context) {
    final tokens = ui.KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    if (ios26) return _ios26TodoPanel(context, tokens);
    return Padding(
      padding: ui.themedInsets(
        context,
        EdgeInsets.fromLTRB(ios26 ? 16 : 8, 8, ios26 ? 16 : 8, 0),
      ),
      child: ui.AppCard(
        padding: ui.themedInsets(
          context,
          const EdgeInsets.fromLTRB(4, 8, 4, 4),
        ),
        child: SizedBox(
          height: 172,
          child: Column(
            children: [
              Padding(
                padding: ui.themedInsets(
                  context,
                  const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: Row(
                  children: [
                    Text('待办', style: tokens.textTheme.titleSmall),
                    SizedBox(width: ui.themedSpace(context, 8)),
                    // 今日摘要 —— 底座出文案，和通知 / 小组件用的是同一句。
                    Expanded(
                      child: Text(
                        briefText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.textTheme.bodySmall?.copyWith(
                          color: tokens.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    ui.TextActionButton(text: '删最后一个', onPressed: onDeleteLast),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    for (var i = 0; i < todos.length; i++)
                      ui.AppListItem(
                        headlineText: todos[i].title,
                        supportingText: todos[i].remindAt == null
                            ? null
                            : '提醒 ${_formatRemindAt(todos[i].remindAt!)}',
                        leadingBadge: i + 1,
                        trailingContent: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(
                                ui.themedIcon(
                                  context,
                                  todos[i].hasReminder
                                      ? Icons.alarm_on
                                      : Icons.alarm_outlined,
                                ),
                                size: 20,
                              ),
                              tooltip: todos[i].hasReminder ? '修改提醒' : '设置提醒',
                              onPressed: () => onSetReminder(todos[i]),
                              constraints: const BoxConstraints.tightFor(
                                width: 32,
                                height: 32,
                              ),
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                            ),
                            IconButton(
                              icon: Icon(
                                ui.themedIcon(
                                  context,
                                  todos[i].done
                                      ? Icons.check_circle
                                      : Icons.check_circle_outline,
                                ),
                                size: 20,
                              ),
                              tooltip: '完成',
                              onPressed: todos[i].done
                                  ? null
                                  : () => onComplete(todos[i]),
                              constraints: const BoxConstraints.tightFor(
                                width: 32,
                                height: 32,
                              ),
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                            ),
                            IconButton(
                              icon: Icon(
                                ui.themedIcon(context, Icons.delete_outline),
                                size: 20,
                              ),
                              tooltip: '删除',
                              onPressed: () => onDelete(todos[i]),
                              constraints: const BoxConstraints.tightFor(
                                width: 32,
                                height: 32,
                              ),
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                      ),
                    ui.AddListItem(text: '添加待办', onTap: onAdd),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ios26TodoPanel(BuildContext context, ui.ThemeTokens tokens) {
    final scheme = tokens.colorScheme;
    final shown = todos.take(4).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: ui.AppCard(
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Text(
                    '待办',
                    style: tokens.textTheme.titleMedium?.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      briefText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tokens.textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  ui.TextActionButton(text: '删最后一个', onPressed: onDeleteLast),
                ],
              ),
            ),
            if (shown.isNotEmpty) ...[
              Divider(
                height: 0.5,
                thickness: 0.5,
                indent: 44,
                color: scheme.outlineVariant.withValues(alpha: 0.8),
              ),
              for (var i = 0; i < shown.length; i++) ...[
                _ios26TodoRow(context, tokens, shown[i]),
                if (i < shown.length - 1)
                  Divider(
                    height: 0.5,
                    thickness: 0.5,
                    indent: 44,
                    color: scheme.outlineVariant.withValues(alpha: 0.8),
                  ),
              ],
            ],
            ui.AddListItem(text: '添加待办', onTap: onAdd),
          ],
        ),
      ),
    );
  }

  Widget _ios26TodoRow(
    BuildContext context,
    ui.ThemeTokens tokens,
    Todo todo,
  ) {
    final scheme = tokens.colorScheme;
    final secondary = scheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: todo.done ? null : () => onComplete(todo),
            child: SizedBox(
              width: 44,
              height: 40,
              child: Icon(
                ui.themedIcon(
                  context,
                  todo.done ? Icons.check_circle : Icons.circle,
                ),
                size: 22,
                color: todo.done ? scheme.primary : const Color(0xFFC7C7CC),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  todo.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.textTheme.bodyLarge?.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w400,
                    decoration: todo.done ? TextDecoration.lineThrough : null,
                    color: todo.done ? secondary : scheme.onSurface,
                  ),
                ),
                if (todo.remindAt != null)
                  Text(
                    '提醒 ${_formatRemindAt(todo.remindAt!)}',
                    style: tokens.textTheme.bodySmall?.copyWith(
                      fontSize: 12,
                      color: secondary,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(
              ui.themedIcon(
                context,
                todo.hasReminder ? Icons.alarm_on : Icons.alarm_outlined,
              ),
              size: 19,
              color: secondary,
            ),
            tooltip: todo.hasReminder ? '修改提醒' : '设置提醒',
            onPressed: () => onSetReminder(todo),
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            icon: Icon(
              ui.themedIcon(context, Icons.delete_outline),
              size: 19,
              color: secondary,
            ),
            tooltip: '删除',
            onPressed: () => onDelete(todo),
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

}

String _formatRemindAt(DateTime dt) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
}
