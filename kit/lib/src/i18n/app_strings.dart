import 'package:flutter/widgets.dart';

/// 应用自有文案的抽象基类约定（ADR-0009 补记：类继承方案不只服务底座文案）。
///
/// 底座 `KitStrings` 只管通用组件自己那几十条；下游 app 自己的页面文案按**同一套**
/// 「抽象类 + 每门语言一个 const 子类」写，但**独立一个类族**，不必实现 `KitStrings`
/// 的几百条成员（底座的各语言实现是私有的，继承不了）：
///
/// ```dart
/// abstract class DemoStrings extends AppStrings {
///   const DemoStrings();
///   String get pageTitle;
///   static DemoStrings forLanguage(AppLanguage language) => switch (language) {
///     AppLanguage.english => english,
///     AppLanguage.traditionalChinese => traditionalChinese,
///     AppLanguage.japanese => japanese,
///     AppLanguage.system || AppLanguage.chinese => chinese,
///   };
///   static const DemoStrings chinese = _ZhDemoStrings();
///   // ... english / traditionalChinese / japanese
/// }
/// ```
///
/// 接线三步：
/// 1. 用 `KitAppShell(appStrings: DemoStrings.forLanguage)`（自定义外壳里直接套
///    `AppStringsScope(strings: DemoStrings.forLanguage(lang), child: ...)`）；
/// 2. 页面里 `final s = AppStringsScope.of<DemoStrings>(context);`；
/// 3. 加一门语言 = 加一个子类 + `forLanguage` 补一个分支；漏翻译编译期炸。
abstract class AppStrings {
  const AppStrings();
}

/// 应用文案作用域 —— **泛型注入**：scope 里装抽象基类，读取时用 `of<T>()`
/// 收窄成 app 自己的子类，调用点仍是强类型。
///
/// 为什么不复用 `KitStringsScope`：复用要求 app 文案类继承 `KitStrings`，而
/// `KitStrings` 有上百条抽象成员且具体语言实现私有 —— 下游每个语言子类都得把
/// 底座文案重新实现一遍才能编译，繁中「继承简中只写差异」的写法也就失效了。
/// 泛型作用域让两条类族各自独立（kit 组件读 `KitStringsScope`，app 页面读
/// `AppStringsScope`），在同一个外壳里用同一份 `effectiveLanguage` 一起切。
class AppStringsScope extends InheritedWidget {
  const AppStringsScope({
    super.key,
    required this.strings,
    required super.child,
  });

  final AppStrings strings;

  /// 读取当前作用域的 app 文案并收窄为 [T]。
  ///
  /// 没有作用域或类型不匹配时抛 [FlutterError]（通常是入口忘了传 `appStrings:`，
  /// 或页面和入口用的不是同一个文案子类）。
  static T of<T extends AppStrings>(BuildContext context) {
    final strings = context
        .dependOnInheritedWidgetOfExactType<AppStringsScope>()
        ?.strings;
    if (strings is T) return strings;
    throw FlutterError.fromParts(<DiagnosticsNode>[
      ErrorSummary('找不到应用文案作用域（期望 $T）'),
      ErrorDescription(
        '入口需要用 AppStringsScope 包住页面（KitAppShell 传 appStrings: 参数），'
        '且注入的实例必须是 $T 的子类。',
      ),
    ]);
  }

  /// 可选读取：没有作用域或类型不匹配时返回 null（单测 / 预览兜底）。
  static T? maybeOf<T extends AppStrings>(BuildContext context) {
    final strings = context
        .dependOnInheritedWidgetOfExactType<AppStringsScope>()
        ?.strings;
    return strings is T ? strings : null;
  }

  @override
  bool updateShouldNotify(AppStringsScope oldWidget) =>
      strings != oldWidget.strings;
}
