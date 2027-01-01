import 'package:material_ui/material_ui.dart';

import '../../theme/kit_theme.dart';
import '../settings/settings_screen.dart';

/// 字段行范式（详情 / 信息展示用）：
/// - 名称（label）用次级色 `onSurfaceVariant`，值（value）用正常色 `onSurface`；
/// - 标题只做分组（见 [FieldGroup] 的 `title`，复用 `SettingsSectionHeader`），不承载值；
/// - 同语义字段全 App 用同一组件、同一标签/取值口径（例如主题风格统一走
///   `KitStrings.themeStyleName`、界面语言统一走 `KitStrings.languageName`）；
/// - 大字号（Dynamic Type 放大）时改上下排：名称在上、值在下，避免横向挤压截断。
class FieldRow extends StatelessWidget {
  const FieldRow({super.key, required this.label, required this.value});

  /// 字段名称（次级色）。
  final String label;

  /// 字段值（正常色）。
  final String value;

  /// 文字放大到约 1.375× 以上时横排会挤，改上下排（与 `StatsCard` 同一阈值口径）。
  static bool _stacksAt(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(16) > 22;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final labelStyle = tokens.textTheme.bodyMedium?.copyWith(
      color: tokens.colorScheme.onSurfaceVariant,
    );
    final valueStyle = tokens.textTheme.bodyMedium?.copyWith(
      color: tokens.colorScheme.onSurface,
    );
    final stacked = _stacksAt(context);

    final content = stacked
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: labelStyle),
              SizedBox(height: themedSpace(context, 2)),
              Text(value, style: valueStyle),
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(label, style: labelStyle)),
              SizedBox(width: themedSpace(context, 12)),
              Flexible(
                // Align 把列撑满并靠右：Row 里裸 Text 会按自然宽度紧贴左侧，
                // textAlign.end 不生效，值会停在卡片中间而不是右缘。
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  // 宽度撑满自己的那一半（把文字推到右缘），高度只取文字高度，
                  // 不要在 Row 里纵向铺满被居中。
                  heightFactor: 1,
                  child: Text(
                    value,
                    style: valueStyle,
                    textAlign: TextAlign.end,
                  ),
                ),
              ),
            ],
          );

    return Semantics(
      container: true,
      label: '$label: $value',
      excludeSemantics: true,
      child: Padding(
        padding: themedInsets(
          context,
          const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        ),
        child: content,
      ),
    );
  }
}

/// 字段分组：分组标题只做分组（不显示值），下面是一张分组卡承载 [FieldRow]。
class FieldGroup extends StatelessWidget {
  const FieldGroup({super.key, this.title, required this.children});

  /// 分组标题。只分组，不承载任何值；null 时不画标题。
  final String? title;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (title != null) SettingsSectionHeader(title: title!),
      SettingsCard(children: children),
    ],
  );
}
