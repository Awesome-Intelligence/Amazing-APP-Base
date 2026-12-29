import 'package:flutter_test/flutter_test.dart';
import 'package:kit/kit.dart'
    show AppearanceMode, AppLanguage, AppSettings, ThemeStyle;
import 'package:kit/kit_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  testWidgets('富文本标注示例页：同场景组件齐全 + 空状态切换（iOS 26）', (tester) async {
    await pumpDemoApp(
      tester,
      settings: const AppSettings(
        language: AppLanguage.chinese,
        themeStyle: ThemeStyle.ios26,
      ),
      initialLocation: '/rich-demo',
    );

    // 标题 / 示例卡 / 富文本 / 徽章 / 批问 / 复习列表 / 输入栏。
    expect(find.text('光合作用'), findsOneWidget);
    expect(find.text('示例回答'), findsOneWidget); // 卡片 header
    expect(find.byType(AnnotatableRichText), findsOneWidget);
    expect(find.byType(AnnotationBadgeChip), findsNWidgets(2));
    expect(find.text('1'), findsWidgets);
    expect(find.text('2'), findsWidgets);
    expect(find.text('批量提问 1'), findsOneWidget);
    // 默认折叠就近展开面板（点徽章或高亮文本才展开）。
    expect(find.byType(AnnotationExpansionPanel), findsNothing);
    expect(find.text('叶绿体在光合作用里起什么作用？'), findsWidgets);
    expect(find.text('标注列表'), findsOneWidget);
    expect(find.byType(AnnotationReviewList), findsOneWidget);
    expect(find.byType(ChatComposerBar), findsOneWidget);
    expect(find.text('说点什么…'), findsOneWidget);
    // 新语义图标集走打包 SF Symbols。
    final icons = tester.widgetList<KitIcon>(find.byType(KitIcon));
    expect(icons, isNotEmpty);

    // 初始空输入：发送按钮禁用（变色/禁用态）。
    final send = tester.widget<FilledIconButton>(
      find.byKey(const ValueKey('rich-demo-send')),
    );
    expect(send.enabled, isFalse);

    // 切到空状态：图标圆底 + 标题 + 副标题 + 行动。
    await tester.tap(find.text('空状态示例'));
    await tester.pumpAndSettle();
    expect(find.byType(EmptyStateView), findsOneWidget);
    expect(find.text('还没有标注'), findsOneWidget);
    expect(find.text('在 AI 回答上划一句，问问它是什么意思'), findsOneWidget);
    await tester.tap(find.text('试试示例'));
    await tester.pumpAndSettle();
    expect(find.byType(AnnotatableRichText), findsOneWidget);

    // 切回后点徽章可展开/折叠就近面板。
    await tester.tap(find.byType(AnnotationBadgeChip).first);
    await tester.pump();
    expect(find.byType(AnnotationExpansionPanel), findsOneWidget);
    await tester.tap(find.byType(AnnotationBadgeChip).first);
    await tester.pump();
    expect(find.byType(AnnotationExpansionPanel), findsNothing);
  });

  testWidgets('富文本标注示例页：暗色 iOS 26 渲染无异常', (tester) async {
    await pumpDemoApp(
      tester,
      settings: const AppSettings(
        language: AppLanguage.chinese,
        themeStyle: ThemeStyle.ios26,
        appearanceMode: AppearanceMode.dark,
      ),
      initialLocation: '/rich-demo?empty=1',
    );
    expect(find.byType(EmptyStateView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
