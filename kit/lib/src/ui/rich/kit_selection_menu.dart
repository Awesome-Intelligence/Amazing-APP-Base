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
