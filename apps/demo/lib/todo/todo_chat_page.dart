import 'dart:async';
import 'dart:convert' show jsonEncode;

import 'package:kit_agent/kit_agent.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kit/kit.dart' hide MemoryStorageBackend;
import 'package:kit/kit_billing.dart';
import 'package:kit/kit_ui.dart' as ui;
import 'package:kit_membership/membership.dart' hide StorageBackend;

import '../ai/ai_consent.dart';
import '../capture/capture_preview_dialog.dart';
import '../capture/todo_capture_parser.dart';
import '../demo_billing.dart';
import '../demo_membership.dart';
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
    this.billing,
    this.agentRuntime,
    this.chatStorage,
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

  /// 测试注入的假商店；null 时用 [DemoBilling]（与 demo 商品目录对齐的假数据）。
  final BillingProvider? billing;

  /// 测试注入的假运行时；null 时按 `--dart-define` 创建真实运行时。
  final AgentRuntime? agentRuntime;

  /// 聊天记录落盘后端（由根注入：真机文件 / Web 内存）。
  /// null 时只留在内存里（测试与不关心持久化的场景）。
  final StorageBackend? chatStorage;

  @override
  State<TodoChatPage> createState() => _TodoChatPageState();
}

class _TodoChatPageState extends State<TodoChatPage> {
  TodoStore get store => widget.todos;
  MembershipManager get membership => widget.membership;

  /// 假商店。真机上是 Play Billing / StoreKit 的实现；测试可注入自己的 provider。
  ///
  /// `--dart-define=USE_REAL_BILLING=true` 时按平台切到真通道（Android →
  /// Google Play，iOS / macOS → App Store）；默认仍是假商店，现有流程与测试
  /// 不受影响。
  static const bool _useRealBilling = bool.fromEnvironment(
    'USE_REAL_BILLING',
    defaultValue: false,
  );

  late final BillingProvider billing = widget.billing ?? _defaultBilling();

  /// 自己创建的真 provider 的释放钩子（注入的 billing 不归本页释放）。
  Future<void> Function()? _disposeOwnedBilling;

  BillingProvider _defaultBilling() {
    if (!_useRealBilling) return DemoBilling();
    if (demoStorePlatform == StorePlatform.appStore) {
      final provider = AppStoreBillingProvider(
        catalog: demoProductCatalog,
        planCatalog: demoPlanCatalog,
      );
      _disposeOwnedBilling = provider.dispose;
      return provider;
    }
    final provider = GooglePlayBillingProvider(
      catalog: demoProductCatalog,
      planCatalog: demoPlanCatalog,
      packageName: demoAndroidPackageName,
    );
    _disposeOwnedBilling = provider.dispose;
    return provider;
  }
  late final SkillDefinition skill;
  late final AgentSession session;

  /// 「一句话转待办」的捕获管线：本地规则优先，不调模型。
  late final CaptureResolver _capture =
      CaptureResolver(local: LocalTodoCaptureParser());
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
    final runtime = widget.agentRuntime ??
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

  String get _planLabel => switch (membership.plan.id) {
        'premium' => '高级版',
        'pro' => '专业版',
        _ => '免费版',
      };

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

  /// 从可选商品里为某个档位挑一个代表商品。
  ///
  /// [ui.UpgradeSheet] 是档位级 UI（按 `plan.id` 购买），同一档位的月付 / 年付 /
  /// 终身不能各出一行。优先级：月付 > 年付 > 终身 —— 月付起步价最低、决策门槛
  /// 最低，也保持原付费墙的展示；同优先级按目录声明顺序取第一个。
  PaywallItem? _representativeItem(PaywallState state, String planId) {
    int rank(BillingPeriod period) => switch (period) {
      BillingPeriod.monthly => 0,
      BillingPeriod.yearly => 1,
      BillingPeriod.lifetime => 2,
    };
    PaywallItem? best;
    var bestRank = 3;
    for (final item in state.selectableItems) {
      if (item.product.planId != planId) continue;
      final r = rank(item.product.period);
      if (best == null || r < bestRank) {
        best = item;
        bestRank = r;
      }
    }
    return best;
  }

  /// 把付费墙状态里的可买商品翻成档位级选项：只收可点的商品，每个档位一行，
  /// 标题和价格用商店给的本地化文案。
  List<PlanOption> _planOptionsFromPaywall(PaywallState state) {
    final options = <PlanOption>[];
    for (final plan in demoPlanCatalog.paid) {
      final item = _representativeItem(state, plan.id);
      if (item == null) continue;
      final storeProduct = item.storeProduct!;
      options.add(
        PlanOption(
          plan: plan,
          title: storeProduct.title,
          price: storeProduct.price,
          features: defaultFeatures(plan),
        ),
      );
    }
    return options;
  }

  /// 打开升级面板。
  ///
  /// 先查 `PaywallState`（四态），再决定开面板还是给提示：
  /// - available：正常开面板；
  /// - partial：只展示查得到的档位，并提示部分方案当前地区不可售；
  /// - noneAvailable：整体提示当前地区暂不可购买，不弹空面板；
  /// - storeUnavailable：整体提示商店暂时不可用稍后重试，和地区不卖分开。
  Future<void> _openUpgrade() async {
    final paywall = await queryPaywallState(
      catalog: demoProductCatalog,
      platform: demoStorePlatform,
      provider: billing,
    );
    if (!mounted) return;

    switch (paywall.availability) {
      case PaywallAvailability.noneAvailable:
        _toast('当前地区暂不可购买');
        return;
      case PaywallAvailability.storeUnavailable:
        _toast('商店暂时不可用，请稍后重试');
        return;
      case PaywallAvailability.available:
      case PaywallAvailability.partial:
        break;
    }

    final options = _planOptionsFromPaywall(paywall);
    if (options.isEmpty) {
      // available / partial 理论上至少有一个可买商品；目录和档位表对不上时兜底，
      // 不弹一个没有档位的空面板。
      _toast('商店里没有可购买的档位');
      return;
    }

    final note = [
      '当前方案：$_planLabel · '
          '${_remaining == null ? '不限次' : '今天还剩 $_remaining 次'}',
      if (paywall.showPartialNotice) '部分方案当前地区不可售',
    ].join('\n');

    await ui.UpgradeSheet.show(
      context,
      options: options,
      currentPlanId: membership.plan.id,
      note: note,
      onPurchase: (planId) async {
        final item = _representativeItem(paywall, planId);
        // 传给商店的是代表商品的商店 id（如 `premium:monthly`）；回执也带
        // 商店商品 id，由 MembershipManager 经商品目录 + 权益解析映射到档位。
        final productId = item?.storeProduct?.id ?? planId;
        final result = await membership.purchase(billing, productId);
        if (!mounted) return;
        // 面板本身是一个路由，pop 一次就关掉它（下面的页面不受影响）。
        // 面板弹在根导航器上（见 kit 的 UpgradeSheet.show），关它也要走根导航器。
        Navigator.of(context, rootNavigator: true).pop();
        await _loadRemaining();
        if (!mounted) return;
        setState(() {});
        log.system(switch (result) {
          PurchaseSuccess() => '已开通 $_planLabel：AI 额度提升到每天 '
              '${membership.plan.limits['ai']?.limit} 次'
              '${membership.has('export') ? '，已解锁导出' : ''}',
          PurchaseCancelled() => '已取消购买',
          PurchasePending() => '购买处理中，稍后会到账',
          PurchaseFailed(:final reason) => '购买失败：$reason',
        });
      },
      onRestore: () async {
        final result = await membership.restore(billing);
        if (!mounted) return;
        // 面板弹在根导航器上（见 kit 的 UpgradeSheet.show），关它也要走根导航器。
        Navigator.of(context, rootNavigator: true).pop();
        await _loadRemaining();
        if (!mounted) return;
        setState(() {});
        log.system(switch (result) {
          PurchaseSuccess() => '已恢复购买：$_planLabel',
          PurchaseCancelled() => '已取消恢复',
          PurchasePending() => '恢复处理中',
          PurchaseFailed(:final reason) => '恢复失败：$reason',
        });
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
    final agreed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        title: const Text('使用 AI 前请确认'),
        content: const Text(
          '你在对话里输入的内容和相关待办标题会发送给 AI 服务，用于生成回复和执行工具。'
          '拒绝后仅 AI 对话不可用，本地待办、撤销与提醒照常使用。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('拒绝'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('同意'),
          ),
        ],
      ),
    );
    _consentDialogOpen = false;
    widget.aiConsent.gate.resolve(agreed ?? false);
  }

  Future<void> _send() async {
    final text = inputC.text.trim();
    if (text.isEmpty || _busy) return;

    // 同意门：首次用 AI 前明示并征得同意；拒绝就不往下走（不扣额度、不调模型）。
    final agreed = await widget.aiConsent.ensureConsent();
    if (!agreed) {
      log.system('需要同意后才能使用 AI 功能');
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
    log.user(text);
    // 记住这一轮之前最后一次可撤销操作 —— 用来判断 agent 这轮有没有动数据。
    final undoBefore = store.lastAction?.undoToken;
    var reply = '';
    await for (final ev in session.send(text)) {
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

    final intent = await _capture.resolve(RawCapture(text: text)) ??
        plainTodoIntent(text);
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
  }

  /// 设置 / 修改 / 取消单条待办的提醒时间。
  /// 改期后 `TodoStore.changes` 会通知调度层取消旧通知并重排新的。
  Future<void> _setTodoReminder(Todo todo) async {
    final existing = todo.remindAt;
    if (existing != null) {
      final choice = await showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('待办提醒'),
          content: Text('当前提醒：${_formatRemindAt(existing)}'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, 'clear'),
              child: const Text('取消提醒'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, 'edit'),
              child: const Text('修改时间'),
            ),
            TextButton(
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
      context: context,
      initialDate: base.isBefore(now) ? now : base,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365 * 5)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    if (time == null || !mounted) return;
    final at = DateTime(date.year, date.month, date.day, time.hour, time.minute);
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
    unawaited(_disposeOwnedBilling?.call());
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
    final brief = TodayBrief.from(
      [
        for (final todo in _todos)
          BriefEntry(id: todo.id, title: todo.title, done: todo.done),
      ],
      now: DateTime.now(),
    );
    return ui.todayBriefText(brief, ui.KitStringsScope.of(context));
  }

  /// 待办面板 —— 列表条目、添加入口、单条删除都走 kit 的通用组件。
  ///
  /// 这份列表和 agent 用的是同一个 `TodoStore`：agent 调 `add_todo` 之后，
  /// 这里也会出现那一条（[`_reloadTodos`] 负责重读）。
  Widget _todoPanel(BuildContext context) {
    final tokens = ui.KitTheme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: ui.AppCard(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
        child: SizedBox(
          height: 172,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Text('待办', style: tokens.textTheme.titleSmall),
                    const SizedBox(width: 8),
                    // 今日摘要 —— 底座出文案，和通知 / 小组件用的是同一句。
                    Expanded(
                      child: Text(
                        _briefText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.textTheme.bodySmall
                            ?.copyWith(color: tokens.colorScheme.onSurfaceVariant),
                      ),
                    ),
                    ui.TextActionButton(
                      text: '删最后一个',
                      onPressed: _deleteLast,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    for (var i = 0; i < _todos.length; i++)
                      ui.AppListItem(
                        headlineText: _todos[i].title,
                        supportingText: _todos[i].remindAt == null
                            ? null
                            : '提醒 ${_formatRemindAt(_todos[i].remindAt!)}',
                        leadingBadge: i + 1,
                        trailingContent: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(
                                _todos[i].hasReminder
                                    ? Icons.alarm_on
                                    : Icons.alarm_outlined,
                                size: 20,
                              ),
                              tooltip: _todos[i].hasReminder ? '修改提醒' : '设置提醒',
                              onPressed: () => _setTodoReminder(_todos[i]),
                              constraints: const BoxConstraints.tightFor(
                                width: 32,
                                height: 32,
                              ),
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                            ),
                            IconButton(
                              icon: Icon(
                                _todos[i].done
                                    ? Icons.check_circle
                                    : Icons.check_circle_outline,
                                size: 20,
                              ),
                              tooltip: '完成',
                              onPressed: _todos[i].done
                                  ? null
                                  : () => _completeTodo(_todos[i]),
                              constraints: const BoxConstraints.tightFor(
                                width: 32,
                                height: 32,
                              ),
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 20),
                              tooltip: '删除',
                              onPressed: () => _deleteTodo(_todos[i]),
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
                    ui.AddListItem(text: '添加待办', onTap: _addTodo),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final isFree = membership.plan.id == 'free';
    return Scaffold(
      body: Column(
        children: [
          ui.Header(
            title: '待办助手',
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
              icon: const Icon(Icons.settings_outlined),
              tooltip: '设置',
              onPressed: widget.onOpenSettings,
            ),
          ),
          _todoPanel(context),
          Expanded(
            child: ui.ChatMessageList(
              messages: ui.mapChatMessages(log.messages),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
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
                const SizedBox(width: 8),
                ui.FilledIconButton(
                  icon: Icons.send,
                  tooltip: '发送',
                  enabled: !_busy,
                  onPressed: _send,
                ),
                if (_busy) ...[
                  const SizedBox(width: 8),
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ],
              ],
            ),
          ),
        ],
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
      context: ctx,
      builder: (c) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(8),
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
