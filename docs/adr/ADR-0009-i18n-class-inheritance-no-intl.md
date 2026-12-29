# ADR-0009：文案走类继承，不引 intl / ARB 代码生成

- **状态**：已接受
- **日期**：2026-11-16
- **影响范围**：`kit/lib/src/i18n/`（`kit_strings.dart`、`kit_strings_extra.dart`）、`kit/lib/src/ui/shell/kit_app_shell.dart`、`kit/lib/src/settings/app_language.dart`、`kit/lib/src/format/kit_date_format.dart`；以及所有写界面的 app

## 背景

底座要支持多语言（当前：简中 / 繁中 / 英文 / 日文），且**运行时可切** —— 用户在设置里改语言，
界面立刻跟着变，不需要重启。

Dart 生态的标准做法是 `intl` + ARB 资源文件 + `flutter gen-l10n` 代码生成。
但底座有三条特殊约束：

1. **底座文案只有几十条**，不是几百条；
2. **底座是要被 fork 出去的** —— 下游改一句底座文案，就要跟着跑一遍代码生成，
   多一个构建步骤、多一类「生成物与源码不同步」的故障；
3. **底座要能被纯 Dart 上下文编译**（见 ADR-0002），文案方案不能把工具链拖进 Flutter 生态。

## 决策

文案定义为一个**抽象类 + 各语言子类**，靠 Dart 的类继承实现多语言：

- `KitStrings`（`kit/lib/src/i18n/kit_strings.dart`）是抽象类，每条文案一个抽象成员；
- 每个语言一个 `const` 子类：`_ZhStrings`（简中）、`_ZhHantStrings`（繁中，**继承** `_ZhStrings`，
  只覆盖用词差异）、`_EnStrings`（英文）、`_JaStrings`（日文，**全量实现**，不继承中文）；
- `KitStringsScope`（`InheritedWidget`）把当前 `KitStrings` 注入 widget 树；
  没有作用域时回落到 `KitStrings.chinese`，单测与预览不用额外配置；
- **加一门语言 = 加一个子类**；**加一条文案 = 各语言类各加一行**。
  漏一边的后果很具体：英文界面里冒中文。

配套的落地细节：

- `KitAppShell` 把 `AppSettings.language` 落到 `MaterialApp.locale`，
  Material 内置控件（日期选择器、复制菜单）跟着一起切；delegate 用 `material_ui` 自带的那套 ——
  **不再额外 import `flutter_localizations`**（两边都有 `GlobalMaterialLocalizations`，
  同时可见就是 `ambiguous_import`，而 Material 组件来自 `material_ui`，delegate 必须同源）。
- 跟随系统时用 `AppLanguage.fromLocale()` 判断：要连 `scriptCode` / `countryCode` 一起看 ——
  繁简的 `languageCode` 都是 `zh`，只看语言码会落回简体。
- 日期格式走 `KitDateFormat`（纯 Dart，不依赖 `intl`），支持日文的「日月火水木金土」。

## 后果

**得到什么**

- **零构建步骤**：改一句文案就是改一行 Dart，IDE 直接跳转、无生成物不同步。
- **漏实现编译期就炸**：抽象类新增一个抽象成员，所有语言子类必须实现，否则编译不过。
  这比「运行时发现界面里缺一句话」强得多。
- 纯 Dart：文案类不依赖任何 i18n 生态工具，`kit_ui` 之外的上下文也能用。
- 运行时切语言便宜：`KitStringsScope` 换实例 + `MaterialApp.locale` 一起切，不重建资源。
- 继承让**语言之间可以只表达差异**：繁中继承简中，只写用词不同的地方，
  不用把几百行重复一遍。

**代价 / 限制**

- **加一条文案要改 N 个语言类**（当前 4 个语言类 + 可能一个 extra 文件）。语言越多成本越高。
- **没有插值 / 复数 / 性别机制**。要拼参数得自己写方法（底座里就是这么做的，
  例如计数类文案写成带参数的方法）。这是类继承方案的天花板。
- **文案 key 用不上静态检查**：抽象成员名就是 key，写错名字在编译期表现为「未实现」而不是
  「用了不存在的 key」，两种错误混在一起。
- **繁中本质是「简体 + 差异」**：继承来的默认是简体用词，繁中必须逐条覆盖，否则会露出简体。
  这是一种约定，不是机制保证。
- **日文是全量实现**：与其它语言没有任何共享，翻译量最大的一份。
- **抽象方法不能给默认实现**：Dart 的 `implements` 不继承方法体，所以「所有语言都一样的便捷方法」
  要放 extension（见 `rules/KIT-NOTES.md` 〇.n 的同一条经验），不能塞进接口当默认实现。
- **文案总量一大就不划算**：这套方案的前提是「几十条」。上百条、还要复数、还要按 locale 变日期格式时，
  维护成本会超过它省下的构建步骤。

**什么时候该推翻这个决定**

当文案量上百条、需要复数 / 性别 / 复杂占位符、或者需要**非 Dart 端复用同一份文案**
（微信小程序端是 JS，没法继承 Dart 类）时，ARB 的成本就摊平了 ——
那时应当引入 `flutter gen-l10n`，并把 ARB 作为跨端共享的文案来源；
届时的迁移成本主要在「把类里的文案搬进 ARB」，而不是在改调用点（调用点一直是
`KitStringsScope.of(context).xxx`）。

## 备选方案与为什么不选

| 方案 | 为什么不选 |
|---|---|
| `intl` + ARB + `flutter gen-l10n` 代码生成 | 底座文案只有几十条；下游 fork 后改一句要跑一遍生成，多一个构建步骤和一类「生成物不同步」的故障；且把 Flutter 生态工具拖进纯 Dart 侧 |
| YAML / JSON 资源文件 + 运行时加载 | 不需要构建，但要自己实现资源加载、缺键兜底和类型检查；丢掉了「漏实现编译期就炸」这条最值钱的性质 |
| 一份 `Map<String, String>` 常量按语言分文件 | 加语言要重写整张表；漏一条 key 是运行时空串，编译期无感 |
| 每种语言写一个独立类、彼此不继承 | 繁中要重复简中几百行，改一条要改两处；继承能表达「只覆盖差异」 |
| 把文案直接写在 widget 里（硬编码） | 不可翻译，也不符合底座给下游留出处的规矩 |

## 补记（2026-12-29）：应用自有文案、格式 helper 与硬编码门禁

本 ADR 的「类继承、不引 intl/ARB」决定保持不变，本次只在其上补全下游 app 的缺口：

- **app 自有文案走独立类族**：新增 `AppStrings`（抽象基类约定，`kit/lib/src/i18n/app_strings.dart`）
  与 `AppStringsScope`（`InheritedWidget`，`AppStringsScope.of<T>(context)` 收窄读取）。
  下游 app 定义 `abstract class DemoStrings extends AppStrings` + 四语言 `const` 子类
  （繁中继承简中只覆盖差异），入口用 `KitAppShell(appStrings: DemoStrings.forLanguage)`
  或在自定义外壳里套 `AppStringsScope`；页面 `DemoStrings.of(context)`。
  漏翻译仍在编译期炸。
  - **为什么用泛型注入而不复用 `KitStringsScope`**：复用要求 app 文案类继承 `KitStrings`，
    但 `KitStrings` 有上百条抽象成员且各语言实现私有 —— 下游每个语言子类都得把底座文案重写一遍
    才能编译，繁中「只写差异」的继承写法也失效。独立作用域 × 同入口注入 × 同一份
    `effectiveLanguage`，两条类族互不拖累，调用点照样强类型。
- **格式 helper（纯 Dart，`package:kit/kit.dart`，仍不引 intl）**：
  `KitNumberFormat`（千分位 / 小数位按 locale）、`KitCurrency` + `KitCurrencyFormat`
  （符号前置/后置、空格、币种小数位，默认币种按语言）、`KitRelativeTime`（刚刚/分/时/天、
  未来镜像、超过一周回落 `KitDateFormat.shortDate`）、`KitPluralRules` / `KitPluralCategory`
  （en：1 → one、其余 other；zh / zh-Hant / ja：只有 other）。日期继续用 `KitDateFormat`，
  不重做。
- **硬编码门禁 R10（`layer_guard.py` 的 `hardcoded-zh`）**：扫 `apps/*/lib` 字符串字面量中的
  汉字；注释、日志（`KitLog` / `debugPrint` / `print` / `developer.log`）、断言、
  异常构造信息、测试代码（`test/` 不在扫描范围）、`lib/i18n/` 文案定义文件豁免；
  单行 `// i18n:allow: 理由`；存量按文件登记 `scripts/checks/i18n-guard-whitelist.tsv`
  且可带 `max=N` 冻结命中行数（新增即红，只减不增）。demo 目录页迁为样板，其余 27 个文件
  565 行登记迁移清单（`docs/I18N.md`）。
- **RTL**：`AppLanguage` 暂不含阿拉伯语；demo 用 `Directionality.rtl` 伪 locale 截图核查
  （结论与顺手修的项见 `docs/I18N.md` RTL 一节）。
- **依旧不引 intl / ARB / `flutter gen-l10n`**：文案量级与纯 Dart 约束未变；若将来需要
  非 Dart 端复用同一份文案（小程序 JS）或文案上百条，再按本 ADR 末节触发重评。
