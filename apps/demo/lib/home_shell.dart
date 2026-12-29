import 'package:go_router/go_router.dart';
import 'package:kit/kit.dart' show ThemeStyle;
import 'package:kit/kit_ui.dart' as ui;
import 'package:material_ui/material_ui.dart';

import 'demo_store.dart';

/// 向页签内部页面下发「侧边栏按钮」动作的轻量作用域。
///
/// 单独渲染 [body]（例如 widget 测试不套 [HomeShell]）时拿不到它，页面应隐藏入口。
class DemoShellScope extends InheritedWidget {
  const DemoShellScope({
    super.key,
    required this.onOpenSidebar,
    required super.child,
  });

  /// 窄屏打开侧边栏抽屉；宽屏切换常驻侧栏折叠/展开。
  final VoidCallback onOpenSidebar;

  static DemoShellScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DemoShellScope>();

  @override
  bool updateShouldNotify(DemoShellScope oldWidget) =>
      onOpenSidebar != oldWidget.onOpenSidebar;
}

/// demo 的页面外壳：宽屏显示可折叠侧边栏，窄屏显示底栏（示例 / 对话 / 目录）。
///
/// 页签由 `StatefulShellRoute.indexedStack` 驱动 —— 每个页签有自己的
/// Navigator，切页签不重建页面，栈和滚动位置都留着。
/// `KitAdaptiveShell` 不绑路由，这里只负责把它的索引映射回 go_router 分支；
/// 返回键的语义在 [PopScope] 里定。
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.navigationShell,
    required this.store,
  });

  /// 导航可见的分支（顺序即侧栏 / 底栏顺序）。
  ///
  /// 分支 2 是预留的空位（`/blank`），导航里不显示它 —— 加新模块时，
  /// 在这里插一个索引、导航就多一项，路由不用动。
  static const _visibleBranches = [0, 1, 3];

  /// go_router 的分支外壳：当前是第几个页签 + 怎么切。
  final StatefulNavigationShell navigationShell;

  /// 全局状态（消息、未读数）。
  final DemoStore store;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final ui.KitSidebarController _sidebarController = ui.KitSidebarController();
  bool _collapsed = false;

  @override
  void dispose() {
    _sidebarController.dispose();
    super.dispose();
  }

  /// 当前分支在可见导航项里的位置 —— 分支和导航项不是一一对应（分支 2 是空位）。
  int get _selectedIndex {
    final i = HomeShell._visibleBranches.indexOf(
      widget.navigationShell.currentIndex,
    );
    return i < 0 ? 0 : i;
  }

  /// 页面上的「侧边栏」按钮：窄屏把当前页往右顶开；宽屏切换常驻侧栏折叠。
  void _onSidebarButton() {
    final isWide =
        MediaQuery.sizeOf(context).width >=
        ui.KitAdaptiveShell.defaultBreakpoint;
    if (isWide) {
      setState(() => _collapsed = !_collapsed);
    } else {
      _sidebarController.toggle();
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = GoRouter.of(context);
    final navigationShell = widget.navigationShell;
    final store = widget.store;

    // 返回键的三段语义（业界惯例）：
    // 1. 分支里还有页面 → 退那一层；
    // 2. 在别的页签 → 回第一个页签（不是直接退出 app）；
    // 3. 已经在第一个页签且没东西可退 → 交回系统（退出 app）。
    final canExit =
        navigationShell.currentIndex == 0 &&
        !router.canPop() &&
        !_sidebarController.isOpen;

    return PopScope(
      canPop: canExit,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_sidebarController.isOpen) {
          _sidebarController.close();
          return;
        }
        if (router.canPop()) {
          router.pop();
          return;
        }
        if (navigationShell.currentIndex != 0) {
          navigationShell.goBranch(0);
        }
      },
      child: ListenableBuilder(
        listenable: Listenable.merge([store, _sidebarController]),
        builder: (context, _) => ui.KitAdaptiveShell(
          narrowSidebarMode: ui.KitNarrowSidebarMode.push,
          sidebarController: _sidebarController,
          collapsed: _collapsed,
          onCollapsedChanged: (v) => setState(() => _collapsed = v),
          selectedIndex: _selectedIndex,
          // 再点当前项 = 回到该分支的根（底栏与侧栏同一语义）。
          onDestinationSelected: (i) => navigationShell.goBranch(
            HomeShell._visibleBranches[i],
            initialLocation:
                HomeShell._visibleBranches[i] == navigationShell.currentIndex,
          ),
          // iOS 26 的玻璃标签栏要「浮在内容之上、内容从下方滚过」，必须 extendBody。
          extendBody: ui.KitTheme.of(context).themeStyle == ThemeStyle.ios26,
          // iOS 26 页面透明，底色由外壳 LiquidGlassBackdrop 铺（否则外层 Scaffold
          // 会盖一层朱白底，内容卡与背景分不出层次）。
          backgroundColor:
              ui.KitTheme.of(context).themeStyle == ThemeStyle.ios26
              ? Colors.transparent
              : null,
          destinations: [
            const ui.KitNavDestination(
              label: '示例',
              icon: Icons.dashboard_outlined,
              selectedIcon: Icons.dashboard,
              group: '工作区',
            ),
            ui.KitNavDestination(
              label: '对话',
              icon: Icons.chat_bubble_outline,
              selectedIcon: Icons.chat_bubble,
              badgeCount: store.unread,
              group: '工作区',
            ),
            const ui.KitNavDestination(
              label: '目录',
              icon: Icons.widgets_outlined,
              selectedIcon: Icons.widgets,
              group: '资源',
            ),
          ],
          sidebarHeader: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Text(
              'Amazing Demo',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ui.KitTheme.of(context).textTheme.titleMedium,
            ),
          ),
          // 设置不进手机底栏（避免挤占 3 个页签），侧栏底部固定操作区 / 抽屉里都能点。
          sidebarFooterActions: [
            ui.KitSidebarAction(
              label: '设置',
              icon: Icons.settings_outlined,
              onPressed: () => context.push('/settings'),
            ),
          ],
          body: DemoShellScope(
            onOpenSidebar: _onSidebarButton,
            child: navigationShell,
          ),
        ),
      ),
    );
  }
}
