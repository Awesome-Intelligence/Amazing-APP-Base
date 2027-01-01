import 'package:material_ui/material_ui.dart';
import 'package:kit/kit.dart'
    show AppLanguage, BriefEntry, ThemeStyle, TodayBrief;
import 'package:kit/kit_ui.dart';

import 'gallery_feedback_section.dart';

/// 目录页用的「现在」—— 摘要卡要有一个相对时间才好看出「正在进行 / 接下来」。
final _now = DateTime.now();

/// 目录页展示用的档位 —— 真实数据来自 `BillingProvider.planOptions(catalog)`，
/// 价格文案由商店给；这里写死只是为了目录页不用起支付通道。
const _demoPlanOptions = [
  PlanOption(
    plan: Plan(
      id: 'premium',
      tier: 1,
      entitlements: {'export'},
      limits: {'ai': QuotaLimit(100, QuotaPeriod.daily)},
    ),
    title: '高级版',
    price: '¥28 / 月',
    features: [PlanFeature('导出数据'), PlanFeature('每天 AI 次数', '100')],
  ),
  PlanOption(
    plan: Plan(
      id: 'pro',
      tier: 2,
      entitlements: {'export'},
      limits: {'ai': QuotaLimit(300, QuotaPeriod.daily)},
    ),
    title: '专业版',
    price: '¥68 / 月',
    features: [PlanFeature('含高级版全部权益'), PlanFeature('每天 AI 次数', '300')],
  ),
];

/// 组件目录 —— kit 已迁移组件的可视化清单。
///
/// 存在的意义：单元测试只能证明「点得动」，证明不了「五套风格下都好看」。
/// 这一页把所有组件摆在同一个滚动流里，切风格/切深浅/切语言之后一眼就能看出
/// 哪块没跟上主题（比如某处写死了圆角、某处用了硬编码颜色）。
///
class GalleryPage extends StatefulWidget {
  const GalleryPage({
    super.key,
    required this.onOpenSettings,
    required this.unreadCount,
  });

  final VoidCallback onOpenSettings;

  /// 真实的未读通知数 —— 目录页里的角标不写死，跟底栏那个是同一个数。
  final int unreadCount;

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> {
  int _filterIndex = 0;
  bool _tagSelected = false;
  bool _scrolled = false;
  bool _checked = true;
  bool _toggle = true;
  String _colorName = 'rose';
  String _field = '';
  String _errorField = '';
  String _composer = '';
  String _query = '';
  DateTime _selectedDate = DateTime(2026, 11, 15);
  String _priority = 'medium';
  int _navIndex = 0;

  /// 联系人列表要能被删 —— 头像堆叠的展开态才会真的收起来。
  final List<ContactItem> _contacts = [
    const ContactItem(id: '1', name: '张三'),
    const ContactItem(id: '2', name: '李四'),
    const ContactItem(id: '3', name: '王五'),
    const ContactItem(id: '4', name: '赵六'),
    const ContactItem(id: '5', name: '孙悟空'),
    const ContactItem(id: '6', name: '周七'),
  ];

  void _removeContact(ContactItem c) {
    setState(() => _contacts.removeWhere((e) => e.id == c.id));
    _toast('移除 ${c.name}');
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);

    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final header = Header(
      title: ios26 ? (_scrolled ? '组件目录' : '') : '组件目录',
      maxChars: 12,
      glassBackdrop: ios26 && _scrolled,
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
            ios26 ? MediaQuery.paddingOf(context).bottom + 104 : 32,
          ),
        ),
        children: [
          if (ios26) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 12),
              child: Text('组件目录', style: tokens.textTheme.displayLarge),
            ),
          ],
          GallerySection(
            title: '按钮',
            child: Wrap(
              spacing: themedSpace(context, 12),
              runSpacing: themedSpace(context, 12),
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                PrimaryButton(text: '主要操作', onPressed: () {}),
                SecondaryButton(text: '次要操作', onPressed: () {}),
                SmallSecondaryButton(text: '小号', onPressed: () {}),
                FilledIconButton(icon: Icons.add, onPressed: () {}),
                TextActionButton(text: '文字按钮', onPressed: () {}),
                PrimaryButton(text: '禁用', onPressed: () {}, enabled: false),
              ],
            ),
          ),
          GallerySection(
            title: '卡片',
            // AppCard / SmallCard 自带白卡表面：不再套一层外层 AppCard（禁止卡中套卡）。
            framed: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const CardTitle(icon: Icons.inbox, title: 'AppCard'),
                      SizedBox(height: themedSpace(context, 8)),
                      Text('带内边距的通用卡片', style: tokens.textTheme.bodyMedium),
                    ],
                  ),
                ),
                SizedBox(height: themedSpace(context, 12)),
                SmallCard(
                  child: Text(
                    'SmallCard 更紧凑',
                    style: tokens.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          GallerySection(
            title: '标签与选择',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: themedSpace(context, 8),
                  runSpacing: themedSpace(context, 8),
                  children: [
                    for (var i = 0; i < 4; i++)
                      KitFilterChip(
                        title: ['全部', '进行中', '已完成', '已归档'][i],
                        isSelected: _filterIndex == i,
                        onTap: () => setState(() => _filterIndex = i),
                      ),
                  ],
                ),
                SizedBox(height: themedSpace(context, 12)),
                Wrap(
                  spacing: themedSpace(context, 8),
                  runSpacing: themedSpace(context, 8),
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const AppBadge(text: '高级版'),
                    TagText(text: '标签', color: tokens.tagColor('sage')),
                    SelectableTag(
                      text: '可选中',
                      isSelected: _tagSelected,
                      onTap: () => setState(() => _tagSelected = !_tagSelected),
                    ),
                    AddTagChip(onTap: () {}),
                    AnswerChip(text: '快捷回答', onTap: () {}),
                  ],
                ),
                SizedBox(height: themedSpace(context, 12)),
                Row(
                  children: [
                    KitCheckbox(
                      isChecked: _checked,
                      onCheckedChange: (v) => setState(() => _checked = v),
                    ),
                    SizedBox(width: themedSpace(context, 8)),
                    Text('复选框', style: tokens.textTheme.bodyMedium),
                  ],
                ),
                SizedBox(height: themedSpace(context, 12)),
                ColorDotRow(
                  colorNames: const [
                    'neutral',
                    'rose',
                    'sage',
                    'mauve',
                    'clay',
                  ],
                  selectedColorName: _colorName,
                  onColorSelected: (name) => setState(() => _colorName = name),
                ),
              ],
            ),
          ),
          GallerySection(
            title: '输入',
            child: Column(
              children: [
                SimpleTextField(
                  value: _field,
                  onValueChange: (v) => setState(() => _field = v),
                  label: '单行输入',
                  hint: '说点什么',
                ),
                SizedBox(height: themedSpace(context, 12)),
                SimpleTextField(
                  value: _errorField,
                  onValueChange: (v) => setState(() => _errorField = v),
                  label: '错误态（输入后恢复）',
                  isError: _errorField.trim().isEmpty,
                  helperText: '这一项必填',
                ),
                SizedBox(height: themedSpace(context, 12)),
                // 内联放在内容区的搜索框按 HIG 用标准灰填充样式；工具栏内才传 inToolbar: true。
                KitSearchBar(
                  query: _query,
                  onQueryChange: (v) => setState(() => _query = v),
                  onSearch: () => _toast('搜索：$_query'),
                  onFilterClick: () => _toast('打开筛选'),
                  filterActive: _filterIndex != 0,
                ),
                SizedBox(height: themedSpace(context, 12)),
                ComposerField(
                  value: _composer,
                  onValueChange: (v) => setState(() => _composer = v),
                  placeholder: '对话输入条',
                  onMicTap: () => _toast('语音输入未接入', NoticeSeverity.warning),
                  micContentDescription: '语音输入',
                  onSubmit: () => _toast('发送：$_composer'),
                ),
              ],
            ),
          ),
          GallerySection(
            title: '列表行',
            cardPadding: ios26 ? EdgeInsets.zero : null,
            child: Column(
              children: [
                AppListItem(
                  headlineText: '带序号徽章的条目',
                  supportingText: '副标题说明',
                  leadingBadge: 1,
                  leadingBadgeColor: tokens.colorScheme.onSurfaceVariant,
                  tags: const ['sage', 'clay'],
                  // 值是色名（tagColor 的键），不是 Color —— 组件自己按主题取色，
                  // 页面传 Color 的话换风格时标签就不会跟着变了。
                  // 单色铬层：列表标签默认中性色，彩色标签在下方单独展示。
                  tagColors: const {'sage': 'neutral', 'clay': 'neutral'},
                  progress: 0.6,
                  onTap: () {},
                ),
                // 分隔线走 1 物理像素 HairlineSeparator，左缩进对齐该行文字起点
                // （HIG Lists and tables：分组行用分隔线表达归属）。
                if (ios26) const HairlineSeparator(inset: 72, endInset: 16),
                AppListItem(
                  headlineText: '带尾部文字的条目',
                  trailingText: '今天',
                  onTap: () {},
                ),
                if (ios26) const HairlineSeparator(inset: 16, endInset: 16),
                AddListItem(text: '添加一条', onTap: () {}),
                if (ios26) const HairlineSeparator(inset: 40, endInset: 16),
                SizedBox(height: themedSpace(context, ios26 ? 0 : 8)),
                AppSettingsRow(
                  icon: Icons.palette_outlined,
                  title: '设置行（带箭头）',
                  value: '示例值',
                  onClick: widget.onOpenSettings,
                ),
                if (ios26) const HairlineSeparator(inset: 57, endInset: 16),
                ToggleRow(
                  title: '开关行',
                  subtitle: '整行可点',
                  icon: Icons.animation_outlined,
                  isChecked: _toggle,
                  onCheckedChange: (v) => setState(() => _toggle = v),
                ),
                if (ios26) const HairlineSeparator(inset: 16, endInset: 16),
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, ios26 ? 12 : 0),
                  child: Wrap(
                    children: [
                      AppIconTile(
                        icon: Icons.star_outline,
                        label: '收藏',
                        onClick: () {},
                      ),
                      SizedBox(width: themedSpace(context, 24)),
                      AppIconTile(
                        icon: Icons.share_outlined,
                        label: '分享',
                        onClick: () {},
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          GallerySection(
            title: '日历',
            // AppCalendar 自带白卡表面，不再套外层卡（禁止卡中套卡）。
            framed: false,
            child: Center(
              child: ConstrainedBox(
                // 手机屏（内容宽 408）占满与其它分组卡同宽；iPad / 宽屏封顶
                // 440 居中，不拉成超宽日历。
                constraints: const BoxConstraints(maxWidth: 440),
                child: AppCalendar(
                  selectedDate: _selectedDate,
                  onDateSelected: (d) => setState(() => _selectedDate = d),
                  viewMode: CalendarViewMode.monthWeekHighlight,
                  onViewModeChange: (m) => _toast('切换视图：${m.name}'),
                  onWeekSelected: (d) => _toast('选中整周（周日 ${d.month}/${d.day}）'),
                ),
              ),
            ),
          ),
          GallerySection(
            title: '骨架屏',
            cardPadding: ios26 ? EdgeInsets.zero : null,
            child: Column(
              children: [
                // iOS 26 卡片零内边距 → 文本行自己缩进 16 对齐 SkeletonListItem
                // 的行内边距（两者文字起点都落在 32pt，不互相错位）。
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    ios26 ? 16 : 0,
                    ios26 ? 16 : 0,
                    ios26 ? 16 : 0,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonTextLine(width: 160),
                      SizedBox(height: themedSpace(context, 8)),
                      SkeletonTextLine(),
                      SizedBox(height: themedSpace(context, 8)),
                      SkeletonTextLine(width: 200, lineHeight: 12),
                    ],
                  ),
                ),
                SizedBox(height: themedSpace(context, 16)),
                SkeletonListItem(),
                SkeletonListItem(showAvatar: false),
                if (ios26) SizedBox(height: 8),
              ],
            ),
          ),
          GallerySection(
            title: '空状态',
            framed: false,
            child: Column(
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      EmptyStates.goals(),
                      const HairlineSeparator(inset: 16, endInset: 16),
                      EmptyStates.noSearchResults('关键词'),
                      const HairlineSeparator(inset: 16, endInset: 16),
                      EmptyStates.noFilterResults(),
                    ],
                  ),
                ),
                SizedBox(height: themedSpace(context, 12)),
                SettingsCard(
                  margin: EdgeInsets.zero,
                  children: const [EmptyHintRow(text: '分组内空态：一行次级提示')],
                ),
              ],
            ),
          ),
          GallerySection(
            title: '字段行',
            framed: false,
            child: SettingsCard(
              // 列表已自带 16pt 页面边距，这里不再叠第二层 16pt 外边距。
              margin: EdgeInsets.zero,
              // 字段行没有前置图标砖，分隔线缩进对齐文字起点 16。
              dividerIndent: 16,
              children: const [
                FieldRow(label: '名称', value: '值'),
                FieldRow(label: '主题风格', value: 'iOS 26'),
                FieldRow(label: '界面语言', value: '简体中文'),
              ],
            ),
          ),
          const GalleryFeedbackSection(),
          GallerySection(
            title: '菜单与下拉',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'SimpleMenuButton',
                      style: tokens.textTheme.bodyMedium,
                    ),
                    const Spacer(),
                    SimpleMenuButton(
                      items: const [
                        SimpleMenuItem(title: '重命名', icon: Icons.edit_outlined),
                        SimpleMenuItem(
                          title: '移动到…',
                          icon: Icons.drive_file_move_outline,
                        ),
                        SimpleMenuItem.divider(),
                        SimpleMenuItem(
                          title: '删除',
                          icon: Icons.delete_outline,
                          destructive: true,
                        ),
                      ],
                      onItemSelected: (p, s) => _toast('选第 $p 项（子索引 $s）'),
                    ),
                  ],
                ),
                SizedBox(height: themedSpace(context, 8)),
                Row(
                  children: [
                    Text('ActionMenuRow', style: tokens.textTheme.bodyMedium),
                    const Spacer(),
                    ActionMenuRow(
                      onEdit: () => _toast('编辑'),
                      onDelete: () => _toast('删除'),
                    ),
                  ],
                ),
                SizedBox(height: themedSpace(context, 16)),
                SelectDropdown<String>(
                  label: '优先级',
                  options: const [
                    DropdownOption(label: '低', value: 'low'),
                    DropdownOption(label: '中', value: 'medium'),
                    DropdownOption(label: '高', value: 'high'),
                  ],
                  selectedOption: _priority,
                  onOptionSelected: (v) => setState(() => _priority = v),
                ),
                SizedBox(height: themedSpace(context, 12)),
                SelectDropdown<String>(
                  label: '禁用态',
                  options: const [DropdownOption(label: '不可选', value: 'x')],
                  selectedOption: 'x',
                  onOptionSelected: (_) {},
                  enabled: false,
                ),
              ],
            ),
          ),
          GallerySection(
            title: '头像',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    UserAvatar(avatar: null, name: '张三'),
                    SizedBox(width: themedSpace(context, 12)),
                    UserAvatar(avatar: null, name: '李四', size: 32),
                    SizedBox(width: themedSpace(context, 12)),
                    UserAvatar(avatar: null, name: '👍', size: 64),
                  ],
                ),
                SizedBox(height: themedSpace(context, 16)),
                AvatarStack(
                  contacts: _contacts,
                  onContactClick: (c) => _toast('打开 ${c.name}'),
                  onRemoveContact: _removeContact,
                  maxVisible: 4,
                ),
                SizedBox(height: themedSpace(context, 12)),
                Text(
                  '点击头像堆叠展开 / 收起，展开后点头像露出删除',
                  style: tokens.textTheme.labelSmall?.copyWith(
                    color: tokens.colorScheme.onSurfaceVariant,
                  ),
                ),
                SizedBox(height: themedSpace(context, 16)),
                ExpandedAvatarRow(
                  contacts: _contacts.take(3).toList(),
                  onContactClick: (c) => _toast('打开 ${c.name}'),
                  onRemoveContact: _removeContact,
                ),
              ],
            ),
          ),
          GallerySection(
            title: '统计卡',
            framed: !ios26,
            child: StatsCard(
              stats: [
                StatItemData(
                  title: '进行中',
                  value: '3',
                  icon: Icons.timelapse,
                  color: tokens.colorScheme.primary,
                ),
                StatItemData(
                  title: '已完成',
                  value: '12',
                  icon: Icons.check_circle_outline,
                  color: tokens.extendedColors.success,
                ),
                StatItemData(
                  title: '已归档',
                  value: '48',
                  icon: Icons.inventory_2_outlined,
                  color: tokens.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
          GallerySection(
            title: '今日摘要',
            // TodayBriefCard 自带 AppCard 表面。
            framed: false,
            child: TodayBriefCard(
              brief: TodayBrief.from([
                BriefEntry(
                  id: 'b1',
                  title: '跑步',
                  startsAt: _now.subtract(const Duration(minutes: 40)),
                  endsAt: _now.add(const Duration(minutes: 20)),
                ),
                BriefEntry(
                  id: 'b2',
                  title: '开会',
                  startsAt: _now.add(const Duration(hours: 2)),
                ),
                const BriefEntry(id: 'b3', title: '写周报'),
              ], now: _now),
              onEntryTap: (entry) => _toast('打开 ${entry.title}'),
            ),
          ),
          GallerySection(
            title: '底部导航 + 分页指示器',
            child: Column(
              children: [
                // HIG Tab bars：标签栏只放导航目的地，动作放工具栏。
                MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    padding: MediaQuery.paddingOf(context).copyWith(bottom: 0),
                  ),
                  child: AppBottomNavigation(
                    items: [
                      const BottomNavItem(
                        label: '首页',
                        icon: Icons.home_outlined,
                        selectedIcon: Icons.home,
                      ),
                      BottomNavItem(
                        label: '消息',
                        icon: Icons.mail_outline,
                        selectedIcon: Icons.mail,
                        badgeCount: widget.unreadCount,
                      ),
                      const BottomNavItem(label: '搜索', icon: Icons.search),
                      const BottomNavItem(
                        label: '我的',
                        icon: Icons.person_outline,
                        selectedIcon: Icons.person,
                      ),
                    ],
                    selectedIndex: _navIndex,
                    onItemSelected: (i) => setState(() => _navIndex = i),
                  ),
                ),
                SizedBox(height: themedSpace(context, 8)),
                SizedBox(
                  height: 64,
                  child: Row(
                    mainAxisAlignment: ios26
                        ? MainAxisAlignment.center
                        : MainAxisAlignment.spaceBetween,
                    children: [
                      if (!ios26)
                        Text('竖排分页点', style: tokens.textTheme.bodyMedium),
                      PageIndicator(
                        pageCount: 4,
                        currentPage: _navIndex % 4,
                        axis: ios26 ? Axis.horizontal : Axis.vertical,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          GallerySection(
            title: '弹窗',
            child: Wrap(
              spacing: themedSpace(context, 12),
              runSpacing: themedSpace(context, 12),
              children: [
                SecondaryButton(
                  text: '确认框',
                  onPressed: () => ConfirmDialog.show(
                    context,
                    title: '确认操作',
                    message: '这是一段说明文字。',
                  ),
                ),
                SecondaryButton(
                  text: '单选',
                  onPressed: () => SelectDialog.show(
                    context,
                    title: '选一个',
                    options: const ['选项一', '选项二', '选项三'],
                    selectedIndex: 0,
                  ),
                ),
                SecondaryButton(
                  text: '删除确认',
                  onPressed: () => DeleteConfirmDialog.show(context),
                ),
                SecondaryButton(
                  text: '输入框',
                  onPressed: () =>
                      InputDialog.show(context, title: '输入名称', hint: '例如：周报'),
                ),
              ],
            ),
          ),
          GallerySection(
            title: '会员',
            child: Wrap(
              spacing: themedSpace(context, 12),
              runSpacing: themedSpace(context, 12),
              children: [
                SecondaryButton(
                  text: '会员付费墙',
                  onPressed: () =>
                      MembershipPaywall.show(context, message: '导出需要会员'),
                ),
                SecondaryButton(
                  text: '额度付费墙',
                  onPressed: () => QuotaPaywall.show(
                    context,
                    reason: QuotaReason.ai,
                    limit: 3,
                  ),
                ),
                SecondaryButton(
                  text: '升级面板',
                  onPressed: () => UpgradeSheet.show(
                    context,
                    options: _demoPlanOptions,
                    // 假装已是高级版，这样面板上能同时看到
                    // 「当前方案」和被禁用按钮长什么样。
                    currentPlanId: 'premium',
                    onPurchase: (id) => _toast('购买：$id'),
                    onRestore: () => _toast('恢复购买'),
                  ),
                ),
              ],
            ),
          ),
          const GallerySection(
            title: '对话',
            child: SizedBox(
              height: 320,
              child: ChatMessageList(
                messages: [
                  ChatMessage.user('帮我看看今天有什么安排'),
                  ChatMessage.assistant(
                    text: '你有 3 件待办，其中 1 件今天到期。',
                    steps: [
                      ChatStep(
                        tool: 'list_todos',
                        args: '{}',
                        status: ChatStepStatus.done,
                        result: '共 3 条',
                      ),
                    ],
                  ),
                  ChatMessage.system('已升级到高级版'),
                  ChatMessage.error('网络断了'),
                ],
              ),
            ),
          ),
          GallerySection(
            title: '工具审批',
            // ToolApprovalCard 自带白卡与描边。
            framed: false,
            child: ToolApprovalCard(
              tool: 'delete_todo',
              args: '{"id":"abc"}',
              risk: '该操作会修改本地数据，确认后无法撤销',
              onDeny: () => _toast('已拒绝'),
              onAllowOnce: () => _toast('允许一次'),
              onAllowAlways: () => _toast('本任务免确认'),
            ),
          ),
          GallerySection(
            title: '语言',
            child: Wrap(
              spacing: themedSpace(context, 8),
              children: [
                for (final lang in AppLanguage.values)
                  SecondaryButton(
                    // 用本地化语言名（跟随系统 / 简体中文…），不显示枚举名。
                    text: KitStringsScope.of(context).languageName(lang),
                    onPressed: () =>
                        _toast('语言示例：${KitStrings.forLanguage(lang).cancel}'),
                  ),
              ],
            ),
          ),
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
    );
  }

  /// 用 kit 自己的提示条，顺带验证它在真实页面里能用。
  void _toast(String text, [NoticeSeverity severity = NoticeSeverity.info]) =>
      showAppNotice(context, message: text, severity: severity);
}
