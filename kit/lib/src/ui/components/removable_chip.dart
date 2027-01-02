import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';

/// 可移除的内容芯片：前置图标 + 单行标签 + 尾部删除钮。
///
/// 用于「当前生效的附件 / 筛选条件 / 引用」这类可一键移除的上下文标签
///（Material 原生 `InputChip` 的底座替代：颜色 / 圆角 / 热区走 `KitTheme`，
/// 主题切换与 iOS 26 观感一致，下游不再直接用 Material `InputChip`）。
///
/// - 整颗胶囊最小高 44pt（HIG 默认触控尺寸）；删除钮 44×44 热区；
/// - [onDeleted] 为 null 时删除钮禁用（压暗 + 读屏 `enabled: false`），
///   用于流式生成中禁止移除；
/// - [deleteTooltip] 必填：删除钮只有图标，必须可被读屏念出。
class KitRemovableChip extends StatelessWidget {
  const KitRemovableChip({
    super.key,
    required this.label,
    required this.deleteTooltip,
    required this.onDeleted,
    this.leadingIcon,
    this.deleteKey,
    this.deleteIcon = Icons.close,
  });

  final String label;

  /// 删除钮的无障碍标签 / 悬停提示。
  final String deleteTooltip;

  /// null = 禁用删除（生成中 / 只读态）。
  final VoidCallback? onDeleted;

  final IconData? leadingIcon;

  /// 删除钮的 key（测试 / 自动化定位）。
  final Key? deleteKey;

  final IconData deleteIcon;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final scheme = tokens.colorScheme;
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final background = ios26
        ? tokens.ios26Surfaces.fill
        : tokens.extras.surfaceVariant;
    final radius = themedPill(context);
    return Material(
      color: background,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(width: themedSpace(context, 10)),
            if (leadingIcon != null) ...[
              Icon(
                themedIcon(context, leadingIcon!),
                size: 16,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tokens.textTheme.bodySmall?.copyWith(
                  fontSize: 14,
                  color: scheme.onSurface,
                ),
              ),
            ),
            Tooltip(
              message: deleteTooltip,
              child: Semantics(
                button: true,
                enabled: onDeleted != null,
                label: deleteTooltip,
                child: ExcludeSemantics(
                  child: InkWell(
                    key: deleteKey,
                    onTap: onDeleted,
                    customBorder: const CircleBorder(),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(
                        themedIcon(context, deleteIcon),
                        size: 16,
                        color: onDeleted == null
                            ? themedDisabledContentColor(context)
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
