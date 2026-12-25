import 'package:go_router/go_router.dart';
import 'package:kit/kit.dart' show ThemeStyle;
import 'package:kit/kit_ui.dart' as ui;
import 'package:material_ui/material_ui.dart';

import 'demo_store.dart';

/// demo 的页面外壳：底栏三个页签（示例 / 对话 / 目录）。
///
/// 页签由 `StatefulShellRoute.indexedStack` 驱动 —— 每个页签有自己的
/// Navigator，切页签不重建页面，栈和滚动位置都留着。
/// 底栏只负责切分支；返回键的语义在 [PopScope] 里定。
class HomeShell extends StatelessWidget {
  const HomeShell({
    super.key,
    required this.navigationShell,
    required this.store,
  });

  /// 底栏可见的分支（顺序即底栏顺序）。
  ///
  /// 分支 2 是预留的空位（`/blank`），底栏不显示它 —— 加新模块时，
  /// 在这里插一个索引、底栏就多一项，路由不用动。
  static const _visibleBranches = [0, 1, 3];

  /// go_router 的分支外壳：当前是第几个页签 + 怎么切。
  final StatefulNavigationShell navigationShell;

  /// 全局状态（消息、未读数）。
  final DemoStore store;

  /// 当前分支在底栏里的位置 —— 分支和底栏项不是一一对应（分支 2 是空位）。
  int get _selectedIndex {
    final i = _visibleBranches.indexOf(navigationShell.currentIndex);
    return i < 0 ? 0 : i;
  }

  @override
  Widget build(BuildContext context) {
    final router = GoRouter.of(context);

    // 返回键的三段语义（业界惯例）：
    // 1. 分支里还有页面 → 退那一层；
    // 2. 在别的页签 → 回第一个页签（不是直接退出 app）；
    // 3. 已经在第一个页签且没东西可退 → 交回系统（退出 app）。
    final canExit = navigationShell.currentIndex == 0 && !router.canPop();

    return PopScope(
      canPop: canExit,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (router.canPop()) {
          router.pop();
          return;
        }
        if (navigationShell.currentIndex != 0) {
          navigationShell.goBranch(0);
        }
      },
      child: Scaffold(
        // iOS 26 的玻璃标签栏要「浮在内容之上、内容从下方滚过」，必须 extendBody。
        extendBody: ui.KitTheme.of(context).themeStyle == ThemeStyle.ios26,
        body: navigationShell,
        // 用 kit 的 `AppBottomNavigation`：它自带角标（`badgeCount`），
        // 底栏那点未读数才有地方显示。
        bottomNavigationBar: ListenableBuilder(
          listenable: store,
          builder: (context, _) => ui.AppBottomNavigation(
            selectedIndex: _selectedIndex,
            // 再点当前页签 = 回到该页签的根（业界惯例）。
            onItemSelected: (i) => navigationShell.goBranch(
              _visibleBranches[i],
              initialLocation:
                  _visibleBranches[i] == navigationShell.currentIndex,
            ),
            items: [
              const ui.BottomNavItem(
                label: '示例',
                icon: Icons.dashboard_outlined,
                selectedIcon: Icons.dashboard,
              ),
              ui.BottomNavItem(
                label: '对话',
                icon: Icons.chat_bubble_outline,
                selectedIcon: Icons.chat_bubble,
                badgeCount: store.unread,
              ),
              const ui.BottomNavItem(
                label: '目录',
                icon: Icons.widgets_outlined,
                selectedIcon: Icons.widgets,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
