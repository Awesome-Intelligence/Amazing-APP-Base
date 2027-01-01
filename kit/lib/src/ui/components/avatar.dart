import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../settings/theme_enums.dart' show ThemeStyle;
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import '../../theme/motion.dart';
import '../../theme/theme_tokens.dart';

/// 用户头像圆 —— 有图显示图，没有就退回首字母。
///
/// 「我」相关页面（我的资料 / 我的 / 抽屉头部）共用同一套渲染。
/// 用 [Image.network] 加载，加载失败退回字母 —— 头像 URL 过期是很常见的情况，
/// 不能让整块空白。
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.avatar,
    required this.name,
    this.size = 48,
    this.initialStyle,
  });

  /// 头像地址；null 或空串 → 首字母。
  final String? avatar;

  final String name;
  final double size;

  /// 首字母的排版；不传按尺寸挑一档。
  final TextStyle? initialStyle;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final url = avatar;
    final hasImage = url != null && url.trim().isNotEmpty;
    // 首字母底色固定为 primary 蓝，文字必须用 onPrimary（白）而不是主题默认的
    // onSurface（深色模式下黑字压蓝底对比度极差）；字号按头像直径比例缩放。
    final base = size >= 64
        ? tokens.textTheme.headlineSmall
        : tokens.textTheme.titleMedium;
    final style = (initialStyle ?? base)?.copyWith(
      color: initialStyle?.color ?? tokens.colorScheme.onPrimary,
      fontSize: size * 0.40,
    );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tokens.colorScheme.primary,
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: hasImage
          ? Image.network(
              url,
              width: size,
              height: size,
              fit: BoxFit.cover,
              semanticLabel: name,
              errorBuilder: (_, __, ___) => _initial(style, tokens),
            )
          : _initial(style, tokens),
    );
  }

  Widget _initial(TextStyle? style, ThemeTokens tokens) {
    // characters 而不是 name[0]：名字以 emoji 开头时按码元取会切出半个字符。
    final ch = name.characters.isEmpty ? '?' : name.characters.first;
    return Text(ch, style: style, textAlign: TextAlign.center);
  }
}

/// 联系人。
@immutable
class ContactItem {
  const ContactItem({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.subtitle,
  });

  final String id;
  final String name;
  final String? avatarUrl;
  final String? subtitle;
}

/// 联系人头像堆叠。
///
/// 两种形态：
/// - **紧凑**（默认）：数量 ≤ [maxVisible] 时横排不重叠；超出时重叠 1/3，
///   最右挂一个「+N」，点它展开。
/// - **展开**：横排全部显示，点头像选中（露出删除按钮），再点取消。
///
/// 点击整块也会在两种形态间切换 —— 但只有超量时才可点，否则点了个寂寞。
///

class AvatarStack extends StatefulWidget {
  const AvatarStack({
    super.key,
    required this.contacts,
    required this.onContactClick,
    this.onRemoveContact,
    this.maxVisible = 4,
    this.avatarSize = 40,
  });

  final List<ContactItem> contacts;
  final ValueChanged<ContactItem> onContactClick;
  final ValueChanged<ContactItem>? onRemoveContact;

  /// 紧凑态最多露几个。
  final int maxVisible;

  final double avatarSize;

  @override
  State<AvatarStack> createState() => _AvatarStackState();
}

class _AvatarStackState extends State<AvatarStack> {
  bool _expanded = false;
  String? _selectedId;

  @override
  void didUpdateWidget(AvatarStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 联系人被删到不超量时，还停在展开态就没意义了 —— 自动收起来。
    if (_expanded && widget.contacts.length <= widget.maxVisible) {
      _expanded = false;
      _selectedId = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = KitStringsScope.of(context);
    final contacts = widget.contacts;
    if (contacts.isEmpty) return const SizedBox.shrink();

    final overflow = contacts.length > widget.maxVisible;
    final expanded = _expanded && overflow;
    final tokens = KitTheme.of(context);
    // 重叠 25%（旧实现 2/3 重叠把首字母盖成残字）。收起态叠放头像加一圈
    // 卡片底色描边，让相邻圆有清晰边界（HIG Layout：不能遮住可读内容）。
    final step = widget.avatarSize * 0.75;
    final ringColor = tokens.themeStyle == ThemeStyle.ios26
        ? tokens.ios26Surfaces.cardBackground
        : tokens.colorScheme.surface;

    final Widget content;
    if (expanded) {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final c in contacts)
            _AvatarItem(
              contact: c,
              size: widget.avatarSize,
              selected: _selectedId == c.id,
              showRemove: _selectedId == c.id && widget.onRemoveContact != null,
              onTap: () {
                setState(() => _selectedId = _selectedId == c.id ? null : c.id);
                widget.onContactClick(c);
              },
              onRemove: widget.onRemoveContact == null
                  ? null
                  : () {
                      widget.onRemoveContact!(c);
                      setState(() => _selectedId = null);
                    },
            ),
        ],
      );
    } else if (!overflow) {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final c in contacts)
            _AvatarItem(
              contact: c,
              size: widget.avatarSize,
              onTap: () => widget.onContactClick(c),
            ),
        ],
      );
    } else {
      final visible = contacts.take(widget.maxVisible).toList();
      final hidden = contacts.length - widget.maxVisible;
      final width = widget.avatarSize + step * (visible.length - 1) + step;

      content = SizedBox(
        height: widget.avatarSize,
        width: width,
        child: Stack(
          // 触控目标比圆大 8，最右那个会超出计算宽度 —— 不裁掉。
          clipBehavior: Clip.none,
          children: [
            for (var i = 0; i < visible.length; i++)
              Positioned(
                left: i * step,
                child: _AvatarItem(
                  contact: visible[i],
                  size: widget.avatarSize,
                  ringColor: ringColor,
                  onTap: () => widget.onContactClick(visible[i]),
                ),
              ),
            Positioned(
              left: visible.length * step,
              child: _OverflowBadge(
                count: hidden,
                size: widget.avatarSize,
                ringColor: ringColor,
                onTap: () => setState(() => _expanded = true),
              ),
            ),
          ],
        ),
      );
    }

    return Semantics(
      container: true,
      button: overflow,
      label: overflow
          ? s.showMoreContacts(contacts.length - widget.maxVisible)
          : null,
      child: GestureDetector(
        // 只在收起态挂整块展开手势；展开态点头像只走头像自身回调，不整组收起。
        onTap: overflow && !expanded
            ? () => setState(() => _expanded = true)
            : null,
        behavior: HitTestBehavior.opaque,
        child: AnimatedSize(
          duration: ios26MotionDuration(
            context,
            Ios26Motion.standard,
            fallback: const Duration(milliseconds: 250),
          ),
          curve: motionCurve(context, Curves.easeOutCubic),
          alignment: Alignment.centerLeft,
          child: content,
        ),
      ),
    );
  }
}

/// 单个头像（含可选的删除角标）。外框比圆大 8，凑够 48 的触控目标。
class _AvatarItem extends StatelessWidget {
  const _AvatarItem({
    required this.contact,
    required this.size,
    required this.onTap,
    this.onRemove,
    this.selected = false,
    this.showRemove = false,
    this.ringColor,
  });

  final ContactItem contact;
  final double size;
  final VoidCallback onTap;
  final VoidCallback? onRemove;
  final bool selected;
  final bool showRemove;

  /// 叠放收起态的底色描边色（null 不描边）。
  final Color? ringColor;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final s = KitStringsScope.of(context);
    // 删除角标是缩放类动画：只允许变色的风格与禁动画时直接到位。
    final reduced = !motionAllowsTransform(context);

    // 手势包在外层热区容器上（HIG 至少 44×44pt），不再只包住内部视觉圆。
    final hitExtent = (size + 8).clamp(44.0, double.infinity);
    return SizedBox(
      width: hitExtent,
      height: hitExtent,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Semantics(
              label: s.avatarDescription(contact.name),
              button: true,
              excludeSemantics: true,
              onTap: onTap,
              child: GestureDetector(
                onTap: onTap,
                behavior: HitTestBehavior.opaque,
                child: Center(
                  child: Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      color: tokens.colorScheme.primaryContainer,
                      shape: BoxShape.circle,
                      border: ringColor == null
                          ? null
                          : Border.all(color: ringColor!, width: 2),
                    ),
                    clipBehavior: Clip.antiAlias,
                    alignment: Alignment.center,
                    child: _face(tokens),
                  ),
                ),
              ),
            ),
          ),
          if (onRemove != null)
            Positioned(
              right: -8,
              top: -8,
              child: AnimatedScale(
                scale: showRemove ? 1 : 0,
                duration: reduced
                    ? Duration.zero
                    : ios26MotionDuration(
                        context,
                        Ios26Motion.quick,
                        fallback: const Duration(milliseconds: 150),
                      ),
                curve: ios26Spring(
                  context,
                  Curves.easeOutCubic,
                  spring: Ios26Motion.interactive,
                ),
                child: IgnorePointer(
                  ignoring: !showRemove,
                  child: Semantics(
                    label: s.remove,
                    button: true,
                    excludeSemantics: true,
                    onTap: onRemove,
                    child: GestureDetector(
                      onTap: onRemove,
                      behavior: HitTestBehavior.opaque,
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Align(
                          alignment: Alignment.topRight,
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: tokens.colorScheme.errorContainer,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: tokens.colorScheme.surface,
                                width: 1.5,
                              ),
                            ),
                            child: Icon(
                              themedIcon(context, Icons.close),
                              size: 12,
                              color: tokens.colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _face(ThemeTokens tokens) {
    final url = contact.avatarUrl;
    if (url != null && url.trim().isNotEmpty) {
      return Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        semanticLabel: contact.name,
        errorBuilder: (_, __, ___) => _initial(tokens),
      );
    }
    return _initial(tokens);
  }

  Widget _initial(ThemeTokens tokens) {
    final ch = contact.name.characters.isEmpty
        ? '?'
        : contact.name.characters.first;
    return Text(
      ch,
      style: tokens.textTheme.titleMedium?.copyWith(
        color: tokens.colorScheme.onPrimaryContainer,
      ),
    );
  }
}

/// 超量时的「+N」圆。
class _OverflowBadge extends StatelessWidget {
  const _OverflowBadge({
    required this.count,
    required this.size,
    required this.onTap,
    this.ringColor,
  });

  final int count;
  final double size;
  final VoidCallback onTap;
  final Color? ringColor;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final s = KitStringsScope.of(context);

    final hitExtent = (size + 8).clamp(44.0, double.infinity);
    return SizedBox(
      width: hitExtent,
      height: hitExtent,
      child: Center(
        child: Semantics(
          label: s.showMoreContacts(count),
          button: true,
          excludeSemantics: true,
          onTap: onTap,
          child: GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: SizedBox.expand(
              child: Center(
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    color: tokens.colorScheme.secondaryContainer,
                    shape: BoxShape.circle,
                    border: Border.all(
                      // 描边用卡片底色，让「+N」从被盖住的头像里跳出来。
                      color: ringColor ?? tokens.extras.background,
                      width: 2,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '+$count',
                    style: tokens.textTheme.labelMedium?.copyWith(
                      color: tokens.colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 展开形态的横向滚动卡片列表（备选布局）。
///
/// 和 [AvatarStack] 的展开态不同：这里是「头像 + 名字 + 删除」的横向滚动条，
/// 适合横向空间充足（平板 / 宽屏）的场景。
class ExpandedAvatarRow extends StatelessWidget {
  const ExpandedAvatarRow({
    super.key,
    required this.contacts,
    required this.onContactClick,
    this.onRemoveContact,
    this.avatarSize = 40,
  });

  final List<ContactItem> contacts;
  final ValueChanged<ContactItem> onContactClick;
  final ValueChanged<ContactItem>? onRemoveContact;
  final double avatarSize;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final s = KitStringsScope.of(context);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final c in contacts) ...[
            Material(
              color: tokens.extras.surfaceVariant,
              borderRadius: tokens.shapes.medium,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onContactClick(c),
                highlightColor: tokens.themeStyle == ThemeStyle.ios26
                    ? ios26PressHighlightColor(context)
                    : null,
                splashColor: tokens.themeStyle == ThemeStyle.ios26
                    ? Colors.transparent
                    : null,
                child: Padding(
                  padding: themedInsets(context, const EdgeInsets.all(8)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        label: s.avatarDescription(c.name),
                        child: Container(
                          width: avatarSize,
                          height: avatarSize,
                          decoration: BoxDecoration(
                            color: tokens.colorScheme.primaryContainer,
                            shape: BoxShape.circle,
                          ),
                          clipBehavior: Clip.antiAlias,
                          alignment: Alignment.center,
                          child: Text(
                            c.name.characters.isEmpty
                                ? '?'
                                : c.name.characters.first,
                            style: tokens.textTheme.titleMedium?.copyWith(
                              color: tokens.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: themedSpace(context, 8)),
                      Text(
                        c.name,
                        style: tokens.textTheme.bodyMedium?.copyWith(
                          color: tokens.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (onRemoveContact != null) ...[
                        SizedBox(width: themedSpace(context, 8)),
                        Semantics(
                          label: s.remove,
                          button: true,
                          excludeSemantics: true,
                          onTap: () => onRemoveContact!(c),
                          child: GestureDetector(
                            onTap: () => onRemoveContact!(c),
                            behavior: HitTestBehavior.opaque,
                            child: SizedBox(
                              width: 44,
                              height: 44,
                              child: Center(
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: tokens.colorScheme.errorContainer,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    themedIcon(context, Icons.close),
                                    size: 16,
                                    color: tokens.colorScheme.onErrorContainer,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(width: themedSpace(context, 12)),
          ],
        ],
      ),
    );
  }
}
