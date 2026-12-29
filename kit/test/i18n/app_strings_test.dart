import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart';
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 应用自有文案机制：抽象类约定 + AppStringsScope 泛型注入 + KitAppShell 接线。
abstract class _DemoStrings extends AppStrings {
  const _DemoStrings();
  String get hello;

  static const _DemoStrings chinese = _ZhDemoStrings();
  static const _DemoStrings english = _EnDemoStrings();
  static const _DemoStrings traditionalChinese = _HantDemoStrings();
  static const _DemoStrings japanese = _JaDemoStrings();

  static _DemoStrings forLanguage(AppLanguage language) => switch (language) {
    AppLanguage.english => english,
    AppLanguage.traditionalChinese => traditionalChinese,
    AppLanguage.japanese => japanese,
    AppLanguage.system || AppLanguage.chinese => chinese,
  };
}

class _ZhDemoStrings extends _DemoStrings {
  const _ZhDemoStrings();
  @override
  String get hello => '你好';
}

/// 繁中继承简中，只覆盖差异。
class _HantDemoStrings extends _ZhDemoStrings {
  const _HantDemoStrings();
  @override
  String get hello => '你好嗎';
}

class _EnDemoStrings extends _DemoStrings {
  const _EnDemoStrings();
  @override
  String get hello => 'Hello';
}

class _JaDemoStrings extends _DemoStrings {
  const _JaDemoStrings();
  @override
  String get hello => 'こんにちは';
}

class _OtherStrings extends AppStrings {
  const _OtherStrings();
}

void main() {
  test('forLanguage 四种语言齐全；繁中继承简中只覆盖差异', () {
    expect(_DemoStrings.forLanguage(AppLanguage.chinese).hello, '你好');
    expect(
      _DemoStrings.forLanguage(AppLanguage.traditionalChinese).hello,
      '你好嗎',
    );
    expect(_DemoStrings.forLanguage(AppLanguage.english).hello, 'Hello');
    expect(_DemoStrings.forLanguage(AppLanguage.japanese).hello, 'こんにちは');
    expect(_DemoStrings.forLanguage(AppLanguage.system).hello, '你好');
  });

  testWidgets('AppStringsScope.of<T> 收窄读取；missing / 类型不对给可读错误', (tester) async {
    final strings = _DemoStrings.forLanguage(AppLanguage.english);
    await tester.pumpWidget(
      AppStringsScope(
        strings: strings,
        child: const MaterialApp(home: SizedBox()),
      ),
    );
    final context = tester.element(find.byType(SizedBox));
    expect(AppStringsScope.of<_DemoStrings>(context).hello, 'Hello');
    expect(AppStringsScope.maybeOf<_DemoStrings>(context)?.hello, 'Hello');
    expect(AppStringsScope.maybeOf<_OtherStrings>(context), isNull);

    expect(
      () => AppStringsScope.of<_OtherStrings>(context),
      throwsA(
        isA<FlutterError>().having(
          (e) => e.toString(),
          'message',
          contains('找不到应用文案作用域'),
        ),
      ),
    );
  });

  testWidgets('KitAppShell 按生效语言注入 AppStringsScope，语言切换跟着变', (tester) async {
    Widget app(AppLanguage language) => KitAppShell(
      settings: AppSettings(language: language),
      appStrings: _DemoStrings.forLanguage,
      home: Builder(
        builder: (context) =>
            Text(AppStringsScope.of<_DemoStrings>(context).hello),
      ),
    );

    await tester.pumpWidget(app(AppLanguage.english));
    expect(find.text('Hello'), findsOneWidget);

    await tester.pumpWidget(app(AppLanguage.japanese));
    expect(find.text('こんにちは'), findsOneWidget);
  });

  testWidgets('KitAppShell 不传 appStrings 时行为不变（不注入作用域）', (tester) async {
    await tester.pumpWidget(
      KitAppShell(
        settings: const AppSettings(language: AppLanguage.english),
        home: Builder(builder: (context) => Text('ok')),
      ),
    );
    final context = tester.element(find.text('ok'));
    expect(AppStringsScope.maybeOf<_DemoStrings>(context), isNull);
  });
}
