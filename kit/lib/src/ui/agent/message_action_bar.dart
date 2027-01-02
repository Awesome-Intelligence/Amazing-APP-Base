import 'package:material_ui/material_ui.dart';

import '../../settings/theme_enums.dart' show ThemeStyle;
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';

/// 消息操作行的一项（复制 / 重新生成 / 朗读 / 编辑提问之类的通用动作）。
///
/// 文案与回调全由调用方传入：底座组件不写死业务词汇（下游用
/// `KitStrings` / 自己的 `AppStrings` 传本地化标签）。
class KitMessageAction {
  const KitMessageAction({
    required this.id,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.enabled = true,
    this.visible = true,
    this.active = false,
    this.key,
  });

  /// 动作标识（测试 / 调用方区分动作，如 `copy` / `regenerate` / `speak`）。
  final String id;

  /// 无障碍标签 / 长按提示（同时是读屏念出的名字）。
  final String label;

  /// 图标（按主题风格经 [themedIcon] 取变体）。
  final IconData icon;

  /// 点击回调；null 或 [enabled] 为 false 时禁用变灰、不响应。
  final VoidCallback? onPressed;

  final bool enabled;

  /// 为 false 时不占位（不同状态的回答可显隐不同动作）。
  final bool visible;

  /// 激活态（如正在朗读 / 已复制）：图标换强调色并带浅底圆点，
  /// 不仅靠颜色表意 —— 读屏同步标 `selected`，图标本身由调用方换成停止 / 对勾。
  final bool active;

  /// 落在可点击按钮上的 Key（便于测试 / 自动化定位）。
  final Key? key;
}

/// 通用消息操作行：一排小图标按钮，用于已完成回答（复制 / 重新生成 / 朗读）
/// 或用户提问（编辑）下方。
///
/// 设计依据（`skills/apple-design-skill`）：
/// - 每个动作的触控热区 ≥ 44×44pt（HIG Accessibility 默认控件尺寸 /
///   HIG Buttons），图标 18pt 在 44pt 圆里居中，按钮之间不额外加边框；
/// - 图标走 `themedIcon`（iOS 26 为 SF Symbols 字形），颜色只用
///   `KitTheme` token（常态 `onSurfaceVariant`、激活 `primary`、禁用走
///   `themedDisabledContentColor`），不写死颜色；
/// - 每个按钮带 `Semantics(button, label, enabled, selected)` + `Tooltip`，
///   读屏能念出动作名；禁用态留位变灰并标 enabled=false（HIG：不要只靠颜色）；
/// - 按压反馈走主题（iOS 26 用 `ios26PressHighlightColor`，其它主题默认涟漪）。
///
/// **反馈态尺寸统一（不跳动）**：整行高度恒为 [tapTarget]（44pt）；每个按钮
/// 无论常态 / 激活态（复制成功对勾、朗读播放/停止）都占同一 44×44 槽位，
/// 状态切换只换图标与颜色（激活态只在按钮内部叠浅底圆，不撑大按钮），
/// 行高与相邻元素位置不变。[status] 短暂状态文案（已复制 / 正在朗读…）挂在
/// 按钮右侧的行内槽位，不改行高、不影响按钮位置——反馈出现/消失不引起消息
/// 列表上下跳。
///
/// 纯图标行、不抢内容；流式生成中的消息由调用方不渲染本组件。
class KitMessageActionBar extends StatelessWidget {
  const KitMessageActionBar({
    super.key,
    required this.actions,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.status,
    this.statusKey,
  });

  /// 动作列表（按顺序；`visible == false` 的不渲染）。
  final List<KitMessageAction> actions;

  final MainAxisAlignment mainAxisAlignment;

  /// 短暂状态文案（如「已复制」「正在朗读…」）：null / 空串不显示。
  /// 固定在按钮右侧的行内槽位，不改变行高与按钮位置。
  final String? status;

  /// 状态文案的 Key（便于测试定位）。
  final Key? statusKey;

  /// 单按钮热区边长（pt）。
  static const double tapTarget = 44;

  /// 图标字号（pt）。
  static const double iconSize = 18;

  /// 状态文案最大宽度（pt）：超出淡出，不换行撑高行高。
  static const double statusMaxWidth = 120;

  @override
  Widget build(BuildContext context) {
    final visible = actions.where((a) => a.visible).toList(growable: false);
    final caption = status?.trim() ?? '';
    final hasStatus = caption.isNotEmpty;
    if (visible.isEmpty && !hasStatus) return const SizedBox.shrink();
    final tokens = KitTheme.of(context);
    return SizedBox(
      height: tapTarget,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: mainAxisAlignment,
        children: [
          for (final action in visible) _KitMessageActionButton(action: action),
          if (hasStatus)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 2, end: 6),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: statusMaxWidth),
                child: Text(
                  caption,
                  key: statusKey,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.fade,
                  style: tokens.textTheme.labelSmall?.copyWith(
                    color: tokens.colorScheme.primary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _KitMessageActionButton extends StatelessWidget {
  const _KitMessageActionButton({required this.action});

  final KitMessageAction action;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    final enabled = action.enabled && action.onPressed != null;
    final scheme = tokens.colorScheme;
    final color = !enabled
        ? themedDisabledContentColor(context)
        : action.active
        ? scheme.primary
        : scheme.onSurfaceVariant;
    final background = action.active && enabled
        ? scheme.primary.withValues(alpha: tokens.isDark ? 0.22 : 0.10)
        : Colors.transparent;

    final button = Material(
      type: MaterialType.transparency,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: action.key,
        onTap: enabled ? action.onPressed : null,
        customBorder: const CircleBorder(),
        highlightColor: ios26 ? ios26PressHighlightColor(context) : null,
        child: Container(
          width: KitMessageActionBar.tapTarget,
          height: KitMessageActionBar.tapTarget,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            shape: BoxShape.circle,
          ),
          child: Icon(
            themedIcon(context, action.icon),
            size: KitMessageActionBar.iconSize,
            color: color,
          ),
        ),
      ),
    );

    Widget wrapped = Semantics(
      button: true,
      enabled: enabled,
      selected: action.active,
      label: action.label,
      excludeSemantics: true,
      child: button,
    );
    if (action.label.isNotEmpty) {
      wrapped = Tooltip(message: action.label, child: wrapped);
    }
    return wrapped;
  }
}
