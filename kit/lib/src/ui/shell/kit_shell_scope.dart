import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../i18n/kit_strings_sidebar.dart';
import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import '../components/liquid_glass.dart';
import 'kit_push_sidebar.dart';

/// 外壳动作作用域：把侧边栏开关能力下发给页面里的入口按钮。
///
/// 由 `KitAdaptiveShell` / 统一入口 `KitShell` 自动挂载在整个内容（含推挤式
/// 侧栏）之上。页面只读 [maybeOf] / [of] 拿 `toggleSidebar()`、`openSidebar()`、
/// `closeSidebar()`，不用自己拼 `KitSidebarController` + 断点判断（此前每个下游
/// 都要手写一份「宽屏折叠 / 窄屏推挤」按钮，容易漏接）。
class KitShellScope extends InheritedWidget {
  const KitShellScope({
    super.key,
    required this.sidebarController,
    required this.isWide,
    required this.sidebarOpen,
    required this.sidebarAvailable,
    required this.onToggleSidebar,
    required this.onOpenSidebar,
    required this.onCloseSidebar,
    required super.child,
  });

  /// 当前外壳的侧边栏开关控制器（推挤式 / 抽屉式用）。
  final KitSidebarController sidebarController;

  /// 当前宽度是否处于宽屏（常驻侧栏）形态。
  final bool isWide;

  /// 当前侧边栏是否打开（窄屏推挤/抽屉打开，或宽屏未折叠）。
  final bool sidebarOpen;

  /// 当前配置下是否有可打开的侧边栏（窄屏 none 模式为 false）。
  final bool sidebarAvailable;

  final VoidCallback onToggleSidebar;
  final VoidCallback onOpenSidebar;
  final VoidCallback onCloseSidebar;

  /// 窄屏打开推挤式/抽屉侧栏；宽屏切换常驻侧栏折叠 / 展开。
  void toggleSidebar() => onToggleSidebar();
  void openSidebar() => onOpenSidebar();
  void closeSidebar() => onCloseSidebar();

  static KitShellScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<KitShellScope>();

  static KitShellScope of(BuildContext context) {
    final scope = maybeOf(context);
    if (scope == null) {
      throw FlutterError.fromParts(<DiagnosticsNode>[
        ErrorSummary('找不到 KitShellScope'),
        ErrorDescription(
          '页面只有在 KitShell / KitAdaptiveShell 的内容区内才能取到外壳动作；'
          '独立渲染页面（测试 / 预览）时请用 KitShellScope.maybeOf(context) 判空。',
        ),
      ]);
    }
    return scope;
  }

  @override
  bool updateShouldNotify(KitShellScope oldWidget) =>
      sidebarController != oldWidget.sidebarController ||
      isWide != oldWidget.isWide ||
      sidebarOpen != oldWidget.sidebarOpen ||
      sidebarAvailable != oldWidget.sidebarAvailable ||
      onToggleSidebar != oldWidget.onToggleSidebar ||
      onOpenSidebar != oldWidget.onOpenSidebar ||
      onCloseSidebar != oldWidget.onCloseSidebar;
}

/// 页头侧边栏入口按钮（对齐 Trace `SidebarLeadingButton` 形态）。
///
/// 放进 `Header.leading1` 等工具栏占位即可：窄屏推开 / 收起推挤式侧栏，
/// 宽屏切换常驻侧栏折叠 / 展开。独立渲染（无外壳作用域）时渲染为空，
/// 页面可照常显示。
///
/// **层级规则（对齐 iOS 导航惯例）**：侧边栏只属于一级页面（各分组根页面）。
/// 页面在导航栈里可返回（`Navigator.canPop` 为 true，即二级及更深的详情页）时，
/// 本按钮自动隐藏侧栏入口、改渲染**返回按钮**（`Icons.arrow_back` + 返回语义），
/// 与推挤 / 抽屉 / 常驻侧栏三种形态无关；需要保留入口的下游可显式传
/// [showOnSecondLevel] = true。
class KitSidebarButton extends StatelessWidget {
  const KitSidebarButton({
    super.key,
    this.tooltip,
    this.icon,
    this.showOnSecondLevel = false,
  });

  /// 无障碍标签 / 悬停提示；null 用 `KitStrings.navSidebar`。
  final String? tooltip;

  /// 图标；null 用底座统一的侧边栏图标（随主题换变体 / SF Symbol）。
  final IconData? icon;

  /// 二级页面（导航栈可返回）是否仍显示侧边栏入口。默认 false：只留返回。
  final bool showOnSecondLevel;

  @override
  Widget build(BuildContext context) {
    final strings = KitStringsScope.of(context);
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    // 二级页判断只看**页面路由自身**（ModalRoute.isFirst）：不能用
    // `Navigator.canPop()` —— 它把压在页面上的对话框/菜单等 PopupRoute 也算
    // 进去，会让一级页在弹窗打开时被误判成二级页、侧栏入口突然变返回钮。
    final route = ModalRoute.of(context);
    final canPop = route == null
        ? (Navigator.maybeOf(context)?.canPop() ?? false)
        : !route.isFirst;

    Widget barButton({
      required IconData iconData,
      required String label,
      required VoidCallback? onPressed,
    }) {
      if (!ios26) {
        return IconButton(
          onPressed: onPressed,
          icon: Icon(themedIcon(context, iconData)),
          tooltip: label,
        );
      }
      // iOS 26 工具栏项属于 Liquid Glass 功能层：与 Header 里其它工具钮一致的
      // 44×44 玻璃圆钮（HIG Toolbars / Materials；Buttons：热区 ≥44×44pt）。
      return Tooltip(
        message: label,
        child: LiquidGlass(
          borderRadius: BorderRadius.circular(999),
          tintOpacity: tokens.isDark ? 0.22 : 0.30,
          blurSigma: 28,
          shadow: true,
          enabled: onPressed != null,
          onTap: onPressed,
          semanticLabel: label,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Icon(
                themedIcon(context, iconData),
                size: 20,
                color: onPressed == null
                    ? tokens.colorScheme.onSurfaceVariant
                    : tokens.colorScheme.onSurface,
              ),
            ),
          ),
        ),
      );
    }

    if (canPop && !showOnSecondLevel) {
      // 二级页面：侧边栏入口让位给返回（HIG：导航层级返回优先；
      // 侧栏是顶层导航容器，只在分组的根页面出现）。
      return barButton(
        iconData: Icons.arrow_back,
        label: strings.back,
        onPressed: () => Navigator.maybePop(context),
      );
    }
    final scope = KitShellScope.maybeOf(context);
    if (scope == null) return const SizedBox.shrink();
    return barButton(
      iconData: icon ?? Icons.view_sidebar_outlined,
      label: tooltip ?? strings.navSidebar,
      onPressed: scope.sidebarAvailable ? scope.toggleSidebar : null,
    );
  }
}
