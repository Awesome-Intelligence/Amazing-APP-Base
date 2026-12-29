import 'package:kit/kit.dart' show ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../home_shell.dart';

/// 示例页：装成一个正儿八经的记账 app 首页。
///
/// 组件目录讲「单个组件长什么样」，模板屏讲「页面结构长什么样」，
/// 这一页讲第三件事：**组件拼在一起是什么产品**。
///
/// 页面上每个元素都来自底座的 kit_ui（Header / AppCard / StatsCard /
/// LinearProgressBar / KitFilterChip / AppListItem / InputDialog），
/// 业务数据是页面自己的假数据 —— 下游 fork 照这个骨架换成自己的业务即可。
class ShowcasePage extends StatefulWidget {
  const ShowcasePage({super.key, required this.onOpenSettings});

  /// 打开设置页。由外壳提供（设置页是路由，设置状态在 MaterialApp 之上）。
  final VoidCallback onOpenSettings;

  @override
  State<ShowcasePage> createState() => _ShowcasePageState();
}

class _ShowcasePageState extends State<ShowcasePage> {
  static const _categories = ['全部', '餐饮', '交通', '购物', '居家', '收入'];

  /// 预算上限（分）—— 用来演示进度条。金额一律按「分」存。
  static const _budget = 500000;

  int _category = 0;
  bool _scrolled = false;

  final List<_Entry> _entries = const [
    _Entry(
      title: '早餐铺',
      category: '餐饮',
      amount: 1850,
      note: '豆浆油条 + 煎饼',
      tagColor: 'clay',
    ),
    _Entry(
      title: '地铁',
      category: '交通',
      amount: 600,
      note: '通勤往返',
      tagColor: 'slate',
    ),
    _Entry(
      title: '超市采购',
      category: '居家',
      amount: 4260,
      note: '一周的菜',
      tagColor: 'sage',
    ),
    _Entry(
      title: '工资',
      category: '收入',
      amount: 1154000,
      note: '11 月薪资',
      tagColor: 'neutral',
      isIncome: true,
    ),
    _Entry(
      title: '耳机',
      category: '购物',
      amount: 79900,
      note: '降噪耳机',
      tagColor: 'mauve',
    ),
  ];

  List<_Entry> get _visible => _category == 0
      ? _entries
      : _entries.where((e) => e.category == _categories[_category]).toList();

  int get _expense =>
      _entries.where((e) => !e.isIncome).fold(0, (sum, e) => sum + e.amount);

  int get _income =>
      _entries.where((e) => e.isIncome).fold(0, (sum, e) => sum + e.amount);

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;

    final onOpenSidebar = DemoShellScope.maybeOf(context)?.onOpenSidebar;
    final header = Header(
      title: ios26 ? (_scrolled ? '我的账本' : '') : '我的账本',
      maxChars: 12,
      glassBackdrop: ios26 && _scrolled,
      leading1: onOpenSidebar == null
          ? null
          : IconButton(
              key: const ValueKey('demo_sidebar_button'),
              icon: Icon(themedIcon(context, Icons.view_sidebar_outlined)),
              tooltip: '侧边栏',
              onPressed: onOpenSidebar,
            ),
      // iOS 26：主操作放进工具栏（与设置图标合并为一组玻璃圆钮），
      // 不再用安卓式大 FAB 胶囊盖住列表金额；其它主题保持原 M3 FAB。
      action1: ios26
          ? IconButton(
              icon: Icon(themedIcon(context, Icons.add)),
              tooltip: '记一笔',
              onPressed: _addEntry,
            )
          : null,
      menu: IconButton(
        icon: Icon(themedIcon(context, Icons.settings_outlined)),
        tooltip: '设置',
        onPressed: widget.onOpenSettings,
      ),
    );

    final listView = NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (!ios26 || n.metrics.axis != Axis.vertical) return false;
        final next = n.metrics.pixels > 16;
        if (next != _scrolled) setState(() => _scrolled = next);
        return false;
      },
      child: ListView(
        padding: themedInsets(
          context,
          EdgeInsets.fromLTRB(
            16,
            ios26 ? MediaQuery.paddingOf(context).top + 56 + 4 : 8,
            16,
            ios26 ? MediaQuery.paddingOf(context).bottom + 104 : 96,
          ),
        ),
        children: [
          if (ios26) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 12),
              child: Text('我的账本', style: tokens.textTheme.displayLarge),
            ),
          ],
          _balanceCard(context),
          SizedBox(height: themedSpace(context, 12)),
          _budgetCard(context),
          SizedBox(height: themedSpace(context, 16)),
          _categoryChips(context),
          SizedBox(height: themedSpace(context, 8)),
          if (_visible.isEmpty)
            EmptyStates.noSearchResults(_categories[_category])
          else
            // inset-grouped：所有条目收进一张分组卡，行间用发丝线分隔，
            // 而不是每条一张 26pt 圆角卡（短行会退化成胶囊）。
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < _visible.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 0.5,
                        thickness: 0.5,
                        indent: 72,
                        endIndent: 16,
                        color: tokens.colorScheme.outlineVariant,
                      ),
                    _entryRow(context, _visible[i]),
                  ],
                ],
              ),
            ),
        ],
      ),
    );

    return Scaffold(
      // iOS 26 页面透明：底色由外壳 LiquidGlassBackdrop 铺，卡片才有白卡/灰底层级。
      backgroundColor: ios26 ? Colors.transparent : null,
      floatingActionButton: ios26
          ? null
          : KitFloatingActionButton(
              onPressed: _addEntry,
              icon: Icons.add,
              label: '记一笔',
            ),
      body: ios26
          ? Stack(
              children: [
                Positioned.fill(child: listView),
                Positioned(
                  top: MediaQuery.paddingOf(context).top + 52,
                  left: 0,
                  right: 0,
                  child: ScrollEdgeEffect(visible: _scrolled, height: 26),
                ),
                Align(alignment: Alignment.topCenter, child: header),
              ],
            )
          : Column(
              children: [
                header,
                Expanded(child: listView),
              ],
            ),
    );
  }

  /// 结余卡：一个主角数字 + 三个统计项。
  Widget _balanceCard(BuildContext context) {
    final tokens = KitTheme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CardTitle(
            icon: Icons.account_balance_wallet_outlined,
            title: '本月结余',
          ),
          SizedBox(height: themedSpace(context, 8)),
          Text(
            _money(_income - _expense),
            style: tokens.textTheme.headlineMedium?.copyWith(
              fontWeight: accessibleFontWeight(context, FontWeight.w600),
            ),
          ),
          SizedBox(height: themedSpace(context, 12)),
          StatsCard(
            stats: [
              StatItemData(
                title: '支出',
                value: _money(_expense),
                icon: Icons.trending_down,
                color: tokens.colorScheme.onSurfaceVariant,
              ),
              StatItemData(
                title: '收入',
                value: _money(_income),
                icon: Icons.trending_up,
                color: tokens.colorScheme.onSurfaceVariant,
              ),
              StatItemData(
                title: '笔数',
                value: '${_entries.length}',
                icon: Icons.receipt_long_outlined,
                color: tokens.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 预算卡：进度条 + 剩余额度。
  Widget _budgetCard(BuildContext context) {
    final tokens = KitTheme.of(context);
    final progress = (_expense / _budget).clamp(0.0, 1.0);
    final over = _expense > _budget;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CardTitle(
            icon: Icons.pie_chart_outline,
            title: '本月预算',
            trailing: Text(
              '${_money(_expense)} / ${_money(_budget)}',
              style: tokens.textTheme.labelMedium?.copyWith(
                color: over
                    ? tokens.colorScheme.error
                    : tokens.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          SizedBox(height: themedSpace(context, 12)),
          LinearProgressBar(
            progress: progress,
            color: over ? tokens.colorScheme.error : null,
          ),
          SizedBox(height: themedSpace(context, 8)),
          Text(
            over
                ? '已超支 ${_money(_expense - _budget)}'
                : '还能花 ${_money(_budget - _expense)}',
            style: tokens.textTheme.bodySmall?.copyWith(
              color: over
                  ? tokens.colorScheme.error
                  : tokens.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  /// 分类筛选：点一下就真的筛列表。
  Widget _categoryChips(BuildContext context) => KitFilterChipRowIndexed(
    options: _categories,
    selectedIndex: _category,
    onSelect: (i) => setState(() => _category = i),
  );

  Widget _entryRow(BuildContext context, _Entry entry) {
    final tokens = KitTheme.of(context);
    return AppListItem(
      headlineText: entry.title,
      supportingText: entry.note,
      leadingBadgeLabel: entry.category.substring(0, 1),
      // 单色徽章 + 单色标签：颜色只留给主操作/关键语义。
      leadingBadgeColor: tokens.colorScheme.onSurfaceVariant,
      trailingContent: Text(
        '${entry.isIncome ? '+' : '-'}${_money(entry.amount)}',
        style: tokens.textTheme.titleSmall?.copyWith(
          color: entry.isIncome
              ? tokens.extendedColors.success
              : tokens.colorScheme.onSurface,
          fontWeight: accessibleFontWeight(context, FontWeight.w600),
        ),
      ),
      tags: [entry.category],
      tagColors: const {
        '餐饮': 'neutral',
        '交通': 'neutral',
        '购物': 'neutral',
        '居家': 'neutral',
        '收入': 'neutral',
      },
      onTap: () => showAppNotice(
        context,
        message: '${entry.title} · ${entry.note}',
        severity: NoticeSeverity.info,
      ),
    );
  }

  /// 「记一笔」：输入金额就真的进列表 —— 示例页得能点，才像正经 app。
  Future<void> _addEntry() async {
    final input = await InputDialog.show(
      context,
      title: '记一笔',
      hint: '金额，例如 38.50',
      confirmText: '记下',
    );
    if (input == null || !mounted) return;
    final amount = double.tryParse(input.trim());
    if (amount == null || amount <= 0) {
      showAppNotice(
        context,
        message: '金额填个数字吧',
        severity: NoticeSeverity.warning,
      );
      return;
    }
    setState(() {
      _entries.insert(
        0,
        _Entry(
          title: '新的一笔',
          category: '餐饮',
          amount: (amount * 100).round(),
          note: '刚刚记下',
          tagColor: 'clay',
        ),
      );
    });
    showAppNotice(
      context,
      message: '已记一笔 ${_money((amount * 100).round())}',
      severity: NoticeSeverity.success,
    );
  }

  /// 金额显示：分转元，带千分位。
  String _money(int cents) {
    final negative = cents < 0;
    final parts = (cents.abs() / 100).toStringAsFixed(2).split('.');
    final digits = parts.first;
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return '${negative ? '-' : ''}¥${buffer.toString()}.${parts.last}';
  }
}

/// 一笔账。金额用「分」存 —— 浮点数记账会掉精度，真实项目都这么存。
class _Entry {
  const _Entry({
    required this.title,
    required this.category,
    required this.amount,
    required this.note,
    required this.tagColor,
    this.isIncome = false,
  });

  final String title;
  final String category;
  final int amount;
  final String note;
  final String tagColor;
  final bool isIncome;
}
