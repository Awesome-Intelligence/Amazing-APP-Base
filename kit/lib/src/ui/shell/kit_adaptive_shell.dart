import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart';
import '../../theme/kit_theme.dart';
import '../components/bottom_navigation.dart';
import 'kit_push_sidebar.dart';
import 'kit_sidebar.dart';
import 'kit_shell_scope.dart';

/// 窄屏（宽度 `< breakpoint`）下侧边栏的呈现方式。
enum KitNarrowSidebarMode {
  /// 窄屏只有底栏，不提供侧栏（默认，向后兼容）。
  none,

  /// 覆盖式抽屉：从左侧浮在页面之上拉出，带遮罩（`Scaffold.drawer`）。
  drawer,

  /// 推挤式侧栏：侧栏滑入并把当前页面整体往右顶开，点击右侧露出内容收起。
  push,
}

/// 自适应导航外壳：窄屏用底部标签栏，宽屏用常驻侧边栏（可折叠成窄 Rail）。
///
/// 设计取舍（都是为了让下游 fork 不用改底座）：
/// - **不内置路由**：只给 `selectedIndex` + `onDestinationSelected` 回调，与
///   [AppBottomNavigation] 同语义（再点当前项也会回调）。go_router 用户直接接
///   `StatefulNavigationShell.goBranch`，其它路由方案也能接。
/// - **侧栏与底栏共用一份 [destinations]**：分组在底栏忽略；
///   [KitNavDestination.showInBottomNavigation] 为 false 的目的地（如设置页）只在
///   侧栏出现，底栏过滤掉且当前页是它时底栏不高亮任何一项；底部固定操作
///   [sidebarFooterActions] 只出现在侧栏，不挤占手机底栏那宝贵的 3~5 个位置。
/// - **折叠状态只由 [collapsed] / 内部状态决定**，断点只决定「侧栏 vs 底栏」：
///   断点去抢用户的折叠选择，就会出现「手动展开后被窗口微调整又折回去」的经典打架。
///
/// 键盘快捷键（仅宽屏侧栏态生效）：
/// - `Cmd/Ctrl + B`：切换折叠（[collapsible] 为 true 时）；
/// - `Cmd/Ctrl + 1..9`：选中第 1~9 个目的地（[enableNumberShortcuts] 控制）。
/// 输入框聚焦时不响应 —— `Cmd+B` 在文本编辑里通常是加粗，不能抢。
class KitAdaptiveShell extends StatefulWidget {
  const KitAdaptiveShell({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.body,
    this.breakpoint = defaultBreakpoint,
    this.collapsible = true,
    this.collapsed,
    this.initialCollapsed = false,
    this.onCollapsedChanged,
    this.sidebarHeader,
    this.sidebarCollapsedHeader,
    this.sidebarFooter,
    this.sidebarFooterActions = const [],
    this.sidebarExpandedWidth,
    this.sidebarNarrowWidthFraction = KitSidebar.defaultNarrowWidthFraction,
    this.sidebarCollapsedWidth = KitSidebar.defaultCollapsedWidth,
    this.sidebarBottomBar,
    this.sidebarContentBuilder,
    this.sidebarContentScrimOpacity,
    this.showBottomNavigation = true,
    this.extendBody,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.backgroundColor,
    this.enableNumberShortcuts = true,
    this.scaffoldKey,
    this.narrowSidebarMode = KitNarrowSidebarMode.none,
    this.sidebarController,
  });

  /// M3 expanded 窗口宽度起点（840）：手机竖屏与大横屏手机（<840）走底栏，
  /// 平板与桌面走侧栏。
  static const double defaultBreakpoint = 840;

  final List<KitNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget body;

  /// 宽度 `>= breakpoint` 时显示侧边栏，否则显示底部标签栏。
  final double breakpoint;

  /// 宽屏侧栏是否允许折叠为窄 Rail（含折叠按钮与 `Cmd/Ctrl+B`）。
  final bool collapsible;

  /// 受控折叠状态；null 时由外壳内部管理（初值取 [initialCollapsed]）。
  final bool? collapsed;
  final bool initialCollapsed;
  final ValueChanged<bool>? onCollapsedChanged;

  final Widget? sidebarHeader;
  final Widget? sidebarCollapsedHeader;
  final Widget? sidebarFooter;
  final List<KitSidebarAction> sidebarFooterActions;

  /// 侧栏展开态宽度；`null`（默认）走底座统一口径：
  /// - 宽屏常驻（≥ [breakpoint]）：[KitSidebar.defaultExpandedWidth] = 288；
  /// - 窄屏推挤 / 抽屉（< [breakpoint]）：按 [sidebarNarrowWidthFraction] 的比例
  ///   口径 [KitSidebar.resolveNarrowWidth]（0.82 屏宽，夹 288–360，右侧露出
  ///   至少 64pt）。
  ///
  /// 显式传值 = 旧语义精确宽度（宽屏 / 推挤 / 抽屉三形态都用它；推挤窄屏仍按
  /// 右侧至少露出 64pt 钳制，且内部侧栏排版宽与容器同值）。
  final double? sidebarExpandedWidth;

  /// 窄屏临时侧栏占可用宽度的比例（默认 0.82）。仅在 [sidebarExpandedWidth]
  /// 为 null 时生效；显式宽度优先。非法值按底座默认值处理。
  final double sidebarNarrowWidthFraction;

  final double sidebarCollapsedWidth;

  /// 侧边栏底部固定栏（设置圆钮 + 搜索胶囊 + 新建圆钮，通常传
  /// [KitSidebarBottomBar]）。宽屏 / 推挤 / 抽屉三种侧栏形态共用。
  final Widget? sidebarBottomBar;

  /// 自定义侧边栏主体构建器（参数 `collapsed` 表示宽屏折叠成窄 Rail）：
  /// 提供时**替代**侧栏里的 destinations 列表（窄屏底部标签栏仍按
  /// [destinations] 渲染）；宽屏 / 推挤 / 抽屉三种形态共用。默认 `null`
  /// 保持既有 destinations 列表（下游零改动）。
  final Widget Function(BuildContext context, bool collapsed)?
  sidebarContentBuilder;

  /// 窄屏推挤式侧栏打开时右侧露出内容的压暗遮罩不透明度；`null`（默认）走
  /// 底座口径 [KitPushSidebar.defaultContentScrimOpacity]（0.20），显式传 0 关闭。
  /// 宽屏常驻侧栏与抽屉形态不受此项影响（宽屏不加遮罩，抽屉用 `Scaffold.drawer` 自带遮罩）。
  final double? sidebarContentScrimOpacity;

  /// 窄屏是否显示底部标签栏（默认 true）。关掉后手机宽度只保留侧边栏入口，
  /// 适合 Trace 式「手机只有侧边栏」的产品形态；侧边栏本身仍默认可见可开。
  final bool showBottomNavigation;

  /// 是否让内容延伸到底栏下方（iOS 26 玻璃标签栏需要）。null 时按 ios26 自动决定。
  final bool? extendBody;

  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final Color? backgroundColor;

  /// 是否启用 `Cmd/Ctrl + 1..9` 切换目的地。
  final bool enableNumberShortcuts;

  /// 内部 `Scaffold` 的 key；[narrowSidebarMode] 为 `drawer` 时，可通过
  /// `scaffoldKey.currentState?.openDrawer()` 打开抽屉。
  final GlobalKey<ScaffoldState>? scaffoldKey;

  /// 窄屏下侧边栏呈现方式：无侧栏 / 覆盖式抽屉 / 推挤式侧栏。
  final KitNarrowSidebarMode narrowSidebarMode;

  /// 窄屏侧栏（尤其 `push` 模式）的外部开关控制器；用 `open()` / `close()` /
  /// `toggle()` 驱动。不传时内部自建并在销毁时释放。抽屉模式下的选中回调
  /// 也会先关抽屉再回调，无需外部手动 close。
  final KitSidebarController? sidebarController;

  @override
  State<KitAdaptiveShell> createState() => _KitAdaptiveShellState();
}

class _KitAdaptiveShellState extends State<KitAdaptiveShell> {
  bool _internalCollapsed = false;
  KitSidebarController? _internalSidebarController;
  GlobalKey<ScaffoldState>? _internalScaffoldKey;

  /// 外壳内容里的嵌套导航器（路由分支 / 下游内嵌 Navigator）是否停在二级页：
  /// 是则左缘右滑归返回手势，推挤式侧栏的「左缘右滑唤出」让位（不抢返回手势）。
  bool _nestedRouteCanPop = false;

  bool _onNavigationNotification(NavigationNotification notification) {
    final canPop = notification.canHandlePop;
    if (canPop != _nestedRouteCanPop && mounted) {
      // 导航通知可能在 build/layout 期间派发，推迟到帧后再 setState。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && canPop != _nestedRouteCanPop) {
          setState(() => _nestedRouteCanPop = canPop);
        }
      });
    }
    // 继续向上冒泡，不吞掉别人的监听。
    return false;
  }

  KitSidebarController get _sidebarController =>
      widget.sidebarController ??
      (_internalSidebarController ??= KitSidebarController());

  GlobalKey<ScaffoldState> get _effectiveScaffoldKey =>
      widget.scaffoldKey ??
      (_internalScaffoldKey ??= GlobalKey<ScaffoldState>());

  @override
  void initState() {
    super.initState();
    _internalCollapsed = widget.initialCollapsed;
    HardwareKeyboard.instance.addHandler(_onKeyEvent);
    _sidebarController.addListener(_onSidebarControllerChanged);
  }

  void _onSidebarControllerChanged() {
    // 推挤式侧栏开合要同步 KitShellScope.sidebarOpen 与 PopScope(canPop)。
    if (!mounted || widget.narrowSidebarMode != KitNarrowSidebarMode.push) {
      return;
    }
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant KitAdaptiveShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sidebarController != widget.sidebarController) {
      (oldWidget.sidebarController ?? _internalSidebarController)
          ?.removeListener(_onSidebarControllerChanged);
      _sidebarController.addListener(_onSidebarControllerChanged);
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKeyEvent);
    (widget.sidebarController ?? _internalSidebarController)?.removeListener(
      _onSidebarControllerChanged,
    );
    _internalSidebarController?.dispose();
    super.dispose();
  }

  bool get _isCollapsed => widget.collapsed ?? _internalCollapsed;

  void _setCollapsed(bool value) {
    if (widget.collapsed == null && _internalCollapsed != value) {
      setState(() => _internalCollapsed = value);
    }
    widget.onCollapsedChanged?.call(value);
  }

  bool _onKeyEvent(KeyEvent event) {
    // 用全局键盘流而不是 CallbackShortcuts：点完页面空白处后焦点常常落在
    // Navigator 根节点上，焦点链冒泡根本到不了侧栏子树，快捷键会「时灵时不灵」。
    if (!mounted || event is! KeyDownEvent) return false;
    // 上面盖了设置页 / 弹窗时，底层外壳不能偷偷切分支或折叠。
    // 注意分支 Navigator 里 isCurrent 恒为 true（盖根 Navigator 的路由管不到分支内部），
    // 必须同时检查路由 offstage 与 TickerMode 才能识别「被上层全屏页盖住」。
    final route = ModalRoute.of(context);
    if (route != null && (route.isCurrent == false || route.offstage)) {
      return false;
    }
    if (!TickerMode.valuesOf(context).enabled) return false;
    if (MediaQuery.sizeOf(context).width < widget.breakpoint) return false;
    // 文本编辑里 Cmd/Ctrl+B 是加粗，快捷键一律让位。
    if (_isTextInputFocused()) return false;

    final pressed = HardwareKeyboard.instance.logicalKeysPressed;
    final hasModifier =
        pressed.contains(LogicalKeyboardKey.metaLeft) ||
        pressed.contains(LogicalKeyboardKey.metaRight) ||
        pressed.contains(LogicalKeyboardKey.controlLeft) ||
        pressed.contains(LogicalKeyboardKey.controlRight);
    if (!hasModifier) return false;

    if (event.logicalKey == LogicalKeyboardKey.keyB) {
      if (!widget.collapsible) return false;
      _setCollapsed(!_isCollapsed);
      return true;
    }
    if (widget.enableNumberShortcuts) {
      const digits = [
        LogicalKeyboardKey.digit1,
        LogicalKeyboardKey.digit2,
        LogicalKeyboardKey.digit3,
        LogicalKeyboardKey.digit4,
        LogicalKeyboardKey.digit5,
        LogicalKeyboardKey.digit6,
        LogicalKeyboardKey.digit7,
        LogicalKeyboardKey.digit8,
        LogicalKeyboardKey.digit9,
      ];
      final index = digits.indexOf(event.logicalKey);
      if (index >= 0) {
        _selectByShortcut(index);
        return true;
      }
    }
    return false;
  }

  void _selectByShortcut(int index) {
    if (index < 0 || index >= widget.destinations.length) return;
    widget.onDestinationSelected(index);
  }

  /// 当前焦点是否落在文本输入框里（含输入框内部的隐藏焦点节点）。
  bool _isTextInputFocused() {
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext == null) return false;
    if (focusContext.widget is EditableText) return true;
    var editing = false;
    focusContext.visitAncestorElements((element) {
      if (element.widget is EditableText) {
        editing = true;
        return false;
      }
      return true;
    });
    return editing;
  }

  @override
  Widget build(BuildContext context) {
    // 用完整 MediaQuery（而非只订阅 sizeOf）：键盘弹起/收起时 viewInsets 与
    // padding 变化要驱动推挤式外壳重新计算悬浮底栏与内容底部留白。
    final mq = MediaQuery.of(context);
    final isWide = mq.size.width >= widget.breakpoint;
    final tokens = KitTheme.of(context);
    final safeIndex = widget.destinations.isEmpty
        ? 0
        : widget.selectedIndex.clamp(0, widget.destinations.length - 1);

    // 侧栏专属目的地（showInBottomNavigation == false）不进底栏，但保留原始
    // 下标：底栏点击回调映射回 destinations 里的真实索引；当前页是侧栏专属项时
    // 底栏下标为 -1（不高亮任何一项），侧栏选中态仍按 safeIndex 走。
    final bottomIndices = <int>[
      for (var i = 0; i < widget.destinations.length; i++)
        if (widget.destinations[i].showInBottomNavigation) i,
    ];
    final bottomSelectedIndex = bottomIndices.indexOf(safeIndex);
    final bottomNav =
        !isWide && widget.showBottomNavigation && bottomIndices.length >= 2
        ? AppBottomNavigation(
            selectedIndex: bottomSelectedIndex,
            onItemSelected: (i) =>
                widget.onDestinationSelected(bottomIndices[i]),
            items: [
              for (final i in bottomIndices)
                BottomNavItem(
                  label: widget.destinations[i].label,
                  icon: widget.destinations[i].icon,
                  selectedIcon: widget.destinations[i].selectedIcon,
                  badgeCount: widget.destinations[i].badgeCount,
                ),
            ],
          )
        : null;
    final narrowPush =
        !isWide && widget.narrowSidebarMode == KitNarrowSidebarMode.push;
    // iOS 26 悬浮胶囊底栏必须浮在内容之上、内容可滚过并透过材质可见（HIG
    // Tab bars / Materials）。推挤式侧栏把底栏放在被顶开的 child 里，因此这里
    // 用 Stack 叠放：页面铺满、底栏贴底悬浮；同时给页面 MediaQuery 的
    // padding.bottom 注入胶囊占用高度（含安全区与悬浮间距），页面照常用
    // MediaQuery / SafeArea 就能给最后一项留白、让输入框停在胶囊上方。
    final ios26FloatingOverlay =
        narrowPush && tokens.themeStyle == ThemeStyle.ios26;
    final keyboardInset = mq.viewInsets.bottom;
    final keyboardOpen = keyboardInset > 0;

    Widget pushChild;
    if (ios26FloatingOverlay) {
      // ios26 推挤模式始终保持 Stack(MediaQuery(body) [+ 悬浮底栏]) 结构：
      // 底栏被临时隐藏（showBottomNavigation=false，如对话进入编辑态时隐藏
      // 底栏）只增减 Positioned 子节点，不改外层结构，页面子树不会被重建
      // （State 保留，编辑态/滚动位置不丢）。
      final reserved = bottomNav != null
          ? ios26FloatingTabBarExtent(context)
          : 0.0;
      final bodyBottom = keyboardOpen
          ? 0.0
          : bottomNav == null
          ? mq.padding.bottom
          : (mq.padding.bottom > reserved ? mq.padding.bottom : reserved);
      pushChild = Stack(
        fit: StackFit.expand,
        children: [
          MediaQuery(
            // 键盘避让已由外层 Scaffold 通过缩小 body 完成（body 槽位本身
            // 也会去掉 viewInsets.bottom）：这里保持 viewInsets 归零，避免
            // 内层页面 Scaffold 再避让一次；键盘弹起时胶囊移出视野（被键盘
            // 盖住，和系统底栏一致），内容底部不再为胶囊留白。
            data: mq.copyWith(
              viewInsets: mq.viewInsets.copyWith(bottom: 0),
              padding: mq.padding.copyWith(bottom: bodyBottom),
            ),
            child: widget.body,
          ),
          if (bottomNav != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Transform.translate(
                offset: Offset(0, keyboardInset),
                child: IgnorePointer(ignoring: keyboardOpen, child: bottomNav),
              ),
            ),
        ],
      );
    } else if (narrowPush) {
      // 底栏跟页面放进同一个 child 一起被顶开，避免页面右移而底栏原地不动。
      // 非 iOS 26 主题保持不透明底栏、页面在其上方（不回退既有行为）。
      pushChild = Column(
        children: [
          Expanded(child: widget.body),
          if (bottomNav != null) bottomNav,
        ],
      );
    } else {
      pushChild = widget.body;
    }

    // 侧栏宽度统一在底座这一层算一次，三种形态 / 内部排版共用同一个数：
    // - 宽屏常驻：显式值优先，否则 288 固定宽；
    // - 窄屏推挤：显式值走旧的精确宽（极窄屏右侧露出 64 钳制），否则 resolver；
    // - 窄屏抽屉：显式值优先，否则 resolver；与 KitSidebar.expandedWidth 同值。
    final explicitExpandedWidth = widget.sidebarExpandedWidth;
    final wideExpandedWidth =
        explicitExpandedWidth ?? KitSidebar.defaultExpandedWidth;
    final narrowExpandedWidth =
        explicitExpandedWidth ??
        KitSidebar.resolveNarrowWidth(
          mq.size.width,
          fraction: widget.sidebarNarrowWidthFraction,
        );
    final narrowPushWidth = explicitExpandedWidth != null
        ? KitSidebar.resolveExplicitNarrowWidth(
            explicitExpandedWidth,
            mq.size.width,
          )
        : narrowExpandedWidth;

    final scaffold = Scaffold(
      key: _effectiveScaffoldKey,
      backgroundColor: widget.backgroundColor,
      extendBody:
          widget.extendBody ??
          (!narrowPush && tokens.themeStyle == ThemeStyle.ios26),
      drawer: widget.narrowSidebarMode == KitNarrowSidebarMode.drawer
          ? _buildDrawerSidebar(expandedWidth: narrowExpandedWidth)
          : null,
      floatingActionButton: widget.floatingActionButton,
      floatingActionButtonLocation: widget.floatingActionButtonLocation,
      body: isWide
          ? Row(
              children: [
                KitSidebar(
                  items: widget.destinations,
                  selectedIndex: widget.selectedIndex,
                  onSelected: widget.onDestinationSelected,
                  collapsed: widget.collapsible && _isCollapsed,
                  onToggleCollapsed: widget.collapsible
                      ? () => _setCollapsed(!_isCollapsed)
                      : null,
                  header: widget.sidebarHeader,
                  collapsedHeader: widget.sidebarCollapsedHeader,
                  footer: widget.sidebarFooter,
                  footerActions: widget.sidebarFooterActions,
                  bottomBar: widget.sidebarBottomBar,
                  contentBuilder: widget.sidebarContentBuilder,
                  expandedWidth: wideExpandedWidth,
                  collapsedWidth: widget.sidebarCollapsedWidth,
                ),
                Expanded(child: widget.body),
              ],
            )
          : narrowPush
          ? KitPushSidebar(
              controller: _sidebarController,
              width: narrowPushWidth,
              contentScrimOpacity:
                  widget.sidebarContentScrimOpacity ??
                  KitPushSidebar.defaultContentScrimOpacity,
              // 二级页（嵌套导航可返回）左缘右滑是返回手势，侧栏唤出让位。
              edgeDragEnabled: !_nestedRouteCanPop,
              sidebar: _buildPushSidebar(expandedWidth: narrowPushWidth),
              child: pushChild,
            )
          : widget.body,
      bottomNavigationBar: narrowPush ? null : bottomNav,
    );

    final sidebarAvailable =
        isWide || widget.narrowSidebarMode != KitNarrowSidebarMode.none;
    final sidebarOpen = isWide
        ? !(widget.collapsible && _isCollapsed)
        : widget.narrowSidebarMode == KitNarrowSidebarMode.push
        ? _sidebarController.isOpen
        : false;

    Widget result = KitShellScope(
      sidebarController: _sidebarController,
      isWide: isWide,
      sidebarOpen: sidebarOpen,
      sidebarAvailable:
          sidebarAvailable &&
          (widget.destinations.isNotEmpty ||
              widget.sidebarContentBuilder != null),
      onToggleSidebar: () {
        if (isWide) {
          if (widget.collapsible) _setCollapsed(!_isCollapsed);
        } else if (widget.narrowSidebarMode == KitNarrowSidebarMode.drawer) {
          final state = _effectiveScaffoldKey.currentState;
          if (state != null) {
            if (state.isDrawerOpen) {
              state.closeDrawer();
            } else {
              state.openDrawer();
            }
          }
        } else if (widget.narrowSidebarMode == KitNarrowSidebarMode.push) {
          _sidebarController.toggle();
        }
      },
      onOpenSidebar: () {
        if (isWide) {
          if (widget.collapsible && _isCollapsed) _setCollapsed(false);
        } else if (widget.narrowSidebarMode == KitNarrowSidebarMode.drawer) {
          _effectiveScaffoldKey.currentState?.openDrawer();
        } else if (widget.narrowSidebarMode == KitNarrowSidebarMode.push) {
          _sidebarController.open();
        }
      },
      onCloseSidebar: () {
        if (isWide) {
          if (widget.collapsible && !_isCollapsed) _setCollapsed(true);
        } else if (widget.narrowSidebarMode == KitNarrowSidebarMode.push) {
          _sidebarController.close();
        } else if (widget.narrowSidebarMode == KitNarrowSidebarMode.drawer) {
          _effectiveScaffoldKey.currentState?.closeDrawer();
        }
      },
      child: scaffold,
    );
    // 窄屏推挤式侧栏打开时，系统返回键先收起侧栏而不是退出当前页。
    if (!isWide && widget.narrowSidebarMode == KitNarrowSidebarMode.push) {
      result = PopScope(
        canPop: !_sidebarController.isOpen,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _sidebarController.isOpen) {
            _sidebarController.close();
          }
        },
        child: result,
      );
    }
    return NotificationListener<NavigationNotification>(
      onNotification: _onNavigationNotification,
      child: result,
    );
  }

  /// 推挤态的侧栏：固定展开，点条目 / 底部操作先收回侧栏再执行回调。
  Widget _buildPushSidebar({required double expandedWidth}) {
    return KitSidebar(
      items: widget.destinations,
      selectedIndex: widget.selectedIndex,
      onSelected: (i) {
        _sidebarController.close();
        widget.onDestinationSelected(i);
      },
      header: widget.sidebarHeader,
      footer: widget.sidebarFooter,
      footerActions: [
        for (final action in widget.sidebarFooterActions)
          KitSidebarAction(
            label: action.label,
            icon: action.icon,
            badgeCount: action.badgeCount,
            selected: action.selected,
            onPressed: () {
              _sidebarController.close();
              action.onPressed();
            },
          ),
      ],
      bottomBar: widget.sidebarBottomBar,
      contentBuilder: widget.sidebarContentBuilder,
      expandedWidth: expandedWidth,
    );
  }

  /// 抽屉态的侧栏：固定展开（不给折叠开关，避免抽屉里再缩成一条窄 Rail），
  /// 点条目 / 底部操作先关抽屉再回调，避免回调里 push 新路由后抽屉还悬在上面。
  /// 抽屉底色交给 `KitSidebar` 自己的 token 背景，外框去掉 M3 圆角与投影。
  Widget _buildDrawerSidebar({required double expandedWidth}) {
    final tokens = KitTheme.of(context);
    return Builder(
      builder: (drawerContext) {
        void closeThen(VoidCallback action) {
          Scaffold.of(drawerContext).closeDrawer();
          action();
        }

        return Drawer(
          width: expandedWidth,
          backgroundColor: tokens.colorScheme.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: const RoundedRectangleBorder(),
          child: KitSidebar(
            items: widget.destinations,
            selectedIndex: widget.selectedIndex,
            onSelected: (i) => closeThen(() => widget.onDestinationSelected(i)),
            header: widget.sidebarHeader,
            footer: widget.sidebarFooter,
            footerActions: [
              for (final action in widget.sidebarFooterActions)
                KitSidebarAction(
                  label: action.label,
                  icon: action.icon,
                  badgeCount: action.badgeCount,
                  selected: action.selected,
                  onPressed: () => closeThen(action.onPressed),
                ),
            ],
            bottomBar: widget.sidebarBottomBar,
            contentBuilder: widget.sidebarContentBuilder,
            expandedWidth: expandedWidth,
          ),
        );
      },
    );
  }
}
