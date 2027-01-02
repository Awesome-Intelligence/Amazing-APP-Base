import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../settings/theme_enums.dart' show ThemeStyle;
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import '../components/liquid_glass.dart';

/// 侧边栏搜索展开态的共享状态（可观察：是否展开、当前查询词）。
///
/// 下游可传一个实例观察/驱动搜索；不传时底部栏内部自建。
class KitSidebarSearchController extends ChangeNotifier {
  bool _isPresented = false;
  String _query = '';

  bool get isPresented => _isPresented;
  String get query => _query;

  void present() {
    if (_isPresented) return;
    _isPresented = true;
    notifyListeners();
  }

  void dismiss() {
    if (!_isPresented) return;
    _isPresented = false;
    notifyListeners();
  }

  void setQuery(String value) {
    if (_query == value) return;
    _query = value;
    notifyListeners();
  }

  void clear() => setQuery('');
}

/// 侧边栏底部栏的搜索槽位配置（Trace 形态）：
/// 点胶囊 → 全屏搜索页展开（底栏原地，胶囊变输入框，右侧变文字「取消」）；
/// **底座只提供壳与回调，搜索内容由下游 [builder] 注入**。
class KitSidebarSearch {
  const KitSidebarSearch({
    this.controller,
    this.title,
    this.hintText,
    this.builder,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = true,
  });

  /// 外部状态；null 时底部栏内部自建并在销毁时释放。
  final KitSidebarSearchController? controller;

  /// 搜索页大标题 / 胶囊占位字；null 用 `KitStrings.search`。
  final String? title;

  /// 输入框占位提示；null 用 `KitStrings.searchHint`。
  final String? hintText;

  /// 搜索内容构建器：接收当前查询词，渲染结果/最近记录/空态。
  /// 不传时显示居中提示（空查询用 [hintText]，有查询用「无结果」）。
  final Widget Function(BuildContext context, String query)? builder;

  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// 进入搜索页是否自动聚焦输入框（Trace 默认聚焦）。
  final bool autofocus;
}

/// 全屏搜索页（Trace 形态）：顶部大标题 + 下游注入的内容区 + 底栏原地。
///
/// 底栏只有搜索输入胶囊（自动聚焦；输入非空时胶囊内出现清除 ×，只清字不退出）
/// 与右侧文字「取消」按钮（`KitStrings.cancel`，热区 ≥44、与胶囊等高 48、
/// iOS 26 同款玻璃胶囊；点取消退出搜索回侧栏）。搜索页不渲染设置齿轮——
/// 设置入口由侧栏底部栏齿轮与首页齿轮双保险承担，搜索态里不抢注意力。
/// 由 [KitSidebarBottomBar] 点搜索胶囊自动推出；也可以由下游（如 Cmd+K）
/// 直接 `Navigator.push` 使用。
class KitSidebarSearchPage extends StatefulWidget {
  const KitSidebarSearchPage({
    super.key,
    required this.search,
    required this.controller,
    this.onSettings,
    this.settingsTooltip,
  });

  final KitSidebarSearch search;
  final KitSidebarSearchController controller;

  /// 已弃用：搜索页不再渲染设置入口；参数仅为兼容旧调用保留，传了也不生效。
  @Deprecated('搜索页不再显示设置入口；保留参数仅为兼容，不生效。')
  final VoidCallback? onSettings;

  /// 已弃用：设置齿轮已从搜索页移除，此提示不再使用。
  @Deprecated('搜索页不再显示设置入口；保留参数仅为兼容，不生效。')
  final String? settingsTooltip;

  @override
  State<KitSidebarSearchPage> createState() => _KitSidebarSearchPageState();
}

class _KitSidebarSearchPageState extends State<KitSidebarSearchPage> {
  late final TextEditingController _text = TextEditingController(
    text: widget.controller.query,
  );
  late final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    if (widget.search.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  void _onControllerChanged() {
    if (!mounted) return;
    if (_text.text != widget.controller.query) {
      _text.value = TextEditingValue(
        text: widget.controller.query,
        selection: TextSelection.collapsed(
          offset: widget.controller.query.length,
        ),
      );
    }
    setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    widget.controller.setQuery(value);
    widget.search.onChanged?.call(value);
  }

  void _close() {
    widget.controller.dismiss();
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final title = widget.search.title ?? strings.search;
    final query = widget.controller.query;
    final injected = widget.search.builder?.call(context, query);
    final content =
        injected ??
        Center(
          child: Padding(
            padding: themedInsets(context, const EdgeInsets.all(24)),
            child: Text(
              query.trim().isEmpty
                  ? (widget.search.hintText ?? strings.searchHint)
                  : strings.noResultsFound,
              textAlign: TextAlign.center,
              style: tokens.textTheme.bodyMedium?.copyWith(
                color: tokens.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        );

    return Scaffold(
      key: const ValueKey('kit_sidebar_search_page'),
      backgroundColor: ios26 ? Colors.transparent : tokens.extras.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: themedInsets(
                context,
                const EdgeInsets.fromLTRB(16, 8, 16, 8),
              ),
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ios26
                    ? tokens.textTheme.displayLarge
                    : tokens.textTheme.headlineMedium,
              ),
            ),
            Expanded(child: content),
            Padding(
              padding: themedInsets(
                context,
                const EdgeInsets.fromLTRB(16, 10, 16, 8),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _SearchInputCapsule(
                      key: const ValueKey('kit_sidebar_search_field'),
                      controller: _text,
                      focusNode: _focus,
                      hintText: widget.search.hintText ?? strings.searchHint,
                      clearTooltip: strings.clear,
                      onChanged: _onChanged,
                      onSubmitted: (value) {
                        widget.search.onSubmitted?.call(value);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  _GlassTextActionButton(
                    key: const ValueKey('kit_sidebar_search_cancel'),
                    label: strings.cancel,
                    onTap: _close,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 玻璃文字动作按钮（搜索页「取消」）：可见文字 + 与输入胶囊等高 48、
/// 最小宽 48（≥ HIG 44pt 热区），iOS 26 走同款 `LiquidGlass` 胶囊。
/// 无障碍标签来自可见文字本身（不重复设置 label）。
class _GlassTextActionButton extends StatelessWidget {
  const _GlassTextActionButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final content = Container(
      height: 48,
      constraints: const BoxConstraints(minWidth: 48),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      alignment: Alignment.center,
      child: ExcludeSemantics(
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          style: tokens.textTheme.bodyLarge?.copyWith(
            color: tokens.colorScheme.primary,
          ),
        ),
      ),
    );
    final Widget surface;
    if (ios26) {
      surface = LiquidGlass(
        borderRadius: themedPill(context),
        variant: LiquidGlassVariant.regular,
        tint: tokens.ios26Surfaces.glassBarTint,
        tintOpacity: tokens.isDark ? 0.24 : 0.42,
        onTap: onTap,
        semanticLabel: label,
        child: content,
      );
    } else {
      surface = Material(
        color: tokens.colorScheme.surfaceContainerHigh,
        borderRadius: themedPill(context),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Semantics(button: true, label: label, child: content),
        ),
      );
    }
    return surface;
  }
}

/// 展开态搜索输入胶囊：放大镜 + 输入框 + 非空时的清除 ×。
class _SearchInputCapsule extends StatelessWidget {
  const _SearchInputCapsule({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hintText,
    required this.clearTooltip,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;
  final String clearTooltip;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final hasQuery = controller.text.isNotEmpty;
    final row = Row(
      children: [
        Icon(
          themedIcon(context, Icons.search),
          size: 20,
          color: tokens.colorScheme.onSurfaceVariant,
        ),
        SizedBox(width: themedSpace(context, 8)),
        Expanded(
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            textInputAction: TextInputAction.search,
            style: tokens.textTheme.bodyLarge?.copyWith(
              color: tokens.colorScheme.onSurface,
            ),
            cursorColor: tokens.colorScheme.primary,
            decoration: InputDecoration(
              isCollapsed: true,
              border: InputBorder.none,
              hintText: hintText,
              hintStyle: tokens.textTheme.bodyLarge?.copyWith(
                color: tokens.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
        if (hasQuery)
          GestureDetector(
            key: const ValueKey('kit_sidebar_search_clear'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              controller.clear();
              onChanged('');
              focusNode.requestFocus();
            },
            child: Tooltip(
              message: clearTooltip,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Icon(
                  themedIcon(context, Icons.close),
                  size: 16,
                  color: tokens.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
      ],
    );
    final padded = Padding(
      padding: themedInsets(
        context,
        const EdgeInsets.symmetric(horizontal: 16),
      ),
      child: SizedBox(height: 48, child: Center(child: row)),
    );
    if (ios26) {
      return LiquidGlass(
        borderRadius: themedPill(context),
        variant: LiquidGlassVariant.regular,
        tint: tokens.ios26Surfaces.glassBarTint,
        tintOpacity: tokens.isDark ? 0.24 : 0.42,
        child: padded,
      );
    }
    return Material(
      color: tokens.colorScheme.surfaceContainerHigh,
      borderRadius: themedPill(context),
      clipBehavior: Clip.antiAlias,
      child: padded,
    );
  }
}
