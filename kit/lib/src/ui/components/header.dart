import 'package:material_ui/material_ui.dart';

import '../../theme/kit_theme.dart';

/// 页头 —— 对齐 M3 TopAppBar 规范。
///
/// 布局：`[leading1][leading2] [标题] [action1][action2][menu]`，
/// 64 高、标题居中（被左右按钮挤开时自动收字）、没有多余空行。
///
/// 状态栏内边距在组件内部处理（`SafeArea` 只吃顶部）：内容往下避开状态栏，
/// 底色仍然铺到屏幕最顶端 —— app 开了 edge-to-edge 也不会被状态栏盖住。
class Header extends StatelessWidget {
  const Header({
    super.key,
    required this.title,
    this.leading1,
    this.leading2,
    this.titleIcon,
    this.action1,
    this.action2,
    this.menu,
    this.onTitleClick,
    this.maxChars,
  });

  final String title;
  final Widget? leading1;
  final Widget? leading2;

  /// 标题前面的小图标（如清单的 emoji / 分类图标）。
  final Widget? titleIcon;
  final Widget? action1;
  final Widget? action2;

  /// 最右侧的菜单按钮（通常放 `PopupMenuButton`）。
  final Widget? menu;

  /// 给了就整块标题可点（详情页点标题重命名）。
  final VoidCallback? onTitleClick;

  /// 按「人眼看到的字数」截断标题；`null` = 不截断。
  ///
  /// 按 Unicode 码点算，emoji 算 1 个字且不会从 emoji 中间砍断。
  /// 组合 emoji（如 👨‍👩‍👧、国旗）仍算多个字 —— 要完全按视觉字数得上 BreakIterator，
  /// 标题场景用不上。
  final int? maxChars;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);

    return Container(
      // 底色先铺满（含状态栏区域），再由 SafeArea 把内容顶下来。
      color: tokens.colorScheme.surface,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 64,
          child: CustomMultiChildLayout(
            delegate: _HeaderLayoutDelegate(),
            children: [
              // 左侧组
              LayoutId(
                id: _HeaderSlot.leading,
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (leading1 != null) leading1!,
                      if (leading2 != null) leading2!,
                    ],
                  ),
                ),
              ),
              // 标题（居中，但会被左右两组挤开 —— 绝不叠在按钮上）
              LayoutId(
                id: _HeaderSlot.title,
                child: InkWell(
                  onTap: onTitleClick,
                  borderRadius: tokens.shapes.small,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (titleIcon != null) ...[
                        titleIcon!,
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Text(
                          _truncate(title, maxChars),
                          style: tokens.textTheme.titleLarge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // 右侧组
              LayoutId(
                id: _HeaderSlot.trailing,
                child: Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (action1 != null) action1!,
                      if (action2 != null) action2!,
                      if (menu != null) menu!,
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 页头排版：标题居中，但左右两组按钮各占各的位置，标题被挤开而不是被盖住。
///
/// 之前用 Stack 叠放，标题只预留固定的左右留白（96）—— 右侧按钮一多
/// （比如「额度徽章 + 升级 + 设置」）就压到标题上，标题只剩半个字。
/// 这里改成一次布局：先量左右两组，标题在剩下的空当里居中，
/// 空当不够就收字（ellipsis）。
class _HeaderLayoutDelegate extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final leading = layoutChild(
      _HeaderSlot.leading,
      BoxConstraints.loose(size),
    );
    final trailing = layoutChild(
      _HeaderSlot.trailing,
      BoxConstraints.loose(size),
    );

    final left = leading.width;
    final right = size.width - trailing.width;
    final free = (right - left).clamp(0.0, size.width);

    final title = layoutChild(
      _HeaderSlot.title,
      BoxConstraints(
        maxWidth: free,
        minHeight: size.height,
        maxHeight: size.height,
      ),
    );

    // 先按屏幕居中，再夹回左右两组之间。
    var x = (size.width - title.width) / 2;
    if (x < left) x = left;
    if (x + title.width > right) x = right - title.width;

    positionChild(_HeaderSlot.leading, Offset(0, (size.height - leading.height) / 2));
    positionChild(_HeaderSlot.title, Offset(x, (size.height - title.height) / 2));
    positionChild(
      _HeaderSlot.trailing,
      Offset(size.width - trailing.width, (size.height - trailing.height) / 2),
    );
  }

  @override
  bool shouldRelayout(covariant _HeaderLayoutDelegate oldDelegate) => false;
}

/// 页头三个位置的 id。
enum _HeaderSlot { leading, title, trailing }

String _truncate(String title, int? maxChars) {
  if (maxChars == null || maxChars <= 0) return title;
  final runes = title.runes.toList();
  if (runes.length <= maxChars) return title;
  return '${String.fromCharCodes(runes.take(maxChars))}…';
}
