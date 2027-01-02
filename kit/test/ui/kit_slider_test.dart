import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    bool dark = false,
  }) async {
    final tokens = tokensFor(ThemeStyle.ios26, dark);
    await tester.pumpWidget(
      MaterialApp(
        theme: kitThemeData(tokens),
        home: KitTheme(
          tokens: tokens,
          child: KitStringsScope(
            strings: KitStrings.forLanguage(AppLanguage.chinese),
            child: Scaffold(body: Center(child: child)),
          ),
        ),
      ),
    );
  }

  testWidgets('KitSlider：透传值/范围/分档，拖动结束回调拿得到值', (tester) async {
    var value = 1.0;
    final ended = <double>[];
    await pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => SizedBox(
          width: 280,
          child: KitSlider(
            key: const ValueKey('slider'),
            value: value,
            min: 0,
            max: 3,
            divisions: 3,
            onChanged: (v) => setState(() => value = v),
            onChangeEnd: ended.add,
            semanticLabel: '播放进度',
          ),
        ),
      ),
    );
    final slider = tester.widget<Slider>(find.byType(Slider));
    expect(slider.value, 1.0);
    expect(slider.min, 0);
    expect(slider.max, 3);
    expect(slider.divisions, 3);
    expect(find.bySemanticsLabel('播放进度'), findsOneWidget);

    await tester.drag(find.byType(Slider), const Offset(120, 0));
    await tester.pumpAndSettle();
    expect(value, greaterThan(1.0));
    expect(ended, hasLength(1));
    expect(ended.single, value);
  });

  testWidgets('KitSlider：onChanged 为 null 或 enabled=false 时禁用、不触发回调', (
    tester,
  ) async {
    var calls = 0;
    await pump(
      tester,
      KitSlider(
        key: const ValueKey('disabled-by-flag'),
        value: 0.5,
        onChanged: (_) => calls++,
        enabled: false,
      ),
    );
    var slider = tester.widget<Slider>(find.byType(Slider));
    expect(slider.onChanged, isNull);
    expect(slider.onChangeEnd, isNull);
    await tester.drag(find.byType(Slider), const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(calls, 0);

    await pump(
      tester,
      const KitSlider(
        key: ValueKey('disabled-by-null'),
        value: 0.5,
        onChanged: null,
      ),
    );
    slider = tester.widget<Slider>(find.byType(Slider));
    expect(slider.onChanged, isNull);
  });

  testWidgets('KitSlider：深色主题同样走底座 SliderTheme（圆钮/轨道有主题样式）', (tester) async {
    await pump(
      tester,
      KitSlider(
        key: const ValueKey('dark'),
        value: 2,
        min: 0,
        max: 4,
        divisions: 4,
        // ignore: avoid_types_on_closure_parameters
        onChanged: (double _) {},
        semanticValueFormatter: (v) => '第 ${v.round() + 1} 句',
      ),
      dark: true,
    );
    final theme = Theme.of(tester.element(find.byType(Slider)));
    expect(theme.sliderTheme.thumbShape, isNot(isA<RoundSliderThumbShape>()));
    expect(theme.sliderTheme.trackHeight, 10);
  });
}
