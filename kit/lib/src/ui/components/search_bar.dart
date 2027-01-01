import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import 'liquid_glass.dart';

/// 搜索框 —— 非 iOS 主题为 M3 filled search bar；iOS 26 遵循 HIG「Search fields」。
///
/// 非 iOS 26：56 高、`surfaceVariant` 八成底、无边框，右侧可挂清除与筛选按钮。
///
/// 名字带 `Kit` 前缀：Flutter material 自带 `SearchBar`，调用方两个包都要 import，
/// 不隔开必撞名。
///
/// **受控组件**：[query] 是唯一真相。内部自建 controller 并在 [didUpdateWidget] 回灌，
/// 否则「点清除按钮把输入框清空」只会改外部 state、屏幕上的字还在。
///
/// **iOS 26 材质与取消按钮**（WWDC26「设计直观的搜索体验」/ HIG Search fields）：
/// - 材质由位置决定：直接放在滚动内容里（[inToolbar] = false，默认）用标准灰填充
///   圆角矩形，**不套玻璃**（内容层避免玻璃）；放在导航栏/底部工具栏里时传
///   [inToolbar] = true，用悬浮玻璃胶囊（功能层材质）。
/// - 获得焦点时出现「取消」按钮，点按清空查询并收起键盘退出搜索。
class KitSearchBar extends StatefulWidget {
  const KitSearchBar({
    super.key,
    required this.query,
    required this.onQueryChange,
    required this.onSearch,
    this.placeholder,
    this.enabled = true,
    this.onFilterClick,
    this.filterActive = false,
    this.inToolbar = false,
    this.autofocus = false,
  });

  final String query;
  final ValueChanged<String> onQueryChange;

  /// 键盘上按「搜索」时触发，随后会收起焦点。
  final VoidCallback onSearch;

  /// 占位文案；不传用底座的「搜索...」。
  final String? placeholder;

  final bool enabled;

  /// 传了才显示筛选按钮。
  final VoidCallback? onFilterClick;

  /// 筛选生效中 —— 筛选按钮变主色。
  final bool filterActive;

  /// iOS 26 专属：true 表示搜索框位于工具栏（玻璃材质）；false 表示内联在内容区
  /// （标准灰填充内容样式）。其余主题忽略。
  final bool inToolbar;

  /// 出现时是否自动聚焦（模板页点放大镜进入搜索态时用：直接弹键盘可输入，
  /// 聚焦后右侧出现「取消」按钮，符合 HIG Search fields / Searching）。
  final bool autofocus;

  @override
  State<KitSearchBar> createState() => _KitSearchBarState();
}

class _KitSearchBarState extends State<KitSearchBar> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.query,
  );
  final FocusNode _focusNode = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (_focused != _focusNode.hasFocus && mounted) {
      setState(() => _focused = _focusNode.hasFocus);
    }
  }

  @override
  void didUpdateWidget(KitSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 外部改了 query（比如点清除、或搜索后清空）就回灌，
    // 否则 controller 里的旧文本会一直盖住新状态。
    if (widget.query != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.query,
        selection: TextSelection.collapsed(offset: widget.query.length),
      );
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _submit() {
    widget.onSearch();
    _focusNode.unfocus();
  }

  void _cancel() {
    _controller.clear();
    widget.onQueryChange('');
    _focusNode.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);
    final hasFilter = widget.onFilterClick != null;
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final showCancel = ios26 && _focused && widget.enabled;

    final inputRow = Row(
      children: [
        SizedBox(width: themedSpace(context, ios26 ? 12 : 12)),
        Icon(
          themedIcon(context, Icons.search),
          size: ios26 ? 18 : 24,
          color: tokens.colorScheme.onSurfaceVariant,
        ),
        SizedBox(width: themedSpace(context, ios26 ? 7 : 12)),
        Expanded(
          child: TextField(
            controller: _controller,
            focusNode: _focusNode,
            autofocus: widget.autofocus,
            enabled: widget.enabled,
            onChanged: widget.onQueryChange,
            onSubmitted: (_) => _submit(),
            textInputAction: TextInputAction.search,
            textCapitalization: TextCapitalization.none,
            style: tokens.textTheme.bodyLarge?.copyWith(
              fontWeight: accessibleFontWeight(context, FontWeight.w400),
              color: tokens.colorScheme.onSurface,
            ),
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              contentPadding: EdgeInsets.zero,
              hintText: widget.placeholder ?? strings.searchHint,
              hintStyle: tokens.textTheme.bodyLarge?.copyWith(
                fontWeight: accessibleFontWeight(context, FontWeight.w400),
                color: tokens.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
        if (widget.query.isNotEmpty)
          ios26
              ? IconButton(
                  onPressed: widget.enabled
                      ? () {
                          _controller.clear();
                          widget.onQueryChange('');
                        }
                      : null,
                  tooltip: strings.clear,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 44,
                    height: 44,
                  ),
                  icon: Icon(
                    themedIcon(context, Icons.cancel),
                    size: 18,
                    color: tokens.colorScheme.onSurfaceVariant,
                  ),
                )
              : IconButton(
                  onPressed: () => widget.onQueryChange(''),
                  tooltip: strings.clear,
                  icon: Icon(
                    themedIcon(context, Icons.clear),
                    size: 20,
                    color: tokens.colorScheme.onSurfaceVariant,
                  ),
                ),
        if (hasFilter && !ios26)
          IconButton(
            onPressed: widget.enabled ? widget.onFilterClick : null,
            tooltip: strings.filter,
            icon: Icon(
              themedIcon(context, Icons.swap_vert),
              size: 24,
              color: widget.filterActive
                  ? tokens.colorScheme.primary
                  : tokens.colorScheme.onSurfaceVariant,
            ),
          ),
        SizedBox(width: themedSpace(context, 4)),
      ],
    );

    if (ios26) {
      Widget searchField;
      if (widget.inToolbar) {
        searchField = LiquidGlass(
          borderRadius: const BorderRadius.all(Radius.circular(999)),
          tintOpacity: tokens.isDark ? 0.24 : 0.38,
          blurSigma: 30,
          shadow: true,
          // 最小 44pt；Dynamic Type 放大后搜索框随文字长高。
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: inputRow,
          ),
        );
      } else {
        // 内联在内容区的搜索框用标准内容填充样式（rgba(118,118,128,0.12) + 12pt 圆角），
        // 不套玻璃（HIG Materials / WWDC26 Session 292）。
        searchField = Container(
          constraints: const BoxConstraints(minHeight: 44),
          decoration: BoxDecoration(
            color: tokens.extras.surfaceVariant,
            borderRadius: tokens.shapes.small,
          ),
          child: inputRow,
        );
      }

      // 聚焦态：右侧出现「取消」（HIG Search fields：搜索框 + 取消在框外右侧，
      // 不应嵌在灰色填充框内部）；此时筛选钮让位给取消。
      Widget? trailing;
      if (showCancel) {
        trailing = TextButton(
          onPressed: _cancel,
          style: TextButton.styleFrom(
            foregroundColor: themedAccentTextColor(context, smallText: true),
            minimumSize: const Size(44, 44),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            textStyle: TextStyle(
              fontSize: 16,
              fontWeight: accessibleFontWeight(context, FontWeight.w400),
            ),
          ),
          child: Text(strings.cancel),
        );
      } else if (hasFilter) {
        final filterColor = widget.filterActive
            ? themedAccentTextColor(context, smallText: true)
            : tokens.colorScheme.onSurfaceVariant;
        if (widget.inToolbar) {
          trailing = Tooltip(
            message: strings.filter,
            child: LiquidGlass(
              borderRadius: const BorderRadius.all(Radius.circular(999)),
              tint: widget.filterActive ? tokens.colorScheme.primary : null,
              tintOpacity: widget.filterActive
                  ? 0.80
                  : (tokens.isDark ? 0.24 : 0.40),
              blurSigma: 28,
              shadow: true,
              onTap: widget.enabled ? widget.onFilterClick : null,
              semanticLabel: strings.filter,
              enabled: widget.enabled && widget.onFilterClick != null,
              child: SizedBox(
                width: 44,
                height: 44,
                child: Icon(
                  themedIcon(context, Icons.swap_vert),
                  size: 20,
                  color: widget.filterActive
                      ? Colors.white
                      : tokens.colorScheme.onSurface,
                ),
              ),
            ),
          );
        } else {
          trailing = IconButton(
            onPressed: widget.enabled ? widget.onFilterClick : null,
            tooltip: strings.filter,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
            icon: Icon(
              themedIcon(context, Icons.swap_vert),
              size: 22,
              color: filterColor,
            ),
          );
        }
      }
      if (trailing == null) return searchField;
      return Row(
        children: [
          Expanded(child: searchField),
          SizedBox(width: widget.inToolbar && !showCancel ? 8 : 4),
          trailing,
        ],
      );
    }

    return Container(
      height: 56,
      decoration: BoxDecoration(
        color: tokens.extras.surfaceVariant.withValues(alpha: 0.8),
        borderRadius: tokens.shapes.extraLarge,
      ),
      child: inputRow,
    );
  }
}

/// 搜索开关按钮 —— 顶栏 action 用。
///
/// 未展开时是放大镜，展开后变成向上箭头：区别于 X 关闭，
/// 语义是「把搜索框收回去」，同时调用方应清空已输入的搜索词。
class SearchToggleButton extends StatelessWidget {
  const SearchToggleButton({
    super.key,
    required this.isSearchActive,
    required this.onToggle,
  });

  final bool isSearchActive;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final strings = KitStringsScope.of(context);
    final ios26 = KitTheme.of(context).themeStyle == ThemeStyle.ios26;
    return IconButton(
      onPressed: onToggle,
      tooltip: isSearchActive ? strings.collapse : strings.search,
      constraints: ios26
          ? const BoxConstraints.tightFor(width: 44, height: 44)
          : null,
      padding: EdgeInsets.zero,
      icon: Icon(
        themedIcon(
          context,
          isSearchActive ? Icons.keyboard_arrow_up : Icons.search,
        ),
        size: ios26 ? 22 : 24,
      ),
    );
  }
}
