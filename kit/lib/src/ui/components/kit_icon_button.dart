import 'package:material_ui/material_ui.dart';

import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';

/// 无底色（plain）图标按钮 —— 工具栏 / 页头 / 列表行尾的纯图标操作。
///
/// 与 [FilledIconButton] 的分工：Filled 是「有实心圆底的发送/主操作」；
/// 本组件是**无背景的裸图标钮**（返回、设置、附件、更多菜单等），
/// 之前下游只能散用 raw `IconButton`，各处热区 / 禁用态 / 语义不一致。
///
/// 规格（对齐 HIG Toolbars / Buttons / Accessibility）：
/// - 热区不小于 44×44pt（默认 44，可放大）；
/// - 图标走 [themedIcon]（iOS 26 自动换 SF Symbols 变体），颜色默认取主题
///   `onSurface`，禁用态走 [themedDisabledContentColor]；
/// - 始终带 `Tooltip` + `Semantics(button, enabled, label)`，读屏与悬停都有
///   [tooltip] 作为无障碍标签；
/// - 只用 `KitTheme` token，不做色板分支。
class KitIconButton extends StatelessWidget {
  const KitIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.iconSize = 22,
    this.color,
    this.minSize = 44,
    this.visualDensity,
  });

  final IconData icon;

  /// `null` 即禁用态（压暗 + 读屏 `enabled: false`）。
  final VoidCallback? onPressed;

  /// 无障碍标签 / 悬停提示（必填：纯图标按钮没有可见文字，必须可被读屏念出）。
  final String tooltip;

  final double iconSize;

  /// 图标颜色；null 用主题 `onSurface`（禁用态自动换压暗色）。
  final Color? color;

  /// 最小热区（HIG 默认 44×44pt）。
  final double minSize;

  final VisualDensity? visualDensity;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final enabled = onPressed != null;
    final foreground = color ??
        (enabled
            ? tokens.colorScheme.onSurface
            : themedDisabledContentColor(context));
    final button = IconButton(
      onPressed: onPressed,
      iconSize: iconSize,
      visualDensity: visualDensity,
      padding: EdgeInsets.all((minSize - iconSize) / 2 < 10
          ? (minSize - iconSize) / 2
          : 10),
      constraints: BoxConstraints(minWidth: minSize, minHeight: minSize),
      icon: Icon(themedIcon(context, icon), size: iconSize, color: foreground),
    );
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: tooltip,
        child: ExcludeSemantics(child: button),
      ),
    );
  }
}
