import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';

import '../settings/theme_enums.dart' show ThemeStyle;
import '../ui/components/liquid_glass.dart';
import '../ui/components/page_backdrop.dart';
import 'kit_theme.dart' show KitTheme, LiquidGlassTintLevel;
import 'motion.dart';
import 'theme_options.dart';
import 'theme_tokens.dart';

/// iOS 26 导航转场：继承 Cupertino 转场保留**屏幕左缘右滑返回手势**，
/// 但修正三处会让旧页「留在新页上」的问题：
/// 1. 页面自带 [KitPageBackdrop] 不透明底衬 —— 外壳把壁纸铺在 Navigator 外侧，
///    页面 Scaffold 透明；不铺底的话，新页滑动/缩放时透明缝隙会透出旧页和旧页玻璃层；
/// 2. 节奏取 `Ios26Motion.standard`（320ms）而不是 Cupertino 默认 500ms，避免弹簧尾段
///    在新页已就位后还长时间拖着旧页；旧页视差用 28% + `Ios26Motion.smooth`；
/// 3. 减少动态效果时不做位移，改无位移溶解（新旧页同时淡入淡出，旧页透明度归零），
///    同时保留返回手势检测器。
class Ios26PageTransitionsBuilder extends CupertinoPageTransitionsBuilder {
  const Ios26PageTransitionsBuilder();

  @override
  Duration get transitionDuration => Ios26Motion.standard;

  @override
  Duration get reverseTransitionDuration => Ios26Motion.standard;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      _ios26DelegatedTransition;

  static Widget? _ios26DelegatedTransition(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    bool allowSnapshotting,
    Widget? child,
  ) {
    if (motionDisabled(context)) {
      final opacity = secondaryAnimation
          .drive(CurveTween(curve: Ios26Motion.smooth))
          .drive(Tween<double>(begin: 1, end: 0));
      return FadeTransition(opacity: opacity, child: child);
    }
    final offset = secondaryAnimation
        .drive(CurveTween(curve: Ios26Motion.smooth))
        .drive(
          Tween<Offset>(begin: Offset.zero, end: const Offset(-0.28, 0)),
        );
    return SlideTransition(
      position: offset,
      transformHitTests: false,
      child: child,
    );
  }

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // 首个路由（外壳首屏）由 KitAppShell / KitApp 外层铺壁纸；只给被推入的
    // 路由页包底衬，避免两层壁纸重复绘制。
    final page = route.isFirst ? child : KitPageBackdrop(child: child);
    if (motionDisabled(context)) {
      // 用静态动画调 super：保留 `_CupertinoBackGestureDetector`（左缘右滑返回），
      // 位移归零，由外层真实动画驱动无位移溶解。
      final gestureLayer = super.buildTransitions(
        route,
        context,
        const AlwaysStoppedAnimation<double>(1),
        const AlwaysStoppedAnimation<double>(0),
        page,
      );
      return AnimatedBuilder(
        animation: Listenable.merge([animation, secondaryAnimation]),
        child: gestureLayer,
        builder: (context, child) {
          final enter = Ios26Motion.smooth.transform(animation.value);
          final exit = Ios26Motion.smooth.transform(secondaryAnimation.value);
          return Opacity(
            opacity: (enter * (1 - exit)).clamp(0.0, 1.0),
            child: child,
          );
        },
      );
    }
    return super.buildTransitions(
      route,
      context,
      animation,
      secondaryAnimation,
      page,
    );
  }
}

/// iOS 滑块圆钮：28×28 白圆 + 双层柔和投影（原生 UISlider thumb 观感）。
class _Ios26SliderThumbShape extends SliderComponentShape {
  const _Ios26SliderThumbShape();

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(34, 28);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final canvas = context.canvas;
    // iOS 26 滑块圆钮：椭圆液态玻璃白片（宽于高）+ 柔和投影 + 细亮边。
    final rrect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: 34, height: 28),
      const Radius.circular(14),
    );
    canvas.drawRRect(
      rrect.shift(const Offset(0, 2.5)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5),
    );
    canvas.drawRRect(
      rrect,
      Paint()..color = sliderTheme.thumbColor ?? Colors.white,
    );
    canvas.drawRRect(
      rrect.deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.black.withValues(alpha: 0.05),
    );
  }
}

/// 把 [ThemeTokens] 落成 Material 的 [ThemeData]。
///
/// 关键点：页面底色取 [ColorSchemeExtras.background] 而不是 `colorScheme.surface` ——
/// 这两项**分开取值**（部分主题浅色底与卡片白不同），
/// 统一成 surface 会让整页发白发平。
ThemeData kitThemeData(ThemeTokens tokens) {
  final scheme = tokens.colorScheme;
  final ios26 = tokens.themeStyle == ThemeStyle.ios26;
  final chrome = tokens.ios26Chrome;
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    // iOS 26 下 Scaffold 透明，让 KitAppShell / KitApp 垫的壁纸背景透上来。
    scaffoldBackgroundColor: ios26
        ? Colors.transparent
        : tokens.extras.background,
  );
  return base.copyWith(
    textTheme: tokens.textTheme,
    // 选字对齐 iOS：选区填充与手柄取底座文字标记 token（品牌强调色派生）。
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: tokens.ios26TextMarks.selectionHandle,
      selectionColor: tokens.ios26TextMarks.selectionFill,
      selectionHandleColor: tokens.ios26TextMarks.selectionHandle,
    ),
    // HIG「SF Symbols」：符号随文字大小一起缩放（Flutter 默认关闭）。
    // iOS 26 分支统一打开；固定尺寸的色块徽章等会显式关掉。
    iconTheme: ios26
        ? const IconThemeData(applyTextScaling: true)
        : base.iconTheme,
    canvasColor: tokens.extras.background,
    cardColor: scheme.surface,
    // 分屏/对话框底：M3 用 surfaceContainerHigh
    dialogTheme: DialogThemeData(
      backgroundColor: ios26
          ? scheme.surface.withValues(alpha: 0.88)
          : scheme.surfaceContainerHigh,
      // iOS 26 弹窗不压深色幕布，浅雾遮罩让背后界面依然通透可见（HIG alert-ios 背景为浅灰雾感）。
      barrierColor: ios26 ? Colors.black.withValues(alpha: 0.14) : null,
      surfaceTintColor: Colors.transparent,
      elevation: ios26 ? 0 : null,
      titleTextStyle: ios26 ? tokens.textTheme.headlineSmall : null,
      contentTextStyle: ios26 ? tokens.textTheme.bodyMedium : null,
      shape: RoundedRectangleBorder(borderRadius: tokens.shapes.extraLarge),
    ),
    // iOS 26 专属：Material 原生控件也全部换成 iOS 观感（无安卓水波纹、绿开关、
    // 胶囊按钮/底部弹层、0.5pt 分隔线、Cupertino 风格右滑视差转场）。
    splashFactory: ios26 ? NoSplash.splashFactory : base.splashFactory,
    splashColor: ios26 ? Colors.transparent : base.splashColor,
    highlightColor: ios26
        ? scheme.primary.withValues(alpha: 0.08)
        : base.highlightColor,
    pageTransitionsTheme: ios26
        ? const PageTransitionsTheme(
            builders: <TargetPlatform, PageTransitionsBuilder>{
              TargetPlatform.android: Ios26PageTransitionsBuilder(),
              TargetPlatform.iOS: Ios26PageTransitionsBuilder(),
              TargetPlatform.macOS: Ios26PageTransitionsBuilder(),
              TargetPlatform.windows: Ios26PageTransitionsBuilder(),
              TargetPlatform.linux: Ios26PageTransitionsBuilder(),
              TargetPlatform.fuchsia: Ios26PageTransitionsBuilder(),
            },
          )
        : base.pageTransitionsTheme,
    appBarTheme: ios26
        ? AppBarTheme(
            backgroundColor: Colors.transparent,
            foregroundColor: scheme.onSurface,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            centerTitle: true,
            titleTextStyle: tokens.textTheme.headlineSmall,
            iconTheme: IconThemeData(color: scheme.onSurface, size: 22),
            actionsIconTheme: IconThemeData(color: scheme.onSurface, size: 22),
          )
        : base.appBarTheme,
    switchTheme: ios26
        ? SwitchThemeData(
            trackColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? chrome.switchTrackOn
                  : chrome.switchTrackOff,
            ),
            thumbColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? chrome.switchThumbOn
                  : chrome.switchThumbOff,
            ),
            trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
            trackOutlineWidth: const WidgetStatePropertyAll(0),
          )
        : base.switchTheme,
    sliderTheme: ios26
        ? base.sliderTheme.copyWith(
            activeTrackColor: scheme.primary,
            inactiveTrackColor: tokens.extras.surfaceVariant,
            thumbColor: Colors.white,
            overlayColor: Colors.transparent,
            trackHeight: 10,
            trackShape: const RoundedRectSliderTrackShape(),
            thumbShape: const _Ios26SliderThumbShape(),
          )
        : base.sliderTheme,
    checkboxTheme: ios26
        ? CheckboxThemeData(
            shape: const CircleBorder(),
            // 未选中复选框描边属非文本控件，需 ≥3:1（原 gray2Light 在白底仅 2.21:1）。
            side: BorderSide(color: chrome.checkboxSide, width: 2),
            fillColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? scheme.primary
                  : Colors.transparent,
            ),
            checkColor: WidgetStatePropertyAll(scheme.onPrimary),
          )
        : base.checkboxTheme,
    menuButtonTheme: ios26
        ? MenuButtonThemeData(
            style: ButtonStyle(
              minimumSize: const WidgetStatePropertyAll(Size(180, 44)),
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              textStyle: WidgetStatePropertyAll(tokens.textTheme.bodyLarge),
              foregroundColor: WidgetStatePropertyAll(scheme.onSurface),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          )
        : base.menuButtonTheme,
    progressIndicatorTheme: ios26
        ? ProgressIndicatorThemeData(
            color: scheme.primary,
            linearTrackColor: scheme.primary.withValues(alpha: 0.16),
            circularTrackColor: scheme.primary.withValues(alpha: 0.16),
            strokeWidth: 4,
            borderRadius: BorderRadius.circular(2),
          )
        : base.progressIndicatorTheme,
    chipTheme: ios26
        ? base.chipTheme.copyWith(
            shape: const StadiumBorder(),
            side: BorderSide.none,
            backgroundColor: tokens.extras.surfaceVariant,
            selectedColor: scheme.primary,
            labelStyle: tokens.textTheme.bodySmall,
          )
        : base.chipTheme,
    dividerTheme: ios26
        ? DividerThemeData(
            color: scheme.outlineVariant,
            thickness: 0.5,
            space: 1,
            indent: 16,
          )
        : base.dividerTheme,
    listTileTheme: ios26
        ? ListTileThemeData(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 2,
            ),
            minVerticalPadding: 11,
            titleTextStyle: tokens.textTheme.bodyLarge,
            subtitleTextStyle: tokens.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
            textColor: scheme.onSurface,
            iconColor: scheme.onSurface,
            shape: RoundedRectangleBorder(borderRadius: tokens.shapes.medium),
          )
        : base.listTileTheme,
    textButtonTheme: ios26
        ? TextButtonThemeData(
            style: TextButton.styleFrom(
              foregroundColor: scheme.primary,
              shape: const StadiumBorder(),
              textStyle: tokens.textTheme.labelLarge,
              minimumSize: const Size(44, 44),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
          )
        : base.textButtonTheme,
    outlinedButtonTheme: ios26
        ? OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
              backgroundColor: tokens.extras.surfaceVariant,
              foregroundColor: scheme.onSurface,
              side: BorderSide.none,
              shape: const StadiumBorder(),
              minimumSize: const Size(64, 44),
              textStyle: tokens.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          )
        : base.outlinedButtonTheme,
    iconButtonTheme: ios26
        ? IconButtonThemeData(
            style: IconButton.styleFrom(
              foregroundColor: scheme.onSurface,
              minimumSize: const Size(44, 44),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
          )
        : base.iconButtonTheme,
    filledButtonTheme: ios26
        ? FilledButtonThemeData(
            style: FilledButton.styleFrom(
              shape: const StadiumBorder(),
              elevation: 0,
              minimumSize: const Size(64, 50),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              textStyle: tokens.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          )
        : base.filledButtonTheme,
    elevatedButtonTheme: ios26
        ? ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              shape: const StadiumBorder(),
              elevation: 0,
            ),
          )
        : base.elevatedButtonTheme,
    floatingActionButtonTheme: ios26
        ? FloatingActionButtonThemeData(
            backgroundColor: scheme.primary,
            foregroundColor: scheme.onPrimary,
            elevation: 0,
            focusElevation: 0,
            hoverElevation: 0,
            highlightElevation: 0,
            disabledElevation: 0,
            // 胶囊形同时兼容普通圆形 FAB（56×56 时是正圆）与 extended FAB，
            // 避免 CircleBorder 套在 extended 椭圆上裁出不协调的形状。
            shape: const StadiumBorder(),
          )
        : base.floatingActionButtonTheme,
    bottomSheetTheme: ios26
        ? BottomSheetThemeData(
            backgroundColor: scheme.surface.withValues(alpha: 0.92),
            modalBackgroundColor: scheme.surface.withValues(alpha: 0.92),
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            modalElevation: 0,
            showDragHandle: true,
            dragHandleColor: scheme.onSurfaceVariant.withValues(alpha: 0.4),
            dragHandleSize: const Size(36, 5),
            clipBehavior: Clip.antiAlias,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
          )
        : base.bottomSheetTheme,
    snackBarTheme: ios26
        ? SnackBarThemeData(
            behavior: SnackBarBehavior.floating,
            // 深色模式使用「提升色」表面（HIG Dark Mode：base ↔ elevated）。
            backgroundColor: chrome.snackBarBackground.withValues(alpha: 0.90),
            contentTextStyle: tokens.textTheme.bodyMedium?.copyWith(
              color: Colors.white,
            ),
            // 深底上的动作文字用高亮蓝，≥6:1（系统蓝 #0A84FF 在 #2C2C2E 仅 3.82:1）。
            actionTextColor: chrome.snackBarAction,
            shape: const StadiumBorder(),
            elevation: 8,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 12,
            ),
          )
        : base.snackBarTheme,
    popupMenuTheme: ios26
        ? PopupMenuThemeData(
            color: scheme.surface.withValues(alpha: 0.96),
            surfaceTintColor: Colors.transparent,
            elevation: 6,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
          )
        : base.popupMenuTheme,
    tabBarTheme: ios26
        ? base.tabBarTheme.copyWith(
            indicator: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(999),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            indicatorSize: TabBarIndicatorSize.tab,
            dividerHeight: 0,
            labelColor: scheme.onSurface,
            unselectedLabelColor: scheme.onSurfaceVariant,
            labelStyle: tokens.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
            unselectedLabelStyle: tokens.textTheme.bodyMedium,
          )
        : base.tabBarTheme,
  );
}

/// 主题入口 —— 只负责把 tokens 注入 widget 树，不创建 MaterialApp。
///
/// 两种用法：
/// 1. 用 [KitApp]（推荐，一步到位带 MaterialApp + 主题）；
/// 2. 自己写 MaterialApp，则用 `theme: kitThemeData(KitTheme.of(context))`。
///
/// 为什么不在 [AppTheme] 里直接套 `Theme(data: …)`：MaterialApp 会用自己那份主题
/// 覆盖上层 Theme，套了也白套。所以这里只提供 tokens，ThemeData 由 MaterialApp 拿到。
class AppTheme extends StatelessWidget {
  const AppTheme({
    super.key,
    this.style,
    this.darkTheme,
    this.tokens,
    this.reducedMotion = false,
    this.reduceTransparency = false,
    this.reduceBrightness = false,
    this.glassTintLevel = LiquidGlassTintLevel.regular,
    this.themeOptions = const ThemeOptions(),
    required this.child,
  });

  /// 预设风格。传了 [tokens] 时忽略本字段；留空（`null`）且不传 [tokens]
  /// 时使用不套预设特判的中性 M3 tokens（圆角圆角化、动效与位移放行）。
  final ThemeStyle? style;

  /// 强制深浅色；null = 跟随系统。
  final bool? darkTheme;

  /// 直接给一套 tokens（品牌主题走这个），优先于 [style] + [darkTheme]。
  final ThemeTokens? tokens;

  /// 系统是否关掉了动画（无障碍设置）。
  final bool reducedMotion;

  /// 系统是否开启了「降低透明度」（Reduce Transparency）。
  final bool reduceTransparency;

  /// 系统是否开启了「减少明亮效果」（Reduce Brightness，iOS 26.4+）。
  final bool reduceBrightness;

  /// iOS 27 Liquid Glass 透明度滑块档位（超透明 ↔ 完全着色）。
  final LiquidGlassTintLevel glassTintLevel;

  /// 主题开关配置（默认全部开启，行为与本类引入前一致）。
  final ThemeOptions themeOptions;

  final Widget child;

  /// 读当前系统深浅色。
  ///
  /// 优先 MediaQuery（会被宿主 app 的 themeMode 覆盖，符合预期）；
  /// 在 MaterialApp 之上没有 MediaQuery 时退到平台调度器（不依赖 View 祖先，单测也能跑）。
  static bool systemDark(BuildContext context) {
    final mq = MediaQuery.maybeOf(context);
    if (mq != null) return mq.platformBrightness == Brightness.dark;
    return WidgetsBinding.instance.platformDispatcher.platformBrightness ==
        Brightness.dark;
  }

  @override
  Widget build(BuildContext context) {
    final options = themeOptions;
    final effectiveStyle = style == null ? null : options.resolveStyle(style!);
    final dark = options.resolveDark(darkTheme ?? systemDark(context));
    final mq = MediaQuery.maybeOf(context);
    final baseTokens =
        tokens ??
        (effectiveStyle != null
            ? tokensFor(
                effectiveStyle,
                dark,
                highContrast: mq?.highContrast ?? false,
                boldText: mq?.boldText ?? false,
                iosPalette: options.iosPalette,
              )
            : themeTokens(
                colorScheme: dark
                    ? const ColorScheme.dark()
                    : const ColorScheme.light(),
                isDark: dark,
              ));
    final resolved = options.applyToTokens(baseTokens);
    return KitTheme(
      tokens: resolved,
      options: options,
      reducedMotion:
          !options.animations ||
          reducedMotion ||
          (mq?.disableAnimations ?? false) ||
          (mq?.reduceMotion ?? false),
      reduceTransparency: reduceTransparency || (mq?.highContrast ?? false),
      reduceBrightness: reduceBrightness || (mq?.highContrast ?? false),
      glassTintLevel: glassTintLevel,
      child: options.wrapMediaQuery(context, child),
    );
  }
}

/// 将 MaterialApp 的 `highContrastTheme` 同步到 [KitTheme] 作用域（仅 iOS 26）。
///
/// MaterialApp 在系统开启「增强对比度」时只会替换 Material 的 ThemeData；
/// Kit 组件读的是 [KitTheme]，若不同步就会一半控件高对比、一半普通色板。
/// 放在 `MaterialApp.builder` 内（即 `MediaQuery` 之下）即可按系统 trait 实时切换。
class Ios26KitThemeScope extends StatelessWidget {
  const Ios26KitThemeScope({
    super.key,
    required this.tokens,
    this.reducedMotion = false,
    this.reduceTransparency = false,
    this.reduceBrightness = false,
    this.glassTintLevel = LiquidGlassTintLevel.regular,
    this.themeOptions = const ThemeOptions(),
    required this.child,
  });

  final ThemeTokens tokens;
  final bool reducedMotion;
  final bool reduceTransparency;
  final bool reduceBrightness;
  final LiquidGlassTintLevel glassTintLevel;
  final ThemeOptions themeOptions;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final hc = MediaQuery.highContrastOf(context);
    final bold = MediaQuery.boldTextOf(context);
    final base = (hc || bold) && tokens.themeStyle == ThemeStyle.ios26
        ? tokensFor(
            ThemeStyle.ios26,
            tokens.isDark,
            highContrast: hc,
            boldText: bold,
            iosPalette: themeOptions.iosPalette,
          )
        : tokens;
    final resolved = themeOptions.applyToTokens(base);
    return KitTheme(
      tokens: resolved,
      options: themeOptions,
      reducedMotion: !themeOptions.animations || reducedMotion,
      reduceTransparency: reduceTransparency || hc,
      reduceBrightness: reduceBrightness || hc,
      glassTintLevel: glassTintLevel,
      child: child,
    );
  }
}

/// 一步到位的应用外壳：主题 + MaterialApp。
///
/// ```dart
/// void main() => runApp(const KitApp(title: '待办', home: TodoChatPage()));
/// ```
///
/// app 自己带路由（go_router 等）时给 [routerConfig] 代替 [home]。
class KitApp extends StatelessWidget {
  const KitApp({
    super.key,
    this.home,
    this.routerConfig,
    this.title = '',
    this.style,
    this.darkTheme,
    this.tokens,
    this.reducedMotion = false,
    this.reduceTransparency = false,
    this.reduceBrightness = false,
    this.glassTintLevel = LiquidGlassTintLevel.regular,
    this.themeOptions = const ThemeOptions(),
    this.debugShowCheckedModeBanner = false,
    this.themeMode,
  }) : assert(
         home != null || routerConfig != null,
         '要么给 home，要么给 routerConfig —— 两个都没有的话没东西可显示',
       );

  /// 首屏。给了 [routerConfig] 就用不上。
  final Widget? home;

  /// app 自带的路由（go_router 之类）。给了就走 `MaterialApp.router`。
  final RouterConfig<Object>? routerConfig;

  final String title;

  /// 预设风格（品牌主题请改用 [tokens]）；留空走中性 M3 基准，不套预设特判。
  final ThemeStyle? style;

  /// 强制深浅色；null = 跟随系统。
  final bool? darkTheme;

  /// 品牌 tokens，优先于 [style]。
  final ThemeTokens? tokens;

  final bool reducedMotion;

  /// 系统「降低透明度」；宿主可经平台通道读取后传入（增强对比度会自动联动）。
  final bool reduceTransparency;
  final bool reduceBrightness;
  final LiquidGlassTintLevel glassTintLevel;

  /// 主题开关配置（默认全部开启，行为与本类引入前一致）。
  final ThemeOptions themeOptions;
  final bool debugShowCheckedModeBanner;

  /// 传给 MaterialApp 的 themeMode；一般不用（深浅由 [darkTheme] 决定）。
  final ThemeMode? themeMode;

  @override
  Widget build(BuildContext context) {
    final options = themeOptions;
    return AppTheme(
      style: style,
      darkTheme: darkTheme,
      tokens: tokens,
      reducedMotion: reducedMotion,
      reduceTransparency: reduceTransparency,
      reduceBrightness: reduceBrightness,
      glassTintLevel: glassTintLevel,
      themeOptions: options,
      child: Builder(
        builder: (context) {
          final resolved = KitTheme.of(context);
          final isIos26 = resolved.themeStyle == ThemeStyle.ios26;

          Widget wrapContent(BuildContext context, Widget? child) {
            var content = child ?? const SizedBox.shrink();
            if (isIos26) {
              content = LiquidGlassBackdrop(child: content);
              // 宿主未自带品牌 tokens 时，跟随系统「增强对比度」同步切换 KitTheme。
              if (tokens == null) {
                content = Ios26KitThemeScope(
                  tokens: resolved,
                  reducedMotion: reducedMotion,
                  reduceTransparency: reduceTransparency,
                  reduceBrightness: reduceBrightness,
                  glassTintLevel: glassTintLevel,
                  themeOptions: options,
                  child: content,
                );
              }
            }
            return options.wrapMediaQuery(context, content);
          }
          final hcLight = isIos26
              ? kitThemeData(
                  options.applyToTokens(
                    ios26ThemeTokens(
                      false,
                      highContrast: true,
                      iosPalette: options.iosPalette,
                    ),
                  ),
                )
              : null;
          final hcDark = isIos26
              ? kitThemeData(
                  options.applyToTokens(
                    ios26ThemeTokens(
                      true,
                      highContrast: true,
                      iosPalette: options.iosPalette,
                    ),
                  ),
                )
              : null;
          final needsBuilder = isIos26 || !options.fontScaling;
          final effectiveThemeMode = options.darkMode
              ? themeMode
              : ThemeMode.light;
          final router = routerConfig;
          if (router != null) {
            return MaterialApp.router(
              title: title,
              debugShowCheckedModeBanner: debugShowCheckedModeBanner,
              theme: kitThemeData(resolved),
              highContrastTheme: hcLight,
              highContrastDarkTheme: hcDark,
              themeMode: effectiveThemeMode,
              builder: needsBuilder ? wrapContent : null,
              routerConfig: router,
            );
          }
          return MaterialApp(
            title: title,
            debugShowCheckedModeBanner: debugShowCheckedModeBanner,
            theme: kitThemeData(resolved),
            highContrastTheme: hcLight,
            highContrastDarkTheme: hcDark,
            themeMode: effectiveThemeMode,
            builder: needsBuilder ? wrapContent : null,
            home: home,
          );
        },
      ),
    );
  }
}
