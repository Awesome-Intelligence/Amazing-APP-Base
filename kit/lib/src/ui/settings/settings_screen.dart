import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../settings/app_language.dart';
import '../../settings/app_settings.dart';
import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import '../components/dialogs.dart';
import '../components/header.dart';
import '../components/menu.dart';
import '../components/scroll_edge_effect.dart';
import '../components/settings_rows.dart';
import '../components/toggle_row.dart';

/// 设置页 —— 底座自带的通用设置（外观 / 动效 / 语言）。
///
/// 状态由调用方持有并落盘（kit 自带 [SettingsStore]）：本页只管显示和回调，
/// 不碰存储 —— 这样 app 想存哪、怎么存都行。
///
/// app 自己的设置项（账号、数据管理等）用 [extraSections] 插在通用项下面。
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.onSettingsChange,
    required this.onBackClick,
    this.extraSections = const [],
    this.canChangeThemeStyle,
    this.onThemeStyleBlocked,
    this.backgroundColor,
  });

  final AppSettings settings;
  final ValueChanged<AppSettings> onSettingsChange;
  final VoidCallback onBackClick;

  /// app 自己的设置分区，接在「语言」下面。
  ///
  /// 传 `[SettingsSectionHeader('账号'), SettingsCard([...])]` 这种现成 widget 即可。
  final List<Widget> extraSections;

  /// 切主题风格前的闸门；返回 false 时不打开选择框，改为调 [onThemeStyleBlocked]。
  /// app 用它接会员权益（底座不认识 entitlement 名字）。
  final bool Function()? canChangeThemeStyle;

  /// 被 [canChangeThemeStyle] 拦住时的回调（例：弹升级面板）。
  final VoidCallback? onThemeStyleBlocked;

  /// 页面底色。传 `Colors.transparent` 可以让页面透出外层的毛玻璃 / 纸纹背景
  /// （见 `VibrancyBackdrop` / `PaperTexture`）；不传用主题 surface。
  final Color? backgroundColor;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _scrolled = false;

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis == Axis.vertical) {
      final next = notification.metrics.pixels > 16;
      if (next != _scrolled) setState(() => _scrolled = next);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);
    final settings = widget.settings;
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final options = KitTheme.optionsOf(context);
    final resolvedStyle = options.resolveStyle(settings.themeStyle);
    final styles = ThemeStyle.values
        .where(options.themeStyles.contains)
        .toList();

    final header = Header(
      title: ios26 ? (_scrolled ? strings.settings : '') : strings.settings,
      leading1: IconButton(
        onPressed: widget.onBackClick,
        icon: Icon(themedIcon(context, Icons.arrow_back)),
        tooltip: strings.back,
      ),
      glassBackdrop: ios26 && _scrolled,
    );
    final listView = NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: ListView(
        padding: themedInsets(
          context,
          EdgeInsets.only(
            top: ios26 ? MediaQuery.paddingOf(context).top + 56 + 4 : 0,
            bottom: ios26 ? MediaQuery.paddingOf(context).bottom + 32 : 24,
          ),
        ),
        children: [
          if (ios26)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
              child: Text(
                strings.settings,
                style: tokens.textTheme.displayLarge,
              ),
            ),
          SettingsSectionHeader(title: strings.appearance),
          SettingsCard(
            children: [
              _pickerRow(
                context,
                icon: Icons.palette_outlined,
                title: strings.themeStyle,
                value: strings.themeStyleName(resolvedStyle),
                options: [
                  for (final style in styles) strings.themeStyleName(style),
                ],
                selectedIndex: styles.indexOf(resolvedStyle),
                onSelected: (i) {
                  if (i < 0 || i >= styles.length) return;
                  widget.onSettingsChange(
                    settings.copyWith(themeStyle: styles[i]),
                  );
                },
                onOpenDialog: () => _pickStyle(context),
                canOpen: widget.canChangeThemeStyle,
                onBlocked: widget.onThemeStyleBlocked,
              ),
              if (options.darkMode)
                _pickerRow(
                  context,
                  icon: Icons.dark_mode_outlined,
                  title: strings.appearanceMode,
                  value: strings.appearanceModeName(
                    options.effectiveAppearanceMode(settings.appearanceMode),
                  ),
                  options: [
                    for (final mode in AppearanceMode.values)
                      strings.appearanceModeName(mode),
                  ],
                  selectedIndex: AppearanceMode.values.indexOf(
                    settings.appearanceMode,
                  ),
                  onSelected: (i) {
                    if (i < 0 || i >= AppearanceMode.values.length) return;
                    widget.onSettingsChange(
                      settings.copyWith(
                        appearanceMode: AppearanceMode.values[i],
                      ),
                    );
                  },
                  onOpenDialog: () => _pickAppearance(context),
                ),
              ToggleRow(
                icon: Icons.animation_outlined,
                title: strings.reduceMotion,
                subtitle: strings.reduceMotionDesc,
                isChecked: settings.reducedMotion,
                onCheckedChange: (v) => widget.onSettingsChange(
                  settings.copyWith(reducedMotion: v),
                ),
              ),
            ],
          ),
          SettingsSectionHeader(title: strings.language),
          SettingsCard(
            children: [
              _pickerRow(
                context,
                icon: Icons.language_outlined,
                title: strings.languageSetting,
                value: strings.languageName(settings.language),
                options: [
                  for (final lang in AppLanguage.values)
                    strings.languageName(lang),
                ],
                selectedIndex: AppLanguage.values.indexOf(settings.language),
                onSelected: (i) {
                  if (i < 0 || i >= AppLanguage.values.length) return;
                  widget.onSettingsChange(
                    settings.copyWith(language: AppLanguage.values[i]),
                  );
                },
                onOpenDialog: () => _pickLanguage(context),
              ),
            ],
          ),
          ...widget.extraSections,
        ],
      ),
    );

    return Scaffold(
      backgroundColor:
          widget.backgroundColor ??
          (ios26 ? Colors.transparent : tokens.colorScheme.surface),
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

  /// 设置行选择器：
  /// - iOS 26：行内值是下拉菜单触发器（[SimpleMenuAnchor]），点开菜单勾选当前项、
  ///   点选即生效并收起 —— 少量互斥选项不该弹带「取消/确认」的模态选择框；
  ///   [canOpen] 返回 false 时不开菜单，走 [onBlocked]（如主题风格权益闸门）；
  /// - 其它主题：保持 `AppSettingsRow` + 原有 [SelectDialog] 先选后确认流程。
  Widget _pickerRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String value,
    required List<String> options,
    required int selectedIndex,
    required ValueChanged<int> onSelected,
    required VoidCallback onOpenDialog,
    bool Function()? canOpen,
    VoidCallback? onBlocked,
  }) {
    if (KitTheme.of(context).themeStyle != ThemeStyle.ios26) {
      return AppSettingsRow(
        icon: icon,
        title: title,
        value: value,
        onClick: onOpenDialog,
      );
    }
    return SimpleMenuAnchor(
      items: [
        for (var i = 0; i < options.length; i++)
          SimpleMenuItem(title: options[i], selected: i == selectedIndex),
      ],
      onItemSelected: (parentIndex, _) => onSelected(parentIndex),
      builder: (context, toggle) => AppSettingsRow(
        icon: icon,
        title: title,
        value: value,
        onClick: () {
          if (canOpen != null && !canOpen()) {
            onBlocked?.call();
            return;
          }
          toggle();
        },
      ),
    );
  }

  Future<void> _pickStyle(BuildContext context) async {
    final can = widget.canChangeThemeStyle;
    if (can != null && !can()) {
      widget.onThemeStyleBlocked?.call();
      return;
    }
    final strings = KitStringsScope.of(context);
    final settings = widget.settings;
    final options = KitTheme.optionsOf(context);
    final styles = ThemeStyle.values
        .where(options.themeStyles.contains)
        .toList();
    if (styles.isEmpty) return;
    final resolved = options.resolveStyle(settings.themeStyle);
    final picked = await SelectDialog.show(
      context,
      title: strings.themeStyle,
      options: [for (final style in styles) strings.themeStyleName(style)],
      selectedIndex: styles.indexOf(resolved),
    );
    if (picked == null || picked < 0 || picked >= styles.length) return;
    widget.onSettingsChange(settings.copyWith(themeStyle: styles[picked]));
  }

  Future<void> _pickAppearance(BuildContext context) async {
    if (!KitTheme.optionsOf(context).darkMode) return;
    final strings = KitStringsScope.of(context);
    final settings = widget.settings;
    final picked = await SelectDialog.show(
      context,
      title: strings.appearanceMode,
      options: [
        for (final mode in AppearanceMode.values)
          strings.appearanceModeName(mode),
      ],
      selectedIndex: AppearanceMode.values.indexOf(settings.appearanceMode),
    );
    if (picked == null) return;
    widget.onSettingsChange(
      settings.copyWith(appearanceMode: AppearanceMode.values[picked]),
    );
  }

  Future<void> _pickLanguage(BuildContext context) async {
    final strings = KitStringsScope.of(context);
    final settings = widget.settings;
    final picked = await SelectDialog.show(
      context,
      title: strings.languageSetting,
      options: [
        for (final lang in AppLanguage.values) strings.languageName(lang),
      ],
      selectedIndex: AppLanguage.values.indexOf(settings.language),
    );
    if (picked == null) return;
    widget.onSettingsChange(
      settings.copyWith(language: AppLanguage.values[picked]),
    );
  }
}

/// 小节标题（M3 list section header）。
class SettingsSectionHeader extends StatelessWidget {
  const SettingsSectionHeader({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    return Padding(
      padding: themedInsets(
        context,
        ios26
            ? const EdgeInsets.fromLTRB(28, 22, 28, 8)
            : const EdgeInsets.fromLTRB(16, 16, 16, 8),
      ),
      child: Text(
        title,
        style: ios26
            ? tokens.textTheme.bodySmall?.copyWith(
                fontSize: 13,
                fontWeight: accessibleFontWeight(context, FontWeight.w400),
                color: tokens.colorScheme.onSurfaceVariant,
              )
            : tokens.textTheme.labelLarge?.copyWith(
                color: tokens.colorScheme.onSurfaceVariant,
              ),
      ),
    );
  }
}

/// 分组卡片：内容不自带内边距，行自带 padding —— 涟漪能铺到卡片边。
class SettingsCard extends StatelessWidget {
  const SettingsCard({
    super.key,
    required this.children,
    this.dividerIndent = 57,
    this.margin = const EdgeInsets.symmetric(horizontal: 16),
  });

  final List<Widget> children;

  /// iOS 26 行间发丝分隔线的左缩进（默认 57 对齐带 27pt 图标砖的设置行；
  /// 纯文字字段行 / 空态提示等无图标行传 16，分隔线才能对齐文字起点）。
  final double dividerIndent;

  /// 卡片外边距（设置页自带 16 水平缩进；放进已有 16pt 页面边距的列表里时传
  /// `EdgeInsets.zero`，否则会叠出 32pt 的双重缩进）。
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    // 单行分组卡在 iOS 26 上不再用 26pt（52pt 行高会被压成胶囊），近似取 16pt；
    // 多行分组卡仍用系统实测 26pt。
    final radius = ios26 && children.length == 1
        ? themedCorner(context, 16)
        : tokens.shapes.medium;
    return Card(
      margin: themedInsets(context, margin),
      elevation: 0,
      color: ios26
          ? tokens.colorScheme.surface
          : tokens.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: radius),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        // 行内容默认拉满卡片宽度：EmptyHintRow 这类自然宽度子项才不会被
        // Column 默认的居中布局挤到中间（HIG Layout：对齐元素）。
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _withDividers(
          context,
          children,
          ios26: ios26,
          dividerIndent: dividerIndent,
        ),
      ),
    );
  }

  /// iOS 26 分组卡自动在行与行之间插入 0.5pt 分隔线，并缩进到文字起点
  /// （左内边距 16 + 图标 29 + 间距 12 = 57），外部传 [extraSections] 时也不必手插分隔线。
  static List<Widget> _withDividers(
    BuildContext context,
    List<Widget> items, {
    required bool ios26,
    required double dividerIndent,
  }) {
    if (!ios26 || items.length < 2) return items;
    final out = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      if (i > 0 && item is! Divider && items[i - 1] is! Divider) {
        out.add(
          Divider(
            height: 0.5,
            thickness: 0.5,
            indent: dividerIndent,
            // 系统设置页实测分隔线右端距卡片右缘 20pt。
            endIndent: 20,
            color: KitTheme.of(context).colorScheme.outlineVariant,
          ),
        );
      }
      out.add(item);
    }
    return out;
  }
}
