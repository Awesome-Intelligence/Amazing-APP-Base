import 'package:material_ui/material_ui.dart';

import '../../theme/kit_theme.dart';

/// iOS 26 弹窗底部按钮组（按 HIG `alert-ios` / `buttons-roles-alert` 官方样式）：
/// - 并排两颗等宽高胶囊：取消 = 浅灰底黑字胶囊，主确认 = 蓝底白字胶囊；
/// - 破坏性按钮（删除等）按 HIG `destructive` role：浅灰底 + 系统红文字，而不是一大块红底。
class Ios26AlertButtonBar extends StatelessWidget {
  const Ios26AlertButtonBar({
    required this.cancelText,
    required this.confirmText,
    required this.onCancel,
    required this.onConfirm,
    this.destructive = false,
    super.key,
  });

  final String cancelText;
  final String confirmText;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    // 破坏性文字与中性胶囊由 token 层按四态解析（浅/深 × 默认/增强对比度），≥4.5:1。
    final red = tokens.ios26Chrome.statusError;
    final neutralCapsuleColor = tokens.ios26Chrome.neutralCapsule;
    final labelStyle = tokens.textTheme.bodyLarge?.copyWith(
      fontSize: 16,
      fontWeight: accessibleFontWeight(context, FontWeight.w500),
      height: 20 / 16,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      child: Row(
        children: [
          Expanded(
            child: _AlertCapsule(
              color: neutralCapsuleColor,
              onTap: onCancel,
              child: Text(
                cancelText,
                style: labelStyle?.copyWith(
                  color: tokens.colorScheme.onSurface,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _AlertCapsule(
              color: destructive
                  ? neutralCapsuleColor
                  : tokens.colorScheme.primary,
              prominent: !destructive,
              onTap: onConfirm,
              child: Text(
                confirmText,
                style: labelStyle?.copyWith(
                  color: destructive ? red : tokens.colorScheme.onPrimary,
                  // HIG：默认按钮加粗；destructive 不作默认，不加粗。
                  fontWeight: accessibleFontWeight(
                    context,
                    destructive ? FontWeight.w500 : FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AlertCapsule extends StatelessWidget {
  const _AlertCapsule({
    required this.color,
    required this.onTap,
    required this.child,
    this.prominent = false,
  });

  final Color color;
  final VoidCallback onTap;
  final Widget child;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    // 官方 alert 按钮是平坦实心胶囊；用 Material + InkWell 保证按压态与 button 语义。
    return Material(
      color: color,
      borderRadius: const BorderRadius.all(Radius.circular(999)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: const BorderRadius.all(Radius.circular(999)),
        // iOS 26.4「减少明亮效果」下收敛主按钮按压闪亮，且用系统按压高亮取代水波纹。
        highlightColor: ios26PressHighlightColor(context, prominent: prominent),
        splashColor: Colors.transparent,
        child: SizedBox(
          height: 48,
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(
              // 长语言文案（如英文/日文按钮名）宁可等比缩小也不折行撑爆胶囊。
              child: FittedBox(fit: BoxFit.scaleDown, child: child),
            ),
          ),
        ),
      ),
    );
  }
}
