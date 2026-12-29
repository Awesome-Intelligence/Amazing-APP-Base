import 'dart:async';

import 'package:kit/kit.dart';

/// 业务数据 + 业务动作。纯 Dart，不碰 UI。
///
/// 关键：**UI 的「删」按钮和 agent 的 `delete_todo` 工具调的是同一个 `remove`**，
/// 连结果文案都是同一句（见 `todo_skill.dart` 的 `DeleteTodoTool`）。
///
/// 存储走 `kit` 的 [EntityStore]（文件实现 / 内存实现通用），
/// 每个待办是一个实体：`{id, fields: {title, done, remindAt?, priority?, tags?}, body: ""}`。
class Todo {
  final String id;
  final String title;
  final bool done;

  /// 单条待办的一次性提醒时间；null = 没设提醒。
  final DateTime? remindAt;

  /// 捕获管线解析出的优先级（手动新增 / agent 默认中）。
  final TodoPriority priority;

  /// 捕获管线解析出的标签（`#工作` → `工作`）。
  final List<String> tags;

  /// 本版本不认识的字段（含另一端的私有字段 `_` 前缀）——写回时原样保留透传。
  final Map<String, dynamic> extraFields;

  Todo(
    this.id,
    this.title, {
    this.done = false,
    this.remindAt,
    this.priority = TodoPriority.medium,
    this.tags = const [],
    this.extraFields = const {},
  });

  bool get hasReminder => remindAt != null;
}

/// 待办优先级。存字段名（`high` / `medium` / `low`），不存枚举下标。
enum TodoPriority { low, medium, high }

TodoPriority _priorityOf(Object? raw) {
  for (final p in TodoPriority.values) {
    if (p.name == raw) return p;
  }
  return TodoPriority.medium;
}

List<String> _tagsOf(Object? raw) => raw is List
    ? [
        for (final t in raw)
          if (t is String && t.trim().isNotEmpty) t.trim(),
      ]
    : const [];

class TodoStore {
  final EntityStore _store;
  static const String _subdir = 'todos';

  TodoStore(this._store);

  /// 撤销登记表 —— 撤销闭包活得比那一屏 UI 长（见 kit 的 `UndoRegistry`）。
  final UndoRegistry undo = UndoRegistry();

  final StreamController<void> _changes = StreamController<void>.broadcast(
    sync: true,
  );

  /// 数据变化流（新增 / 删除 / 完成 / 改期 / 撤销）——
  /// 通知调度层监听它来同步取消或重排待办提醒，不留幽灵通知。
  Stream<void> get changes => _changes.stream;

  ActionResult? _lastAction;

  /// 最近一次可撤销的写操作。
  ///
  /// agent 删的东西用户也得能撤：agent 走的是同一个 [remove]，
  /// 结果落在同一个登记表里，UI 这边拿 [lastAction] 就能挂上撤销。
  ActionResult? get lastAction => _lastAction;

  void _notifyChanged() {
    if (!_changes.isClosed) _changes.add(null);
  }

  /// 关闭变化流（外壳销毁时调用）。
  void dispose() {
    if (!_changes.isClosed) _changes.close();
  }

  /// 业务查询：返回不可变视图（按 id 排序）。
  Future<List<Todo>> list() async {
    final entities = await _store.loadAll(_subdir);
    entities.sort((a, b) => a.id.compareTo(b.id));
    return entities.map(_todoOf).toList();
  }

  /// 本版本管理的字段；其余键（未知字段 + `_` 私有字段）写回时原样透传。
  static const Set<String> _managedFields = {
    'title',
    'done',
    'remindAt',
    'priority',
    'tags',
  };

  Todo _todoOf(StoredEntity e) {
    final millis = e.fields.longOrNull('remindAt');
    final extra = <String, dynamic>{
      for (final entry in e.fields.entries)
        if (!_managedFields.contains(entry.key)) entry.key: entry.value,
    };
    return Todo(
      e.id,
      e.fields.strOrEmpty('title'),
      done: e.fields.boolOr('done', false),
      remindAt: millis == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(millis),
      priority: _priorityOf(e.fields['priority']),
      tags: _tagsOf(e.fields['tags']),
      extraFields: extra,
    );
  }

  Map<String, dynamic> _fieldsOf(
    String title,
    bool done,
    DateTime? remindAt, {
    TodoPriority priority = TodoPriority.medium,
    List<String> tags = const [],
    Map<String, dynamic> extraFields = const {},
  }) => {
    ...extraFields,
    'title': title,
    'done': done,
    if (remindAt != null) 'remindAt': remindAt.millisecondsSinceEpoch,
    'priority': priority.name,
    if (tags.isNotEmpty) 'tags': tags,
  };

  /// 业务动作：新增。校验、结果文案都在这层。
  ///
  /// 返回 [ActionResult]：文案给人和模型看同一句；新增没有退路，所以没有令牌。
  Future<ActionResult> add(
    String title, {
    DateTime? remindAt,
    TodoPriority priority = TodoPriority.medium,
    List<String> tags = const [],
  }) async {
    final t = title.trim();
    if (t.isEmpty) return const ActionResult.text('标题不能为空');
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    await _store.write(
      _subdir,
      StoredEntity(
        id: id,
        fields: _fieldsOf(t, false, remindAt, priority: priority, tags: tags),
      ),
    );
    _notifyChanged();
    return ActionResult.text('已添加：$t');
  }

  /// 整份替换待办（备份恢复用）：保留 id / 字段 / 提醒时间，清掉旧实体。
  Future<void> replaceAll(Iterable<Todo> todos) async {
    for (final id in await _store.listIds(_subdir)) {
      await _store.delete(_subdir, id);
    }
    for (final todo in todos) {
      await _store.write(
        _subdir,
        StoredEntity(
          id: todo.id,
          fields: _fieldsOf(
            todo.title,
            todo.done,
            todo.remindAt,
            priority: todo.priority,
            tags: todo.tags,
            extraFields: todo.extraFields,
          ),
        ),
      );
    }
    _notifyChanged();
  }

  /// 业务动作：完成。完成 / 删除 / 改期都会触发 [changes]，调度层据此同步通知。
  Future<ActionResult> complete(String id) async {
    final target = _find(await list(), id);
    if (target == null) return const ActionResult.text('没找到这个待办');
    if (target.done) return ActionResult.text('待办已完成：${target.title}');
    await _store.write(
      _subdir,
      StoredEntity(
        id: target.id,
        fields: _fieldsOf(
          target.title,
          true,
          target.remindAt,
          priority: target.priority,
          tags: target.tags,
          extraFields: target.extraFields,
        ),
      ),
    );
    _notifyChanged();
    final result = undo.record('已完成：${target.title}', () async {
      await _store.write(
        _subdir,
        StoredEntity(
          id: target.id,
          fields: _fieldsOf(
            target.title,
            false,
            target.remindAt,
            priority: target.priority,
            tags: target.tags,
            extraFields: target.extraFields,
          ),
        ),
      );
      _notifyChanged();
      return '已恢复';
    });
    _lastAction = result;
    return result;
  }

  /// 业务动作：改期 / 设置 / 取消单条待办的提醒时间（null = 取消）。
  Future<ActionResult> reschedule(String id, DateTime? remindAt) async {
    final target = _find(await list(), id);
    if (target == null) return const ActionResult.text('没找到这个待办');
    await _store.write(
      _subdir,
      StoredEntity(
        id: target.id,
        fields: _fieldsOf(
          target.title,
          target.done,
          remindAt,
          priority: target.priority,
          tags: target.tags,
          extraFields: target.extraFields,
        ),
      ),
    );
    _notifyChanged();
    return ActionResult.text(
      remindAt == null ? '已取消提醒：${target.title}' : '已设置提醒：${target.title}',
    );
  }

  /// 业务动作：删除。UI 按钮与 agent 工具共用此函数。
  ///
  /// 删除是破坏性操作 —— 结果带撤销令牌，用户（或 UI）能把它撤回。
  /// 文案和模型看到的是同一句（「同一份数据的文本格式只有一处」）。
  Future<ActionResult> remove(String id) async {
    final target = _find(await list(), id);
    if (target == null) return const ActionResult.text('没找到要删的待办');
    await _store.delete(_subdir, id);
    _notifyChanged();
    final result = undo.record('已删除', () async {
      await _store.write(
        _subdir,
        StoredEntity(
          id: target.id,
          fields: _fieldsOf(
            target.title,
            target.done,
            target.remindAt,
            priority: target.priority,
            tags: target.tags,
            extraFields: target.extraFields,
          ),
        ),
      );
      _notifyChanged();
      return '已恢复';
    });
    _lastAction = result;
    return result;
  }

  Todo? _find(List<Todo> todos, String id) {
    for (final todo in todos) {
      if (todo.id == id) return todo;
    }
    return null;
  }

  /// 列表摘要 —— **只有这一处**格式。
  ///
  /// agent 的 `list_todos` 工具和契约样例的 `list_todos` 动作都走它，
  /// 所以「模型看到的」和「契约钉住的」是同一句，不会各自拼一份。
  /// 空列表给一句人话而不是空串：模型拿到空串会以为自己没查到。
  Future<String> summary() async {
    final items = await list();
    if (items.isEmpty) return '（还没有待办）';
    return items.map((e) => '- ${e.title}').join('\n');
  }
}
