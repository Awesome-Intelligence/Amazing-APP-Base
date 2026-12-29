import 'package:go_router/go_router.dart';
import 'package:kit/kit_ui.dart' show KitShellRoute;
import 'package:material_ui/material_ui.dart';

/// demo 的路由分支壳：把 `StatefulShellRoute.indexedStack` 的分支索引绑给
/// 统一入口 `KitShell` 在 app 入口声明的导航配置（侧边栏 / 底栏 / 搜索）。
///
/// 页面外壳本身（`KitAdaptiveShell` + `KitSidebar`）由 `KitShell` 内部组装：
/// 主题层与导航层是同一个入口，不再在这里重复拼导航外壳。
class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.navigationShell});

  /// 导航可见的分支（顺序即侧栏 / 底栏顺序）。
  ///
  /// 分支 2 是预留的空位（`/blank`），导航里不显示它 —— 加新模块时，
  /// 在这里插一个索引、路由不用动。
  static const visibleBranches = [0, 1, 3];

  /// go_router 的分支外壳：当前是第几个页签 + 怎么切。
  final StatefulNavigationShell navigationShell;

  /// 当前分支在可见导航项里的位置 —— 分支和导航项不是一一对应（分支 2 是空位）。
  int get _selectedIndex {
    final i = visibleBranches.indexOf(navigationShell.currentIndex);
    return i < 0 ? 0 : i;
  }

  @override
  Widget build(BuildContext context) {
    return KitShellRoute(
      selectedIndex: _selectedIndex,
      // 再点当前项 = 回到该分支的根（底栏与侧栏同一语义）。
      onDestinationSelected: (i) => navigationShell.goBranch(
        visibleBranches[i],
        initialLocation:
            visibleBranches[i] == navigationShell.currentIndex,
      ),
      child: navigationShell,
    );
  }
}
