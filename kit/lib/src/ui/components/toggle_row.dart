import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart';
import '../../theme/ios26_colors.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import '../../theme/motion.dart';
import 'settings_rows.dart';

/// M3 开关行：整行可点，开关只负责显示状态。
///
/// [icon] / [subtitle] 可选 —— 传了就是「图标 + 标题 + 说明」的整行，
/// 不传就是纯标题 + 开关。
///
/// `Switch(onChanged: null)` 会画成禁用色，所以这里把开关自己的 onChanged
/// 也接上同一个回调 ——
/// 视觉上仍是「整行一个开关」，点开关本体和点行尾之外的地方效果一致。
class ToggleRow extends StatelessWidget {
  const ToggleRow({
    super.key,
    required this.title,
    required this.isChecked,
    required this.onCheckedChange,
    this.icon,
    this.subtitle,
  });

  final String title;
  final bool isChecked;
  final ValueChanged<bool> onCheckedChange;
  final IconData? icon;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;

    return Semantics(
      button: true,
      toggled: isChecked,
      excludeSemantics: ios26,
      label: subtitle == null ? title : '$title, $subtitle',
      child: InkWell(
        onTap: () => onCheckedChange(!isChecked),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: ios26 ? 52 : 56),
          child: Padding(
            padding: themedInsets(
              context,
              EdgeInsets.symmetric(horizontal: 16, vertical: ios26 ? 9 : 8),
            ),
            child: Row(
              children: [
                if (icon != null) ...[
                  if (ios26)
                    AppSettingsIcon(
                      icon: icon!,
                      contentColor: tokens.colorScheme.onSurfaceVariant,
                    )
                  else
                    Icon(
                      themedIcon(context, icon!),
                      size: 24,
                      color: tokens.colorScheme.onSurfaceVariant,
                    ),
                  SizedBox(width: themedSpace(context, ios26 ? 12 : 16)),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        style: tokens.textTheme.bodyLarge?.copyWith(
                          fontWeight: ios26 ? FontWeight.w400 : null,
                          color: tokens.colorScheme.onSurface,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: tokens.textTheme.bodySmall?.copyWith(
                            color: tokens.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(width: themedSpace(context, 16)),
                if (ios26)
                  ExcludeSemantics(
                    child: _Ios26SwitchVisual(isChecked: isChecked),
                  )
                else
                  Switch(value: isChecked, onChanged: onCheckedChange),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// iOS 原生比例开关：51×31 胶囊轨道（关闭态 `rgba(120,120,128,0.16)`、开启态系统绿）
/// + 27×27 白圆钮带投影，整行点击由外层 `InkWell` 负责。
class _Ios26SwitchVisual extends StatelessWidget {
  const _Ios26SwitchVisual({required this.isChecked});

  final bool isChecked;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final trackColor = isChecked
        ? (tokens.isDark ? Ios26Colors.greenDark : Ios26Colors.greenLight)
        : (tokens.isDark ? Ios26Colors.fillDark : Ios26Colors.fillLight);
    final duration = motionDuration(context, const Duration(milliseconds: 260));
    final curve = motionCurve(context, Curves.easeOutCubic);
    return AnimatedContainer(
      duration: duration,
      curve: curve,
      width: 51,
      height: 31,
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(15.5),
      ),
      child: AnimatedAlign(
        duration: duration,
        curve: curve,
        alignment: isChecked ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.all(2),
          width: 27,
          height: 27,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.20),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 1,
                offset: const Offset(0, 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
