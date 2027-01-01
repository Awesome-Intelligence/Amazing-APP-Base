import 'package:material_ui/material_ui.dart';

import '../../i18n/kit_strings.dart';
import '../../settings/theme_enums.dart';
import '../../theme/kit_icons.dart';
import '../../theme/kit_theme.dart';

/// 下拉选项。
@immutable
class DropdownOption<T> {
  const DropdownOption({required this.label, required this.value});

  final String label;
  final T value;
}

/// 下拉选择菜单 —— 外形等同于带外框的输入框，点开是选项列表。
///
/// M3 ExposedDropdownMenu。
///
/// 为什么不用 Flutter 的 [DropdownButtonFormField]：它的 `value` 已废弃改成
/// `initialValue`，受控组件每次外部改值都得换 key 强制重建。这里用
/// [InputDecorator] + [DropdownButton]，是**完全受控**的，行为可预期。
///
/// 选中项左侧带 Check 图标（M3 规范），选中值同时显示在框里。
class SelectDropdown<T> extends StatelessWidget {
  const SelectDropdown({
    super.key,
    required this.options,
    required this.selectedOption,
    required this.onOptionSelected,
    this.label = '',
    this.placeholder,
    this.enabled = true,
  });

  final List<DropdownOption<T>> options;
  final T? selectedOption;
  final ValueChanged<T> onOptionSelected;
  final String label;

  /// 未选中时的提示；不传走「请选择」。
  final String? placeholder;

  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final tokens = KitTheme.of(context);
    final s = KitStringsScope.of(context);
    final selected = options
        .where((o) => o.value == selectedOption)
        .firstOrNull;
    final hint = placeholder ?? s.selectPlaceholder;
    if (tokens.themeStyle == ThemeStyle.ios26) {
      // 与 themedInputDecoration 对齐：圆角走 themedControlRadius（12），三级填充色。
      final iosRadius = themedControlRadius(context, tokens.shapes.small);
      final iosBorder = OutlineInputBorder(
        borderRadius: iosRadius,
        borderSide: BorderSide.none,
      );
      final disabledFg = themedDisabledContentColor(context);
      final fg = enabled ? tokens.colorScheme.onSurface : disabledFg;
      final iconFg = enabled ? tokens.colorScheme.onSurfaceVariant : disabledFg;
      final field = Container(
        decoration: BoxDecoration(
          color: tokens.extras.surfaceVariant,
          borderRadius: iosRadius,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: InputDecorator(
            isEmpty: selected == null,
            decoration: InputDecoration(
              labelText: null,
              hintText: hint,
              hintStyle: tokens.textTheme.bodyLarge?.copyWith(
                fontWeight: accessibleFontWeight(context, FontWeight.w400),
                color: tokens.colorScheme.onSurfaceVariant,
              ),
              enabled: enabled,
              filled: false,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 6,
              ),
              border: iosBorder,
              enabledBorder: iosBorder,
              disabledBorder: iosBorder,
              focusedBorder: iosBorder,
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<T>(
                value: selected?.value,
                isExpanded: true,
                isDense: true,
                borderRadius: BorderRadius.circular(20),
                // 与 SimpleMenuButton 的 iOS 26 菜单材质一致：不透明提升面
                // （0.94 半透明会让底层文字透出来叠字，HIG Color 可读性）。
                dropdownColor: tokens.ios26Surfaces.cardBackground,
                elevation: 6,
                // hint 已由 InputDecorator 绘制，这里不再重复一份（否则未选中时叠字）。
                icon: Icon(
                  themedIcon(context, Icons.expand_more),
                  size: 20,
                  color: iconFg,
                ),
                style: tokens.textTheme.bodyLarge?.copyWith(
                  fontWeight: accessibleFontWeight(context, FontWeight.w400),
                  color: fg,
                ),
                // 收起态只显示当前值（HIG Pop-up buttons / Menus：勾选标记属于
                // 展开后的菜单项；旧实现把蓝勾也塞进收起态，像多了一个前置图标）。
                selectedItemBuilder: (_) => [
                  for (final option in options)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        option.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.textTheme.bodyLarge?.copyWith(
                          fontWeight: accessibleFontWeight(
                            context,
                            FontWeight.w400,
                          ),
                          color: fg,
                        ),
                      ),
                    ),
                ],
                items: [
                  for (final option in options)
                    DropdownMenuItem<T>(
                      value: option.value,
                      // HIG Menus：菜单行高 ≥44pt、符号在标题左侧、选中项带勾选语义。
                      child: Semantics(
                        selected: option.value == selectedOption,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 44),
                          child: Row(
                            children: [
                              // 未选中项留等宽占位，保证所有选项标题左对齐。
                              if (option.value == selectedOption)
                                Icon(
                                  themedIcon(context, Icons.check),
                                  size: 18,
                                  color: themedAccentTextColor(
                                    context,
                                    smallText: false,
                                  ),
                                )
                              else
                                const SizedBox(width: 18),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  option.label,
                                  style: tokens.textTheme.bodyLarge?.copyWith(
                                    fontWeight: accessibleFontWeight(
                                      context,
                                      FontWeight.w400,
                                    ),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
                onChanged: enabled
                    ? (value) {
                        if (value != null) onOptionSelected(value);
                      }
                    : null,
              ),
            ),
          ),
        ),
      );
      if (label.isEmpty) return field;
      return MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 6),
              child: Text(
                label,
                style: tokens.textTheme.bodySmall?.copyWith(
                  fontSize: 13,
                  color: tokens.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            field,
          ],
        ),
      );
    }

    final radius = tokens.shapes.medium;
    final border = OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(
        color: tokens.colorScheme.outline,
        width: themedStrokeWidth(context, 1),
      ),
    );

    return InputDecorator(
      // isEmpty 的语义是「还没填值」→ label 浮到上边、hint 显示在框内。
      isEmpty: selected == null,
      decoration: InputDecoration(
        labelText: label.isEmpty ? null : label,
        labelStyle: tokens.textTheme.labelMedium,
        hintText: hint,
        hintStyle: tokens.textTheme.bodyMedium?.copyWith(
          color: tokens.colorScheme.onSurfaceVariant,
        ),
        enabled: enabled,
        contentPadding: themedInsets(
          context,
          const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        ),
        border: border,
        enabledBorder: border,
        disabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: tokens.colorScheme.primary, width: 2),
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: selected?.value,
          isExpanded: true,
          isDense: true,
          borderRadius: radius,
          hint: Text(hint, style: tokens.textTheme.bodyMedium),
          icon: Icon(
            themedIcon(context, Icons.arrow_drop_down),
            color: tokens.colorScheme.onSurfaceVariant,
          ),
          items: [
            for (final option in options)
              DropdownMenuItem<T>(
                value: option.value,
                child: Row(
                  children: [
                    if (option.value == selectedOption) ...[
                      Icon(
                        themedIcon(context, Icons.check),
                        size: 20,
                        color: tokens.colorScheme.primary,
                      ),
                      SizedBox(width: themedSpace(context, 8)),
                    ],
                    Flexible(
                      child: Text(
                        option.label,
                        style: tokens.textTheme.bodyMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
          ],
          onChanged: enabled
              ? (value) {
                  if (value != null) onOptionSelected(value);
                }
              : null,
        ),
      ),
    );
  }
}
