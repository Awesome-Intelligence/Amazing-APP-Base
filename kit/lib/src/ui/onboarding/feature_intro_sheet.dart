import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';

/// sheet 里的一条功能介绍：**图标组 + 粗体小标题 + 灰色说明**。
///
/// 照 iOS 自带 App（提醒事项 / 备忘录）首次打开那张欢迎页排版：
/// 左边一组彩色小图标，右边两行文字（标题加粗、说明灰色），左对齐。
///
/// [icons] 给 1 个显示单图标，2 个并排，3 个及以上排成 2 列网格 ——
/// 系统那类页面常把 4 个小图标凑成一组，所以这里按数量自适应。
/// [tintColor] 为空时取主题 primary；彩色图标由 app 给，底座不硬编码。
class FeatureIntroItem {
  const FeatureIntroItem({
    required this.icons,
    required this.title,
    required this.description,
    this.tintColor,
  });

  /// 这条功能的图标（1~4 个）。数量决定排布，见类注释。
  final List<IconData> icons;

  /// 粗体小标题，例如「快速创建提醒」。
  final String title;

  /// 灰色说明，一到两句，别写成段落。
  final String description;

  /// 图标组颜色。空则取主题 primary。
  final Color? tintColor;
}

/// iOS 系统应用风格的**功能介绍 sheet**。
///
/// 跟 [OnboardingFlow]（全屏分页）的区别，也是选用哪种的判断：
/// - 全屏引导：首次启动、必须读完几页、要跳过和圆点 → `OnboardingFlow`
/// - 本组件：进主界面后弹一张欢迎页，扫一遍点「继续」就走 → 本组件
///
/// 排版照 iOS 提醒事项首次打开那张：左对齐大标题 + 纵向功能列表
/// （图标组 / 粗体标题 / 灰色说明）+ 底部通栏胶囊「继续」。没有跳过、没有圆点。
/// 只管展示与弹起，什么时候弹、看没看过、关闭写盘全由调用方的 Gate 决定。
///
/// 主题 token 化（底色 surface、圆角走 token、按钮走 colorScheme），
/// 按钮文案走 [KitStrings.onboardingContinue]，中英双语。
class FeatureIntroSheet extends StatelessWidget {
  const FeatureIntroSheet({
    super.key,
    required this.title,
    required this.items,
    required this.onDone,
    this.appIcon,
  });

  /// 标题上方的 App 图标（可选）。照 iOS「密码」App 欢迎页：一行居中的
  /// 圆角图标（常是 app 自己的启动图）。传任意 Widget，底座只管居中与间距；
  /// 不传就没有这一行，提醒事项那种「无图标」欢迎页直接用。
  final Widget? appIcon;

  /// 顶部大标题，例如「欢迎使用待办助手」。
  final String title;

  /// 功能列表，一般 3~5 条。多于屏幕高度时纵向滚动，按钮始终钉在底部。
  final List<FeatureIntroItem> items;

  /// 点「继续」时回调；[show] 会在回调后自动关闭 sheet。
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final s = KitStringsScope.of(context);
    final align = themedTextAlign(context, TextAlign.start);
    final cross = themedCrossAxisAlignment(context, CrossAxisAlignment.start);

    return SafeArea(
      top: false,
      child: Padding(
        padding: themedInsets(
          context,
          const EdgeInsets.fromLTRB(24, 28, 24, 20),
        ),
        child: Column(
          crossAxisAlignment: cross,
          children: [
            if (appIcon != null) ...[
              Center(child: appIcon),
              SizedBox(height: themedSpace(context, 28)),
            ],
            Text(
              title,
              style: tokens.themeStyle == ThemeStyle.ios26
                  ? tokens.textTheme.displayMedium?.copyWith(
                      fontWeight: accessibleFontWeight(context, FontWeight.w700),
                    )
                  : tokens.textTheme.headlineSmall?.copyWith(
                      fontWeight: accessibleFontWeight(context, FontWeight.w700),
                    ),
              textAlign: align,
            ),
            SizedBox(height: themedSpace(context, 28)),
            Expanded(
              // 条目多 / 屏幕矮时滚动，别把底部按钮顶出屏幕。
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: cross,
                  children: [
                    for (final item in items)
                      _FeatureRow(item: item, cross: cross, align: align),
                  ],
                ),
              ),
            ),
            SizedBox(height: themedSpace(context, 16)),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: onDone,
                style: FilledButton.styleFrom(
                  // iOS 系统按钮是胶囊，不用 M3 的 medium 圆角矩形。
                  shape: const StadiumBorder(),
                  textStyle: tokens.textTheme.titleMedium?.copyWith(
                    fontWeight: accessibleFontWeight(context, FontWeight.w600),
                  ),
                ),
                child: Text(s.onboardingContinue),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 弹起这张 sheet。future 在关闭（按钮 / 下滑 / 点遮罩）后才完成。
  ///
  /// [onDone] 在点「继续」时调用，**调用后自动关闭 sheet**；下滑/点遮罩
  /// 不走它但也会关闭。两条路径 future 都会完成，调用方统一在 future
  /// 之后处理「看过写盘」，不必在两个回调里各写一遍。
  ///
  /// 用 `isScrollControlled` + 92% 屏高模拟 iOS 的 large detent：
  /// 顶部留一点主界面透出，内容从顶部圆角往下排，按钮钉在底部。
  static Future<void> show(
    BuildContext context, {
    required String title,
    required List<FeatureIntroItem> items,
    Widget? appIcon,
    VoidCallback? onDone,
  }) {
    final tokens = KitTheme.of(context);
    final height = MediaQuery.sizeOf(context).height * 0.92;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // 截图里没有 grabber 小横条，大 detent 直接从顶部圆角开始。
      showDragHandle: false,
      backgroundColor: tokens.colorScheme.surface,
      elevation: 0,
      constraints: BoxConstraints(maxHeight: height),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(tokens.themeStyle == ThemeStyle.ios26 ? 32 : 28),
        ),
      ),
      builder: (sheetContext) => SizedBox(
        height: height,
        child: FeatureIntroSheet(
          title: title,
          items: items,
          appIcon: appIcon,
          onDone: () {
            onDone?.call();
            Navigator.of(sheetContext).pop();
          },
        ),
      ),
    );
  }
}

/// iOS 26 引入页的单条功能行（17pt 半粗标题 + 15pt 次级说明）。
class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.item,
    required this.cross,
    required this.align,
  });

  final FeatureIntroItem item;
  final CrossAxisAlignment cross;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    return Padding(
      padding: themedInsets(context, const EdgeInsets.only(bottom: 24)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _FeatureIconGroup(item: item),
          SizedBox(width: themedSpace(context, 16)),
          Expanded(
            child: Column(
              crossAxisAlignment: cross,
              children: [
                Text(
                  item.title,
                  style: ios26
                      ? tokens.textTheme.bodyLarge?.copyWith(
                          fontWeight: accessibleFontWeight(context, FontWeight.w600),
                          color: tokens.colorScheme.onSurface,
                        )
                      : tokens.textTheme.titleMedium?.copyWith(
                          fontWeight: accessibleFontWeight(context, FontWeight.w700),
                        ),
                  textAlign: align,
                ),
                SizedBox(height: themedSpace(context, 6)),
                Text(
                  item.description,
                  style: tokens.textTheme.bodyMedium?.copyWith(
                    color: tokens.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: align,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureIconGroup extends StatelessWidget {
  const _FeatureIconGroup({required this.item});

  final FeatureIntroItem item;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final color = item.tintColor ?? tokens.colorScheme.primary;
    final icons = item.icons;
    const box = 44.0;

    Widget one(IconData icon, double size) =>
        Icon(themedIcon(context, icon), size: size, color: color);

    if (icons.isEmpty) return const SizedBox(width: box, height: box);
    if (icons.length == 1) {
      return SizedBox(width: box, height: box, child: one(icons.first, box));
    }
    if (icons.length == 2) {
      return SizedBox(
        width: box,
        height: box,
        child: Row(
          children: [for (final icon in icons) Expanded(child: one(icon, 22))],
        ),
      );
    }
    // 3 个及以上：2 列网格，最多取 4 个（再多调用方自己收敛）。
    return SizedBox(
      width: box,
      height: box,
      child: GridView.count(
        crossAxisCount: 2,
        physics: const NeverScrollableScrollPhysics(),
        children: [for (final icon in icons.take(4)) one(icon, 22)],
      ),
    );
  }
}
