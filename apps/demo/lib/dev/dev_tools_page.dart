import 'dart:async';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kDebugMode, kIsWeb, TargetPlatform;
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart' as ui;
import 'package:kit_membership/membership.dart'
    show BillingProvider, Membership;
import 'package:material_ui/material_ui.dart';

import '../demo_billing.dart';
import '../demo_membership.dart';
import '../demo_store.dart';
import '../platform/app_storage.dart';
import '../platform/update_gate.dart';
import 'dev_data_reset.dart';

/// Dev tools 页 —— **只在 debug 构建可见**（入口与路由都由 `devToolsVisible` 守卫）。
///
/// 复用现有机制，不新造状态：
/// - 环境/版本：构建期配置 + 现有 store 设置
/// - 功能开关：AI 开关 / 可用性 / 真实支付 / 更新检查（读的就是业务实际状态）
/// - 假商店：`DemoBilling` 的结果场景 + 购买记录，档位走 `MembershipManager.activate`
/// - 清空数据：逐份调用现有 store / storage 接口
/// - 日志尾巴：挂在 `KitLog.sink` 上的 `KitLogBuffer`
class DevToolsPage extends StatefulWidget {
  const DevToolsPage({
    super.key,
    required this.store,
    required this.storage,
    required this.billing,
    required this.logBuffer,
    required this.appVersion,
    required this.onBackClick,
    this.ratingPrompt,
  });

  final DemoStore store;
  final AppStorage storage;
  final BillingProvider billing;
  final KitLogBuffer logBuffer;
  final String appVersion;
  final VoidCallback onBackClick;
  final RatingPromptTracker? ratingPrompt;

  @override
  State<DevToolsPage> createState() => _DevToolsPageState();
}

class _DevToolsPageState extends State<DevToolsPage> {
  late final StreamSubscription<Membership> _membershipSub;
  late final StreamSubscription<void> _logSub;

  DemoStore get store => widget.store;

  @override
  void initState() {
    super.initState();
    store.addListener(_onChanged);
    store.aiConsent.addListener(_onChanged);
    _membershipSub = store.membership.membership.listen((_) => _onChanged());
    _logSub = widget.logBuffer.changes.listen((_) => _onChanged());
  }

  @override
  void dispose() {
    store.removeListener(_onChanged);
    store.aiConsent.removeListener(_onChanged);
    unawaited(_membershipSub.cancel());
    unawaited(_logSub.cancel());
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  String _platformName() {
    if (kIsWeb) return 'Web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'Android',
      TargetPlatform.iOS => 'iOS',
      TargetPlatform.macOS => 'macOS',
      TargetPlatform.windows => 'Windows',
      TargetPlatform.linux => 'Linux',
      TargetPlatform.fuchsia => 'Fuchsia',
    };
  }

  String _outcomeLabel(FakeStoreOutcome outcome) => switch (outcome) {
    FakeStoreOutcome.success => '成功',
    FakeStoreOutcome.cancelled => '用户取消',
    FakeStoreOutcome.failed => '失败',
    FakeStoreOutcome.unverified => '未验签',
  };

  Future<void> _activate(String planId) async {
    await store.membership.activate(planId);
    final billing = widget.billing;
    if (billing is DemoBilling) {
      if (planId == 'free') {
        billing.resetStore();
      } else {
        final products = demoProductCatalog.productsFor(billing.platform);
        final match = products.where((p) => p.planId == planId).toList();
        if (match.isNotEmpty) {
          billing.setOwned(match.first.storeId(billing.platform));
        }
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _clearData() async {
    final ok = await ui.ConfirmDialog.show(
      context,
      title: '清空本地数据',
      message: '将清空待办、通知、聊天记录、设置、引导、会员、提醒与评分状态，且不可恢复。',
      confirmText: '清空',
      dismissText: '取消',
    );
    if (!ok || !mounted) return;
    await clearDemoData(
      store: store,
      storage: widget.storage,
      ratingPrompt: widget.ratingPrompt,
      billing: widget.billing,
    );
    if (!mounted) return;
    _toast('已清空本地数据');
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ui.KitTheme.of(context);
    const updateConfig = UpdateBuildConfig();
    final billing = widget.billing;
    final demoBilling = billing is DemoBilling ? billing : null;
    final allEntries = widget.logBuffer.entries;
    final tail = allEntries.length > 50
        ? allEntries.sublist(allEntries.length - 50)
        : allEntries;
    final logText = tail.isEmpty
        ? '暂无日志'
        : tail.map((e) => e.format()).join('\n');

    return ui.SettingsScreen(
      settings: store.settings,
      onSettingsChange: store.updateSettings,
      onBackClick: widget.onBackClick,
      backgroundColor: Colors.transparent,
      extraSections: [
        const ui.SettingsSectionHeader(title: '环境 / 版本'),
        ui.SettingsCard(
          children: [
            _InfoRow(label: '应用版本', value: widget.appVersion),
            _InfoRow(label: '平台', value: _platformName()),
            _InfoRow(label: '构建模式', value: kDebugMode ? 'debug' : 'release'),
            _InfoRow(label: '界面语言', value: store.settings.language.name),
            _InfoRow(label: '主题风格', value: store.settings.themeStyle.name),
            _InfoRow(
              label: '更新检查',
              value: updateConfig.autoCheckEnabled ? '已配置' : '未配置',
            ),
            _InfoRow(
              label: '最低版本门槛',
              value: updateConfig.mandatoryThresholdConfigured
                  ? updateConfig.minSupportedVersion
                  : '关闭',
            ),
            _InfoRow(
              label: '支付通道',
              value: demoBilling != null ? '假商店 (DemoBilling)' : '真实通道',
            ),
          ],
        ),
        const ui.SettingsSectionHeader(title: '功能开关'),
        ui.SettingsCard(
          children: [
            _InfoRow(
              label: 'AI 助手',
              value: store.aiConsent.userDisabled ? '关闭' : '开启',
            ),
            _InfoRow(
              label: 'AI 可用性',
              value: store.aiAvailability.current.reason.name,
            ),
            _InfoRow(
              label: 'AI 已同意',
              value: store.aiConsent.hasConsented ? '是' : '否',
            ),
            _InfoRow(
              label: '真实支付 USE_REAL_BILLING',
              value: demoUseRealBilling ? '开启' : '关闭',
            ),
            _InfoRow(
              label: '更新自动检查',
              value: updateConfig.autoCheckEnabled ? '开启' : '关闭',
            ),
          ],
        ),
        if (widget.ratingPrompt != null) ...[
          const ui.SettingsSectionHeader(title: '评分引导'),
          ui.SettingsCard(
            children: [
              _RatingPromptStatusCard(
                tracker: widget.ratingPrompt!,
                version: widget.appVersion,
              ),
            ],
          ),
        ],
        const ui.SettingsSectionHeader(title: '假商店状态'),
        ui.SettingsCard(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _InfoRow(label: '当前档位', value: store.membership.plan.id),
                  if (demoBilling != null)
                    _InfoRow(
                      label: '假商店已购商品',
                      value: demoBilling.ownedProductId ?? '未购买',
                    ),
                  const SizedBox(height: 12),
                  Text('切换档位（MembershipManager.activate）', style: tokens.textTheme.labelLarge),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (id, label) in const [
                        ('free', '免费'),
                        ('premium', '高级'),
                        ('pro', '专业'),
                      ])
                        ui.KitFilterChip(
                          title: label,
                          isSelected: store.membership.plan.id == id,
                          onTap: () => unawaited(_activate(id)),
                        ),
                    ],
                  ),
                  if (demoBilling != null) ...[
                    const SizedBox(height: 16),
                    Text('下一次购买结果（假商店）', style: tokens.textTheme.labelLarge),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final outcome in FakeStoreOutcome.values)
                          ui.KitFilterChip(
                            title: _outcomeLabel(outcome),
                            isSelected: demoBilling.outcome == outcome,
                            onTap: () {
                              setState(() => demoBilling.outcome = outcome);
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: ui.SmallSecondaryButton(
                        text: '清除假商店购买记录',
                        onPressed: () {
                          demoBilling.resetStore();
                          setState(() {});
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const ui.SettingsSectionHeader(title: '数据'),
        ui.SettingsCard(
          children: [
            ui.AppSettingsRow(
              icon: Icons.delete_forever_outlined,
              title: '清空本地数据',
              subtitle: '待办 / 通知 / 聊天 / 设置 / 引导 / 会员 / 提醒',
              onClick: _clearData,
            ),
          ],
        ),
        ui.SettingsSectionHeader(title: '日志尾巴'),
        ui.SettingsCard(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '最近 ${tail.length} 条（最多显示 50 条）',
                          style: tokens.textTheme.labelLarge,
                        ),
                      ),
                      ui.TextActionButton(
                        text: '清空日志',
                        onPressed: () => widget.logBuffer.clear(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    constraints: const BoxConstraints(maxHeight: 240),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: tokens.colorScheme.surfaceContainerLow,
                      borderRadius: tokens.shapes.small,
                    ),
                    child: SingleChildScrollView(
                      child: Text(
                        logText,
                        style: tokens.textTheme.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          color: tokens.colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 评分引导本地策略的可观测面板：显示「为什么不弹」而不是只给一个 bool。
class _RatingPromptStatusCard extends StatefulWidget {
  const _RatingPromptStatusCard({
    required this.tracker,
    required this.version,
  });

  final RatingPromptTracker tracker;
  final String version;

  @override
  State<_RatingPromptStatusCard> createState() =>
      _RatingPromptStatusCardState();
}

class _RatingPromptStatusCardState extends State<_RatingPromptStatusCard> {
  RatingPromptState? _state;
  RatingPromptDecision? _decision;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final state = await widget.tracker.current();
    final decision = await widget.tracker.evaluate(widget.version);
    if (!mounted) return;
    setState(() {
      _state = state;
      _decision = decision;
    });
  }

  static String _reasonLabel(RatingPromptBlockReason? reason) => switch (reason) {
        null => '满足本地策略，下一次关键动作后可发起',
        RatingPromptBlockReason.notInitialized => '未初始化',
        RatingPromptBlockReason.insufficientUsageDays => '使用天数跨度不足',
        RatingPromptBlockReason.insufficientActiveDays => '跨天活跃天数不足',
        RatingPromptBlockReason.insufficientKeyActions => '关键动作次数不足',
        RatingPromptBlockReason.alreadyPromptedVersion => '本版本已请求过',
        RatingPromptBlockReason.cooldown => '冷却期内（或时钟回拨）',
        RatingPromptBlockReason.yearlyBudgetExceeded => '365 天请求预算已满',
      };

  @override
  Widget build(BuildContext context) {
    final state = _state;
    final lastPrompted = state != null && state.lastPromptedAtMillis > 0
        ? DateTime.fromMillisecondsSinceEpoch(state.lastPromptedAtMillis)
              .toString()
              .substring(0, 16)
        : '从未';
    return Column(
      children: [
        _InfoRow(
          label: '关键动作 / 活跃天数',
          value: state == null
              ? '读取中…'
              : '${state.keyActionCount} 次 / ${state.activeDayCount} 天',
        ),
        _InfoRow(label: '上次发起', value: lastPrompted),
        _InfoRow(
          label: '当前判定',
          value: _decision == null ? '读取中…' : _reasonLabel(_decision!.blockReason),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Align(
            alignment: Alignment.centerRight,
            child: ui.TextActionButton(text: '刷新', onPressed: _refresh),
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = ui.KitTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: tokens.textTheme.bodyMedium?.copyWith(
                color: tokens.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: tokens.textTheme.bodyMedium?.copyWith(
                color: tokens.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
