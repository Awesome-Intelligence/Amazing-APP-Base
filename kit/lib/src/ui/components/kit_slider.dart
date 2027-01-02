import 'package:material_ui/material_ui.dart';

/// 滑块（底座封装 Material `Slider`）。
///
/// 下游 app 一律经这里用滑块，不直接引 Material 原语（LAYER-GUARD R5 的合规
/// 出口）。外观沿用底座主题的 `SliderTheme`（iOS 26：10pt 圆角轨 + 28pt 白色
/// 圆钮，主色已走 `primary`），不新造样式；透传值、范围、分档与回调。
class KitSlider extends StatelessWidget {
  const KitSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0.0,
    this.max = 1.0,
    this.divisions,
    this.onChangeStart,
    this.onChangeEnd,
    this.semanticLabel,
    this.semanticValueFormatter,
    this.enabled = true,
  }) : assert(min <= max),
       assert(divisions == null || divisions > 0),
       assert(value >= min && value <= max);

  /// 当前值（须落在 [min, max] 内）。
  final double value;

  /// 拖动中 / 点击轨道的值回调；null 或 [enabled] 为 false 时禁用。
  final ValueChanged<double>? onChanged;

  final double min;

  final double max;

  /// 分档数（每档 `(max - min) / divisions`）；null 为连续。
  final int? divisions;

  final ValueChanged<double>? onChangeStart;

  final ValueChanged<double>? onChangeEnd;

  /// 读屏标签（例如「播放进度」）；null 不额外加。
  final String? semanticLabel;

  /// 读屏念出的当前值文本（如「第 3 / 16 句，预计已播 0:52，共 4:49」）。
  final String Function(double value)? semanticValueFormatter;

  /// false 时强制禁用（不触发任何回调、压暗走主题禁用态）。
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final active = enabled && onChanged != null;
    final slider = Slider(
      value: value,
      min: min,
      max: max,
      divisions: divisions,
      onChanged: active ? onChanged : null,
      onChangeStart: active ? onChangeStart : null,
      onChangeEnd: active ? onChangeEnd : null,
      semanticFormatterCallback: active ? semanticValueFormatter : null,
    );
    final label = semanticLabel;
    if (label == null || label.isEmpty) return slider;
    return Semantics(label: label, child: slider);
  }
}
