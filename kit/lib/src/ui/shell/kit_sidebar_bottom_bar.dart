import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_sidebar.dart';
import '../../settings/theme_enums.dart' show ThemeStyle;
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import '../components/liquid_glass.dart';
import 'kit_shell_scope.dart';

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
/// 点胶囊 → 全屏搜索页展开（底栏原地，胶囊变输入框，右侧圆钮变 × 关闭）；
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

/// 侧边栏底部栏：设置圆钮 + 搜索胶囊 + 新建圆钮三槽位（Trace iOS 同款）。
///
/// - 三个槽位各自可配置显隐：回调为 null 即隐藏该槽位；
/// - 玻璃功能层：iOS 26 用 `LiquidGlass`（降低透明度 / 增强对比度自动回退实色），
///   其它主题回退 `surfaceContainerHigh` 实色 + 主题胶囊/圆角；
/// - 搜索胶囊点开全屏搜索页（内容由 [KitSidebarSearch.builder] 注入）；
/// - 设置 / 新建动作在执行前会先收起推挤式侧栏（若处于外壳内）。
///
/// 可放进 `KitSidebar` 的底部区（`KitSidebar.bottomBar` / 统一入口 `KitShell`
/// 的 `bottomBar`），也可在搜索页里以展开态复用。
class KitSidebarBottomBar extends StatefulWidget {
  const KitSidebarBottomBar({
    super.key,
    this.onSettings,
    this.onNew,
    this.search,
    this.settingsTooltip,
    this.newTooltip,
    this.newIcon,
  });

  /// 左侧设置圆钮回调；null 隐藏该槽位。
  final VoidCallback? onSettings;

  /// 右侧新建圆钮回调；null 隐藏该槽位。
  final VoidCallback? onNew;

  /// 中间搜索胶囊配置；null 隐藏该槽位。
  final KitSidebarSearch? search;

  /// 设置圆钮的无障碍标签 / 悬停提示；null 用 `KitStrings.settings`。
  final String? settingsTooltip;

  /// 新建圆钮的无障碍标签 / 悬停提示；null 用 `KitStrings.sidebarNew`。
  final String? newTooltip;

  /// 新建圆钮图标；null 用加号。
  final IconData? newIcon;

  @override
  State<KitSidebarBottomBar> createState() => _KitSidebarBottomBarState();
}

class _KitSidebarBottomBarState extends State<KitSidebarBottomBar> {
  KitSidebarSearchController? _internalSearchController;

  KitSidebarSearchController? get _searchController {
    final search = widget.search;
    if (search == null) return null;
    return search.controller ??
        (_internalSearchController ??= KitSidebarSearchController());
  }

  @override
  void dispose() {
    _internalSearchController?.dispose();
    super.dispose();
  }

  void _closeSidebarIfOpen() {
    final scope = KitShellScope.maybeOf(context);
    // 只在窄屏推挤/抽屉态收起；宽屏常驻侧栏点设置不应把侧栏折叠掉。
    if (scope != null && !scope.isWide) scope.closeSidebar();
  }

  void _openSettings() {
    _closeSidebarIfOpen();
    widget.onSettings?.call();
  }

  void _openNew() {
    _closeSidebarIfOpen();
    widget.onNew?.call();
  }

  void _openSearch() {
    final search = widget.search;
    final controller = _searchController;
    if (search == null || controller == null) return;
    final shellScope = KitShellScope.maybeOf(context);
    controller.present();
    Navigator.of(context, rootNavigator: true)
        .push<void>(
          MaterialPageRoute<void>(
            fullscreenDialog: true,
            builder: (_) => KitSidebarSearchPage(
              search: search,
              controller: controller,
              onSettings: shellScope == null
                  ? widget.onSettings
                  : () {
                      if (!shellScope.isWide) shellScope.closeSidebar();
                      widget.onSettings?.call();
                    },
              settingsTooltip: widget.settingsTooltip,
            ),
          ),
        )
        .whenComplete(() {
          controller.dismiss();
        });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);
    final search = widget.search;
    final settingsTooltip = widget.settingsTooltip ?? strings.settings;
    final newTooltip = widget.newTooltip ?? strings.sidebarNew;
    final title = search?.title ?? strings.search;

    return Padding(
      padding: themedInsets(
        context,
        const EdgeInsets.fromLTRB(16, 10, 16, 8),
      ),
      child: Row(
        children: [
          if (widget.onSettings != null)
            _GlassCircleButton(
              key: const ValueKey('kit_sidebar_bottom_settings'),
              icon: Icons.settings_outlined,
              tooltip: settingsTooltip,
              onTap: _openSettings,
            ),
          if (widget.onSettings != null && search != null)
            const SizedBox(width: 10),
          if (search != null)
            Expanded(
              child: _GlassCapsuleButton(
                key: const ValueKey('kit_sidebar_bottom_search'),
                tooltip: title,
                onTap: _openSearch,
                child: Row(
                  children: [
                    Icon(
                      themedIcon(context, Icons.search),
                      size: 20,
                      color: tokens.colorScheme.onSurfaceVariant,
                    ),
                    SizedBox(width: themedSpace(context, 8)),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.textTheme.bodyLarge?.copyWith(
                          color: tokens.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            const Spacer(),
          if (search != null && widget.onNew != null)
            const SizedBox(width: 10)
          else if (search == null &&
              widget.onSettings != null &&
              widget.onNew != null)
            const SizedBox(width: 10),
          if (widget.onNew != null)
            _GlassCircleButton(
              key: const ValueKey('kit_sidebar_bottom_new'),
              icon: widget.newIcon ?? Icons.add,
              tooltip: newTooltip,
              onTap: _openNew,
            ),
        ],
      ),
    );
  }
}

/// 全屏搜索页（Trace 形态）：顶部大标题 + 下游注入的内容区 + 底栏原地。
///
/// 底栏布局与侧边栏底部栏一致：设置圆钮（若有）+ 搜索胶囊变输入框（自动聚焦、
/// 输入非空时出现清除 ×）+ 右侧圆钮变 × 关闭。由 [KitSidebarBottomBar] 点搜索
/// 胶囊自动推出；也可以由下游（如 Cmd+K）直接 `Navigator.push` 使用。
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
  final VoidCallback? onSettings;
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
                  if (widget.onSettings != null) ...[
                    _GlassCircleButton(
                      icon: Icons.settings_outlined,
                      tooltip: widget.settingsTooltip ?? strings.settings,
                      onTap: () {
                        _close();
                        widget.onSettings?.call();
                      },
                    ),
                    const SizedBox(width: 10),
                  ],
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
                  _GlassCircleButton(
                    key: const ValueKey('kit_sidebar_search_close'),
                    icon: Icons.close,
                    tooltip: strings.close,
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

/// 玻璃圆钮（48pt ≥ HIG 44pt 最小触控尺寸；Trace 底部栏同款）。
class _GlassCircleButton extends StatelessWidget {
  const _GlassCircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final child = SizedBox(
      width: 48,
      height: 48,
      child: Center(
        child: Icon(
          themedIcon(context, icon),
          size: 20,
          color: tokens.colorScheme.onSurface,
        ),
      ),
    );
    final Widget surface;
    if (ios26) {
      surface = LiquidGlass(
        borderRadius: BorderRadius.circular(999),
        variant: LiquidGlassVariant.regular,
        tint: tokens.ios26Surfaces.glassBarTint,
        tintOpacity: tokens.isDark ? 0.24 : 0.42,
        onTap: onTap,
        semanticLabel: tooltip,
        child: child,
      );
    } else {
      surface = Material(
        color: tokens.colorScheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: themedPill(context)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Semantics(button: true, label: tooltip, child: child),
        ),
      );
    }
    return Tooltip(message: tooltip, child: surface);
  }
}

/// 玻璃搜索胶囊（可点击态：放大镜 + 占位字）。
class _GlassCapsuleButton extends StatelessWidget {
  const _GlassCapsuleButton({
    super.key,
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final padded = Padding(
      padding: themedInsets(
        context,
        const EdgeInsets.symmetric(horizontal: 16),
      ),
      child: SizedBox(height: 48, child: Center(child: child)),
    );
    final Widget surface;
    if (ios26) {
      surface = LiquidGlass(
        borderRadius: themedPill(context),
        variant: LiquidGlassVariant.regular,
        tint: tokens.ios26Surfaces.glassBarTint,
        tintOpacity: tokens.isDark ? 0.24 : 0.42,
        onTap: onTap,
        semanticLabel: tooltip,
        child: padded,
      );
    } else {
      surface = Material(
        color: tokens.colorScheme.surfaceContainerHigh,
        borderRadius: themedPill(context),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Semantics(button: true, label: tooltip, child: padded),
        ),
      );
    }
    return Tooltip(message: tooltip, child: surface);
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
