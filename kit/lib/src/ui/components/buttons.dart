import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart' show ThemeStyle;
import '../../theme/kit_shapes.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import 'liquid_glass.dart';

/// 主按钮 —— M3 实心按钮。高度 48，圆角走主题的 medium 桶。
///
/// hover/press 只叠 state layer，不做位移 ——
/// 这是 M3 的规矩，也是 Swiss 规范「不位移、不缩放」的要求。
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.enabled = true,
    this.expand = false,
  });

  final String text;
  final VoidCallback? onPressed;
  final bool enabled;

  /// 撑满父宽度（表单底部主操作常用）。
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    if (tokens.themeStyle == ThemeStyle.ios26) {
      // iOS 26 `.glassProminent`：平坦鲜亮的系统蓝玻璃胶囊（无白色塑料水亮层、
      // 无厚白圈、无灰投影板），禁用态是系统灰填充 + 灰字。
      final on = enabled && onPressed != null;
      return SizedBox(
        width: expand ? double.infinity : null,
        child: ConstrainedBox(
          // 最小 50pt；Dynamic Type 放大时随文字长高，避免裁切。
          constraints: const BoxConstraints(minHeight: 50),
          child: LiquidGlass(
            borderRadius: KitShapes.pill,
            tint: on ? tokens.colorScheme.primary : null,
            tintOpacity: on
                ? (tokens.isDark ? 0.84 : 0.88)
                : (tokens.isDark ? 0.22 : 0.38),
            blurSigma: 22,
            enabled: on,
            padding: themedInsets(
              context,
              const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            onTap: on ? onPressed : null,
            child: Text(
              text,
              style: tokens.textTheme.labelLarge?.copyWith(
                fontSize: 17,
                fontWeight: accessibleFontWeight(context, FontWeight.w600),
                color: on
                    ? tokens.colorScheme.onPrimary
                    : tokens.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }
    final button = SizedBox(
      height: 48,
      child: FilledButton(
        onPressed: enabled ? onPressed : null,
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: themedControlRadius(context, tokens.shapes.medium),
          ),
          padding: themedInsets(
            context,
            const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          ),
          textStyle: tokens.textTheme.labelLarge,
          disabledForegroundColor: themedDisabledContentColor(context),
        ),
        child: Text(text),
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// 次级按钮 —— M3 FilledTonal。高度 48。
///
/// Swiss 规范要求次级按钮是「白底黑字黑边」而不是色调色块 —— 只用黑白原色。
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.enabled = true,
    this.icon,
    this.expand = false,
  });

  final String text;
  final VoidCallback? onPressed;
  final bool enabled;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    if (tokens.themeStyle == ThemeStyle.ios26) {
      // iOS 26 `.glass` 次级胶囊：半透磨砂玻璃 + 镜面折射边 + 柔环境投影浮在白卡上，黑字 w500。
      final on = enabled && onPressed != null;
      return SizedBox(
        width: expand ? double.infinity : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: LiquidGlass(
            borderRadius: KitShapes.pill,
            tintOpacity: tokens.isDark ? 0.24 : 0.36,
            blurSigma: 24,
            shadow: false,
            enabled: on,
            onTap: on ? onPressed : null,
            padding: themedInsets(
              context,
              const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            child: Row(
              mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(
                    themedIcon(context, icon!),
                    size: 18,
                    color: on
                        ? tokens.colorScheme.onSurface
                        : tokens.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    text,
                    style: tokens.textTheme.labelLarge?.copyWith(
                      fontSize: 17,
                      fontWeight: accessibleFontWeight(
                        context,
                        FontWeight.w500,
                      ),
                      color: on
                          ? tokens.colorScheme.onSurface
                          : tokens.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final swiss = tokens.themeStyle == ThemeStyle.swiss;
    final radius = themedControlRadius(context, tokens.shapes.medium);

    final button = SizedBox(
      height: 48,
      child: FilledButton.tonal(
        onPressed: enabled ? onPressed : null,
        style:
            FilledButton.styleFrom(
              shape: RoundedRectangleBorder(borderRadius: radius),
              backgroundColor: swiss ? tokens.extras.background : null,
              foregroundColor: swiss ? tokens.colorScheme.onSurface : null,
              padding: themedInsets(
                context,
                const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              textStyle: tokens.textTheme.labelLarge,
              disabledForegroundColor: themedDisabledContentColor(context),
            ).copyWith(
              side: swiss
                  ? WidgetStatePropertyAll(
                      BorderSide(color: tokens.colorScheme.onSurface, width: 1),
                    )
                  : null,
            ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(themedIcon(context, icon!), size: 18),
              SizedBox(width: themedSpace(context, 8)),
            ],
            Text(text),
          ],
        ),
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// 小号次级按钮 —— M3 Outlined 文字按钮，卡片内操作用。
///
/// 工具审批卡的三个动作就是它。
class SmallSecondaryButton extends StatelessWidget {
  const SmallSecondaryButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.enabled = true,
  });

  final String text;
  final VoidCallback? onPressed;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    if (tokens.themeStyle == ThemeStyle.ios26) {
      // 小按钮属于内容层动作（审批卡/表单行），按 HIG 不用玻璃，改用 systemFill 胶囊；
      // 同时保住 HIG 要求的 44×44pt 触控热区（之前只有 36pt，极易误触）。
      final on = enabled && onPressed != null;
      final scheme = tokens.colorScheme;
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 64),
        child: Material(
          color: on
              ? scheme.onSurface.withValues(alpha: tokens.isDark ? 0.14 : 0.07)
              : tokens.extras.surfaceVariant,
          borderRadius: KitShapes.pill,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: on ? onPressed : null,
            borderRadius: KitShapes.pill,
            highlightColor: ios26PressHighlightColor(context),
            splashColor: Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Align(
                alignment: Alignment.center,
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: tokens.textTheme.bodyMedium?.copyWith(
                    fontSize: 15,
                    fontWeight: accessibleFontWeight(
                      context,
                      FontWeight.w500,
                    ),
                    color: on
                        ? scheme.onSurface
                        : themedDisabledContentColor(context),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return OutlinedButton(
      onPressed: enabled ? onPressed : null,
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: themedControlRadius(context, tokens.shapes.medium),
        ),
        padding: themedInsets(
          context,
          const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
        textStyle: tokens.textTheme.labelLarge,
        disabledForegroundColor: themedDisabledContentColor(context),
      ),
      child: Text(text),
    );
  }
}

/// 实心图标按钮 —— 40×40 的圆形色块，主色底 + onPrimary 图标。
///
/// 名字叫 Filled 就是有底色：之前这按钮只有个光图标（白底上等于没画），
/// 发送按钮这种主操作更需要一个能被一眼看到的圆点。
/// 要「无背景」的装饰图标，直接用 `IconButton`。
class FilledIconButton extends StatelessWidget {
  const FilledIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.enabled = true,
  });

  final IconData icon;
  final VoidCallback? onPressed;

  /// 语义标签（读屏用）。装饰性图标可留空。
  final String? tooltip;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    if (tokens.themeStyle == ThemeStyle.ios26) {
      // iOS 26 浮动主按钮：液态玻璃圆球（如 Safari 新建 / 备忘录撰写）。
      final on = enabled && onPressed != null;
      final ball = LiquidGlass(
        borderRadius: BorderRadius.circular(999),
        tint: on ? tokens.colorScheme.primary : null,
        tintOpacity: on
            ? (tokens.isDark ? 0.84 : 0.88)
            : (tokens.isDark ? 0.22 : 0.36),
        blurSigma: 24,
        enabled: on,
        semanticLabel: tooltip,
        onTap: on ? onPressed : null,
        child: SizedBox(
          width: _ios26IconBubbleSize(context, iconSize: 22),
          height: _ios26IconBubbleSize(context, iconSize: 22),
          child: Icon(
            themedIcon(context, icon),
            size: 22,
            color: on
                ? tokens.colorScheme.onPrimary
                : themedDisabledContentColor(context),
          ),
        ),
      );
      return tooltip == null ? ball : Tooltip(message: tooltip!, child: ball);
    }
    final background = enabled
        ? tokens.colorScheme.primary
        : tokens.colorScheme.onSurface.withValues(alpha: 0.12);
    final foreground = enabled
        ? tokens.colorScheme.onPrimary
        : tokens.colorScheme.onSurface.withValues(alpha: 0.38);

    final button = Material(
      color: background,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onPressed : null,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(themedIcon(context, icon), size: 22, color: foreground),
        ),
      ),
    );

    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

/// 文字按钮 —— M3 TextButton，表单里的次级操作（「更多字段」展开等）。
class TextActionButton extends StatelessWidget {
  const TextActionButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.enabled = true,
    this.icon,
  });

  final String text;
  final VoidCallback? onPressed;
  final bool enabled;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    if (tokens.themeStyle == ThemeStyle.ios26) {
      // iOS 26 文字动作：小号字用加深蓝保证 ≥4.5:1 对比度，触控热区 ≥44×44pt。
      return TextButton(
        onPressed: enabled ? onPressed : null,
        style: TextButton.styleFrom(
          foregroundColor: themedAccentTextColor(context, smallText: true),
          disabledForegroundColor: themedDisabledContentColor(context),
          minimumSize: const Size(44, 44),
          tapTargetSize: MaterialTapTargetSize.padded,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          textStyle: tokens.textTheme.bodyMedium?.copyWith(
            fontSize: 15,
            fontWeight: accessibleFontWeight(context, FontWeight.w400),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(themedIcon(context, icon!), size: 16),
              SizedBox(width: themedSpace(context, 4)),
            ],
            Text(text),
          ],
        ),
      );
    }
    return TextButton(
      onPressed: enabled ? onPressed : null,
      style: TextButton.styleFrom(
        textStyle: tokens.textTheme.labelLarge,
        disabledForegroundColor: themedDisabledContentColor(context),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(themedIcon(context, icon!), size: 18),
            SizedBox(width: themedSpace(context, 6)),
          ],
          Text(text),
        ],
      ),
    );
  }
}

/// iOS 26 图标圆钮尺寸：最小 50pt，随 Dynamic Type 放大并留 8pt 内边距。
double _ios26IconBubbleSize(BuildContext context, {required double iconSize}) {
  final scaled = MediaQuery.textScalerOf(context).scale(iconSize);
  return scaled + 16 > 50 ? scaled + 16 : 50;
}

/// 浮动主操作按钮（悬浮在内容之上的功能层）。
///
/// iOS 26 用 Liquid Glass 胶囊/圆球（prominent 系统蓝染色 + 镜面折射边 + 环境投影），
/// 而非哑光实色贴纸；其余主题保持原 M3 `FloatingActionButton` 外观不变。
/// [label] 非空为扩展胶囊，为空为圆形主按钮（最小 56×56，随 Dynamic Type 放大）。
class KitFloatingActionButton extends StatelessWidget {
  const KitFloatingActionButton({
    super.key,
    required this.onPressed,
    this.icon,
    this.label,
    this.tooltip,
  });

  final VoidCallback? onPressed;
  final IconData? icon;
  final String? label;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final hasLabel = label != null && label!.isNotEmpty;
    if (tokens.themeStyle != ThemeStyle.ios26) {
      if (hasLabel) {
        return FloatingActionButton.extended(
          onPressed: onPressed,
          icon: icon == null ? null : Icon(themedIcon(context, icon!)),
          label: Text(label!),
        );
      }
      return FloatingActionButton(
        onPressed: onPressed,
        tooltip: tooltip,
        child: Icon(themedIcon(context, icon ?? Icons.add)),
      );
    }
    final on = onPressed != null;
    final fg = on
        ? tokens.colorScheme.onPrimary
        : tokens.colorScheme.onSurfaceVariant;
    final iconWidget = Icon(
      themedIcon(context, icon ?? Icons.add),
      size: 22,
      color: fg,
    );
    final Widget child;
    if (hasLabel) {
      child = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                iconWidget,
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label!,
                    maxLines: 1,
                    style: tokens.textTheme.labelLarge?.copyWith(
                      fontSize: 17,
                      fontWeight: accessibleFontWeight(
                        context,
                        FontWeight.w600,
                      ),
                      color: fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } else {
      final scaled = MediaQuery.textScalerOf(context).scale(22);
      final box = scaled + 16 > 56 ? scaled + 16 : 56.0;
      child = SizedBox(
        width: box,
        height: box,
        child: Center(child: iconWidget),
      );
    }
    final glass = LiquidGlass(
      borderRadius: KitShapes.pill,
      tint: on ? tokens.colorScheme.primary : null,
      tintOpacity: on
          ? (tokens.isDark ? 0.84 : 0.88)
          : (tokens.isDark ? 0.22 : 0.36),
      blurSigma: 24,
      shadow: true,
      enabled: on,
      onTap: onPressed,
      semanticLabel: tooltip ?? label,
      child: child,
    );
    final labelText = tooltip ?? label;
    return labelText == null
        ? glass
        : Tooltip(message: labelText, child: glass);
  }
}
