import 'dart:async';
import 'dart:convert' show jsonEncode;

import 'package:kit_agent/kit_agent.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kit/kit.dart' hide MemoryStorageBackend;
import 'package:kit/kit_ui.dart' as ui;
import 'package:kit_membership/membership.dart' hide StorageBackend;

import '../capture/capture_preview_dialog.dart';
import '../capture/todo_capture_parser.dart';
import '../demo_billing.dart';
import '../membership/upgrade_flow.dart';
import 'todo_panel.dart';
import 'todo_skill.dart';
import 'todo_store.dart';

/// 业务页面：待办列表 + 对话。
///
/// 演示五件事：
/// 1. 流式打字机（AgentEventText 增量追加 → kit 的 ChatMessageList 实时刷新）。
/// 2. 工具审批卡（delete_todo 危险工具，执行前用 kit 的 ToolApprovalCard 确认）。
/// 3. 「删最后一个」按钮和 agent 的 delete_todo 工具调同一个 `TodoStore.remove`。
/// 4. 数据落 `kit` 的 `EntityStore`，AI 请求受 `membership` 额度闸门控制。
/// 5. 五套主题风格 + 中英文实时切换 —— 入口在页头「设置」，状态由根传下来。
class TodoChatPage extends StatefulWidget {
  const TodoChatPage({
    super.key,
    required this.onOpenSettings,
    required this.notifications,
    required this.onNotificationsChanged,
    required this.todos,
    required this.membership,
    required this.aiConsent,
    required this.aiAvailability,
    this.billing,
    this.agentRuntime,
    this.chatStorage,
    this.onTodoCompleted,
  });

  /// 打开设置页。由外壳提供 —— 设置状态在 MaterialApp 之上，
  /// 页面自己 push 会拿不到最新值。
  final VoidCallback onOpenSettings;

  /// 站内消息仓库（外壳持有，这里只写）。
  final NotificationStore notifications;

  /// 写了通知之后通知外壳 —— 外壳要拿它刷底栏角标。
  final VoidCallback onNotificationsChanged;

  /// 待办数据与业务动作（和 agent 工具共用；由外壳持有以便落盘）。
  final TodoStore todos;

  /// 会员 / 额度管理器（由外壳持有，启动时 refresh 从磁盘恢复）。
  final MembershipManager membership;

  /// AI 同意门（首次使用 AI 前弹窗；选择落盘）。
  final AiConsentController aiConsent;

  /// AI 可用性统一口径：所有入口只读它，不自己判断某个信号。
  final AiAvailabilityController aiAvailability;

  /// 测试注入的假商店；null 时用 [DemoBilling]（与 demo 商品目录对齐的假数据）。
  final BillingProvider? billing;

  /// 测试注入的假运行时；null 时按 `--dart-define` 创建真实运行时。
  final AgentRuntime? agentRuntime;

  /// 聊天记录落盘后端（由根注入：真机文件 / Web 内存）。
  /// null 时只留在内存里（测试与不关心持久化的场景）。
  final StorageBackend? chatStorage;

  /// 成功完成一条待办后的回调（评分弹窗等增长流程；null = 不触发）。
  final Future<void> Function()? onTodoCompleted;

  @override
  State<TodoChatPage> createState() => _TodoChatPageState();
}

class _TodoChatPageState extends State<TodoChatPage> {
  TodoStore get store => widget.todos;
  MembershipManager get membership => widget.membership;

  late final BillingProvider billing = widget.billing ?? createDemoBilling();
  late final SkillDefinition skill;
  late final AgentSession session;

  /// 「一句话转待办」的捕获管线：本地规则优先，不调模型。
  late final CaptureResolver _capture = CaptureResolver(
    local: LocalTodoCaptureParser(),
  );
  final log = ChatLog();
  final inputC = TextEditingController();
  bool _busy = false;
  int? _remaining; // null = 不限
  List<Todo> _todos = const [];
  late final StreamSubscription<Membership> _membershipSub;
  late final StreamSubscription<List<ChatMessage>> _logSub;
  late final StreamSubscription<void> _todoSub;
  late final StreamSubscription<bool> _consentSub;
  bool _consentDialogOpen = false;

  /// 聊天记录持久化（只在注入了 [TodoChatPage.chatStorage] 时启用）。
  ChatLogPersistence? _history;

  @override
  void initState() {
    super.initState();
    _membershipSub = membership.membership.listen((_) {
      if (mounted) setState(() {});
    });
    unawaited(_initMembership());
    _reloadTodos();
    // 通知动作（完成 / 稍后提醒）也会改待办；列表跟着数据层刷新，不显示旧状态。
    _todoSub = store.changes.listen((_) {
      if (mounted) unawaited(_reloadTodos());
    });

    skill = todoSkill(store);
    final runtime =
        widget.agentRuntime ??
        createAgentRuntime(
          AgentMode.local,
          apiKey: const String.fromEnvironment(
            'ANTHROPIC_API_KEY',
            defaultValue: '',
          ),
        );
    session = runtime.session(skill, approver: _UiApprover(this));
    _consentSub = widget.aiConsent.gate.presentationStream.listen((presented) {
      if (presented && mounted) unawaited(_presentConsentDialog());
    });
    // 关键：每次消息变化都重建 —— 少了这一句，流式增量不会刷到屏幕上（只有结尾一次性出现）。
    _logSub = log.stream.listen((_) {
      if (mounted) setState(() {});
    });

    // 聊天记录恢复 + 后续自动落盘。读历史是异步的：restore 会推 log.stream，
    // 上面的订阅负责把它刷到界面上。
    final chatStorage = widget.chatStorage;
    if (chatStorage != null) {
      final history = ChatLogPersistence(
        log: log,
        read: chatStorage.read,
        write: chatStorage.write,
      );
      _history = history;
      unawaited(history.attach());
    }
  }

  String get _planLabel => demoPlanLabel(membership.plan.id);

  Future<void> _initMembership() async {
    await membership.refresh();
    await _loadRemaining();
  }

  Future<void> _loadRemaining() async {
    final r = await membership.remaining('ai');
    if (mounted) setState(() => _remaining = r);
  }

  /// 待办列表跟着 store 走 —— agent 的 add_todo / delete_todo 改完，这里也要重新读，
  /// 否则「agent 改了但列表不动」会让人以为工具没生效。
  Future<void> _reloadTodos() async {
    final list = await store.list();
    if (mounted) setState(() => _todos = list);
  }

  /// 打开升级面板（逻辑与设置页权益拦截共用同一份 `showDemoUpgradePanel`）。
  Future<void> _openUpgrade() {
    return showDemoUpgradePanel(
      context,
      membership: membership,
      billing: billing,
      onNotice: _toast,
      onResult: log.system,
      onChanged: () {
        if (mounted) setState(() {});
        unawaited(_loadRemaining());
      },
    );
  }

  /// 额度用完 → 先说明原因，愿意升级再打开升级面板。
  ///
  /// 两段分开是刻意的：付费墙只回答「为什么被挡住」，
  /// 档位对比属于升级面板，混在一起会让人还没看懂就被价格推着走。
  Future<void> _showQuotaPaywall(AccessBlocked blocked) async {
    final wantsUpgrade = await ui.QuotaPaywall.show(
      context,
      reason: ui.QuotaReason.ai,
      limit: blocked.limit,
    );
    if (wantsUpgrade && mounted) await _openUpgrade();
  }

  /// 首次使用 AI 前的同意弹窗：说明内容会发给 AI 服务。
  Future<void> _presentConsentDialog() async {
    if (_consentDialogOpen) return;
    _consentDialogOpen = true;
    final strings = ui.KitStringsScope.of(context);
    final isIos26 = ui.KitTheme.of(context).themeStyle == ThemeStyle.ios26;
    final agreed = isIos26
        ? await ui.ConfirmDialog.show(
            context,
            title: strings.aiConsentTitle,
            message: strings.aiConsentMessage,
            confirmText: strings.aiConsentAgree,
            dismissText: strings.aiConsentDeny,
          )
        : await showDialog<bool>(
            // ui:allow-raw: 非 iOS 分支的 AI 同意弹窗沿用系统 AlertDialog
            context: context,
            barrierDismissible: false,
            builder: (c) => AlertDialog(
              // ui:allow-raw: 同上：提醒操作三选一 // ui:allow-raw: 同上：非 iOS 同意确认
              title: Text(strings.aiConsentTitle),
              content: Text(strings.aiConsentMessage),
              actions: [
                TextButton(
                  // ui:allow-raw: 同上：提醒操作按钮 // ui:allow-raw: 同上：系统弹窗按钮
                  onPressed: () => Navigator.pop(c, false),
                  child: Text(strings.aiConsentDeny),
                ),
                FilledButton(
                  // ui:allow-raw: 同上：系统弹窗按钮
                  onPressed: () => Navigator.pop(c, true),
                  child: Text(strings.aiConsentAgree),
                ),
              ],
            ),
          );
    _consentDialogOpen = false;
    widget.aiConsent.resolve(agreed ?? false);
  }

  /// 入口不可用时给用户一个明确原因（文案走 KitStrings 四语言，入口本身不隐藏）。
  void _showAiUnavailable(AiAvailabilityReason reason) {
    final message = ui.KitStringsScope.of(context).aiUnavailableMessage(reason);
    log.system(message);
  }

  Future<void> _send() async {
    final text = inputC.text.trim();
    if (text.isEmpty || _busy) return;

    // 统一可用性口径：所有原因都从这里出，页面不再自己判断某一个信号。
    var availability = widget.aiAvailability.current;
    if (availability.reason == AiAvailabilityReason.consentRequired) {
      // 首次用 AI 前明示并征得同意；拒绝就不往下走（不扣额度、不调模型）。
      final agreed = await widget.aiConsent.ensureConsent();
      if (!agreed) {
        if (!mounted) return;
        _showAiUnavailable(AiAvailabilityReason.consentRequired);
        setState(() {});
        return;
      }
      availability = widget.aiAvailability.current;
    }
    if (!availability.isAvailable) {
      _showAiUnavailable(availability.reason);
      if (mounted) setState(() {});
      return;
    }

    // 额度闸门：免费档每天 3 次，超了拦住（不改计数）。
    final access = await membership.consume('ai');
    if (access is AccessBlocked) {
      log.system('今日 AI 请求额度已用尽（$_planLabel）');
      await _loadRemaining();
      if (mounted) setState(() {});
      if (mounted) await _showQuotaPaywall(access);
      return;
    }

    inputC.clear();
    setState(() => _busy = true);
    // 本轮之前的历史（含重启后从磁盘恢复的）转给模型，多轮追问才看得到前文。
    final history = chatHistoryTurns(log.completedMessages);
    log.user(text);
    // 记住这一轮之前最后一次可撤销操作 —— 用来判断 agent 这轮有没有动数据。
    final undoBefore = store.lastAction?.undoToken;
    var reply = '';
    await for (final ev in session.send(text, history: history)) {
      log.onEvent(ev);
      // AgentEventResult 是整轮拼好的回复（别再追加进气泡）。
      if (ev is AgentEventResult) reply = ev.text;
    }
    await _loadRemaining();
    // agent 可能刚加了/删了待办 —— 列表也得刷。
    await _reloadTodos();
    // **AI 动手也能撤**：agent 走的是同一个 store，这轮删掉的东西给用户一条退路。
    final action = store.lastAction;
    if (action != null && action.undoToken != undoBefore && mounted) {
      ui.showUndoableResult(context, action, store.undo);
    }
    if (reply.trim().isNotEmpty) {
      // 这一轮回复落成一条站内通知：消息中心有东西可看，底栏角标有来源。
      await widget.notifications.add(title: '助手回复完成', body: reply);
      widget.onNotificationsChanged();
    }
    if (mounted) setState(() => _busy = false);
  }

  /// UI 的「添加待办」：走捕获管线（本地规则）解析一句话，预览确认后
  /// 和 agent 的 add_todo 工具调同一个 `store.add`。
  Future<void> _addTodo() async {
    final text = await ui.InputDialog.show(
      context,
      title: '添加待办',
      hint: '例如：周五交周报',
    );
    if (text == null) return;

    final intent =
        await _capture.resolve(RawCapture(text: text)) ?? plainTodoIntent(text);
    final draft = TodoCaptureDraft.fromIntent(intent);
    if (!mounted) return;

    // 解析后只剩时间/标签/优先级（标题为空）：不创建，给提示。
    if (draft.title.trim().isEmpty) {
      final r = await store.add('');
      log.system(r.text);
      if (mounted) _toast(r.text);
      return;
    }

    final confirmed = await CapturePreviewDialog.show(context, draft);
    if (confirmed == null || !mounted) return;
    if (confirmed.title.trim().isEmpty) {
      final r = await store.add('');
      log.system(r.text);
      if (mounted) _toast(r.text);
      return;
    }

    final r = await store.add(
      confirmed.title,
      remindAt: confirmed.remindAt,
      priority: confirmed.priority,
      tags: confirmed.tags,
    );
    log.system(r.text);
    await _reloadTodos();
  }

  String _formatRemindAt(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  /// 完成待办：和通知动作「完成」走同一个 `TodoStore.complete`。
  Future<void> _completeTodo(Todo todo) async {
    final result = await store.complete(todo.id);
    log.system(result.text);
    await _reloadTodos();
    if (!mounted || !result.canUndo) return;
    ui.showUndoableResult(context, result, store.undo);
    // 只有真的完成了（不是重复完成）才算一次关键动作。
    final onCompleted = widget.onTodoCompleted;
    if (onCompleted != null) unawaited(onCompleted());
  }

  /// 设置 / 修改 / 取消单条待办的提醒时间。
  /// 改期后 `TodoStore.changes` 会通知调度层取消旧通知并重排新的。
  Future<void> _setTodoReminder(Todo todo) async {
    final existing = todo.remindAt;
    if (existing != null) {
      final choice = await showDialog<String>(
        // ui:allow-raw: 提醒操作三选一弹窗（取消提醒/修改时间/关闭），kit 现有弹窗无三按钮形态
        context: context,
        builder: (c) => AlertDialog(
          // ui:allow-raw: 同上：提醒操作三选一
          title: const Text('待办提醒'),
          content: Text('当前提醒：${_formatRemindAt(existing)}'),
          actions: [
            TextButton(
              // ui:allow-raw: 同上：提醒操作按钮
              onPressed: () => Navigator.pop(c, 'clear'),
              child: const Text('取消提醒'),
            ),
            TextButton(
              // ui:allow-raw: 同上：提醒操作按钮
              onPressed: () => Navigator.pop(c, 'edit'),
              child: const Text('修改时间'),
            ),
            TextButton(
              // ui:allow-raw: 同上：提醒操作按钮
              onPressed: () => Navigator.pop(c),
              child: const Text('关闭'),
            ),
          ],
        ),
      );
      if (!mounted || choice == null) return;
      if (choice == 'clear') {
        final result = await store.reschedule(todo.id, null);
        log.system(result.text);
        await _reloadTodos();
        return;
      }
    }

    final now = DateTime.now();
    final base = existing ?? now.add(const Duration(hours: 1));
    final date = await showDatePicker(
      // ui:allow-raw: 系统日期选择器，kit 未封装系统 picker
      context: context,
      initialDate: base.isBefore(now) ? now : base,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365 * 5)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      // ui:allow-raw: 系统时间选择器，kit 未封装系统 picker
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    if (time == null || !mounted) return;
    final at = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    if (!at.isAfter(DateTime.now())) {
      _toast('提醒时间需要晚于现在');
      return;
    }
    final result = await store.reschedule(todo.id, at);
    log.system(result.text);
    await _reloadTodos();
  }

  /// UI 的「删单条」：和 agent 的 delete_todo 工具调同一个 `store.remove`。
  /// 删完给一条「撤销」提示，给用户留退路。
  Future<void> _deleteTodo(Todo todo) async {
    final ok = await ui.DeleteConfirmDialog.show(
      context,
      message: '确定删除「${todo.title}」吗？',
    );
    if (!ok) return;
    final result = await store.remove(todo.id);
    log.system(result.text);
    await _reloadTodos();
    if (!mounted) return;
    ui.showUndoableResult(context, result, store.undo);
  }

  /// UI 按钮：和 agent 的 delete_todo 工具调同一个函数。
  Future<void> _deleteLast() async {
    final items = await store.list();
    if (items.isEmpty) {
      log.system('没有可删除的待办');
      if (mounted) setState(() {});
      return;
    }
    final last = items.last;
    final result = await store.remove(last.id);
    log.system(result.text);
    await _reloadTodos();
    if (!mounted) return;
    setState(() {});
    ui.showUndoableResult(context, result, store.undo);
  }

  @override
  void dispose() {
    _membershipSub.cancel();
    _logSub.cancel();
    _todoSub.cancel();
    _consentSub.cancel();
    final history = _history;
    if (history != null) unawaited(history.dispose());
    inputC.dispose();
    log.dispose();
    super.dispose();
  }

  /// 今天的摘要 —— 待办映射成摘要条目，底座出那句话。
  ///
  /// 待办没有时间，所以都算「今天要做、没定几点」；底座不关心待办是什么，
  /// 只按 [BriefEntry] 的口径算。
  String get _briefText {
    final brief = TodayBrief.from([
      for (final todo in _todos)
        BriefEntry(id: todo.id, title: todo.title, done: todo.done),
    ], now: DateTime.now());
    return ui.todayBriefText(brief, ui.KitStringsScope.of(context));
  }

  /// 待办面板 —— 列表条目、添加入口、单条删除都走 kit 的通用组件。
  ///
  /// 这份列表和 agent 用的是同一个 `TodoStore`：agent 调 `add_todo` 之后，
  /// 这里也会出现那一条（[`_reloadTodos`] 负责重读）。
  void _toast(String text) {
    ui.showAppNotice(context, message: text);
  }

  @override
  Widget build(BuildContext context) {
    final isFree = membership.plan.id == 'free';
    final ios26 = ui.KitTheme.of(context).themeStyle == ThemeStyle.ios26;
    return Scaffold(
      body: ui.KitHeaderScaffold(
        header: ui.KitHeader(
          title: '待办助手',
          // 一级页面（分组根页）：显示侧边栏入口；二级页由底座自动换成返回。
          leading1: const ui.KitSidebarButton(
            key: ValueKey('demo_todo_sidebar_button'),
          ),
          // 页头只留「还剩几次」这一个信息（方案名在升级面板里）——
          // 徽章 + 按钮一多，标题就被挤偏，看着像歪的。
          // 点徽章打开方案/升级面板。
          action1: ui.AppBadge(
            key: const Key('membership-badge'),
            text: _remaining == null ? '不限次' : '剩 $_remaining 次',
            onTap: _openUpgrade,
            tooltip: '$_planLabel · ${isFree ? '查看方案并升级' : '查看我的方案'}',
          ),
          menu: IconButton(
            icon: Icon(ui.themedIcon(context, Icons.settings_outlined)),
            tooltip: '设置',
            onPressed: widget.onOpenSettings,
          ),
        ),
        bodyBuilder: (context) => Column(
          children: [
            SizedBox(height: MediaQuery.paddingOf(context).top),
            TodoPanel(
              todos: _todos,
              briefText: _briefText,
              onAdd: _addTodo,
              onComplete: (todo) => _completeTodo(todo),
              onSetReminder: (todo) => _setTodoReminder(todo),
              onDelete: (todo) => _deleteTodo(todo),
              onDeleteLast: _deleteLast,
            ),
            Expanded(
              child: ui.ChatMessageList(
                messages: ui.mapChatMessages(log.messages),
                padding: ui.themedInsets(
                  context,
                  EdgeInsets.symmetric(horizontal: ios26 ? 16 : 8, vertical: 8),
                ),
              ),
            ),
            Padding(
              padding: ios26
                  ? EdgeInsets.fromLTRB(
                      16,
                      4,
                      16,
                      // 底栏顶边距屏幕底 = 安全区底部 + 8(底距) + 64(栏高) = safeBottom + 72。
                      // 输入胶囊底边再抬高 14pt 到 safeBottom + 86，与玻璃底栏留出干净间隙。
                      MediaQuery.paddingOf(context).bottom + 86,
                    )
                  : const EdgeInsets.fromLTRB(8, 4, 8, 8),
              child: Row(
                crossAxisAlignment: ios26
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: ui.ComposerField(
                      // 外部托管 controller：发送后 `inputC.clear()` 能立刻清空输入条。
                      value: inputC.text,
                      controller: inputC,
                      onValueChange: (_) {}, // 内容由 controller 托管，无需额外状态
                      placeholder: '说点什么…',
                      onMicTap: () => _toast('语音输入暂未接入'),
                      micContentDescription: '语音输入',
                      onSubmit: _send,
                    ),
                  ),
                  SizedBox(width: ui.themedSpace(context, 8)),
                  ui.FilledIconButton(
                    icon: ios26 ? Icons.arrow_upward : Icons.send,
                    tooltip: '发送',
                    enabled: !_busy,
                    onPressed: _send,
                  ),
                  if (_busy) ...[
                    SizedBox(width: ui.themedSpace(context, 8)),
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        // ui:allow-raw: 输入栏内联 16pt 小转圈，kit LoadingIndicator 为 48
                        strokeWidth: 2,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 把 ToolApprover 接到 UI：危险工具执行前弹确认卡。
///
/// 用的是 kit 的 `ToolApprovalCard` 而不是系统 AlertDialog —— 卡能显示参数与风险说明，
/// 而且样式跟主题联动（换 Swiss 就变成直角黑白，不用改这里一行）。
class _UiApprover implements ToolApprover {
  final _TodoChatPageState state;
  _UiApprover(this.state);

  @override
  Future<ToolApproval> approve(
    String toolName,
    Map<String, Object?> args,
  ) async {
    final ctx = state.context;
    final result = await showDialog<ToolApproval>(
      // ui:allow-raw: 工具审批卡需裸 Dialog 容器承载 ToolApprovalCard（kitDialogShell 未导出为通用弹窗入口）
      context: ctx,
      builder: (c) => Dialog(
        // ui:allow-raw: 同上：承载 kit ToolApprovalCard 的裸弹窗壳
        child: Padding(
          padding: ui.themedInsets(ctx, const EdgeInsets.all(8)),
          child: ui.ToolApprovalCard(
            tool: toolName,
            args: jsonEncode(args),
            risk: '该操作会修改本地数据，确认后无法撤销',
            onDeny: () => Navigator.pop(c, const Deny('用户拒绝')),
            onAllowOnce: () => Navigator.pop(c, const Allow()),
            onAllowAlways: () => Navigator.pop(c, const AllowAlways()),
          ),
        ),
      ),
    );
    return result ?? const Deny('用户关闭弹窗');
  }
}
