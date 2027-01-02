import 'package:material_ui/material_ui.dart';

import '../../i18n/app_strings.dart';
import '../../settings/app_language.dart';
import '../../settings/app_settings.dart';
import '../../theme/kit_theme.dart';
import '../../theme/theme_options.dart';
import '../../theme/theme_tokens.dart';
import 'kit_adaptive_shell.dart';
import 'kit_app_shell.dart';
import 'kit_push_sidebar.dart';
import 'kit_sidebar.dart';

/// 统一外壳入口的导航声明：主题套系之外的「导航层」全部在这里声明一次。
///
/// 下游只写一次 [KitShell] 配置，底座内部把主题层（`KitAppShell`）与导航层
/// （`KitAdaptiveShell` + `KitSidebar`）组装在一起 —— 不再需要下游自己记得
/// 「还有第二层导航外壳」，也就不会再出现只接主题层、漏接侧边栏的情况
/// （旧两层接线由门禁 R11 `shell-missing-navigation` 提示）。
///
/// 默认能力可见：窄屏 [narrowSidebarMode] 默认 [KitNarrowSidebarMode.push]
/// （手机宽度也能推开侧边栏），要关闭必须显式声明 [KitNarrowSidebarMode.none]。
class KitShellNavigation {
  const KitShellNavigation({
    required this.destinations,
    this.selectedIndex = 0,
    this.onDestinationSelected,
    this.body,
    this.breakpoint = KitAdaptiveShell.defaultBreakpoint,
    this.collapsible = true,
    this.collapsed,
    this.initialCollapsed = false,
    this.onCollapsedChanged,
    this.sidebarHeader,
    this.sidebarCollapsedHeader,
    this.sidebarFooter,
    this.sidebarFooterActions = const [],
    this.bottomBar,
    this.sidebarContentBuilder,
    this.sidebarContentScrimOpacity,
    this.narrowSidebarMode = KitNarrowSidebarMode.push,
    this.showBottomNavigation = true,
    this.sidebarExpandedWidth,
    this.sidebarNarrowWidthFraction = KitSidebar.defaultNarrowWidthFraction,
    this.sidebarCollapsedWidth = KitSidebar.defaultCollapsedWidth,
    this.sidebarController,
    this.extendBody,
    this.backgroundColor,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.enableNumberShortcuts = true,
  });

  /// 侧栏 / 窄屏底栏共用的目的地列表（带分组）。
  final List<KitNavDestination> destinations;

  final int selectedIndex;
  final ValueChanged<int>? onDestinationSelected;

  /// 页面内容。非路由 app 直接给；路由 app（`KitShell.routerConfig`）由
  /// `KitShellRoute.child` 提供，这里留空。
  final Widget? body;

  final double breakpoint;
  final bool collapsible;
  final bool? collapsed;
  final bool initialCollapsed;
  final ValueChanged<bool>? onCollapsedChanged;
  final Widget? sidebarHeader;
  final Widget? sidebarCollapsedHeader;
  final Widget? sidebarFooter;
  final List<KitSidebarAction> sidebarFooterActions;

  /// 侧边栏底部栏（`KitSidebarBottomBar`：设置圆钮 + 搜索胶囊 + 新建圆钮）。
  final Widget? bottomBar;

  /// 自定义侧边栏主体构建器（参数 `collapsed` 表示宽屏折叠成窄 Rail）：
  /// 提供时**替代**侧栏里的 destinations 列表（窄屏底部标签栏仍按
  /// [destinations] 渲染）；默认 null 保持既有 destinations 列表，下游零改动。
  final Widget Function(BuildContext context, bool collapsed)?
  sidebarContentBuilder;

  /// 窄屏推挤式侧栏打开时右侧露出内容的压暗遮罩不透明度；`null`（默认）走
  /// 底座口径 [KitPushSidebar.defaultContentScrimOpacity]（0.20），显式传 0 关闭。
  final double? sidebarContentScrimOpacity;

  /// 窄屏侧栏形态。**默认 [KitNarrowSidebarMode.push] —— 侧边栏默认可见可开**；
  /// 不要侧边栏必须显式写 [KitNarrowSidebarMode.none]。
  final KitNarrowSidebarMode narrowSidebarMode;

  /// 窄屏是否显示底部标签栏（默认 true）。
  final bool showBottomNavigation;

  /// 侧栏展开态宽度；`null`（默认）走底座统一口径：宽屏常驻
  /// [KitSidebar.defaultExpandedWidth] = 288，窄屏推挤 / 抽屉按
  /// [sidebarNarrowWidthFraction] 比例口径 [KitSidebar.resolveNarrowWidth]
  /// （0.82 屏宽，夹 288–360，右侧至少露出 64pt）。显式传值 = 旧语义精确宽度
  /// （三形态共用）。
  final double? sidebarExpandedWidth;

  /// 窄屏临时侧栏占可用宽度的比例（默认 0.82）；仅在 [sidebarExpandedWidth]
  /// 为 null 时生效，显式宽度优先。
  final double sidebarNarrowWidthFraction;

  final double sidebarCollapsedWidth;
  final KitSidebarController? sidebarController;
  final bool? extendBody;
  final Color? backgroundColor;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final bool enableNumberShortcuts;
}

/// 统一应用外壳入口：一行声明主题套系 + 导航层（侧边栏 / 底栏 / 分组），
/// 底座内部组装 `KitAppShell`（主题/文案/语言/无障碍）与 `KitAdaptiveShell`
/// （宽屏常驻侧栏 / 窄屏推挤式侧栏 + 可选底栏）。
///
/// 推荐用法（无路由 app，例如以一个分区索引切换页面）：
/// ```dart
/// KitShell(
///   settings: current,
///   themeOptions: myThemeOptions,
///   appStrings: MyStrings.forLanguage,
///   navigation: KitShellNavigation(
///     destinations: [
///       KitNavDestination(label: '首页', icon: Icons.home_outlined, group: '应用'),
///     ],
///     selectedIndex: index,
///     onDestinationSelected: (i) => setState(() => index = i),
///     sidebarHeader: KitSidebarProfile(title: 'My App'),
///     bottomBar: KitSidebarBottomBar(
///       onSettings: _openSettings,
///       onNew: _createItem,
///       search: KitSidebarSearch(builder: _searchContent),
///     ),
///     body: IndexedStack(index: index, children: pages),
///   ),
/// );
/// ```
///
/// 使用 go_router 等路由库时传 [routerConfig]，在路由分支外壳里挂一个
/// [KitShellRoute]（只负责把路由分支索引绑给底座组装好的导航层）：
/// ```dart
/// StatefulShellRoute.indexedStack(
///   builder: (context, state, shell) => KitShellRoute(
///     selectedIndex: _visible.indexOf(shell.currentIndex),
///     onDestinationSelected: (i) => shell.goBranch(_visible[i]),
///     child: shell,
///   ),
///   ...
/// )
/// ```
///
/// 侧边栏视觉直接消费 `KitTheme` token（system / mono 双配色、玻璃、圆角、
/// 间距），统一入口保证导航层永远在主题作用域内渲染。
class KitShell extends StatelessWidget {
  const KitShell({
    super.key,
    required this.settings,
    required this.navigation,
    this.title = '',
    this.tokens,
    this.locale,
    this.debugShowCheckedModeBanner = false,
    this.reduceTransparency = false,
    this.reduceBrightness = false,
    this.glassTintLevel = LiquidGlassTintLevel.regular,
    this.themeOptions = const ThemeOptions(),
    this.appStrings,
    this.routerConfig,
    this.contentWrapper,
  });

  /// 当前设置（深浅 / 语言 / 主题风格）。
  final AppSettings settings;

  /// 导航层声明（目的地、分组、侧栏底部栏、窄屏推挤默认开启等）。
  final KitShellNavigation navigation;

  final String title;
  final ThemeTokens? tokens;
  final Locale? locale;
  final bool debugShowCheckedModeBanner;
  final bool reduceTransparency;
  final bool reduceBrightness;
  final LiquidGlassTintLevel glassTintLevel;
  final ThemeOptions themeOptions;
  final AppStrings Function(AppLanguage language)? appStrings;

  /// go_router 等路由配置。给了以后导航配置经 [KitShellNavigationScope]
  /// 下发，路由分支里用 [KitShellRoute] 挂载导航层。
  final RouterConfig<Object>? routerConfig;

  /// 主题/文案作用域内、Navigator 之上再包一层（如断网提示条）。
  final Widget Function(BuildContext context, Widget child)? contentWrapper;

  @override
  Widget build(BuildContext context) {
    final routed = routerConfig != null;
    if (!routed && navigation.body == null) {
      throw FlutterError.fromParts(<DiagnosticsNode>[
        ErrorSummary('KitShell 缺少页面内容'),
        ErrorDescription(
          '没有 routerConfig 时必须在 navigation.body 提供页面内容；'
          '使用路由库时改为传 routerConfig，并在路由分支里挂 KitShellRoute。',
        ),
      ]);
    }
    return KitAppShell(
      title: title,
      settings: settings,
      tokens: tokens,
      locale: locale,
      debugShowCheckedModeBanner: debugShowCheckedModeBanner,
      reduceTransparency: reduceTransparency,
      reduceBrightness: reduceBrightness,
      glassTintLevel: glassTintLevel,
      themeOptions: themeOptions,
      appStrings: appStrings,
      routerConfig: routerConfig,
      contentWrapper: !routed
          ? contentWrapper
          : (context, child) {
              final wrapped = contentWrapper?.call(context, child) ?? child;
              return KitShellNavigationScope(
                navigation: navigation,
                child: wrapped,
              );
            },
      home: routed ? null : KitShellNavigationView(navigation: navigation),
    );
  }
}

/// 统一入口的导航声明作用域（路由模式下由 [KitShell] 注入，供 [KitShellRoute] 读取）。
class KitShellNavigationScope extends InheritedWidget {
  const KitShellNavigationScope({
    super.key,
    required this.navigation,
    required super.child,
  });

  final KitShellNavigation navigation;

  static KitShellNavigationScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<KitShellNavigationScope>();

  @override
  bool updateShouldNotify(KitShellNavigationScope oldWidget) =>
      navigation != oldWidget.navigation;
}

/// 路由模式下的导航层挂载点：放在 go_router `StatefulShellRoute.builder` 等
/// 分支外壳里，把分支当前索引 / 切分支回调绑给 [KitShell] 声明的导航配置。
///
/// 必须位于 [KitShell]（带 `routerConfig`）之下；脱离时退化为直接返回 [child]。
class KitShellRoute extends StatelessWidget {
  const KitShellRoute({
    super.key,
    required this.child,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final Widget child;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final navigation = KitShellNavigationScope.maybeOf(context)?.navigation;
    if (navigation == null) {
      // 旧两层入口（只套了 KitAppShell 主题层）没有声明导航：退化为直接显示
      // 路由内容，保持向后兼容；新代码请用 KitShell 统一入口（门禁 R11 会提示）。
      assert(() {
        debugPrint(
          'KitShellRoute 未找到导航声明：请改用 KitShell(routerConfig: ...) 统一入口，'
          '否则侧边栏不会出现（旧两层入口兼容降级）。',
        );
        return true;
      }());
      return child;
    }
    return KitShellNavigationView(
      navigation: navigation,
      selectedIndex: selectedIndex,
      onDestinationSelected: onDestinationSelected,
      child: child,
    );
  }
}

/// 统一入口组装出来的导航视图（底座内部使用；也可单独用于预览 / 测试）。
class KitShellNavigationView extends StatelessWidget {
  const KitShellNavigationView({
    super.key,
    required this.navigation,
    this.selectedIndex,
    this.onDestinationSelected,
    this.child,
  });

  final KitShellNavigation navigation;
  final int? selectedIndex;
  final ValueChanged<int>? onDestinationSelected;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    // 原样透传导航声明里给的整页底色（null = 走主题默认 / 透出外壳壁纸）。
    final backgroundColor = navigation.backgroundColor;
    return KitAdaptiveShell(
      destinations: navigation.destinations,
      selectedIndex: selectedIndex ?? navigation.selectedIndex,
      onDestinationSelected:
          onDestinationSelected ?? navigation.onDestinationSelected ?? (_) {},
      body: child ?? navigation.body ?? const SizedBox.shrink(),
      breakpoint: navigation.breakpoint,
      collapsible: navigation.collapsible,
      collapsed: navigation.collapsed,
      initialCollapsed: navigation.initialCollapsed,
      onCollapsedChanged: navigation.onCollapsedChanged,
      sidebarHeader: navigation.sidebarHeader,
      sidebarCollapsedHeader: navigation.sidebarCollapsedHeader,
      sidebarFooter: navigation.sidebarFooter,
      sidebarFooterActions: navigation.sidebarFooterActions,
      sidebarExpandedWidth: navigation.sidebarExpandedWidth,
      sidebarNarrowWidthFraction: navigation.sidebarNarrowWidthFraction,
      sidebarCollapsedWidth: navigation.sidebarCollapsedWidth,
      sidebarBottomBar: navigation.bottomBar,
      sidebarContentBuilder: navigation.sidebarContentBuilder,
      sidebarContentScrimOpacity: navigation.sidebarContentScrimOpacity,
      showBottomNavigation: navigation.showBottomNavigation,
      extendBody: navigation.extendBody,
      floatingActionButton: navigation.floatingActionButton,
      floatingActionButtonLocation: navigation.floatingActionButtonLocation,
      backgroundColor: backgroundColor,
      enableNumberShortcuts: navigation.enableNumberShortcuts,
      narrowSidebarMode: navigation.narrowSidebarMode,
      sidebarController: navigation.sidebarController,
    );
  }
}
