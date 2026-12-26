import 'package:material_ui/material_ui.dart';

import '../../theme/ios26_colors.dart';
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
    final red = tokens.isDark
        ? Ios26Colors.redTextDark
        : Ios26Colors.redTextLight;
    // 官方 HIG alert-ios 图：卡片 #F4F4F7 上放略深一档的浅灰胶囊，清晰可辨而不发黑。
    final neutralCapsuleColor = tokens.isDark
        ? const Color(0xFF3A3A3E)
        : const Color(0xFFE5E5EA);
    final labelStyle = tokens.textTheme.bodyLarge?.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w500,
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
                  color: destructive ? red : Colors.white,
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
    final scheme = KitTheme.of(context).colorScheme;
    // 官方 alert 按钮是平坦实心胶囊；用 Material + InkWell 保证按压态与 button 语义。
    return Material(
      color: color,
      borderRadius: const BorderRadius.all(Radius.circular(999)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: const BorderRadius.all(Radius.circular(999)),
        highlightColor: prominent
            ? Colors.white.withValues(alpha: 0.18)
            : scheme.primary.withValues(alpha: 0.10),
        child: SizedBox(
          height: 48,
          width: double.infinity,
          child: Center(child: child),
        ),
      ),
    );
  }
}
