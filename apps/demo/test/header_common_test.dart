import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart' show AppLanguage, AppSettings, ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

/// 页头公共组件回归：
/// 1. 静态检查：demo 页面全部使用 `KitHeader` + `KitHeaderScaffold`，
///    不再有散装的 `Header(` / `AppBar(` / `ScrollEdgeEffect(` / 页面自管 `_scrolled`；
/// 2. 功能检查：各 demo 页 iOS 26 顶部透明、滚动后磨砂 + 分隔线；其它主题不回退。
void main() {
  group('静态检查：demo 页无散装 header 残留', () {
    List<File> dartFiles() =>
        Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))
            .toList();

    /// 去掉行注释后的代码文本（注释里提到旧组件不算代码残留）。
    String codeOf(File file) => file
        .readAsLinesSync()
        .map((line) {
          final i = line.indexOf('//');
          return i >= 0 ? line.substring(0, i) : line;
        })
        .join('\n');

    test('不再出现散装 Header( / AppBar( / ScrollEdgeEffect( / _scrolled / glassBackdrop: ios26', () {
      final bareHeader = RegExp(r'(^|[^A-Za-z_])Header\(');
      final offenders = <String>[];
      for (final f in dartFiles()) {
        final code = codeOf(f);
        if (bareHeader.hasMatch(code)) offenders.add('${f.path}: Header(');
        if (code.contains('AppBar(')) offenders.add('${f.path}: AppBar(');
        if (code.contains('ScrollEdgeEffect(')) {
          offenders.add('${f.path}: ScrollEdgeEffect(');
        }
        if (code.contains('_scrolled')) offenders.add('${f.path}: _scrolled');
        if (code.contains('glassBackdrop: ios26')) {
          offenders.add('${f.path}: 手动 glassBackdrop');
        }
      }
      expect(offenders, isEmpty, reason: offenders.join('\n'));
    });

    test('有页头的 demo 页都使用 KitHeader + KitHeaderScaffold', () {
      const pages = [
        'lib/catalog/catalog_page.dart',
        'lib/gallery/gallery_page.dart',
        'lib/showcase/showcase_page.dart',
        'lib/showcase/rich_demo_page.dart',
        'lib/settings/theme_options_page.dart',
        'lib/settings/ai_providers_page.dart',
        'lib/local_ai/local_ai_chat_page.dart',
        'lib/todo/todo_chat_page.dart',
        'lib/notifications/notification_page.dart',
        'lib/reminder/reminder_page.dart',
        'lib/map/map_page.dart',
      ];
      for (final path in pages) {
        final f = File(path);
        expect(f.existsSync(), isTrue, reason: '$path 不存在');
        final code = codeOf(f);
        expect(code, contains('KitHeader('), reason: '$path 未使用 KitHeader');
        expect(
          code,
          contains('KitHeaderScaffold('),
          reason: '$path 未使用 KitHeaderScaffold',
        );
      }
      // 模板页走 kit 模板（KitListScreen / KitFormScreen），自身不拼页头。
      final templates = codeOf(File('lib/templates/templates_page.dart'));
      expect(templates, contains('KitListScreen<'));
      expect(templates, contains('KitFormScreen('));
      expect(RegExp(r'(^|[^A-Za-z_])Header\(').hasMatch(templates), isFalse);
      // 设置页（设置 / 开发者工具）复用底座 SettingsScreen。
      for (final path in [
        'lib/settings/demo_settings_page.dart',
        'lib/dev/dev_tools_page.dart',
      ]) {
        final code = codeOf(File(path));
        expect(code, contains('SettingsScreen('), reason: path);
        expect(RegExp(r'(^|[^A-Za-z_])Header\(').hasMatch(code), isFalse);
      }
    });
  });

  group('iOS 26：各 demo 页统一用 KitHeaderScaffold 且顶部透明 → 滚动后磨砂分隔', () {
    const routes = [
      '/catalog',
      '/gallery',
      '/showcase',
      '/templates',
      '/rich-demo',
      '/local-ai',
      '/settings',
      '/settings/ai-providers',
      '/settings/theme-options',
      '/settings/reminders',
      '/notifications',
      '/map',
      '/todo',
    ];

    for (final route in routes) {
      testWidgets('$route 使用公共页头组件', (tester) async {
        await pumpDemoApp(
          tester,
          settings: const AppSettings(
            themeStyle: ThemeStyle.ios26,
            language: AppLanguage.chinese,
          ),
          initialLocation: route,
        );
        expect(find.byType(KitHeaderScaffold), findsWidgets, reason: route);
        expect(find.byType(KitHeader), findsWidgets, reason: route);
        expect(find.byKey(KitHeader.frostKey), findsWidgets, reason: route);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      });
    }

    testWidgets('目录页：顶部透明、滚动后磨砂 + 分隔线，内容从页头下穿过', (tester) async {
      await pumpDemoApp(
        tester,
        settings: const AppSettings(
          themeStyle: ThemeStyle.ios26,
          language: AppLanguage.chinese,
        ),
        initialLocation: '/catalog',
      );
      final header = tester.widget<KitHeader>(find.byType(KitHeader).first);
      expect(header.title, '组件与模板');
      expect(header.largeTitle, isTrue);
      expect(
        tester
            .widget<Opacity>(find.byKey(KitHeader.frostOpacityKey))
            .opacity,
        0,
        reason: '顶部透明',
      );
      final largeTitle = tester.widget<Text>(
        find.byKey(KitHeader.largeTitleKey),
      );
      expect(largeTitle.style?.fontSize, 34);

      await tester.drag(find.byType(ListView).first, const Offset(0, -260));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Opacity>(find.byKey(KitHeader.frostOpacityKey))
            .opacity,
        1,
        reason: '滚动后磨砂',
      );
      expect(find.byKey(KitHeader.dividerKey), findsOneWidget);
      expect(find.byKey(KitHeader.largeTitleKey), findsNothing);
      final inlineText = tester.widget<Text>(
        find.descendant(
          of: find.byKey(KitHeader.inlineTitleKey),
          matching: find.byType(Text),
        ),
      );
      expect(inlineText.style?.fontSize, 17);
      expect(inlineText.style?.fontWeight, FontWeight.w600);

      // 内容滚到页头下方：第一张入口卡片的顶边进入页头栏区域（在树里、未被截断）。
      final barBottom = tester.getRect(find.byKey(KitHeader.barKey)).bottom;
      final firstCard = find.byType(AppCard, skipOffstage: false).first;
      expect(tester.getTopLeft(firstCard).dy, lessThan(barBottom));
    });

    testWidgets('二级页（组件目录）小标题 + 返回 + 操作区形态齐全', (tester) async {
      await pumpDemoApp(
        tester,
        settings: const AppSettings(
          themeStyle: ThemeStyle.ios26,
          language: AppLanguage.chinese,
        ),
        initialLocation: '/catalog',
      );
      // 从目录页推入组件目录（二级页），页面栈可返回。
      await tester.tap(find.text('组件目录').last);
      await tester.pumpAndSettle();
      final header = tester.widget<KitHeader>(find.byType(KitHeader).first);
      expect(header.title, '组件目录');
      expect(header.largeTitle, isTrue);
      // 推入的二级页没有显式 leading → 自动补 44pt 玻璃返回钮。
      final back = find.byKey(const ValueKey('kit_header_back'));
      expect(back, findsOneWidget);
      expect(find.byTooltip('返回'), findsOneWidget);
      final backRect = tester.getRect(back);
      expect(backRect.width, greaterThanOrEqualTo(44));
      expect(backRect.height, greaterThanOrEqualTo(44));
      // 操作区：设置按钮在 trailing（右侧）。
      final settings = find.byTooltip('设置');
      expect(settings, findsOneWidget);
      expect(
        tester.getRect(settings).center.dx,
        greaterThan(tester.getRect(back).center.dx),
      );
    });
  });

  group('其它主题不回退', () {
    testWidgets('swiss 主题：目录页 64pt 实色顶栏、无大标题/磨砂层、标题居中', (tester) async {
      await pumpDemoApp(
        tester,
        settings: const AppSettings(
          themeStyle: ThemeStyle.swiss,
          language: AppLanguage.chinese,
        ),
        initialLocation: '/catalog',
      );
      expect(find.byType(KitHeader), findsOneWidget);
      expect(find.byKey(KitHeader.largeTitleKey), findsNothing);
      expect(find.byKey(KitHeader.frostKey), findsNothing);
      expect(
        tester.getSize(find.byKey(KitHeader.barKey)).height,
        closeTo(64, 0.6),
      );
      final title = tester.getRect(
        find.descendant(
          of: find.byType(KitHeader),
          matching: find.text('组件与模板'),
        ),
      );
      final header = tester.getRect(find.byKey(KitHeader.barKey));
      expect((title.center.dx - header.center.dx).abs(), lessThan(1.5));
    });
  });
}
