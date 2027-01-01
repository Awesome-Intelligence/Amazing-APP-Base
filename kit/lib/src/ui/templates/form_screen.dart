import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';
import '../components/header.dart';
import '../components/scroll_edge_effect.dart';

/// 表单页模板 —— 新增 / 编辑的标准套路。
///
/// 页头只有两个动作：左边关闭（不保存）、右边保存。**不放删除** ——
/// 删除是破坏性操作，塞在保存旁边最容易点错；该放页面内容区的底部。
///
/// iOS 26 分支按 HIG Toolbars：左侧用标准 Close 符号（不用文字/返回箭头混用），
/// 右侧 Save 用唯一的 prominent 强调色胶囊（`prominentLoading` 时显示活动指示器），
/// 页头不铺实色背景条，内容滚动穿过页头下缘时显示 `ScrollEdgeEffect`。
///
/// 这里只画一个 [Column]（iOS 26 为 [Stack]）。原因是非 iOS 分支的 [Header] 自己铺了底色，
/// 再套一层 Scaffold 会多出一层 Material 和一层底色，在带透明度的主题
/// （自带质感的背景）下会叠成两种颜色。外层仍建议由路由提供 Scaffold 承载
/// SnackBar 和悬浮按钮。
class KitFormScreen extends StatefulWidget {
  const KitFormScreen({
    super.key,
    required this.title,
    required this.isEditMode,
    required this.onCloseClick,
    required this.onSaveClick,
    required this.content,
    this.saveEnabled = true,
    this.saveLoading = false,
    this.titleIcon,
    this.backgroundColor,
  });

  /// 标题。传空串时按模式回落成「添加」/「编辑」。
  final String title;

  final bool isEditMode;

  /// 左上角关闭（返回，不保存）。
  final VoidCallback onCloseClick;

  final VoidCallback onSaveClick;

  /// 内容填完了才置 true。保存进行中也自动禁用。
  final bool saveEnabled;

  /// 保存中：按钮禁用，防止连点提交两次。
  final bool saveLoading;

  /// 标题前的小图标（emoji / 分类图标）。
  final Widget? titleIcon;

  /// 表单内容，通常是若干 [FormSection] + [KitFormField]。
  final Widget content;

  /// 模板底色。传 `Colors.transparent` 可以让页面透出外层的毛玻璃 / 纸纹背景
  /// （见 `VibrancyBackdrop` / `PaperTexture`）；不传用主题底色。
  final Color? backgroundColor;

  @override
  State<KitFormScreen> createState() => _KitFormScreenState();
}

class _KitFormScreenState extends State<KitFormScreen> {
  bool _scrolled = false;

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis == Axis.vertical) {
      final next = notification.metrics.pixels > 8;
      if (next != _scrolled) setState(() => _scrolled = next);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final strings = KitStringsScope.of(context);
    final headerTitle = widget.title.isNotEmpty
        ? widget.title
        : (widget.isEditMode ? strings.edit : strings.add);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;

    if (ios26) {
      final topInset = MediaQuery.paddingOf(context).top;
      final bottomInset = MediaQuery.paddingOf(context).bottom;
      return ColoredBox(
        color: widget.backgroundColor ?? tokens.extras.background,
        child: Stack(
          children: [
            Positioned.fill(
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScrollNotification,
                child: SingleChildScrollView(
                  padding: EdgeInsets.only(
                    top: topInset + 56 + 8,
                    bottom: bottomInset + 32,
                  ),
                  child: widget.content,
                ),
              ),
            ),
            Positioned(
              top: topInset + 52,
              left: 0,
              right: 0,
              child: ScrollEdgeEffect(visible: _scrolled, height: 26),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: Header(
                title: headerTitle,
                titleIcon: widget.titleIcon,
                leading1: IconButton(
                  icon: Icon(themedIcon(context, Icons.close), size: 22),
                  tooltip: strings.close,
                  onPressed: widget.onCloseClick,
                ),
                prominentLabel: strings.save,
                onProminentTap: widget.saveEnabled && !widget.saveLoading
                    ? widget.onSaveClick
                    : null,
                prominentLoading: widget.saveLoading,
              ),
            ),
          ],
        ),
      );
    }

    return ColoredBox(
      color: widget.backgroundColor ?? tokens.extras.background,
      child: Column(
        children: [
          Header(
            title: headerTitle,
            titleIcon: widget.titleIcon,
            leading1: IconButton(
              icon: Icon(themedIcon(context, Icons.arrow_back), size: 24),
              tooltip: strings.close,
              onPressed: widget.onCloseClick,
            ),
            action1: IconButton(
              icon: Icon(themedIcon(context, Icons.check), size: 24),
              tooltip: strings.save,
              onPressed: widget.saveEnabled && !widget.saveLoading
                  ? widget.onSaveClick
                  : null,
            ),
          ),
          Expanded(child: SingleChildScrollView(child: widget.content)),
        ],
      ),
    );
  }
}

/// 表单域 —— 给**非文本**控件（日期卡、色板、Chip 组）用的外置标题布局。
///
/// 名字带 `Kit` 前缀：Flutter 的 widgets 里有 `FormField<T>`（`Form` 的字段包装），
/// 两包都 import 时必撞名，且撞了之后报错只提示"imported from both"，不好定位。
///
/// 文本框和下拉框自带 M3 浮动标签，**不要**再用这个包一层，
/// 否则屏幕上会出现两个标题（外置一个、浮动一个）。
class KitFormField extends StatelessWidget {
  const KitFormField({
    super.key,
    required this.label,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  });

  final String label;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    return Padding(
      padding: themedInsets(context, padding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: tokens.textTheme.labelLarge?.copyWith(
              color: ios26
                  ? tokens.colorScheme.onSurfaceVariant
                  : tokens.colorScheme.onSurface,
            ),
          ),
          SizedBox(height: themedSpace(context, 8)),
          child,
        ],
      ),
    );
  }
}

/// 表单分组 —— 一组字段上方的小标题。
///
/// iOS 26 按 HIG 分组列表规范：13pt 次要灰小标题（不染主题强调色），
/// 字段收进圆角分组白卡（`shapes.medium`），与同风格的开关行/设置行天然对齐。
class FormSection extends StatelessWidget {
  const FormSection({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final ios26 = tokens.themeStyle == ThemeStyle.ios26;
    if (ios26) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 22, 28, 8),
            child: Text(
              title,
              style: tokens.textTheme.bodySmall?.copyWith(
                // 与 SettingsSectionHeader / GallerySection 统一为 Footnote 常规字重。
                fontWeight: accessibleFontWeight(context, FontWeight.w400),
                color: tokens.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            elevation: 0,
            color: tokens.colorScheme.surface,
            shape: RoundedRectangleBorder(borderRadius: tokens.shapes.medium),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: themedInsets(
            context,
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          child: Text(
            title,
            style: tokens.textTheme.titleSmall?.copyWith(
              color: tokens.colorScheme.primary,
            ),
          ),
        ),
        ...children,
      ],
    );
  }
}
