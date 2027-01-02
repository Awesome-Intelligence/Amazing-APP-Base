import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart' show ThemeStyle;
import '../../theme/kit_theme.dart';
import '../../theme/motion.dart';
import 'kit_sidebar.dart';

/// 推挤式侧栏的开关控制器：供外部按钮、快捷键或返回键统一驱动。
///
/// 与具体布局解耦——`KitAdaptiveShell` 窄屏 push 模式和单独的 [KitPushSidebar]
/// 都认这个控制器。忘记 `dispose` 时由外壳内部托管的实例会自动释放。
class KitSidebarController extends ChangeNotifier {
  KitSidebarController({bool initiallyOpen = false}) : _isOpen = initiallyOpen;

  bool _isOpen;

  bool get isOpen => _isOpen;

  void open() => _setOpen(true);
  void close() => _setOpen(false);
  void toggle() => _setOpen(!_isOpen);

  void _setOpen(bool value) {
    if (_isOpen == value) return;
    _isOpen = value;
    notifyListeners();
  }
}

/// 推挤式侧边栏：侧栏从左侧滑入的同时，把右侧页面内容整体往右顶开。
///
/// 与抽屉（Drawer）的区别：抽屉浮在页面之上（带遮罩盖住内容），而这里是
/// **内容让位**——侧栏右边缘和页面左边缘始终严丝合缝，像一块板子把内容推过去。
///
/// - 点击右侧露出的内容区域、或在内容露出部分左滑、或在侧栏上左滑即可关闭；
/// - 也支持从左屏幕边缘（左缘 [edgeDragWidth] 宽）右滑打开，不与页面内的
///   横向滚动列表抢手势（只在屏幕最左缘窄带响应）；
/// - 平移只改 `RenderTransform`，不重建 [child] 子树，页面滚动位置和输入状态不丢；
/// - 动效走 `KitTheme` 的 motion token，系统开启「减弱动态效果」时自动瞬时切换。
class KitPushSidebar extends StatefulWidget {
  const KitPushSidebar({
    super.key,
    required this.sidebar,
    required this.child,
    this.controller,
    this.width,
    this.edgeDragEnabled = true,
    this.edgeDragWidth = 24,
    this.closeOnContentTap = true,
    this.contentScrimOpacity = defaultContentScrimOpacity,
    this.contentBoxShadow,
  });

  /// 推挤式侧栏打开时，右侧露出内容上的压暗遮罩默认不透明度（产品取值 0.20）。
  ///
  /// HIG 只要求模态层让下层内容退后（无固定数值）；0.20 是「浅色下侧栏与主
  /// 界面边界可辨、又不把内容压死」的取值：露出条仍可点按/拖动，深色模式下
  /// 纯黑压暗不发灰。显式传 0 可关闭压暗。
  static const double defaultContentScrimOpacity = 0.20;

  final Widget sidebar;

  /// 被往右顶开的页面内容。
  final Widget child;

  /// 外部控制器；null 时内部自建（此时只能用手势开合）。
  final KitSidebarController? controller;

  /// 侧栏宽度；`null`（默认）时按当前可用宽度走 [KitSidebar.resolveNarrowWidth]
  /// 窄屏口径（比例 × 屏宽，夹 288–360，右侧至少露出 64px）。
  ///
  /// 显式传值时保持精确宽度（旧语义），仅在极窄屏按右侧露出 64px 钳制
  /// （[KitSidebar.resolveExplicitNarrowWidth]）。
  final double? width;

  final bool edgeDragEnabled;
  final double edgeDragWidth;

  /// 点击右侧露出的内容是否关闭侧栏。
  final bool closeOnContentTap;

  /// 内容露出区域盖的半透明黑层不透明度（默认 [defaultContentScrimOpacity]
  /// = 0.20；随动画进度 t 按 `opacity * t` 渐入渐出，传 0 = 纯顶开无压暗）。
  final double contentScrimOpacity;

  /// 侧栏右缘投影；null 时用主题 `shadow` 色自动生成一道柔和阴影。
  final List<BoxShadow>? contentBoxShadow;

  @override
  State<KitPushSidebar> createState() => _KitPushSidebarState();
}

class _KitPushSidebarState extends State<KitPushSidebar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  KitSidebarController? _internalController;
  bool _motionReady = false;
  bool _dragging = false;
  late bool _sidebarInTree = _controller.isOpen;

  KitSidebarController get _controller =>
      widget.controller ?? (_internalController ??= KitSidebarController());

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      value: _controller.isOpen ? 1 : 0,
      duration: M3Motion.medium2,
    );
    _controller.addListener(_syncWithController);
    _anim.addListener(_onAnimTick);
  }

  /// 只在「侧栏是否进入可交互/语义树」翻转时 setState，不随动画逐帧重建侧栏。
  /// 收起动画归零后才 Offstage，避免收起态下屏幕外（负偏移）的条目仍被
  /// 查找命中、Tab 聚焦或被读屏读出（这也是「视觉上关了其实没关干净」）。
  void _onAnimTick() {
    final inTree = _controller.isOpen || _anim.value > 0.001;
    if (inTree != _sidebarInTree && mounted) {
      setState(() => _sidebarInTree = inTree);
    }
  }

  /// 动画节奏对齐 Trace 的 `interactiveSpring(response: 0.34, dampingFraction: 0.86)`：
  /// ios26 用底座弹簧曲线 `Ios26Motion.snappy`（0.35s / bounce 0.15，过冲与阻尼
  /// 分数 0.86 等效）；其它主题沿用 M3 强调减速。
  void _applyMotion() {
    final duration = ios26MotionDuration(
      context,
      Ios26Motion.standard,
      fallback: M3Motion.medium2,
    );
    _anim.duration = duration;
    _anim.reverseDuration = duration;
  }

  /// 从当前进度（可能是拖拽中的中间值）弹簧归位到 0/1，不跳变。
  void _animate(bool open) {
    final target = open ? 1.0 : 0.0;
    if (!mounted) return;
    if (motionDisabled(context)) {
      _anim.value = target;
      return;
    }
    _applyMotion();
    _anim.animateTo(
      target,
      duration: _anim.duration ?? M3Motion.medium2,
      curve: ios26Spring(context, M3Motion.emphasizedDecelerate),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _applyMotion();
    if (!_motionReady) {
      _motionReady = true;
      _anim.value = _controller.isOpen ? 1 : 0;
    }
  }

  @override
  void didUpdateWidget(covariant KitPushSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _internalController)?.removeListener(
        _syncWithController,
      );
      if (widget.controller != null) {
        widget.controller!.addListener(_syncWithController);
      }
    }
  }

  void _syncWithController() {
    if (_dragging) return;
    _animate(_controller.isOpen);
  }

  /// 拖拽跟手：手指走多少，侧栏 / 内容就跟着走多少（1:1），松手按位移与速度预测落点。
  void _startOpenDrag() {
    if (_controller.isOpen) return;
    _dragging = true;
  }

  void _updateOpenDrag(double delta, double sidebarWidth) {
    if (_controller.isOpen) return;
    if (!_dragging) _dragging = true;
    _anim.value = (_anim.value + delta / sidebarWidth).clamp(0.0, 1.0);
  }

  void _endOpenDrag(double velocity, double sidebarWidth) {
    if (!_dragging) return;
    _dragging = false;
    // 速度预测（Apple 的 predictedEndTranslation 思路）：松手速度折成一小段位移。
    final projected = _anim.value + (velocity / sidebarWidth) * 0.12;
    _settle(open: projected > 0.4);
  }

  void _startCloseDrag() {
    if (!_controller.isOpen) return;
    _dragging = true;
  }

  void _updateCloseDrag(double delta, double sidebarWidth) {
    if (!_controller.isOpen) return;
    if (!_dragging) _dragging = true;
    _anim.value = (_anim.value + delta / sidebarWidth).clamp(0.0, 1.0);
  }

  void _endCloseDrag(double velocity, double sidebarWidth) {
    if (!_dragging) return;
    _dragging = false;
    final projected = _anim.value + (velocity / sidebarWidth) * 0.12;
    _settle(open: projected > 0.5);
  }

  void _settle({required bool open}) {
    final targetOpen = _controller.isOpen;
    if (open != targetOpen) {
      // 状态变化会触发 _syncWithController → _animate 从当前进度归位。
      if (open) {
        _controller.open();
      } else {
        _controller.close();
      }
    } else {
      _animate(open);
    }
  }

  @override
  void dispose() {
    (widget.controller ?? _internalController)?.removeListener(
      _syncWithController,
    );
    _anim.removeListener(_onAnimTick);
    _internalController?.dispose();
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    // 上层盖了全屏路由（二级页）时与返回手势/系统边缘手势冲突：不再挂左缘唤出条。
    final routeIsCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    final edgeDragEnabled = widget.edgeDragEnabled && routeIsCurrent;
    return LayoutBuilder(
      builder: (context, constraints) {
        // 未显式传宽：按可用宽度走窄屏口径（比例 + 288–360 + 右侧露出 64）。
        // 显式传宽：保持精确值，仅在极窄屏幕按右侧露出 64px 钳制，避免侧栏
        // 占满整屏关不掉（旧语义）。
        final explicitWidth = widget.width;
        final sidebarWidth = !constraints.hasBoundedWidth
            ? (explicitWidth ?? KitSidebar.defaultExpandedWidth)
            : explicitWidth != null
            ? KitSidebar.resolveExplicitNarrowWidth(
                explicitWidth,
                constraints.maxWidth,
              )
            : KitSidebar.resolveNarrowWidth(constraints.maxWidth);
        final shadows =
            widget.contentBoxShadow ??
            [
              BoxShadow(
                color: tokens.colorScheme.shadow.withValues(alpha: 0.12),
                blurRadius: 16,
                offset: const Offset(4, 0),
              ),
            ];
        // 打开手势只认屏幕最左缘窄带、且起点在页头下方（与 Trace AppDrawer 一致）：
        // 页头左上角是侧边栏入口按钮，不能抢它的点击。
        final edgeTop = MediaQuery.paddingOf(context).top + 56;

        return ClipRect(
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              // 推开后侧栏滑入前的底色，避免露出 Scaffold 以外的底色。
              // iOS 26 页面透明：保留透明让外壳 LiquidGlassBackdrop 透出，
              // 否则白底会盖住壁纸，内容卡片与背景分不出层次。
              Positioned.fill(
                child: ColoredBox(
                  color: tokens.themeStyle == ThemeStyle.ios26
                      ? Colors.transparent
                      : tokens.colorScheme.surface,
                ),
              ),
              // 页面内容：只套一层 Transform.translate，子树 element 不动。
              AnimatedBuilder(
                animation: _anim,
                builder: (context, child) {
                  final t = _anim.value;
                  return Transform.translate(
                    offset: Offset(sidebarWidth * t, 0),
                    child: Stack(
                      children: [
                        child!,
                        if (t > 0.01)
                          Positioned.fill(
                            key: const ValueKey('kit_push_sidebar_scrim_dim'),
                            child: ColoredBox(
                              color: Colors.black.withValues(
                                alpha: widget.contentScrimOpacity * t,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
                child: KeyedSubtree(
                  key: const ValueKey('kit_push_sidebar_content'),
                  child: ExcludeFocus(
                    excluding: _sidebarInTree,
                    child: widget.child,
                  ),
                ),
              ),
              // 右侧露出区域的透明手势层：在内容之上拦截误触并处理关闭。
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _anim,
                  builder: (context, _) {
                    final t = _anim.value;
                    final contentLeft = sidebarWidth * t;
                    // 拖拽中手势层必须留在树里（进度跨过 0.05 时不能把正在跟手的
                    // 识别器换掉，否则拖拽会中途取消）。
                    final interactive = t > 0.05 || _dragging;
                    return Stack(
                      children: [
                        if (interactive && contentLeft < constraints.maxWidth)
                          Positioned(
                            key: const ValueKey('kit_push_sidebar_scrim'),
                            left: contentLeft,
                            right: 0,
                            top: 0,
                            bottom: 0,
                            child: GestureDetector(
                              key: const ValueKey('kit_push_sidebar_scrim_tap'),
                              behavior: HitTestBehavior.opaque,
                              onTap: widget.closeOnContentTap
                                  ? _controller.close
                                  : null,
                              onHorizontalDragStart: (_) => _startCloseDrag(),
                              onHorizontalDragUpdate: (d) => _updateCloseDrag(
                                d.primaryDelta ?? 0,
                                sidebarWidth,
                              ),
                              onHorizontalDragEnd: (d) => _endCloseDrag(
                                d.primaryVelocity ?? 0,
                                sidebarWidth,
                              ),
                            ),
                          ),
                        if (edgeDragEnabled && (t < 0.05 || _dragging))
                          Positioned(
                            key: const ValueKey('kit_push_sidebar_edge_drag'),
                            left: 0,
                            width: widget.edgeDragWidth,
                            top: edgeTop,
                            bottom: 0,
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onHorizontalDragStart: (_) => _startOpenDrag(),
                              onHorizontalDragUpdate: (d) => _updateOpenDrag(
                                d.primaryDelta ?? 0,
                                sidebarWidth,
                              ),
                              onHorizontalDragEnd: (d) => _endOpenDrag(
                                d.primaryVelocity ?? 0,
                                sidebarWidth,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
              // 侧栏：与内容左边缘同步平移，视觉上就是侧栏推着内容走。
              AnimatedBuilder(
                animation: _anim,
                builder: (context, child) {
                  final t = _anim.value;
                  return Transform.translate(
                    offset: Offset(-sidebarWidth * (1 - t), 0),
                    child: child,
                  );
                },
                child: Offstage(
                  offstage: !_sidebarInTree,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: SizedBox(
                      width: sidebarWidth,
                      height: double.infinity,
                      child: DecoratedBox(
                        decoration: BoxDecoration(boxShadow: shadows),
                        child: GestureDetector(
                          onHorizontalDragStart: (_) => _startCloseDrag(),
                          onHorizontalDragUpdate: (d) => _updateCloseDrag(
                            d.primaryDelta ?? 0,
                            sidebarWidth,
                          ),
                          onHorizontalDragEnd: (d) => _endCloseDrag(
                            d.primaryVelocity ?? 0,
                            sidebarWidth,
                          ),
                          child: widget.sidebar,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
