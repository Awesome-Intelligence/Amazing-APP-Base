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

    // HIG「Toggles」：iOS 开关在辅助功能里应暴露为开关（toggled），而不是普通
    // button；同时 excludeSemantics 时外层必须自带 onTap，否则读屏双击无法切换。
    return Semantics(
      button: ios26 ? null : true,
      toggled: isChecked,
      excludeSemantics: ios26,
      label: subtitle == null ? title : '$title, $subtitle',
      onTap: () => onCheckedChange(!isChecked),
      child: InkWell(
        onTap: () => onCheckedChange(!isChecked),
        highlightColor: ios26 ? ios26PressHighlightColor(context) : null,
        splashColor: ios26 ? Colors.transparent : null,
        child: ConstrainedBox(
          // iOS 27 系统设置页实测行距 52pt（与 AppSettingsRow 一致）。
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
                  SizedBox(width: themedSpace(context, ios26 ? 14 : 16)),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        style: tokens.textTheme.bodyLarge?.copyWith(
                          fontWeight: ios26
                              ? accessibleFontWeight(context, FontWeight.w400)
                              : null,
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

/// iOS 原生比例开关：51×31 胶囊轨道（关闭态 `rgba(120,120,128,0.16/0.32)`、开启态系统绿）
/// + 27×27 白圆钮带投影，整行点击由外层 `InkWell` 负责。
///
/// 规范（2026-12-29 复核）：静止态是标准开关外观（不常驻玻璃）；仅在按住交互的
/// 瞬间旋钮呈玻璃质感（半透白渐变 + 高光描边 + 轻微放大），松手即回落。
class _Ios26SwitchVisual extends StatefulWidget {
  const _Ios26SwitchVisual({required this.isChecked});

  final bool isChecked;

  @override
  State<_Ios26SwitchVisual> createState() => _Ios26SwitchVisualState();
}

class _Ios26SwitchVisualState extends State<_Ios26SwitchVisual> {
  bool _pressed = false;

  void _setPressed(bool v) {
    if (_pressed == v || !mounted) return;
    setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final hc = ios26HighContrastOf(context);
    final trackColor = widget.isChecked
        ? (hc
              ? Ios26Colors.successAccent(
                  isDark: tokens.isDark,
                  highContrast: true,
                )
              : (tokens.isDark
                    ? Ios26Colors.greenDark
                    : Ios26Colors.greenLight))
        : (tokens.isDark
              ? Ios26Colors.switchTrackOffDark
              : Ios26Colors.switchTrackOffLight);
    final duration = ios26MotionDuration(
      context,
      Ios26Motion.standard,
      fallback: const Duration(milliseconds: 260),
    );
    final curve = motionCurve(context, Curves.easeOutCubic);
    final track = AnimatedContainer(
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
        // 旋钮是纯位移，iOS 26 用 Apple spring(bounce 0.15) 的轻快弹性；
        // 轨道颜色继续走单调 smooth 曲线，避免过冲导致颜色插值越界。
        curve: ios26Spring(context, curve, spring: Ios26Motion.snappy),
        alignment: widget.isChecked
            ? Alignment.centerRight
            : Alignment.centerLeft,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          scale: _pressed ? 1.06 : 1.0,
          child: Container(
            margin: const EdgeInsets.all(2),
            width: 27,
            height: 27,
            decoration: _pressed
                ? BoxDecoration(
                    shape: BoxShape.circle,
                    // 交互瞬间的玻璃旋钮：半透白渐变 + 高光描边 + 柔投影。
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withValues(alpha: 0.96),
                        Colors.white.withValues(alpha: 0.72),
                      ],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.65),
                      width: 0.75,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 5,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  )
                : BoxDecoration(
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
      ),
    );
    // 只在按住开关本体时触发玻璃旋钮；整行点击仍由外层 InkWell 负责。
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: ExcludeSemantics(child: track),
    );
  }
}
