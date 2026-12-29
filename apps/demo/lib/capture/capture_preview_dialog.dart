import 'package:kit/kit_ui.dart' show KitTheme, themedSpace;
import 'package:material_ui/material_ui.dart';

import '../todo/todo_store.dart';
import 'todo_capture_parser.dart';

/// 捕获结果预览：创建前让用户确认标题 / 时间 / 优先级 / 标签，可取消。
///
/// 时间与标签只读展示（避免手滑改坏）；标题允许修正 —— 本地规则拿掉的词
/// 有时候正是用户想留的。
class CapturePreviewDialog extends StatefulWidget {
  const CapturePreviewDialog({super.key, required this.draft});

  final TodoCaptureDraft draft;

  static Future<TodoCaptureDraft?> show(
    BuildContext context,
    TodoCaptureDraft draft,
  ) {
    return showDialog<TodoCaptureDraft>(
      // ui:allow-raw: 捕获预览需只读字段 + 可编辑标题的组合，kit 弹窗不覆盖
      context: context,
      builder: (_) => CapturePreviewDialog(draft: draft),
    );
  }

  @override
  State<CapturePreviewDialog> createState() => _CapturePreviewDialogState();
}

class _CapturePreviewDialogState extends State<CapturePreviewDialog> {
  late final TextEditingController _titleController = TextEditingController(
    text: widget.draft.title,
  );

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  String _formatTime(DateTime? at) {
    if (at == null) return '未设置';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${at.year}-${two(at.month)}-${two(at.day)} '
        '${two(at.hour)}:${two(at.minute)}';
  }

  String _priorityLabel(TodoPriority priority) => switch (priority) {
    TodoPriority.high => '高',
    TodoPriority.medium => '中',
    TodoPriority.low => '低',
  };

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final draft = widget.draft;
    final tags = draft.tags.isEmpty
        ? '无'
        : draft.tags.map((t) => '#$t').join(' ');

    return AlertDialog(
      // ui:allow-raw: 同上：捕获预览复合弹窗
      title: const Text('确认识别结果'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              // ui:allow-raw: 同上：捕获预览标题输入框
              key: const ValueKey('capture-preview-title'),
              controller: _titleController,
              decoration: const InputDecoration(labelText: '标题'),
            ),
            SizedBox(height: themedSpace(context, 16)),
            Text('时间：${_formatTime(draft.remindAt)}'),
            SizedBox(height: themedSpace(context, 6)),
            Text('优先级：${_priorityLabel(draft.priority)}'),
            SizedBox(height: themedSpace(context, 6)),
            Text('标签：$tags'),
            SizedBox(height: themedSpace(context, 12)),
            Text(
              '确认后按以上内容创建待办。',
              style: tokens.textTheme.bodySmall?.copyWith(
                color: tokens.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          // ui:allow-raw: 同上：系统弹窗动作按钮
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          // ui:allow-raw: 同上：系统弹窗确认按钮
          onPressed: () =>
              Navigator.of(context)
                  .pop(draft.copyWith(title: _titleController.text.trim())),
          child: const Text('确认'),
        ),
      ],
    );
  }
}
