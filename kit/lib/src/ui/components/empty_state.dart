import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_extra.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import 'buttons.dart';

/// 整页空状态 —— 原生控件式（两级空状态的第一级）。
///
/// 大图标插图空态已移除：不再画 100 的 tint 圆底大图标，只保留一枚低饱和小图标
/// （可选）+ 紧凑标题 + 说明 + 可选主操作，整块纵向居中。
/// 分组内的空态用 [EmptyHintRow]（一行次级提示），不要用整页空态。
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    this.icon,
    required this.title,
    this.subtitle,
    this.actionTitle,
    this.onAction,
  });

  /// 可选的小图标（24，次级色，装饰性、排除读屏语义）。
  final IconData? icon;

  final String title;
  final String? subtitle;

  /// 可选主操作。
  final String? actionTitle;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    return Padding(
      padding: themedInsets(
        context,
        const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            ExcludeSemantics(
              child: Icon(
                themedIcon(context, icon!),
                size: 24,
                color: tokens.colorScheme.onSurfaceVariant.withValues(
                  alpha: 0.7,
                ),
              ),
            ),
            SizedBox(height: themedSpace(context, 8)),
          ],
          Text(
            title,
            style: tokens.textTheme.titleMedium?.copyWith(
              fontWeight: accessibleFontWeight(context, FontWeight.w600),
              color: tokens.colorScheme.onSurface,
            ),
            textAlign: TextAlign.center,
          ),
          if (subtitle != null) ...[
            SizedBox(height: themedSpace(context, 6)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                subtitle!,
                style: tokens.textTheme.bodyMedium?.copyWith(
                  color: tokens.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
          if (actionTitle != null && onAction != null) ...[
            SizedBox(height: themedSpace(context, 20)),
            PrimaryButton(text: actionTitle!, onPressed: onAction),
          ],
        ],
      ),
    );
  }
}

/// 兼容入口：大图标空态已移除，参数与 [EmptyState] 对齐（`tintColor` 不再使用）。
///
/// 新代码请直接用 [EmptyState]。
class IllustratedEmptyState extends StatelessWidget {
  const IllustratedEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionTitle,
    this.onAction,
    this.tintColor,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionTitle;
  final VoidCallback? onAction;

  /// 兼容保留：大图标已移除，着色不再生效。
  final Color? tintColor;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: icon,
    title: title,
    subtitle: subtitle,
    actionTitle: actionTitle,
    onAction: onAction,
  );
}

/// 分组内空态（两级空态的第二级）：分组卡里的一行次级提示。
///
/// 放在 `SettingsCard` / 分组卡里，不要画大图标、不要给主操作。
class EmptyHintRow extends StatelessWidget {
  const EmptyHintRow({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    return Padding(
      padding: themedInsets(
        context,
        const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      child: Text(
        text,
        style: tokens.textTheme.bodyMedium?.copyWith(
          color: tokens.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// 预置空状态集合。
///
/// 都是静态工厂：业务页写 `EmptyStates.contacts()` 就够，不用每次凑图标和文案。
/// 返回 widget 而不是直接画，是为了能塞进 `CustomScrollView` 的 sliver 里
/// （`SliverFillRemaining(child: EmptyStates.contacts())`）。
abstract final class EmptyStates {
  /// 列表页空态。页面自带悬浮添加按钮，这里不再重复给「添加」操作。
  static Widget contacts() => const _Preset(
    icon: Icons.person_add_alt_1_outlined,
    titleKey: _EmptyText.noContacts,
  );

  static Widget goals() =>
      const _Preset(icon: Icons.flag_outlined, titleKey: _EmptyText.noGoals);

  static Widget records() =>
      const _Preset(icon: Icons.edit_outlined, titleKey: _EmptyText.noRecords);

  /// 搜索无结果 —— 与筛选无结果分开，建议用户换关键词。
  static Widget noSearchResults(String query) =>
      const _Preset(icon: Icons.search_off, titleKey: _EmptyText.noResults);

  /// 筛选无结果 —— 与搜索无结果分开，建议用户换筛选条件。
  static Widget noFilterResults() => const _Preset(
    icon: Icons.filter_alt_outlined,
    titleKey: _EmptyText.noFilter,
  );
}

enum _EmptyText { noContacts, noGoals, noRecords, noResults, noFilter }

/// 预置空状态的共同实现。
///
/// 文案在 build 时从 [KitStringsScope] 取 —— 不能是 `static final`，
/// 那样会在第一次访问时把当时的语言固化下来，切语言不跟着变。
class _Preset extends StatelessWidget {
  const _Preset({required this.icon, required this.titleKey});

  final IconData icon;
  final _EmptyText titleKey;

  @override
  Widget build(BuildContext context) {
    final s = KitStringsScope.of(context);
    final (title, subtitle) = switch (titleKey) {
      _EmptyText.noContacts => (s.emptyNoContacts, s.addFirstContactSubtitle),
      _EmptyText.noGoals => (s.emptyNoGoals, s.addFirstGoalSubtitle),
      _EmptyText.noRecords => (s.noRecordsRecent, s.startFirstRecord),
      _EmptyText.noResults => (s.noResultsFound, s.tryDifferentSearch),
      _EmptyText.noFilter => (s.noFilterResults, s.tryDifferentFilter),
    };
    return EmptyState(icon: icon, title: title, subtitle: subtitle);
  }
}
