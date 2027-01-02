import 'package:material_ui/material_ui.dart';

import '../../theme/kit_theme.dart';
import '../components/liquid_glass.dart';

/// 选区横排菜单的一项（标注提问 / 高亮 / 复制之类的通用动作）。
///
/// 文案由调用方传入（底座用 `KitStrings`，下游可用自己的 AppStrings），
/// 组件本身不写死业务词汇。
class KitSelectionMenuItem {
  const KitSelectionMenuItem({
    required this.label,
    required this.onPressed,
    this.key,
    this.enabled = true,
  });

  /// 按钮文案（单行，不换行）。
  final String label;

  /// null 或 [enabled] 为 false 时禁用（变灰、不响应点击）。
  final VoidCallback? onPressed;

  /// 便于测试/自动化定位的 Key（落在可点击按钮上）。
  final Key? key;

  final bool enabled;
}

/// 系统选字后的**小横排菜单**（iOS 选取文字样式：胶囊玻璃底 + 横排动作项）。
///
/// 设计依据（`skills/apple-design-skill`）：
/// - 属于浮在内容之上的功能层，材质用 [LiquidGlass] `regular`（HIG Materials：
///   菜单/工具栏类浮层用 regular；降低透明度/高对比度时自动回退实色）；
/// - 触控目标 ≥ 44×44pt（HIG Accessibility 默认控件尺寸；iOS 选中文字菜单
///   高度 44pt），文字 17pt（body）—— 从 [KitTheme] 的 `textTheme.bodyLarge` 取；
/// - 胶囊圆角（高度一半 = 22pt），菜单项之间用发丝分隔线；
/// - 位置复用 Flutter 的 `TextSelectionToolbar`：优先贴在选区**上方**，上方空间
///   不足自动翻到选区**下方**，水平方向自动夹在屏幕内。
///
/// 用法：放进 `SelectableText.contextMenuBuilder`：
/// ```dart
/// contextMenuBuilder: (ctx, state) => KitSelectionMenu(
///   anchors: state.contextMenuAnchors,
///   items: [
///     KitSelectionMenuItem(label: strings.annotationAskAction, onPressed: ...),
///   ],
/// )
/// ```
/// 选区拖动过程中 Flutter 会隐藏菜单；松手（选区稳定）后由系统重新显示，
/// 不需要调用方自己定时。
class KitSelectionMenu extends StatelessWidget {
  const KitSelectionMenu({
    super.key,
    required this.anchors,
    required this.items,
  });

  /// 选区锚点（`EditableTextState.contextMenuAnchors`）：
  /// `primaryAnchor` 在选区上方，`secondaryAnchor` 在选区下方。
  final TextSelectionToolbarAnchors anchors;

  /// 横排菜单项（从左到右）。
  final List<KitSelectionMenuItem> items;

  /// 菜单高度 / 单项最小触控高度（pt）。
  static const double itemExtent = 44;

  /// 单项左右内边距（pt），与 44pt 高度组成胶囊触控区。
  static const double itemHorizontalPadding = 16;

  /// 胶囊圆角（高度一半）。
  static const double pillRadius = itemExtent / 2;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return TextSelectionToolbar(
      anchorAbove: anchors.primaryAnchor,
      anchorBelow: anchors.secondaryAnchor ?? anchors.primaryAnchor,
      toolbarBuilder: (context, child) => LiquidGlass(
        borderRadius: const BorderRadius.all(Radius.circular(pillRadius)),
        padding: EdgeInsets.zero,
        shadow: true,
        child: child,
      ),
      children: [
        for (var i = 0; i < items.length; i++)
          _KitSelectionMenuButton(
            item: items[i],
            showLeadingSeparator: i > 0,
          ),
      ],
    );
  }
}

class _KitSelectionMenuButton extends StatelessWidget {
  const _KitSelectionMenuButton({
    required this.item,
    required this.showLeadingSeparator,
  });

  final KitSelectionMenuItem item;
  final bool showLeadingSeparator;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final surfaces = tokens.ios26Surfaces;
    final enabled = item.enabled && item.onPressed != null;
    // 禁用的动作留位但压暗；HIG：不要靠颜色单独表意，Semantics 同步标 enabled=false。
    final color = enabled
        ? tokens.colorScheme.onSurface
        : tokens.colorScheme.onSurface.withValues(alpha: 0.32);
    return Semantics(
      button: true,
      enabled: enabled,
      label: item.label,
      excludeSemantics: true,
      // 选区菜单挂在 Overlay 里，祖先没有 Material；用透明 Material 承载
      // InkWell 的按压态（HIG：自定义按钮必须有按压反馈）。
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
        key: item.key,
        onTap: enabled ? item.onPressed : null,
        borderRadius: BorderRadius.circular(KitSelectionMenu.pillRadius),
        child: Container(
          constraints: const BoxConstraints(
            minWidth: KitSelectionMenu.itemExtent,
            minHeight: KitSelectionMenu.itemExtent,
            maxHeight: KitSelectionMenu.itemExtent,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: KitSelectionMenu.itemHorizontalPadding,
          ),
          decoration: showLeadingSeparator
              ? BoxDecoration(
                  border: Border(
                    left: BorderSide(color: surfaces.separator, width: 0.5),
                  ),
                )
              : null,
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              item.label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.fade,
              style: tokens.textTheme.bodyLarge?.copyWith(color: color),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// 锚点横排动作菜单的控制器：`open(anchor: ...)` 在屏幕锚点附近弹出，
/// `close()` 收起。配合 [KitAnchoredMenu] 使用。
class KitAnchoredMenuController extends ChangeNotifier {
  Offset? _anchor;
  List<KitSelectionMenuItem> _items = const <KitSelectionMenuItem>[];

  /// 弹出锚点（全局坐标，通常是长按落点）；null 表示当前收起。
  Offset? get anchor => _anchor;

  /// 当前菜单项（只读）。
  List<KitSelectionMenuItem> get items => _items;

  bool get isOpen => _anchor != null && _items.isNotEmpty;

  void open({
    required Offset anchor,
    required List<KitSelectionMenuItem> items,
  }) {
    if (items.isEmpty) {
      close();
      return;
    }
    _anchor = anchor;
    _items = List<KitSelectionMenuItem>.unmodifiable(items);
    notifyListeners();
  }

  void close() {
    if (_anchor == null && _items.isEmpty) return;
    _anchor = null;
    _items = const <KitSelectionMenuItem>[];
    notifyListeners();
  }
}

/// 在任意屏幕锚点弹出的横排胶囊动作菜单（长按消息唤出操作等通用上下文动作）。
///
/// 与系统选区菜单 [KitSelectionMenu] 同一视觉：Liquid Glass regular 胶囊、
/// 44pt 触控高、项间发丝分隔、文字 17pt。区别是它不依赖 TextSelectionToolbar，
/// 而是用 [OverlayPortal] 挂在最近的 Overlay 上：
/// - 不进 Navigator 路由栈 —— 不触发 `canPop` / 页头返回钮误判；
/// - 盖一层全屏透明遮罩：点别处收起（[barrierKey]），点菜单项先收起再执行；
/// - 位置优先贴在锚点上方，上方空间不足自动翻到锚点下方，水平方向夹在安全区内；
/// - 宿主销毁时随 [OverlayPortal] 自动移除。
///
/// 用法：在页面里放一个 `KitAnchoredMenu(controller: _menu)`，长按回调里
/// `_menu.open(anchor: details.globalPosition, items: [...])`。
class KitAnchoredMenu extends StatefulWidget {
  const KitAnchoredMenu({super.key, required this.controller});

  final KitAnchoredMenuController controller;

  /// 全屏遮罩（点它收起菜单，不执行任何动作）。
  static const Key barrierKey = ValueKey('kit-anchored-menu-barrier');

  /// 菜单胶囊本体的 Key。
  static const Key menuKey = ValueKey('kit-anchored-menu');

  @override
  State<KitAnchoredMenu> createState() => _KitAnchoredMenuState();
}

class _KitAnchoredMenuState extends State<KitAnchoredMenu> {
  final OverlayPortalController _portal = OverlayPortalController();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_sync);
    if (widget.controller.isOpen) _portal.show();
  }

  @override
  void didUpdateWidget(KitAnchoredMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_sync);
      widget.controller.addListener(_sync);
      _sync();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_sync);
    super.dispose();
  }

  void _sync() {
    if (!mounted) return;
    setState(() {
      if (widget.controller.isOpen) {
        if (!_portal.isShowing) _portal.show();
      } else if (_portal.isShowing) {
        _portal.hide();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: _buildOverlay,
      child: const SizedBox.shrink(),
    );
  }

  Widget _buildOverlay(BuildContext overlayContext) {
    final anchor = widget.controller.anchor;
    final items = widget.controller.items;
    if (anchor == null || items.isEmpty) return const SizedBox.shrink();
    final media = MediaQuery.of(overlayContext);
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            key: KitAnchoredMenu.barrierKey,
            behavior: HitTestBehavior.opaque,
            onTap: widget.controller.close,
            child: const SizedBox.expand(),
          ),
        ),
        Positioned.fill(
          child: CustomSingleChildLayout(
            delegate: _KitAnchoredMenuLayoutDelegate(
              anchor: anchor,
              safeInsets: media.padding,
              viewInsets: media.viewInsets,
            ),
            child: _KitAnchoredMenuBar(
              key: KitAnchoredMenu.menuKey,
              items: [
                for (final item in items)
                  KitSelectionMenuItem(
                    key: item.key,
                    label: item.label,
                    enabled: item.enabled,
                    onPressed: item.onPressed == null
                        ? null
                        : () {
                            widget.controller.close();
                            item.onPressed!.call();
                          },
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// 横排胶囊菜单视觉本体（不依赖选区工具条）：与 [KitSelectionMenu] 同款
/// Liquid Glass 胶囊 + 44pt 项 + 发丝分隔。
class _KitAnchoredMenuBar extends StatelessWidget {
  const _KitAnchoredMenuBar({super.key, required this.items});

  final List<KitSelectionMenuItem> items;

  @override
  Widget build(BuildContext context) {
    return LiquidGlass(
      borderRadius: const BorderRadius.all(
        Radius.circular(KitSelectionMenu.pillRadius),
      ),
      padding: EdgeInsets.zero,
      shadow: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < items.length; i++)
            _KitSelectionMenuButton(
              item: items[i],
              showLeadingSeparator: i > 0,
            ),
        ],
      ),
    );
  }
}

/// 锚点菜单布局：贴在锚点上方（水平以锚点居中并夹在安全区内）；上方放不下
/// 自动翻到锚点下方；垂直方向同样夹在安全区（扣除键盘）内。
class _KitAnchoredMenuLayoutDelegate extends SingleChildLayoutDelegate {
  _KitAnchoredMenuLayoutDelegate({
    required this.anchor,
    required this.safeInsets,
    required this.viewInsets,
  });

  final Offset anchor;
  final EdgeInsets safeInsets;
  final EdgeInsets viewInsets;

  static const double _margin = 8;
  static const double _gap = 10;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final maxWidth =
        constraints.biggest.width - safeInsets.horizontal - _margin * 2;
    return BoxConstraints(
      maxWidth: maxWidth > 0 ? maxWidth : 0,
      maxHeight: constraints.biggest.height,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final minX = safeInsets.left + _margin;
    final maxX = size.width - safeInsets.right - _margin - childSize.width;
    var dx = anchor.dx - childSize.width / 2;
    dx = maxX < minX ? minX : dx.clamp(minX, maxX).toDouble();

    final topLimit = safeInsets.top + _margin;
    final bottomLimit =
        size.height -
        viewInsets.bottom -
        safeInsets.bottom -
        _margin -
        childSize.height;
    var dy = anchor.dy - _gap - childSize.height;
    if (dy < topLimit) dy = anchor.dy + _gap;
    dy = bottomLimit < topLimit
        ? topLimit
        : dy.clamp(topLimit, bottomLimit).toDouble();
    return Offset(dx, dy);
  }

  @override
  bool shouldRelayout(_KitAnchoredMenuLayoutDelegate oldDelegate) =>
      oldDelegate.anchor != anchor ||
      oldDelegate.safeInsets != safeInsets ||
      oldDelegate.viewInsets != viewInsets;
}
