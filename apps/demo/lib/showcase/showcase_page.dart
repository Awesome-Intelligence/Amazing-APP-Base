import 'package:kit/kit.dart' show ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../home_shell.dart';
import '../theme/fab_location.dart';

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
      leading1: onOpenSidebar == null
          ? null
          : IconButton(
              key: const ValueKey('demo_sidebar_button'),
              icon: Icon(themedIcon(context, Icons.view_sidebar_outlined)),
              tooltip: '侧边栏',
              onPressed: onOpenSidebar,
            ),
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
            for (final entry in _visible) ...[
              _entryCard(context, entry),
              SizedBox(height: themedSpace(context, 8)),
            ],
        ],
      ),
    );

    return Scaffold(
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
      floatingActionButton: KitFloatingActionButton(
        onPressed: () => _addEntry(),
        icon: Icons.add,
        label: '记一笔',
      ),
      floatingActionButtonLocation: ios26
          ? const AboveFloatingTabBarFabLocation()
          : null,
    );
  }

  /// 结余卡：一个主角数字 + 三个统计项。
  Widget _balanceCard(BuildContext context) {
    final tokens = KitTheme.of(context);
    final scheme = tokens.colorScheme;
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
                color: scheme.error,
              ),
              StatItemData(
                title: '收入',
                value: _money(_income),
                icon: Icons.trending_up,
                color: tokens.extendedColors.success,
              ),
              StatItemData(
                title: '笔数',
                value: '${_entries.length}',
                icon: Icons.receipt_long_outlined,
                color: scheme.primary,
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

  Widget _entryCard(BuildContext context, _Entry entry) {
    final tokens = KitTheme.of(context);
    return AppCard(
      padding: ios26CardPadding(context),
      onTap: () => showAppNotice(
        context,
        message: '${entry.title} · ${entry.note}',
        severity: NoticeSeverity.info,
      ),
      child: AppListItem(
        headlineText: entry.title,
        supportingText: entry.note,
        leadingBadgeLabel: entry.category.substring(0, 1),
        leadingBadgeColor: tokens.tagColor(entry.tagColor),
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
        tagColors: {entry.category: entry.tagColor},
      ),
    );
  }

  /// iOS 26 列表卡内直接放 `AppListItem`（自带 16 内边距），不再叠一层 16。
  EdgeInsets ios26CardPadding(BuildContext context) =>
      KitTheme.of(context).themeStyle == ThemeStyle.ios26
      ? EdgeInsets.zero
      : const EdgeInsets.all(16);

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
