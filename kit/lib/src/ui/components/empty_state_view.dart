import 'package:material_ui/material_ui.dart';

import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import '../../theme/kit_symbols.dart';
import 'buttons.dart';

/// 空状态组件（图标 + 标题 + 副标题 + 行动）—— iOS 26 引导层级版。
///
/// 和 [EmptyState]（整页原生控件式，只有小图标 + 紧凑文案）的分工：
/// - [EmptyStateView] 用于「整页还没有内容」的引导场景：一枚放在中性圆底里的
///   SF 语义图标（[symbol]，其它主题回落 [icon] 或 symbol 的 Material 兜底）、
///   Title 2 级标题、Body 级副标题、主操作胶囊（最多一个）与可选次级文字操作，
///   限宽居中，避免大面积留白没有视觉锚点；
/// - 分组卡里的一行提示仍用 `EmptyHintRow`，不要塞这个组件。
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.title,
    this.symbol,
    this.icon,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.maxWidth = 360,
    this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
  }) : assert(
         symbol != null || icon != null,
         'EmptyStateView 需要 symbol 或 icon 之一作为视觉锚点',
       );

  /// 底座语义图标（推荐；iOS 26 自动走 SF Symbols）。
  final KitSymbol? symbol;

  /// 自定义图标（非语义图标集时兜底，所有主题走 `themedIcon`）。
  final IconData? icon;

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  /// 文案最大宽度（iPad / 桌面不拉成一整行）。
  final double maxWidth;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final scheme = tokens.colorScheme;
    final Widget glyph = symbol != null
        ? KitIcon(
            symbol!,
            size: KitIconSize.extraLarge,
            color: scheme.onSurfaceVariant,
          )
        : Icon(
            themedIcon(context, icon!),
            size: KitIconSize.extraLarge.points,
            color: scheme.onSurfaceVariant,
          );
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: themedInsets(context, padding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 64,
                  height: 64,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: tokens.ios26Surfaces.fill,
                    shape: BoxShape.circle,
                  ),
                  child: glyph,
                ),
              ),
              SizedBox(height: themedSpace(context, 16)),
              Text(
                title,
                textAlign: TextAlign.center,
                style: tokens.textTheme.titleLarge?.copyWith(
                  fontWeight: accessibleFontWeight(context, FontWeight.w600),
                  color: scheme.onSurface,
                ),
              ),
              if (subtitle != null) ...[
                SizedBox(height: themedSpace(context, 6)),
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: tokens.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (actionLabel != null && onAction != null) ...[
                SizedBox(height: themedSpace(context, 20)),
                PrimaryButton(text: actionLabel!, onPressed: onAction),
              ],
              if (secondaryActionLabel != null && onSecondaryAction != null) ...[
                SizedBox(height: themedSpace(context, 6)),
                TextActionButton(
                  text: secondaryActionLabel!,
                  onPressed: onSecondaryAction!,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
